"""Draw high-craft layered pixel sprites on a 24px-wide rig. The feet are the origin in Godot."""
from pixel_art import (art, box, line, new, oval, poly, shadow, write_atlas)

INK = "342135"
BROWN = "71312e"
WHEAT = "ffcf75"
WHITE = "fff3d4"

# (light_skin, mid_skin, deep_shade, cheek_blush)
SKINS = [
    ("ffe4b0", "efa46e", "c96842", "ff8e75"),
    ("ffd5b8", "ee987e", "ba6358", "ff8a88"),
    ("e89b64", "b8643f", "8f4330", "fa785a"),
    ("ab5e43", "7d3d35", "572a30", "cf5c4c"),
]

# (deep_base, main_tone, warm_highlight, angel_halo_sheen)
HAIR = [
    ("5c2b2f", "a44628", "dc6c31", "ffb85c"),
    ("331f36", "523049", "7a4555", "b56e5c"),
    ("8c4020", "c77528", "f3ad3a", "ffe985"),
    ("202238", "313352", "4b4c73", "7378ad"),
    ("613554", "914f7c", "cf6a97", "ffabc2"),
    ("504561", "8e8399", "cfc3bf", "fff4d9"),
]

SHIRTS = {
    "sea": ("1f3a52", "236a80", "389ba6", "aee0c5"),
    "berry": ("541c3d", "94324b", "d65856", "ffba82"),
    "leaf": ("24402f", "3e8247", "78bd3a", "dff06e"),
    "sun": ("873c21", "c96b2a", "f59e36", "ffe078"),
    "linen_tunic": ("214f70", "358499", "5cc4c9", "c4f7dc"),
    "leather_vest": ("54282d", "8c4b2a", "ba6b38", "ffc470"),
    "winter_coat": ("312959", "4e479e", "7578cf", "dcebff"),
    "diamond_armor": ("283c69", "267d94", "3adstrokes"[0:2] + "ded0" if False else "3ae0cc", "e3fffb"),
}
DIRECTIONS = ["down", "right", "up"]


def _rgb(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _hex(r, g, b):
    return "%02x%02x%02x" % (max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b))))


def mix(h1, h2, t):
    r1, g1, b1 = _rgb(h1)
    r2, g2, b2 = _rgb(h2)
    return _hex(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)


def stamp(rows, palette, x=0, y=0):
    expected_w = len(rows[0]) if rows else 0
    for v, row in enumerate(rows):
        assert len(row) == expected_w, f"Row {v} width {len(row)} != {expected_w}: {row}"
        for u, k in enumerate(row):
            if k != "." and k in palette:
                c = palette[k]
                if c:
                    box(x + u, y + v, 1, 1, c)


FACE_DOWN_OPEN = [
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    ".......kkkkkkkkkk.......",
    "......kmmmmmmmmmmk......",
    ".....kmssssssssssmk.....",
    ".....kmssssssssssmk.....",
    ".....kmmssssssssmmk.....",
    "....kkmsbbssssbbsmkk....",
    "...kmmssssssssssssmmk...",
    "...kmdsswEsssswEssdmk...",
    "...kmdssEIssssEIssdmk...",
    "...kmmssIlssnsIlssmmk...",
    "....kkpPssssssssPpkk....",
    ".....kmssssddssssmk.....",
    "......kmmssssssmmk......",
    ".......kkkddddkkk.......",
    ".........kmssmk.........",
    "........................",
    "........................",
]

FACE_DOWN_BLINK = [
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    ".......kkkkkkkkkk.......",
    "......kmmmmmmmmmmk......",
    ".....kmssssssssssmk.....",
    ".....kmssssssssssmk.....",
    ".....kmmssssssssmmk.....",
    "....kkmsbbssssbbsmkk....",
    "...kmmssssssssssssmmk...",
    "...kmdssssssssssssdmk...",
    "...kmdsbssssssssbsdmk...",
    "...kmmsskkssnskkssmmk...",
    "....kkpPssssssssPpkk....",
    ".....kmssssddssssmk.....",
    "......kmmssssssmmk......",
    ".......kkkddddkkk.......",
    ".........kmssmk.........",
    "........................",
    "........................",
]

FACE_RIGHT_OPEN = [
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    ".......kkkkkkkkk........",
    "......kmmmmmmmmmk.......",
    ".....kmmssssssssmk......",
    ".....kmmsssssssssmk.....",
    ".....kmmsssssssssmk.....",
    ".....kmmsssssssbbmk.....",
    ".....kmmmssssssssmk.....",
    ".....kmmmkdssswEsmk.....",
    ".....kmmmdkssssEIsmkk...",
    ".....kmmmdkssssIlsssk...",
    ".....kmmmmkssPpstssmk...",
    "......kmmmmssssddsmk....",
    ".......kmmmsssssmmk.....",
    "........kkkddddkkk......",
    ".........kmssmk.........",
    "........................",
    "........................",
]

