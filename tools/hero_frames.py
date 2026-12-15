"""Seven original 3/4-view heroes. Local y=0 is the collar, y=10 the sole."""

import math
from pixel_art import Cell, WAVE

# Four cloth values, luminous trim and a contrasting accessory.
HEROES = {
    "ranger": (
        "193449 246078 269a9c 55d5bf b6f4d2 e86148",
        """
        ....aahhhh...
        ..aahHHHHhh..
        .ahHLLhhhhhha
        .hLHhhhaaaaah
        ahHhhaakGGook
        ahhhdkoomMGGG
        ahhadaSSSuuus
        .aahdsSkkSSkk
        .daausSkMSFSk
        ..ddsuSSSSSSs
        ...dduussBss.
        """,
        """
        ..CCRRRCC.
        .rCCrqqrrr
        .hahhRhaad
        .ahhahhaod
        .aahdaahad
        .dbbbGobbd
        ahhaaadhaad
        """,
    ),
    "ember": (
        "70273b ad3931 e9572b ff903d ffdf76 49bac1",
        """
        .HH.......HH.
        HihH.....HhiH
        HbdhhHHHhhdbH
        hdhhHLLHHhhdh
        ahhHhhhhhhhha
        .ahiiihhhiihh
        .haahhhhhhaaH
        HhdbkkhHhbkkh
        iHdbkwHiibkwi
        .iiiiiikkiii.
        ..aiiiiiiiia.
        ...aabbiibb..
        """,
        """
        .hHHHHHhaa
        .aCCCCCCad
        .dCCLdaCdd
        .bdCabbbbd
        .bdiiiibbd
        .kbboGobbk
        .dahhhaadd
        """,
    ),
    "fern": (
        "1b3940 206853 49a95b 9cdc64 d7ff9c f98f87",
        """
        ....hhHHH...
        ...hHLHhhhh.
        ..hHHhhhaahh
        .aHhhhaohhhha
        .ahhaaoGLaaha
        ahhaaddddddah
        ahaddkkkkkkda
        ahadkkLLkkkLL
        .aaddkLHkkkLH
        .daaddkkkkkd.
        ..daahddddah.
        """,
        """
        ..HHLLHhh.
        .hhHhhhaah
        hHahLChahaa
        haadCGCdaad
        .ddiivviad
        .aaBBGGBaa
        hhahdaahhah
        """,
    ),
    "blitz": (
        "782b35 b7442d f6862d ffc44c fff09b 43cedb",
        """
        ..........H..
        ..hh...H.HH..
        .ahHHhhHHHLH.
        ..hHLLHHLHHHH
        .aHHHHhhhhHh.
        ahhhhaaahhaaH
        .ahhhBssuahh.
        ..aaBuSkkSuuk
        .adhuuSSkSSSk
        ..aauSSSSSFSs
        ...dBuSsiiss.
        """,
        """
        .qqrRRRrq.
        .rRrqqqrq.
        .HHhvvvha.
        .ahhCvvhd.
        .vhaaCahd.
        .bBBbooBb.
        .aahhdaah.
        """,
    ),
    "bastion": (
        "292d4b 394576 526ba1 8cacc4 d7e7de d96045",
        """
        .....MMSSS..
        ...mMSSwwSSM.
        ..mSwwSSSSSMM
        .mMSSMMMoGMMM
        .MMmmoooGLooo
        .mmommmmooMMM
        .mMmkkkvkkkkk
        .mMSvkLLvkkLL
        .mMMmkkkvkkvk
        ..mMSSmMSSSMm
        ..vmmMmMvMvM.
        ...vvvmmmmv..
        """,
        """
        .aoGGooooa.
        .ahHSSSMma.
        .mmhMoGMmm.
        .vhhaohHam.
        .vmahhhamv.
        .bbBoGGoBb.
        .haammmaaah
        """,
    ),
    "jinx": (
        "422052 783475 bc438b f979ad ffd3d1 5cdcc6",
        """
        .....ohh..h..
        ....hoGohhHhh
        ...hhHohhHLHh
        ..hHLLHHHhaha
        .hLHhhHhhaaaa
        .hhhHHhhaSSSs
        .ahHhhaaSSkkk
        .ahhhaaSSSkSk
        .ahhaauSSSFSS
        ..aaaduSSSuss
        ...adduussss.
        """,
        """
        .hhHLLHha.
        .ahhoGhaa.
        .ahvdCvha.
        .daviiiad.
        .ddaaaahd.
        .bbooGobba
        hhahhdahha
        """,
    ),
    "volt": (
        "2b2454 473d92 6769c7 959fff 75fafa f5c850",
        """
        .....S....w.
        ..SM.SS..SwS
        ..MSwSwSSwiS.
        .MSwiiwwwwSMS
        .SSwwSSSmMSM.
        .mMSMmmvvvmm.
        .ahhmvmmMMmmm
        .aCLLddLLddLL
        .ahhLdaHLdaHL
        ..adaummususu
        ...ddvussuss.
        """,
        """
        .ahHSSSmm.
        .dhhLLLLd.
        .aShaaLHa.
        .ahhadLha.
        .dhamLmad.
        .vvaLLhvv.
        ahahdvaaah
        """,
    ),
}

