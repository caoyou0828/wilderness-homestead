"""Bespoke charming pixel-art sprites (48x40, 4 poses) for all 28 animals:
  frame 0, 1: crisp walking/flapping stride (pronounced limb scissor & body bob)
  frame 2:    grazing / pecking / foraging (head lowered to grass/seeds)
  frame 3:    curled-up / lying-down sleeping (legs tucked, peaceful closed eyes)
"""
import pixel_art as P

OUT = "33202d"
INK = "201824"
_BODY_ONLY = False


def _rgb(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _hex(r, g, b):
    return "%02x%02x%02x" % (max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b))))


def shade(h, f):
    r, g, b = _rgb(h)
    return _hex(r * f, g * f, b * f)


def mix(h1, h2, t):
    r1, g1, b1 = _rgb(h1)
    r2, g2, b2 = _rgb(h2)
    return _hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)


def px(x, y, c):
    if 0 <= int(x) < P.im.width and 0 <= int(y) < P.im.height:
        P.draw.point((int(x), int(y)), fill="#" + c)


def rect(x, y, w, h, c):
    if w > 0 and h > 0:
        P.draw.rectangle((int(x), int(y), int(x + w - 1), int(y + h - 1)), fill="#" + c)


def ell(cx, cy, rx, ry, c, out=OUT, hi=None, sh=None):
    if out:
        P.draw.ellipse((cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1), fill="#" + out)
    P.draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill="#" + (sh or shade(c, 0.78)))
    P.draw.ellipse((cx - rx + 0.2, cy - ry + 0.2, cx + rx - 0.8, cy + ry - 1.2), fill="#" + c)
    if hi:
        P.draw.ellipse((cx - rx * 0.55, cy - ry * 0.72, cx + rx * 0.3, cy - ry * 0.15), fill="#" + hi)


def seg(x1, y1, x2, y2, w, c, out=OUT):
    if out:
        P.draw.line((x1, y1, x2, y2), fill="#" + out, width=w + 2)
    P.draw.line((x1, y1, x2, y2), fill="#" + c, width=w)


def pgon(pts, c, out=OUT):
    if out:
        P.draw.polygon(pts, fill="#" + c, outline="#" + out)
    else:
        P.draw.polygon(pts, fill="#" + c)


def outlined_poly(pts, fill_c, out_c=OUT, width=2):
    P.draw.line(list(pts) + [pts[0]], fill="#" + out_c, width=width, joint="curve")
    P.draw.polygon(pts, fill="#" + fill_c)


def eye(x, y, col=INK, glint="fffdf0", closed=False):
    if closed:
        rect(x, y + 1, 3, 1, INK)
        return
    rect(x, y, 2, 2, col)
    px(x, y, glint)


def grass_tuft(cx, cy):
    # cute nibbled grass blades right at the mouth in grazing pose
    P.draw.line((cx - 2, cy + 2, cx - 4, cy - 2), fill="#4a9e4a", width=1)
    P.draw.line((cx, cy + 2, cx, cy - 3), fill="#6ec45e", width=1)
    P.draw.line((cx + 2, cy + 2, cx + 4, cy - 2), fill="#4a9e4a", width=1)


def auto_outline(img, out_hex=OUT):
    w, h = img.size
    src = img.load()
    oc = (*_rgb(out_hex), 255)
    todo = []
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        todo.append((x, y))
                        break
    for x, y in todo:
        src[x, y] = oc


