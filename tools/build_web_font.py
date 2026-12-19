#!/usr/bin/env python3
"""Build a lightweight CJK subset font for Godot Web exports.

Scans `game/` source scripts, JSON/CSV data tables, and scenes to extract every
character used in-game, then subsets a local CJK font (such as Ubuntu's
`fonts-noto-cjk`) into `game/assets/fonts/web_cjk.{otf,ttf}`.
"""

from __future__ import annotations

import argparse
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME_DIR = ROOT / "game"
OUT_DIR = GAME_DIR / "assets" / "fonts"
SCAN_SUFFIXES = {".gd", ".json", ".csv", ".tscn", ".tres"}
EXCLUDED_DIRS = {"tests", ".godot", ".import"}

# Printable ASCII plus common UI/CJK punctuation and symbols used in dynamic text.
EXTRA_CHARS = (
    "".join(chr(c) for c in range(0x20, 0x7F))
    + "★☆♪✓✕✗✔✘▼▲◀▶⚑●○◎◇◆■□·•—–…，。！？：；（）【】「」『』《》〈〉～×÷＋－＝±°℃‰￥"
    + "一二三四五六七八九十百千万零〇年月日时分秒春夏秋冬"
    + "裂雾群岛漂流录荒野小农庄存档槽位导出导入本地浏览器全屏菜单暂停返回设置"
)

CANDIDATE_FONTS = [
    # Ubuntu / Debian `fonts-noto-cjk`
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.otf",
    "/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/google-noto-cjk/NotoSansCJK-Regular.ttc",
    # macOS
    "/System/Library/Fonts/PingFang.ttc",
    "/System/Library/Fonts/STHeiti Medium.ttc",
    # Windows
    "C:/Windows/Fonts/msyh.ttc",
    "C:/Windows/Fonts/simhei.ttf",
]


def collect_characters(game_dir: pathlib.Path) -> set[str]:
    chars: set[str] = set(EXTRA_CHARS)
    for path in sorted(game_dir.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in SCAN_SUFFIXES:
            continue
        rel_parts = set(path.relative_to(game_dir).parts)
        if rel_parts & EXCLUDED_DIRS:
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for ch in text:
            if ord(ch) >= 0x20:
                chars.add(ch)
    return chars


def locate_source_font(explicit: str | None) -> pathlib.Path:
    if explicit:
        path = pathlib.Path(explicit)
        if not path.is_file():
            raise FileNotFoundError(f"Font file not found: {path}")
        return path

    for candidate in CANDIDATE_FONTS:
        p = pathlib.Path(candidate)
        if p.is_file():
            return p

    fc_match = shutil.which("fc-match")
    if fc_match:
        for query in ("Noto Sans CJK SC:style=Regular", ":lang=zh-cn"):
            proc = subprocess.run(
                [fc_match, "-f", "%{file}\n", query],
                capture_output=True,
                text=True,
                check=False,
            )
            found = proc.stdout.strip().splitlines()
            if found and pathlib.Path(found[0]).is_file():
                return pathlib.Path(found[0])

    raise FileNotFoundError(
        "No CJK font found. Install `fonts-noto-cjk` on Linux or pass `--source /path/to/font.ttc`."
    )


def pick_ttc_index(ttc_path: pathlib.Path) -> int:
    from fontTools.ttLib import TTCollection

    collection = TTCollection(str(ttc_path), lazy=True)
    fallback_idx = 0
    for idx, font in enumerate(collection.fonts):
        name_table = font["name"]
        names: list[str] = []
        for rec in name_table.names:
            if rec.nameID in (1, 4, 6, 16):
                try:
                    names.append(rec.toUnicode())
                except Exception:
                    continue
        joined = " | ".join(names)
        if "SC" in joined or "Simplified" in joined or "简体" in joined:
            return idx
        if "CN" in joined and fallback_idx == 0:
            fallback_idx = idx
    return fallback_idx


def build_subset(source_font: pathlib.Path, out_dir: pathlib.Path, chars: set[str]) -> pathlib.Path:
    from fontTools.subset import Options, Subsetter
    from fontTools.ttLib import TTFont

    font_number = -1
    if source_font.suffix.lower() in {".ttc", ".otc"}:
        font_number = pick_ttc_index(source_font)

    font = TTFont(str(source_font), fontNumber=font_number)
    options = Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_glyph = True
    options.notdef_outline = True
    options.hinting = True
    options.drop_tables += ["DSIG"]

    unicodes = sorted(ord(ch) for ch in chars)
    subsetter = Subsetter(options=options)
    subsetter.populate(unicodes=unicodes)
    subsetter.subset(font)

    ext = ".otf" if font.sfntVersion == "OTTO" else ".ttf"
    out_dir.mkdir(parents=True, exist_ok=True)
    # Remove any previous output with a different extension so Godot never imports duplicates.
    for old_ext in (".otf", ".ttf"):
        stale = out_dir / f"web_cjk{old_ext}"
        stale_import = out_dir / f"web_cjk{old_ext}.import"
        if old_ext != ext:
            if stale.exists():
                stale.unlink()
            if stale_import.exists():
                stale_import.unlink()

    out_path = out_dir / f"web_cjk{ext}"
    font.save(str(out_path))
    font.close()

    # Sanity-check that essential CJK glyphs survived subsetting.
    verify_font = TTFont(str(out_path))
    cmap = verify_font.getBestCmap() or {}
    verify_font.close()
    sample = "裂雾群岛漂流录存档导出导入"
    missing = [ch for ch in sample if ord(ch) not in cmap]
    if missing:
        raise RuntimeError(f"Generated font {out_path} is missing required glyphs: {''.join(missing)}")

    return out_path


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build subset CJK font for Godot Web export.")
    parser.add_argument("--source", help="Path to source TTF/OTF/TTC CJK font.")
    parser.add_argument("--out-dir", default=str(OUT_DIR), help="Output directory for web_cjk.{otf,ttf}.")
    parser.add_argument("--dry-run", action="store_true", help="Only scan characters and report counts.")
    args = parser.parse_args(argv)

    chars = collect_characters(GAME_DIR)
    non_ascii = sum(1 for c in chars if ord(c) > 127)
    print(f"[build_web_font] Collected {len(chars)} unique characters ({non_ascii} non-ASCII).")

    if args.dry_run:
        return 0

    source = locate_source_font(args.source)
    print(f"[build_web_font] Using source font: {source}")
    out_path = build_subset(source, pathlib.Path(args.out_dir), chars)
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"[build_web_font] Wrote {out_path} ({size_kb:.1f} KiB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
