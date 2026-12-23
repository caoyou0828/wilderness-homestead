"""High-craft pixel-art atlas for homestead buildings, auto-tile fences, winter snow overlays,
enlarged ranch utility buildings, and layered large open-air livestock enclosures.

Generates game/assets/homestead.png and game/assets/homestead.gd.
"""
from math import cos, sin, tau
from random import Random
from PIL import Image, ImageDraw
import pixel_art as P

OUT = "3a2232"
WOOD = ("4e282a", "753a2c", "a55b33", "d68b48", "fcc974")
DARK_WOOD = ("381e24", "593028", "7e4631", "a66742", "cfa068")
RED_BARN = ("461c26", "7d2729", "b83e36", "de6350", "f79c7d")
CEDAR = ("4a2024", "7c342b", "ad4f37", "d6754d", "f5a973")
GREEN_ROOF = ("223b32", "315f47", "4d8a5e", "74b57c", "a9dc9e")
BLUE_ROOF = ("21304a", "304f75", "4577a6", "6fa4cf", "a9d6f0")
STONE = ("352938", "564657", "7e707a", "afa09c", "e5d4be")
IRON = ("282236", "41374d", "645a73", "8f8ba3", "cfd0dc")
BRASS = ("523026", "8a522a", "c48436", "ebb752", "fff09e")
COPPER = ("4a2425", "853d28", "c96c38", "ec9a52", "ffd48a")
GOLD = ("5c361e", "9e621f", "de9b28", "ffd24c", "fff5a8")
DIAMOND = ("1d3b52", "256c85", "30b3c7", "6cf2f5", "dcffff")
CANVAS = ("543b30", "8c6b4e", "c29f74", "e3c699", "faf0d2")
HAY = ("6b441e", "a37025", "d9a638", "f5cf58", "fff29e")
CLOTHS = ("571c2b", "942934", "c93e3e", "eb6b5c", "ffafa0")
RUIN = ("291e38", "46335e", "6a4f8a", "9679b8", "d0baeb")
SNOW = ("6b82a8", "96b2d4", "c8dff2", "e8f5ff", "ffffff")
MUD = ("3d261c", "5c3c29", "7d553b", "9e7250", "bd936c")
GRASS_YARD = ("3a6b38", "589444", "7ab54c", "a0cf5e", "c7e682")


def _hex(c):
    if c is None:
        return None
    if len(c) == 6:
        return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), int(c[6:8], 16))


def px(x, y, c):
    xi, yi = int(round(x)), int(round(y))
    if 0 <= xi < P.im.width and 0 <= yi < P.im.height:
        P.im.putpixel((xi, yi), _hex(c))


def rect(x, y, w, h, c):
    if w > 0 and h > 0:
        P.box(int(x), int(y), int(w), int(h), c)


def panel(x, y, w, h, pal):
    rect(x, y, w, h, pal[0])
    if w > 2 and h > 2:
        rect(x + 1, y + 1, w - 2, h - 2, pal[1])
    if w > 3 and h > 3:
        rect(x + 1, y + 1, w - 3, h - 3, pal[2])
        rect(x + 1, y + 1, w - 2, 1, pal[4])
        rect(x + 1, y + 1, 1, h - 2, pal[3])


