"""Biome casts. Stamp the solid mass last so limbs can tuck behind it."""

import math
from pixel_art import Cell, WAVE

# Each palette runs from occlusion to rim light, plus a bright eye and an accent.
CREATURES = {
    "scrapper": (
        "4b2830 953e27 d56030 f59449 ffea8d 87d2dd",
        """
        ...oHoo......
        ..oHHHhhooo..
        .ohhaaahHHHh.
        .haMmmooooooa
        .aMmkkdkLLLkd
        .mMmkkkdGGGkd
        .aMMammdddmma
        ..aooHhooooa.
        ...dMMvvvMv..
        """,
    ),
    "sparker": (
        "4f2730 a54f27 ef902f ffce52 fffeb4 74d8ff",
        """
        ..GHHG..
        .HHhhaa.
        hhaoGooh
        hamdkkkd
        amdkLLLk
        .ahohhaa
        ..aMMma.
        ...dhd..
        """,
    ),
    "sentry": (
        "363144 604044 ae644a d29464 ffffad fd6937",
        """
        ...SSSSM.....
        ..SMmmMMm....
        .HHohhhaaaa..
        HMmaaaoooohha
        hMmdkkdCCCCCd
        ammdkkCLLLLCd
        .aMmhhdCCCCda
        .MMmmvmmmmmm.
        ..hhaaoohaa..
        ..dMMmmmmmd..
        """,
    ),
    "crusher": (
        "3a2735 82383a c55537 fa9143 ffd052 ccd5dc",
        """
        ...MMmmmmm......
        ..MCSSMMmmm.....
        .MSMmmmoooooa...
        .MmmoHHHHhhhhha.
        mMmoHhhooooohha.
        mMmoohhdkkddddd.
        mvmmaddkkkLLdkLL
        .mvvaadkkkkdkdkd
        ..mMooahhhooooha
        ...oHmMMmMmMmMMa
        ...aomMmmMmMmMma
        ....ddmmmmmmmmd.
        """,
    ),
    "forgemaster": (
        "39243b 633648 9c4953 dd7660 ffb241 fff6bd",
        """
        ....ooGo.....
        ...oGLLGo....
        ..oGhhhooo...
        .omMSMmmmmmo.
        .mMSMmooGoom.
        .MmmmohhLhho.
        .vmddkkhhkkd.
        .vmdkLLkkkLL.
        .mmoaMdddddM.
        .ooaHMSMMMMS.
        ..oaahMSMSMm.
        ...daadMmMm..
        """,
    ),
    "sporeling": (
        "532743 9e394a de584c f48a59 ffd774 b4e58f",
        """
        .....HHhh.....
        ...HHLHHhhh...
        ..HHLhhhiihh..
        .hhhiiiihihha.
        hhihhiiihhhhha
        aaaaaahhaaaaaa
        .dBtttoottBBd.
        ...tCCiCCCC...
        ...oCkkCCkk...
        ...tCkkCCkk...
        ....tCCCCt....
        """,
    ),
    "mite": (
        "36313c 546234 92a83b d6da57 fff98e fb8953",
        """
        ..HHHhh..
        .HHhhaaa.
        hhaadkkkd
        haadkCLCL
        .aaddkkkd
        ..ddwiwi.
        """,
    ),
    "croaker": (
        "1d3641 23665a 4c9b52 8dd158 ffd549 ff7368",
        """
        ..hHHh....hHh..
        .hHLLLh..hLLLh.
        .hHLkkhhhhLkkh.
        .ahLLLHHHHLLLa.
        ahhhhhhahhahhha
        hhaaaahhhhhhhha
        hahhkkkkkkkkkkk
        .haaoLLLLLLLLo.
        ..aaooiiiiioo..
        ...daahhhhaa...
        """,
    ),
    "spitter": (
        "23334b 186766 42a98b 8cde9e c7f565 fd7581",
        """
        ...CHHh.....
        ..Chahhha...
        .haHHHHhhaa.
        .HHhhhhhaaaa
        .hhaakkkdkdd
        .ahadCLLkkCL
        ..ahddddaaaa
        ...aahhhhhd.
        ....ahhhhd..
        """,
    ),
    "broodmother": (
        "39233f 6b344b a44062 e16b89 ffd97e 9fd66e",
        """
        ....aahHHHhha....
        ...aHHHhLLhhhha..
        ..ahHLhhLhhLhhaa.
        .ahHhhhhhhhhhLha.
        .hhahaaaahhahaaa.
        ahhaLLaahhahaaaad
        aahhaaaadMCCMCmaa
        dahaaadMCChhhCCMd
        .daaadCahhCCCCCha
        ..dddahadkkdkkdkd
        ....dadkLLLkLkLLL
        .....dadkkkdkdkdd
        ......aaahhhhaaa.
        """,
    ),
    "wisp": (
        "27264b 45469a 6b79d6 83c5fd c1ffff 9a76f7",
        """
        ...LHh...
        ..LHHHh..
        .HHhhhhha
        Hhhaaaadd
        hhaddkkkk
        .hadkLLkL
        .ahadkkkd
        ..aahhaa.
        """,
    ),
    "blinker": (
        "352459 654191 9953ce d684f5 ffdf8c 6ce8ea",
        """
        ...Hh......
        ..HHHHhh...
        .hhahHHhhaa
        hhdaaahhhaa
        hadkkLLLkkd
        hadkLiwkLkd
        .hadkLLLkd.
        ..haddddda.
        ...aahhha..
        ....aada...
        """,
    ),
    "husk": (
        "292542 473561 6c5387 9f83b4 6ef9e6 ef6594",
        """
        ....Hhhhhhh.
        ...Hhhhaahhh
        ..hHhaadhaaa
        ..hahaaahhha
        .ahaaaddkkdk
        .aaaddkkLLkL
        .addddkkkkkd
        ..hhaaaaada.
        .ahaaahhhaa.
        .ahaadCLdaa.
        .daaddaaadd.
        """,
    ),
    "detonant": (
        "451938 87234c cb336b f5698e ffd476 f5a1ce",
        """
        ....hHHHHh....
        ..hHHChhhhaa..
        .hHChhhaaahha.
        .HhhhaadLdaah.
        hHhhadkLLLkdah
        hhhakdLiwiLkda
        ahhaddkLLLkdah
        .ahhaaddLdaah.
        .aahhaaaaaha..
        ...aahhhhaa...
        """,
    ),
    "oracle": (
        "222047 413374 5e55ab 88a4ea ffd86e 69d0ff",
        """
        .....oG......
        ....oGLo.....
        ...hHioHHh...
        ..hHHaoahha..
        .hHhadddaaha.
        .hhadkkkkkda.
        .ahdkLLiLLkd.
        ..adkkkLkkk..
        ..haadkkkda..
        .hHhGoaaaoGh.
        .hhaaGGoGGaa.
        ..aadaCCdda..
        """,
    ),
}


