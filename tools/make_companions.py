#!/usr/bin/env python3
"""Companion sprites (D2c; docs/ITEM_WEB.md section 6).

Small pixel sprites from text grids, outlined like the other sprites and
baked at 4x into assets/sprites/pal_<name>.png. Sheets with two frames sit
side by side (spinning rotors, a wagging tail). The courier is a plain
grey quadcopter with a taped brown box: no logo, no brand.

    python3 tools/make_companions.py
"""

import os

from PIL import Image

SCALE = 4
OUTDIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
OUTLINE = (20, 16, 28, 255)

PAL = {
    "k": (38, 34, 48),  # dark parts
    "m": (200, 210, 225),  # rotor blur
    "b": (92, 116, 150),  # steel
    "B": (140, 170, 205),  # steel, lit
    "e": (255, 208, 82),  # lens
    "y": (226, 160, 52),  # fetch yellow
    "Y": (250, 206, 98),  # fetch yellow, lit
    "w": (236, 232, 255),  # ghost / medic white
    "s": (176, 168, 214),  # ghost shade
    "g": (88, 210, 128),  # medic green
    "c": (150, 120, 84),  # cardboard
    "C": (186, 150, 104),  # cardboard, lit
    "t": (226, 208, 150),  # tape
    "r": (150, 150, 162),  # courier grey
    "R": (196, 198, 210),  # courier grey, lit
    "p": (198, 128, 70),  # pup fur
    "P": (232, 170, 104),  # pup fur, lit
    "n": (30, 24, 30),  # nose, eyes
    "q": (110, 200, 240),  # pup collar
    "d": (128, 76, 46),  # pup ears
}

ROTOR_A = [
    ".mmmm......mmmm.",
    "......k..k......",
]
ROTOR_B = [
    "..mm........mm..",
    ".m..m..k..k.m..m",
]

GUN_BODY = [
    ".....kkkkkk.....",
    "....kbbbbbbk....",
    "...kbBBBBBBbk...",
    "...kbBkeekBbk...",
    "...kbBkeekBbk...",
    "...kbbbbbbbbk...",
    "....kkbbbbkk....",
    "......kkkk......",
]

FETCH_BODY = [
    ".....kkkkkk.....",
    "....kyyyyyyk....",
    "...kyYYYYYYyk...",
    "...kyYkeekYyk...",
    "...kyyyyyyyyk...",
    "....kkyyyykk....",
    "......k..k......",
    ".....k....k.....",
    ".....k....k.....",
]

GHOST_A = [
    "...wwwwww...",
    "..wwwwwwwws.",
    ".wwwwwwwwwss",
    ".wwnnwwnnwss",
    "wwwnnwwnnwws",
    "wwwwwwwwwwss",
    "wwwwwnnwwwss",
    "wwwwwwwwwwss",
    "wwwwwwwwwwss",
    "wwwwwwwwwwws",
    "ww.www.wwws.",
    "w...w...ws..",
]
GHOST_B = GHOST_A[:-2] + [
    "wwww.www.wws",
    ".ww...w...s.",
]

MEDIC = [
    "....kkkk....",
    "..kkwwwwkk..",
    ".kwwwwwwwwk.",
    ".kwwwggwwwk.",
    "kwwwwggwwwwk",
    "kwwggggggwwk",
    "kwwggggggwwk",
    "kwwwwggwwwwk",
    ".kwwwggwwwk.",
    ".kswwwwwwsk.",
    "..kksssskk..",
    "....kkkk....",
]

PUP_A = [
    "........ppppp..",
    ".......pPPPPPp.",
    "pp....dpPnPPnPp",
    ".pp...dpPPPPPnn",
    "..p...ddPPPPPp.",
    "..pPPPPpPPPPp..",
    "..pPPPPPqqqqp..",
    "..pPPPPPPPPPp..",
    "..pppppppppp...",
    "..pp.pp..pp.pp.",
    "..kk.kk..kk.kk.",
]
PUP_B = [
    "........ppppp..",
    ".......pPPPPPp.",
    "......dpPnPPnPp",
    "p.....dpPPPPPnn",
    "pp....ddPPPPPp.",
    ".ppPPPPpPPPPp..",
    "..pPPPPPqqqqp..",
    "..pPPPPPPPPPp..",
    "..pppppppppp...",
    "...pp.pp..pp.pp",
    "...kk.kk..kk.kk",
]

COURIER_TOP_A = [
    "mmmm..........mmmm",
    "..k............k..",
    "...k..........k...",
]
COURIER_TOP_B = [
    ".mm............mm.",
    "m.km..........mk.m",
    "...k..........k...",
]
COURIER_BODY = [
    "....kkkkkkkkkk....",
    "....kRRRRRRRRk....",
    "....krrrrrrrrk....",
    ".....kkkkkkkk.....",
    "......k....k......",
]
BOX = [
    "....kkkkkkkkkk....",
    "....kCCCCtCCCk....",
    "....kcccctccck....",
    "....kttttttttk....",
    "....kcccctccck....",
    "....kcccctccck....",
    "....kkkkkkkkkk....",
]

PARCEL = [
    "kkkkkkkkkk",
    "kCCCCtCCCk",
    "kcccctccck",
    "kttttttttk",
    "kcccctccck",
    "kcccctccck",
    "kkkkkkkkkk",
]


def frame(rows, width):
    img = Image.new("RGBA", (width, len(rows)), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        assert len(row) == width, (row, width)
        for x, ch in enumerate(row):
            if ch in PAL:
                px[x, y] = PAL[ch] + (255,)
    return outline(img)


def outline(img):
    w, h = img.size
    big = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    big.paste(img, (1, 1))
    px = big.load()
    add = []
    for y in range(h + 2):
        for x in range(w + 2):
            if px[x, y][3] >= 200:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w + 2 and 0 <= ny < h + 2 and px[nx, ny][3] >= 200:
                    if px[nx, ny][:3] != PAL["m"]:
                        add.append((x, y))
                        break
    for x, y in add:
        px[x, y] = OUTLINE
    return big


def sheet(name, frames):
    w = max(f.width for f in frames)
    h = max(f.height for f in frames)
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w + (w - f.width) // 2, h - f.height))
    out = out.resize((out.width * SCALE, out.height * SCALE), Image.NEAREST)
    out.save(os.path.join(OUTDIR, "pal_%s.png" % name))
    return out


def main():
    sheet("gun_drone", [frame(ROTOR_A + GUN_BODY, 16), frame(ROTOR_B + GUN_BODY, 16)])
    sheet("fetch_drone", [frame(ROTOR_A + FETCH_BODY, 16), frame(ROTOR_B + FETCH_BODY, 16)])
    sheet("ghost", [frame(GHOST_A, 12)])
    sheet("medic", [frame(MEDIC, 12)])
    sheet("guard_pup", [frame(PUP_A, 15), frame(PUP_B, 15)])
    # The courier: frame 0 carries the box, frame 1 has dropped it.
    sheet(
        "courier",
        [
            frame(COURIER_TOP_A + COURIER_BODY + BOX, 18),
            frame(COURIER_TOP_B + COURIER_BODY + ["." * 18] * len(BOX), 18),
        ],
    )
    sheet("parcel", [frame(PARCEL, 10)])
    print("wrote the companion sprites")


if __name__ == "__main__":
    main()