FACE_RIGHT_BLINK = [
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    ".......kkkkkkkkk........",
    "......kmmmmmmmmmk.......",
    ".....kmmssssssssmk......",
    ".....kmmsssssssssmk.....",
    ".....kmmsssssssssmk.....",
    ".....kmmsssssssbbmk.....",
    ".....kmmmssssssssmk.....",
    ".....kmmmkdssssssmk.....",
    ".....kmmmdksssbsssmkk...",
    ".....kmmmdksssskksssk...",
    ".....kmmmmkssPpstssmk...",
    "......kmmmmssssddsmk....",
    ".......kmmmsssssmmk.....",
    "........kkkddddkkk......",
    ".........kmssmk.........",
    "........................",
    "........................",
]

FACE_UP = [
    "........................",
    "........................",
    "........................",
    "........................",
    "........................",
    ".......kkkkkkkkkk.......",
    "......kmmmmmmmmmmk......",
    ".....kmmssssssssmmk.....",
    ".....kmssssssssssmk.....",
    ".....kmssssssssssmk.....",
    "....kkmmssssssssmmkk....",
    "...kmmmssssssssssmmmk...",
    "...kmmdmmmmmmmmmmddmk...",
    "...kmmdmmmmmmmmmmddmk...",
    "...kmmmmmmmmmmmmmmmmk...",
    "....kkmmmmmmmmmmmmkk....",
    ".....kmmmddddddmmmk.....",
    "......kmmddddddmmk......",
    ".......kkkddddkkk.......",
    ".........kddddk.........",
    "........................",
    "........................",
]


def faces():
    for i, (s, m, d, pink) in enumerate(SKINS):
        pal = {
            "k": INK,
            "s": s,
            "m": m,
            "d": d,
            "b": mix(d, INK, 0.35),
            "n": mix(m, d, 0.38),
            "t": mix(s, m, 0.45),
            "p": mix(s, pink, 0.55),
            "P": pink,
            "w": "fffef4",
            "E": "261629",
            "I": "5c2d3d",
            "l": "a85c48",
        }
        for face in DIRECTIONS:
            for blink in [0, 1]:
                new(f"face_{face}_{i}_{blink}", 24, 22)
                if face == "up":
                    stamp(FACE_UP, pal)
                elif face == "down":
                    stamp(FACE_DOWN_BLINK if blink else FACE_DOWN_OPEN, pal)
                else:
                    stamp(FACE_RIGHT_BLINK if blink else FACE_RIGHT_OPEN, pal)
        new("hand_" + str(i), 6, 6)
        stamp([
            ".kkkk.",
            "kssssk",
            "ksssmk",
            "kmsdmk",
            ".kddk.",
            "..kk..",
        ], dict(k=INK, s=s, m=m, d=d))


