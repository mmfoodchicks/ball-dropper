"""Bake 8 poses per strip using the same pixel grid as the heroes."""

from pathlib import Path
from PIL import Image
from pixel_art import Cell, WAVE

OUT = Path(__file__).resolve().parents[1] / "assets/sprites"
TEAL = "183342 1b6066 219596 48dbbc acffea ff9556"


def dog(p, f):
    # Hold the spine level. Paws fan out on launch and meet under the belly.
    wag = [0, -2, 0, 2, 1, -1, -3, -2][f]
    p.line(-6, 2, -10, wag, "t", 3)
    p.stamp(-12, wag - 3, "iw. iii .Fo")
    spread = [0, 0, 3, 3, 1, -2, -3, -1][f]
    foot = [8, 8, 7, 7, 8, 7, 7, 8][f]
    for x, side in [(-7, -1), (2, 1)]:
        tip = x + side * spread
        p.line(x, 3, tip, foot - 1, "t", 3)
        p.stamp(tip - 1, foot - 1, "FFF. iiiF")
    p.disc(-3, 2, 6, 4, "t")
    p.disc(-3, 1, 5, 3, "o")
    p.stamp(-1, 2, ".iii iiFF iFF.")
    # Aqua bandana, brass tag, and a big cream blaze.
    p.at(3, 0)
    p.stamp(-6, 1, "ahHHHHHHa .aaahhGo. .....oG..")
    p.stamp(
        -6,
        -9,
        """
    ...oooooo... ..oGGGiGGoo. .oGGGiiioooo
    tGGoooiioooo tooFtooiioFo toonnFiiinnF
    tooKnFiiinnF tooooFiiikkk .toFFiiwwwkk
    ..tFFikkkki. ...bFFirrF.. ....bbFRF...
    """.replace("n", "k").replace("K", "w"),
    )
    ear = [0, -2, 1, 2, 1, -1, -3, -4][f]
    p.line(-5, -7, -7 + min(0, ear), -3 + ear, "B", 4)
    p.line(-5, -8, -7 + min(0, ear), -4 + ear, "t", 2)
    p.line(3, -8, 6, -6 + ear // 2, "B", 2)
    p.dot(4, -8, "o")

    # A short, wide contact pose and a lighter compression on the way out.
    if f in (1, 2, 7):
        height = {1: 0.68, 2: 0.86, 7: 0.91}[f]
        width = 1.16 if f == 1 else 1.06
        pose = {}
        for x in range(-15, 16):
            for y in range(-15, 10):
                src = (round((x + 2) / width) - 2, round(8 + (y - 8) / height))
                if src in p.data:
                    pose[x, y] = p.data[src]
        p.data = pose
        if f == 1:
            p.at(0, 0)
            p.stamp(-1, 0, "kkk....kk")


def drone(p, f, kind):
    bob = WAVE[f % 8] // 2
    p.at(0, bob)
    for s in [-1, 1]:
        x = 8 * s
        for y in ([-6, -2] if kind == "courier" else [-5]):
            p.line(s * 3, 0, x, y + 1, "m", 2)
            p.stamp(x - 2, y, ".HHH. haaad .ddd.")
            length = [5, 3, 1, 4][f % 4]
            slant = [0, 1, 1, -1][f % 4] * s
            p.line(x - length, y - 1 - slant, x + length, y - 1 + slant, "S")
            p.dot(x, y - 1, "L")
    p.stamp(
        -6,
        -3,
        """
    ...HHLLLLH... .HHHhhHHhhhH. hhaadddddaahh
    ahadkHLLLkdha .aadkHwwwkda. ..daahHHhaad. ...ddddddd...
    """,
    )
    if kind == "gun_drone":
        p.stamp(-3, 3, "mSSMMmmmm mmvvooMMm .vv..vvv.")
    if kind == "fetch_drone":
        gap = 4 + WAVE[f] // 2
        for s in [-1, 1]:
            p.line(2 * s, 3, gap * s, 6, "o", 2)
            p.line(gap * s, 6, (gap - 1) * s, 8, "G", 2)
    if kind == "medic":
        p.disc(0, 0, 4, 4, "q")
        c = "w" if f < 5 else "L"
        p.box(-1, -3, 3, 7, c)
        p.box(-3, -1, 7, 3, c)
        p.dot(0, 5 + f % 3, "H")
    if kind == "courier" and f < 8:
        p.at(WAVE[f] // 2, 7 + bob)
        parcel(p)


def parcel(p):
    p.stamp(
        -5,
        -4,
        """..ooooooo.. .oGGGiiGGo. oooooiioooo
    ttttFFttttB toooFFoootB tooooooootB tooooooootB tttttttttBB BBBBBBBBBBB""",
    )


def pose(kind, f):
    p = Cell(TEAL, 32)
    if kind == "guard_pup":
        dog(p, f)
    elif kind == "parcel":
        parcel(p)
    elif kind == "ghost":
        p.at(0, WAVE[f] // 2)
        p.disc(0, -1, 6, 6, "H")
        for x in range(-6, 7):
            end = 4 + WAVE[(x + f) % 8]
            p.line(x, 0, x, end, "H")
            p.dot(x, end, "h")
        p.stamp(-5, -6, "..LLwwwL .LL..... .L......")
        p.stamp(-3, -2, "kk....kk kk....kk ..kkkk.. ...rr...")
        p.dot(-9, WAVE[f] + 1, "L")
    elif kind == "plinko":
        p.disc(0, 0, 7, 7, "t")
        p.disc(0, -1, 6, 6, "G")
        p.stamp(-7, -5, "..hhhhhhhhhh.. .aLLHaahHLLHa. ahwHHhaHwHHhha .aaaa..aaaaaa.")
        p.stamp(-3, 0, "kk....kk kk....kk ..kkkk.. ..krrk.. ...RR...")
        if f == 6:
            p.box(-3, 0, 2, 1, "G")
            p.box(3, 0, 2, 1, "G")
        p.spark(-5 + f, -5, "w", 1)
    else:
        drone(p, f, kind)
    return p.finish()


if __name__ == "__main__":
    for kind in (
        "guard_pup",
        "gun_drone",
        "fetch_drone",
        "ghost",
        "medic",
        "courier",
        "plinko",
        "parcel",
    ):
        count = 16 if kind == "courier" else (1 if kind == "parcel" else 8)
        sheet = Image.new("RGBA", (32 * count, 32))
        for f in range(count):
            sheet.paste(pose(kind, f), (32 * f, 0))
        sheet.save(OUT / ("pal_" + kind + ".png"))