# Knee, sole offset and boot angle. The pass pose comes before liftoff.
FEET = [
    (2, 3, 4, 0, 0),
    (2, 3, 2, 0, 0),
    (1, 2, -1, 0, 0),
    (0, 2, -3, -1, 1),
    (-1, 2, -4, -3, 1),
    (1, 2, -3, -4, 1),
    (2, 2, 0, -3, 0),
    (3, 2, 3, -2, -1),
]


def boots(p, f, run, lift, crouch, wide):
    for side in (1, -1):
        x = side * (2 + wide)
        k, ky, toe, h, slope = (
            FEET[(f + 4 * (side == 1)) % 8] if run else (side, 2, side, 0, 0)
        )
        start = 5 + lift + crouch
        ankle = 9 + h
        if run and f in (3, 7):
            ankle -= 1
        p.line(x, start, x + k, min(start + ky, ankle), "v", 3)
        p.line(
            x + k, min(start + ky, ankle), x + toe, ankle, "m" if side < 0 else "v", 3
        )
        p.at(x + toe, ankle)
        p.stamp(-2, -1, "BtoB BttBB bBBbb" if side < 0 else "bBBb bBBbb bbbbb")
        p.box(-1, -1, 2, 1, "H" if side < 0 else "a")
        p.box(2, slope, 2, 1, "t" if side < 0 else "B")
        p.at(0, 0)