# 3 crafted hairstyles x 3 directions (24x22):
#   k=INK, b=deep_base, h=main_tone, a=warm_highlight, g=angel_sheen, r=ribbon_dark, R=ribbon_lit
HAIR_GRIDS = {
    # Style 0: Layered windswept adventurer short crop
    (0, "down"): [
        ".........kk..kk.........",
        ".......kkhhkkhhkk.......",
        ".....kkhaaaahhhahkk.....",
        "....khaaggaaahaahhhk....",
        "...khaagaaahhhhaahbhk...",
        "...khhaahhhhhhhahhhbk...",
        "..khhhbhhbhahhbhhbhbbk..",
        "..khbbbhbbhhhbhhbbbbbk..",
        "..kbbbhbk.khbk.kbbbbbk..",
        "..kbbbk...kbbk...kbbbk..",
        "...kbk.....kk.....kbk...",
        "...kbk............kbk...",
        "....k..............k....",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
    ],
    (0, "right"): [
        "........kk...kk.........",
        "......kkhhkkkhhkk.......",
        "....kkhaaaahhhhahkk.....",
        "...khaaggaaahhaahhhk....",
        "..khaagaaahhhhhahhhbk...",
        "..khhaahhhhhhhhahhhbbk..",
        "..khhhbhhbbhhhhhbhhbbk..",
        "..khbbbbhbbbhbbk.khbbk..",
        "..kbbbbbbbbbbbk...kbbk..",
        "...kbbbbbbbbbk.....kk...",
        "..kkbbbbbbkbbk..........",
        "..kbbbbbbk.kbk..........",
        "...kbbbbbk..k...........",
        "...kbbbbbk..............",
        "....kbbbbk..............",
        ".....kbbk...............",
        "......kk................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
    ],
    (0, "up"): [
        ".........kk..kk.........",
        ".......kkhhkkhhkk.......",
        ".....kkhaaaahhhahkk.....",
        "....khaaggaaahaahhhk....",
        "...khaagaaahhhhaahbhk...",
        "...khhaahhhhhhhahhhbk...",
        "..khhhhahhhhhhhahhhbbk..",
        "..khhhbhhhhhhhhhbhhbbk..",
        "..khbbhbbhhhhhbbhbbbbk..",
        "..kbbbbhbbbhbbbhbbbbbk..",
        "..kbbbbbhbbbbbhbbbbbbk..",
        "...kbbbbbbbbbbbbbbbbk...",
        "...kbbbhbbbbbbbhbbbbk...",
        "....kbbkbbbhbbbkkbbk....",
        "....kbk.kbbkbbk..kbk....",
        ".....k...kk.kk....k.....",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
    ],
    # Style 1: Silky parted bob with shoulder-draping side locks
    (1, "down"): [
        "........kkkkkkkk........",
        "......kkhhhhhhhhkk......",
        ".....khaaaahhaaaahk.....",
        "....khaggaahhaaggahk....",
        "...khaaaahhhhhhaaaahk...",
        "...khhhhhhhhhhhhhhhhk...",
        "..khhhbhhhhbhhhhbhhhbk..",
        "..khhbbhhbbkhhbbhhbbbk..",
        "..khbbbbbbk..kbbbbbbbk..",
        "..kbbbbbk......kbbbbbk..",
        "..kbbbbk........kbbbbk..",
        "..khbbk..........kbbhk..",
        "..khbbk..........kbbhk..",
        "..khbbk..........kbbhk..",
        "..kbbbk..........kbbbk..",
        "..kbbbk..........kbbbk..",
        "..kbbbk..........kbbbk..",
        "...kbbbk........kbbbk...",
        "...kbbbk........kbbbk...",
        "....kbbk........kbbk....",
        ".....kk..........kk.....",
        "........................",
    ],
    (1, "right"): [
        ".......kkkkkkkkk........",
        ".....kkhhhhhhhhhkk......",
        "....khaaaahhhhaaaahk....",
        "...khaggaahhhhaaggahk...",
        "...khaaaahhhhhhaaaabk...",
        "..khhhhhhhhhhhhhhhhbbk..",
        "..khhhbhhhhhhhhhbhhbbk..",
        "..khhbbhhhhbbhhk.khbbk..",
        "..khbbbbhhbbbbk...kbbk..",
        "..khbbbbhbbbbbk....kk...",
        "..khbbbbhbbkbbk.........",
        "..khbbbbhbbk.kk.........",
        "..kbbbbbhbbk............",
        "..kbbbbbbbbk............",
        "..kbbbbbbbbk............",
        "..kbbbbbbbbk............",
        "...kbbbbbbbk............",
        "...kbbbbbbk.............",
        "....kbbbbbk.............",
        ".....kbbbk..............",
        "......kkk...............",
        "........................",
    ],
    (1, "up"): [
        "........kkkkkkkk........",
        "......kkhhhhhhhhkk......",
        ".....khaaaahhaaaahk.....",
        "....khaggaahhaaggahk....",
        "...khaaaahhhhhhaaaahk...",
        "...khhhhhhhhhhhhhhhhk...",
        "..khhhhhhhhhhhhhhhhhbk..",
        "..khhhbhhhhhhhhhbhhhbk..",
        "..khhbbhhhhhhhhhbbhhbk..",
        "..khbbbhbbbbbbbhbbbbbk..",
        "..khbbbbhbbbbbhbbbbbbk..",
        "..khbbbbhbbbbbhbbbbbbk..",
        "..kbbbbbbhbbbhbbbbbbbk..",
        "..kbbbbbbhbbbhbbbbbbbk..",
        "..kbbbbbbbbbbbbbbbbbbk..",
        "..kbbbbbbbbbbbbbbbbbbk..",
        "...kbbbbbhbbbbhbbbbbk...",
        "...kbbbbbkbbbbkbbbbbk...",
        "....kbbbk.kbbk.kbbbk....",
        ".....kkk...kk...kkk.....",
        "........................",
        "........................",
    ],
    # Style 2: Bouncy wavy adventurer high-ponytail with crimson ribbon
    (2, "down"): [
        ".........kkkkkk.........",
        "........kRrrrrRk........",
        "......kkhhhhhhhhkk......",
        "....kkhaaaahhaaaahkk....",
        "...khaaggaahhaaggahhk...",
        "...khaaahhhhhhhhaaabk...",
        "..khhhbhhbhahhbhhbhbbk..",
        "..khbbbhbbkhhkbbhbbbbk..",
        "..kbbbbbk..kk..kbbbbbk..",
        "..kbbbbk........kbbbbk..",
        "..kbbbk..........kbbbk..",
        "...kbbk..........kbbk...",
        "...kbk............kbk...",
        "....k..............k....",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
    ],
    (2, "right"): [
        ".........kkkk...........",
        "...kkkk.kRrrRkkkk.......",
        "..khaahkkrrrrhhhahkk....",
        ".khaggahkrRrkhaaggahk...",
        ".khaaahbhkkkkhhaaaahbk..",
        "khhhhhbbhhbhhhhhhhhhbbk.",
        "khhbhhbbbhbbhhhhhhbhbbk.",
        "khbbbbbk.kbbbbbhhk.khbk.",
        "kbbbbbk..kbbbbbbk...kbk.",
        "kbbbbk...kbbbbbbk....k..",
        ".kbbbk...kbbbbkbbk......",
        ".kbbbk....kbbbk.k.......",
        "..kbbbk...kbbbk.........",
        "...kbbk....kbbk.........",
        "....kbk.....kk..........",
        ".....k..................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
    ],
    (2, "up"): [
        "........kkkkkkkk........",
        "......kkhhhhhhhhkk......",
        ".....khaaaahhaaaahk.....",
        "....khaggaahhaaggahk....",
        "...khaaaahhhhhhaaaahk...",
        "...khhhhhhkkkkhhhhhhk...",
        "..khhhhhhkRrrRkhhhhhbk..",
        "..khhbbhhkrRRrkhhbbhbk..",
        "..khbbbbbkrrrrkbbbbbbk..",
        "..kbbbbbkhaaaahkbbbbbk..",
        "..kbbbbkhaggaahhkbbbbk..",
        "...kbbbkhaaahhhhkbbbk...",
        "...kbbbkhhhhbhhhkbbbk...",
        "....kbbkhbbhbbbhkbbk....",
        ".....kkkhbbbbbbbhkkk....",
        ".......kbbbbbbbbk.......",
        "........kbbbbbbk........",
        "........kbbkkbbk........",
        ".........kk..kk.........",
        "........................",
        "........................",
        "........................",
    ],
}


