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


def sculpt(cx, cy, rx, ry, c, hi=None, sh=None, deep=None, rim=None):
    """4-tier sculpted volume shading for rich pixel forms."""
    s_col = sh or shade(c, 0.75)
    d_col = deep or shade(s_col, 0.78)
    h_col = hi or mix(c, "ffffff", 0.36)
    m_col = mix(c, h_col, 0.48)
    P.draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill="#" + d_col)
    P.draw.ellipse((cx - rx + 0.15, cy - ry + 0.15, cx + rx - 0.35, cy + ry - 0.75), fill="#" + s_col)
    P.draw.ellipse((cx - rx + 0.3, cy - ry + 0.2, cx + rx - 0.85, cy + ry - 1.5), fill="#" + c)
    if rx >= 3.2 and ry >= 2.6:
        P.draw.ellipse((cx - rx * 0.68, cy - ry * 0.78, cx + rx * 0.46, cy + ry * 0.08), fill="#" + m_col)
    P.draw.ellipse((cx - rx * 0.52, cy - ry * 0.74, cx + rx * 0.24, cy - ry * 0.22), fill="#" + h_col)
    if rim:
        px(cx - rx * 0.25, cy - ry * 0.65, rim)


def crease(pts, col, width=1):
    """Crisp internal pixel separation line (jaw, wing fold, ear base, haunch)."""
    P.draw.line(pts, fill="#" + col, width=width)