def trail(p, cid, f, run, wind):
    w = WAVE[f]
    if cid == "ember":
        for j in range(14):
            x = -2 - min(j, 10) + max(j - 10, 0) // 2
            y = 4 + round(2 * math.sin(j * 0.35)) - max(0, j - 10) + round(j * w / 14)
            if run:
                x -= j // 5
                y -= j // 6
            p.disc(x, y, 2 if j < 5 else 3, 2, "aahhhddhhhaddH"[j])
            p.box(x - 1, y - 2, 2, 1, "HHHHHaahHHhaaL"[j])
        p.stamp(x - 2, y - 3, ".iiL. iiLLH .iHH.")
    elif cid in ("ranger", "blitz", "bastion", "volt", "jinx"):
        base, edge = ("q", "r") if cid in ("ranger", "blitz", "bastion") else ("a", "h")
        for j in range(13):
            x = -2 - j if run or wind else -2 - round(j * 0.7)
            y = (
                1
                + round((0.45 if not run and not wind else -0.12) * j)
                + round(WAVE[(f + j // 3) % 8] * j / 14)
            )
            p.box(x, y, 1, 3 if j < 11 else 2, base)
            p.dot(x, y, edge)
            if cid in ("bastion", "jinx", "volt") and j < 10:
                p.box(x, y + 2, 1, 6 - j // 2, edge)
                p.dot(x, y + 7 - j // 2, "o" if cid != "volt" else "L")
    elif cid == "fern":
        p.stamp(-10, -4 + w // 2, "..LH ..Hh .Hha HHha .hhha .aahhha ...aahh")
        p.stamp(-9, 3 - w // 2, "...hhHH .hhHhaa LHhhhaa .hhha")


def glove(p, x, y, metal=False):
    p.stamp(
        x - 2, y - 2, ".MSS. MSSLm mMMMm .mvvm" if metal else ".ttB. toGtb BtBBb .bbb."
    )


def hero(cid, f, row):
    colors, head, coat = HEROES[cid]
    p = Cell(colors)
    run = row == 1 or 3 <= row <= 6
    hit = row == 7 or (row == 8 and f < 3)
    fall = row == 8
    a = f if row == 2 else {3: 1, 4: 3, 5: 4, 6: 5}.get(row, -1)
    wide = int(cid == "bastion")
    wave = WAVE[f]
    lift = [0, 1, 0, -1, 0, 1, 0, -1][f] if run else int(f in (2, 3, 4))
    lean = 1 if run else 0
    crouch = 0
    if a >= 0:
        lean += [-1, -2, -1, 2, 2, 1, 0, 0][a]
        crouch = [1, 2, 1, -1, 0, 1, 1, 0][a]
    if hit:
        lean, crouch = (-3, 1) if f < 2 else (-1, 2)
    if fall:
        crouch = [0, 1, 2, 4, 6, 7, 8, 8][f]
        lean = [-2, -4, -3, -2, 0, 2, 4, 4][f]
    if fall and f >= 5:
        p.at(-3, 7)
        p.stamp(-8, -2, "..BB..ahhhhha bttBBahhHhHha bBBbmaaahhaaavv .bbvvvvoooovvv")
        p.at(5, 7)
        # A separate side pose for landing, chin and cheek on the floor.
        for y, line in enumerate(head.split()):
            for x, c in enumerate(line):
                if c != ".":
                    p.dot(5 - y, round((x - 6) * 0.54) - (f == 5), c)
        glove(p, 6, 3, cid == "bastion")
        p.at(0, 0)
        if f < 7:
            for side in (-1, 1):
                p.box(side * (12 + f - 5), 9 - (f - 5) * 2, 3, 1, "S")
        return p.finish()
    boots(p, f, run, lift, crouch, wide)
    y = lift + crouch
    p.at(lean, y)
    trail(p, cid, f, run, a in (2, 3, 4))
    # Far arm. Each hero has a signature carried object.
    reach = [3, 2, 4, 7, 6, 5, 4, 4][a] if a >= 0 else 4
    fx = 4 + reach
    fy = 2 + (wave // 2 if run else 0)
    if a >= 0:
        fy = [2, 1, -2, 1, 2, 2, 3, 3][a]
    if hit or fall:
        fx, fy = 8, 2 if f < 2 else 4
    p.line(3, 1, fx, fy, "d", 3)
    glove(p, fx, fy, cid == "bastion")
    if cid == "bastion":
        p.stamp(
            fx - 2,
            fy - 6,
            "..ooo. .oHSho oHhahao oHaHhao oHoGoao ohGLGao ohoGoao .oaaho .omhmo ..omo ...o",
        )
    if cid == "ranger":
        p.stamp(fx - 4, fy - 1, ".a..G... mMMSSSSSm BBoBvmmmd ..Bv")
    if cid == "fern":
        p.stamp(
            fx - 1, fy - 4, "...L ..HL .Lha .ht. ttto ...o ..oGo .oLLGo .oLiGo ..ohh"
        )
    if cid == "volt":
        p.line(fx, fy + 5, fx + 1, fy - 8, "m", 2)
        p.stamp(fx - 2, fy - 10, "..L... .LdLH. HhLLHa aHLwLa .aHLa. ..Go.")
    if cid == "jinx":
        p.stamp(fx - 1, fy - 6, ".iii. iirri irqqi iirri .iii.")
    if cid == "ember":
        p.stamp(fx - 1, fy - 6 + wave // 2, "..H. .HhH HhLh hLiL .HH.")
        p.dot(fx + wave + 1, fy - 8, "G")
    p.stamp(-5, 0, coat)
    hx = 1 if run else 0
    if cid == "bastion":
        p.stamp(-6 + hx, -14, ".qrrRRrrq rrqq..rrR q......qr")
    if cid == "fern":
        p.stamp(-6 + hx, -13, "G..G.....G.G o..o.....o.o .oo......oo. ..o......o..")
    if cid == "ranger":
        p.stamp(-8 + hx, -10 + wave // 2, "...hHHha .aHHhahh .haa..ah ahha ahh. .aa.")
    if cid == "jinx":
        p.stamp(
            -8 + hx,
            -8 + wave // 2,
            "..ahhh .hHhhaa ahhha. .aha.. ahah.. .ahha. ..ahha .ahhh. aha...",
        )
    head_lines = head.split()
    for j, line in enumerate(head_lines):
        if (row == 0 and f == 6 or hit) and j == len(head_lines) - 4:
            line = (
                line.replace("k", "s")
                if cid in ("ranger", "blitz", "jinx")
                else line.replace("L", "d")
            )
        p.stamp(-6 + hx, j - len(head_lines), line)
    # Near arm swings opposite the leading foot, then sweeps across the chest.
    ax, ay = (-5 + wave * 2, 3 - abs(wave)) if run else (-5, 3 + wave // 2)
    if a >= 0:
        ax, ay = [(-6, 2), (-7, 0), (-4, -1), (5, 1), (4, 2), (2, 2), (-2, 3), (-4, 3)][
            a
        ]
    if hit or fall:
        ax, ay = -7, 0
    p.line(-4, 1, ax, ay, "h" if a >= 0 else "v", 3)
    p.stamp(-7, 0, ".oGGG. oHSSMm hHMMmv .ammv." if wide else ".HHh. Hhhaa ahha. .ad..")
    glove(p, ax, ay, wide)
    if cid == "blitz":
        p.line(ax - 1, ay, ax - 5, ay + 2, "S")
        p.line(ax - 1, ay + 1, ax - 4, ay + 2, "M")
        p.dot(ax - 1, ay, "G")
    if cid == "volt":
        p.stamp(ax - 1, ay - 2, "LwL dLd .L.")
    p.at(0, 0)
    if a in (2, 3, 4, 5):
        if cid == "blitz":
            p.crescent(3, 0, 13, -102 + (a - 2) * 45, -5 + (a - 2) * 40)
        elif cid == "volt":
            p.stamp(
                10,
                -6 if a == 2 else -2,
                ".....wL. ...wLL.. .LwwL... ..LwwwL. ...wL... .ww.....",
            )
        elif cid == "jinx":
            p.stamp(11 + a, -5 + 2 * (a - 2), "iiw iqi iwi")
            p.spark(9, -8 + a, "G", 1)
        elif cid == "bastion":
            p.crescent(4, 0, 11 + a // 2, -45, 52, "i", 1)
        elif cid == "fern":
            p.stamp(10 + a, -5 + a // 2, "...L ..Lh .LHh Hha. a...")
            p.spark(10, 5 - a, "C")
        else:
            p.spark(12 + a, 0, "i" if cid == "ranger" else "H", [1, 3, 2, 1][a - 2])
            p.dot(14 + a, -3, "G")
    return p.finish()