def hair():
    for index, (b, h, a, g) in enumerate(HAIR):
        colors = dict(k=INK, b=b, h=h, a=a, g=g, r="b82d30", R="ff7369")
        for style in range(3):
            for face in DIRECTIONS:
                new(f"hair_{face}_{style}_{index}", 24, 22)
                stamp(HAIR_GRIDS[(style, face)], colors)


def torsos():
    for key, (deep, mid, main, hi) in SHIRTS.items():
        for face in DIRECTIONS:
            new(f"coat_{key}_{face}", 16, 15)
            if key in ("sea", "berry", "leaf", "sun"):
                # Island traveler tunic with red neck bandana, suspender straps, brass buttons & belt buckle
                pal = dict(
                    k=INK, d=deep, m=mid, c=main, h=hi,
                    r="9e282d", R="ef4832", o="ff9b6a",
                    l=BROWN, L="c9783e", g="ffd966", w=WHITE,
                )
                if face == "down":
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "..kkkRooooRkkk..",
                        ".kchkrRRRRrkcmk.",
                        ".khcdkrrrrkdcmk.",
                        ".kgccdkRRkdccgk.",
                        ".kdccchmmhcccdk.",
                        ".kdgycchmccygdk.",
                        ".kddcccmmcccddk.",
                        ".kLLLLLLLLLLLLk.",
                        ".kllllggggllllk.",
                        ".kddddmmmmddddk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], {**pal, "y": "ffe484"})
                elif face == "right":
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "...kkRooooRkk...",
                        "..kchkrRRRRrkmk.",
                        "..khcckrrrrkRRk.",
                        "..khccchmmhcdrk.",
                        "..kdgycchmccddk.",
                        "..kddcccmmccddk.",
                        "..kddcccmmccddk.",
                        "..kLLLLLLLLLLLk.",
                        "..kllllllgglllk.",
                        "..kddddmmmddddk.",
                        "...kdddk.kdddk..",
                        "....kkk...kkk...",
                        "................",
                    ], {**pal, "y": "ffe484"})
                else:
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "..kkkrrrrrrkkk..",
                        ".kcmkRRRRRRkcmk.",
                        ".kcmdkkkkkkdcmk.",
                        ".kdmccchhhccmdk.",
                        ".kdmcccmmmccmdk.",
                        ".kddcccmmmccddk.",
                        ".kddmmmmmmmmddk.",
                        ".kLLLLLLLLLLLLk.",
                        ".kllllllllllllk.",
                        ".kddddmmmmddddk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)
            elif key == "diamond_armor":
                pal = dict(k=INK, d=deep, m=mid, c=main, h=hi, w="ffffff", g="ffd966", s="56698f")
                if face == "down":
                    stamp([
                        "................",
                        "...kkkkkkkkkk...",
                        ".kkhhccccccmmkk.",
                        "khhcchwwwwhccmmk",
                        "khccchwccwhccmdk",
                        ".kdmccwccwccmdk.",
                        ".kdmcchwwhccmdk.",
                        ".kddmmccccmmddk.",
                        ".kddmmmhhmmmddk.",
                        ".khhhhhhhhhhhhk.",
                        ".kssssggggssssk.",
                        ".kdhcckddkccmdk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)
                elif face == "right":
                    stamp([
                        "................",
                        "...kkkkkkkkk....",
                        "..khhcccccmmkk..",
                        ".khhcchwwhccmmk.",
                        ".khcccwccwccmdk.",
                        "..kdmcchwhccmdk.",
                        "..kddmccccmmddk.",
                        "..kddmmhhmmmddk.",
                        "..kddmmmmmmmddk.",
                        "..khhhhhhhhhhhk.",
                        "..kssssssggsssk.",
                        "..kdhcckkccmdk..",
                        "...kdddk.kdddk..",
                        "....kkk...kkk...",
                        "................",
                    ], pal)
                else:
                    stamp([
                        "................",
                        "...kkkkkkkkkk...",
                        ".kkhhccccccmmkk.",
                        "khhccchhhhccmmmk",
                        "khccccmmmmcccmdk",
                        ".kdmccmmmmccmdk.",
                        ".kdmccmmmmccmdk.",
                        ".kddmmccccmmddk.",
                        ".kddmmmmmmmmddk.",
                        ".khhhhhhhhhhhhk.",
                        ".kssssssssssssk.",
                        ".kdhcckddkccmdk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)
            elif key == "winter_coat":
                pal = dict(k=INK, d=deep, m=mid, c=main, h=hi, w=WHITE, f="d7cab8", t="c97e3c")
                if face == "down":
                    stamp([
                        "................",
                        "...kkkkkkkkkk...",
                        ".kkwwwwwwwwwwkk.",
                        ".kwwfwwwwwwfwwk.",
                        ".kfwccchhcccfwk.",
                        ".kdccctkktccmdk.",
                        ".kdcccchhcccmdk.",
                        ".kdmcctkktcmddk.",
                        ".kddmmccccmmddk.",
                        ".kddmmmhhmmmddk.",
                        ".kwwwwwwwwwwwwk.",
                        ".kffffffffffffk.",
                        "..kdddk..kdddk..",
                        "...kkk....kkk...",
                        "................",
                    ], pal)
                elif face == "right":
                    stamp([
                        "................",
                        "...kkkkkkkkk....",
                        "..kwwwwwwwwwkk..",
                        "..kwfwwwwwwfwwk.",
                        "..kfwccchhccfwk.",
                        "..kdcccchccttk..",
                        "..kdmccchcccmdk.",
                        "..kddmccccccttk.",
                        "..kddmmcccmmddk.",
                        "..kddmmmmmmmddk.",
                        "..kwwwwwwwwwwwk.",
                        "..kfffffffffffk.",
                        "...kdddk.kdddk..",
                        "....kkk...kkk...",
                        "................",
                    ], pal)
                else:
                    stamp([
                        "................",
                        "...kkkkkkkkkk...",
                        ".kkwwwwwwwwwwkk.",
                        ".kwwwwfwwfwwwwk.",
                        ".kfwccchhcccfwk.",
                        ".kdmccchhcccmdk.",
                        ".kdmcccmmcccmdk.",
                        ".kddmmccccmmddk.",
                        ".kddmmmmmmmmddk.",
                        ".kddmmmmmmmmddk.",
                        ".kwwwwwwwwwwwwk.",
                        ".kffffffffffffk.",
                        "..kdddk..kdddk..",
                        "...kkk....kkk...",
                        "................",
                    ], pal)
            elif key == "leather_vest":
                pal = dict(k=INK, d=deep, m=mid, c=main, h=hi, w=WHITE, s="57282d", g=WHEAT, l=BROWN)
                if face == "down":
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "..kkhwwkkwwhkk..",
                        ".khcckwwwwkcmmk.",
                        ".khscckwwkccmmk.",
                        ".kccscckkcccmdk.",
                        ".kdccsgcccmmdk..",
                        ".kdcccgsccmmddk.",
                        ".kddcccssccmddk.",
                        ".kggggllllggggk.",
                        ".kllllggggllllk.",
                        ".kddddkwwkddddk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)
                elif face == "right":
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "...khccccccmk...",
                        "..khccssccwwmk..",
                        "..khcccssccwmk..",
                        "..kdccccggccdk..",
                        "..kdmccccsscdk..",
                        "..kddmccccssdk..",
                        "..kddmmccccddk..",
                        "..klllggggllllk.",
                        "..kllllllgglllk.",
                        "..kddddmmddddk..",
                        "...kdddk.kdddk..",
                        "....kkk...kkk...",
                        "................",
                    ], pal)
                else:
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "..kkhccccccmkk..",
                        ".khccchhhhccmmk.",
                        ".khcssccccccmmdk",
                        ".kdmcsscccccmdk.",
                        ".kdmccssccccmdk.",
                        ".kddmccssccmddk.",
                        ".kddmmmmssmmddk.",
                        ".kggggllllggggk.",
                        ".kllllllllllllk.",
                        ".kddddmmmmddddk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)
            else:
                # linen_tunic
                pal = dict(k=INK, d=deep, m=mid, c=main, h=hi, w=WHITE, l=BROWN, L="d98a4a", g="ffd966")
                if face == "down":
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "..kkhhwkkwhhkk..",
                        ".khcchwkkwhccmk.",
                        ".khccchwwhcccmk.",
                        ".kdcccchhccccdk.",
                        ".kdccccmmccccdk.",
                        ".kdmcccmmcccmdk.",
                        ".kddmmmddmmmddk.",
                        ".kLLLLLLLLLLLLk.",
                        ".kllllggggllllk.",
                        ".kdcccmddmcccdk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)
                elif face == "right":
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "...khhccccmkk...",
                        "..khccchhccwhk..",
                        "..khcccmmccwmk..",
                        "..kdcccmmcccdk..",
                        "..kdmccmmccmdk..",
                        "..kddmmmmmmddk..",
                        "..kddmmmmmmddk..",
                        "..kLLLLLLLLLLLk.",
                        "..kllllllgglllk.",
                        "..kdcccmddmcdkk.",
                        "...kdddk.kdddk..",
                        "....kkk...kkk...",
                        "................",
                    ], pal)
                else:
                    stamp([
                        "................",
                        "....kkkkkkkk....",
                        "..kkhhccccmmkk..",
                        ".khccchhhhcccmk.",
                        ".khccccmmccccmk.",
                        ".kdccccmmccccdk.",
                        ".kdmcccmmcccmdk.",
                        ".kddmmmmmmmmddk.",
                        ".kddmmmmmmmmddk.",
                        ".kLLLLLLLLLLLLk.",
                        ".kllllllllllllk.",
                        ".kdcccmddmcccdk.",
                        ".kddddk..kddddk.",
                        "..kkkk....kkkk..",
                        "................",
                    ], pal)

        cuff = hi if key == "diamond_armor" else WHITE
        new("sleeve_" + key, 7, 8)
        stamp([
            ".kkkk..",
            "khhcck.",
            "khccmmk",
            "kcmmddk",
            "kmmdddk",
            ".kwwwk.",
            ".kwwwk.",
            "..kkk..",
        ], dict(k=INK, h=hi, c=main, m=mid, d=deep, w=cuff))

    for name, hi_c, col, sh_c, pad in [
        ("plain", "5a729c", "415476", "2a354d", "5a729c"),
        ("work_pants", "5c5e78", "414255", "282938", "8c623e"),
        ("ranger_leggings", "559462", "386943", "22422b", "9e6b3b"),
    ]:
        new("leg_" + name, 6, 8)
        stamp([
            "khccdk",
            "khccdk",
            "kppcdk",
            "kppddk",
            "kccddk",
            "kcdddk",
            "kddddk",
            ".kkkk.",
        ], dict(k=INK, h=hi_c, c=col, d=sh_c, p=pad))

    for name, main, trim, sole in [
        ("plain", "874231", "e08343", "4a2322"),
        ("straw_sandals", "bd7838", "ffe18c", "754726"),
        ("iron_boots", "73829e", "e3f8ff", "3f485e"),
    ]:
        for face in DIRECTIONS:
            new(f"boot_{name}_{face}", 9, 6)
            if face == "right":
                stamp([
                    ".kkkkk...",
                    "kttttmk..",
                    "kmmmmmmkk",
                    "kmmttmmmk",
                    "ksssssssk",
                    ".kkkkkkk.",
                ], dict(k=INK, m=main, t=trim, s=sole))
            else:
                stamp([
                    ".kkkkk...",
                    "kttttmk..",
                    "kmmmmmk..",
                    "kmtmmmk..",
                    "ksssssk..",
                    ".kkkkk...",
                ], dict(k=INK, m=main, t=trim, s=sole))

    for name, hi_c, base, shade_c, edge, top, clasp in [
        ("traveler_cloak", "53a36c", "397952", "25523a", "1b3b2c", "c8db6b", "ffd86b"),
        ("fur_mantle", "ab6a58", "875043", "613731", "452526", "ffe4b8", "ffd86b"),
    ]:
        new("mantle_" + name, 20, 20)
        stamp([
            "....kkkkkkkkkkkk....",
            "...kttttttttttttk...",
            "...kttggtggtggttk...",
            "...kkttttttttttkk...",
            "..khhbbbbbbbbbbssk..",
            "..khbbbbbbbbbbbbssk.",
            "..khbbbsbbbbbsbbssk.",
            ".khbbbbsbbbbbsbbbssk",
            ".khbbbbsbbbbbsbbbssk",
            ".khbbbsbbbbbbbsbbssk",
            ".khbbbsbbbbbbbsbbssk",
            "khbbbbsbbbbbbbsbbbsk",
            "khbbbbsbbbsbbbsbbbsk",
            "khbbbsbbbbsbbbbsbbsk",
            "khbbbsbbbbsbbbbsbbsk",
            "khebbsbbbbsbbbbsbesk",
            "kheeesbbbesebbbseesk",
            ".kkkkkbbbekebbbkkkk.",
            ".....kkkkk.kkkkk....",
            "....................",
        ], dict(k=INK, h=hi_c, b=base, s=shade_c, e=edge, t=top, g=clasp))


