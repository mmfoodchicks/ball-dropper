"""Country flags for the Town, as 14 x 10 pixel patterns.

Each flag is painted on a 7 x 5 voxel cloth at two pixels per voxel face
(see make_town.flag_pole). The patterns are simplified to read at that
size: stripes, crosses and discs keep their places and colours; emblems
become a dot or a small plus.

    FLAGS[code] = (name, painter)   # painter() -> uint8 array (10, 14, 3)

Codes are ISO 3166-1 alpha-2, lower case. To add a country, add a painter
and an entry; the export and the game pick it up from here.
"""

from __future__ import annotations

import numpy as np

W, H = 14, 10


def c(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)], np.uint8)


# A flag palette: true to the real colours, a touch muted for the night.
RED = c("c8313e")
DRED = c("9e2433")
WHITE = c("f2efe6")
BLUE = c("2b4c9b")
NAVY = c("1f2f66")
SKY = c("74acdf")
GREEN = c("2e8540")
DGREEN = c("1d5e35")
YELLOW = c("f4c430")
ORANGE = c("f08a24")
SAFFRON = c("f39a37")
# A charcoal, not true black: it must read against the night ground and
# the dark pole (Belgium, Germany, Estonia, Kenya).
BLACK = c("46414f")
BROWN = c("7a4a2a")


def field(col) -> np.ndarray:
    a = np.zeros((H, W, 3), np.uint8)
    a[:, :] = col
    return a


def _bands(n: int, weights) -> list[int]:
    """Split n pixels into bands by weight; returns band edges."""
    total = sum(weights)
    edges = [0]
    acc = 0.0
    for w in weights:
        acc += w
        edges.append(round(n * acc / total))
    return edges


def hstripes(cols, weights=None) -> np.ndarray:
    a = field(cols[0])
    e = _bands(H, weights or [1] * len(cols))
    for i, col in enumerate(cols):
        a[e[i] : e[i + 1], :] = col
    return a


def vstripes(cols, weights=None) -> np.ndarray:
    a = field(cols[0])
    e = _bands(W, weights or [1] * len(cols))
    for i, col in enumerate(cols):
        a[:, e[i] : e[i + 1]] = col
    return a


def rect(a, col, x0, y0, x1, y1):
    """Fill the inclusive pixel box."""
    a[max(0, y0) : min(H, y1 + 1), max(0, x0) : min(W, x1 + 1)] = col
    return a