def planks_h(x, y, w, h, pal, step=5, seed=1):
    rng = Random(seed)
    rect(x, y, w, h, pal[0])
    if w <= 2 or h <= 2:
        return
    rect(x + 1, y + 1, w - 2, h - 2, pal[2])
    for yy in range(y + 1, y + h - 1, step):
        bh = min(step, y + h - 1 - yy)
        tone = pal[2] if (yy // step) % 2 == 0 else pal[3]
        rect(x + 1, yy, w - 2, bh, tone)
        rect(x + 1, yy, w - 2, 1, pal[4] if bh > 2 else pal[3])
        if yy + bh - 1 < y + h - 1:
            rect(x + 1, yy + bh - 1, w - 2, 1, pal[1])
        # plank joints & wood grain
        jx = x + 3 + rng.randint(0, max(1, w - 7))
        if w > 12:
            rect(jx, yy, 1, bh, pal[1])
        for _ in range(max(1, w // 14)):
            gx = rng.randint(x + 2, max(x + 2, x + w - 5))
            rect(gx, yy + min(1, bh - 1), rng.randint(2, 4), 1, pal[1])
    # side vertical trim shadow
    rect(x + 1, y + 1, 1, h - 2, pal[3])
    rect(x + w - 2, y + 1, 1, h - 2, pal[1])


def planks_v(x, y, w, h, pal, step=5, seed=2):
    rng = Random(seed)
    rect(x, y, w, h, pal[0])
    if w <= 2 or h <= 2:
        return
    rect(x + 1, y + 1, w - 2, h - 2, pal[2])
    for xx in range(x + 1, x + w - 1, step):
        bw = min(step, x + w - 1 - xx)
        rect(xx, y + 1, bw, h - 2, pal[2] if (xx // step) % 2 == 0 else pal[3])
        rect(xx, y + 1, 1, h - 2, pal[4] if bw > 2 else pal[3])
        if xx + bw - 1 < x + w - 1:
            rect(xx + bw - 1, y + 1, 1, h - 2, pal[1])
        if h > 10:
            gy = y + 3 + rng.randint(0, max(1, h - 7))
            rect(xx + 1, gy, max(1, bw - 2), 1, pal[1])


def soft_shadow(cx, cy, rx, ry=None):
    if ry is None:
        ry = max(3, int(rx * 0.25))
    P.oval(cx + 1, cy, rx, ry, "202f3f48")
    P.oval(cx, cy, int(rx * 0.72), max(2, int(ry * 0.68)), "2e1c334c")


def auto_outline(img, col=OUT):
    oc = _hex(col)
    w, h = img.size
    pix = img.load()
    todo = []
    for y in range(h):
        for x in range(w):
            if pix[x, y][3] > 20:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and pix[nx, ny][3] > 200:
                    todo.append((x, y))
                    break
    for x, y in todo:
        pix[x, y] = oc


def make_icon(item_id, src_img, pad=1):
    icon = P.new("item/" + item_id, 24, 24)
    bbox = src_img.getbbox()
    crop = src_img.crop(bbox) if bbox else src_img
    max_s = 24 - pad * 2
    scale = min(max_s / max(1, crop.width), max_s / max(1, crop.height))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.NEAREST)
    icon.alpha_composite(resized, ((24 - nw) // 2, (24 - nh) // 2))
    return icon


def shingled_roof(x0, y0, w, h, pal, peak_inset=12, seed=7):
    """Pitched roof with overlapping staggered pixel shingles."""
    rng = Random(seed)
    rows = max(2, h // 5)
    for r in range(rows):
        frac = r / max(1, rows - 1)
        inset = int(round(peak_inset * (1.0 - frac)))
        ry = y0 + int(round(r * (h - 5) / max(1, rows - 1)))
        rx0 = x0 + inset
        rw = w - inset * 2
        rect(rx0, ry, rw, 6, pal[0])
        sx = rx0 + 1
        stagger = (r % 2) * 4
        while sx < rx0 + rw - 1:
            tw = min(7, rx0 + rw - 1 - sx)
            tone = rng.choice((pal[2], pal[2], pal[3]))
            rect(sx, ry + 1, tw, 4, tone)
            rect(sx, ry + 1, tw, 1, pal[4] if r < rows - 1 else pal[3])
            rect(sx, ry + 4, tw, 1, pal[1])
            if sx > rx0 + 1:
                rect(sx, ry + 1, 1, 4, pal[1])
            sx += 7 if stagger == 0 else 6
            stagger = 0
    # ridge beam
    rect(x0 + peak_inset, y0 - 1, w - peak_inset * 2, 3, pal[0])
    rect(x0 + peak_inset + 1, y0, w - peak_inset * 2 - 2, 1, pal[4])


def draw_snow_cap(w, h, bands):
    """Draw a soft pixel snow blanket over specified (x, y, width, height) roof bands."""
    for bx, by, bw, bh in bands:
        for xx in range(bx, bx + bw):
            drip = int(2 + 1.5 * sin(xx * 0.35) + sin(xx * 0.8) * 0.8)
            hh = max(2, bh + (drip if (xx % 3 != 0) else 0))
            rect(xx, by, 1, hh, SNOW[2])
            rect(xx, by, 1, max(1, hh - 2), SNOW[3])
            rect(xx, by, 1, max(1, hh // 2), SNOW[4])
            rect(xx, by + hh - 1, 1, 1, SNOW[1])
            if hh >= 4 and xx % 5 == 0:
                rect(xx, by + hh, 1, 2, SNOW[2])
                rect(xx, by + hh + 2, 1, 1, SNOW[0])


# ==============================================================================
# PART 1: 11 LEGACY HOMESTEAD BUILDINGS (replacing raw code rects in art_db.gd)
# ==============================================================================

def build_legacy_homestead():
    # 1. 木工工作台 workbench (2x1 -> 68x44)
    img = P.new("prop/workbench", 68, 44)
    soft_shadow(34, 39, 30, 5)
    # 4 sturdy legs + lower shelf
    for lx in (8, 54):
        panel(lx, 22, 7, 18, DARK_WOOD)
    planks_h(13, 30, 42, 6, DARK_WOOD, step=3, seed=11)
    # tabletop slab
    planks_h(4, 12, 60, 14, WOOD, step=4, seed=12)
    panel(3, 22, 62, 5, DARK_WOOD)
    # iron wood vise on left edge
    panel(2, 19, 6, 8, IRON)
    rect(1, 22, 4, 2, BRASS[3])
    # blueprint parchment on left side
    panel(10, 14, 16, 9, CANVAS)
    rect(12, 16, 10, 1, BLUE_ROOF[2])
    rect(12, 18, 8, 1, BLUE_ROOF[2])
    rect(12, 20, 11, 1, BLUE_ROOF[3])
    # hand saw & wooden mallet on right side
    panel(34, 14, 15, 4, IRON)
    rect(35, 17, 13, 1, IRON[4])
    panel(48, 13, 6, 6, RED_BARN)
    # mallet
    rect(55, 14, 3, 9, DARK_WOOD[3])
    panel(53, 12, 7, 4, IRON)
    # wood shavings on floor
    for sx, sy in ((22, 37), (25, 38), (44, 36), (48, 38)):
        rect(sx, sy, 3, 2, WOOD[4])
    make_icon("workbench", img)

    # 2. 石制熔炉 stone_furnace & stone_furnace_lit (1x1 -> 38x48)
    for lit in (False, True):
        key = "prop/stone_furnace_lit" if lit else "prop/stone_furnace"
        img = P.new(key, 38, 48)
        soft_shadow(19, 43, 16, 4)
        # tapered stone chimney
        panel(12, 4, 14, 12, STONE)
        panel(10, 3, 18, 4, IRON)
        # upper dome & cobbled body
        panel(6, 14, 26, 10, STONE)
        panel(4, 21, 30, 22, STONE)
        # masonry stone blocks
        for row_y in (18, 24, 30, 36):
            rect(5, row_y, 28, 1, STONE[0])
            off = 4 if (row_y // 6) % 2 else 9
            for bx in range(6 + off, 30, 8):
                rect(bx, row_y - 5, 1, 5, STONE[1])
                rect(bx + 1, row_y - 4, min(4, 32 - (bx + 1)), 1, STONE[4])
        # iron reinforcement band & rivets
        panel(3, 21, 32, 4, IRON)
        for rx in (6, 13, 24, 31):
            px(rx, 22, IRON[4])
        # arched firebox opening
        P.oval(19, 34, 8, 8, IRON[0])
        rect(11, 34, 16, 9, IRON[0])
        P.oval(19, 34, 7, 7, IRON[2])
        P.oval(19, 35, 5, 5, "1c141d")
        rect(14, 35, 10, 7, "1c141d")
        # stone hearth sill
        panel(8, 40, 22, 4, STONE)
        if lit:
            # glowing coals & blazing flames inside
            rect(14, 37, 10, 4, "c9351e")
            rect(15, 36, 8, 4, "ff6e1f")
            rect(16, 34, 6, 5, "ffb72b")
            rect(17, 36, 4, 3, "fff4a3")
            # warm glow spilled onto sill
            rect(12, 41, 14, 1, "ff9d47")
        else:
            # dark charcoal bed inside
            rect(15, 39, 8, 2, IRON[1])
            rect(16, 38, 5, 1, IRON[2])
        if lit:
            make_icon("stone_furnace", img)

    # 3. 铁砧修补台 repair_bench (1x1 -> 38x42)
    img = P.new("prop/repair_bench", 38, 42)
    soft_shadow(19, 37, 15, 4)
    # chunky oak stump base with iron hoop
    planks_v(8, 21, 22, 16, DARK_WOOD, step=4, seed=21)
    panel(7, 29, 24, 3, IRON)
    # forged steel anvil pedestal & horned body
    panel(11, 16, 16, 7, IRON)
    panel(6, 9, 24, 8, IRON)
    rect(7, 10, 22, 2, IRON[4])
    # tapered left horn
    P.poly(IRON[0], 1, 12, 7, 9, 7, 16)
    P.poly(IRON[3], 3, 12, 7, 10, 7, 14)
    rect(4, 11, 3, 1, IRON[4])
    # right heel
    panel(29, 10, 6, 5, IRON)
    # resting blacksmith hammer
    rect(21, 6, 2, 6, WOOD[3])
    panel(18, 4, 8, 4, IRON)
    # mini water quench bucket on right side
    panel(28, 27, 8, 10, WOOD)
    rect(29, 28, 6, 2, DIAMOND[3])
    make_icon("repair_bench", img)

    # 4. 储物木箱 chest (1x1 -> 36x36)
    img = P.new("prop/chest", 36, 36)
    soft_shadow(18, 31, 15, 4)
    # chest body & domed lid
    planks_h(4, 16, 28, 16, WOOD, step=4, seed=31)
    planks_h(3, 8, 30, 10, WOOD, step=3, seed=32)
    rect(4, 9, 28, 2, WOOD[4])
    # iron corner straps
    for sx in (6, 27):
        panel(sx, 8, 3, 24, IRON)
    # lid seam
    rect(3, 16, 30, 2, OUT)
    # brass clasp lock
    panel(15, 14, 6, 7, BRASS)
    rect(17, 16, 2, 3, OUT)
    px(17, 15, GOLD[4])
    make_icon("chest", img)

    # 5. 出货箱 shipping_bin (1x1 -> 38x38)
    img = P.new("prop/shipping_bin", 38, 38)
    soft_shadow(19, 33, 16, 4)
    planks_h(4, 16, 30, 17, WOOD, step=4, seed=41)
    # crimson painted slanted lid
    planks_h(3, 7, 32, 11, RED_BARN, step=3, seed=42)
    rect(4, 8, 30, 2, RED_BARN[4])
    # brass straps & gold coin emblem
    for sx in (6, 29):
        panel(sx, 7, 3, 26, BRASS)
    rect(3, 16, 32, 2, OUT)
    P.oval(19, 24, 6, 6, BRASS[0])
    P.oval(19, 24, 5, 5, GOLD[3])
    P.oval(19, 23, 3, 3, GOLD[4])
    rect(18, 21, 2, 6, GOLD[1])
    make_icon("shipping_bin", img)

    # 6. 简易帐篷 tent (2x2 -> 76x72)
    img = P.new("prop/tent", 76, 72)
    soft_shadow(38, 63, 33, 7)
    # guy ropes & stakes
    P.line(OUT, 22, 34, 4, 61, width=2)
    P.line(CANVAS[3], 22, 34, 5, 60, width=1)
    P.line(OUT, 54, 34, 72, 61, width=2)
    P.line(CANVAS[3], 54, 34, 71, 60, width=1)
    rect(2, 59, 4, 5, WOOD[2])
    rect(70, 59, 4, 5, WOOD[2])
    # main A-frame canvas pyramid with stitched panels
    P.poly(OUT, 38, 8, 69, 62, 7, 62)
    P.poly(CANVAS[2], 38, 10, 67, 60, 9, 60)
    # sunlit left slope, shaded right slope
    P.poly(CANVAS[3], 38, 10, 38, 60, 9, 60)
    P.poly(CANVAS[1], 38, 10, 67, 60, 48, 60)
    # decorative forest-green trim stripes near base
    P.poly(GREEN_ROOF[2], 14, 52, 62, 52, 66, 59, 10, 59)
    P.poly(GREEN_ROOF[3], 15, 52, 38, 52, 38, 57, 12, 57)
    # seam ribs
    P.line(CANVAS[1], 38, 12, 22, 60, width=1)
    P.line(CANVAS[1], 38, 12, 54, 60, width=1)
    # ridge pole finial
    panel(35, 5, 6, 8, WOOD)
    rect(37, 2, 2, 4, BRASS[3])
    # dark cozy entrance + rolled flaps + sleeping mat peek
    P.poly(OUT, 38, 28, 51, 61, 25, 61)
    P.poly("241724", 38, 31, 48, 60, 28, 60)
    # sleeping blanket peeking inside
    rect(32, 54, 12, 5, RED_BARN[2])
    rect(33, 54, 10, 2, RED_BARN[4])
    # rolled side flaps
    P.poly(CANVAS[4], 38, 29, 25, 61, 20, 57, 34, 29)
    P.poly(CANVAS[2], 38, 29, 51, 61, 56, 57, 42, 29)
    # hanging warm camp lantern under peak
    panel(36, 33, 4, 6, GOLD)
    rect(37, 35, 2, 3, "fff6ba")
    make_icon("tent", img)

    # 7. 三级自动洒水器 sprinkler_t1 / t2 / t3 (1x1 -> 34x36)
    for sid, core_pal, pipe_pal, has_gem in (
        ("sprinkler_t1", COPPER, IRON, False),
        ("sprinkler_t2", GOLD, IRON, False),
        ("sprinkler_t3", DIAMOND, GOLD, True),
    ):
        img = P.new("prop/" + sid, 34, 36)
        soft_shadow(17, 30, 12, 3)
        # stone/metal base pedestal
        P.oval(17, 28, 10, 4, pipe_pal[0])
        P.oval(17, 27, 9, 3, pipe_pal[2])
        P.oval(17, 26, 7, 2, pipe_pal[3])
        # central vertical pipe
        panel(14, 14, 6, 14, pipe_pal)
        # 4 directional sprinkler nozzles
        panel(5, 18, 24, 5, pipe_pal)
        panel(14, 10, 6, 16, pipe_pal)
        for nx, ny in ((5, 19), (26, 19), (15, 10), (15, 24)):
            rect(nx, ny, 3, 3, core_pal[3])
            px(nx + 1, ny + 1, DIAMOND[4])
        # central valve cap / crystal core
        P.oval(17, 19, 6, 6, core_pal[0])
        P.oval(17, 18, 5, 5, core_pal[2])
        P.oval(16, 17, 3, 3, core_pal[4])
        if has_gem:
            P.poly(DIAMOND[0], 17, 6, 22, 13, 17, 19, 12, 13)
            P.poly(DIAMOND[3], 17, 8, 20, 13, 17, 17, 14, 13)
            rect(16, 10, 2, 3, "ffffff")
        make_icon(sid, img)

    # 8. 室内床铺 indoor_bed (2x2 -> 68x54)
    img = P.new("prop/indoor_bed", 68, 54)
    soft_shadow(34, 49, 30, 5)
    # carved oak headboard & posts
    planks_h(5, 4, 58, 16, DARK_WOOD, step=4, seed=51)
    for px_x in (4, 58):
        panel(px_x, 2, 6, 48, DARK_WOOD)
        rect(px_x + 1, 2, 4, 2, WOOD[4])
    # frame & white mattress sheet
    panel(6, 16, 56, 33, WOOD)
    panel(9, 17, 50, 29, CANVAS)
    rect(10, 18, 48, 12, "fff9ee")
    # twin plump pillows
    for px_x in (12, 36):
        panel(px_x, 18, 20, 10, CANVAS)
        rect(px_x + 1, 19, 18, 7, "ffffff")
        rect(px_x + 3, 24, 14, 2, "dfd3c3")
    # quilted crimson duvet with warm gold trim fold
    panel(9, 27, 50, 19, CLOTHS)
    rect(10, 28, 48, 4, GOLD[3])
    rect(10, 28, 48, 1, GOLD[4])
    for qx in range(14, 56, 8):
        rect(qx, 33, 1, 11, CLOTHS[1])
    for qy in (36, 41):
        rect(11, qy, 46, 1, CLOTHS[1])
    # footboard rail
    panel(5, 44, 58, 6, DARK_WOOD)
    make_icon("indoor_bed", img)

    # 9. 古老遗迹宝箱 ruin_chest / ruin_chest_open & ruin_pillar
    for opened in (False, True):
        key = "prop/ruin_chest_open" if opened else "prop/ruin_chest"
        img = P.new(key, 36, 36)
        soft_shadow(18, 31, 15, 4)
        if not opened:
            panel(4, 15, 28, 17, RUIN)
            panel(3, 8, 30, 10, RUIN)
            rect(5, 9, 26, 2, RUIN[4])
            for sx in (6, 27):
                panel(sx, 8, 3, 24, GOLD)
            rect(3, 16, 30, 2, OUT)
            # glowing rune clasp
            panel(14, 13, 8, 9, GOLD)
            rect(16, 15, 4, 5, DIAMOND[3])
            rect(17, 16, 2, 2, "ffffff")
        else:
            panel(5, 3, 26, 11, RUIN)
            rect(6, 5, 24, 7, RUIN[0])
            panel(4, 14, 28, 18, RUIN)
            rect(6, 15, 24, 6, "1a1224")
            for sx in (6, 27):
                panel(sx, 14, 3, 18, GOLD)
            # tiny leftover moss/gold dust
            rect(10, 17, 4, 2, GOLD[3])
            rect(22, 18, 3, 2, RUIN[3])

    img = P.new("prop/ruin_pillar", 36, 52)
    soft_shadow(18, 47, 14, 4)
    # stepped ancient base
    panel(6, 40, 24, 8, STONE)
    panel(8, 36, 20, 6, STONE)
    # fluted carved stone shaft with chipped top
    panel(10, 10, 16, 28, STONE)
    for fx in (13, 17, 21):
        rect(fx, 12, 2, 24, STONE[1])
        rect(fx + 1, 12, 1, 24, STONE[4])
    # broken capital
    panel(7, 6, 22, 6, STONE)
    rect(23, 5, 6, 4, "00000000")
    # glowing rune mark + creeping emerald moss
    rect(16, 20, 4, 6, RUIN[3])
    rect(17, 21, 2, 4, DIAMOND[3])
    for mx, my, mw, mh in ((10, 26, 7, 5), (12, 30, 5, 4), (20, 13, 6, 4), (8, 39, 8, 3)):
        rect(mx, my, mw, mh, GREEN_ROOF[2])
        rect(mx, my, mw, 2, GREEN_ROOF[3])

    # 10. Auto-tile 木栅栏 (16 bitmask variants: N=1, E=2, S=4, W=8) + 独立木栅栏门 wood_gate
    for mask in range(16):
        img = P.new(f"fence_{mask}", 32, 34)
        n = bool(mask & 1)
        e = bool(mask & 2)
        s = bool(mask & 4)
        w = bool(mask & 8)
        # shadow
        P.oval(16, 30, 11 if (e or w) else 7, 3, "202f3f3c")
        # north vertical rails (behind center post)
        if n:
            panel(13, 0, 6, 16, WOOD)
            rect(14, 0, 2, 16, WOOD[4])
        # west horizontal rails
        if w:
            for ry in (11, 20):
                panel(0, ry, 14, 5, WOOD)
        # east horizontal rails
        if e:
            for ry in (11, 20):
                panel(18, ry, 14, 5, WOOD)
        # main central post
        panel(11, 5, 10, 25, DARK_WOOD)
        rect(12, 6, 3, 23, WOOD[3])
        rect(12, 6, 8, 2, WOOD[4])
        # south vertical rails (in front of center post)
        if s:
            panel(13, 20, 6, 14, WOOD)
            rect(14, 20, 2, 14, WOOD[4])
        # iron bolt cap
        rect(15, 13, 2, 2, IRON[3])
        if mask == 10:  # E+W canonical preview
            P.art["prop/wood_fence"] = img.copy()
            make_icon("wood_fence", img)

    # Legacy wood_fence_open (swinging half-rail)
    img = P.new("prop/wood_fence_open", 32, 34)
    P.oval(16, 30, 12, 3, "202f3f34")
    for px_x in (2, 23):
        panel(px_x, 6, 7, 24, DARK_WOOD)
        rect(px_x + 1, 7, 2, 22, WOOD[3])
    # swung-open gate leaf on left
    panel(4, 2, 11, 6, WOOD)
    rect(5, 3, 9, 2, WOOD[4])

    # Dedicated wood_gate (closed & open)
    for opened in (False, True):
        key = "prop/wood_gate_open" if opened else "prop/wood_gate"
        img = P.new(key, 32, 34)
        P.oval(16, 30, 14, 3, "202f3f40")
        # sturdy side posts with brass caps
        for px_x in (1, 24):
            panel(px_x, 4, 7, 26, DARK_WOOD)
            rect(px_x + 1, 5, 2, 24, WOOD[3])
            panel(px_x, 3, 7, 3, BRASS)
        if not opened:
            # arched cross-braced double timber gate
            planks_v(7, 8, 18, 19, WOOD, step=4, seed=61)
            for ry in (10, 22):
                panel(6, ry, 20, 4, DARK_WOOD)
            P.line(OUT, 8, 12, 23, 23, width=3)
            P.line(WOOD[3], 8, 12, 23, 23, width=1)
            # bright brass latch
            panel(14, 15, 4, 5, GOLD)
            make_icon("wood_gate", img)
        else:
            # gates swung inward cleanly leaving wide open passage
            panel(6, 2, 5, 11, WOOD)
            panel(21, 2, 5, 11, WOOD)
            rect(7, 3, 3, 2, GOLD[3])
            rect(22, 3, 3, 2, GOLD[3])


# ==============================================================================
# PART 2: ENLARGED RANCH UTILITY BUILDINGS (silo 2x2, trough 2x1, collector 2x1,
#         hive 1x1, dairy 1x1, trap 1x1)
# ==============================================================================

def build_ranch_utilities():
    # 1. 蓄料仓 silo (2x2 footprint -> 72x98 majestic cylindrical grain tower!)
    img = P.new("prop/silo", 72, 98)
    soft_shadow(36, 90, 30, 7)
    # stone foundation skirt
    panel(12, 74, 48, 18, STONE)
    for bx in range(18, 56, 9):
        rect(bx, 75, 1, 16, STONE[1])
        rect(bx + 1, 76, 4, 2, STONE[4])
    # tall cylindrical plank/metal silo body
    rect(14, 30, 44, 48, STONE[0])
    rect(15, 30, 42, 47, STONE[2])
    rect(16, 30, 12, 47, STONE[3])
    rect(18, 30, 5, 47, STONE[4])
    rect(46, 30, 10, 47, STONE[1])
    # vertical paneling seams
    for vx in range(20, 54, 6):
        rect(vx, 31, 1, 45, STONE[1])
    # 4 heavy iron tension bands with bolts
    for hy in (36, 48, 60, 72):
        panel(12, hy, 48, 4, IRON)
        for bx in (17, 29, 41, 53):
            px(bx, hy + 1, IRON[4])
    # copper-teal domed roof + weather finial
    P.oval(36, 30, 24, 18, GREEN_ROOF[0])
    P.oval(36, 29, 22, 16, BLUE_ROOF[2])
    P.oval(31, 25, 13, 10, BLUE_ROOF[3])
    P.oval(28, 22, 6, 4, BLUE_ROOF[4])
    # cupola vent & gold finial
    panel(31, 8, 10, 8, COPPER)
    panel(33, 3, 6, 6, GOLD)
    rect(35, 1, 2, 3, GOLD[4])
    # glass hay-level gauge window
    panel(29, 41, 12, 26, DARK_WOOD)
    rect(31, 43, 8, 22, "2a1d1f")
    rect(32, 49, 6, 15, HAY[3])
    rect(32, 49, 6, 3, HAY[4])
    for gy in (53, 57, 61):
        rect(32, gy, 6, 1, HAY[1])
    # side access ladder
    rect(48, 32, 2, 54, DARK_WOOD[0])
    rect(55, 32, 2, 54, DARK_WOOD[0])
    for ly in range(35, 84, 6):
        rect(48, ly, 9, 2, WOOD[3])
        rect(49, ly, 7, 1, WOOD[4])
    make_icon("silo", img)

    # 2. 饲料槽 trough (2x1 footprint -> 68x44 long feed manger with hay & veggies!)
    img = P.new("prop/trough", 68, 44)
    soft_shadow(34, 38, 30, 5)
    # 4 heavy timber trestle legs
    for lx in (9, 53):
        panel(lx, 24, 6, 16, DARK_WOOD)
    rect(12, 32, 44, 4, DARK_WOOD[1])
    # long flared wooden feed trough box
    P.poly(OUT, 3, 14, 65, 14, 60, 31, 8, 31)
    P.poly(WOOD[2], 5, 16, 63, 16, 58, 29, 10, 29)
    rect(6, 16, 56, 3, WOOD[4])
    rect(9, 25, 50, 3, WOOD[1])
    # iron corner bands
    for bx in (8, 32, 56):
        panel(bx, 15, 4, 15, IRON)
    # rich interior bed of golden hay + colorful feed veggies
    for hx, hy, rx, ry in ((16, 14, 9, 5), (29, 13, 11, 6), (43, 13, 10, 6), (53, 14, 8, 5)):
        P.oval(hx, hy, rx, ry, HAY[0])
        P.oval(hx, hy - 1, rx - 1, ry - 1, HAY[2])
        P.oval(hx - 1, hy - 2, max(2, rx - 3), max(2, ry - 2), HAY[3])
        rect(hx - 2, hy - 3, 4, 1, HAY[4])
    # carrot & apple accents peeking out of the feed trough
    P.oval(24, 12, 4, 2, COPPER[3])
    rect(20, 11, 2, 2, GREEN_ROOF[3])
    P.oval(46, 12, 3, 3, RED_BARN[3])
    px(45, 10, RED_BARN[4])
    make_icon("trough", img)

    # 3. 自动收集箱 collector (2x1 footprint -> 68x48 brass-bound hopper station!)
    img = P.new("prop/collector", 68, 48)
    soft_shadow(34, 43, 30, 5)
    # wide timber collection bin
    planks_h(8, 21, 52, 22, WOOD, step=5, seed=71)
    for cx in (8, 55):
        for cy in (21, 38):
            panel(cx, cy, 5, 5, BRASS)
    # wide funnel hopper on top
    P.poly(OUT, 4, 9, 64, 9, 55, 22, 13, 22)
    P.poly(DARK_WOOD[2], 6, 11, 62, 11, 53, 21, 15, 21)
    rect(7, 10, 54, 4, "24181e")
    rect(10, 11, 48, 2, "3d2b30")
    # glowing cyan-gold gear dial emblem in center
    P.oval(34, 32, 8, 8, IRON[0])
    P.oval(34, 32, 7, 7, DIAMOND[2])
    P.oval(33, 31, 4, 4, DIAMOND[3])
    panel(31, 29, 6, 6, GOLD)
    rect(33, 31, 2, 2, DIAMOND[4])
    # side inspection glass showing eggs/wool inside
    panel(15, 27, 9, 10, DARK_WOOD)
    rect(17, 29, 5, 6, CANVAS[4])
    panel(44, 27, 9, 10, DARK_WOOD)
    rect(46, 29, 5, 6, HAY[3])
    make_icon("collector", img)

    # 4. 养蜂箱 hive (1x1 -> 42x50, clean without static frozen bee — live bees animated in Godot!)
    img = P.new("prop/hive", 42, 50)
    soft_shadow(21, 44, 15, 4)
    for lx in (10, 29):
        panel(lx, 36, 4, 9, DARK_WOOD)
    panel(7, 34, 28, 4, WOOD)
    for by, pal in ((25, GOLD), (16, HAY)):
        planks_h(10, by, 22, 10, pal, step=4, seed=by)
    # entrance slot & golden honey drips
    rect(15, 32, 12, 3, OUT)
    rect(13, 20, 3, 6, GOLD[3])
    px(14, 26, GOLD[4])
    rect(26, 27, 3, 5, GOLD[3])
    px(27, 32, GOLD[4])
    # sloped shingled roof cap
    P.poly(OUT, 5, 16, 10, 9, 32, 9, 37, 16)
    P.poly(CEDAR[2], 7, 15, 11, 10, 31, 10, 35, 15)
    rect(10, 11, 22, 2, CEDAR[4])
    make_icon("hive", img)

    # 5. 乳品桶 dairy (1x1 -> 40x48, oak butter/cheese churn!)
    img = P.new("prop/dairy", 40, 48)
    soft_shadow(20, 43, 14, 4)
    # barrel staves
    planks_v(10, 18, 20, 25, WOOD, step=4, seed=81)
    # iron barrel hoops
    for hy in (22, 34):
        panel(9, hy, 22, 3, IRON)
    # creamy ceramic lid
    P.oval(20, 18, 11, 4, OUT)
    P.oval(20, 17, 10, 3, CANVAS[4])
    P.oval(18, 16, 6, 2, "ffffff")
    # wooden churn dasher handle
    panel(18, 6, 4, 12, WOOD)
    panel(14, 4, 12, 4, DARK_WOOD)
    # milk-drop porcelain crest
    P.oval(20, 29, 5, 4, OUT)
    P.oval(20, 29, 4, 3, "ffffff")
    px(20, 29, BLUE_ROOF[3])
    make_icon("dairy", img)

    # 6. 活捕笼 trap (1x1 -> 42x46)
    img = P.new("prop/trap", 42, 46)
    soft_shadow(21, 41, 16, 4)
    panel(6, 34, 30, 7, DARK_WOOD)
    rect(8, 18, 26, 17, "2b2430")
    rect(9, 19, 24, 15, "434752")
    for bx in range(7, 36, 4):
        rect(bx, 18, 2, 17, IRON[3])
        rect(bx, 18, 1, 17, IRON[4])
    panel(6, 17, 30, 3, IRON)
    panel(6, 25, 30, 2, IRON)
    # wooden top trigger handle
    panel(15, 11, 12, 3, WOOD)
    rect(15, 13, 2, 5, WOOD[2])
    rect(25, 13, 2, 5, WOOD[2])
    make_icon("trap", img)


# ==============================================================================
# PART 3: LARGE LAYERED OPEN-AIR LIVESTOCK ENCLOSURES
#   Each enclosure exports:
#     enclosure/<id>_ground  (W*32 x H*32, drawn beneath animals)
#     enclosure/<id>_back    (W*32 x (H*32 + ROOF_PAD), shelter + side fences + inner trough)
#     enclosure/<id>_front   (W*32 x 34, south front fence & open gate posts, in front of animals)
#     enclosure/<id>_snow    (W*32 x (H*32 + ROOF_PAD), winter roof & post snow)
#     prop/<id>              (composite full view for ghost preview & pasture guide)
#     item/<id>              (crisp 24x24 icon)
# ==============================================================================

ROOF_PAD = 32  # Extra headroom above anchor tile top for pitched roofs


def _draw_enclosure_yard_ground(w, h, shelter_px, style, seed):
    rng = Random(seed)
    img = P.new("_tmp_g", w, h)
    # Soft outer shadow around whole footprint
    rect(2, shelter_px - 6, w - 4, h - shelter_px + 4, "24303830")
    # Inner yard area
    yx0, yy0, yw, yh = 8, shelter_px - 4, w - 16, h - shelter_px - 2
    if style == "barn":
        base_c, patch_c, hi_c = "8fb854", "c9a66b", "e3c485"
    elif style == "stable":
        base_c, patch_c, hi_c = "b58f59", "997547", "d4b27d"
    elif style == "coop":
        base_c, patch_c, hi_c = "9cc45a", "d6b46b", "f0d48b"
    elif style == "pigpen":
        base_c, patch_c, hi_c = "8c6443", "6e4c33", "ad835a"
    else:  # hutch / kennel
        base_c, patch_c, hi_c = "82ba52", "68a346", "a9d96e"

    # Base yard fill: transparent for grass enclosures so seasonal terrain (spring/autumn/winter snow) shows through!
    if style == "pigpen":
        rect(yx0 + 2, yy0 + 2, yw - 4, yh - 4, "8c6443a8")
    elif style == "stable":
        rect(yx0 + 2, yy0 + 2, yw - 4, yh - 4, "b58f5990")
    # Inner shadow beneath back shelter eaves
    rect(yx0, yy0, yw, 9, "24182a38")
    # Trodden earth / straw / clover patches (strictly clamped inside fence border)
    patch_count = (yw * yh) // 240 if style in ("barn", "coop", "pigpen", "stable") else (yw * yh) // 360
    for _ in range(patch_count):
        rx = rng.randint(6, 16)
        ry = rng.randint(3, 7)
        if yw - 2 * rx - 6 <= 0 or yh - 2 * ry - 12 <= 0:
            continue
        px_x = rng.randint(yx0 + rx + 3, yx0 + yw - rx - 3)
        px_y = rng.randint(yy0 + ry + 8, yy0 + yh - ry - 4)
        if style in ("hutch", "kennel"):
            P.oval(px_x, px_y, rx, ry, "c9a66b88")
        else:
            P.oval(px_x, px_y, rx, ry, patch_c)
            P.oval(px_x - 2, px_y - 1, max(2, rx - 4), max(1, ry - 2), hi_c)
    # Gate approach path at south center
    cx = w // 2
    P.oval(cx, h - 10, 26, 12, "c4965a")
    P.oval(cx, h - 10, 18, 7, "deb476")
    # Style-specific floor details
    if style == "pigpen":
        # Big cozy mud wallow pool right in the middle!
        P.oval(cx - 12, yy0 + yh // 2 + 4, 46, 20, MUD[1])
        P.oval(cx - 12, yy0 + yh // 2 + 3, 40, 16, MUD[2])
        P.oval(cx - 18, yy0 + yh // 2 + 1, 18, 7, MUD[3])
        P.oval(cx + 8, yy0 + yh // 2 + 7, 12, 4, MUD[4])
    elif style == "stable":
        # Running track oval inside paddock
        P.oval(cx, yy0 + yh // 2 + 4, yw // 2 - 22, yh // 2 - 14, "a8814fc8")
        P.oval(cx, yy0 + yh // 2 + 4, yw // 2 - 42, yh // 2 - 28, "c7a67170")
    elif style in ("barn", "coop"):
        # Scattered golden straw wisps
        for _ in range(28):
            sx = rng.randint(yx0 + 10, yx0 + yw - 12)
            sy = rng.randint(yy0 + 10, yy0 + yh - 14)
            rect(sx, sy, rng.randint(3, 6), 1, HAY[3])
            rect(sx + 1, sy + 1, 2, 1, HAY[1])
    elif style in ("hutch", "kennel"):
        # Clover tufts & tiny wildflowers
        for _ in range(18):
            fx = rng.randint(yx0 + 10, yx0 + yw - 12)
            fy = rng.randint(yy0 + 10, yy0 + yh - 14)
            rect(fx, fy, 3, 2, GRASS_YARD[0])
            rect(fx, fy - 1, 2, 1, GRASS_YARD[4])
            if rng.random() < 0.35:
                px(fx + 1, fy - 1, "fff3b8")
    # Fence perimeter ground border
    rect(yx0, yy0, yw, 2, "4a312844")
    rect(yx0, yy0 + yh - 2, yw, 2, "4a312844")
    rect(yx0, yy0, 2, yh, "4a312844")
    rect(yx0 + yw - 2, yy0, 2, yh, "4a312844")
    del P.art["_tmp_g"]
    return img


def _draw_side_fences(w, h_total, shelter_y, post_pal=DARK_WOOD, rail_pal=WOOD):
    """Draw left & right perimeter wood fences from shelter_y down to bottom of enclosure."""
    y_end = h_total - 8
    for side_x in (4, w - 12):
        # Vertical posts every 28px
        for py in range(shelter_y - 4, y_end, 28):
            panel(side_x, py, 8, 18, post_pal)
            rect(side_x + 1, py + 1, 6, 2, rail_pal[4])
        # Continuous vertical side rail connecting posts
        panel(side_x + 2, shelter_y, 4, max(4, y_end - shelter_y), rail_pal)
        rect(side_x + 3, shelter_y + 1, 1, max(2, y_end - shelter_y - 2), rail_pal[4])


def _draw_built_in_trough(tx, ty, tw=44):
    """Draw the cozy built-in feed trough inside the yard (empty wooden trough base — filled state overlaid live!)."""
    P.oval(tx + tw // 2, ty + 14, tw // 2 + 2, 4, "202f3f40")
    panel(tx, ty, tw, 15, DARK_WOOD)
    rect(tx + 2, ty + 2, tw - 4, 6, "36211c")
    rect(tx + 3, ty + 3, tw - 6, 4, "4f3126")
    # wooden slats & iron corner clips
    rect(tx + 1, ty + 9, tw - 2, 4, WOOD[2])
    rect(tx + 1, ty + 9, tw - 2, 1, WOOD[4])
    for ix in (tx + 1, tx + tw - 4):
        rect(ix, ty + 1, 3, 13, IRON[2])


def _draw_front_fence(w, gate_w, post_pal=DARK_WOOD, rail_pal=WOOD):
    """South front fence layer (height 34px) with wide open central gateway + gate posts."""
    img = P.new("_tmp_f", w, 34)
    cx = w // 2
    g_left = cx - gate_w // 2
    g_right = cx + gate_w // 2
    # Shadow strip along fence line
    rect(4, 28, g_left - 4, 4, "202f3f3c")
    rect(g_right, 28, w - 4 - g_right, 4, "202f3f3c")
    # Left section rails
    if g_left > 10:
        for ry in (11, 20):
            panel(6, ry, g_left - 8, 5, rail_pal)
    # Right section rails
    if w - g_right > 10:
        for ry in (11, 20):
            panel(g_right + 2, ry, w - g_right - 8, 5, rail_pal)
    # Intermediate posts along left and right rails
    for px_x in range(4, g_left - 14, 32):
        panel(px_x, 6, 8, 24, post_pal)
        rect(px_x + 1, 7, 6, 2, rail_pal[4])
    for px_x in range(g_right + 14, w - 4, 32):
        panel(min(w - 12, px_x), 6, 8, 24, post_pal)
        rect(min(w - 11, px_x + 1), 7, 6, 2, rail_pal[4])
    # Tall welcoming gate posts flanking the open entrance
    for gx in (g_left - 9, g_right):
        panel(gx, 2, 9, 28, post_pal)
        rect(gx + 1, 3, 3, 26, rail_pal[3])
        panel(gx - 1, 1, 11, 4, BRASS)
    # Corner anchor posts
    for cx_p in (4, w - 12):
        panel(cx_p, 6, 8, 24, post_pal)
        rect(cx_p + 1, 7, 6, 2, rail_pal[4])
    del P.art["_tmp_f"]
    return img


def _build_enclosure(bid, tiles_w, tiles_h, shelter_px, gate_w, draw_shelter_fn):
    w = tiles_w * 32
    h = tiles_h * 32
    h_back = h + ROOF_PAD

    ground = _draw_enclosure_yard_ground(w, h, shelter_px, bid, seed=hash(bid) & 0xFFFF)
    P.art[f"enclosure/{bid}_ground"] = ground

    back = P.new(f"enclosure/{bid}_back", w, h_back)
    snow_bands = draw_shelter_fn(w, h_back, ROOF_PAD + shelter_px)
    _draw_side_fences(w, h_back, ROOF_PAD + shelter_px)

    front = _draw_front_fence(w, gate_w)
    P.art[f"enclosure/{bid}_front"] = front

    # Winter snow cap overlay aligned to back canvas
    snow = P.new(f"enclosure/{bid}_snow", w, h_back)
    draw_snow_cap(w, h_back, snow_bands)
    # Snow tufts on side fence posts
    for side_x in (4, w - 12):
        for py in range(ROOF_PAD + shelter_px - 4, h_back - 8, 28):
            rect(side_x, py - 1, 8, 3, SNOW[3])
            rect(side_x + 1, py - 2, 6, 2, SNOW[4])

    # Composite full sprite for ghost preview & pasture handbook
    comp = Image.new("RGBA", (w, h_back))
    comp.alpha_composite(ground, (0, ROOF_PAD))
    comp.alpha_composite(back, (0, 0))
    comp.alpha_composite(front, (0, h_back - 34))
    P.art["prop/" + bid] = comp
    make_icon(bid, comp)


def _shelter_barn(w, h_back, base_y):
    # Grand 10x7 Red Barn (width 320px, shelter spans x=12..308, y=6..base_y)
    bx, bw = 12, w - 24
    wall_y = base_y - 54
    planks_v(bx + 8, wall_y, bw - 16, 54, RED_BARN, step=7, seed=101)
    # Crisp cream vertical corner & mid trim posts
    for tx in (bx + 8, bx + 92, bx + bw - 98, bx + bw - 14):
        panel(tx, wall_y, 6, 54, CANVAS)
    # Stone foundation strip
    panel(bx + 6, base_y - 8, bw - 12, 8, STONE)
    # Classic wide white-X double barn doors in center
    dx = w // 2 - 32
    panel(dx, base_y - 44, 64, 44, CANVAS)
    planks_v(dx + 4, base_y - 40, 26, 40, RED_BARN, step=5, seed=102)
    planks_v(dx + 34, base_y - 40, 26, 40, RED_BARN, step=5, seed=103)
    rect(dx + 30, base_y - 40, 4, 40, CANVAS[4])
    for lx0, lx1 in ((dx + 5, dx + 28), (dx + 35, dx + 58)):
        P.line(CANVAS[4], lx0, base_y - 38, lx1, base_y - 3, width=3)
        P.line(CANVAS[4], lx1, base_y - 38, lx0, base_y - 3, width=3)
    # Side windows with shutters & flower boxes
    for wx in (bx + 30, bx + bw - 62):
        panel(wx, base_y - 38, 32, 22, CANVAS)
        rect(wx + 3, base_y - 35, 26, 16, "2e1c2b")
        rect(wx + 5, base_y - 33, 22, 12, GOLD[3])
        rect(wx + 15, base_y - 35, 2, 16, CANVAS[4])
        rect(wx + 3, base_y - 27, 26, 2, CANVAS[4])
    # Shingled pitched gambrel barn roof
    roof_y = wall_y - 38
    shingled_roof(bx - 2, roof_y, bw + 4, 44, IRON, peak_inset=22, seed=104)
    # Central white-trimmed hayloft gable + hay bale peeking out
    gx = w // 2
    P.poly(OUT, gx - 42, wall_y + 4, gx, roof_y - 8, gx + 42, wall_y + 4)
    P.poly(RED_BARN[2], gx - 37, wall_y + 2, gx, roof_y - 3, gx + 37, wall_y + 2)
    P.line(CANVAS[4], gx - 42, wall_y + 4, gx, roof_y - 8, gx + 42, wall_y + 4, width=3)
    panel(gx - 14, roof_y + 12, 28, 22, CANVAS)
    rect(gx - 11, roof_y + 15, 22, 16, "281924")
    # Golden hay peeking out of loft
    panel(gx - 9, roof_y + 22, 18, 8, HAY)
    # Built-in feed trough & water trough inside the yard
    _draw_built_in_trough(bx + 26, base_y + 12, 56)
    # Watering trough on right side
    panel(w - bx - 78, base_y + 12, 48, 15, STONE)
    rect(w - bx - 75, base_y + 14, 42, 7, DIAMOND[2])
    rect(w - bx - 73, base_y + 15, 22, 2, DIAMOND[4])
    # Stacked hay bales tucked near right wall
    panel(w - bx - 54, base_y - 16, 32, 18, HAY)
    rect(w - bx - 44, base_y - 15, 2, 16, RED_BARN[2])
    rect(w - bx - 32, base_y - 15, 2, 16, RED_BARN[2])
    return [(bx + 18, roof_y - 1, bw - 36, 9), (bx + 4, roof_y + 22, bw - 8, 6)]


def _shelter_stable(w, h_back, base_y):
    # Grand 10x7 Cedar Equestrian Stable (width 320px, 3 arched open stall bays + falcon roost!)
    bx, bw = 12, w - 24
    wall_y = base_y - 54
    # Deep warm shadow interior behind stall arches
    rect(bx + 8, wall_y + 6, bw - 16, 48, "2b1b1d")
    planks_h(bx + 8, wall_y, bw - 16, 20, WOOD, step=4, seed=111)
    # 4 heavy timber columns dividing 3 open stalls
    cols = [bx + 6, bx + 100, bx + bw - 108, bx + bw - 14]
    for cx_c in cols:
        panel(cx_c, wall_y, 8, 54, DARK_WOOD)
    # Stall half-doors & golden bedding straw inside each bay
    for i in range(3):
        sx0 = cols[i] + 8
        sx1 = cols[i + 1]
        sw = sx1 - sx0
        # golden hay bedding inside stall
        panel(sx0 + 6, base_y - 20, sw - 12, 16, HAY)
        # half-height wooden stall gate on left half of each bay
        planks_h(sx0 + 2, base_y - 24, sw // 2 + 4, 22, WOOD, step=5, seed=112 + i)
        # brass horseshoe plaque above center of bay
        mx = (sx0 + sx1) // 2
        P.oval(mx, wall_y + 11, 5, 5, GOLD[3])
        P.oval(mx, wall_y + 13, 3, 3, WOOD[1])
    # Pitched warm cedar shingle roof
    roof_y = wall_y - 36
    shingled_roof(bx - 2, roof_y, bw + 4, 42, CEDAR, peak_inset=20, seed=115)
    # Falcon roosting perch tower on right roof ridge!
    rx = w - 58
    panel(rx, roof_y - 12, 5, 18, DARK_WOOD)
    panel(rx - 10, roof_y - 14, 25, 4, WOOD)
    rect(rx - 8, roof_y - 13, 21, 1, GOLD[4])
    # Built-in feed trough & wooden horse-water barrel inside paddock
    _draw_built_in_trough(bx + 26, base_y + 12, 58)
    # Wooden hitching post & water barrel on right
    panel(w - bx - 60, base_y + 10, 22, 20, WOOD)
    rect(w - bx - 58, base_y + 12, 18, 6, BLUE_ROOF[3])
    rect(w - bx - 56, base_y + 13, 10, 2, DIAMOND[4])
    return [(bx + 18, roof_y - 1, bw - 36, 9), (bx + 4, roof_y + 20, bw - 8, 6)]


def _shelter_coop(w, h_back, base_y):
    # Cozy 7x5 Open-Air Poultry Coop (width 224px)
    bx, bw = 12, w - 24
    wall_y = base_y - 42
    planks_h(bx + 10, wall_y, bw - 20, 42, WOOD, step=5, seed=121)
    # Stone footings
    panel(bx + 8, base_y - 6, bw - 16, 6, STONE)
    # Cute arched chicken hatch + timber slatted ramp leading into yard
    cx = w // 2
    panel(cx - 14, base_y - 26, 28, 26, DARK_WOOD)
    rect(cx - 10, base_y - 22, 20, 22, "24161a")
    P.poly(OUT, cx - 10, base_y - 2, cx + 10, base_y - 2, cx + 16, base_y + 14, cx - 16, base_y + 14)
    P.poly(WOOD[2], cx - 8, base_y - 1, cx + 8, base_y - 1, cx + 13, base_y + 12, cx - 13, base_y + 12)
    for ry in (base_y + 2, base_y + 6, base_y + 10):
        rect(cx - 9, ry, 18, 1, DARK_WOOD[1])
    # Side egg nesting boxes with white eggs peeking out!
    panel(bx + 16, base_y - 22, 34, 18, DARK_WOOD)
    rect(bx + 19, base_y - 19, 28, 8, HAY[3])
    for ex in (bx + 24, bx + 33, bx + 41):
        P.oval(ex, base_y - 16, 3, 4, "fff9e6")
    # Mesh vent window on right
    panel(bx + bw - 52, base_y - 30, 32, 16, DARK_WOOD)
    rect(bx + bw - 49, base_y - 27, 26, 10, "2b2229")
    for gx in range(bx + bw - 46, bx + bw - 24, 5):
        rect(gx, base_y - 27, 1, 10, IRON[3])
    # Green shingled coop roof + cute red rooster weathervane!
    roof_y = wall_y - 30
    shingled_roof(bx, roof_y, bw, 36, GREEN_ROOF, peak_inset=16, seed=122)
    # Red rooster crest plaque
    panel(cx - 10, wall_y - 14, 20, 12, CANVAS)
    rect(cx - 4, wall_y - 11, 8, 6, RED_BARN[3])
    rect(cx - 2, wall_y - 13, 4, 2, RED_BARN[4])
    # Built-in grain trough on left & drinking dish on right
    _draw_built_in_trough(bx + 18, base_y + 10, 44)
    P.oval(w - bx - 38, base_y + 18, 13, 6, STONE[0])
    P.oval(w - bx - 38, base_y + 17, 11, 5, STONE[3])
    P.oval(w - bx - 38, base_y + 16, 8, 3, DIAMOND[3])
    return [(bx + 14, roof_y - 1, bw - 28, 8), (bx + 4, roof_y + 16, bw - 8, 5)]


def _shelter_pigpen(w, h_back, base_y):
    # Open-Air 7x5 Pigpen with Timber Shade Awning & Compost Corner (width 224px)
    bx, bw = 10, w - 20
    wall_y = base_y - 34
    # Open shaded pig shelter back wall + posts
    rect(bx + 8, wall_y + 6, bw - 16, 28, "36231e")
    planks_h(bx + 8, wall_y + 4, bw - 16, 14, DARK_WOOD, step=4, seed=131)
    for px_x in (bx + 6, bx + bw // 2 - 4, bx + bw - 14):
        panel(px_x, wall_y, 8, 34, DARK_WOOD)
    # Straw sleeping bed tucked inside left shade
    panel(bx + 18, base_y - 16, 54, 14, HAY)
    # Sloped weathered wood-shingle awning roof
    roof_y = wall_y - 24
    shingled_roof(bx, roof_y, bw, 30, WOOD, peak_inset=12, seed=132)
    # Cute pink pig-snout wooden sign centered on awning
    cx = w // 2
    panel(cx - 12, wall_y - 8, 24, 14, DARK_WOOD)
    P.oval(cx, wall_y - 1, 7, 5, "f59d93")
    px(cx - 2, wall_y - 1, OUT)
    px(cx + 2, wall_y - 1, OUT)
    # Built-in feed trough & compost corner box inside yard
    _draw_built_in_trough(bx + 20, base_y + 8, 46)
    panel(w - bx - 54, base_y + 6, 36, 18, DARK_WOOD)
    rect(w - bx - 51, base_y + 9, 30, 9, MUD[1])
    for mx, my in ((w - bx - 44, base_y + 11), (w - bx - 34, base_y + 13)):
        rect(mx, my, 4, 3, GREEN_ROOF[3])
    return [(bx + 10, roof_y - 1, bw - 20, 8), (bx + 3, roof_y + 14, bw - 6, 5)]


def _shelter_hutch(w, h_back, base_y):
    # Cozy 5x4 Garden Rabbit Hutch & Clover Pen (width 160px)
    bx, bw = 12, w - 24
    wall_y = base_y - 36
    # Raised legs
    for lx in (bx + 10, bx + bw - 16):
        panel(lx, base_y - 14, 6, 16, DARK_WOOD)
    # Main raised wooden rabbit hutch with mesh screen
    planks_h(bx + 8, wall_y, bw - 16, 26, WOOD, step=5, seed=141)
    # Wire mesh right half
    panel(w // 2, wall_y + 5, bw // 2 - 14, 16, DARK_WOOD)
    rect(w // 2 + 2, wall_y + 7, bw // 2 - 18, 12, "2e2326")
    for mx in range(w // 2 + 5, w // 2 + bw // 2 - 16, 5):
        rect(mx, wall_y + 7, 1, 12, IRON[3])
    for my in range(wall_y + 10, wall_y + 18, 4):
        rect(w // 2 + 2, my, bw // 2 - 18, 1, IRON[3])
    # Wooden bunny door with carrot charm on left
    panel(bx + 16, wall_y + 5, 28, 16, DARK_WOOD)
    rect(bx + 24, wall_y + 10, 9, 5, COPPER[3])
    rect(bx + 21, wall_y + 11, 4, 3, GREEN_ROOF[3])
    # Sloped emerald shingle roof
    roof_y = wall_y - 22
    shingled_roof(bx, roof_y, bw, 26, GREEN_ROOF, peak_inset=10, seed=142)
    # Little bunny ramp + built-in carrot trough
    P.poly(WOOD[2], bx + 22, base_y - 10, bx + 36, base_y - 10, bx + 42, base_y + 6, bx + 20, base_y + 6)
    _draw_built_in_trough(w - bx - 54, base_y + 6, 40)
    return [(bx + 8, roof_y - 1, bw - 16, 7), (bx + 3, roof_y + 11, bw - 6, 4)]


def _shelter_kennel(w, h_back, base_y):
    # Cozy 5x4 Companion Courtyard (width 160px: blue-roofed kennel + owl perch + cat cushion!)
    bx, bw = 12, w - 24
    wall_y = base_y - 36
    # Cozy timber kennel house on left-center
    kx, kw = bx + 10, 82
    planks_h(kx, wall_y + 2, kw, 34, WOOD, step=5, seed=151)
    # Arched warm dark doorway
    cx_k = kx + kw // 2
    P.oval(cx_k, base_y - 14, 13, 13, "291a20")
    rect(cx_k - 13, base_y - 14, 26, 14, "291a20")
    # Paw badge plaque above arch
    panel(cx_k - 11, wall_y + 5, 22, 9, CANVAS)
    rect(cx_k - 3, wall_y + 9, 6, 3, DARK_WOOD[1])
    for px_d in (cx_k - 4, cx_k, cx_k + 4):
        px(px_d, wall_y + 7, DARK_WOOD[1])
    # Blue shingled roof
    roof_y = wall_y - 24
    shingled_roof(kx - 6, roof_y, kw + 12, 28, BLUE_ROOF, peak_inset=12, seed=152)
    # Right side: owl roost perch + cozy red cat cushion!
    px_o = bx + bw - 26
    panel(px_o, wall_y - 10, 5, 46, DARK_WOOD)
    panel(px_o - 9, wall_y - 12, 23, 4, WOOD)
    P.oval(px_o - 14, base_y - 5, 11, 5, RED_BARN[0])
    P.oval(px_o - 14, base_y - 6, 10, 4, RED_BARN[3])
    # Built-in companion feed bowl/trough (placed cleanly to the right beneath cat cushion)
    _draw_built_in_trough(w - bx - 50, base_y + 7, 38)
    return [(kx + 4, roof_y - 1, kw - 8, 7), (kx - 3, roof_y + 12, kw + 6, 5)]


def build_all_enclosures():
    # (id, tiles_w, tiles_h, shelter_px, gate_w, drawer)
    specs = [
        ("barn", 10, 7, 80, 64, _shelter_barn),
        ("stable", 10, 7, 80, 64, _shelter_stable),
        ("coop", 7, 5, 64, 58, _shelter_coop),
        ("pigpen", 7, 5, 56, 58, _shelter_pigpen),
        ("hutch", 5, 4, 56, 46, _shelter_hutch),
        ("kennel", 5, 4, 56, 46, _shelter_kennel),
    ]
    for bid, tw, th, sh_px, gw, fn in specs:
        _build_enclosure(bid, tw, th, sh_px, gw, fn)


# ==============================================================================
# PART 4: WINTER SNOW OVERLAYS FOR EXISTING STANDALONE BUILDINGS
# ==============================================================================

    # Built-in trough filled food overlay (drawn live inside enclosures when feed/food is present)
    P.new("enclosure/trough_fill", 48, 12)
    for hx, hy, rx, ry in ((9, 7, 7, 3), (19, 6, 8, 4), (30, 6, 8, 4), (39, 7, 7, 3)):
        P.oval(hx, hy, rx, ry, HAY[0])
        P.oval(hx, hy - 1, rx - 1, max(1, ry - 1), HAY[2])
        rect(hx - 2, hy - 2, 4, 1, HAY[4])
    P.oval(16, 5, 3, 2, COPPER[3])
    px(13, 5, GREEN_ROOF[3])
    P.oval(32, 5, 3, 2, RED_BARN[3])
    px(31, 4, RED_BARN[4])


def build_winter_snow_overlays():
    # farmhouse (104x106 in meadow.png)
    P.new("snow/farmhouse", 104, 106)
    draw_snow_cap(104, 106, [
        (26, 6, 52, 7),
        (14, 24, 76, 6),
        (4, 43, 96, 5),
        (70, 2, 18, 4),  # chimney cap snow
    ])
    # shop_stall (88x96 in coast.png)
    P.new("snow/shop_stall", 88, 96)
    draw_snow_cap(88, 96, [
        (28, 22, 32, 6),
        (12, 34, 64, 5),
    ])
    # tent (76x72 in homestead.png)
    P.new("snow/tent", 76, 72)
    draw_snow_cap(76, 72, [
        (32, 11, 12, 6),
        (24, 22, 28, 5),
        (16, 35, 44, 4),
    ])
    # silo (72x98)
    P.new("snow/silo", 72, 98)
    draw_snow_cap(72, 98, [
        (18, 13, 36, 7),
        (14, 21, 44, 5),
    ])
    # bakery (36x44 in kitchen.png)
    P.new("snow/bakery", 36, 44)
    draw_snow_cap(36, 44, [
        (8, 12, 20, 5),
        (21, 4, 12, 3),
    ])
    # stone_furnace (38x48)
    P.new("snow/stone_furnace", 38, 48)
    draw_snow_cap(38, 48, [
        (10, 3, 18, 3),
        (6, 14, 26, 4),
    ])
    # hive (42x50)
    P.new("snow/hive", 42, 50)
    draw_snow_cap(42, 50, [(8, 9, 26, 4)])
    # workbench (68x44) — subtle frost drift along rear bench edge so tools remain visible
    P.new("snow/workbench", 68, 44)
    draw_snow_cap(68, 44, [(5, 12, 24, 2), (38, 12, 24, 2)])
    # chest / shipping_bin
    P.new("snow/chest", 36, 36)
    draw_snow_cap(36, 36, [(4, 7, 28, 3)])
    P.new("snow/shipping_bin", 38, 38)
    draw_snow_cap(38, 38, [(4, 6, 30, 3)])


def main():
    P.art.clear()
    build_legacy_homestead()
    build_ranch_utilities()
    build_all_enclosures()
    build_winter_snow_overlays()
    P.write_atlas("homestead", 1024)


if __name__ == "__main__":
    main()