def hats():
    for face in DIRECTIONS:
        # 1. Straw Hat: woven texture, curved sunny brim, red ribbon + daisy blossom
        new("straw_hat_" + face, 28, 15)
        oval(14, 10, 13, 4, INK)
        oval(14, 10, 12, 3, "b57234")
        oval(14, 9, 12, 3, "f0b956")
        oval(14, 9, 10, 2, WHEAT)
        oval(14, 6, 8, 5, INK)
        oval(14, 6, 7, 4, "d98b32")
        oval(13, 5, 6, 3, "f5bd51")
        oval(12, 4, 4, 2, "ffe68a")
        # Woven straw checker accents
        for x in range(8, 20, 2):
            box(x, 5 + (x % 4 == 0), 1, 1, "c4792b")
        for x in range(3, 25, 3):
            box(x, 10, 2, 1, "d4873b")
            box(x + 1, 9, 1, 1, "ffe896")
        # Crimson ribbon band
        box(7, 7, 15, 3, INK)
        box(8, 7, 13, 2, "a62c2e")
        box(8, 7, 11, 1, "f24b38")
        if face != "up":
            fx = 19 if face == "right" else 18
            box(fx - 1, 6, 4, 4, INK)
            box(fx, 6, 2, 4, WHITE)
            box(fx - 1, 7, 4, 2, WHITE)
            box(fx, 7, 2, 2, "ff9e3b")
        else:
            # Ribbon tails at the back
            box(13, 9, 2, 4, "a62c2e")
            box(15, 9, 2, 3, "f24b38")

        # 2. Wool Beanie: ribbed knit dome, fluffy pom-pom & thick fleece cuff
        new("wool_beanie_" + face, 28, 15)
        oval(14, 2, 3, 2, INK)
        oval(14, 2, 2, 1, "f0d0a8")
        box(13, 1, 2, 1, WHITE)
        oval(14, 7, 9, 6, INK)
        oval(14, 7, 8, 5, "9e2336")
        oval(13, 6, 7, 4, "d93b3e")
        oval(12, 5, 5, 3, "ff665e")
        for x in range(8, 21, 2):
            box(x, 4, 1, 5, "851d30" if x % 4 == 0 else "f0524d")
        box(4, 9, 20, 5, INK)
        box(5, 10, 18, 3, "f2cfa0")
        box(5, 10, 16, 1, WHITE)
        for x in range(6, 22, 3):
            box(x, 11, 1, 2, "cfa576")

        # 3. Miner Helmet: riveted brass dome, leather strap & glowing headlamp
        new("miner_helmet_" + face, 28, 15)
        oval(14, 8, 9, 7, INK)
        oval(14, 8, 8, 6, "c96418")
        oval(13, 7, 7, 5, "f59f22")
        oval(12, 5, 5, 3, "ffd24d")
        box(10, 4, 4, 1, "fff099")
        box(4, 10, 20, 4, INK)
        box(5, 11, 18, 2, "e6861c")
        box(6, 11, 15, 1, "ffc43d")
        box(6, 8, 16, 2, "59303d")
        for rx in (8, 19):
            box(rx, 6, 1, 1, "ffe68a")
        if face != "up":
            lx = 20 if face == "right" else 14
            oval(lx, 8, 4, 4, INK)
            oval(lx, 8, 3, 3, "9e7b60")
            oval(lx, 8, 2, 2, "fff59e")
            box(lx - 1, 7, 2, 2, "ffffff")
        else:
            box(12, 8, 4, 2, "b8864b")

        # 4. Gold Crown: 5-spire royal filigree crown with ruby & cyan gems
        new("gold_crown_" + face, 28, 15)
        poly(INK, 5, 4, 9, 8, 11, 3, 14, 8, 14, 1, 17, 8, 20, 3, 23, 4, 21, 13, 7, 13)
        poly(INK, 5, 4, 10, 7, 14, 1, 18, 7, 23, 4, 21, 13, 7, 13)
        poly("cc741f", 6, 6, 10, 9, 14, 3, 18, 9, 22, 6, 20, 12, 8, 12)
        line("ffd84d", 7, 6, 10, 9, 14, 3, 18, 9, 21, 6, width=2)
        box(8, 10, 12, 2, "f2a429")
        box(8, 11, 12, 1, "fff28a")
        for px_x, py_y in ((6, 4), (14, 1), (22, 4)):
            box(px_x, py_y, 1, 1, "fff7bd")
        if face != "up":
            gx = 18 if face == "right" else 14
            box(gx - 2, 7, 4, 4, INK)
            box(gx - 1, 8, 2, 2, "29d9eb")
            box(gx - 1, 8, 1, 1, "ffffff")
            if face == "down":
                box(9, 9, 2, 2, "e03846")
                box(17, 9, 2, 2, "e03846")


