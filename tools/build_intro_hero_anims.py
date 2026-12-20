"""Stabilize and package all 8 hero showcase shots (6 progressive sequential frames each, 40 new frames total)
into game/assets/intro/anim/shot_XX_f2.jpg .. shot_XX_f6.jpg (960x540 high-quality JPEG, background-locked).

Frame 1 is always the existing game/assets/intro/shot_XX.png so there is zero file duplication.
"""
from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
BASE_DIR = ROOT / "game" / "assets" / "intro"
OUT_DIR = BASE_DIR / "anim"
BRAIN = Path(r"C:\Users\35361\.gemini\antigravity\brain\22b1d9bb-acbe-4438-b7db-03bad801ba8f")

ANIM_SOURCES: dict[int, list[str]] = {
    4: [
        "shot_04_frame_2_v3_1797729743326.jpg",
        "shot_04_frame_03_final_1797729766653.jpg",
        "shot_04_beat4_v3_1797729876267.jpg",
        "shot_05_v3_1797729832678.jpg",
        "shot_04_frame_06_v2_1797729810443.jpg",
    ],
    6: [
        "shot_06_frame2_v3_1797690777640.jpg",
        "shot_06_frame3_v3_1797690766385.jpg",
        "shot_06_f4_final_1797729769235.jpg",
        "shot_06_frame5_1797729720441.jpg",
        "shot_06_frame6_v2_1797729733803.jpg",
    ],
    12: [
        "desert_battle_frame_2_v2_1797729816797.jpg",
        "shot_12_frame3_v3_1797729837326.jpg",
        "shot_12_frame_4_v3_1797729857586.jpg",
        "desert_battle_frame_5_v2_1797729814789.jpg",
        "shot_12_frame_6_v3_1797729827262.jpg",
    ],
    18: [
        "shot_18_frame2_v3_1797729863324.jpg",
        "shot_18_frame3_v3_1797729847633.jpg",
        "cavalry_charge_frame4_final_1797729874146.jpg",
        "shot_18_frame5_v3_1797729872741.jpg",
        "shot_18_frame6_v3_1797729859490.jpg",
    ],
    20: [
        "shot_20_frame2_v3_1797729932283.jpg",
        "shot_20_frame_3_v3_1797729942333.jpg",
        "shot_20_frame_4_v3_1797729954589.jpg",
        "shot_20_frame5_v3_1797729916602.jpg",
        "shot_20_frame6_v2_1797729902685.jpg",
    ],
    21: [
        "shot_21_frame2_v2_1797690731367.jpg",
        "shot_21_frame3_1797690718506.jpg",
        "shot_21_f4_v3_1797729792243.jpg",
        "shot_21_frame_5_1797729718121.jpg",
        "shot_21_frame6_1797729714992.jpg",
    ],
    25: [
        "shot_25_frame2_1797729893809.jpg",
        "beach_awakening_frame_3_1797729884682.jpg",
        "shot_25_frame4_v2_1797729907046.jpg",
        "beach_awakening_frame5_1797729886467.jpg",
        "shot_25_frame6_v2_1797729913132.jpg",
    ],
    27: [
        "shot_27_frame2_v3_1797729951159.jpg",
        "shot_27_frame_3_final_1797729987751.jpg",
        "shot_27_frame4_v2_1797729923402.jpg",
        "shot_27_frame6_v2_1797729933551.jpg",
        "shot_27_frame5_v3_1797729988043.jpg",
    ],
}


def stabilize_frame(base_img: Image.Image, next_img: Image.Image, low_thr: float = 9.0, high_thr: float = 24.0) -> Image.Image:
    """Keep static background pixels locked to Frame 1 to eliminate subtle compression noise shimmer,
    while smoothly preserving all character/flame/wave/chime/wing motion."""
    b = np.asarray(base_img, dtype=np.float32)
    n = np.asarray(next_img, dtype=np.float32)
    diff = np.max(np.abs(n - b), axis=2)
    mask = np.clip((diff - low_thr) / (high_thr - low_thr), 0.0, 1.0)
    mask_img = Image.fromarray((mask * 255.0).astype(np.uint8), mode="L")
    mask_img = mask_img.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(radius=2.2))
    alpha = np.asarray(mask_img, dtype=np.float32)[..., None] / 255.0
    blended = np.clip(b * (1.0 - alpha) + n * alpha, 0, 255).astype(np.uint8)
    return Image.fromarray(blended, mode="RGB")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    total_bytes = 0
    count = 0
    for sid, files in ANIM_SOURCES.items():
        base_path = BASE_DIR / f"shot_{sid:02d}.png"
        base = Image.open(base_path).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
        shot_bytes = 0
        for f_idx, fname in enumerate(files, start=2):
            src = BRAIN / fname
            if not src.exists():
                raise FileNotFoundError(f"Missing generated frame for shot {sid:02d} f{f_idx}: {src}")
            raw = Image.open(src).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
            stab = stabilize_frame(base, raw)
            out_path = OUT_DIR / f"shot_{sid:02d}_f{f_idx}.jpg"
            stab.save(out_path, format="JPEG", quality=92, optimize=True)
            sz = out_path.stat().st_size
            shot_bytes += sz
            total_bytes += sz
            count += 1
        print(f"Shot {sid:02d}: packaged 5 progressive frames (f2..f6), {shot_bytes / 1024:.1f} KB")
    print(f"Total packaged: {count} frames ({total_bytes / 1024 / 1024:.2f} MB) -> {OUT_DIR.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