def disc(a, col, cx, cy, r):
    yy, xx = np.mgrid[0:H, 0:W]
    a[((xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2) <= r * r] = col
    return a


def plus(a, col, x, y):
    """A five-pixel star or emblem."""
    for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        if 0 <= x + dx < W and 0 <= y + dy < H:
            a[y + dy, x + dx] = col
    return a


def dot(a, col, x, y):
    if 0 <= x < W and 0 <= y < H:
        a[y, x] = col
    return a


def nordic(fieldc, cross, inner=None, x=4, y=4) -> np.ndarray:
    """A Nordic cross: the upright sits towards the hoist."""
    a = field(fieldc)
    rect(a, cross, x - 1, 0, x + 2, H - 1) if inner is not None else rect(a, cross, x, 0, x + 1, H - 1)
    rect(a, cross, 0, y - 1, W - 1, y + 2) if inner is not None else rect(a, cross, 0, y, W - 1, y + 1)
    if inner is not None:
        rect(a, inner, x, 0, x + 1, H - 1)
        rect(a, inner, 0, y, W - 1, y + 1)
    return a


def tri_hoist(a, col, depth, y0=0, y1=H - 1):
    """A triangle from the hoist edge, its tip `depth` pixels in."""
    mid = (y0 + y1 + 1) / 2
    half = (y1 + 1 - y0) / 2
    for y in range(y0, y1 + 1):
        d = abs(y + 0.5 - mid) / half
        n = round(depth * (1 - d))
        a[y, : max(0, n)] = col
    return a


def union_jack(w=W, h=H) -> np.ndarray:
    """The Union Flag at w x h (also the canton of other flags)."""
    a = np.zeros((h, w, 3), np.uint8)
    a[:, :] = NAVY
    yy, xx = np.mgrid[0:h, 0:w]
    u = (xx + 0.5) / w
    v = (yy + 0.5) / h
    d1 = np.abs(u - v)
    d2 = np.abs(u - (1 - v))
    a[(d1 < 0.16) | (d2 < 0.16)] = WHITE
    a[(d1 < 0.06) | (d2 < 0.06)] = RED
    cx0, cx1 = w // 2 - 2 + (w % 2 == 0), w // 2 + 1
    cy0, cy1 = h // 2 - 2 + (h % 2 == 0), h // 2 + 1
    a[:, max(0, cx0) : cx1 + 1] = WHITE
    a[max(0, cy0) : cy1 + 1, :] = WHITE
    a[:, cx0 + 1 : cx1] = RED
    a[cy0 + 1 : cy1, :] = RED
    return a


# ---------------------------------------------------------------- painters


def us():
    a = field(RED)
    for y in range(H):
        if y % 2 == 1 and y < H - 1:
            a[y, :] = WHITE
    rect(a, NAVY, 0, 0, 5, 4)
    for y in range(5):
        for x in range(6):
            if (x + y) % 2 == 0:
                dot(a, WHITE, x, y)
    return a


def gb():
    return union_jack()


def au(stars=WHITE):
    a = field(NAVY)
    a[0:5, 0:7] = union_jack(7, 5)
    plus(a, stars, 3, 7)
    for x, y in ((10, 2), (12, 4), (10, 7), (8, 4)):
        dot(a, stars, x, y)
    return a


def nz():
    a = au(RED)
    return a


def ca():
    a = vstripes([RED, WHITE, RED], [1, 2, 1])
    for x, y in ((7, 2), (6, 3), (7, 3), (8, 3), (5, 4), (6, 4), (7, 4), (8, 4), (9, 4), (6, 5), (7, 5), (8, 5), (7, 6), (7, 7)):
        dot(a, RED, x, y)
    return a


def jp():
    return disc(field(WHITE), RED, 7, 5, 3.0)


def kr():
    a = field(WHITE)
    disc(a, RED, 7, 5, 2.6)
    yy, xx = np.mgrid[0:H, 0:W]
    a[(((xx + 0.5 - 7) ** 2 + (yy + 0.5 - 5) ** 2) <= 2.6**2) & (yy >= 5)] = BLUE
    for x, y in ((1, 1), (2, 2), (12, 1), (11, 2), (1, 8), (2, 7), (12, 8), (11, 7)):
        dot(a, BLACK, x, y)
    return a


def cn():
    a = field(RED)
    plus(a, YELLOW, 2, 2)
    for x, y in ((5, 1), (6, 2), (6, 4), (5, 5)):
        dot(a, YELLOW, x, y)
    return a


def vn():
    a = field(RED)
    plus(a, YELLOW, 7, 5)
    dot(a, YELLOW, 6, 4)
    dot(a, YELLOW, 8, 4)
    return a


def india():
    a = hstripes([SAFFRON, WHITE, DGREEN])
    disc(a, NAVY, 7, 5, 1.6)
    dot(a, WHITE, 7, 5)
    return a


def br():
    a = field(GREEN)
    yy, xx = np.mgrid[0:H, 0:W]
    a[(np.abs(xx + 0.5 - 7) / 6.2 + np.abs(yy + 0.5 - 5) / 4.4) <= 1] = YELLOW
    disc(a, NAVY, 7, 5, 2.2)
    rect(a, WHITE, 6, 5, 8, 5)
    return a


def mx():
    a = vstripes([DGREEN, WHITE, RED])
    plus(a, BROWN, 7, 5)
    dot(a, GREEN, 7, 6)
    return a


def ar():
    a = hstripes([SKY, WHITE, SKY])
    plus(a, YELLOW, 7, 5)
    return a


def za():
    a = hstripes([RED, WHITE, DGREEN, WHITE, BLUE], [3, 1, 2, 1, 3])
    for y in range(H):
        # The green Y's arms from the hoist corners to the band.
        d = abs(y + 0.5 - 5)
        n = round(6 - d * 1.2)
        if n > 0:
            a[y, : n + 1] = WHITE
            a[y, :n] = DGREEN
    tri_hoist(a, YELLOW, 5, 1, 8)
    tri_hoist(a, BLACK, 4, 2, 7)
    return a


def tr():
    a = field(RED)
    disc(a, WHITE, 5, 5, 2.8)
    disc(a, RED, 5.9, 5, 2.3)
    plus(a, WHITE, 9, 5)
    return a



def ru():
    return hstripes([WHITE, BLUE, RED])


def de():
    return hstripes([BLACK, RED, YELLOW])


def fr():
    return vstripes([BLUE, WHITE, RED])


def it():
    return vstripes([GREEN, WHITE, RED])


def idn():
    return hstripes([RED, WHITE])


def es():
    a = hstripes([RED, YELLOW, RED], [1, 2, 1])
    rect(a, DRED, 3, 4, 4, 5)
    return a


def pt():
    a = vstripes([DGREEN, RED], [2, 3])
    disc(a, YELLOW, 5.6, 5, 2.2)
    rect(a, RED, 5, 4, 6, 5)
    dot(a, WHITE, 5, 5)
    return a


def nl():
    return hstripes([RED, WHITE, BLUE])


def be():
    return vstripes([BLACK, YELLOW, RED])


def ch():
    a = field(RED)
    rect(a, WHITE, 6, 2, 7, 7)
    rect(a, WHITE, 4, 4, 9, 5)
    return a


def at():
    return hstripes([RED, WHITE, RED])


def pl():
    return hstripes([WHITE, RED])


def ua():
    return hstripes([BLUE, YELLOW])


def se():
    return nordic(BLUE, YELLOW)


def no():
    return nordic(RED, WHITE, BLUE)


def dk():
    return nordic(RED, WHITE)


def fi():
    return nordic(WHITE, BLUE)


def is_():
    return nordic(BLUE, WHITE, RED)


def ie():
    return vstripes([GREEN, WHITE, ORANGE])


def gr():
    a = field(BLUE)
    for y in range(H):
        if y % 2 == 1 and y < H - 1:
            a[y, :] = WHITE
    rect(a, BLUE, 0, 0, 4, 4)
    rect(a, WHITE, 2, 0, 2, 4)
    rect(a, WHITE, 0, 2, 4, 2)
    return a


def ro():
    return vstripes([BLUE, YELLOW, RED])


def cz():
    a = hstripes([WHITE, RED])
    return tri_hoist(a, BLUE, 6)


def hu():
    return hstripes([RED, WHITE, GREEN])


def ph():
    a = hstripes([BLUE, RED])
    tri_hoist(a, WHITE, 6)
    plus(a, YELLOW, 2, 5)
    return a


def th():
    return hstripes([RED, WHITE, NAVY, WHITE, RED], [1, 1, 2, 1, 1])


def my():
    a = field(RED)
    for y in range(H):
        if y % 2 == 1:
            a[y, :] = WHITE
    rect(a, NAVY, 0, 0, 6, 5)
    disc(a, YELLOW, 2.6, 2.8, 1.7)
    disc(a, NAVY, 3.2, 2.8, 1.4)
    plus(a, YELLOW, 4, 3)
    return a


def sg():
    a = hstripes([RED, WHITE])
    disc(a, WHITE, 2.6, 2.4, 1.7)
    disc(a, RED, 3.3, 2.4, 1.5)
    for x, y in ((4, 1), (5, 2), (4, 3), (6, 1)):
        dot(a, WHITE, x, y)
    return a


def pk():
    a = vstripes([WHITE, DGREEN], [1, 3])
    disc(a, WHITE, 8, 5, 2.6)
    disc(a, DGREEN, 8.8, 4.4, 2.2)
    plus(a, WHITE, 10, 3)
    return a


def bd():
    return disc(field(DGREEN), RED, 6.2, 5, 2.8)


def eg():
    a = hstripes([RED, WHITE, BLACK])
    plus(a, YELLOW, 7, 4)
    dot(a, YELLOW, 7, 5)
    return a


def ng():
    return vstripes([GREEN, WHITE, GREEN])


def ke():
    a = hstripes([BLACK, WHITE, RED, WHITE, DGREEN], [3, 1, 2, 1, 3])
    rect(a, RED, 6, 2, 7, 7)
    rect(a, BLACK, 6, 3, 6, 6)
    rect(a, WHITE, 5, 4, 5, 5)
    rect(a, WHITE, 8, 4, 8, 5)
    return a


def ma():
    a = field(RED)
    for x, y in ((7, 2), (6, 4), (8, 4), (5, 4), (9, 4), (6, 6), (8, 6), (7, 5)):
        dot(a, DGREEN, x, y)
    return a


def co():
    return hstripes([YELLOW, BLUE, RED], [2, 1, 1])


def cl():
    a = hstripes([WHITE, RED])
    rect(a, BLUE, 0, 0, 4, 4)
    plus(a, WHITE, 2, 2)
    return a


def pe():
    return vstripes([RED, WHITE, RED])


def ae():
    a = hstripes([DGREEN, WHITE, BLACK])
    return rect(a, RED, 0, 0, 3, H - 1)


def jm():
    a = field(GREEN)
    yy, xx = np.mgrid[0:H, 0:W]
    u = (xx + 0.5) / W - 0.5
    v = (yy + 0.5) / H - 0.5
    side = np.abs(u) * H > np.abs(v) * W
    a[side] = BLACK
    d1 = np.abs(u * H - v * W)
    d2 = np.abs(u * H + v * W)
    a[(d1 < 1.4) | (d2 < 1.4)] = YELLOW
    return a


def il():
    a = field(WHITE)
    rect(a, BLUE, 0, 1, W - 1, 1)
    rect(a, BLUE, 0, 8, W - 1, 8)
    for x, y in ((7, 3), (6, 4), (8, 4), (6, 5), (8, 5), (7, 6), (5, 4), (9, 4), (5, 5), (9, 5)):
        dot(a, BLUE, x, y)
    return a



def ps():
    a = hstripes([BLACK, WHITE, DGREEN])
    return tri_hoist(a, RED, 6)


def gh():
    a = hstripes([RED, YELLOW, DGREEN])
    return plus(a, BLACK, 7, 5)


def ee():
    return hstripes([SKY, BLACK, WHITE])


def lt():
    return hstripes([YELLOW, DGREEN, RED])


def ve():
    a = hstripes([YELLOW, NAVY, RED])
    for x in (4, 5, 7, 8, 9):
        dot(a, WHITE, x, 4 if x in (5, 8) else 5)
    return a


# ---------------------------------------------------------------- banners
# Animals and silly banners, for players who would rather not fly a
# country. Drawn from 14 x 10 templates: "." is the field, every other
# letter a colour from the palette passed in.


def sprite(bg, rows, pal) -> np.ndarray:
    assert len(rows) == H, rows
    a = field(bg)
    for y, row in enumerate(rows):
        assert len(row) == W, row
        for x, ch in enumerate(row):
            if ch != ".":
                a[y, x] = pal[ch]
    return a


GREY = c("9a9eab")
PALE = c("e4e0d4")
TAN = c("d8a96b")
PINK = c("f08fb0")
PURPLE = c("6b4c9a")
INK = c("2a2633")


def wolf():
    rows = [
        "..............",
        "..g........g..",
        "..gg......gg..",
        "..gggggggggg..",
        ".gggyggggyggg.",
        ".gggwwwwwwggg.",
        "..ggwwkkwwgg..",
        "...gwwwwwwg...",
        "....gwwwwg....",
        ".....gggg.....",
    ]
    return sprite(NAVY, rows, {"g": GREY, "w": PALE, "k": INK, "y": YELLOW})


def fox():
    rows = [
        "..k........k..",
        "..oo......oo..",
        "..ooo....ooo..",
        "..oooooooooo..",
        ".oookooookooo.",
        ".wwooooooooww.",
        "..wwwwkkwwww..",
        "...wwwwwwww...",
        ".....wwww.....",
        "..............",
    ]
    return sprite(DGREEN, rows, {"o": ORANGE, "w": WHITE, "k": INK})


def bear():
    rows = [
        "..bb......bb..",
        ".bbbb....bbbb.",
        ".bbbbbbbbbbbb.",
        "..bbbbbbbbbb..",
        ".bbbkbbbbkbbb.",
        ".bbbbttttbbbb.",
        ".bbbttkkttbbb.",
        "..bbttttttbb..",
        "...bbbbbbbb...",
        "..............",
    ]
    return sprite(SKY, rows, {"b": BROWN, "t": TAN, "k": INK})


def cat():
    rows = [
        "..k........k..",
        "..kk......kk..",
        "..kkk....kkk..",
        "..kkkkkkkkkk..",
        ".kkkyykkyykkk.",
        ".kkkkkppkkkkk.",
        "ww.kkkkkkkk.ww",
        "...kkkkkkkk...",
        "....kkkkkk....",
        "..............",
    ]
    return sprite(PURPLE, rows, {"k": INK, "y": YELLOW, "p": PINK, "w": PALE})


def owl():
    rows = [
        "..b........b..",
        "..bb......bb..",
        "..bbbbbbbbbb..",
        ".bwwwbbbbwwwb.",
        ".bwkwbbbbwkwb.",
        ".bwwwbyybwwwb.",
        "..bbbbyybbbb..",
        "..bttttttttb..",
        "...bttttttb...",
        "....yy..yy....",
    ]
    return sprite(NAVY, rows, {"b": BROWN, "w": WHITE, "k": INK, "y": ORANGE, "t": TAN})


def frog():
    rows = [
        "..............",
        "..ggg....ggg..",
        ".gwkwg..gwkwg.",
        ".gwwwggggwwwg.",
        "gggggggggggggg",
        "gggggggggggggg",
        ".gkggggggggkg.",
        ".ggkkkkkkkkgg.",
        "..gggggggggg..",
        "..............",
    ]
    return sprite(SKY, rows, {"g": GREEN, "w": WHITE, "k": INK})


def rabbit():
    rows = [
        "...ww....ww...",
        "...wp....pw...",
        "...wp....pw...",
        "...wwwwwwww...",
        "..wwwwwwwwww..",
        "..wwkwwwwkww..",
        "..wwwwppwwww..",
        "..wwwwwwwwww..",
        "...wwwwwwww...",
        "..............",
    ]
    return sprite(DGREEN, rows, {"w": WHITE, "p": PINK, "k": INK})


def fish():
    rows = [
        "..............",
        "..............",
        "......oooo....",
        "o...oooooooo..",
        "oo.ooooooooko.",
        "ooooooooooooo.",
        "oo.oooooooooo.",
        "o...oooooooo..",
        "......oooo....",
        "..............",
    ]
    return sprite(BLUE, rows, {"o": ORANGE, "k": INK})


def smiley():
    rows = [
        "..............",
        "..............",
        "....k....k....",
        "....k....k....",
        "..............",
        "..k........k..",
        "...k......k...",
        "....kkkkkk....",
        "..............",
        "..............",
    ]
    return sprite(YELLOW, rows, {"k": INK})


def pizza():
    rows = [
        "..............",
        "..cccccccccc..",
        "..yyyyyyyyyy..",
        "...yryyyyry...",
        "...yyyyyyyy...",
        "....yyryyy....",
        ".....yyyy.....",
        "......yy......",
        "..............",
        "..............",
    ]
    return sprite(SKY, rows, {"c": TAN, "y": YELLOW, "r": RED})


def duck():
    rows = [
        "..............",
        ".......yyy....",
        "......yykyoo..",
        ".......yyy....",
        ".yy..yyyy.....",
        ".yyyyyyyyyy...",
        ".yyyyyyyyyy...",
        "..yyyyyyyy....",
        "llllllllllllll",
        "..............",
    ]
    return sprite(BLUE, rows, {"y": YELLOW, "k": INK, "o": ORANGE, "l": SKY})


def pirate():
    rows = [
        "..............",
        ".....wwww.....",
        "....wwwwww....",
        "....wkwwkw....",
        "....wwwwww....",
        ".....wkkw.....",
        ".....wwww.....",
        "..ww......ww..",
        "....wwwwww....",
        "..ww......ww..",
    ]
    return sprite(INK, rows, {"w": WHITE, "k": INK})


def checkered():
    a = field(WHITE)
    for y in range(H):
        for x in range(W):
            if (x // 2 + y // 2) % 2:
                a[y, x] = INK
    return a


def surrender():
    """A white flag, a little grubby at the fly."""
    a = field(WHITE)
    for x, y in ((13, 0), (13, 1), (12, 0), (13, 8), (13, 9), (12, 9), (11, 9)):
        dot(a, PALE, x, y)
    return a


def donut():
    rows = [
        "..............",
        "....pppppp....",
        "...ppsppspp...",
        "..pspp..ppsp..",
        "..ppp....ppp..",
        "..ppp....ppp..",
        "..tppp..pppt..",
        "...tttttttt...",
        "....tttttt....",
        "..............",
    ]
    return sprite(SKY, rows, {"p": PINK, "s": YELLOW, "t": TAN})


def mustache():
    rows = [
        "..............",
        "..............",
        "..............",
        "..............",
        "..k........k..",
        ".k.kkk..kkk.k.",
        ".kkkkkkkkkkkk.",
        "..kkkk..kkkk..",
        "..............",
        "..............",
    ]
    return sprite(c("f2d2b0"), rows, {"k": INK})


def town():
    """The Town's own banner: the Lantern on amber."""
    a = field(c("e59a4e"))
    ink = c("211d2b")
    rect(a, ink, 6, 1, 7, 1)
    rect(a, ink, 5, 2, 8, 2)
    rect(a, ink, 5, 3, 5, 6)
    rect(a, ink, 8, 3, 8, 6)
    rect(a, c("fff1bd"), 6, 3, 7, 6)
    rect(a, ink, 4, 7, 9, 7)
    rect(a, ink, 5, 8, 8, 8)
    return a


# The country rule (docs/MENU_PLAN.md, Decorations): UN member and
# observer states, minus flags whose script or fine religious emblem
# cannot be drawn at 14 x 10 pixels. No country is left out for its
# politics; the set is chosen by where players are. "town" is the Town's
# own banner, the default.
#
# Codes: a country is its two-letter ISO code; every banner that is not a
# country (the Town's, animals, silly ones) has a longer code, and the game
# tells them apart by that (town_decor.flag_is_country).
FLAGS = {
    "town": ("The Town", town),
    "wolf": ("Wolf", wolf),
    "fox": ("Fox", fox),
    "bear": ("Bear", bear),
    "cat": ("Cat", cat),
    "owl": ("Owl", owl),
    "frog": ("Frog", frog),
    "rabbit": ("Rabbit", rabbit),
    "fish": ("Fish", fish),
    "smiley": ("Smiley", smiley),
    "pizza": ("Pizza", pizza),
    "duck": ("Rubber Duck", duck),
    "pirate": ("Pirate", pirate),
    "checkered": ("Checkered", checkered),
    "surrender": ("Surrender", surrender),
    "donut": ("Donut", donut),
    "mustache": ("Mustache", mustache),
    "us": ("United States", us),
    "gb": ("United Kingdom", gb),
    "ca": ("Canada", ca),
    "au": ("Australia", au),
    "nz": ("New Zealand", nz),
    "ie": ("Ireland", ie),
    "fr": ("France", fr),
    "de": ("Germany", de),
    "it": ("Italy", it),
    "es": ("Spain", es),
    "pt": ("Portugal", pt),
    "nl": ("Netherlands", nl),
    "be": ("Belgium", be),
    "ch": ("Switzerland", ch),
    "at": ("Austria", at),
    "pl": ("Poland", pl),
    "cz": ("Czechia", cz),
    "hu": ("Hungary", hu),
    "ro": ("Romania", ro),
    "gr": ("Greece", gr),
    "se": ("Sweden", se),
    "no": ("Norway", no),
    "dk": ("Denmark", dk),
    "fi": ("Finland", fi),
    "is": ("Iceland", is_),
    "ee": ("Estonia", ee),
    "lt": ("Lithuania", lt),
    "ua": ("Ukraine", ua),
    "ru": ("Russia", ru),
    "tr": ("Turkey", tr),
    "il": ("Israel", il),
    "ps": ("Palestine", ps),
    "eg": ("Egypt", eg),
    "ma": ("Morocco", ma),
    "ng": ("Nigeria", ng),
    "gh": ("Ghana", gh),
    "ke": ("Kenya", ke),
    "za": ("South Africa", za),
    "ae": ("United Arab Emirates", ae),
    "in": ("India", india),
    "pk": ("Pakistan", pk),
    "bd": ("Bangladesh", bd),
    "cn": ("China", cn),
    "jp": ("Japan", jp),
    "kr": ("South Korea", kr),
    "vn": ("Vietnam", vn),
    "th": ("Thailand", th),
    "my": ("Malaysia", my),
    "sg": ("Singapore", sg),
    "id": ("Indonesia", idn),
    "ph": ("Philippines", ph),
    "mx": ("Mexico", mx),
    "jm": ("Jamaica", jm),
    "co": ("Colombia", co),
    "ve": ("Venezuela", ve),
    "pe": ("Peru", pe),
    "br": ("Brazil", br),
    "ar": ("Argentina", ar),
    "cl": ("Chile", cl),
}

# Every banner that is not a country. The game tells countries apart by
# code length, so this guards the convention: banners never get a
# two-letter code, countries always do.
BANNERS = (
    "town", "wolf", "fox", "bear", "cat", "owl", "frog", "rabbit", "fish",
    "smiley", "pizza", "duck", "pirate", "checkered", "surrender", "donut",
    "mustache",
)  # fmt: skip
for _code in FLAGS:
    assert (_code in BANNERS) == (len(_code) != 2), _code


def pattern(code: str) -> np.ndarray:
    a = FLAGS[code][1]()
    assert a.shape == (H, W, 3), code
    return a