def piston(p, x, y, mirror):
    p.at(x, y)
    p.stamp(-2, -2, ".oHHh oHhhaa hmMMma .mvvv.")
    p.box(-2 if mirror else 1, -1, 2, 2, "S")
    p.at(0, 0)


def creature(cid, f, row):
    colors, pattern = CREATURES[cid]
    p = Cell(colors)
    lines = pattern.split()
    w = max(map(len, lines))
    h = len(lines)
    walk = row == 1
    cast = row == 2
    hit = row == 3
    fall = row == 4
    t = WAVE[f]
    stride = [-3, -2, 0, 2, 3, 1, 0, -2][f] if walk else 0
    pulse = [0, 1, 2, 3, 3, 2, 1, 0][f] if cast else 0
    strike = cast and f in (3, 4)
    big = cid in ("crusher", "forgemaster", "broodmother", "oracle")
    ghost = cid in ("wisp", "oracle", "blinker", "sparker", "spitter", "detonant")
    x = [0, -1, -2, 2, 2, 1, 0, 0][f] if cast else 0
    y = [0, 1, 2, -1, 0, 1, 1, 0][f] if cast else t // 2
    if walk and not ghost:
        y = [0, 1, 0, -1, 0, 1, 0, -1][f]
    if hit:
        x, y = [-2, -3, -2, -1, -1, 0, 0, 0][f], [-1, 0, 1, 1, 0, 0, 0, 0][f]
    if fall:
        x, y = [-1, -3, -2, 0, 0, 1, 1, 1][f], [-2, -3, -1, 1, 3, 4, 5, 6][f]
    if cid == "croaker" and walk:
        y = [0, 2, 1, -2, -5, -5, -3, 0][f]
    foot = h // 2 + (5 if big else 3)
    if fall and f >= 4:
        # The shell splits and leaves two collapsing pieces with loose motes.
        for j, line in enumerate(lines):
            for i, c in enumerate(line):
                if c == "." or (i + 2 * j) % 8 < (f - 4) * 2:
                    continue
                side = -1 if i < w // 2 else 1
                p.dot(i - w // 2 + side * (f - 3), foot - (h - j) // (f - 2), c)
        for i in range(8 - f):
            p.dot((1 - 2 * (i % 2)) * (f + i), foot - 2 * i - f, "H")
        return p.finish()

    if not ghost and cid not in ("croaker", "mite", "sentry"):
        for side in (-1, 1):
            anchor = (3 if big else 2) * side
            boot = anchor + side * stride
            by = foot - (2 if walk and side * t < 0 else 0)
            p.line(anchor + x, h // 2 - 2 + y, boot, by - 1, "d", 3)
            p.stamp(
                boot - 2, by - 2, ".ahhh ahHhaa ddddd." if big else ".aha hhaa dddd"
            )
    p.at(x, y)
    if cid == "scrapper":
        p.line(-4, -3, -6, -8 - t // 2, "M")
        p.box(-7, -9 - t // 2, 2, 2, "C")
        for s in (-1, 1):
            ex = s * (7 + pulse) + s * stride // 2
            p.line(s * 4, 0, ex, 3 - pulse, "m", 2)
            p.stamp(ex - 1, 1 - pulse, "ooh. aamM M..M")
    if cid == "sparker":
        for s in (-1, 1):
            p.line(0, 1, s * (8 + pulse), -3 + t, "C", 2)
            p.line(0, 2, s * 6, 1 - t, "M")
        p.box(-1, 4, 2, 2 + f % 2, "L")
    if cid == "sentry":
        for s in (-1, 1):
            p.line(4 * s, 1, s * 8, 6, "v", 3)
            p.box(s * 8 - 2, 6, 5, 2, "m")
        p.stamp(-7, -8, ".G. aoh mmv")
    if cid == "crusher":
        for s in (-1, 1):
            p.line(5 * s, -3, 10 * s, -6 - pulse, "o", 3)
            p.line(10 * s, -6 - pulse, 11 * s, -9 - pulse, "G", 2)
            ex = 10 * s + (stride if s < 0 else pulse)
            ey = 3 + s * t - pulse * 2
            p.line(5 * s, -1, ex, ey, "v", 4)
            piston(p, x + ex, y + ey, s > 0)
            p.at(x, y)
    if cid == "forgemaster":
        p.box(-6, 1, 12, 8, "a")
        p.stamp(-6, 3, "ShhGoaLLaoGhhS .ahhGoaaoGhha. ..ahahGGhaha..")
        p.stamp(-11, -1 + t // 2, ".oHHh. ohSSMh ahMmma .aahh. ..dda.")
        p.line(6, 5, 8 + pulse, -6 - pulse, "t", 2)
        p.stamp(5 + pulse, -9 - pulse, "oGHHHM oMMMMm ahGaam .aaaa.")
    if cid == "sporeling":
        p.stamp(-6, 2 + t // 2, ".aC ChC aC.")
        if f > 4:
            p.dot(-5 + f % 3, -8, "L")
    if cid == "mite":
        for s in (-1, 1):
            p.line(s * 3, -2, s * 5, -5 + t // 2, "h")
            for j in range(2):
                bx = (4 + j * 2) * s
                p.line(2 * s, 1, bx, 2, "a")
                p.line(bx, 2, bx + s, 4 + (j + f) % 2, "H")
    if cid == "croaker":
        jump = y < 0 and walk
        for s in (-1, 1):
            dx = s * 7
            p.disc(dx, 3, 3, 3, "a")
            p.box(dx - 1, 1, 3, 1, "H")
            p.line(dx, 4, dx - (3 if jump else 1), 8 if jump else 5, "h", 2)
            p.box(dx - (5 if jump else 2), 9 if jump else 6, 5, 1, "H")
    if cid == "spitter":
        for k in range(3):
            p.line(-2 + k * 2, 1, -4 + k * 3 + t, 8 + k % 2, "a", 2)
            p.dot(-4 + k * 3 + t, 9 + k % 2, "C")
        p.stamp(-8, -5, ".C.L CHCh .aha .daa")
    if cid == "broodmother":
        for s in (-1, 1):
            for k in range(3):
                knee = (9 + 2 * k) * s
                end = knee + s + stride // 2
                p.line(s * 5, k, knee, k * 2 - 3 + pulse, "h", 2)
                p.line(knee, k * 2 - 3 + pulse, end, 8 - k + (f + k) % 2, "a", 2)
                p.box(knee - 1, k * 2 - 4 + pulse, 2, 2, "C")
    if cid == "wisp":
        for i in range(8):
            u = -2 - i
            p.box(
                u, round(t * i / 7) + i // 2 - 2, 2, 6 - i // 2, "a" if i < 5 else "h"
            )
            p.dot(u, round(t * i / 7) + i // 2 - 2, "H")
        p.dot(-12, t + 2, "L")
        p.dot(-10, 6, "h")
    if cid == "blinker":
        for s in (-1, 1):
            p.stamp(s * (7 + pulse) - 1, -4 - s * t, ".C. hHh .h.")
            p.stamp(s * 5 - 1, 3 + s * t // 2, "ahh .C.")
    if cid == "husk":
        for s in (-1, 1):
            ex = s * 7 + stride // 2
            ey = 4 + s * t - 2 * pulse
            p.line(s * 4, -1, ex, ey, "a", 3)
            p.stamp(ex - 2, ey - 1, "Hhha. ahahd hd.dh")
        p.stamp(-2, -8, "hh... ahh.h aahah")
    if cid == "detonant":
        for j in range(8):

            angle = (j + f / 8) * math.pi / 4
            dx = round(math.cos(angle) * (9 + pulse))
            dy = round(math.sin(angle) * (8 + pulse))
            p.line(0, 0, dx, dy, "h", 2)
            p.dot(dx, dy, "C" if not cast else "L")
    if cid == "oracle":
        for s in (-1, 1):
            p.line(0, 1, 7 * s, 9 + t, "a", 4)
            p.line(0, 1, 7 * s, 10 + t, "H")
            p.disc(10 * s, s * t - pulse, 2, 2, "C")
            p.dot(10 * s, s * t - pulse, "w")
        p.line(-6, -8, 6, -8, "o")
        p.line(-4, -10, 4, -10, "G")
    for j, line in enumerate(lines):
        for i, c in enumerate(line):
            if c == ".":
                continue
            dx = i - w // 2
            dy = j - h // 2
            if hit and f < 2 and c in "ahH":
                c = "i" if f == 0 else "R"
            if cast and c == "L" and f in (2, 3):
                c = "w"
            if cid == "blinker" and cast:
                dx += (1 if j % 2 else -1) * pulse
            if cid == "sporeling" and j < 6:
                dx += stride // 2
            if cid == "detonant" and cast:
                dx += round(dx * pulse / 12)
            if cid == "croaker" and j >= 7 and cast:
                dy += pulse
            if cid == "broodmother" and j < 5 and cast:
                dy -= pulse
            p.dot(dx, dy, c)
    if cid == "sentry":
        p.stamp(3 + pulse, 0, "MSSMMm mMmaLL vmmadh")
    if cid == "spitter":
        p.stamp(3 + pulse, 0, ".hHHa hCddd ahHha")
    if strike and cid in ("sentry", "spitter", "oracle", "sparker", "forgemaster"):
        p.spark(13, 0, "L", 2 if f == 3 else 1)
    if strike and cid in ("crusher", "scrapper", "husk"):
        p.crescent(1, 1, 13, -70 if f == 3 else 4, 0 if f == 3 else 62)
    if cid == "broodmother" and strike:
        p.spark(-6, -8, "C")
        p.spark(6, -9, "C")
    return p.finish()


BOSS_PALETTES = (
    "302449 574080 9063cf c796ff fff6aa 6ceaff",
    "402248 863855 dc603a ffab4e fffcbc ffd468",
    "371838 822349 de3054 ff7090 fff7ce 7af6fd",
)


def boss(phase, f, row):
    """An eclipsed sun in a living suit of brass. Phase is one-based."""
    p = Cell(BOSS_PALETTES[phase - 1], 64)
    cast = row == 2
    broken = row == 4
    lift = WAVE[f] if row != 1 else -abs(WAVE[f])
    reach = (0, -2, -4, 5, 4, 2, 1, 0)[f] if cast else 0
    y = lift - (reach // 2)
    if row == 3 or broken:
        y = (-2, -3, -2, 0, 1, 1, 0, 0)[f]
    if broken:
        y += (0, 0, 0, 3, 7, 12, 16, 18)[f]
    p.at(0, y)
    if broken and f >= 4:
        for s in (-1, 1):
            p.line(0, 0, 12 * s, 3, "a", 5)
            p.line(5 * s, 0, 15 * s, -5, "o", 3)
            p.line(5 * s, -1, 15 * s, -6, "G")
            for k in range(4):
                p.spark(s * (k * 5 + f), -f * (k + 1), "C", 1)
        p.disc(0, 0, 6, 4, "d")
        p.spark(0, 0, "H", 8 - f)
    else:
        # Floating segmented mantle and concentric pieces of the solar crown.
        for s in (-1, 1):
            p.crescent(0, -2, 18, 190 if s < 0 else -75, 255 if s < 0 else -10, "G", 1)
            for j in range(phase):
                x = s * (10 + j * 6)
                h = -21 + j * 4
                p.line(x - s * 3, h + 9, x, h, "a", 4)
                p.line(x - s * 3, h + 7, x, h, "H", 2)
                p.spark(x, h - 1, "C", 1)
            for j in range(3):
                x = s * (3 + j * 4)
                h = 18 - 3 * j + WAVE[(f + j) % 8]
                p.line(x, 2, x + s * 2, h, "d", 5)
                p.line(x, 3, x + s * 2, h - 1, "a", 3)
                p.line(x, 5, x + s * 2, h - 4, "h")
        p.disc(0, 2, 14, 11, "d")
        for s in (-1, 1):
            p.line(s * 10, -2, s * 4, 10, "a", 5)
            p.line(s * 12, -2, s * 5, 9, "o", 2)
            p.line(s * 12, -2, s * 5, 8, "G")
        p.disc(0, 5, 6, 6, "t")
        p.disc(0, 5, 5, 5, "k")
        p.disc(0, 5, 3, 3, "h")
        p.spark(0, 5, "C", 3 + abs(reach))
        p.stamp(
            -10,
            -15,
            """
            .......oooGGGo.......
            ....ooGGGiGiGGGoo....
            ...oGhhHhhChhhhaGo...
            ..oGhaaahCCCaaaahGo..
            .oGhaaaahCLChaaaahGo.
            oGhaadddahChadddaahGo
            GhaaaddddoGoddddaaahG
            oGGGooaaddoddaaooGGGo
            .ahhGGGooaaaooGGGhha.
            .aaddkkkddaddkkkddaa.
            ..ahdLLLkkdkkLLLdha..
            ..oahdCCLkkkLCCdhao..
            ...oahdddkdkdddhao...
            ....oaGddahahddGo....
            ......otGoooGto......
            ........otGto........
        """,
        )
        if cast and f in (3, 4):
            p.crescent(0, 4, 16 + f * 2, 28, 152)
    for s in (-1, 1):
        x = s * (20 + reach // 2 + (f // 2 if broken else 0))
        yhand = y + 4 + WAVE[(f + (2 if s < 0 else 5)) % 8] + 2 * reach
        if broken:
            yhand = min(19, yhand + f * 2)
        p.at(x, yhand)
        p.stamp(
            -6,
            -7,
            """
            ...ooGGGoo...
            ..oGHHHhhho..
            .oGhhhaaahoG.
            oGhaaoGGGohho
            ohaaoGLLLGohh
            ahhhaoGGGohaa
            .ahhhaaaaahd.
            .oGGGooooooo.
            .odddkdkkddo.
            .hHHkhHHkhHh.
            .ahhkhhhkhha.
            .daakaaakaad.
            ..dd.ddd.dd..
        """,
        )
        if phase >= 2 and not broken:
            p.spark(0, -9 - WAVE[f], "C", phase - 1)
    if (row == 3 or broken) and f == 0:
        p.pal["h"] = p.pal["H"] = p.pal["i"]
    return p.finish()