def tools():
    # Long tools share an upright rest pose and a grip at (12, 21).
    for prefix, metal, lit, deep in [
        ("stone", "99949e", "ebe2d8", "5e576b"),
        ("copper", "cc6530", "ffb066", "873432"),
        ("iron", "88b0c7", "e8fcff", "455073"),
        ("gold", "ffb024", "fff98f", "ab5324"),
        ("diamond", "32deda", "d6fffd", "246e99"),
    ]:
        for kind in ["axe", "pickaxe", "hoe", "sword"]:
            key = prefix + "_" + kind
            new("tool_" + key, 24, 28)
            box(10, 5, 4, 22, INK)
            box(11, 5, 2, 21, "b55b28")
            box(11, 7, 1, 14, "efa954")
            # Leather grip wrap
            box(11, 19, 2, 4, BROWN)
            box(11, 20, 2, 1, "9e4a3b")
            box(11, 22, 2, 1, "9e4a3b")
            if kind == "axe":
                poly(INK, 7, 4, 13, 4, 20, 2, 22, 7, 20, 13, 12, 9, 7, 9)
                poly(deep, 8, 5, 14, 5, 20, 3, 20, 11, 13, 8, 8, 8)
                poly(metal, 8, 5, 14, 5, 19, 4, 19, 10, 13, 7, 8, 7)
                line(lit, 19, 4, 20, 7, 19, 11, width=2)
                box(8, 6, 3, 2, deep)
                box(10, 5, 3, 1, lit)
            elif kind == "pickaxe":
                poly(INK, 1, 11, 5, 5, 11, 3, 17, 4, 21, 6, 23, 12, 17, 8, 8, 8)
                poly(deep, 3, 9, 7, 5, 13, 4, 19, 6, 21, 9, 17, 7, 8, 7)
                line(metal, 4, 8, 8, 5, 15, 5, 20, 8, width=2)
                line(lit, 4, 8, 8, 5, 14, 4, 19, 6)
                box(10, 4, 4, 5, metal)
                box(10, 4, 3, 1, lit)
            elif kind == "hoe":
                box(8, 4, 13, 5, INK)
                box(17, 5, 5, 7, INK)
                box(9, 5, 11, 3, metal)
                box(18, 6, 3, 5, deep)
                box(18, 9, 3, 2, lit)
                line(lit, 10, 5, 20, 5, 20, 10)
            else:
                poly(INK, 9, 5, 12, 0, 15, 5, 15, 18, 9, 18)
                poly(metal, 10, 6, 12, 2, 14, 6, 14, 17, 10, 17)
                box(10, 5, 2, 12, lit)
                box(13, 6, 1, 11, deep)
                box(12, 6, 1, 9, deep)
                box(6, 16, 13, 4, INK)
                box(7, 17, 11, 2, WHEAT)
                box(11, 17, 2, 2, lit)
                box(10, 24, 4, 3, INK)
                box(11, 24, 2, 2, WHEAT)
        if prefix == "iron":
            continue
        key = "watering_can" if prefix == "stone" else prefix + "_watering_can"
        new("tool_" + key, 26, 18)
        if prefix == "stone":
            metal, lit, deep = "448dd3", "b5ebfc", "33568c"
        oval(5, 10, 5, 5, INK)
        oval(5, 10, 4, 4, metal)
        oval(5, 10, 3, 3, "00000000")
        poly(INK, 14, 10, 22, 4, 25, 7, 18, 15, 13, 16)
        line(metal, 16, 13, 23, 6, width=2)
        line(lit, 16, 11, 22, 6)
        line(INK, 20, 3, 25, 8, width=3)
        line(lit, 20, 3, 25, 8)
        box(5, 5, 13, 12, INK)
        box(6, 7, 11, 9, deep)
        box(7, 7, 8, 8, metal)
        box(7, 8, 2, 6, lit)
        box(5, 5, 13, 2, lit)
        box(9, 3, 6, 2, INK)
        box(10, 4, 4, 1, deep)

    new("tool_wood_spear", 24, 32)
    box(10, 5, 4, 27, INK)
    box(11, 5, 2, 26, "cf7736")
    box(11, 8, 1, 18, "f0aa59")
    poly(INK, 8, 8, 12, 0, 16, 8, 12, 11)
    poly("d8c5a3", 9, 8, 12, 2, 15, 8, 12, 9)
    line("fff8e8", 10, 7, 12, 2)
    box(9, 10, 6, 2, "da332e")
    box(9, 10, 3, 1, "ff786e")

    new("tool_torch", 24, 28)
    box(10, 7, 4, 20, INK)
    box(11, 10, 2, 16, "bb6d37")
    box(11, 12, 1, 12, "e39652")
    box(8, 7, 8, 8, INK)
    for y_c, col_t in [(8, "ffb84d"), (10, "d48b35"), (12, "9e5c24")]:
        box(9, y_c, 6, 2, col_t)

    for key, col, hi_b in [("wood_bow", "de9248", "ffc978"), ("iron_bow", "9fd3e6", "e8fcff")]:
        new("tool_" + key, 16, 30)
        line(INK, 2, 1, 8, 4, 13, 11, 13, 19, 8, 26, 2, 29, width=4)
        line(col, 2, 1, 8, 4, 13, 11, 13, 19, 8, 26, 2, 29, width=2)
        line(hi_b, 7, 4, 12, 11, 12, 18)
        box(12, 12, 3, 6, BROWN)
        box(12, 14, 2, 2, WHEAT)
        box(2, 1, 1, 28, "fff4d3")

    new("tool_fishing_rod", 24, 32)
    line(INK, 10, 31, 11, 15, 14, 5, 18, 0, width=3)
    line("f9b554", 10, 30, 11, 15, 14, 5, 18, 0)
    for x, y in [(10, 24), (11, 16), (13, 8), (16, 3)]:
        box(x - 1, y, 3, 1, "b4412d")
    oval(13, 25, 3, 3, INK)
    oval(13, 25, 2, 2, "97afbb")
    box(13, 25, 1, 1, "ffffff")

    new("icon_fishing_rod", 24, 24)
    line(INK, 3, 21, 13, 7, 20, 4, width=4)
    line("ffc56e", 3, 21, 13, 7, 20, 4, width=2)
    oval(9, 16, 3, 3, INK)
    oval(9, 16, 2, 2, "9accd4")
    line(WHITE, 20, 4, 19, 13)
    oval(19, 15, 2, 3, INK)
    box(18, 13, 3, 3, "ff4a33")
    box(18, 16, 3, 2, WHITE)

    new("icon_stream_fish", 24, 24)
    poly(INK, 2, 8, 8, 11, 13, 6, 19, 8, 23, 12, 19, 17, 12, 18, 8, 15, 2, 18)
    poly("3c859c", 3, 10, 9, 12, 13, 8, 18, 9, 21, 12, 18, 16, 12, 17, 8, 14, 3, 16)
    line("93d5cd", 9, 13, 12, 10, 17, 10, width=2)
    line(WHITE, 10, 15, 15, 16, 20, 14)
    box(17, 11, 2, 2, INK)
    box(16, 10, 1, 1, "ffffff")
    box(12, 13, 2, 3, "dc723f")
    box(12, 6, 4, 2, "ea8b42")

    new("foot_shadow", 26, 10)
    shadow(12, 5, 11)


if __name__ == "__main__":
    faces()
    hair()
    torsos()
    hats()
    tools()
    write_atlas("farmer", 512)