def foot(cx, cy, w, col, web=False):
    rect(cx - w // 2, cy, w, 2, col)
    if web:
        px(cx - w // 2 - 1, cy + 1, col)
        px(cx + w // 2 + 1, cy + 1, col)


def q_leg(tx, ty, bx, by, w, col, hoof_c, far=False, lift=0):
    if _BODY_ONLY:
        return
    lc = shade(col, 0.66) if far else col
    hc = shade(hoof_c, 0.72) if far else hoof_c
    by2 = by - lift
    mx = (tx + bx) / 2.0 + (1.4 if bx > tx else -1.2)
    my = (ty + by2) / 2.0 - lift * 0.4
    P.draw.line((tx, ty, mx, my, bx, by2), fill="#" + lc, width=w)
    rect(bx - w // 2, by2 - 1, w + (1 if w <= 2 else 0), 2, hc)


def tucked_paw(cx, cy, col, hoof_c):
    ell(cx, cy, 3.0, 1.8, shade(col, 0.88), out=None)
    rect(cx + 1, cy, 2, 2, hoof_c)


# ==================== 1. 家禽与鸟类 (hen, silkie, duck, goose, pheasant) ====================

def draw_chicken(frame, silkie=False):
    body = "e89b4b" if silkie else "fff4dc"
    b_sh = "c4732e" if silkie else "e3cba3"
    b_hi = "ffc882" if silkie else "ffffff"
    wing = "c77a32" if silkie else "e8d4b5"
    comb = "d93a32" if silkie else "e8463e"
    leg = "c98d2f" if silkie else "e69b35"
    if frame == 3:
        # 趴窝睡觉：圆滚滚贴地收爪闭眼
        if silkie:
            pgon([(14, 29), (6, 23), (10, 31), (15, 33)], "267c8a", out=None)
        else:
            pgon([(14, 29), (8, 25), (12, 32)], b_sh, out=None)
        ell(23, 30, 10.0, 5.8, body, out=None, hi=b_hi, sh=b_sh)
        ell(22, 30.5, 6.2, 3.4, wing, out=None, hi=mix(wing, b_hi, 0.4), sh=shade(wing, 0.78))
        ell(32, 27, 4.6, 4.4, body, out=None, hi=b_hi, sh=b_sh)
        for i, h_off in enumerate((0, -1, 0)):
            ell(30 + i * 2.0, 22.5 + h_off, 1.5, 1.8, comb, out=None)
        pgon([(36, 27.5), (40, 28.5), (36, 29.5)], "f7b538", out=None)
        eye(32.5, 26.2, closed=True)
        return
    if frame == 2:
        # 低头啄食：身子前倾、脖子下探啄地上的草籽
        seg(19, 29, 19, 35, 2, shade(leg, 0.8), out=None)
        foot(19, 35, 4, shade(leg, 0.8))
        seg(25, 29, 25, 35, 2, leg, out=None)
        foot(25, 35, 4, leg)
        if silkie:
            pgon([(16, 21), (7, 13), (10, 19), (6, 20), (14, 24)], "267c8a", out=None)
            pgon([(15, 21), (8, 14), (12, 19)], "3fa9a8", out=None)
        else:
            pgon([(16, 21), (9, 14), (12, 20), (15, 24)], b_sh, out=None)
        ell(22, 25, 9.0, 5.8, body, out=None, hi=b_hi, sh=b_sh)
        ell(21, 25, 5.6, 3.4, wing, out=None, hi=mix(wing, b_hi, 0.45), sh=shade(wing, 0.78))
        # lowered neck & head pecking ground
        ell(30, 27, 4.8, 4.4, body, out=None, hi=b_hi, sh=b_sh)
        ell(35, 30, 4.2, 4.0, body, out=None, hi=b_hi, sh=b_sh)
        for i in range(3):
            ell(34 + i * 1.8, 25.5, 1.5, 1.8, comb, out=None)
        pgon([(38, 32), (42, 35), (36, 34)], "f7b538", out=None)
        eye(35.5, 29.0)
        grass_tuft(41, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(20, 29, 20 + s, 35 - l1, 2, shade(leg, 0.8), out=None)
        foot(20 + s, 35 - l1, 4, shade(leg, 0.8))
        seg(26, 29, 26 - s, 35 - l2, 2, leg, out=None)
        foot(26 - s, 35 - l2, 4, leg)
    if silkie:
        outlined_poly([(15, 22 - bob), (6, 15 - bob), (9, 20 - bob), (5, 21 - bob), (11, 25 - bob), (16, 26 - bob)], "267c8a", out_c=OUT, width=1)
        pgon([(15, 22 - bob), (7, 16 - bob), (11, 21 - bob), (16, 24 - bob)], "3fa9a8", out=None)
        pgon([(14, 24 - bob), (6, 21 - bob), (12, 25 - bob)], "1d5c69", out=None)
    else:
        pgon([(15, 22 - bob), (8, 16 - bob), (11, 22 - bob), (7, 24 - bob), (15, 26 - bob)], shade(b_sh, 0.9), out=None)
        pgon([(14, 21 - bob), (9, 17 - bob), (12, 22 - bob)], body, out=None)
    ell(22, 25 - bob, 9, 6, body, out=None, hi=b_hi, sh=b_sh)
    ell(28, 21 - bob, 5.5, 5.5, body, out=None, hi=b_hi, sh=b_sh)
    ell(31, 16 - bob, 4.8, 4.6, body, out=None, hi=b_hi, sh=b_sh)
    for i, h_off in enumerate((0, -1, 0)):
        ell(29 + i * 2.2, 11 + h_off - bob, 1.8, 2.2, comb, out=None, hi="ff7a6b", sh="a62621")
    ell(34, 20 - bob, 1.6, 2.2, comb, out=None, sh="a62621")
    pgon([(35, 16 - bob), (40, 17.5 - bob), (35, 19 - bob)], "f7b538", out=None)
    px(37, 17 - bob, "ffe58f")
    eye(32, 15 - bob)
    px(30, 18 - bob, "f5b0a4")
    ell(21, 25 - bob + (1 if frame else 0), 5.8, 3.6, wing, out=None, hi=mix(wing, b_hi, 0.45), sh=shade(wing, 0.78))


def draw_duck(frame):
    leg = "e0822b"
    if frame == 3:
        pgon([(12, 30), (7, 26), (11, 33)], "e6e1d3", out=None)
        ell(22, 31, 10.5, 5.6, "d9d4c7", out=None, hi="f7f5ee", sh="a69f92")
        ell(21, 30.5, 6.2, 3.2, "9c8f7d", out=None, hi="bfb29e", sh="73685a")
        rect(19, 30, 4, 2, "2f8fa8")
        ell(31, 26.5, 5.0, 4.4, "277a58", out=None, hi="48ba83", sh="174f38")
        ell(37, 28, 3.6, 1.6, "f2a93b", out=None, hi="ffd770")
        eye(31.5, 25.5, closed=True)
        return
    if frame == 2:
        seg(19, 29, 19, 35, 2, shade(leg, 0.8), out=None)
        foot(19, 35, 5, shade(leg, 0.8), web=True)
        seg(25, 29, 25, 35, 2, leg, out=None)
        foot(25, 35, 5, leg, web=True)
        pgon([(13, 22), (7, 17), (11, 24)], "e6e1d3", out=None)
        ell(21, 25.5, 10.0, 5.8, "d9d4c7", out=None, hi="f7f5ee", sh="a69f92")
        ell(20, 25, 6.2, 3.4, "9c8f7d", out=None, hi="bfb29e")
        rect(18, 25, 4, 2, "2f8fa8")
        P.draw.line((29, 25, 34, 30), fill="#ffffff", width=4)
        ell(35, 30, 4.6, 4.0, "277a58", out=None, hi="48ba83", sh="174f38")
        ell(40, 33, 3.4, 1.6, "f2a93b", out=None, hi="ffd770")
        eye(35.5, 29.0)
        grass_tuft(42, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(19, 29, 19 + s, 35 - l1, 2, shade(leg, 0.8), out=None)
        foot(19 + s, 35 - l1, 5, shade(leg, 0.8), web=True)
        seg(25, 29, 25 - s, 35 - l2, 2, leg, out=None)
        foot(25 - s, 35 - l2, 5, leg, web=True)
    pgon([(13, 24 - bob), (7, 19 - bob), (11, 26 - bob), (15, 27 - bob)], "e6e1d3", out=None)
    ell(22, 26 - bob, 10.5, 6.2, "d9d4c7", out=None, hi="f7f5ee", sh="a69f92")
    ell(21, 25.5 - bob, 6.5, 3.8, "9c8f7d", out=None, hi="bfb29e", sh="73685a")
    rect(19, 25 - bob, 4, 2, "2f8fa8")
    px(19, 25 - bob, "69d4eb")
    rect(28, 17 - bob, 5, 7, "d9d4c7")
    rect(28, 19 - bob, 5, 2, "ffffff")
    ell(31, 14 - bob, 5.2, 4.6, "277a58", out=None, hi="48ba83", sh="174f38")
    ell(37.5, 15.5 - bob, 4.0, 1.8, "f2a93b", out=None, hi="ffd770", sh="c7771e")
    px(38, 15 - bob, "9c5814")
    eye(32, 13 - bob)


def draw_goose(frame):
    leg = "de7326"
    if frame == 3:
        pgon([(11, 30), (6, 27), (10, 33)], "ebe5d6", out=None)
        ell(22, 31, 11.2, 5.8, "fffaf0", out=None, hi="ffffff", sh="cfc5b4")
        ell(21, 30.5, 6.6, 3.4, "e6dfd1", out=None, hi="ffffff", sh="bfb5a3")
        ell(32, 26, 4.6, 4.0, "fffaf0", out=None, hi="ffffff", sh="d6cdc0")
        pgon([(35.5, 26), (41, 27.5), (35.5, 28.5)], "f08c2e", out=None)
        eye(32.5, 25, closed=True)
        return
    if frame == 2:
        seg(19, 29, 19, 35, 2, shade(leg, 0.8), out=None)
        foot(19, 35, 6, shade(leg, 0.8), web=True)
        seg(25, 29, 25, 35, 2, leg, out=None)
        foot(25, 35, 6, leg, web=True)
        pgon([(12, 23), (6, 19), (11, 27)], "ebe5d6", out=None)
        ell(20, 26, 10.8, 6.4, "fffaf0", out=None, hi="ffffff", sh="cfc5b4")
        ell(19, 25, 6.5, 3.6, "e6dfd1", out=None, hi="ffffff")
        P.draw.line((28, 25, 34, 28, 37, 31), fill="#fffaf0", width=5)
        ell(37.5, 31, 4.2, 3.8, "fffaf0", out=None, hi="ffffff", sh="d6cdc0")
        pgon([(40, 32), (44, 35), (39, 34.5)], "f08c2e", out=None)
        eye(37.5, 30.0)
        grass_tuft(43, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(19, 29, 19 + s, 35 - l1, 2, shade(leg, 0.8), out=None)
        foot(19 + s, 35 - l1, 6, shade(leg, 0.8), web=True)
        seg(25, 29, 25 - s, 35 - l2, 2, leg, out=None)
        foot(25 - s, 35 - l2, 6, leg, web=True)
    pgon([(12, 24 - bob), (6, 20 - bob), (11, 28 - bob)], "ebe5d6", out=None)
    ell(21, 26 - bob, 11.2, 6.8, "fffaf0", out=None, hi="ffffff", sh="cfc5b4")
    ell(20, 25 - bob, 6.8, 3.8, "e6dfd1", out=None, hi="ffffff", sh="bfb5a3")
    P.draw.line((28, 25 - bob, 30, 17 - bob, 31, 10 - bob), fill="#fffaf0", width=6)
    P.draw.line((28, 24 - bob, 29, 16 - bob, 30, 10 - bob), fill="#e6dfd1", width=2)
    ell(31.5, 9.5 - bob, 4.8, 4.2, "fffaf0", out=None, hi="ffffff", sh="d6cdc0")
    ell(35, 7.8 - bob, 1.8, 1.5, "e66a22", out=None, hi="ff9955")
    pgon([(35, 9.0 - bob), (42, 11.0 - bob), (35, 12.2 - bob)], "f08c2e", out=None)
    px(37, 10 - bob, "ffd275")
    eye(32, 8.5 - bob)


def draw_pheasant(frame):
    leg = "b56835"
    if frame == 3:
        pgon([(15, 31), (4, 28), (14, 34)], "b87236", out=None)
        ell(24, 31, 9.2, 5.4, "b34b2b", out=None, hi="e07843", sh="752d19")
        ell(23, 31, 5.4, 3.0, "8f603b", out=None, hi="c4955e")
        ell(33, 27.5, 4.2, 3.8, "247561", out=None, hi="48bd9c", sh="14473a")
        pgon([(36.5, 27.5), (41, 29), (36.5, 30)], "e8b85a", out=None)
        eye(33.5, 26.8, closed=True)
        return
    if frame == 2:
        seg(21, 29, 21, 35, 2, shade(leg, 0.8), out=None)
        foot(21, 35, 4, shade(leg, 0.8))
        seg(26, 29, 26, 35, 2, leg, out=None)
        foot(26, 35, 4, leg)
        pgon([(17, 23), (2, 14), (6, 20), (13, 25)], "b87236", out=None)
        ell(23, 25, 8.8, 5.5, "b34b2b", out=None, hi="e07843", sh="752d19")
        ell(22, 25, 5.2, 3.2, "8f603b", out=None, hi="c4955e")
        ell(33, 29, 4.2, 3.6, "247561", out=None, hi="48bd9c", sh="14473a")
        ell(34, 29, 2.0, 1.5, "db3e35", out=None)
        pgon([(36.5, 31), (41.5, 34.5), (36, 33)], "e8b85a", out=None)
        eye(33.5, 28.0)
        grass_tuft(41, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(22, 29, 22 + s, 35 - l1, 2, shade(leg, 0.8), out=None)
        foot(22 + s, 35 - l1, 4, shade(leg, 0.8))
        seg(27, 29, 27 - s, 35 - l2, 2, leg, out=None)
        foot(27 - s, 35 - l2, 4, leg)
    lift = -3 if frame else 0
    pgon([(17, 24 - bob), (2, 15 + lift), (5, 21 + lift), (1, 20 + lift), (12, 26 - bob)], "b87236", out=None)
    for k in range(4):
        px(5 + k * 3, 18 + lift + k, "402920")
    pgon([(16, 25 - bob), (3, 22 + lift), (15, 27 - bob)], "d99b52", out=None)
    ell(24, 25 - bob, 8.8, 5.8, "b34b2b", out=None, hi="e07843", sh="752d19")
    ell(23, 25 - bob, 5.5, 3.4, "8f603b", out=None, hi="c4955e", sh="5c3b22")
    ell(31, 18 - bob, 4.5, 4.8, "1d6e5d", out=None, hi="38a88d", sh="12453b")
    rect(28, 21 - bob, 6, 2, "f7f2e4")
    ell(33, 14 - bob, 4.2, 3.8, "247561", out=None, hi="48bd9c", sh="14473a")
    ell(34, 14 - bob, 2.2, 1.8, "db3e35", out=None)
    pgon([(30, 10 - bob), (27, 8 - bob), (32, 11 - bob)], "1f594c", out=None)
    pgon([(36.5, 13.5 - bob), (41.5, 15.0 - bob), (36.5, 16.5 - bob)], "e8b85a", out=None)
    eye(33.5, 13.0 - bob)


# ==================== 2. 猛禽 (owl, falcon) ====================

def draw_owl(frame):
    base = "996c54"
    hi = "c99b7b"
    dark = "634234"
    belly = "f0dec0"
    if frame in (2, 3):
        # 2: 栖息歪头观察；3: 收翅打盹闭眼
        bob = 4 if frame == 3 else 2
        ell(24, 25 + bob, 8.6, 7.6, base, out=None, hi=hi, sh=dark)
        ell(24, 26.5 + bob, 5.6, 5.0, belly, out=None, hi="fff6e6", sh="d1bc9a")
        for side in (-1, 1):
            ell(24 + side * 7.2, 25 + bob, 2.8, 5.6, dark, out=None, hi=base)
            pgon([(24 + side * 4, 13 + bob), (24 + side * 8, 7 + bob), (24 + side * 6.5, 14 + bob)], dark, out=None)
        ell(24, 16 + bob, 7.2, 5.8, base, out=None, hi=hi, sh=dark)
        ell(21, 16.5 + bob, 3.4, 3.2, belly, out=None, hi="fff8eb")
        ell(27, 16.5 + bob, 3.4, 3.2, belly, out=None, hi="fff8eb")
        if frame == 3:
            eye(19.5, 15.5 + bob, closed=True)
            eye(25.5, 15.5 + bob, closed=True)
        else:
            for ex in (19.5, 25.5):
                rect(ex, 15 + bob, 3, 3, "ffbe3b")
                rect(ex + 1, 16 + bob, 2, 2, INK)
                px(ex + 1, 15 + bob, "fffdf0")
        pgon([(22.5, 18 + bob), (25.5, 18 + bob), (24, 21 + bob)], "de8e2d", out=None)
        if frame == 2:
            for tx in (20, 26):
                rect(tx, 33 + bob, 3, 2, "e3a040")
        return
    bob = -1 if frame else 0
    w_tip_y = 26 if frame else 10
    w_mid_y = 22 if frame else 16
    if not _BODY_ONLY:
        for side in (-1, 1):
            cx = 24
            pts = [(cx + side * 6, 18 + bob), (cx + side * 14, w_mid_y + bob),
                   (cx + side * 22, w_tip_y + bob), (cx + side * 19, w_tip_y + (5 if not frame else 3) + bob),
                   (cx + side * 12, w_mid_y + 7 + bob), (cx + side * 5, 27 + bob)]
            pgon(pts, base, out=None)
            pgon([(cx + side * 6, 19 + bob), (cx + side * 14, w_mid_y + 1 + bob),
                  (cx + side * 18, w_tip_y + 2 + bob), (cx + side * 12, w_mid_y + 5 + bob)], hi, out=None)
            for k in range(3):
                px(cx + side * (11 + k * 3), (w_mid_y + w_tip_y) // 2 + 2 + bob, dark)
    pgon([(19, 28 + bob), (24, 34 + bob), (29, 28 + bob)], dark, out=None)
    ell(24, 24 + bob, 8.2, 7.6, base, out=None, hi=hi, sh=dark)
    ell(24, 25.5 + bob, 5.8, 5.2, belly, out=None, hi="fff6e6", sh="d1bc9a")
    for sx, sy in ((21, 24), (24, 26), (27, 24), (22.5, 28), (25.5, 28)):
        rect(sx, sy + bob, 2, 1, "8c614b")
    for side in (-1, 1):
        pgon([(24 + side * 4, 12 + bob), (24 + side * 9, 5 + bob), (24 + side * 7, 13 + bob)], dark, out=None)
    ell(24, 14 + bob, 7.5, 6.2, base, out=None, hi=hi, sh=dark)
    ell(21, 14.5 + bob, 3.6, 3.4, belly, out=None, hi="fff8eb")
    ell(27, 14.5 + bob, 3.6, 3.4, belly, out=None, hi="fff8eb")
    for ex in (19.5, 25.5):
        rect(ex, 13 + bob, 3, 3, "ffbe3b")
        rect(ex + 1, 14 + bob, 2, 2, INK)
        px(ex + 1, 13 + bob, "fffdf0")
    pgon([(22.5, 16 + bob), (25.5, 16 + bob), (24, 19 + bob)], "de8e2d", out=None)
    for tx in (20, 26):
        rect(tx, 31 + bob, 3, 2, "e3a040")


def draw_falcon(frame):
    slate = "455d87"
    hi = "7c9ed4"
    dark = "212f4a"
    cream = "f5e7c4"
    beak = "f09c2b"
    gold = "ffcf33"
    if frame in (2, 3):
        # 2: 昂首收翼雄鹰栖息；3: 闭眼憩息
        bob = 3 if frame == 3 else 1
        # 宽扇尾羽与浅金尾带
        pgon([(17, 28 + bob), (14, 36 + bob), (24, 37 + bob), (34, 36 + bob), (31, 28 + bob)], dark, out=None)
        rect(17, 32 + bob, 14, 2, "e6d19e")
        # 雄壮胸腹与收拢宽翼
        ell(24, 24 + bob, 9.2, 8.0, slate, out=None, hi=hi, sh=dark)
        ell(24, 25.5 + bob, 6.2, 5.8, cream, out=None, hi="fff8e4", sh="c7ae7e")
        for side in (-1, 1):
            pgon([(24 + side * 6, 18 + bob), (24 + side * 11, 22 + bob),
                  (24 + side * 10, 32 + bob), (24 + side * 5, 29 + bob)], dark, out=None)
            pgon([(24 + side * 6, 19 + bob), (24 + side * 10, 22 + bob),
                  (24 + side * 9, 28 + bob), (24 + side * 6, 26 + bob)], slate, out=None)
        # 白色冠羽鹰头与压低凶眉
        pgon([(17, 15 + bob), (14, 11 + bob), (19, 10 + bob), (24, 9 + bob),
              (29, 10 + bob), (34, 11 + bob), (31, 15 + bob), (24, 19 + bob)], cream, out=None)
        ell(24, 14.5 + bob, 6.6, 5.0, cream, out=None, hi="fff9e6", sh="d1ba8c")
        if frame == 3:
            eye(19.5, 14.2 + bob, closed=True)
            eye(26.5, 14.2 + bob, closed=True)
        else:
            for side in (-1, 1):
                rect(24 + side * 3.5 - 1.5, 13.5 + bob, 3, 2, gold)
                px(24 + side * 3.5, 13.8 + bob, INK)
                P.draw.line((24 + side * 1, 13.5 + bob, 24 + side * 6, 11.5 + bob), fill="#" + dark, width=2)
        # 锋利下弯黄金钩喙
        pgon([(21.5, 15 + bob), (26.5, 15 + bob), (24, 21.5 + bob)], beak, out=None)
        px(23.5, 16.5 + bob, "ffe082")
        if frame == 2:
            for tx in (19, 27):
                rect(tx, 33 + bob, 4, 2, beak)
                px(tx, 35 + bob, INK)
                px(tx + 3, 35 + bob, INK)
        return
    # 0/1: 霸气全展双翼（翼尖指状初级飞羽 + 怒眉黄金鹰眼）
    bob = -1 if frame else 0
    w_tip_y = 24 if frame else 4
    w_mid_y = 18 if frame else 10
    for side in (-1, 1):
        cx = 24
        pts = [(cx + side * 6, 18 + bob), (cx + side * 14, w_mid_y + bob),
               (cx + side * 23, w_tip_y + bob), (cx + side * 22, w_tip_y + 4 + bob),
               (cx + side * 20, w_tip_y + (7 if not frame else 5) + bob),
               (cx + side * 14, w_mid_y + 10 + bob), (cx + side * 6, 27 + bob)]
        pgon(pts, slate, out=None)
        pgon([(cx + side * 7, 18 + bob), (cx + side * 14, w_mid_y + 1 + bob),
              (cx + side * 20, w_tip_y + 2 + bob), (cx + side * 13, w_mid_y + 5 + bob)], hi, out=None)
        # 翼尖深色指状飞羽
        for k in range(3):
            P.draw.line((cx + side * (16 + k * 2.5), w_mid_y + 4 + bob,
                         cx + side * (19 + k * 2.0), w_tip_y + 6 + k + bob), fill="#" + dark, width=2)
    # 宽大扇形鹰尾与浅金横带
    pgon([(16, 27 + bob), (13, 35 + bob), (24, 38 + bob), (35, 35 + bob), (32, 27 + bob)], dark, out=None)
    rect(16, 32 + bob, 16, 2, "e6d19e")
    rect(17, 29 + bob, 14, 3, slate)
    # 强壮鹰躯与浅金斑纹胸羽
    ell(24, 22 + bob, 8.8, 7.8, slate, out=None, hi=hi, sh=dark)
    ell(24, 24 + bob, 6.2, 5.8, cream, out=None, hi="fff8e4", sh="c7ae7e")
    for sx, sy in ((21, 23), (26, 23), (23, 26), (25, 26)):
        px(sx, sy + bob, "99754d")
    # 白色炸裂冠羽鹰头
    pgon([(17, 14 + bob), (14, 10 + bob), (19, 8 + bob), (24, 7 + bob),
          (29, 8 + bob), (34, 10 + bob), (31, 14 + bob), (24, 18 + bob)], cream, out=None)
    ell(24, 13 + bob, 6.8, 5.2, cream, out=None, hi="fff9e6", sh="d1ba8c")
    # 倒八字怒眉与锐利金眼
    for side in (-1, 1):
        rect(24 + side * 3.5 - 1.5, 12.2 + bob, 3, 2, gold)
        px(24 + side * 3.5, 12.5 + bob, INK)
        P.draw.line((24 + side * 1, 12.5 + bob, 24 + side * 6.5, 10.2 + bob), fill="#" + dark, width=2)
    # 锋利下弯大钩喙
    pgon([(21.5, 13.8 + bob), (26.5, 13.8 + bob), (24, 20.5 + bob)], beak, out=None)
    px(23.5, 15.2 + bob, "ffe082")
    px(24, 19.5 + bob, "5e2c0e")
    # 强壮黄金利爪
    for tx in (19, 27):
        rect(tx, 30 + bob, 4, 2, beak)
        px(tx, 32 + bob, INK)
        px(tx + 3, 32 + bob, INK)


# ==================== 3. 家畜与大型四足 ====================

def draw_cow(frame):
    if frame == 3:
        # 趴卧反刍/睡觉：四肢折收腹下，闭眼安睡
        seg(10, 30, 7, 34, 2, "4a3438", out=None)
        ell(21, 29, 12.6, 7.2, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
        ell(16, 27, 4.0, 2.8, "3d2e35", out=None)
        ell(24, 31, 3.4, 2.4, "3d2e35", out=None)
        tucked_paw(13, 35, "fff7ea", "4d3838")
        tucked_paw(28, 35, "fff7ea", "4d3838")
        ell(34, 28, 5.8, 5.2, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
        P.draw.line((31, 23, 29, 20, 31, 18), fill="#f2d699", width=2)
        P.draw.line((37, 23, 39, 20, 37, 18), fill="#f2d699", width=2)
        ell(36, 31.5, 4.0, 2.4, "f7b5b5", out=None, hi="ffd6d6", sh="d48a8e")
        eye(33, 27.0, closed=True)
        rect(30, 33, 4, 2, "c74038")
        return
    if frame == 2:
        # 低头吃草
        q_leg(14, 25, 14, 35, 3, "fff6e8", "4d3838", far=True)
        q_leg(27, 25, 27, 35, 3, "fff6e8", "4d3838", far=True)
        seg(10, 21, 6, 28, 2, "4a3438", out=None)
        ell(21, 22, 12, 7.6, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
        ell(18, 29, 3.8, 2.2, "f5b3b8", out=None, sh="cf888f")
        ell(16, 19, 4.0, 3.0, "3d2e35", out=None)
        ell(24, 24, 3.4, 2.6, "3d2e35", out=None)
        q_leg(16, 26, 16, 36, 3, "fff7ea", "4d3838")
        q_leg(28, 26, 28, 36, 3, "fff7ea", "4d3838")
        P.draw.line((30, 22, 35, 29), fill="#fff7ea", width=6)
        ell(36, 29, 5.4, 4.8, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
        P.draw.line((34, 25, 33, 21), fill="#f2d699", width=2)
        P.draw.line((38, 25, 40, 21), fill="#f2d699", width=2)
        ell(39, 32.5, 3.8, 2.4, "f7b5b5", out=None, hi="ffd6d6")
        eye(36, 28.0)
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, "fff6e8", "4d3838", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 3, "fff6e8", "4d3838", far=True, lift=(0 if frame else 2))
    seg(10, 21 - bob, 5, 27 + frame, 2, "4a3438", out=None)
    ell(4.5, 28 + frame, 2, 2.5, "4a3438", out=None)
    ell(21, 22 - bob, 12, 7.8, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
    ell(18, 29 - bob, 3.8, 2.2, "f5b3b8", out=None, sh="cf888f")
    ell(16, 19 - bob, 4.0, 3.0, "3d2e35", out=None)
    ell(24, 24 - bob, 3.4, 2.6, "3d2e35", out=None)
    ell(28, 17 - bob, 2.4, 1.8, "3d2e35", out=None)
    q_leg(16, 26, 16 - s, 36, 3, "fff7ea", "4d3838", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, "fff7ea", "4d3838", lift=(2 if frame else 0))
    ell(33, 18 - bob, 6.2, 5.8, "fff7ea", out=None, hi="ffffff", sh="d6cab8")
    ell(30, 14 - bob, 2.4, 1.8, "3d2e35", out=None)
    P.draw.line((30, 13 - bob, 28, 9 - bob, 30, 7 - bob), fill="#f2d699", width=2)
    P.draw.line((36, 13 - bob, 38, 9 - bob, 36, 7 - bob), fill="#f2d699", width=2)
    ell(28, 16 - bob, 2.4, 1.3, "3d2e35", out=None)
    ell(38, 16 - bob, 2.4, 1.3, "fff7ea", out=None)
    ell(35.5, 21.5 - bob, 4.2, 2.6, "f7b5b5", out=None, hi="ffd6d6", sh="d48a8e")
    px(34, 21.5 - bob, "5c353a")
    px(37, 21.5 - bob, "5c353a")
    eye(32, 16.5 - bob)
    rect(30, 24 - bob, 5, 2, "c74038")
    ell(32.5, 26.5 - bob, 1.6, 1.6, "f5c94d", out=None)


def draw_sheep(frame):
    if frame == 3:
        for cx, cy, rx, ry in ((12, 30, 5.0, 4.6), (17, 26, 5.6, 4.8), (24, 25.5, 6.0, 4.8),
                               (29, 29, 5.2, 4.5), (22, 31, 7.8, 5.0), (15, 32, 5.4, 4.2), (26, 32, 5.4, 4.2)):
            ell(cx, cy, rx, ry, "fff8e8", out=None, hi="ffffff", sh="ded0ba")
        ell(34, 30, 4.8, 4.4, "634840", out=None, hi="826257", sh="45322d")
        ell(34, 26.2, 3.2, 2.0, "fff8e8", out=None, hi="ffffff")
        eye(34.5, 29.5, closed=True)
        return
    if frame == 2:
        q_leg(14, 25, 14, 35, 3, "5c423b", "382927", far=True)
        q_leg(26, 25, 26, 35, 3, "5c423b", "382927", far=True)
        q_leg(17, 26, 17, 36, 3, "694c44", "382927")
        q_leg(28, 26, 28, 36, 3, "694c44", "382927")
        for cx, cy, rx, ry in ((12, 22, 5.2, 5.0), (17, 17.5, 5.6, 5.0), (24, 17.5, 6.0, 5.0),
                               (28, 22, 5.2, 4.6), (22, 23, 7.6, 5.4), (15, 25, 5.5, 4.4), (26, 25, 5.4, 4.4)):
            ell(cx, cy, rx, ry, "fff8e8", out=None, hi="ffffff", sh="ded0ba")
        ell(35, 29.5, 4.6, 4.2, "634840", out=None, hi="826257", sh="45322d")
        ell(34, 25.8, 3.0, 1.8, "fff8e8", out=None)
        eye(35.5, 29.0, glint="fffdf0")
        grass_tuft(40, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, "5c423b", "382927", far=True, lift=(2 if frame else 0))
    q_leg(26, 25, 26 - s, 35, 3, "5c423b", "382927", far=True, lift=(0 if frame else 2))
    q_leg(17, 26, 17 - s, 36, 3, "694c44", "382927", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, "694c44", "382927", lift=(2 if frame else 0))
    for cx, cy, rx, ry in ((12, 22, 5.2, 5.0), (17, 17, 5.6, 5.2), (24, 16.5, 6.0, 5.2),
                           (29, 21, 5.2, 4.8), (22, 23, 7.6, 5.5), (15, 25, 5.5, 4.6), (26, 25, 5.4, 4.5)):
        ell(cx, cy - bob, rx, ry, "fff8e8", out=None, hi="ffffff", sh="ded0ba")
    ell(34, 19.5 - bob, 5.0, 4.6, "634840", out=None, hi="826257", sh="45322d")
    ell(29.5, 18.5 - bob, 2.2, 3.0, "4d3630", out=None)
    ell(34, 15.0 - bob, 3.5, 2.2, "fff8e8", out=None, hi="ffffff")
    eye(34.5, 18.5 - bob, glint="fffdf0")
    px(37.5, 21 - bob, "3b2824")
    px(32.5, 21.5 - bob, "d99a91")


def draw_pig(frame):
    c = "f7a399"
    hi = "ffc7bf"
    sh = "d4756e"
    if frame == 3:
        P.draw.arc((6, 27, 13, 34), 20, 300, fill="#" + sh, width=2)
        ell(22, 30, 12.2, 6.8, c, out=None, hi=hi, sh=sh)
        tucked_paw(14, 35, c, "8c5454")
        tucked_paw(29, 35, c, "8c5454")
        ell(33, 29.5, 5.8, 5.0, c, out=None, hi=hi, sh=sh)
        pgon([(30, 26), (28, 22), (33, 24)], sh, out=None)
        ell(39, 31.5, 3.2, 2.4, "ed8582", out=None, hi="ffb3b0")
        eye(34, 28.5, closed=True)
        return
    if frame == 2:
        q_leg(14, 26, 14, 35, 3, c, "8c5454", far=True)
        q_leg(27, 26, 27, 35, 3, c, "8c5454", far=True)
        P.draw.arc((5, 19, 12, 26), 20, 300, fill="#" + sh, width=2)
        ell(21, 24, 11.4, 7.2, c, out=None, hi=hi, sh=sh)
        q_leg(16, 27, 16, 36, 3, c, "8c5454")
        q_leg(28, 27, 28, 36, 3, c, "8c5454")
        ell(33, 28, 5.8, 5.2, c, out=None, hi=hi, sh=sh)
        pgon([(30, 24), (28, 20), (33, 22)], sh, out=None)
        ell(38.5, 32, 3.4, 2.4, "ed8582", out=None, hi="ffb3b0")
        eye(34, 27.0)
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 26, 14 + s, 35, 3, c, "8c5454", far=True, lift=(2 if frame else 0))
    q_leg(27, 26, 27 - s, 35, 3, c, "8c5454", far=True, lift=(0 if frame else 2))
    P.draw.arc((5, 19 - bob, 12, 26 - bob), 20, 300, fill="#" + sh, width=2)
    ell(21, 24 - bob, 11.5, 7.6, c, out=None, hi=hi, sh=sh)
    q_leg(16, 27, 16 - s, 36, 3, c, "8c5454", lift=(0 if frame else 2))
    q_leg(29, 27, 29 + s, 36, 3, c, "8c5454", lift=(2 if frame else 0))
    ell(32, 20 - bob, 6.4, 5.8, c, out=None, hi=hi, sh=sh)
    pgon([(29, 16 - bob), (27, 11 - bob), (32, 14 - bob)], sh, out=None)
    pgon([(34, 15 - bob), (35, 10 - bob), (38, 15 - bob)], c, out=None)
    ell(38.5, 21.5 - bob, 3.6, 2.8, "ed8582", out=None, hi="ffb3b0", sh="bd5959")
    px(37.5, 21 - bob, "692f32")
    px(40, 21 - bob, "692f32")
    eye(33.5, 18.5 - bob)
    px(31, 22 - bob, "f57c7c")


def draw_goat(frame, wild=False):
    c = "b5957a" if wild else "f0dec2"
    hi = "d6baa0" if wild else "fffaf0"
    sh = "8a6d56" if wild else "ccb493"
    leg_c = "695241" if wild else "b89e82"
    h_col = "80654e" if wild else "dbc59c"
    if frame == 3:
        ell(22, 30, 10.6, 5.8, c, out=None, hi=hi, sh=sh)
        tucked_paw(15, 35, leg_c, "3d2e2b")
        tucked_paw(28, 35, c, "3d2e2b")
        ell(33.5, 27.5, 5.0, 4.2, c, out=None, hi=hi, sh=sh)
        P.draw.line((31, 24, 28, 20, 24, 21), fill="#" + h_col, width=2)
        pgon([(35, 31), (37, 35), (33, 33)], "fff3dc" if not wild else "7d6352", out=None)
        eye(34.5, 26.8, closed=True)
        return
    if frame == 2:
        q_leg(15, 25, 15, 35, 3, leg_c, "3d2e2b", far=True)
        q_leg(26, 25, 26, 35, 3, leg_c, "3d2e2b", far=True)
        pgon([(11, 20), (8, 14), (14, 18)], c, out=None)
        ell(21, 23, 9.8, 5.8, c, out=None, hi=hi, sh=sh)
        q_leg(17, 26, 17, 36, 3, c, "3d2e2b")
        q_leg(28, 26, 28, 36, 3, c, "3d2e2b")
        P.draw.line((28, 23, 35, 29), fill="#" + c, width=6)
        ell(36, 30, 4.8, 4.0, c, out=None, hi=hi, sh=sh)
        P.draw.line((34, 26, 31, 22, 27, 23), fill="#" + h_col, width=2)
        eye(36.5, 29.0)
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(15, 25, 15 + s, 35, 3, leg_c, "3d2e2b", far=True, lift=(2 if frame else 0))
    q_leg(26, 25, 26 - s, 35, 3, leg_c, "3d2e2b", far=True, lift=(0 if frame else 2))
    pgon([(11, 20 - bob), (8, 14 - bob), (14, 18 - bob)], c, out=None)
    ell(21, 23 - bob, 9.8, 6.0, c, out=None, hi=hi, sh=sh)
    q_leg(17, 26, 17 - s, 36, 3, c, "3d2e2b", lift=(0 if frame else 2))
    q_leg(28, 26, 28 + s, 36, 3, c, "3d2e2b", lift=(2 if frame else 0))
    P.draw.line((28, 21 - bob, 31, 14 - bob), fill="#" + c, width=7)
    ell(33.5, 15 - bob, 5.2, 4.4, c, out=None, hi=hi, sh=sh)
    ell(38.5, 16.5 - bob, 2.8, 2.2, c, out=None, sh=sh)
    P.draw.line((31, 11 - bob, 28, 6 - bob, 23, 8 - bob), fill="#" + h_col, width=2)
    P.draw.line((33, 10.5 - bob, 31, 5 - bob, 26, 6 - bob), fill="#" + shade(h_col, 0.85), width=2)
    pgon([(35, 19 - bob), (37, 24 - bob), (33, 21 - bob)], "fff3dc" if not wild else "7d6352", out=None)
    ell(29, 14.5 - bob, 2.6, 1.3, sh, out=None)
    eye(34.5, 13.8 - bob)
    px(40.5, 16.5 - bob, "382824")


def draw_rabbit(frame, wild=False):
    c = "ad8664" if wild else "fff8ea"
    hi = "d1ad88" if wild else "ffffff"
    sh = "7d5d44" if wild else "dfd0ba"
    ear_in = "c98c79" if wild else "f7b5b5"
    if frame == 3:
        # 蜷成毛球兔面包睡觉，双耳向后轻垂
        ell(13, 30, 3.4, 3.0, "f5ede0" if not wild else "ded2be", out=None, hi="ffffff")
        ell(23, 30.5, 9.2, 5.4, c, out=None, hi=hi, sh=sh)
        ell(30.5, 29, 5.4, 4.6, c, out=None, hi=hi, sh=sh)
        ell(25, 25.5, 4.8, 1.8, c, out=None, hi=hi, sh=sh)
        ell(25.5, 25.5, 3.0, 0.9, ear_in, out=None)
        eye(31.5, 28.5, closed=True)
        return
    if frame == 2:
        ell(13, 27, 3.4, 3.2, "f5ede0" if not wild else "ded2be", out=None, hi="ffffff")
        ell(21, 27, 8.2, 5.8, c, out=None, hi=hi, sh=sh)
        ell(18, 32, 4.6, 2.2, sh, out=None, hi=c)
        ell(30, 27.5, 5.4, 4.8, c, out=None, hi=hi, sh=sh)
        for ex in (26.5, 29.5):
            ell(ex, 19.5, 2.0, 5.0, c, out=None, hi=hi, sh=sh)
            ell(ex, 20.0, 1.0, 3.2, ear_in, out=None)
        eye(31.5, 26.5)
        grass_tuft(37, 33)
        return
    hop = -3 if frame else 0
    ell(13, 26 + hop, 3.6, 3.4, "f5ede0" if not wild else "ded2be", out=None, hi="ffffff")
    ell(21, 26 + hop, 8.2, 6.2, c, out=None, hi=hi, sh=sh)
    if not _BODY_ONLY:
        ell(17 - (2 if frame else 0), 32 + (hop if frame else 0), 4.8, 2.4, sh, out=None, hi=c)
        ell(28 + (3 if frame else 0), 32 + (hop if frame else 0), 2.8, 1.8, c, out=None)
    ell(28.5, 21 + hop, 5.8, 5.2, c, out=None, hi=hi, sh=sh)
    for ex, tilt in ((25.5, -2), (29.5, 1)):
        ell(ex + tilt * 0.5, 11.5 + hop, 2.2, 5.8, c, out=None, hi=hi, sh=sh)
        ell(ex + tilt * 0.5, 12.2 + hop, 1.1, 3.8, ear_in, out=None)
    eye(30.5, 19.5 + hop)
    px(33.5, 21.8 + hop, "f28a8a")
    px(28.5, 23 + hop, "f7b2a6")


# ==================== 4. 伙伴 (dog, cat, badger) ====================

def draw_dog(frame):
    c = "cc7a38"
    hi = "eb9f5b"
    sh = "965122"
    chest = "fae4c0"
    if frame == 3:
        # 趴下把下巴枕在前爪上睡觉
        ell(12, 31, 4.2, 2.4, c, out=None, hi=chest)
        ell(22, 30, 10.6, 5.6, c, out=None, hi=hi, sh=sh)
        ell(35, 34, 4.4, 2.0, chest, out=None)
        ell(33, 29, 5.6, 4.8, c, out=None, hi=hi, sh=sh)
        ell(29.5, 30, 2.4, 3.8, "6b3b22", out=None)
        ell(37.5, 30.5, 3.0, 2.0, chest, out=None)
        rect(39, 29.5, 2, 2, INK)
        eye(33.5, 28.0, closed=True)
        rect(28, 32, 5, 2, "db3e35")
        return
    if frame == 2:
        # 低头嗅草丛
        q_leg(14, 25, 14, 35, 3, c, "fae4c0", far=True)
        q_leg(27, 25, 27, 35, 3, c, "fae4c0", far=True)
        seg(11, 21, 6, 15, 3, c, out=None)
        ell(21, 23.5, 10.0, 5.6, c, out=None, hi=hi, sh=sh)
        q_leg(16, 26, 16, 36, 3, c, "fae4c0")
        q_leg(28, 26, 28, 36, 3, c, "fae4c0")
        ell(34, 27, 5.2, 4.6, c, out=None, hi=hi, sh=sh)
        ell(31, 27.5, 2.2, 3.8, "6b3b22", out=None)
        ell(38.5, 30, 3.0, 2.2, chest, out=None)
        rect(40, 29, 2, 2, INK)
        eye(34.5, 26.0)
        grass_tuft(42, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, c, "fae4c0", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 3, c, "fae4c0", far=True, lift=(0 if frame else 2))
    tw = -3 if frame else 0
    seg(11, 21 - bob, 5, 13 + tw, 3, c, out=None)
    seg(9, 19 - bob, 6, 13 + tw, 1, chest, out=None)
    ell(21, 23 - bob, 10.2, 5.8, c, out=None, hi=hi, sh=sh)
    ell(28, 23 - bob, 4.4, 4.4, chest, out=None, hi="fff8eb")
    q_leg(16, 26, 16 - s, 36, 3, c, "fae4c0", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, c, "fae4c0", lift=(2 if frame else 0))
    rect(28, 19 - bob, 6, 2, "db3e35")
    px(31, 21 - bob, "ffd75e")
    ell(32.5, 16 - bob, 5.8, 5.2, c, out=None, hi=hi, sh=sh)
    ell(29, 17 - bob, 2.5, 4.2, "6b3b22", out=None)
    ell(37.5, 17.8 - bob, 3.2, 2.4, chest, out=None, hi="fffaf0")
    rect(39, 16.5 - bob, 2, 2, INK)
    eye(33.5, 14.5 - bob)


def draw_cat(frame):
    c = "ed9d42"
    hi = "ffc670"
    sh = "bf7327"
    st = "8f4919"
    if frame == 3:
        # 蜷缩成圆圆的橘猫甜甜圈睡觉，尾巴环抱身侧
        ell(23, 30.5, 10.2, 5.6, c, out=None, hi=hi, sh=sh)
        for sx in (17, 21, 25):
            rect(sx, 26, 2, 3, st)
        P.draw.arc((15, 29, 34, 37), 0, 170, fill="#" + c, width=3)
        ell(30.5, 29.5, 5.2, 4.4, c, out=None, hi=hi, sh=sh)
        for ex in (26.5, 32):
            pgon([(ex, 27), (ex + 1.5, 23), (ex + 3.5, 26.5)], c, out=None)
        eye(29.5, 29.0, closed=True)
        eye(32.5, 29.0, closed=True)
        return
    if frame == 2:
        # 端坐舔爪/低头嗅闻
        P.draw.line((15, 32, 10, 34, 9, 28), fill="#" + c, width=3)
        ell(22, 29, 6.8, 6.2, c, out=None, hi=hi, sh=sh)
        ell(24, 31, 4.0, 3.6, "fff1d6", out=None)
        for sx in (18, 22):
            rect(sx, 25, 2, 3, st)
        ell(28, 34, 3.2, 1.8, "fff0d9", out=None)
        ell(27.5, 22.5, 5.4, 4.8, c, out=None, hi=hi, sh=sh)
        for ex in (23.5, 29.5):
            pgon([(ex, 19.5), (ex + 1.5, 14.5), (ex + 3.8, 19)], c, out=None)
            px(ex + 1.5, 17, "f5aba6")
        rect(26.5, 22, 2, 2, "4ea854")
        px(27.5, 22, INK)
        rect(30, 22, 2, 2, "4ea854")
        px(31, 22, INK)
        px(29.5, 24, "eb8181")
        return
    s = 4 if frame else -3
    bob = frame
    sw = 2 if frame else -1
    P.draw.line((13, 24 - bob, 8, 19 - bob, 9 + sw, 11 - bob, 12 + sw, 9 - bob), fill="#" + c, width=3)
    px(9 + sw, 12 - bob, st)
    px(8, 17 - bob, st)
    q_leg(15, 27, 15 + s, 35, 2, c, "fff0d9", far=True, lift=(2 if frame else 0))
    q_leg(26, 27, 26 - s, 35, 2, c, "fff0d9", far=True, lift=(0 if frame else 2))
    ell(21, 25.5 - bob, 8.8, 5.2, c, out=None, hi=hi, sh=sh)
    ell(21, 28.5 - bob, 6.2, 2.0, "fff1d6", out=None)
    for sx in (16, 20, 24):
        rect(sx, 21 - bob, 2, 4, st)
    q_leg(17, 28, 17 - s, 36, 2, c, "fff0d9", lift=(0 if frame else 2))
    q_leg(28, 28, 28 + s, 36, 2, c, "fff0d9", lift=(2 if frame else 0))
    ell(30.5, 19 - bob, 5.8, 5.0, c, out=None, hi=hi, sh=sh)
    for ex in (26, 32.5):
        pgon([(ex, 16 - bob), (ex + 1.5, 10.5 - bob), (ex + 4, 15.5 - bob)], c, out=None)
        px(ex + 1.5, 13 - bob, "f5aba6")
    px(29, 15.5 - bob, st)
    px(31, 15 - bob, st)
    px(33, 15.5 - bob, st)
    rect(29, 18.5 - bob, 2, 2, "4ea854")
    px(30, 18.5 - bob, INK)
    px(29, 18.5 - bob, "f7fff0")
    rect(33, 18.5 - bob, 2, 2, "4ea854")
    px(34, 18.5 - bob, INK)
    px(32.5, 20.8 - bob, "eb8181")


def draw_badger(frame):
    body = "666163"
    hi = "8f8a8c"
    dark = "3b3438"
    if frame == 3:
        ell(22, 31, 10.6, 5.4, body, out=None, hi=hi, sh=dark)
        ell(32, 30, 5.4, 4.2, "f7f2eb", out=None, hi="ffffff")
        rect(28, 28, 8, 2, dark)
        eye(33, 29.5, closed=True)
        return
    if frame == 2:
        q_leg(14, 28, 14, 35, 3, dark, "292226", far=True)
        q_leg(26, 28, 26, 35, 3, dark, "292226", far=True)
        ell(21, 26.5, 10.2, 5.6, body, out=None, hi=hi, sh=dark)
        q_leg(16, 28, 16, 36, 3, dark, "292226")
        q_leg(28, 28, 28, 36, 3, dark, "292226")
        ell(33, 29, 5.4, 4.2, "f7f2eb", out=None, hi="ffffff")
        rect(30, 27, 7, 2, dark)
        px(39, 31, INK)
        eye(34, 28.5, glint="fffdf0")
        grass_tuft(40, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 28, 14 + s, 35, 3, dark, "292226", far=True, lift=(1 if frame else 0))
    q_leg(26, 28, 26 - s, 35, 3, dark, "292226", far=True, lift=(0 if frame else 1))
    ell(21, 26 - bob, 10.2, 5.8, body, out=None, hi=hi, sh=dark)
    ell(21, 29 - bob, 8.8, 2.8, dark, out=None)
    q_leg(16, 28, 16 - s, 36, 3, dark, "292226", lift=(0 if frame else 1))
    q_leg(28, 28, 28 + s, 36, 3, dark, "292226", lift=(1 if frame else 0))
    ell(31, 23 - bob, 5.8, 4.6, "f7f2eb", out=None, hi="ffffff", sh="d6cec3")
    rect(27, 20 - bob, 9, 2, dark)
    rect(28, 22 - bob, 6, 3, dark)
    ell(28.5, 19 - bob, 1.8, 1.5, dark, out=None)
    ell(35, 19 - bob, 1.8, 1.5, dark, out=None)
    ell(36.5, 24.5 - bob, 2.4, 1.8, "f7f2eb", out=None)
    px(38.5, 24.5 - bob, INK)
    eye(32.5, 22.5 - bob, glint="fffdf0")


# ==================== 5. 坐骑与大型野兽 ====================

def draw_ox(frame):
    c = "ad6438"
    hi = "cf8656"
    sh = "7d4324"
    if frame == 3:
        ell(21, 29, 13.0, 7.6, c, out=None, hi=hi, sh=sh)
        tucked_paw(13, 35, c, "382824")
        tucked_paw(28, 35, c, "382824")
        ell(34, 28, 6.0, 5.2, c, out=None, hi=hi, sh=sh)
        P.draw.line((31, 23, 29, 19, 32, 17), fill="#f5d58c", width=2)
        P.draw.line((36, 23, 39, 19, 37, 17), fill="#f5d58c", width=2)
        ell(38.5, 30.8, 3.6, 2.4, "c99272", out=None, hi="e0ad8d")
        eye(34, 27.0, closed=True)
        return
    if frame == 2:
        q_leg(13, 25, 13, 35, 4, c, "382824", far=True)
        q_leg(27, 25, 27, 35, 4, c, "382824", far=True)
        seg(9, 21, 5, 28, 2, "59321c", out=None)
        ell(20, 22, 12.6, 8.0, c, out=None, hi=hi, sh=sh)
        q_leg(15, 26, 15, 36, 4, c, "382824")
        q_leg(28, 26, 28, 36, 4, c, "382824")
        ell(35, 28.5, 5.8, 5.0, c, out=None, hi=hi, sh=sh)
        P.draw.line((32, 24, 30, 19, 33, 18), fill="#f5d58c", width=2)
        P.draw.line((37, 24, 40, 19, 38, 18), fill="#f5d58c", width=2)
        ell(39, 31.8, 3.6, 2.4, "c99272", out=None)
        eye(35.5, 27.5)
        grass_tuft(42, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(13, 25, 13 + s, 35, 4, c, "382824", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 4, c, "382824", far=True, lift=(0 if frame else 2))
    seg(9, 21 - bob, 5, 28 + frame, 2, "59321c", out=None)
    ell(4.5, 29 + frame, 2, 2.5, "4a2818", out=None)
    ell(20, 22 - bob, 12.6, 8.2, c, out=None, hi=hi, sh=sh)
    ell(28, 18 - bob, 6.6, 6.2, c, out=None, hi=hi, sh=sh)
    q_leg(15, 26, 15 - s, 36, 4, c, "382824", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 4, c, "382824", lift=(2 if frame else 0))
    ell(34, 19 - bob, 6.2, 5.6, c, out=None, hi=hi, sh=sh)
    P.draw.line((31, 14 - bob, 29, 8 - bob, 32, 6 - bob), fill="#f5d58c", width=2)
    P.draw.line((36, 14 - bob, 39, 8 - bob, 37, 6 - bob), fill="#f5d58c", width=2)
    ell(38.5, 21.8 - bob, 3.8, 2.6, "c99272", out=None, hi="e0ad8d")
    P.draw.arc((38, 22 - bob, 43, 27 - bob), 0, 360, fill="#f2ca52", width=1)
    eye(33.5, 17.5 - bob)


def draw_horse(frame):
    c = "c26f3c"
    hi = "e3925c"
    sh = "8f4b26"
    mane = "4d2b1f"
    if frame == 3:
        pgon([(11, 29), (4, 31), (4, 35), (10, 33)], mane, out=None)
        ell(21, 30, 12.0, 6.2, c, out=None, hi=hi, sh=sh)
        tucked_paw(14, 35, c, "362622")
        tucked_paw(28, 35, c, "362622")
        pgon([(27, 29), (31, 22), (35, 24), (32, 31)], c, out=None)
        pgon([(26, 27), (29, 21), (31, 24)], mane, out=None)
        ell(35, 25, 4.8, 3.8, c, out=None, hi=hi, sh=sh)
        ell(39, 26.8, 3.0, 2.2, shade(c, 0.92), out=None)
        eye(35, 24.5, closed=True)
        return
    if frame == 2:
        q_leg(13, 24, 13, 35, 3, c, "362622", far=True)
        q_leg(26, 24, 26, 35, 3, c, "362622", far=True)
        pgon([(11, 20), (4, 22), (3, 30), (7, 28), (10, 22)], mane, out=None)
        ell(20, 21.5, 11.4, 6.2, c, out=None, hi=hi, sh=sh)
        q_leg(15, 25, 15, 36, 3, c, "362622")
        q_leg(27, 25, 27, 36, 3, c, "362622")
        pgon([(27, 20), (36, 27), (34, 31), (26, 24)], c, out=None)
        pgon([(28, 19), (35, 25), (33, 27), (27, 22)], mane, out=None)
        ell(37, 29.5, 4.8, 3.6, c, out=None, hi=hi, sh=sh)
        ell(40, 32.5, 2.8, 2.2, shade(c, 0.92), out=None)
        eye(37, 28.5)
        grass_tuft(42, 34)
        return
    s = 5 if frame else -4
    bob = frame
    q_leg(13, 24, 13 + s, 35, 3, c, "362622", far=True, lift=(3 if frame else 0))
    q_leg(26, 24, 26 - s, 35, 3, c, "362622", far=True, lift=(0 if frame else 3))
    pgon([(11, 20 - bob), (4, 22 - bob), (2, 30 + frame), (6, 28 + frame), (10, 22 - bob)], mane, out=None)
    ell(20, 21.5 - bob, 11.4, 6.4, c, out=None, hi=hi, sh=sh)
    ell(27, 20 - bob, 5.6, 5.6, c, out=None, hi=hi, sh=sh)
    q_leg(15, 25, 15 - s, 36, 3, c, "362622", lift=(0 if frame else 3))
    q_leg(28, 25, 28 + s, 36, 3, c, "362622", lift=(3 if frame else 0))
    pgon([(26, 21 - bob), (30, 8 - bob), (35, 10 - bob), (32, 22 - bob)], c, out=None)
    pgon([(25, 19 - bob), (27, 10 - bob), (30, 7 - bob), (31, 13 - bob), (28, 20 - bob)], mane, out=None)
    ell(35, 11 - bob, 5.2, 4.0, c, out=None, hi=hi, sh=sh)
    ell(39.5, 13 - bob, 3.4, 2.5, shade(c, 0.92), out=None, sh=sh)
    rect(37.5, 10.5 - bob, 3, 1, "f7ecdc")
    pgon([(32, 8 - bob), (33, 2.5 - bob), (35.5, 7.5 - bob)], c, out=None)
    eye(34.5, 9.5 - bob)


def draw_bison(frame):
    c = "693c32"
    hi = "8f5948"
    sh = "452520"
    mane = "3d231f"
    if frame == 3:
        ell(19, 30, 10.6, 6.4, c, out=None, hi=hi, sh=sh)
        ell(27, 27.5, 8.8, 7.4, mane, out=None, hi="59352f")
        ell(35, 29.5, 5.4, 4.8, mane, out=None, hi="5c362e")
        P.draw.line((32, 25, 31, 21, 34, 20), fill="#e8cfa0", width=2)
        eye(35.5, 29.0, closed=True)
        return
    if frame == 2:
        q_leg(13, 25, 13, 35, 4, sh, "291b18", far=True)
        q_leg(27, 25, 27, 35, 4, sh, "291b18", far=True)
        ell(18, 23, 10.0, 6.8, c, out=None, hi=hi, sh=sh)
        ell(26, 20, 8.8, 8.2, mane, out=None, hi="59352f")
        q_leg(15, 26, 15, 36, 4, sh, "291b18")
        q_leg(28, 26, 28, 36, 4, mane, "291b18")
        ell(35.5, 29.5, 5.4, 4.8, mane, out=None, hi="5c362e")
        P.draw.line((33, 25, 32, 21), fill="#e8cfa0", width=2)
        eye(36, 28.5, col="ffcc66", glint="fff7d6")
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(13, 25, 13 + s, 35, 4, sh, "291b18", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 4, sh, "291b18", far=True, lift=(0 if frame else 2))
    seg(9, 22 - bob, 5, 28 + frame, 2, mane, out=None)
    ell(18, 23 - bob, 10.0, 6.8, c, out=None, hi=hi, sh=sh)
    ell(26, 18.5 - bob, 9.0, 8.6, mane, out=None, hi="59352f", sh="291714")
    q_leg(15, 26, 15 - s, 36, 4, sh, "291b18", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 4, mane, "291b18", lift=(2 if frame else 0))
    ell(34.5, 21.5 - bob, 5.8, 5.6, mane, out=None, hi="5c362e")
    P.draw.line((32, 16 - bob, 30, 11 - bob, 33, 9 - bob), fill="#e8cfa0", width=2)
    P.draw.line((37, 16 - bob, 39, 11 - bob, 36, 9 - bob), fill="#e8cfa0", width=2)
    ell(39, 23.5 - bob, 2.8, 2.2, "785249", out=None)
    eye(35.5, 20 - bob, col="ffcc66", glint="fff7d6")


def draw_wolf(frame):
    c = "717a8f"
    hi = "9aa4ba"
    sh = "495061"
    belly = "cbd2e0"
    if frame == 3:
        ell(22, 30.5, 10.8, 5.6, c, out=None, hi=hi, sh=sh)
        ell(13, 32, 4.6, 2.6, belly, out=None)
        ell(33, 29, 5.2, 4.4, c, out=None, hi=hi, sh=sh)
        pgon([(30, 26), (30, 21), (33, 25)], c, out=None)
        ell(38, 30.5, 3.2, 2.0, belly, out=None)
        eye(34, 28.5, closed=True)
        return
    if frame == 2:
        q_leg(14, 24, 14, 35, 3, c, "3c414f", far=True)
        q_leg(27, 24, 27, 35, 3, c, "3c414f", far=True)
        pgon([(13, 21), (5, 19), (4, 26), (9, 26)], sh, out=None)
        ell(21, 22.5, 10.4, 5.6, c, out=None, hi=hi, sh=sh)
        q_leg(16, 25, 16, 36, 3, c, "3c414f")
        q_leg(28, 25, 28, 36, 3, c, "3c414f")
        ell(34, 27, 5.0, 4.2, c, out=None, hi=hi, sh=sh)
        pgon([(31, 24), (31, 19), (34, 23)], c, out=None)
        ell(39, 29, 3.2, 2.0, belly, out=None)
        rect(41, 28, 2, 2, INK)
        rect(35, 26, 2, 2, "ffd152")
        return
    s = 5 if frame else -4
    bob = frame
    q_leg(14, 24, 14 + s, 35, 3, c, "3c414f", far=True, lift=(3 if frame else 0))
    q_leg(27, 24, 27 - s, 35, 3, c, "3c414f", far=True, lift=(0 if frame else 3))
    pgon([(13, 21 - bob), (5, 19 - bob), (3, 25 + frame), (8, 26 + frame), (14, 23 - bob)], sh, out=None)
    pgon([(12, 22 - bob), (6, 21 - bob), (5, 24 + frame)], belly, out=None)
    ell(21, 22 - bob, 10.6, 5.8, c, out=None, hi=hi, sh=sh)
    ell(28, 20 - bob, 5.4, 5.2, belly, out=None, hi="eef2fa", sh=c)
    q_leg(16, 25, 16 - s, 36, 3, c, "3c414f", lift=(0 if frame else 3))
    q_leg(29, 25, 29 + s, 36, 3, c, "3c414f", lift=(3 if frame else 0))
    ell(33, 15.5 - bob, 5.4, 4.6, c, out=None, hi=hi, sh=sh)
    pgon([(29, 13 - bob), (29, 6.5 - bob), (33, 11.5 - bob)], c, out=None)
    pgon([(34, 12 - bob), (35.5, 6 - bob), (38, 12 - bob)], c, out=None)
    ell(38.5, 16.5 - bob, 3.6, 2.2, belly, out=None, hi="f0f4fc")
    rect(40.5, 15 - bob, 2, 2, INK)
    rect(34.5, 14 - bob, 2, 2, "ffd152")
    px(35.5, 14 - bob, INK)


def draw_deer(frame):
    c = "d98041"
    hi = "f2a463"
    sh = "9e5224"
    belly = "f7e4c6"
    ant = "edd4a1"
    if frame == 3:
        ell(11, 29, 2.4, 2.0, "fff6e6", out=None)
        ell(21, 30.5, 10.6, 5.4, c, out=None, hi=hi, sh=sh)
        for fx, fy in ((16, 29), (20, 29.5), (24, 28.5)):
            rect(fx, fy, 2, 2, "fff2d6")
        tucked_paw(15, 35, c, "3d2820")
        tucked_paw(27, 35, c, "3d2820")
        ell(33, 27, 4.4, 3.6, c, out=None, hi=hi, sh=sh)
        for ax, ds in ((30.5, -1), (33.5, 1)):
            P.draw.line((ax, 24, ax + ds * 3, 19), fill="#" + ant, width=2)
        eye(34, 26.5, closed=True)
        return
    if frame == 2:
        q_leg(15, 24, 15, 35, 2, c, "3d2820", far=True)
        q_leg(26, 24, 26, 35, 2, c, "3d2820", far=True)
        ell(11, 20, 2.6, 2.2, "fff6e6", out=None)
        ell(21, 21.5, 10.0, 5.4, c, out=None, hi=hi, sh=sh)
        ell(21, 24.5, 7.2, 2.2, belly, out=None)
        for fx, fy in ((15, 19), (19, 20), (22, 18.5), (24.5, 21)):
            rect(fx, fy, 2, 2, "fff2d6")
        q_leg(17, 25, 17, 36, 2, c, "3d2820")
        q_leg(27, 25, 27, 36, 2, c, "3d2820")
        pgon([(27, 20), (36, 27), (34, 30), (26, 23)], c, out=None)
        ell(36.5, 29.5, 4.2, 3.4, c, out=None, hi=hi, sh=sh)
        for ax, ds in ((34, -1), (36, 1)):
            P.draw.line((ax, 26, ax + ds * 2, 21, ax + ds * 4, 19), fill="#" + ant, width=1)
        eye(37, 28.8)
        grass_tuft(41, 34)
        return
    s = 5 if frame else -4
    bob = frame
    q_leg(15, 24, 15 + s, 35, 2, c, "3d2820", far=True, lift=(3 if frame else 0))
    q_leg(26, 24, 26 - s, 35, 2, c, "3d2820", far=True, lift=(0 if frame else 3))
    ell(11, 20 - bob, 2.6, 2.2, "fff6e6", out=None)
    ell(21, 21.5 - bob, 10.0, 5.4, c, out=None, hi=hi, sh=sh)
    ell(21, 24.5 - bob, 7.2, 2.2, belly, out=None)
    for fx, fy in ((15, 19), (19, 20), (22, 18.5), (17.5, 22), (24.5, 21)):
        rect(fx, fy - bob, 2, 2, "fff2d6")
    q_leg(17, 25, 17 - s, 36, 2, c, "3d2820", lift=(0 if frame else 3))
    q_leg(27, 25, 27 + s, 36, 2, c, "3d2820", lift=(3 if frame else 0))
    pgon([(27, 20 - bob), (30, 11 - bob), (34, 12 - bob), (31, 21 - bob)], c, out=None)
    ell(34.5, 12 - bob, 4.6, 3.8, c, out=None, hi=hi, sh=sh)
    ell(38.5, 13.5 - bob, 2.6, 1.8, belly, out=None)
    px(40.5, 12.8 - bob, INK)
    for ax, dir_s in ((31, -1), (34.5, 1)):
        P.draw.line((ax, 9 - bob, ax + dir_s * 3, 4 - bob, ax + dir_s * 6, 2 - bob), fill="#" + ant, width=2)
        P.draw.line((ax + dir_s * 2, 6 - bob, ax + dir_s * 1, 2 - bob), fill="#" + ant, width=1)
    eye(35, 11 - bob)


def draw_boar(frame):
    c = "7a4235"
    hi = "a3614d"
    sh = "4d2720"
    bristle = "3b1f1c"
    if frame == 3:
        ell(22, 30, 11.8, 6.8, c, out=None, hi=hi, sh=sh)
        ell(34, 29.5, 5.6, 4.8, c, out=None, hi=hi, sh=sh)
        pgon([(36, 32), (41, 29), (39, 33)], "fff5e0", out=None)
        eye(34.5, 28.5, closed=True)
        return
    if frame == 2:
        q_leg(14, 25, 14, 35, 3, sh, "291918", far=True)
        q_leg(27, 25, 27, 35, 3, sh, "291918", far=True)
        ell(21, 23.5, 11.2, 7.2, c, out=None, hi=hi, sh=sh)
        q_leg(16, 26, 16, 36, 3, c, "291918")
        q_leg(28, 26, 28, 36, 3, c, "291918")
        ell(34, 28.5, 5.6, 4.8, c, out=None, hi=hi, sh=sh)
        ell(39, 31, 3.0, 2.2, "a8695e", out=None)
        pgon([(37, 33), (42, 30), (39, 34)], "fff5e0", out=None)
        rect(35, 27, 2, 2, "ff8052")
        grass_tuft(42, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, sh, "291918", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 3, sh, "291918", far=True, lift=(0 if frame else 2))
    seg(10, 22 - bob, 6, 26 + frame, 2, bristle, out=None)
    ell(21, 23 - bob, 11.4, 7.6, c, out=None, hi=hi, sh=sh)
    for k in range(5):
        pgon([(14 + k * 4, 16 - bob), (16 + k * 4, 12 - bob), (18 + k * 4, 16 - bob)], bristle, out=None)
    q_leg(16, 26, 16 - s, 36, 3, c, "291918", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, c, "291918", lift=(2 if frame else 0))
    ell(33, 21 - bob, 6.2, 5.4, c, out=None, hi=hi, sh=sh)
    ell(39, 22.5 - bob, 3.2, 2.4, "a8695e", out=None, hi="c9877b")
    pgon([(36, 24 - bob), (42, 20 - bob), (39, 25 - bob)], "fff5e0", out=None)
    px(41, 20 - bob, "ffffff")
    rect(34, 18.5 - bob, 2, 2, "ff8052")
    px(34, 18.5 - bob, "fff3cf")


# ==================== 6. 昆虫、节肢与幽影蝠 ====================

def draw_bee(frame):
    bob = (3 if frame == 3 else (1 if frame == 2 else (-2 if frame else 0)))
    wy = 19 if frame == 3 else (14 if frame == 2 else (12 if frame else 16))
    if not _BODY_ONLY:
        for side in (-1, 1):
            ell(24 + side * (5 if frame == 3 else 7), wy + bob, 6.0 if frame == 3 else 6.8, 3.6 if frame == 3 else 4.2, "d9f5f0", out=None, hi="ffffff", sh="9ec9c4")
    ell(24, 24 + bob, 9.8, 6.6, "f7bf3b", out=None, hi="ffe57a", sh="cc8d1f")
    for sx in (18, 23, 28):
        rect(sx, 18 + bob, 3, 12, "33222b")
    ell(33, 22 + bob, 4.8, 4.5, "3d2833", out=None, hi="634454")
    pgon([(14, 24 + bob), (9, 26 + bob), (14, 26 + bob)], "2b1c24", out=None)
    P.draw.line((34, 18 + bob, 37, 13 + bob), fill="#2b1c24", width=1)
    P.draw.line((36, 18 + bob, 40, 14 + bob), fill="#2b1c24", width=1)
    eye(34, 21 + bob, col="ffe58f", glint="ffffff", closed=(frame == 3))
    if frame == 2:
        ell(37, 32, 3.2, 2.2, "ff80ab", out=None)
        px(37, 32, "ffee58")


def draw_spider(frame):
    lift = 0 if frame in (2, 3) else (-3 if frame else 2)
    leg_c = "42284a"
    tuck = 4 if frame == 3 else 0
    if not _BODY_ONLY:
        for side in (-1, 1):
            for k, (ox, oy) in enumerate(((-6, -4), (-9, 0), (-7, 5))):
                up = lift if k % 2 else -lift
                P.draw.line((24 + side * 5, 22 + tuck // 2, 24 + side * (12 - tuck // 2), 16 + oy + up + tuck,
                             24 + side * (17 + k - tuck), 28 + oy), fill="#" + leg_c, width=2)
    ell(18, 22 + tuck // 2, 7.6, 6.8, "6e3f78", out=None, hi="9e68a8", sh="47264f")
    pgon([(16, 19 + tuck // 2), (20, 19 + tuck // 2), (18, 22 + tuck // 2), (20, 25 + tuck // 2), (16, 25 + tuck // 2), (18, 22 + tuck // 2)], "e63946", out=None)
    ell(29, 22 + tuck // 2, 5.2, 4.8, "4d2a57", out=None, hi="734382", sh="331a3b")
    if frame != 3:
        for ex in (28, 31):
            rect(ex, 20 + tuck // 2, 2, 2, "ff5252")
            px(ex, 20 + tuck // 2, "ffebee")
    else:
        eye(29, 21 + tuck // 2, closed=True)


def draw_beetle(frame):
    lift = 0 if frame in (2, 3) else (-2 if frame else 2)
    tuck = 3 if frame == 3 else 0
    if not _BODY_ONLY:
        for side in (-1, 1):
            for k in range(3):
                P.draw.line((24 + side * 6, 22 + k * 2 + tuck, 24 + side * (13 + k - tuck), 20 + k * 3 + (lift if k % 2 else -lift) + tuck,
                             24 + side * (15 + k - tuck), 28 + k * 2), fill="#1b4d4a", width=2)
    ell(22, 22 + tuck, 9.8, 7.2, "20bfa9", out=None, hi="7efce8", sh="107a6d")
    P.draw.line((13, 22 + tuck, 30, 22 + tuck), fill="#0e544d", width=1)
    for gx, gy in ((17, 19), (22, 18), (26, 20), (19, 24), (24, 25)):
        rect(gx, gy + tuck, 2, 2, "d9fff5")
    ell(32, 22 + tuck, 4.4, 3.8, "2a5c5c", out=None, hi="489999")
    P.draw.line((35, 20 + tuck, 40, 17 + tuck), fill="#d4ffe8", width=2)
    P.draw.line((35, 24 + tuck, 40, 27 + tuck), fill="#d4ffe8", width=2)
    eye(33, 20.5 + tuck, col="fff59d", glint="ffffff", closed=(frame == 3))


def draw_crab(frame):
    bob = 2 if frame == 3 else (0 if frame == 2 else frame)
    rock = "767387"
    hi = "9f9db5"
    if not _BODY_ONLY:
        for side in (-1, 1):
            for k in range(2):
                step = (2 if (frame == 1 and k == 0) else (-2 if frame == 1 else 0))
                P.draw.line((24 + side * 8, 25 + bob, 24 + side * (15 + k * 2), 28 + k * 2 + bob,
                             24 + side * (17 + k * 2) + step, 34), fill="#4a4659", width=2)
    for side, ox, oy in ((-1, 10, 15 + bob * 2), (1, 38, 16 + bob * 2)):
        P.draw.line((24 + side * 8, 22 + bob, ox, oy + 4), fill="#6b5c6e", width=3)
        ell(ox, oy, 4.8, 4.2, "c95240", out=None, hi="f07f67", sh="8a3228")
        pgon([(ox - side * 2, oy - 3), (ox + side * 3, oy - 7), (ox + side * 4, oy - 1)], "38202d", out=None)
    pgon([(13, 25 + bob), (17, 15 + bob), (24, 13 + bob), (31, 15 + bob), (35, 25 + bob), (24, 29 + bob)], rock, out=None)
    pgon([(17, 16 + bob), (24, 14 + bob), (29, 17 + bob), (23, 20 + bob)], hi, out=None)
    pgon([(22, 16 + bob), (26, 15 + bob), (25, 20 + bob), (21, 19 + bob)], "e6b375", out=None)
    px(23, 16 + bob, "fff2cc")
    for ex in (19.5, 26.5):
        eye(ex, 22 + bob, col="ffbe3b", glint="fffdf0", closed=(frame == 3))


def draw_bat(frame):
    mem = "5c3c73"
    mem_hi = "855aa3"
    bone = "2f1f3d"
    body = "473059"
    if frame == 3:
        # 裹翼倒挂/蜷眠
        ell(24, 24, 7.6, 8.2, mem, out=None, hi=mem_hi, sh=bone)
        for side in (-1, 1):
            pgon([(24 + side * 2, 17), (24 + side * 6, 11), (24 + side * 5, 18)], body, out=None)
        eye(21, 21, closed=True)
        eye(25, 21, closed=True)
        return
    bob = -1 if frame == 1 else 0
    if not _BODY_ONLY:
        for side in (-1, 1):
            cx = 24
            if frame in (0, 2):
                pts = [(cx + side * 5, 19 + bob), (cx + side * 14, 10 + bob), (cx + side * 22, 12 + bob),
                       (cx + side * 18, 22 + bob), (cx + side * 13, 19 + bob), (cx + side * 9, 25 + bob), (cx + side * 5, 24 + bob)]
                P.draw.polygon(pts, fill="#" + mem)
                P.draw.line((cx + side * 5, 19 + bob, cx + side * 14, 10 + bob, cx + side * 22, 12 + bob), fill="#" + mem_hi, width=2)
            else:
                pts = [(cx + side * 5, 20 + bob), (cx + side * 13, 24 + bob), (cx + side * 21, 30 + bob),
                       (cx + side * 15, 31 + bob), (cx + side * 11, 27 + bob), (cx + side * 6, 26 + bob)]
                P.draw.polygon(pts, fill="#" + mem)
                P.draw.line((cx + side * 5, 20 + bob, cx + side * 13, 24 + bob, cx + side * 21, 30 + bob), fill="#" + mem_hi, width=2)
    ell(24, 21 + bob, 6.2, 6.4, body, out=None, hi=mem_hi, sh=bone)
    for side in (-1, 1):
        pgon([(24 + side * 2, 16 + bob), (24 + side * 7, 8 + bob), (24 + side * 6, 17 + bob)], body, out=None)
        pgon([(24 + side * 3, 15 + bob), (24 + side * 5.8, 10.5 + bob), (24 + side * 5.2, 15.5 + bob)], "a8618a", out=None)
    for ex in (20.5, 25.5):
        rect(ex, 19 + bob, 2, 2, "ffcc4d")
        px(ex, 19 + bob, "fffdf0")
    px(22, 23 + bob, "ffffff")
    px(25, 23 + bob, "ffffff")


DRAWERS = {
    "hen": lambda f: draw_chicken(f, False),
    "silkie": lambda f: draw_chicken(f, True),
    "duck": draw_duck,
    "goose": draw_goose,
    "pheasant": draw_pheasant,
    "owl": draw_owl,
    "falcon": draw_falcon,
    "cow": draw_cow,
    "sheep": draw_sheep,
    "pig": draw_pig,
    "goat": lambda f: draw_goat(f, False),
    "wild_goat": lambda f: draw_goat(f, True),
    "bunny": lambda f: draw_rabbit(f, False),
    "wild_rabbit": lambda f: draw_rabbit(f, True),
    "dog": draw_dog,
    "cat": draw_cat,
    "badger": draw_badger,
    "ox": draw_ox,
    "horse": draw_horse,
    "bison": draw_bison,
    "wolf": draw_wolf,
    "deer": draw_deer,
    "oak_boar": draw_boar,
    "bee": draw_bee,
    "spider": draw_spider,
    "beetle": draw_beetle,
    "crab": draw_crab,
    "bat": draw_bat,
}


def build_all_animals():
    global _BODY_ONLY
    for aid, fn in DRAWERS.items():
        _BODY_ONLY = False
        for frame in (0, 1, 2, 3):
            img = P.new(aid + str(frame), 48, 40)
            fn(frame)
            auto_outline(img, OUT)
        _BODY_ONLY = True
        body_img = P.new(aid + "_body", 48, 40)
        fn(0)
        auto_outline(body_img, OUT)
    _BODY_ONLY = False