def rich_eye(x, y, iris="4d2a34", glint="fffef2", brow=None, closed=False):
    ix, iy = int(round(x)), int(round(y))
    if closed:
        rect(ix - 1, iy + 1, 3, 1, INK)
        if brow:
            px(ix - 1, iy, brow)
        return
    if brow:
        rect(ix, iy - 1, 2, 1, brow)
    rect(ix, iy, 2, 2, INK)
    px(ix + 1, iy + 1, iris)
    px(ix, iy, glint)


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
    P.draw.line((cx - 2, cy + 2, cx - 4, cy - 2), fill="#3d8c40", width=1)
    P.draw.line((cx, cy + 2, cx, cy - 3), fill="#6ec45e", width=1)
    P.draw.line((cx + 2, cy + 2, cx + 4, cy - 2), fill="#4a9e4a", width=1)
    px(cx, cy - 3, "a8eb7c")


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
    ix, iy = int(round(cx)), int(round(cy))
    sh = shade(col, 0.72)
    rect(ix - w // 2, iy, w, 2, col)
    px(ix - w // 2, iy + 1, sh)
    px(ix + w // 2, iy, mix(col, "ffffff", 0.35))
    if web:
        px(ix - w // 2 - 1, iy + 1, col)
        px(ix + w // 2 + 1, iy + 1, col)
        px(ix, iy + 1, mix(col, "ffffff", 0.2))
    else:
        px(ix - w // 2 - 1, iy, sh)


def q_leg(tx, ty, bx, by, w, col, hoof_c, far=False, lift=0, sock_c=None):
    if _BODY_ONLY:
        return
    lc = shade(col, 0.64) if far else col
    lc_low = shade(lc, 0.86)
    lc_hi = mix(lc, "ffffff", 0.25)
    hc = shade(hoof_c, 0.70) if far else hoof_c
    by2 = by - lift
    hind = tx < 20
    bend = (-1.6 - lift * 0.2) if hind else (1.5 + lift * 0.25)
    mx = (tx + bx) / 2.0 + bend
    my = (ty + by2) / 2.0 - lift * 0.35
    P.draw.line((tx, ty, mx, my), fill="#" + lc, width=w)
    P.draw.line((mx, my, bx, by2), fill="#" + lc_low, width=max(2, w - (1 if w >= 4 else 0)))
    if not far and w >= 3:
        P.draw.line((tx, ty + 1, mx, my), fill="#" + lc_hi, width=1)
    if sock_c:
        sc = shade(sock_c, 0.72) if far else sock_c
        rect(bx - w // 2, by2 - 3, w, 2, sc)
    hw = w + (1 if w <= 2 else 0)
    rect(bx - w // 2, by2 - 1, hw, 2, hc)
    if not far:
        px(bx - w // 2 + hw - 1, by2 - 1, mix(hc, "ffffff", 0.28))


def tucked_paw(cx, cy, col, hoof_c):
    sculpt(cx, cy, 3.2, 1.9, shade(col, 0.90), hi=col, sh=shade(col, 0.68))
    rect(cx + 1, cy - 0.5, 2, 2, hoof_c)


# ==================== 1. 家禽与鸟类 (hen, silkie, duck, goose, pheasant) ====================

def _chicken_tail(ox, oy, silkie, compact=False):
    if silkie:
        if compact:
            pgon([(ox + 2, oy + 2), (ox - 7, oy - 5), (ox - 4, oy + 2), (ox - 8, oy + 3), (ox, oy + 6)], "1c5866", out=None)
            pgon([(ox + 1, oy + 2), (ox - 5, oy - 3), (ox - 1, oy + 4)], "3aa6a6", out=None)
            px(ox - 5, oy - 3, "73ded6")
        else:
            pgon([(ox + 1, oy), (ox - 9, oy - 8), (ox - 5, oy - 2), (ox - 10, oy - 1), (ox - 6, oy + 3), (ox - 9, oy + 5), (ox + 1, oy + 5)], "184c59", out=None)
            pgon([(ox + 1, oy), (ox - 8, oy - 7), (ox - 3, oy - 1), (ox + 1, oy + 2)], "2c8c99", out=None)
            pgon([(ox, oy + 2), (ox - 8, oy - 1), (ox - 2, oy + 4)], "4ac2bd", out=None)
            px(ox - 7, oy - 6, "8cf2e8")
    else:
        if compact:
            pgon([(ox + 2, oy + 2), (ox - 6, oy - 4), (ox - 3, oy + 2), (ox - 6, oy + 3), (ox, oy + 5)], "cfa878", out=None)
            pgon([(ox + 1, oy + 2), (ox - 4, oy - 2), (ox, oy + 3)], "fff4dc", out=None)
        else:
            pgon([(ox + 1, oy), (ox - 7, oy - 7), (ox - 4, oy - 1), (ox - 8, oy + 1), (ox - 4, oy + 4), (ox + 1, oy + 5)], "bfa074", out=None)
            pgon([(ox + 1, oy), (ox - 6, oy - 6), (ox - 2, oy), (ox + 1, oy + 2)], "f2dfc0", out=None)
            pgon([(ox, oy + 2), (ox - 6, oy + 1), (ox - 1, oy + 4)], "fffaf0", out=None)


def _chicken_wing(wx, wy, wing, b_hi, b_sh):
    w_deep = shade(wing, 0.68)
    sculpt(wx, wy, 6.0, 3.7, wing, hi=mix(wing, b_hi, 0.52), sh=shade(wing, 0.80), deep=w_deep)
    # Scalloped wing coverts & tertial flight feather notches
    for k in range(3):
        px(wx - 3 + k * 2, wy, w_deep)
        px(wx - 3 + k * 2, wy - 1, mix(wing, b_hi, 0.55))
    crease((wx - 5, wy + 2, wx + 2, wy + 3, wx + 5, wy + 1), shade(b_sh, 0.72))


def draw_chicken(frame, silkie=False):
    body = "eb9c49" if silkie else "fff5e0"
    b_sh = "bd6c28" if silkie else "dec399"
    b_deep = "8f4b19" if silkie else "b8986c"
    b_hi = "ffd18c" if silkie else "ffffff"
    wing = "c9772e" if silkie else "ead5b3"
    comb = "d6322d" if silkie else "eb413b"
    leg = "c98d2f" if silkie else "e69b35"
    if frame == 3:
        _chicken_tail(14, 28, silkie, compact=True)
        sculpt(23, 30, 10.2, 5.9, body, hi=b_hi, sh=b_sh, deep=b_deep)
        _chicken_wing(21.8, 30.5, wing, b_hi, b_sh)
        sculpt(32, 26.8, 4.8, 4.5, body, hi=b_hi, sh=b_sh, deep=b_deep)
        crease((28, 25, 29, 29), b_sh)
        if silkie:
            ell(29.5, 23.2, 2.2, 1.6, b_hi, out=None, sh=body)
        for i, h_off in enumerate((0, -1.2, -0.3)):
            sculpt(30.2 + i * 2.0, 22.3 + h_off, 1.6, 1.9, comb, hi="ff8375", sh="991f1c")
        ell(34.2, 30.2, 1.4, 1.7, comb, out=None, sh="991f1c")
        pgon([(36, 27.0), (40.5, 28.4), (36, 29.6)], "f7b538", out=None)
        px(37, 27.6, "ffe896")
        rich_eye(32.5, 25.8, closed=True, brow=b_deep)
        px(31, 28.2, "f2a299")
        return
    if frame == 2:
        seg(19, 29, 19, 35, 2, shade(leg, 0.76), out=None)
        foot(19, 35, 4, shade(leg, 0.76))
        seg(25, 29, 25, 35, 2, leg, out=None)
        foot(25, 35, 4, leg)
        _chicken_tail(15, 20, silkie)
        sculpt(22, 25, 9.2, 5.9, body, hi=b_hi, sh=b_sh, deep=b_deep)
        _chicken_wing(20.8, 25, wing, b_hi, b_sh)
        sculpt(29.8, 26.8, 4.9, 4.5, body, hi=b_hi, sh=b_sh, deep=b_deep)
        sculpt(35, 29.8, 4.4, 4.1, body, hi=b_hi, sh=b_sh, deep=b_deep)
        for hk in range(3):
            px(29 + hk * 2, 25 + hk, b_sh)
        for i, h_off in enumerate((0, -1, 0)):
            sculpt(34 + i * 1.8, 25.3 + h_off, 1.5, 1.9, comb, hi="ff8375", sh="991f1c")
        ell(35, 33.2, 1.3, 1.8, comb, out=None, sh="991f1c")
        pgon([(38, 31.5), (42.5, 35), (36, 33.8)], "f7b538", out=None)
        px(39, 32.5, "ffe896")
        rich_eye(35.5, 28.8, iris="6b3529")
        grass_tuft(41, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(20, 29, 20 + s, 35 - l1, 2, shade(leg, 0.76), out=None)
        foot(20 + s, 35 - l1, 4, shade(leg, 0.76))
        seg(26, 29, 26 - s, 35 - l2, 2, leg, out=None)
        foot(26 - s, 35 - l2, 4, leg)
    _chicken_tail(15, 22 - bob, silkie)
    sculpt(22, 25 - bob, 9.2, 6.1, body, hi=b_hi, sh=b_sh, deep=b_deep)
    sculpt(28.2, 20.8 - bob, 5.6, 5.6, body, hi=b_hi, sh=b_sh, deep=b_deep)
    # Hackle neck feather scallops
    for hk in ((27, 21), (29, 22), (31, 23), (28, 24)):
        px(hk[0], hk[1] - bob, b_sh)
    sculpt(31, 15.8 - bob, 4.9, 4.7, body, hi=b_hi, sh=b_sh, deep=b_deep)
    if silkie:
        ell(28.2, 12.6 - bob, 2.2, 1.8, b_hi, out=None, sh=body)
    for i, h_off in enumerate((0, -1.2, -0.2)):
        sculpt(29.2 + i * 2.1, 10.8 + h_off - bob, 1.8, 2.3, comb, hi="ff8375", sh="991f1c")
    ell(34.2, 20.0 - bob, 1.6, 2.3, comb, out=None, hi="ff7568", sh="991f1c")
    pgon([(35, 15.6 - bob), (40.5, 17.3 - bob), (35, 19.0 - bob)], "f7b538", out=None)
    crease((35.5, 17.5 - bob, 39.5, 17.5 - bob), "b8721c")
    px(37, 16.5 - bob, "fff0a6")
    rich_eye(32, 14.8 - bob, iris="6b3529")
    ell(29.5, 17.2 - bob, 1.3, 1.1, "fff0e6" if silkie else "f5b2a8", out=None)
    _chicken_wing(21, 25 - bob + (1 if frame else 0), wing, b_hi, b_sh)


def draw_duck(frame):
    leg = "e38127"
    if frame == 3:
        # Drake black tail curl + creamy tail
        pgon([(12, 30), (6, 26), (11, 33)], "ebe6d8", out=None)
        P.draw.arc((7, 24, 13, 29), 30, 260, fill="#242936", width=2)
        sculpt(22, 31, 10.6, 5.7, "ded9cc", hi="faf8f2", sh="aba395", deep="827b6f")
        # Chestnut mallard breast bib
        sculpt(29.5, 31.2, 4.4, 3.8, "8f482c", hi="b86442", sh="66301c")
        sculpt(20.8, 30.5, 6.4, 3.4, "9c8e7b", hi="c7b9a5", sh="6e6253")
        rect(18, 29.5, 1, 3, "ffffff")
        rect(19, 29.5, 3, 3, "1f7c9e")
        px(20, 30, "6ee2f5")
        rect(22, 29.5, 1, 3, "211d29")
        sculpt(31.2, 26.2, 5.1, 4.5, "227855", hi="4ed192", sh="134a34", rim="85ffd0")
        rect(28, 29.2, 6, 1, "ffffff")
        sculpt(37.2, 27.8, 3.7, 1.7, "f2a93b", hi="ffe082", sh="bd7119")
        px(40, 27.8, "3b2a22")
        rich_eye(31.8, 25.2, closed=True)
        return
    if frame == 2:
        seg(19, 29, 19, 35, 2, shade(leg, 0.78), out=None)
        foot(19, 35, 5, shade(leg, 0.78), web=True)
        seg(25, 29, 25, 35, 2, leg, out=None)
        foot(25, 35, 5, leg, web=True)
        pgon([(13, 22), (7, 17), (11, 24)], "ebe6d8", out=None)
        P.draw.arc((7, 15, 13, 20), 30, 260, fill="#242936", width=2)
        sculpt(21, 25.5, 10.2, 5.9, "ded9cc", hi="faf8f2", sh="aba395", deep="827b6f")
        sculpt(28.5, 26.8, 4.5, 4.0, "8f482c", hi="b86442", sh="66301c")
        sculpt(20, 25, 6.4, 3.5, "9c8e7b", hi="c7b9a5", sh="6e6253")
        rect(17, 24.5, 1, 3, "ffffff")
        rect(18, 24.5, 3, 3, "1f7c9e")
        px(19, 25, "6ee2f5")
        rect(21, 24.5, 1, 3, "211d29")
        P.draw.line((30, 26, 33, 29), fill="#ffffff", width=4)
        sculpt(35, 30, 4.7, 4.1, "227855", hi="4ed192", sh="134a34", rim="85ffd0")
        sculpt(40, 33, 3.5, 1.7, "f2a93b", hi="ffe082", sh="bd7119")
        px(43, 33, "3b2a22")
        rich_eye(35.5, 28.8, iris="4d2a1e")
        grass_tuft(42, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(19, 29, 19 + s, 35 - l1, 2, shade(leg, 0.78), out=None)
        foot(19 + s, 35 - l1, 5, shade(leg, 0.78), web=True)
        seg(25, 29, 25 - s, 35 - l2, 2, leg, out=None)
        foot(25 - s, 35 - l2, 5, leg, web=True)
    pgon([(13, 24 - bob), (6, 19 - bob), (11, 26 - bob), (15, 27 - bob)], "ebe6d8", out=None)
    P.draw.arc((6, 17 - bob, 12, 22 - bob), 30, 250, fill="#242936", width=2)
    sculpt(21.8, 26 - bob, 10.6, 6.3, "ded9cc", hi="faf8f2", sh="aba395", deep="827b6f")
    # Vermiculated flank ticks & chestnut mallard breast
    for vx, vy in ((15, 26), (17, 28), (20, 29), (23, 29)):
        px(vx, vy - bob, "9e9687")
    sculpt(29.2, 24.5 - bob, 4.6, 4.6, "8f482c", hi="ba6543", sh="66301c")
    sculpt(20.6, 25.3 - bob, 6.6, 3.9, "9c8e7b", hi="c7b9a5", sh="6e6253")
    crease((15, 27 - bob, 24, 28 - bob), "5c5144")
    # Iridescent speculum bar framed by white & black
    rect(17, 24.5 - bob, 1, 3, "ffffff")
    rect(18, 24.5 - bob, 3, 3, "1f7c9e")
    px(19, 25 - bob, "73ebff")
    rect(21, 24.5 - bob, 1, 3, "211d29")
    # Crisp white neck collar + emerald head
    rect(28, 17 - bob, 5, 6, "227855")
    rect(27.5, 19.5 - bob, 6, 2, "ffffff")
    px(28, 20.5 - bob, "cfc9bc")
    sculpt(31.2, 14 - bob, 5.3, 4.7, "227855", hi="4ed192", sh="134a34", rim="85ffd0")
    px(29, 13 - bob, "2ca69c")
    sculpt(37.6, 15.5 - bob, 4.1, 1.9, "f2a93b", hi="ffe082", sh="bd7119")
    crease((34.5, 16 - bob, 41, 16 - bob), "9c5814")
    px(38, 14.8 - bob, "8c4d10")
    px(41, 15.5 - bob, "36251e")
    rich_eye(32.2, 12.8 - bob, iris="4d2a1e")


def draw_goose(frame):
    leg = "de7326"
    if frame == 3:
        pgon([(11, 30), (5, 26), (9, 31), (6, 32), (11, 34)], "e8e1d1", out=None)
        sculpt(22, 31, 11.4, 5.9, "fffaf0", hi="ffffff", sh="cfc5b4", deep="ad9f8c")
        sculpt(21, 30.4, 6.8, 3.6, "ebe4d5", hi="ffffff", sh="bfb4a2")
        for k in range(3):
            px(18 + k * 2, 30.5, "aba08e")
        crease((16, 32.5, 25, 32.5), "aba08e")
        sculpt(32, 25.8, 4.8, 4.2, "fffaf0", hi="ffffff", sh="cfc5b4")
        ell(35.2, 24.5, 1.7, 1.4, "e66a22", out=None, hi="ffa666")
        pgon([(35.5, 25.6), (41.5, 27.4), (35.5, 28.8)], "f08c2e", out=None)
        crease((36, 27.4, 40.5, 27.6), "b55b14")
        rich_eye(32.5, 24.8, closed=True)
        return
    if frame == 2:
        seg(19, 29, 19, 35, 2, shade(leg, 0.78), out=None)
        foot(19, 35, 6, shade(leg, 0.78), web=True)
        seg(25, 29, 25, 35, 2, leg, out=None)
        foot(25, 35, 6, leg, web=True)
        pgon([(12, 23), (5, 18), (9, 24), (6, 25), (11, 27)], "e8e1d1", out=None)
        sculpt(20, 26, 11.0, 6.5, "fffaf0", hi="ffffff", sh="cfc5b4", deep="ad9f8c")
        sculpt(19, 25, 6.7, 3.8, "ebe4d5", hi="ffffff", sh="bfb4a2")
        for k in range(3):
            px(16 + k * 2, 25, "aba08e")
        P.draw.line((28, 25, 34, 28, 37, 31), fill="#cfc5b4", width=6)
        P.draw.line((28, 24.5, 34, 27.5, 37, 30.5), fill="#fffaf0", width=4)
        sculpt(37.5, 31, 4.4, 3.9, "fffaf0", hi="ffffff", sh="cfc5b4")
        ell(40.0, 30.2, 1.5, 1.3, "e66a22", out=None, hi="ffa666")
        pgon([(40, 31.8), (44.5, 35), (39, 34.6)], "f08c2e", out=None)
        rich_eye(37.5, 29.8, iris="2f486e")
        grass_tuft(43, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(19, 29, 19 + s, 35 - l1, 2, shade(leg, 0.78), out=None)
        foot(19 + s, 35 - l1, 6, shade(leg, 0.78), web=True)
        seg(25, 29, 25 - s, 35 - l2, 2, leg, out=None)
        foot(25 - s, 35 - l2, 6, leg, web=True)
    pgon([(12, 24 - bob), (5, 19 - bob), (9, 24 - bob), (6, 26 - bob), (11, 28 - bob)], "e8e1d1", out=None)
    pgon([(12, 24 - bob), (7, 20 - bob), (11, 25 - bob)], "ffffff", out=None)
    sculpt(21, 26 - bob, 11.4, 6.9, "fffaf0", hi="ffffff", sh="cfc5b4", deep="ad9f8c")
    sculpt(20, 25 - bob, 7.0, 4.0, "ebe4d5", hi="ffffff", sh="bfb4a2")
    for k in range(3):
        px(16 + k * 2.5, 25 - bob, "a89d8a")
        px(16 + k * 2.5, 24 - bob, "ffffff")
    crease((15, 27.5 - bob, 25, 27.5 - bob), "a89d8a")
    # Graceful S-curved shaded neck
    P.draw.line((28, 25 - bob, 29.5, 17 - bob, 31, 10 - bob), fill="#cfc5b4", width=6)
    P.draw.line((29, 25 - bob, 30.5, 17 - bob, 31.8, 10 - bob), fill="#fffaf0", width=4)
    P.draw.line((30, 23 - bob, 31.2, 16 - bob, 32.2, 11 - bob), fill="#ffffff", width=2)
    sculpt(31.5, 9.5 - bob, 4.9, 4.3, "fffaf0", hi="ffffff", sh="cfc5b4")
    sculpt(35.2, 7.8 - bob, 1.9, 1.6, "e66a22", hi="ffa866", sh="b34812")
    pgon([(35, 8.8 - bob), (42.5, 11.0 - bob), (35, 12.4 - bob)], "f08c2e", out=None)
    crease((35.5, 11.0 - bob, 41.5, 11.2 - bob), "b35612")
    px(37, 9.8 - bob, "ffd985")
    px(37.5, 10.2 - bob, "8c410e")
    rich_eye(32, 8.4 - bob, iris="2f486e")


def draw_pheasant(frame):
    leg = "b56835"
    if frame == 3:
        pgon([(15, 31), (2, 27), (5, 31), (14, 34)], "c27a3a", out=None)
        for k in range(3):
            px(5 + k * 3, 29 + k // 2, "3d251c")
        sculpt(24, 31, 9.4, 5.5, "b84a28", hi="eb8246", sh="782c16", deep="541d0f")
        sculpt(23, 31, 5.6, 3.2, "94633c", hi="cfa065", sh="5e3c22")
        rect(29, 29.5, 5, 1, "fff8eb")
        sculpt(33, 27.3, 4.4, 3.9, "1f7560", hi="4cc7a4", sh="114538")
        ell(34.2, 27.5, 2.2, 1.7, "de3832", out=None, hi="ff7369")
        pgon([(36.5, 27.3), (41.2, 29), (36.5, 30.2)], "edb958", out=None)
        rich_eye(33.5, 26.6, closed=True)
        return
    if frame == 2:
        seg(21, 29, 21, 35, 2, shade(leg, 0.78), out=None)
        foot(21, 35, 4, shade(leg, 0.78))
        seg(26, 29, 26, 35, 2, leg, out=None)
        foot(26, 35, 4, leg)
        pgon([(17, 23), (1, 13), (5, 19), (2, 19), (13, 25)], "c27a3a", out=None)
        pgon([(16, 24), (4, 17), (14, 25)], "e3a556", out=None)
        for k in range(4):
            P.draw.line((4 + k * 3, 15 + k * 2, 5 + k * 3, 18 + k * 2), fill="#3d251c", width=1)
        sculpt(23, 25, 9.0, 5.6, "b84a28", hi="eb8246", sh="782c16", deep="541d0f")
        for sx, sy in ((26, 24), (28, 26), (25, 27)):
            px(sx, sy, "591e0e")
        sculpt(22, 25, 5.4, 3.3, "94633c", hi="cfa065", sh="5e3c22")
        rect(29, 26.5, 5, 2, "fff8eb")
        sculpt(33, 29, 4.3, 3.7, "1f7560", hi="4cc7a4", sh="114538")
        ell(34.2, 29.2, 2.2, 1.7, "de3832", out=None, hi="ff7369")
        pgon([(36.5, 31), (41.8, 34.5), (36, 33.2)], "edb958", out=None)
        rich_eye(33.5, 28.0, iris="d99b26")
        grass_tuft(41, 34)
        return
    bob = frame
    s = 4 if frame else -3
    l1 = 2 if frame else 0
    l2 = 0 if frame else 2
    if not _BODY_ONLY:
        seg(22, 29, 22 + s, 35 - l1, 2, shade(leg, 0.78), out=None)
        foot(22 + s, 35 - l1, 4, shade(leg, 0.78))
        seg(27, 29, 27 - s, 35 - l2, 2, leg, out=None)
        foot(27 - s, 35 - l2, 4, leg)
    lift = -3 if frame else 0
    pgon([(17, 24 - bob), (1, 14 + lift), (5, 20 + lift), (1, 20 + lift), (12, 26 - bob)], "c27a3a", out=None)
    pgon([(16, 24.5 - bob), (3, 17 + lift), (14, 26.5 - bob)], "e6aa5c", out=None)
    for k in range(5):
        P.draw.line((3 + k * 2.6, 15.5 + lift + k * 1.6, 4 + k * 2.6, 18.5 + lift + k * 1.6), fill="#3d241b", width=1)
    sculpt(24, 25 - bob, 9.0, 5.9, "b84a28", hi="eb8246", sh="782c16", deep="541d0f")
    # Copper-bronze scaled breast plumage
    for sx, sy in ((27, 22), (29, 24), (27, 26), (30, 26), (25, 28)):
        px(sx, sy - bob, "5c1f10")
        px(sx, sy - 1 - bob, "ff9e5e")
    sculpt(22.8, 25 - bob, 5.6, 3.5, "94633c", hi="cfa065", sh="5e3c22")
    for wx in (20, 22, 24):
        px(wx, 25 - bob, "f2dfc2")
        px(wx, 26 - bob, "4f301a")
    sculpt(31, 18 - bob, 4.6, 4.9, "1b6b5a", hi="3eb89a", sh="0f3d33")
    rect(28, 20.8 - bob, 6, 2, "fffaf0")
    px(28, 22 - bob, "cfc5b2")
    sculpt(33, 13.8 - bob, 4.4, 3.9, "227863", hi="50cfb0", sh="114236", rim="9effe2")
    pgon([(30, 10 - bob), (26.5, 7.5 - bob), (32, 11 - bob)], "184f42", out=None)
    sculpt(34.2, 14.2 - bob, 2.4, 2.0, "de3530", hi="ff756b", sh="961c1c")
    pgon([(36.5, 13.3 - bob), (42.0, 15.0 - bob), (36.5, 16.6 - bob)], "edb958", out=None)
    px(38, 14.2 - bob, "fff0a8")
    rich_eye(33.6, 12.8 - bob, iris="f0b229")


# ==================== 2. 猛禽 (owl, falcon) ====================

def draw_owl(frame):
    base = "966951"
    hi = "cfa07e"
    dark = "5c3c2e"
    deep = "3d261e"
    belly = "f2e0c2"
    if frame in (2, 3):
        bob = 4 if frame == 3 else 2
        pgon([(19, 29 + bob), (24, 35 + bob), (29, 29 + bob)], dark, out=None)
        sculpt(24, 25 + bob, 8.8, 7.8, base, hi=hi, sh=dark, deep=deep)
        sculpt(24, 26.5 + bob, 5.8, 5.2, belly, hi="fff8eb", sh="cfb896")
        for sx, sy in ((21, 25), (26, 25), (23.5, 27), (21.5, 29), (25.5, 29)):
            px(sx, sy + bob, "754e3d")
            px(sx + 1, sy + 1 + bob, "754e3d")
        for side in (-1, 1):
            sculpt(24 + side * 7.3, 25 + bob, 3.0, 5.8, dark, hi=hi, sh=deep)
            for fy in (23, 26, 29):
                px(24 + side * 7, fy + bob, hi)
            pgon([(24 + side * 3.8, 13 + bob), (24 + side * 8.5, 6.5 + bob), (24 + side * 6.8, 14 + bob)], dark, out=None)
            px(24 + side * 6.5, 9.5 + bob, hi)
        sculpt(24, 15.8 + bob, 7.4, 6.0, base, hi=hi, sh=dark, deep=deep)
        # Heart-shaped facial disc with dark ruff border
        ell(20.8, 16.4 + bob, 3.9, 3.7, dark, out=None)
        ell(27.2, 16.4 + bob, 3.9, 3.7, dark, out=None)
        sculpt(20.8, 16.4 + bob, 3.4, 3.2, belly, hi="fffaf0", sh="d6c09e")
        sculpt(27.2, 16.4 + bob, 3.4, 3.2, belly, hi="fffaf0", sh="d6c09e")
        if frame == 3:
            rich_eye(19.8, 15.5 + bob, closed=True, brow=dark)
            rich_eye(26.2, 15.5 + bob, closed=True, brow=dark)
        else:
            for ex in (19.2, 25.6):
                rect(ex, 14.8 + bob, 3, 3, "ffbe3b")
                px(ex, 16.8 + bob, "d97e16")
                rect(ex + 1, 15.5 + bob, 2, 2, INK)
                px(ex + 1, 14.8 + bob, "fffef5")
            crease((18, 13.8 + bob, 22, 14.6 + bob), dark)
            crease((30, 13.8 + bob, 26, 14.6 + bob), dark)
        pgon([(22.5, 17.6 + bob), (25.5, 17.6 + bob), (24, 21.2 + bob)], "e0912b", out=None)
        px(24, 18.2 + bob, "ffd97d")
        px(24, 20.4 + bob, "5c3416")
        if frame == 2:
            for tx in (20, 25.5):
                rect(tx, 33 + bob, 3, 2, "e3a040")
                px(tx, 35 + bob, INK)
                px(tx + 2, 35 + bob, INK)
        return
    bob = -1 if frame else 0
    w_tip_y = 26 if frame else 9
    w_mid_y = 22 if frame else 15
    if not _BODY_ONLY:
        for side in (-1, 1):
            cx = 24
            pts = [(cx + side * 6, 18 + bob), (cx + side * 14, w_mid_y + bob),
                   (cx + side * 22.5, w_tip_y + bob), (cx + side * 19.5, w_tip_y + (5.5 if not frame else 3.5) + bob),
                   (cx + side * 12, w_mid_y + 7.5 + bob), (cx + side * 5, 27 + bob)]
            pgon(pts, dark, out=None)
            pgon([(cx + side * 6, 18.5 + bob), (cx + side * 14, w_mid_y + 0.5 + bob),
                  (cx + side * 20.5, w_tip_y + 1.5 + bob), (cx + side * 12, w_mid_y + 5.5 + bob)], base, out=None)
            pgon([(cx + side * 6.5, 19 + bob), (cx + side * 13.5, w_mid_y + 1 + bob),
                  (cx + side * 18, w_tip_y + 2 + bob), (cx + side * 11.5, w_mid_y + 3.8 + bob)], hi, out=None)
            for k in range(4):
                P.draw.line((cx + side * (10 + k * 3), (w_mid_y + w_tip_y) // 2 + 1 + bob,
                             cx + side * (11 + k * 3), (w_mid_y + w_tip_y) // 2 + 4 + bob), fill="#" + deep, width=1)
    pgon([(18.5, 28 + bob), (24, 34.5 + bob), (29.5, 28 + bob)], dark, out=None)
    rect(21, 31 + bob, 6, 1, hi)
    sculpt(24, 24 + bob, 8.4, 7.8, base, hi=hi, sh=dark, deep=deep)
    sculpt(24, 25.6 + bob, 6.0, 5.3, belly, hi="fff8eb", sh="cfb896")
    for sx, sy in ((21, 24), (26, 24), (23.5, 26), (21.5, 28), (25.5, 28)):
        px(sx, sy + bob, "754e3d")
        px(sx + 1, sy + 1 + bob, "754e3d")
    for side in (-1, 1):
        pgon([(24 + side * 3.8, 12 + bob), (24 + side * 9.2, 4.5 + bob), (24 + side * 7.2, 13 + bob)], dark, out=None)
        px(24 + side * 7.0, 8.0 + bob, hi)
    sculpt(24, 14 + bob, 7.6, 6.3, base, hi=hi, sh=dark, deep=deep)
    ell(20.8, 14.5 + bob, 4.0, 3.8, dark, out=None)
    ell(27.2, 14.5 + bob, 4.0, 3.8, dark, out=None)
    sculpt(20.8, 14.5 + bob, 3.5, 3.3, belly, hi="fffaf0", sh="d6c09e")
    sculpt(27.2, 14.5 + bob, 3.5, 3.3, belly, hi="fffaf0", sh="d6c09e")
    for ex in (19.2, 25.6):
        rect(ex, 13 + bob, 3, 3, "ffbe3b")
        px(ex, 15 + bob, "d97e16")
        rect(ex + 1, 13.8 + bob, 2, 2, INK)
        px(ex + 1, 13 + bob, "fffef5")
    crease((18, 12 + bob, 22.5, 13 + bob), dark)
    crease((30, 12 + bob, 25.5, 13 + bob), dark)
    pgon([(22.5, 15.8 + bob), (25.5, 15.8 + bob), (24, 19.4 + bob)], "e0912b", out=None)
    px(24, 16.5 + bob, "ffd97d")
    px(24, 18.6 + bob, "5c3416")
    for tx in (20, 25.5):
        rect(tx, 31 + bob, 3, 2, "e3a040")
        px(tx, 33 + bob, INK)
        px(tx + 2, 33 + bob, INK)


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

def _cow_spots(ox, oy):
    for cx, cy, rx, ry in ((ox - 5, oy - 3, 4.1, 2.9), (ox + 3, oy + 1.8, 3.5, 2.5), (ox + 6.5, oy - 4.2, 2.2, 1.7)):
        ell(cx, cy, rx, ry, "382830", out=None, hi="523d47", sh="261a21")


def draw_cow(frame):
    c = "fff7ea"
    sh = "d6c7b2"
    deep = "b3a189"
    if frame == 3:
        seg(10, 30, 6, 34, 2, "4a3438", out=None)
        ell(5.5, 34.5, 1.8, 1.4, "382830", out=None)
        sculpt(21, 29, 12.8, 7.3, c, hi="ffffff", sh=sh, deep=deep)
        _cow_spots(21, 29)
        crease((15, 28, 16, 33), deep)
        tucked_paw(13, 35, c, "4a3535")
        tucked_paw(28, 35, c, "4a3535")
        rect(29.5, 32, 5, 2, "c93b34")
        ell(32.5, 34.2, 1.5, 1.5, "f5c94d", out=None, hi="fff5a8")
        sculpt(34, 27.8, 6.0, 5.3, c, hi="ffffff", sh=sh, deep=deep)
        crease((28.5, 25, 29, 31), deep)
        ell(31, 24, 2.2, 1.6, "382830", out=None)
        ell(29, 26.5, 2.3, 1.4, "382830", out=None)
        px(29, 26.5, "f0b1b5")
        P.draw.line((31, 23, 29, 19.5, 31, 17.5), fill="#f2d699", width=2)
        P.draw.line((37, 23, 39, 19.5, 37, 17.5), fill="#f2d699", width=2)
        px(31, 17.5, "8c6e4d")
        px(37, 17.5, "8c6e4d")
        sculpt(36.2, 31.4, 4.2, 2.5, "f7b2b5", hi="ffdbe0", sh="cc7e85")
        px(34.8, 31.2, "593036")
        px(37.6, 31.2, "593036")
        rich_eye(33, 26.8, closed=True, brow="6e5849")
        return
    if frame == 2:
        q_leg(14, 25, 14, 35, 3, "fff6e8", "4a3535", far=True)
        q_leg(27, 25, 27, 35, 3, "fff6e8", "4a3535", far=True)
        seg(10, 21, 5.5, 28, 2, "4a3438", out=None)
        ell(5, 28.8, 1.8, 2.2, "382830", out=None)
        sculpt(21, 22, 12.2, 7.7, c, hi="ffffff", sh=sh, deep=deep)
        sculpt(18.2, 29.2, 3.9, 2.3, "f5aeb5", hi="ffd6dc", sh="c97f88")
        _cow_spots(21, 22)
        crease((15, 21, 16, 26), deep)
        q_leg(16, 26, 16, 36, 3, c, "4a3535")
        q_leg(28, 26, 28, 36, 3, c, "4a3535")
        P.draw.line((29.5, 22, 35, 29), fill="#" + sh, width=7)
        P.draw.line((30, 21.5, 35.5, 28.5), fill="#" + c, width=5)
        rect(31, 25, 3, 4, "c93b34")
        ell(32, 29.5, 1.5, 1.5, "f5c94d", out=None, hi="fff5a8")
        sculpt(36, 29, 5.6, 4.9, c, hi="ffffff", sh=sh, deep=deep)
        ell(32, 27.5, 2.2, 1.3, "382830", out=None)
        P.draw.line((34, 24.5, 33, 20.5), fill="#f2d699", width=2)
        P.draw.line((38, 24.5, 40, 20.5), fill="#f2d699", width=2)
        sculpt(39.2, 32.4, 3.9, 2.4, "f7b2b5", hi="ffdbe0", sh="cc7e85")
        px(38, 32.2, "593036")
        px(40.5, 32.2, "593036")
        rich_eye(36, 27.8, iris="4d332c", brow="6e5849")
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, "fff6e8", "4a3535", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 3, "fff6e8", "4a3535", far=True, lift=(0 if frame else 2))
    seg(10, 21 - bob, 5, 27 + frame, 2, "4a3438", out=None)
    ell(4.5, 28.2 + frame, 2.0, 2.6, "382830", out=None, hi="59434f")
    sculpt(21, 22 - bob, 12.2, 7.9, c, hi="ffffff", sh=sh, deep=deep)
    sculpt(18.2, 29.2 - bob, 3.9, 2.3, "f5aeb5", hi="ffd6dc", sh="c97f88")
    px(17, 31 - bob, "d98992")
    px(19.5, 31 - bob, "d98992")
    _cow_spots(21, 22 - bob)
    crease((14.5, 21 - bob, 15.5, 26 - bob), deep)
    crease((26.5, 20 - bob, 27.5, 26 - bob), deep)
    q_leg(16, 26, 16 - s, 36, 3, c, "4a3535", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, c, "4a3535", lift=(2 if frame else 0))
    # Collar & golden cowbell
    rect(29.5, 23.5 - bob, 5, 2, "c93b34")
    px(30, 23.5 - bob, "ff756b")
    sculpt(32.5, 26.5 - bob, 1.8, 1.8, "f5c94d", hi="fff7b2", sh="b5811c")
    sculpt(33.2, 17.8 - bob, 6.3, 5.9, c, hi="ffffff", sh=sh, deep=deep)
    crease((27.8, 16 - bob, 28.5, 22 - bob), deep)
    ell(30.5, 13.8 - bob, 2.5, 1.8, "382830", out=None)
    P.draw.line((30, 13 - bob, 28, 9 - bob, 30, 6.8 - bob), fill="#f2d699", width=2)
    P.draw.line((36, 13 - bob, 38, 9 - bob, 36, 6.8 - bob), fill="#f2d699", width=2)
    px(30, 6.8 - bob, "8c6e4d")
    px(36, 6.8 - bob, "8c6e4d")
    ell(27.8, 16 - bob, 2.5, 1.4, "382830", out=None)
    px(28, 16 - bob, "f0afb5")
    ell(38.4, 16 - bob, 2.4, 1.4, c, out=None, sh=sh)
    px(38.4, 16 - bob, "f5b5bc")
    sculpt(35.6, 21.4 - bob, 4.4, 2.7, "f7b2b5", hi="ffdbe0", sh="cc7e85")
    px(34, 21.2 - bob, "593036")
    px(37.2, 21.2 - bob, "593036")
    crease((34, 22.8 - bob, 37, 22.8 - bob), "b86c74")
    rich_eye(32, 16.2 - bob, iris="4d332c", brow="6e5849")


def _wool_coat(puffs, bob=0):
    # Base fleece shadow + layered individual wool puffs with curl dimples so fleece feels cloud-soft
    for cx, cy, rx, ry in puffs:
        sculpt(cx, cy - bob, rx, ry, "fff8eb", hi="ffffff", sh="ded0b8", deep="bfb097")
    for cx, cy, rx, ry in puffs[1:-1]:
        P.draw.arc((cx - 2, cy - bob - 1, cx + 2, cy - bob + 2), 20, 170, fill="#cbbba2", width=1)


def draw_sheep(frame):
    face_c = "634840"
    face_hi = "8a685c"
    face_sh = "422e29"
    if frame == 3:
        _wool_coat(((12, 30, 5.1, 4.7), (17, 26, 5.7, 4.9), (24, 25.5, 6.1, 4.9),
                    (29, 29, 5.3, 4.6), (22, 31, 7.9, 5.1), (15, 32, 5.5, 4.3), (26, 32, 5.5, 4.3)))
        tucked_paw(15, 35, face_c, "2e201e")
        tucked_paw(27, 35, face_c, "2e201e")
        sculpt(34.2, 29.8, 4.9, 4.5, face_c, hi=face_hi, sh=face_sh)
        ell(30.2, 29.5, 2.1, 2.8, face_sh, out=None)
        px(30.5, 29.8, "b87d76")
        sculpt(34, 25.8, 3.5, 2.2, "fff8eb", hi="ffffff", sh="ded0b8")
        rich_eye(34.5, 29.2, closed=True)
        px(33, 31.2, "d9968f")
        return
    if frame == 2:
        q_leg(14, 25, 14, 35, 3, "5c423b", "332422", far=True)
        q_leg(26, 25, 26, 35, 3, "5c423b", "332422", far=True)
        q_leg(17, 26, 17, 36, 3, "6b4d45", "332422")
        q_leg(28, 26, 28, 36, 3, "6b4d45", "332422")
        _wool_coat(((11, 22, 5.2, 5.0), (17, 17.5, 5.7, 5.1), (24, 17.5, 6.1, 5.1),
                    (28.5, 22, 5.3, 4.7), (22, 23, 7.7, 5.5), (15, 25, 5.6, 4.5), (26, 25, 5.5, 4.5)))
        sculpt(35, 29.5, 4.8, 4.3, face_c, hi=face_hi, sh=face_sh)
        ell(31.2, 28.5, 2.0, 2.6, face_sh, out=None)
        sculpt(34, 25.6, 3.3, 2.0, "fff8eb", hi="ffffff", sh="ded0b8")
        rich_eye(35.5, 28.8, iris="36241f")
        px(38.5, 31, "2e1e1b")
        grass_tuft(40, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, "5c423b", "332422", far=True, lift=(2 if frame else 0))
    q_leg(26, 25, 26 - s, 35, 3, "5c423b", "332422", far=True, lift=(0 if frame else 2))
    q_leg(17, 26, 17 - s, 36, 3, "6b4d45", "332422", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, "6b4d45", "332422", lift=(2 if frame else 0))
    ell(10, 22 - bob, 2.4, 2.6, "ded0b8", out=None, hi="fff8eb")
    _wool_coat(((12, 22, 5.3, 5.1), (17, 16.8, 5.7, 5.3), (24, 16.4, 6.1, 5.3),
                (29, 21, 5.3, 4.9), (22, 23, 7.7, 5.6), (15, 25, 5.6, 4.7), (26, 25, 5.5, 4.6)), bob=bob)
    sculpt(34.2, 19.5 - bob, 5.1, 4.7, face_c, hi=face_hi, sh=face_sh)
    ell(29.5, 18.8 - bob, 2.3, 3.1, face_sh, out=None, hi=face_c)
    px(29.8, 19.2 - bob, "b87d76")
    sculpt(34, 14.8 - bob, 3.7, 2.4, "fff8eb", hi="ffffff", sh="ded0b8")
    rich_eye(34.6, 18.2 - bob, iris="36241f")
    px(38, 20.6 - bob, "2e1e1b")
    px(37.5, 21.5 - bob, "2e1e1b")
    px(32.5, 21.2 - bob, "e39a91")


def draw_pig(frame):
    c = "f7a399"
    hi = "ffd2cc"
    sh = "d4726c"
    deep = "ad5250"
    if frame == 3:
        P.draw.arc((5, 27, 12, 34), 20, 310, fill="#" + sh, width=2)
        sculpt(22, 30, 12.4, 6.9, c, hi=hi, sh=sh, deep=deep)
        crease((15, 29, 16, 33), sh)
        tucked_paw(14, 35, c, "824949")
        tucked_paw(29, 35, c, "824949")
        sculpt(33.2, 29.4, 6.0, 5.2, c, hi=hi, sh=sh, deep=deep)
        crease((28, 27, 29, 32), sh)
        pgon([(30, 26), (27.5, 21.5), (33, 24)], sh, out=None)
        px(29.5, 23.5, deep)
        sculpt(39.2, 31.3, 3.3, 2.5, "eb7e7b", hi="ffbcb8", sh="b54d4d")
        px(38.4, 31, "612629")
        px(40.4, 31, "612629")
        rich_eye(34, 28.4, closed=True, brow=deep)
        px(32, 30.8, "ff7575")
        return
    if frame == 2:
        q_leg(14, 26, 14, 35, 3, c, "824949", far=True)
        q_leg(27, 26, 27, 35, 3, c, "824949", far=True)
        P.draw.arc((5, 19, 12, 26), 20, 310, fill="#" + sh, width=2)
        sculpt(21, 24, 11.6, 7.3, c, hi=hi, sh=sh, deep=deep)
        q_leg(16, 27, 16, 36, 3, c, "824949")
        q_leg(28, 27, 28, 36, 3, c, "824949")
        sculpt(33.2, 28, 6.0, 5.3, c, hi=hi, sh=sh, deep=deep)
        crease((28, 25, 29, 30), sh)
        pgon([(30, 24), (27.5, 19.5), (33, 22)], sh, out=None)
        px(29.5, 21.5, deep)
        sculpt(38.8, 31.8, 3.5, 2.5, "eb7e7b", hi="ffbcb8", sh="b54d4d")
        px(38, 31.5, "612629")
        px(40, 31.5, "612629")
        rich_eye(34, 26.8, iris="593234", brow=deep)
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 26, 14 + s, 35, 3, c, "824949", far=True, lift=(2 if frame else 0))
    q_leg(27, 26, 27 - s, 35, 3, c, "824949", far=True, lift=(0 if frame else 2))
    P.draw.arc((4, 18 - bob, 12, 26 - bob), 20, 315, fill="#" + sh, width=2)
    px(6, 19 - bob, hi)
    sculpt(21, 24 - bob, 11.7, 7.7, c, hi=hi, sh=sh, deep=deep)
    crease((14.5, 23 - bob, 15.5, 28 - bob), sh)
    q_leg(16, 27, 16 - s, 36, 3, c, "824949", lift=(0 if frame else 2))
    q_leg(29, 27, 29 + s, 36, 3, c, "824949", lift=(2 if frame else 0))
    sculpt(32.2, 19.8 - bob, 6.5, 5.9, c, hi=hi, sh=sh, deep=deep)
    crease((26.8, 18 - bob, 27.8, 24 - bob), sh)
    pgon([(29, 16 - bob), (26.5, 10.5 - bob), (32.5, 13.8 - bob)], sh, out=None)
    px(29, 13 - bob, deep)
    pgon([(34, 15 - bob), (35.5, 9.8 - bob), (38.5, 15 - bob)], c, out=None)
    px(35.8, 12.5 - bob, sh)
    sculpt(38.8, 21.4 - bob, 3.7, 2.9, "eb7e7b", hi="ffbcb8", sh="b54d4d")
    px(37.6, 21 - bob, "612629")
    px(40.2, 21 - bob, "612629")
    crease((35.5, 23.2 - bob, 38, 23.6 - bob), deep)
    rich_eye(33.5, 18.2 - bob, iris="593234", brow=deep)
    ell(31.2, 21.5 - bob, 1.5, 1.0, "ff7578", out=None)


def _goat_horns(hx, hy, h_col, wild=False):
    h_sh = shade(h_col, 0.72)
    h_hi = mix(h_col, "ffffff", 0.35)
    span = 9 if wild else 7
    P.draw.line((hx + 2, hy - 0.5, hx - 1, hy - 5.5, hx - span + 2, hy - 4.5), fill="#" + h_sh, width=2)
    P.draw.line((hx, hy, hx - 3, hy - 5, hx - span, hy - 3.5), fill="#" + h_col, width=2)
    px(hx - 1, hy - 2, h_hi)
    px(hx - 3, hy - 5, h_hi)
    px(hx - 5, hy - 4, h_sh)


def draw_goat(frame, wild=False):
    c = "b39074" if wild else "f2e1c6"
    hi = "d9baa0" if wild else "fffcf2"
    sh = "856750" if wild else "ccb493"
    deep = "5e4636" if wild else "a89070"
    leg_c = "614a3a" if wild else "baa082"
    h_col = "785d47" if wild else "dec79e"
    beard = "6e5443" if wild else "fff6e3"
    if frame == 3:
        sculpt(22, 30, 10.8, 5.9, c, hi=hi, sh=sh, deep=deep)
        if wild:
            P.draw.line((13, 25.5, 29, 25.5), fill="#" + deep, width=2)
        tucked_paw(15, 35, leg_c, "382926")
        tucked_paw(28, 35, leg_c if wild else c, "382926")
        sculpt(33.5, 27.3, 5.2, 4.4, c, hi=hi, sh=sh, deep=deep)
        _goat_horns(31, 24, h_col, wild)
        ell(29, 27, 2.4, 1.3, sh, out=None)
        pgon([(35, 30.8), (37.2, 35.2), (33, 32.8)], beard, out=None)
        rich_eye(34.5, 26.6, closed=True, brow=deep)
        return
    if frame == 2:
        q_leg(15, 25, 15, 35, 3, leg_c, "382926", far=True)
        q_leg(26, 25, 26, 35, 3, leg_c, "382926", far=True)
        pgon([(11, 20), (7.5, 13.5), (14, 18)], c, out=None)
        px(9, 15, hi)
        sculpt(21, 23, 10.0, 5.9, c, hi=hi, sh=sh, deep=deep)
        if wild:
            P.draw.line((13, 18, 28, 18.5), fill="#" + deep, width=2)
            P.draw.line((25, 18.5, 25, 25), fill="#" + deep, width=2)
        q_leg(17, 26, 17, 36, 3, leg_c if wild else c, "382926")
        q_leg(28, 26, 28, 36, 3, leg_c if wild else c, "382926")
        P.draw.line((28, 23, 35, 29), fill="#" + sh, width=7)
        P.draw.line((28.5, 22.5, 35.5, 28.5), fill="#" + c, width=5)
        sculpt(36, 29.8, 5.0, 4.2, c, hi=hi, sh=sh, deep=deep)
        _goat_horns(34, 26, h_col, wild)
        pgon([(37, 32.5), (38.5, 36), (35, 34)], beard, out=None)
        rich_eye(36.5, 28.8, iris="d9a129", brow=deep)
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(15, 25, 15 + s, 35, 3, leg_c, "382926", far=True, lift=(2 if frame else 0))
    q_leg(26, 25, 26 - s, 35, 3, leg_c, "382926", far=True, lift=(0 if frame else 2))
    pgon([(11, 20 - bob), (7.5, 13.5 - bob), (14, 18 - bob)], c, out=None)
    px(9, 15 - bob, hi)
    sculpt(21, 23 - bob, 10.0, 6.1, c, hi=hi, sh=sh, deep=deep)
    if wild:
        P.draw.line((13, 18 - bob, 28, 18.5 - bob), fill="#" + deep, width=2)
        P.draw.line((26, 18.5 - bob, 25, 25 - bob), fill="#" + deep, width=2)
    else:
        ell(21, 26.5 - bob, 7.0, 2.0, "fffdf7", out=None)
    crease((15, 22 - bob, 16, 26 - bob), deep)
    q_leg(17, 26, 17 - s, 36, 3, leg_c if wild else c, "382926", lift=(0 if frame else 2))
    q_leg(28, 26, 28 + s, 36, 3, leg_c if wild else c, "382926", lift=(2 if frame else 0))
    P.draw.line((27.5, 21 - bob, 31, 14.5 - bob), fill="#" + sh, width=7)
    P.draw.line((28.2, 20.5 - bob, 31.5, 14.5 - bob), fill="#" + c, width=5)
    sculpt(33.6, 15 - bob, 5.3, 4.5, c, hi=hi, sh=sh, deep=deep)
    sculpt(38.6, 16.5 - bob, 3.0, 2.3, c, hi=hi, sh=sh, deep=deep)
    _goat_horns(31, 11 - bob, h_col, wild)
    pgon([(35, 18.8 - bob), (37.2, 24.2 - bob), (33, 21 - bob)], beard, out=None)
    ell(28.8, 14.5 - bob, 2.7, 1.4, sh, out=None, hi=c)
    px(28.8, 14.5 - bob, "e3a8a1" if not wild else deep)
    # Amber goat eye
    rect(34, 13.5 - bob, 3, 2, "f2c64b")
    rect(34.5, 14 - bob, 2, 1, INK)
    px(34, 13.5 - bob, "fffef2")
    px(40.6, 16.2 - bob, "332320")


def draw_rabbit(frame, wild=False):
    c = "ad8460" if wild else "fff8ec"
    hi = "d6b28d" if wild else "ffffff"
    sh = "7d5b3f" if wild else "ded0ba"
    deep = "593f2b" if wild else "bfb099"
    belly = "f5ebd8" if wild else "ffffff"
    ear_in = "cc8a78" if wild else "f7b2b5"
    if frame == 3:
        sculpt(12.8, 30, 3.5, 3.1, belly, hi="ffffff", sh=sh)
        sculpt(23, 30.5, 9.4, 5.5, c, hi=hi, sh=sh, deep=deep)
        ell(23, 33.5, 6.8, 1.8, belly, out=None)
        crease((18, 29.5, 21, 33.5), sh)
        sculpt(30.6, 28.8, 5.6, 4.7, c, hi=hi, sh=sh, deep=deep)
        sculpt(24.5, 25.3, 5.2, 2.0, c, hi=hi, sh=sh, deep=deep)
        ell(25.0, 25.4, 3.2, 1.0, ear_in, out=None)
        if wild:
            rect(19.5, 24.8, 2, 2, deep)
        rich_eye(31.5, 28.3, closed=True, brow=deep)
        px(35.2, 29.5, "f28a8a")
        return
    if frame == 2:
        sculpt(12.8, 27, 3.5, 3.3, belly, hi="ffffff", sh=sh)
        sculpt(21, 27, 8.4, 5.9, c, hi=hi, sh=sh, deep=deep)
        ell(21.5, 30.5, 5.8, 1.8, belly, out=None)
        sculpt(18, 32, 4.8, 2.4, sh, hi=c, sh=deep)
        crease((16, 28.5, 20.5, 31), deep)
        sculpt(30.2, 27.5, 5.6, 4.9, c, hi=hi, sh=sh, deep=deep)
        ell(32.5, 29.2, 3.0, 2.2, belly, out=None)
        for ex, dx in ((26.2, -0.5), (29.6, 0.5)):
            sculpt(ex, 19.2, 2.2, 5.2, c, hi=hi, sh=sh, deep=deep)
            ell(ex + 0.2, 19.8, 1.1, 3.3, ear_in, out=None)
            if wild:
                rect(ex - 1, 14.2, 2, 2, deep)
        rich_eye(31.5, 26.3, iris="52292d")
        px(35, 28.5, "f28a8a")
        grass_tuft(37, 33)
        return
    hop = -3 if frame else 0
    sculpt(12.8, 26 + hop, 3.7, 3.5, belly, hi="ffffff", sh=sh)
    sculpt(21, 26 + hop, 8.4, 6.3, c, hi=hi, sh=sh, deep=deep)
    ell(22, 29.5 + hop, 5.8, 2.0, belly, out=None)
    crease((16.5, 25 + hop, 19.5, 29.5 + hop), deep)
    if not _BODY_ONLY:
        sculpt(17 - (2 if frame else 0), 32 + (hop if frame else 0), 4.9, 2.5, sh, hi=c, sh=deep)
        sculpt(28 + (3 if frame else 0), 32 + (hop if frame else 0), 2.9, 1.9, belly if wild else c, hi="ffffff", sh=sh)
    for ex, tilt in ((25.2, -2), (29.6, 1)):
        ecx = ex + tilt * 0.5
        sculpt(ecx, 11.2 + hop, 2.3, 6.0, c, hi=hi, sh=sh, deep=deep)
        ell(ecx + 0.2, 12.0 + hop, 1.1, 3.9, ear_in, out=None)
        if wild:
            rect(ecx - 1, 5.5 + hop, 2, 2, deep)
    sculpt(28.8, 20.8 + hop, 6.0, 5.3, c, hi=hi, sh=sh, deep=deep)
    ell(31.5, 22.5 + hop, 3.2, 2.4, belly, out=None, hi="ffffff")
    if wild:
        ell(30.5, 19.5 + hop, 2.2, 2.0, belly, out=None)
    rich_eye(30.5, 19.2 + hop, iris="592830")
    px(34.2, 21.5 + hop, "f28588")
    px(31, 22.8 + hop, "cfa893" if wild else "e6bdb8")
    px(29, 22.8 + hop, "f7b2a6")


# ==================== 4. 伙伴 (dog, cat, badger) ====================

def draw_dog(frame):
    c = "cc7a38"
    hi = "f2a963"
    sh = "965020"
    deep = "6b3615"
    chest = "fae6c3"
    if frame == 3:
        sculpt(11.8, 31, 4.4, 2.5, c, hi=chest, sh=sh)
        sculpt(22, 30, 10.8, 5.7, c, hi=hi, sh=sh, deep=deep)
        ell(22, 33.2, 7.5, 2.0, chest, out=None)
        sculpt(35.2, 34, 4.5, 2.1, chest, hi="fffaf0", sh="d6be98")
        rect(28, 31.5, 5, 2, "db3830")
        px(31, 33.2, "ffd95e")
        sculpt(33.2, 28.8, 5.8, 4.9, c, hi=hi, sh=sh, deep=deep)
        sculpt(29.5, 29.8, 2.5, 3.9, "66371e", hi="8c5030", sh="452312")
        sculpt(37.6, 30.4, 3.2, 2.1, chest, hi="fffaf0", sh="d6be98")
        rect(39.2, 29.3, 2, 2, INK)
        px(39.2, 29.3, "736875")
        rich_eye(33.5, 27.8, closed=True, brow=chest)
        return
    if frame == 2:
        q_leg(14, 25, 14, 35, 3, c, chest, far=True)
        q_leg(27, 25, 27, 35, 3, c, chest, far=True)
        P.draw.line((11, 21, 7, 16, 8, 13), fill="#" + c, width=3)
        P.draw.line((10, 19, 8, 15), fill="#" + chest, width=1)
        sculpt(21, 23.5, 10.2, 5.7, c, hi=hi, sh=sh, deep=deep)
        ell(21.5, 26.8, 7.2, 2.0, chest, out=None)
        q_leg(16, 26, 16, 36, 3, c, chest)
        q_leg(28, 26, 28, 36, 3, c, chest)
        rect(28.5, 24, 4, 4, "db3830")
        px(30.5, 28, "ffd95e")
        sculpt(34.2, 27, 5.4, 4.7, c, hi=hi, sh=sh, deep=deep)
        sculpt(30.8, 27.5, 2.3, 3.9, "66371e", hi="8c5030", sh="452312")
        sculpt(38.6, 30, 3.2, 2.3, chest, hi="fffaf0", sh="d6be98")
        rect(40.2, 28.8, 2, 2, INK)
        rich_eye(34.5, 25.8, iris="59331e", brow=chest)
        grass_tuft(42, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, c, chest, far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 3, c, chest, far=True, lift=(0 if frame else 2))
    tw = -2 if frame else 0
    # Fluffy curled Shiba/shepherd bicolor tail
    P.draw.line((11, 21 - bob, 6, 15 + tw, 8, 11 + tw), fill="#" + c, width=4)
    P.draw.line((9.5, 19 - bob, 6.8, 14.5 + tw, 8.5, 11.5 + tw), fill="#" + chest, width=2)
    sculpt(21, 23 - bob, 10.4, 5.9, c, hi=hi, sh=sh, deep=deep)
    ell(20.5, 26.5 - bob, 7.2, 2.0, chest, out=None)
    sculpt(28.2, 23 - bob, 4.6, 4.6, chest, hi="fffaf0", sh="d9c19c")
    crease((15.5, 22 - bob, 16.5, 26 - bob), deep)
    q_leg(16, 26, 16 - s, 36, 3, c, chest, lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, c, chest, lift=(2 if frame else 0))
    rect(27.5, 19 - bob, 6, 2, "db3830")
    px(28.5, 19 - bob, "ff756b")
    sculpt(31.2, 21.2 - bob, 1.5, 1.5, "ffd95e", hi="fff8b8", sh="b8841c")
    sculpt(32.6, 15.8 - bob, 6.0, 5.3, c, hi=hi, sh=sh, deep=deep)
    # Cute Shiba cream cheek & eyebrow pips + dark folded ear
    ell(34.5, 18.2 - bob, 3.6, 2.4, chest, out=None, hi="fffaf0")
    sculpt(28.8, 16.8 - bob, 2.5, 4.2, "66371e", hi="8c5030", sh="422211")
    sculpt(37.6, 17.6 - bob, 3.3, 2.5, chest, hi="fffaf0", sh="d6be98")
    rect(39.2, 16.3 - bob, 2, 2, INK)
    px(39.2, 16.3 - bob, "786e7a")
    crease((36.5, 19 - bob, 38.8, 18.8 - bob), "7a4834")
    rich_eye(33.5, 14.4 - bob, iris="59331e", brow=chest)


def draw_cat(frame):
    c = "ed9d42"
    hi = "ffcb78"
    sh = "bd6f24"
    st = "8a4316"
    cream = "fff3dc"
    if frame == 3:
        sculpt(23, 30.5, 10.4, 5.7, c, hi=hi, sh=sh, deep=st)
        for sx in (16, 20, 24):
            rect(sx, 26, 2, 4, st)
        P.draw.arc((14, 29, 34, 37), 0, 175, fill="#" + c, width=3)
        px(17, 34, st)
        px(21, 35, st)
        px(32, 33, cream)
        sculpt(30.5, 29.4, 5.4, 4.5, c, hi=hi, sh=sh, deep=st)
        ell(31, 31.5, 3.4, 1.8, cream, out=None)
        for ex in (26.2, 32.0):
            pgon([(ex, 27), (ex + 1.6, 22.5), (ex + 3.8, 26.5)], c, out=None)
            px(ex + 1.6, 24.8, "f7b0ab")
        px(30.5, 26.5, st)
        rich_eye(29.2, 28.8, closed=True)
        rich_eye(32.5, 28.8, closed=True)
        px(31.2, 30.5, "eb7f83")
        return
    if frame == 2:
        P.draw.line((15, 32, 10, 34, 8.5, 28, 10, 25), fill="#" + c, width=3)
        px(9, 29, st)
        px(10, 25, cream)
        sculpt(22, 29, 7.0, 6.3, c, hi=hi, sh=sh, deep=st)
        sculpt(24.2, 30.8, 4.2, 3.8, cream, hi="ffffff", sh="ded0b6")
        for sx in (17.5, 20.5):
            rect(sx, 25, 2, 4, st)
        sculpt(28.2, 34, 3.3, 1.9, cream, hi="ffffff", sh="ded0b6")
        sculpt(27.6, 22.4, 5.6, 4.9, c, hi=hi, sh=sh, deep=st)
        ell(29.2, 24.5, 3.5, 2.0, cream, out=None, hi="ffffff")
        for ex in (23.2, 29.6):
            pgon([(ex, 19.5), (ex + 1.6, 14.0), (ex + 4.0, 19)], c, out=None)
            pgon([(ex + 1, 18.8), (ex + 1.7, 15.6), (ex + 3.0, 18.6)], "f7b0ab", out=None)
        for mx in (27, 29, 31):
            px(mx, 19, st)
        for ex in (26.2, 30.2):
            rect(ex, 21.8, 2, 2, "42ad52")
            px(ex + 1, 21.8, INK)
            px(ex, 21.8, "f2fff0")
        px(29.2, 23.8, "eb7f83")
        return
    s = 4 if frame else -3
    bob = frame
    sw = 2 if frame else -1
    P.draw.line((13, 24 - bob, 8, 19 - bob, 9 + sw, 11 - bob, 12 + sw, 9 - bob), fill="#" + c, width=3)
    px(8.5, 17 - bob, st)
    px(9 + sw, 13 - bob, st)
    px(12 + sw, 9 - bob, cream)
    q_leg(15, 27, 15 + s, 35, 2, c, cream, far=True, lift=(2 if frame else 0))
    q_leg(26, 27, 26 - s, 35, 2, c, cream, far=True, lift=(0 if frame else 2))
    sculpt(21, 25.5 - bob, 9.0, 5.3, c, hi=hi, sh=sh, deep=st)
    ell(21.5, 28.5 - bob, 6.4, 2.1, cream, out=None, hi="ffffff")
    for sx in (15.5, 19.5, 23.5):
        rect(sx, 21 - bob, 2, 4, st)
    crease((16, 25 - bob, 17, 28 - bob), st)
    q_leg(17, 28, 17 - s, 36, 2, c, cream, lift=(0 if frame else 2))
    q_leg(28, 28, 28 + s, 36, 2, c, cream, lift=(2 if frame else 0))
    sculpt(30.6, 18.8 - bob, 6.0, 5.1, c, hi=hi, sh=sh, deep=st)
    ell(32, 21.2 - bob, 4.0, 2.2, cream, out=None, hi="ffffff")
    for ex in (25.8, 32.5):
        pgon([(ex, 16 - bob), (ex + 1.6, 10.0 - bob), (ex + 4.2, 15.5 - bob)], c, out=None)
        pgon([(ex + 1, 15.2 - bob), (ex + 1.7, 11.8 - bob), (ex + 3.1, 15.0 - bob)], "f7b0ab", out=None)
    # Classic tabby M forehead mark & cheek whisker bars
    for mx, my in ((29, 15), (30, 16), (31, 15), (32, 16), (33, 15), (27, 19.5), (27, 20.8)):
        px(mx, my - bob, st)
    for ex in (29, 33):
        rect(ex, 18.2 - bob, 2, 2, "42ad52")
        px(ex + 1, 18.5 - bob, INK)
        px(ex, 18.2 - bob, "f2fff0")
    px(32.2, 20.5 - bob, "eb7f83")


def draw_badger(frame):
    body = "6e686b"
    hi = "a69fa2"
    dark = "383035"
    deep = "241d21"
    cream = "faf5ed"
    if frame == 3:
        sculpt(22, 31, 10.8, 5.5, body, hi=hi, sh=dark, deep=deep)
        for gx, gy in ((16, 28), (19, 27), (22, 28), (25, 27)):
            px(gx, gy, "cfc8cb")
        sculpt(32.2, 30, 5.6, 4.3, cream, hi="ffffff", sh="d6cdc0")
        P.draw.line((27.5, 28, 36.5, 29.8), fill="#" + dark, width=2)
        ell(29, 27, 1.8, 1.4, dark, out=None)
        px(29, 26.2, cream)
        rich_eye(33, 29.2, closed=True)
        rect(37, 30.2, 2, 2, INK)
        return
    if frame == 2:
        q_leg(14, 28, 14, 35, 3, dark, "1f191c", far=True)
        q_leg(26, 28, 26, 35, 3, dark, "1f191c", far=True)
        sculpt(21, 26.5, 10.4, 5.7, body, hi=hi, sh=dark, deep=deep)
        ell(21, 29.8, 8.8, 2.5, dark, out=None)
        for gx, gy in ((15, 24), (18, 23), (21, 24), (24, 23), (26, 24)):
            px(gx, gy, "cfc8cb")
        q_leg(16, 28, 16, 36, 3, dark, "1f191c")
        q_leg(28, 28, 28, 36, 3, dark, "1f191c")
        sculpt(33.2, 29, 5.6, 4.4, cream, hi="ffffff", sh="d6cdc0")
        P.draw.line((29, 26.5, 37.5, 29.2), fill="#" + dark, width=3)
        ell(29.8, 25.5, 1.8, 1.4, dark, out=None)
        px(29.8, 24.6, cream)
        rect(38.2, 30.5, 2, 2, INK)
        rich_eye(34, 28.2, glint="fffef5")
        grass_tuft(40, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 28, 14 + s, 35, 3, dark, "1f191c", far=True, lift=(1 if frame else 0))
    q_leg(26, 28, 26 - s, 35, 3, dark, "1f191c", far=True, lift=(0 if frame else 1))
    ell(10, 26 - bob, 2.6, 1.8, body, out=None, hi=hi, sh=dark)
    sculpt(21, 26 - bob, 10.4, 5.9, body, hi=hi, sh=dark, deep=deep)
    ell(21, 29.2 - bob, 8.8, 2.8, dark, out=None)
    # Grizzled silver-grey fur texture ticks
    for gx, gy in ((14, 24), (17, 22), (20, 23), (23, 22), (25, 24), (18, 25), (22, 25)):
        px(gx, gy - bob, "dbd4d7")
    q_leg(16, 28, 16 - s, 36, 3, dark, "1f191c", lift=(0 if frame else 1))
    q_leg(28, 28, 28 + s, 36, 3, dark, "1f191c", lift=(1 if frame else 0))
    sculpt(31.4, 22.8 - bob, 6.0, 4.7, cream, hi="ffffff", sh="d6cdc0")
    # Iconic bold black badger eye-mask stripes & white crown blaze
    P.draw.line((27, 20.5 - bob, 36, 23.2 - bob), fill="#" + dark, width=3)
    P.draw.line((28, 18.8 - bob, 35, 20.0 - bob), fill="#ffffff", width=2)
    ell(28.5, 18.8 - bob, 1.9, 1.6, dark, out=None)
    px(28.5, 17.8 - bob, "ffffff")
    sculpt(36.8, 24.4 - bob, 2.6, 1.9, cream, hi="ffffff", sh="cfc5b8")
    rect(38.2, 23.8 - bob, 2, 2, INK)
    px(38.2, 23.8 - bob, "827882")
    rich_eye(32.5, 21.8 - bob, glint="fffef5")


# ==================== 5. 坐骑与大型野兽 ====================

def draw_ox(frame):
    c = "ad6438"
    hi = "d98f5b"
    sh = "7d4222"
    deep = "572b15"
    if frame == 3:
        sculpt(21, 29, 13.2, 7.7, c, hi=hi, sh=sh, deep=deep)
        sculpt(27.5, 25.5, 5.8, 4.6, c, hi=hi, sh=sh, deep=deep)
        tucked_paw(13, 35, c, "362521")
        tucked_paw(28, 35, c, "362521")
        sculpt(34.2, 27.8, 6.2, 5.4, c, hi=hi, sh=sh, deep=deep)
        crease((28.5, 25, 29.5, 31), deep)
        P.draw.line((31, 23, 28.5, 18.5, 31.5, 16.5), fill="#f5d893", width=2)
        P.draw.line((36.5, 23, 39.5, 18.5, 37.5, 16.5), fill="#f5d893", width=2)
        px(31.5, 16.5, "4a3228")
        px(37.5, 16.5, "4a3228")
        sculpt(38.6, 30.8, 3.8, 2.5, "cfa082", hi="e8bfa3", sh="9e6e52")
        P.draw.arc((38, 31, 42, 35), 0, 360, fill="#ffd559", width=1)
        rich_eye(34, 26.8, closed=True, brow=deep)
        return
    if frame == 2:
        q_leg(13, 25, 13, 35, 4, c, "362521", far=True)
        q_leg(27, 25, 27, 35, 4, c, "362521", far=True)
        seg(9, 21, 5, 28, 2, "59321c", out=None)
        ell(4.5, 29, 2.0, 2.4, "422314", out=None)
        sculpt(20, 22, 12.8, 8.1, c, hi=hi, sh=sh, deep=deep)
        sculpt(27.5, 19, 6.5, 5.8, c, hi=hi, sh=sh, deep=deep)
        q_leg(15, 26, 15, 36, 4, c, "362521")
        q_leg(28, 26, 28, 36, 4, c, "362521")
        sculpt(35, 28.5, 6.0, 5.2, c, hi=hi, sh=sh, deep=deep)
        P.draw.line((32, 24, 29.5, 18.5, 32.5, 17), fill="#f5d893", width=2)
        P.draw.line((37, 24, 40.5, 18.5, 38.5, 17), fill="#f5d893", width=2)
        sculpt(39.2, 31.8, 3.8, 2.5, "cfa082", hi="e8bfa3", sh="9e6e52")
        rich_eye(35.5, 27.3, iris="452618", brow=deep)
        grass_tuft(42, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(13, 25, 13 + s, 35, 4, c, "362521", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 4, c, "362521", far=True, lift=(0 if frame else 2))
    seg(9, 21 - bob, 5, 28 + frame, 2, "59321c", out=None)
    ell(4.5, 29.2 + frame, 2.1, 2.6, "422314", out=None, hi=sh)
    sculpt(20, 22 - bob, 12.8, 8.3, c, hi=hi, sh=sh, deep=deep)
    # Powerful shoulder hump & hanging dewlap fold
    sculpt(28, 17.5 - bob, 6.8, 6.3, c, hi=hi, sh=sh, deep=deep)
    pgon([(29, 23 - bob), (34, 25 - bob), (31, 28 - bob), (27, 26 - bob)], sh, out=None)
    crease((14, 21 - bob, 15, 27 - bob), deep)
    crease((24, 18 - bob, 25, 25 - bob), deep)
    q_leg(15, 26, 15 - s, 36, 4, c, "362521", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 4, c, "362521", lift=(2 if frame else 0))
    sculpt(34.2, 18.8 - bob, 6.3, 5.7, c, hi=hi, sh=sh, deep=deep)
    crease((28.8, 17 - bob, 29.8, 23 - bob), deep)
    ell(29.5, 17 - bob, 2.4, 1.4, sh, out=None)
    P.draw.line((31, 14 - bob, 28.5, 8 - bob, 31.5, 5.5 - bob), fill="#d4b06a", width=3)
    P.draw.line((31, 13.5 - bob, 29, 8 - bob, 31.5, 5.5 - bob), fill="#fff0ba", width=1)
    P.draw.line((36.5, 14 - bob, 39.5, 8 - bob, 37.5, 5.5 - bob), fill="#f5d893", width=2)
    px(31.5, 5.5 - bob, "4a3228")
    px(37.5, 5.5 - bob, "4a3228")
    sculpt(38.8, 21.6 - bob, 4.0, 2.7, "cfa082", hi="ebd6bd", sh="9e6e52")
    px(37.8, 21.2 - bob, "4a2820")
    px(40.5, 21.2 - bob, "4a2820")
    P.draw.arc((38.2, 22 - bob, 43.2, 27 - bob), 0, 360, fill="#ffd559", width=1)
    rich_eye(33.5, 17.2 - bob, iris="452618", brow=deep)


def draw_horse(frame):
    c = "c26f3c"
    hi = "eb9b63"
    sh = "8f4b24"
    deep = "633015"
    mane = "47261b"
    mane_hi = "6e3d2c"
    sock = "f7ead9"
    if frame == 3:
        pgon([(11, 29), (3.5, 31), (4, 35), (10, 33)], mane, out=None)
        px(6, 32, mane_hi)
        sculpt(21, 30, 12.2, 6.3, c, hi=hi, sh=sh, deep=deep)
        tucked_paw(14, 35, sock, "332320")
        tucked_paw(28, 35, sock, "332320")
        pgon([(27, 29), (31, 21.5), (35.5, 23.8), (32, 31)], c, out=None)
        pgon([(26, 27.5), (28.5, 20.5), (31.5, 23)], mane, out=None)
        sculpt(35.2, 24.8, 5.0, 3.9, c, hi=hi, sh=sh, deep=deep)
        sculpt(39.2, 26.8, 3.1, 2.3, shade(c, 0.90), hi=c, sh=sh)
        P.draw.line((36.5, 23, 40.5, 25.5), fill="#" + sock, width=2)
        pgon([(32, 22), (33, 17.5), (35, 21.5)], c, out=None)
        rich_eye(35, 24.2, closed=True)
        return
    if frame == 2:
        q_leg(13, 24, 13, 35, 3, c, "332320", far=True, sock_c=sock)
        q_leg(26, 24, 26, 35, 3, c, "332320", far=True, sock_c=sock)
        pgon([(11, 19.5), (4, 21.5), (2.5, 30.5), (7, 28.5), (10, 22)], mane, out=None)
        P.draw.line((8, 21, 4.5, 27), fill="#" + mane_hi, width=1)
        sculpt(20, 21.5, 11.6, 6.3, c, hi=hi, sh=sh, deep=deep)
        crease((14.5, 20, 15.5, 25), deep)
        q_leg(15, 25, 15, 36, 3, c, "332320", sock_c=sock)
        q_leg(27, 25, 27, 36, 3, c, "332320", sock_c=sock)
        pgon([(27, 19.5), (36.5, 27), (34, 31), (26, 24)], c, out=None)
        pgon([(28, 18.5), (35.5, 24.8), (33.5, 27), (27, 21.5)], mane, out=None)
        sculpt(37, 29.5, 5.0, 3.7, c, hi=hi, sh=sh, deep=deep)
        sculpt(40.2, 32.5, 2.9, 2.2, shade(c, 0.90), hi=c, sh=sh)
        P.draw.line((38, 27.5, 41.5, 31.2), fill="#" + sock, width=2)
        rich_eye(37, 28.3, iris="422318")
        grass_tuft(42, 34)
        return
    s = 5 if frame else -4
    bob = frame
    q_leg(13, 24, 13 + s, 35, 3, c, "332320", far=True, lift=(3 if frame else 0), sock_c=sock)
    q_leg(26, 24, 26 - s, 35, 3, c, "332320", far=True, lift=(0 if frame else 3), sock_c=sock)
    # Full flowing layered tail
    pgon([(11, 19.5 - bob), (3.5, 21.5 - bob), (1.5, 30.5 + frame), (6.5, 28.5 + frame), (10, 22 - bob)], mane, out=None)
    P.draw.line((8.5, 20.5 - bob, 4, 27 + frame), fill="#" + mane_hi, width=1)
    sculpt(20, 21.5 - bob, 11.6, 6.5, c, hi=hi, sh=sh, deep=deep)
    sculpt(27.2, 19.8 - bob, 5.8, 5.7, c, hi=hi, sh=sh, deep=deep)
    crease((14.5, 20 - bob, 15.5, 25 - bob), deep)
    crease((25.5, 19 - bob, 26.8, 24 - bob), deep)
    q_leg(15, 25, 15 - s, 36, 3, c, "332320", lift=(0 if frame else 3), sock_c=sock)
    q_leg(28, 25, 28 + s, 36, 3, c, "332320", lift=(3 if frame else 0), sock_c=sock)
    # Sculpted arched neck + multi-lock dark mane
    pgon([(26, 21 - bob), (30, 7.8 - bob), (35.2, 10 - bob), (32.2, 22 - bob)], c, out=None)
    P.draw.line((29.5, 19 - bob, 32, 10 - bob), fill="#" + hi, width=2)
    pgon([(24.5, 19.5 - bob), (26.5, 10 - bob), (30, 6.8 - bob), (31.2, 13 - bob), (28, 20.5 - bob)], mane, out=None)
    P.draw.line((26.5, 17 - bob, 28.5, 10 - bob), fill="#" + mane_hi, width=1)
    sculpt(35, 10.8 - bob, 5.3, 4.1, c, hi=hi, sh=sh, deep=deep)
    sculpt(39.6, 13 - bob, 3.5, 2.6, shade(c, 0.88), hi=c, sh=deep)
    crease((32.5, 12.5 - bob, 35.5, 13.8 - bob), deep)
    # Crisp white forehead-to-muzzle blaze
    P.draw.line((36.5, 8.8 - bob, 41.2, 11.8 - bob), fill="#" + sock, width=2)
    px(41.2, 13.2 - bob, "331d17")
    pgon([(31.8, 8 - bob), (33, 2.2 - bob), (35.5, 7.5 - bob)], c, out=None)
    px(33.2, 5.2 - bob, "eba89e")
    pgon([(34.5, 7.2 - bob), (36.5, 5.5 - bob), (36.8, 8.5 - bob)], mane, out=None)
    rich_eye(34.5, 9.5 - bob, iris="3d2016")


def draw_bison(frame):
    c = "734236"
    hi = "9c6250"
    sh = "4a2721"
    mane = "3b211d"
    mane_hi = "5e3730"
    mane_sh = "241311"
    if frame == 3:
        sculpt(19, 30, 10.8, 6.5, c, hi=hi, sh=sh)
        sculpt(27.2, 27.2, 9.0, 7.6, mane, hi=mane_hi, sh=mane_sh)
        for tx, ty in ((23, 24), (26, 23), (29, 25), (25, 27)):
            px(tx, ty, mane_hi)
        sculpt(35.2, 29.5, 5.6, 5.0, mane, hi=mane_hi, sh=mane_sh)
        P.draw.line((32, 25, 30.5, 20.5, 33.5, 19.2), fill="#edd5a6", width=2)
        rich_eye(35.5, 28.8, closed=True)
        return
    if frame == 2:
        q_leg(13, 25, 13, 35, 4, sh, "241614", far=True)
        q_leg(27, 25, 27, 35, 4, mane_sh, "241614", far=True)
        sculpt(18, 23, 10.2, 6.9, c, hi=hi, sh=sh)
        sculpt(26.2, 19.8, 9.0, 8.4, mane, hi=mane_hi, sh=mane_sh)
        for tx, ty in ((22, 16), (25, 15), (28, 17), (24, 20), (27, 21)):
            px(tx, ty, mane_hi)
        q_leg(15, 26, 15, 36, 4, sh, "241614")
        q_leg(28, 26, 28, 36, 4, mane, "241614")
        sculpt(35.5, 29.5, 5.6, 5.0, mane, hi=mane_hi, sh=mane_sh)
        pgon([(33, 33), (35, 36.5), (37, 33.5)], mane_sh, out=None)
        P.draw.line((33, 25, 31.5, 20.5, 34, 19.5), fill="#edd5a6", width=2)
        rect(35.5, 28, 2, 2, "ffca52")
        px(35.5, 28, "fff8dc")
        grass_tuft(41, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(13, 25, 13 + s, 35, 4, sh, "241614", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 4, mane_sh, "241614", far=True, lift=(0 if frame else 2))
    seg(9, 22 - bob, 5, 28 + frame, 2, mane, out=None)
    ell(4.5, 28.5 + frame, 1.8, 2.2, mane_sh, out=None)
    sculpt(18, 23 - bob, 10.2, 6.9, c, hi=hi, sh=sh)
    sculpt(26.2, 18.2 - bob, 9.2, 8.8, mane, hi=mane_hi, sh=mane_sh)
    # Shaggy woolly mane curls
    for tx, ty in ((21, 14), (24, 13), (27, 14), (23, 17), (26, 18), (29, 17), (24, 21)):
        px(tx, ty - bob, mane_hi)
        px(tx, ty + 1 - bob, mane_sh)
    q_leg(15, 26, 15 - s, 36, 4, sh, "241614", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 4, mane, "241614", lift=(2 if frame else 0))
    sculpt(34.8, 21.2 - bob, 6.0, 5.8, mane, hi=mane_hi, sh=mane_sh)
    sculpt(34.5, 16.8 - bob, 4.2, 2.6, mane_hi, hi="784940", sh=mane)
    pgon([(33, 25.5 - bob), (35, 30.5 - bob), (37.2, 26 - bob)], mane_sh, out=None)
    P.draw.line((32, 16 - bob, 29.8, 10.8 - bob, 32.8, 8.8 - bob), fill="#edd5a6", width=2)
    P.draw.line((37, 16 - bob, 39.2, 10.8 - bob, 36.2, 8.8 - bob), fill="#edd5a6", width=2)
    px(32.8, 8.8 - bob, "fff8e3")
    sculpt(39.2, 23.4 - bob, 3.0, 2.3, "7d554c", hi="a37468", sh="4f322c")
    px(40.5, 23.2 - bob, "261513")
    rect(35.2, 19.8 - bob, 2, 2, "ffca52")
    px(36.2, 20.2 - bob, INK)
    px(35.2, 19.8 - bob, "fff9de")


def draw_wolf(frame):
    c = "6e778c"
    hi = "9ea9bf"
    sh = "474e61"
    deep = "303545"
    belly = "d8e0ed"
    if frame == 3:
        sculpt(22, 30.5, 11.0, 5.7, c, hi=hi, sh=sh, deep=deep)
        sculpt(12.8, 32, 5.0, 2.8, sh, hi=belly, sh=deep)
        sculpt(33.2, 28.8, 5.4, 4.5, c, hi=hi, sh=sh, deep=deep)
        pgon([(30, 26), (29.8, 20.5), (33.5, 25)], c, out=None)
        px(31, 23.5, belly)
        sculpt(38.2, 30.4, 3.4, 2.1, belly, hi="f5f8fc", sh="a5b0c4")
        rect(40.2, 29.3, 2, 2, INK)
        rich_eye(34, 28.3, closed=True)
        return
    if frame == 2:
        q_leg(14, 24, 14, 35, 3, c, "363b4a", far=True)
        q_leg(27, 24, 27, 35, 3, c, "363b4a", far=True)
        pgon([(13, 21), (4.5, 19), (3.5, 26), (9, 26)], sh, out=None)
        pgon([(11.5, 22), (5.5, 21.5), (5, 25)], belly, out=None)
        sculpt(21, 22.5, 10.6, 5.7, c, hi=hi, sh=sh, deep=deep)
        ell(20.5, 19, 7.2, 2.2, sh, out=None)
        ell(21.5, 25.8, 7.5, 2.0, belly, out=None)
        q_leg(16, 25, 16, 36, 3, c, "363b4a")
        q_leg(28, 25, 28, 36, 3, c, "363b4a")
        sculpt(34, 27, 5.2, 4.4, c, hi=hi, sh=sh, deep=deep)
        pgon([(31, 24), (30.8, 18.5), (34.2, 23)], c, out=None)
        sculpt(39, 29, 3.4, 2.1, belly, hi="f5f8fc", sh="a5b0c4")
        P.draw.line((36, 27.5, 40.5, 28), fill="#" + c, width=2)
        rect(41, 27.8, 2, 2, INK)
        rect(35, 25.8, 2, 2, "ffd147")
        px(36, 26, INK)
        return
    s = 5 if frame else -4
    bob = frame
    q_leg(14, 24, 14 + s, 35, 3, c, "363b4a", far=True, lift=(3 if frame else 0))
    q_leg(27, 24, 27 - s, 35, 3, c, "363b4a", far=True, lift=(0 if frame else 3))
    # Bushy two-tone wolf tail
    pgon([(13, 21 - bob), (4.5, 18.8 - bob), (2.5, 25.2 + frame), (8, 26.5 + frame), (14, 23 - bob)], sh, out=None)
    pgon([(12, 22 - bob), (5.5, 21 - bob), (4.5, 24.5 + frame), (8.5, 25 + frame)], belly, out=None)
    sculpt(21, 22 - bob, 10.8, 5.9, c, hi=hi, sh=sh, deep=deep)
    # Dark dorsal saddle & jagged silver-frost chest ruff
    ell(20.5, 18.4 - bob, 7.6, 2.4, sh, out=None, sh=deep)
    ell(21, 25.6 - bob, 7.8, 2.0, belly, out=None)
    sculpt(28.2, 20 - bob, 5.6, 5.4, belly, hi="f5f8fc", sh="aab5c9")
    pgon([(25, 16 - bob), (28, 14 - bob), (29, 23 - bob), (24, 21 - bob)], c, out=None)
    q_leg(16, 25, 16 - s, 36, 3, c, "363b4a", lift=(0 if frame else 3))
    q_leg(29, 25, 29 + s, 36, 3, c, "363b4a", lift=(3 if frame else 0))
    sculpt(33.2, 15.4 - bob, 5.6, 4.7, c, hi=hi, sh=sh, deep=deep)
    # Cheek fur ruff spikes
    pgon([(28.5, 16 - bob), (26, 17.5 - bob), (30, 19 - bob)], belly, out=None)
    pgon([(29, 13 - bob), (28.8, 6.2 - bob), (33, 11.5 - bob)], sh, out=None)
    px(30.2, 9.5 - bob, belly)
    pgon([(33.8, 12 - bob), (35.6, 5.8 - bob), (38.2, 12 - bob)], c, out=None)
    px(35.6, 9.2 - bob, belly)
    sculpt(38.6, 16.5 - bob, 3.8, 2.3, belly, hi="f5f8fc", sh="a5b0c4")
    P.draw.line((35.5, 14.8 - bob, 40.5, 15.2 - bob), fill="#" + c, width=2)
    rect(40.6, 14.8 - bob, 2, 2, INK)
    rect(34.5, 13.8 - bob, 2, 2, "ffd147")
    px(35.5, 14.2 - bob, INK)
    px(34.5, 13.8 - bob, "fffce6")
    crease((33.5, 12.8 - bob, 36.8, 13.5 - bob), deep)


def _deer_antlers(ax, ay, ant):
    ant_sh = shade(ant, 0.76)
    for ox, ds in ((ax - 2, -1), (ax + 1.5, 1)):
        P.draw.line((ox, ay, ox + ds * 3, ay - 5, ox + ds * 6, ay - 7.5), fill="#" + ant, width=2)
        P.draw.line((ox + ds * 2, ay - 3.5, ox + ds * 0.8, ay - 7.2), fill="#" + ant, width=1)
        P.draw.line((ox + ds * 4, ay - 5.5, ox + ds * 4.5, ay - 8.5), fill="#" + ant_sh, width=1)
        px(ox + ds * 6, ay - 7.5, "fffaf0")


def draw_deer(frame):
    c = "d98041"
    hi = "f7ab68"
    sh = "9e5022"
    deep = "6e3414"
    belly = "fff3de"
    ant = "edd4a1"
    if frame == 3:
        sculpt(11, 29, 2.5, 2.1, "fff8eb", hi="ffffff", sh="ded0b8")
        sculpt(21, 30.5, 10.8, 5.5, c, hi=hi, sh=sh, deep=deep)
        ell(21.5, 33.5, 7.2, 1.8, belly, out=None)
        for fx, fy in ((15.5, 28.5), (19.5, 29.2), (23.5, 28.2), (17.5, 31)):
            rect(fx, fy, 2, 2, "fff4db")
        tucked_paw(15, 35, c, "38241d")
        tucked_paw(27, 35, c, "38241d")
        pgon([(27, 29.5), (30.5, 24), (34, 25.5), (31, 31)], c, out=None)
        sculpt(33.2, 26.8, 4.6, 3.8, c, hi=hi, sh=sh, deep=deep)
        ell(29.5, 25.5, 2.4, 1.3, sh, out=None)
        _deer_antlers(32.5, 24, ant)
        rich_eye(34, 26.3, closed=True)
        px(37.5, 27.2, INK)
        return
    if frame == 2:
        q_leg(15, 24, 15, 35, 2, c, "38241d", far=True)
        q_leg(26, 24, 26, 35, 2, c, "38241d", far=True)
        sculpt(11, 19.8, 2.7, 2.3, "fff8eb", hi="ffffff", sh="ded0b8")
        sculpt(21, 21.5, 10.2, 5.5, c, hi=hi, sh=sh, deep=deep)
        ell(21, 24.6, 7.4, 2.2, belly, out=None)
        for fx, fy in ((15, 19), (19, 20), (22.5, 18.5), (25, 21), (17, 21.5)):
            rect(fx, fy, 2, 2, "fff4db")
        q_leg(17, 25, 17, 36, 2, c, "38241d")
        q_leg(27, 25, 27, 36, 2, c, "38241d")
        pgon([(27, 19.5), (36.2, 27), (34, 30.2), (26, 23)], c, out=None)
        P.draw.line((27, 22.5, 33.5, 29.5), fill="#" + belly, width=2)
        sculpt(36.5, 29.5, 4.4, 3.5, c, hi=hi, sh=sh, deep=deep)
        for ax, ds in ((34, -1), (36, 1)):
            P.draw.line((ax, 26, ax + ds * 2, 21, ax + ds * 4.5, 19), fill="#" + ant, width=2)
            P.draw.line((ax + ds * 1.5, 23, ax + ds * 0.5, 19.5), fill="#" + ant, width=1)
        rich_eye(37, 28.6, iris="47261a")
        px(40.5, 30.2, INK)
        grass_tuft(41, 34)
        return
    s = 5 if frame else -4
    bob = frame
    q_leg(15, 24, 15 + s, 35, 2, c, "38241d", far=True, lift=(3 if frame else 0))
    q_leg(26, 24, 26 - s, 35, 2, c, "38241d", far=True, lift=(0 if frame else 3))
    sculpt(11, 19.8 - bob, 2.7, 2.3, "fff8eb", hi="ffffff", sh="ded0b8")
    sculpt(21, 21.5 - bob, 10.2, 5.6, c, hi=hi, sh=sh, deep=deep)
    P.draw.line((13, 16.6 - bob, 27, 17 - bob), fill="#" + sh, width=1)
    ell(21, 24.6 - bob, 7.4, 2.2, belly, out=None, hi="ffffff")
    for fx, fy in ((15, 18.8), (19, 19.8), (22.5, 18.2), (17.2, 21.6), (24.8, 20.8)):
        rect(fx, fy - bob, 2, 2, "fff4db")
    crease((15.5, 21 - bob, 16.5, 24.5 - bob), deep)
    q_leg(17, 25, 17 - s, 36, 2, c, "38241d", lift=(0 if frame else 3))
    q_leg(27, 25, 27 + s, 36, 2, c, "38241d", lift=(3 if frame else 0))
    pgon([(26.8, 20 - bob), (30.2, 10.8 - bob), (34.2, 12 - bob), (31.2, 21.2 - bob)], c, out=None)
    P.draw.line((30.5, 20 - bob, 33.2, 13 - bob), fill="#" + belly, width=2)
    sculpt(34.6, 12 - bob, 4.8, 3.9, c, hi=hi, sh=sh, deep=deep)
    pgon([(29.5, 12 - bob), (26.2, 9.5 - bob), (31, 10.2 - bob)], sh, out=None)
    px(28.5, 10.8 - bob, "f5b2ad")
    sculpt(38.6, 13.5 - bob, 2.8, 1.9, belly, hi="ffffff", sh="d6c3a8")
    P.draw.line((36, 12.2 - bob, 40.2, 12.6 - bob), fill="#" + c, width=2)
    px(40.6, 12.6 - bob, INK)
    _deer_antlers(33, 9 - bob, ant)
    rich_eye(34.8, 10.8 - bob, iris="47261a")


def draw_boar(frame):
    c = "7a4235"
    hi = "ab6650"
    sh = "4d261f"
    deep = "331714"
    bristle = "2e1614"
    if frame == 3:
        sculpt(22, 30, 12.0, 6.9, c, hi=hi, sh=sh, deep=deep)
        for k in range(5):
            pgon([(14 + k * 3.8, 24), (15.8 + k * 3.8, 20.5), (17.5 + k * 3.8, 24)], bristle, out=None)
        tucked_paw(15, 35, sh, "241514")
        tucked_paw(28, 35, sh, "241514")
        sculpt(34, 29.5, 5.8, 4.9, c, hi=hi, sh=sh, deep=deep)
        sculpt(39, 31, 3.0, 2.2, "ad6c60", hi="cf8c80", sh="78423a")
        pgon([(36, 32.2), (41.5, 28.5), (39.2, 33.2)], "fff6e3", out=None)
        rich_eye(34.5, 28.5, closed=True)
        return
    if frame == 2:
        q_leg(14, 25, 14, 35, 3, sh, "241514", far=True)
        q_leg(27, 25, 27, 35, 3, sh, "241514", far=True)
        sculpt(21, 23.5, 11.4, 7.3, c, hi=hi, sh=sh, deep=deep)
        for k in range(5):
            pgon([(13 + k * 3.8, 17), (15 + k * 3.8, 13.2), (17 + k * 3.8, 17)], bristle, out=None)
        q_leg(16, 26, 16, 36, 3, c, "241514")
        q_leg(28, 26, 28, 36, 3, c, "241514")
        sculpt(34.2, 28.5, 5.8, 4.9, c, hi=hi, sh=sh, deep=deep)
        sculpt(39.2, 31, 3.1, 2.3, "ad6c60", hi="cf8c80", sh="78423a")
        pgon([(37, 33), (42.5, 29.5), (39.5, 34)], "fff6e3", out=None)
        rect(35, 27, 2, 2, "ff7b47")
        px(35, 27, "fff5d6")
        grass_tuft(42, 34)
        return
    s = 4 if frame else -3
    bob = frame
    q_leg(14, 25, 14 + s, 35, 3, sh, "241514", far=True, lift=(2 if frame else 0))
    q_leg(27, 25, 27 - s, 35, 3, sh, "241514", far=True, lift=(0 if frame else 2))
    seg(10, 22 - bob, 5.5, 26.5 + frame, 2, bristle, out=None)
    ell(5, 27 + frame, 1.6, 1.8, bristle, out=None)
    sculpt(21, 23 - bob, 11.6, 7.7, c, hi=hi, sh=sh, deep=deep)
    sculpt(27.5, 21 - bob, 6.6, 6.6, c, hi=hi, sh=sh, deep=deep)
    # Coarse fur streaks & jagged razorback dorsal bristle mane
    for fx, fy in ((16, 22), (20, 21), (23, 24), (26, 20)):
        P.draw.line((fx, fy - bob, fx + 2, fy + 1 - bob), fill="#" + sh, width=1)
    for k in range(6):
        pgon([(13 + k * 3.6, 16.2 - bob), (14.8 + k * 3.6, 11.2 - bob + (k % 2)), (16.8 + k * 3.6, 16.2 - bob)], bristle, out=None)
        px(14.8 + k * 3.6, 13 - bob, sh)
    q_leg(16, 26, 16 - s, 36, 3, c, "241514", lift=(0 if frame else 2))
    q_leg(29, 26, 29 + s, 36, 3, c, "241514", lift=(2 if frame else 0))
    sculpt(33.2, 20.8 - bob, 6.4, 5.6, c, hi=hi, sh=sh, deep=deep)
    pgon([(29.5, 16.5 - bob), (28, 12.5 - bob), (32.5, 15.2 - bob)], sh, out=None)
    sculpt(39.2, 22.5 - bob, 3.3, 2.5, "ad6c60", hi="d49487", sh="78423a")
    px(39.5, 22.2 - bob, "3b1a17")
    px(41.2, 22.2 - bob, "3b1a17")
    # Twin curved gleaming ivory tusks
    pgon([(35.5, 23.5 - bob), (40.2, 19.5 - bob), (38, 24 - bob)], "d9c49c", out=None)
    pgon([(36.2, 24.2 - bob), (42.5, 19.5 - bob), (39.5, 25.2 - bob)], "fff8e6", out=None)
    px(41.5, 19.8 - bob, "ffffff")
    rect(34, 18.5 - bob, 2, 2, "ff7b47")
    px(34, 18.5 - bob, "fff5d6")
    crease((32.8, 17.5 - bob, 36.5, 18.2 - bob), bristle)


# ==================== 6. 昆虫、节肢与幽影蝠 ====================

def draw_bee(frame):
    bob = (3 if frame == 3 else (1 if frame == 2 else (-2 if frame else 0)))
    wy = 19 if frame == 3 else (14 if frame == 2 else (11.5 if frame else 16))
    if not _BODY_ONLY:
        for side in (-1, 1):
            wx = 24 + side * (4.8 if frame == 3 else 6.8)
            rx = 5.8 if frame == 3 else 6.8
            ry = 3.5 if frame == 3 else 4.2
            sculpt(wx, wy + bob, rx, ry, "dcf7f4", hi="ffffff", sh="96c7c2")
            P.draw.line((24 + side * 2, wy + 2 + bob, wx + side * 2, wy - 1 + bob), fill="#7fb5b0", width=1)
        if frame != 3:
            for lx in (20, 24, 28):
                P.draw.line((lx, 29 + bob, lx - 1, 32 + bob), fill="#2e1d27", width=2)
    # Stinger
    pgon([(14, 23.5 + bob), (8.5, 25.5 + bob), (14, 26.2 + bob)], "291922", out=None)
    # Glossy golden abdomen with curved velvet stripes
    sculpt(22.5, 24 + bob, 9.0, 6.4, "f7bf3b", hi="ffeb8a", sh="c78518", deep="945c0c")
    for sx in (17.5, 22.0, 26.5):
        ell(sx, 24 + bob, 1.5, 5.8, "2e1e28", out=None, hi="4a3240")
    # Specular chitin sheen across top of abdomen
    P.draw.line((17, 19.5 + bob, 26, 19.5 + bob), fill="#fff6bd", width=1)
    # Fluffy pollen-gold thorax ruff
    sculpt(29.2, 23 + bob, 4.4, 5.2, "eba026", hi="ffe073", sh="b36d12")
    for fx, fy in ((27.5, 19), (29.5, 18.5), (28, 27), (30, 27)):
        px(fx, fy + bob, "ffe88a")
    # Dark chitin head, jointed antennae & big glossy compound eye
    sculpt(33.6, 22.2 + bob, 4.6, 4.4, "3b2632", hi="694859", sh="24151e")
    P.draw.line((34, 18 + bob, 36, 14 + bob, 38, 12.5 + bob), fill="#291922", width=1)
    P.draw.line((36, 18.5 + bob, 39, 15 + bob, 41, 14 + bob), fill="#291922", width=1)
    px(38, 12.5 + bob, "694859")
    px(41, 14 + bob, "694859")
    if frame == 3:
        rich_eye(34.2, 21.2 + bob, closed=True)
    else:
        ell(34.8, 21.5 + bob, 1.8, 2.2, "1c1118", out=None)
        px(34.5, 20.5 + bob, "ffffff")
        px(35.5, 22.2 + bob, "ffd966")
    if frame == 2:
        sculpt(37.5, 32, 3.4, 2.3, "ff80ab", hi="ffb8d0", sh="c94f7c")
        ell(37.5, 32, 1.4, 1.2, "ffee58", out=None)


def draw_spider(frame):
    lift = 0 if frame in (2, 3) else (-3 if frame else 2)
    leg_c = "42284a"
    leg_hi = "754b82"
    tuck = 4 if frame == 3 else 0
    if not _BODY_ONLY:
        for side in (-1, 1):
            for k, (ox, oy) in enumerate(((-6, -4), (-9, 0), (-7, 5))):
                up = lift if k % 2 else -lift
                jx = 24 + side * (12 - tuck // 2)
                jy = 16 + oy + up + tuck
                P.draw.line((24 + side * 5, 22 + tuck // 2, jx, jy,
                             24 + side * (17 + k - tuck), 28 + oy), fill="#" + leg_c, width=2)
                px(jx, jy, leg_hi)
    # Bulbous dark-amethyst abdomen + glowing crimson hourglass rune
    sculpt(17.8, 22 + tuck // 2, 7.8, 7.0, "683a73", hi="a36bb0", sh="43224d", deep="2b1433")
    pgon([(15.5, 18.8 + tuck // 2), (20.2, 18.8 + tuck // 2), (17.8, 22 + tuck // 2),
          (20.2, 25.2 + tuck // 2), (15.5, 25.2 + tuck // 2), (17.8, 22 + tuck // 2)], "eb3443", out=None)
    px(17.8, 19.8 + tuck // 2, "ff9ea6")
    px(17.8, 24.2 + tuck // 2, "ff9ea6")
    # Armored cephalothorax + chelicerae fangs + 4 ruby eyes
    sculpt(29.2, 22 + tuck // 2, 5.4, 4.9, "4a2854", hi="784787", sh="2e1736")
    crease((24, 18 + tuck // 2, 24, 26 + tuck // 2), "26112e")
    pgon([(33.5, 23 + tuck // 2), (36.5, 24.5 + tuck // 2), (33.5, 25.5 + tuck // 2)], "26122e", out=None)
    pgon([(33.5, 20.5 + tuck // 2), (36.5, 19.5 + tuck // 2), (33.5, 18.5 + tuck // 2)], "26122e", out=None)
    if frame != 3:
        for ex, ey in ((28.5, 19.5), (31.2, 20.2)):
            rect(ex, ey + tuck // 2, 2, 2, "ff424f")
            px(ex, ey + tuck // 2, "fff0f2")
        px(27, 21.5 + tuck // 2, "ff424f")
        px(32.5, 22.5 + tuck // 2, "ff424f")
    else:
        rich_eye(29.5, 21 + tuck // 2, closed=True)


def draw_beetle(frame):
    lift = 0 if frame in (2, 3) else (-2 if frame else 2)
    tuck = 3 if frame == 3 else 0
    if not _BODY_ONLY:
        for side in (-1, 1):
            for k in range(3):
                jx = 24 + side * (13 + k - tuck)
                jy = 20 + k * 3 + (lift if k % 2 else -lift) + tuck
                P.draw.line((24 + side * 6, 22 + k * 2 + tuck, jx, jy,
                             24 + side * (15 + k - tuck), 28 + k * 2), fill="#194a47", width=2)
                px(jx, jy, "3ca39c")
    # Convex iridescent teal-jade elytra carapace
    sculpt(21.5, 22 + tuck, 10.0, 7.4, "1cb5a0", hi="82ffec", sh="0f7366", deep="084740", rim="e0fff9")
    P.draw.line((12.5, 22 + tuck, 29.5, 22 + tuck), fill="#0a4a43", width=1)
    P.draw.line((13.5, 21 + tuck, 28.5, 21 + tuck), fill="#7efce8", width=1)
    for gx, gy in ((16.5, 18.5), (21.5, 17.5), (25.5, 19), (18.5, 24.2), (23.8, 25)):
        ell(gx + 0.5, gy + 0.5 + tuck, 1.8, 1.4, "6ef7e0", out=None)
        rect(gx, gy + tuck, 2, 2, "ebfff9")
    # Pronotum thoracic shield & glowing stag mandibles
    sculpt(31.8, 22 + tuck, 4.6, 4.2, "255959", hi="4da3a3", sh="153838")
    crease((28, 18.2 + tuck, 28, 25.8 + tuck), "0a3834")
    P.draw.line((35, 19.8 + tuck, 39, 17.5 + tuck, 41, 18.5 + tuck), fill="#c7ffea", width=2)
    P.draw.line((35, 24.2 + tuck, 39, 26.5 + tuck, 41, 25.5 + tuck), fill="#c7ffea", width=2)
    px(40, 17.5 + tuck, "ffffff")
    eye(33, 20.5 + tuck, col="fff59d", glint="ffffff", closed=(frame == 3))


def draw_crab(frame):
    bob = 2 if frame == 3 else (0 if frame == 2 else frame)
    rock = "737085"
    hi = "a5a2bd"
    dark = "494659"
    if not _BODY_ONLY:
        for side in (-1, 1):
            for k in range(2):
                step = (2 if (frame == 1 and k == 0) else (-2 if frame == 1 else 0))
                jx = 24 + side * (15 + k * 2)
                jy = 27.5 + k * 2 + bob
                P.draw.line((24 + side * 8, 25 + bob, jx, jy,
                             24 + side * (17 + k * 2) + step, 34), fill="#474357", width=2)
                px(jx, jy, "87839e")
    # Armored coral-crimson chelae pincers
    for side, ox, oy in ((-1, 10, 15 + bob * 2), (1, 38, 16 + bob * 2)):
        P.draw.line((24 + side * 8, 22 + bob, ox, oy + 4), fill="#695a6e", width=3)
        sculpt(ox, oy, 5.0, 4.4, "cc503d", hi="f78870", sh="8a2f25", deep="5e1d18")
        pgon([(ox - side * 2, oy - 3), (ox + side * 3.2, oy - 7.5), (ox + side * 4.2, oy - 1)], "361e2b", out=None)
        pgon([(ox + side * 1, oy - 2), (ox + side * 4.5, oy - 5), (ox + side * 4.2, oy)], "eb7863", out=None)
    # Multi-faceted craggy rock shell
    pgon([(12.5, 25 + bob), (16.5, 14.5 + bob), (24, 12.5 + bob), (31.5, 14.5 + bob), (35.5, 25 + bob), (24, 29.5 + bob)], dark, out=None)
    pgon([(13.5, 24.5 + bob), (17, 15 + bob), (24, 13.2 + bob), (31, 15 + bob), (34.5, 24.5 + bob), (24, 28 + bob)], rock, out=None)
    pgon([(17, 15.8 + bob), (24, 13.8 + bob), (29.5, 16.8 + bob), (23, 20 + bob)], hi, out=None)
    crease((16, 22 + bob, 21, 20 + bob, 27, 21 + bob, 32, 23 + bob), dark)
    # Embedded glowing amber/quartz crystal shards on shell crown
    pgon([(19.5, 18 + bob), (21, 13.5 + bob), (23, 18.5 + bob)], "d99a4e", out=None)
    pgon([(22, 19 + bob), (24.5, 12 + bob), (27, 19 + bob)], "f2be6b", out=None)
    pgon([(25.5, 19 + bob), (28.5, 14.5 + bob), (28.5, 19.5 + bob)], "cc8a42", out=None)
    px(24, 13.5 + bob, "fff8d9")
    px(24.5, 15 + bob, "fff8d9")
    for ex in (19.5, 26.5):
        rect(ex, 20.5 + bob, 2, 3, dark)
        eye(ex, 22 + bob, col="ffc43b", glint="fffef2", closed=(frame == 3))


def draw_bat(frame):
    mem = "5c3c73"
    mem_hi = "8f62b0"
    mem_sh = "3c254d"
    bone = "2b1b38"
    body = "4a315e"
    ruff = "9d7eb3"
    if frame == 3:
        sculpt(24, 24, 7.8, 8.4, mem, hi=mem_hi, sh=bone)
        crease((21, 18, 23, 29), bone)
        crease((27, 18, 25, 29), bone)
        for side in (-1, 1):
            pgon([(24 + side * 2, 17), (24 + side * 6.5, 10.5), (24 + side * 5.5, 18)], body, out=None)
            pgon([(24 + side * 3, 16), (24 + side * 5.5, 12.2), (24 + side * 4.8, 16.5)], "b06491", out=None)
        rich_eye(21, 21, closed=True)
        rich_eye(25, 21, closed=True)
        px(22.5, 24, "ffffff")
        px(25.5, 24, "ffffff")
        return
    bob = -1 if frame == 1 else 0
    if not _BODY_ONLY:
        for side in (-1, 1):
            cx = 24
            if frame in (0, 2):
                pts = [(cx + side * 5, 19 + bob), (cx + side * 14, 9.5 + bob), (cx + side * 22.5, 11.8 + bob),
                       (cx + side * 18.5, 22 + bob), (cx + side * 13.5, 19.2 + bob), (cx + side * 9.5, 25 + bob), (cx + side * 5, 24 + bob)]
                P.draw.polygon(pts, fill="#" + mem)
                P.draw.polygon([(cx + side * 13.5, 19.2 + bob), (cx + side * 18.5, 22 + bob), (cx + side * 22.5, 11.8 + bob), (cx + side * 14, 13 + bob)], fill="#" + mem_sh)
                P.draw.line((cx + side * 5, 19 + bob, cx + side * 14, 9.5 + bob, cx + side * 22.5, 11.8 + bob), fill="#" + mem_hi, width=2)
                # Wing finger bone ribs
                P.draw.line((cx + side * 14, 10 + bob, cx + side * 13.5, 19 + bob), fill="#" + bone, width=1)
                P.draw.line((cx + side * 14, 10 + bob, cx + side * 18.2, 21.5 + bob), fill="#" + bone, width=1)
            else:
                pts = [(cx + side * 5, 20 + bob), (cx + side * 13.5, 23.8 + bob), (cx + side * 21.5, 30 + bob),
                       (cx + side * 15, 31.2 + bob), (cx + side * 11, 27 + bob), (cx + side * 6, 26 + bob)]
                P.draw.polygon(pts, fill="#" + mem)
                P.draw.line((cx + side * 5, 20 + bob, cx + side * 13.5, 23.8 + bob, cx + side * 21.5, 30 + bob), fill="#" + mem_hi, width=2)
                P.draw.line((cx + side * 13.5, 24 + bob, cx + side * 15, 31 + bob), fill="#" + bone, width=1)
    sculpt(24, 21.2 + bob, 6.4, 6.6, body, hi=mem_hi, sh=bone)
    ell(24, 24 + bob, 3.8, 2.5, ruff, out=None, hi="cbb2de", sh=body)
    for side in (-1, 1):
        pgon([(24 + side * 2, 16 + bob), (24 + side * 7.5, 7.5 + bob), (24 + side * 6.5, 17 + bob)], body, out=None)
        pgon([(24 + side * 3, 15.2 + bob), (24 + side * 6.2, 9.8 + bob), (24 + side * 5.5, 15.8 + bob)], "b36492", out=None)
        px(24 + side * 5.2, 12.5 + bob, "e396c2")
    for ex in (20.5, 25.5):
        rect(ex, 18.8 + bob, 2, 2, "ffcc4d")
        px(ex + 1, 19.5 + bob, "b85d14")
        px(ex, 18.8 + bob, "fffef5")
    ell(24, 21.2 + bob, 1.8, 1.1, bone, out=None)
    px(22, 23 + bob, "ffffff")
    px(25.5, 23 + bob, "ffffff")
    for fx in (21.5, 25.5):
        rect(fx, 27 + bob, 2, 2, bone)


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
