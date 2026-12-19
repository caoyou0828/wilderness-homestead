"""Standalone Python desktop cinema player for the 27-shot prologue mini-movie.

Run directly without modifying or launching Godot:
    python tools/watch_intro_27.py

Controls:
  Click / Space / Enter / Right / D : Reveal full text -> Next shot
  Left / A                          : Previous shot
  P                                 : Pause / Resume auto-play mini-movie
  R                                 : Replay from Shot 01
  Esc                               : Close player
"""
from __future__ import annotations

import json
import math
import random
import tkinter as tk
from pathlib import Path
from PIL import Image, ImageTk

ROOT = Path(__file__).resolve().parents[1]
DIR_27 = ROOT / "docs" / "intro-27"
VIEW_W, VIEW_H = 800, 450
FPS_MS = 33

CHAPTERS = [
    (0, "一·海难", 0),
    (1, "二·安家", 5),
    (2, "三·群岛战", 9),
    (3, "四·亡灵岛", 16),
    (4, "五·梦醒", 23),
    (5, "六·启程", 25),
]


class Prologue27Player:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("《裂雾群岛漂流录》27 幕完整序章微电影 · 独立预览播放器")
        self.root.geometry("930x695")
        self.root.minsize(880, 660)
        self.root.configure(bg="#111826")

        manifest_path = DIR_27 / "storyboard.json"
        if not manifest_path.exists():
            raise FileNotFoundError(f"Missing {manifest_path}. Run `python tools/build_intro_27.py` first.")
        self.shots: list[dict] = json.loads(manifest_path.read_text(encoding="utf-8"))
        self.photo_cache: dict[int, ImageTk.PhotoImage] = {}

        self.idx = 0
        self.elapsed = 0.0
        self.reveal = 0.0
        self.auto_play = True
        self.finished = False
        self.particles: list[dict] = []

        self._build_ui()
        self._bind_events()
        self._show_shot(0)
        self._tick()

    def _get_photo(self, i: int) -> ImageTk.PhotoImage:
        if i not in self.photo_cache:
            im = Image.open(DIR_27 / self.shots[i]["file"]).convert("RGB")
            im = im.resize((848, 477), Image.Resampling.LANCZOS)
            self.photo_cache[i] = ImageTk.PhotoImage(im)
        return self.photo_cache[i]

    def _build_ui(self) -> None:
        self.outer = tk.Frame(self.root, bg="#111826")
        self.outer.pack(fill="both", expand=True)

        border = tk.Frame(self.outer, bg="#e8b25d", padx=3, pady=3)
        border.place(relx=0.5, rely=0.5, anchor="center")

        self.frame = tk.Frame(border, bg="#2e1d19", padx=16, pady=12)
        self.frame.pack()

        # Header
        header = tk.Frame(self.frame, bg="#2e1d19")
        header.pack(fill="x", pady=(0, 8))

        self.chapter_lbl = tk.Label(
            header, text="", bg="#2e1d19", fg="#ffe082",
            font=("Microsoft YaHei UI", 13, "bold"),
        )
        self.chapter_lbl.pack(side="left")

        self.count_lbl = tk.Label(
            header, text="", bg="#473028", fg="#d9c3a3", padx=8, pady=2,
            font=("Microsoft YaHei UI", 9),
        )
        self.count_lbl.pack(side="left", padx=(10, 0))

        tk.Button(
            header, text="关闭 [Esc]", command=self.root.destroy,
            bg="#3a2b25", fg="#fff0d1", relief="solid", bd=1,
            padx=9, pady=2, font=("Microsoft YaHei UI", 9), cursor="hand2",
        ).pack(side="right")

        tk.Button(
            header, text="重播 [R]", command=lambda: self._show_shot(0),
            bg="#3a2b25", fg="#fff0d1", relief="solid", bd=1,
            padx=9, pady=2, font=("Microsoft YaHei UI", 9), cursor="hand2",
        ).pack(side="right", padx=(0, 6))

        self.auto_btn = tk.Button(
            header, text="自动连播：开 [P]", command=self._toggle_auto,
            bg="#2f6848", fg="#fff4db", relief="solid", bd=1,
            padx=10, pady=2, font=("Microsoft YaHei UI", 9, "bold"), cursor="hand2",
        )
        self.auto_btn.pack(side="right", padx=(0, 6))

        # 6-Chapter quick-jump bar
        ch_row = tk.Frame(self.frame, bg="#2e1d19")
        ch_row.pack(fill="x", pady=(0, 8))
        self.ch_btns: list[tk.Button] = []
        for _ci, cname, start_idx in CHAPTERS:
            b = tk.Button(
                ch_row, text=cname, command=lambda s=start_idx: self._show_shot(s),
                bg="#3b2822", fg="#d4bfa3", relief="solid", bd=1,
                pady=2, font=("Microsoft YaHei UI", 9), cursor="hand2",
            )
            b.pack(side="left", fill="x", expand=True, padx=2)
            self.ch_btns.append(b)

        # 16:9 Cinema viewport
        vp_wrap = tk.Frame(self.frame, bg="#e8b25d", padx=2, pady=2)
        vp_wrap.pack()
        self.canvas = tk.Canvas(
            vp_wrap, width=VIEW_W, height=VIEW_H,
            bg="#090c14", highlightthickness=0, cursor="hand2",
        )
        self.canvas.pack()

        # Subtitle box
        txt_wrap = tk.Frame(self.frame, bg="#a87442", padx=2, pady=2)
        txt_wrap.pack(fill="x", pady=(8, 8))
        self.text_lbl = tk.Label(
            txt_wrap, text="", bg="#1c1310", fg="#fff4db",
            height=2, justify="center", wraplength=770,
            font=("Microsoft YaHei UI", 12), cursor="hand2",
        )
        self.text_lbl.pack(fill="x", pady=4)

        # Footer
        footer = tk.Frame(self.frame, bg="#2e1d19")
        footer.pack(fill="x")

        self.prev_btn = tk.Button(
            footer, text="← 上一幕", command=self._go_prev,
            bg="#3a2b25", fg="#fff0d1", relief="solid", bd=1,
            width=11, pady=4, font=("Microsoft YaHei UI", 10), cursor="hand2",
        )
        self.prev_btn.pack(side="left")

        self.timeline = tk.Canvas(footer, width=520, height=24, bg="#2e1d19", highlightthickness=0, cursor="hand2")
        self.timeline.pack(side="left", expand=True, padx=8)
        self.timeline.bind("<Button-1>", self._on_timeline_click)

        self.next_btn = tk.Button(
            footer, text="下一幕 [空格] →", command=lambda: self._advance(True),
            bg="#5c3a25", fg="#fff4db", relief="solid", bd=1,
            width=18, pady=4, font=("Microsoft YaHei UI", 10, "bold"), cursor="hand2",
        )
        self.next_btn.pack(side="right")

    def _bind_events(self) -> None:
        self.canvas.bind("<Button-1>", lambda _e: self._advance(True))
        self.text_lbl.bind("<Button-1>", lambda _e: self._advance(True))
        self.root.bind("<space>", lambda _e: self._advance(True))
        self.root.bind("<Return>", lambda _e: self._advance(True))
        self.root.bind("<Right>", lambda _e: self._advance(True))
        self.root.bind("d", lambda _e: self._advance(True))
        self.root.bind("<Left>", lambda _e: self._go_prev())
        self.root.bind("a", lambda _e: self._go_prev())
        self.root.bind("p", lambda _e: self._toggle_auto())
        self.root.bind("r", lambda _e: self._show_shot(0))
        self.root.bind("<Escape>", lambda _e: self.root.destroy())

    def _toggle_auto(self) -> None:
        self.auto_play = not self.auto_play
        self.auto_btn.configure(
            text="自动连播：开 [P]" if self.auto_play else "自动连播：暂停 [P]",
            bg="#2f6848" if self.auto_play else "#5c3a25",
        )

    def _on_timeline_click(self, ev: tk.Event) -> None:
        w = max(1, self.timeline.winfo_width())
        target = int((ev.x / w) * len(self.shots))
        self._show_shot(target)

    def _seed_particles(self, fx: str) -> None:
        rng = random.Random(900 + self.idx * 53)
        n = 22 if fx in ("rain", "snow", "sand", "vortex", "boss_clash") else 12
        self.particles = [
            {
                "x": rng.uniform(0, VIEW_W),
                "y": rng.uniform(0, VIEW_H),
                "vx": 75.0 if fx == "sand" else (-24.0 if fx == "rain" else rng.uniform(-16, 16)),
                "vy": 220.0 if fx == "rain" else (36.0 if fx == "snow" else rng.uniform(-18, 10)),
                "s": rng.randint(2, 4),
                "p": rng.uniform(0, math.tau),
            }
            for _ in range(n)
        ]

    def _show_shot(self, i: int) -> None:
        self.finished = False
        self.idx = max(0, min(len(self.shots) - 1, i))
        self.elapsed = 0.0
        self.reveal = 0.0
        s = self.shots[self.idx]

        self.root.configure(bg=s["bg"])
        self.outer.configure(bg=s["bg"])
        self.chapter_lbl.configure(text=f"{s['chapter']}  ·  {s['title']}", fg=s["accent"])
        self.count_lbl.configure(text=f"镜头 {s['id']:02d} / {len(self.shots)}")
        self.text_lbl.configure(text="")
        self.prev_btn.configure(state="disabled" if self.idx == 0 else "normal")
        if self.idx == len(self.shots) - 1:
            self.next_btn.configure(text="踏上翠汐初岛 [空格]", bg="#2f6848")
        else:
            self.next_btn.configure(text="下一幕 [空格] →", bg="#5c3a25")

        for ci, b in enumerate(self.ch_btns):
            active = (ci == s["chapter_idx"])
            b.configure(bg="#6e4b2e" if active else "#3b2822", fg="#ffe082" if active else "#d4bfa3")

        self._seed_particles(s["fx"])
        self._draw_timeline()

    def _draw_timeline(self) -> None:
        self.timeline.delete("all")
        n = len(self.shots)
        seg_w = 512.0 / n
        for i in range(n):
            x0 = 4 + i * seg_w + 1
            x1 = 4 + (i + 1) * seg_w - 1
            if i == self.idx:
                self.timeline.create_rectangle(x0, 7, x1, 17, fill="#ffe082", outline="")
            elif i < self.idx:
                self.timeline.create_rectangle(x0, 9, x1, 15, fill="#b8894a", outline="")
            else:
                self.timeline.create_rectangle(x0, 9, x1, 15, fill="#594137", outline="")

    def _go_prev(self) -> None:
        if self.finished:
            self._show_shot(len(self.shots) - 1)
        elif self.idx > 0:
            self._show_shot(self.idx - 1)

    def _advance(self, manual: bool = True) -> None:
        if self.finished:
            self._show_shot(0)
            return
        full = self.shots[self.idx]["text"]
        if manual and self.reveal < len(full):
            self.reveal = float(len(full))
            self.text_lbl.configure(text=full)
            return
        if self.idx < len(self.shots) - 1:
            self._show_shot(self.idx + 1)
        else:
            self.finished = True
            self.canvas.delete("all")
            self.canvas.create_rectangle(0, 0, VIEW_W, VIEW_H, fill="#faf0d1", outline="")
            self.canvas.create_text(
                VIEW_W // 2, VIEW_H // 2 - 22,
                text="翠 汐 初 岛 · 第 1 天 清 晨",
                fill="#3d2520", font=("Microsoft YaHei UI", 22, "bold"),
            )
            self.canvas.create_text(
                VIEW_W // 2, VIEW_H // 2 + 24,
                text="27 幕完整序章微电影放映完毕（未改动游戏内部文件）\n按空格或点击画面可重看，按 Esc 退出",
                fill="#6b4a3d", justify="center", font=("Microsoft YaHei UI", 11),
            )
            self.text_lbl.configure(text="如果那不是一场寻常的梦……那就从此刻起，亲手开启真正的探险吧！")
            self.next_btn.configure(text="从第 1 幕重看 [空格]", bg="#2f6848")

    def _tick(self) -> None:
        dt = FPS_MS / 1000.0
        if not self.finished:
            s = self.shots[self.idx]
            if self.auto_play:
                self.elapsed += dt
            full = s["text"]
            if self.reveal < len(full):
                self.reveal = min(float(len(full)), self.reveal + dt * 32.0)
                self.text_lbl.configure(text=full[: int(self.reveal)])

            self.canvas.delete("all")
            prog = min(1.0, self.elapsed / max(3.5, float(s["dur"]) * 1.3))
            px = (s["pan"][0][0] + (s["pan"][1][0] - s["pan"][0][0]) * prog) * 8.0
            py = (s["pan"][0][1] + (s["pan"][1][1] - s["pan"][0][1]) * prog) * 4.5
            ox = round((VIEW_W - 848) * 0.5 + px)
            oy = round((VIEW_H - 477) * 0.5 + py)
            self.canvas.create_image(ox, oy, anchor="nw", image=self._get_photo(self.idx))

            fx = s["fx"]
            pcol = "#d89eff" if fx in ("vortex", "violet_mist", "battle_violet") else "#ffca66" if fx in ("battle_gold", "embers") else "#84ffff" if fx == "spores" else "#eef8ff" if fx == "snow" else "#fff5cc"
            for p in self.particles:
                p["x"] = (p["x"] + p["vx"] * dt) % VIEW_W
                p["y"] = (p["y"] + p["vy"] * dt) % VIEW_H
                x0, y0, sz = round(p["x"]), round(p["y"]), p["s"]
                if fx == "rain":
                    self.canvas.create_line(x0, y0, x0 - 3, y0 + 10, fill="#a8d2f0", width=1)
                else:
                    self.canvas.create_rectangle(x0, y0, x0 + sz, y0 + sz, fill=pcol, outline="")

            if self.auto_play:
                pct = min(1.0, self.elapsed / float(s["dur"]))
                self.canvas.create_rectangle(0, VIEW_H - 4, VIEW_W, VIEW_H, fill="#120d0c", outline="")
                self.canvas.create_rectangle(0, VIEW_H - 4, round(VIEW_W * pct), VIEW_H, fill="#ffe082", outline="")
                if self.elapsed >= float(s["dur"]):
                    self._advance(False)
            else:
                self.canvas.create_rectangle(10, 10, 186, 34, fill="#1a1210", outline="#e8b25d")
                self.canvas.create_text(98, 22, text="⏸ 已暂停（按 P 继续）", fill="#ffe082", font=("Microsoft YaHei UI", 9))

        self.root.after(FPS_MS, self._tick)


def main() -> None:
    root = tk.Tk()
    Prologue27Player(root)
    root.mainloop()


if __name__ == "__main__":
    main()
