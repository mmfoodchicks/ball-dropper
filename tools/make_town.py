#!/usr/bin/env python3
"""Town art: small voxel models rendered as 2:1 isometric pixel sprites.

Each building is modelled here from boxes, cylinders and stepped roofs,
then rendered the way a voxel tool would: lit tops, mid left walls, dark
right walls, soft contact shadows, a dark line wherever one surface passes
in front of another, and the cast's ink outline around the whole sprite.

Axes: x runs to the screen's lower right, y to its lower left, z up. The
two walls the camera sees are the +x face (right) and the +y face (left),
so doors and signs go on those. A town tile is TILE x TILE voxels; a 2x2
building stands on 16 x 16.

    python3 tools/make_town.py --export        # assets/town + town_art.gd
    python3 tools/make_town.py --tiers DIR     # every building in its looks
    python3 tools/make_town.py --decor DIR     # ornaments, statues, flags
    python3 tools/make_town.py --mockup DIR [--shot SHOT]   # night scene
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

TILE = 8
INK = (0x21, 0x1D, 0x2B)
INK_HEX = "211d2b"
LIGHT = (0xFF, 0xF1, 0xBD)

# Materials: a tuple of hex colours, picked per voxel by a hash so walls
# get a little grain. Repeats weight a colour.
STONE = ("4f5269", "4f5269", "565a72", "4a4c63")
STONE_L = ("6f7c90", "778599", "6a768a")
STONE_D = ("343144", "3a374b", "302d40")
BRICK = ("7a3b35", "6e342f", "83433a", "6a3230")
WOOD = ("77483c", "6e4337", "7d4e40")
WOOD_D = ("412e39", "4a3340", "3c2a35")
WOOD_L = ("a86543", "9c5d3e", "b06c48")
PLANK = ("8a5a3c", "94603f", "80523a")
THATCH = ("b07a3f", "a86543", "c08a48", "98603a", "b88242")
THATCH_D = ("6b4a3a", "5c3f34", "74503d")
ROOF_RED = ("752738", "7e2c3c", "6b2333", "86303f")
ROOF_TEAL = ("2f7a80", "358a8f", "2a6f75", "3c949a")
ROOF_SLATE = ("3b3850", "343144", "413e57")
ROOF_GREEN = ("4f8a4a", "5a9a52", "467c43", "5f9f55")
BANNER = ("9c3a6e", "a8427a", "8e3364")
PLASTER = ("c9b58f", "c2ad87", "cfbb95")
MOSS = ("3e6b48", "4a7a4f", "355e40")
DIRT = ("4a3b43", "453741", "503f46", "47393f")
FLAG = ("4f5269",)
COBBLE = ("565a72", "4f5269", "5e627a", "4a4c63")
BRASS = ("e59a4e", "d98e47")
GOLD = ("ffd575",)
IVORY = ("fff1bd", "efe0ae")
BONE = ("e8dcb0", "d8caa0", "f2e6bb")
STEEL = ("778599", "6f7c90")
IRON = ("343144", "2b2838")
RED = ("cc3f47", "b8363f")
ROPE = ("c2a57a", "b49870")
WHITE_CLOTH = ("f2efe6",)
# Light sources (emissive: never shaded, and they feed the glow layer).
WINDOW = ("ffd575", "ffc95e")
FIRE = ("ff7853", "ffb04a", "ffd575", "ff9a4a")
EMBER = ("ff7853", "cc3f47")
ORB = ("ffde50", "eac446", "fff859")
CORE = ("fff1bd", "fffcf3")


def rgb(h: str) -> tuple[int, int, int]:
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def mix(a, b, t: float) -> tuple[int, int, int]:
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vhash(x: int, y: int, z: int) -> int:
    h = (x * 73856093) ^ (y * 19349663) ^ (z * 83492791)
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFF


class Model:
    def __init__(self) -> None:
        self.v: dict[tuple[int, int, int], tuple[tuple[int, int, int], bool]] = {}
        # Painted cloth: voxel -> (pattern, u0, v0, axis). The pattern is an
        # (h, w, 3) array drawn at two pixels per voxel face; (u0, v0) is the
        # voxel's top-left pattern pixel and axis the (dx, dy) direction in
        # which the pattern's u grows (see render).
        self.decal: dict[tuple[int, int, int], tuple] = {}

    def put(self, x, y, z, mat, glow=False):
        if isinstance(mat, str):
            mat = (mat,)
        self.v[(x, y, z)] = (rgb(mat[vhash(x, y, z) % len(mat)]), glow)

    def paint(self, x, y, z, mat, glow=False):
        if (x, y, z) in self.v:
            self.put(x, y, z, mat, glow)

    def box(self, x0, y0, z0, x1, y1, z1, mat, glow=False):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                for z in range(min(z0, z1), max(z0, z1) + 1):
                    self.put(x, y, z, mat, glow)

    def paint_box(self, x0, y0, z0, x1, y1, z1, mat, glow=False):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                for z in range(min(z0, z1), max(z0, z1) + 1):
                    self.paint(x, y, z, mat, glow)

    def put_rgb(self, x, y, z, c, glow=False):
        self.v[(x, y, z)] = (c, glow)

    def face_y(self, x, z, mat, glow=False):
        """Recolour the voxel the camera sees first along +y at (x, z)."""
        ys = [y for (vx, y, vz) in self.v if vx == x and vz == z]
        if ys:
            self.put(x, max(ys), z, mat, glow)

    def face_x(self, y, z, mat, glow=False):
        xs = [x for (x, vy, vz) in self.v if vy == y and vz == z]
        if xs:
            self.put(max(xs), y, z, mat, glow)

    def carve(self, x0, y0, z0, x1, y1, z1):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                for z in range(min(z0, z1), max(z0, z1) + 1):
                    self.v.pop((x, y, z), None)

    def cyl(self, cx, cy, r, z0, z1, mat, glow=False):
        """A solid upright cylinder; (cx, cy) is a continuous centre."""
        for x in range(math.floor(cx - r) - 1, math.ceil(cx + r) + 1):
            for y in range(math.floor(cy - r) - 1, math.ceil(cy + r) + 1):
                if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                    for z in range(z0, z1 + 1):
                        self.put(x, y, z, mat, glow)

    def ball(self, cx, cy, cz, r, mat, glow=False):
        for x in range(math.floor(cx - r) - 1, math.ceil(cx + r) + 1):
            for y in range(math.floor(cy - r) - 1, math.ceil(cy + r) + 1):
                for z in range(math.floor(cz - r) - 1, math.ceil(cz + r) + 1):
                    d = (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 + (z + 0.5 - cz) ** 2
                    if d <= r * r:
                        self.put(x, y, z, mat, glow)

    def cone(self, cx, cy, r, z0, mat, shrink=1.0, rise=1):
        z = z0
        while r > 0.55:
            self.cyl(cx, cy, r, z, z + rise - 1, mat)
            r -= shrink
            z += rise
        return z

    def gable(self, x0, y0, x1, y1, z0, along, mat, fill=None, rise=1):
        """A stepped gable roof whose ridge runs along `along` ('x' or 'y').
        Each step is `rise` voxels tall. `fill` colours the gable ends, set
        back one voxel under the overhang."""
        k = 0
        while True:
            if along == "x":
                a0, a1, t0, t1 = y0 + k, y1 - k, x0, x1
            else:
                a0, a1, t0, t1 = x0 + k, x1 - k, y0, y1
            if a0 > a1:
                return z0 + k * rise
            for r in range(rise):
                z = z0 + k * rise + r
                for t in range(t0, t1 + 1):
                    for a in range(a0, a1 + 1):
                        x, y = (t, a) if along == "x" else (a, t)
                        if a in (a0, a1):
                            self.put(x, y, z, mat)
                        elif fill and t not in (t0, t1):
                            self.put(x, y, z, fill)
            k += 1

    def pyramid(self, x0, y0, x1, y1, z0, mat, rise=1):
        k = 0
        while x0 + k <= x1 - k and y0 + k <= y1 - k:
            for r in range(rise):
                self.box(x0 + k, y0 + k, z0 + k * rise + r, x1 - k, y1 - k, z0 + k * rise + r, mat)
            k += 1
        return z0 + k * rise

    def line(self, a, b, mat, glow=False):
        n = max(abs(b[i] - a[i]) for i in range(3))
        for s in range(n + 1):
            t = s / n if n else 0
            self.put(*(round(a[i] + (b[i] - a[i]) * t) for i in range(3)), mat, glow)

    def merge(self, other: "Model", dx=0, dy=0, dz=0):
        for (x, y, z), val in other.v.items():
            self.v[(x + dx, y + dy, z + dz)] = val
        for (x, y, z), val in other.decal.items():
            self.decal[(x + dx, y + dy, z + dz)] = val

    def cloth(self, x0, y, z0, pat, mat=WHITE_CLOTH):
        """A one-voxel-thick cloth along +x from (x0, y), bottom row at z0,
        painted with `pat` ((rows * 2, cols * 2, 3)) at two pixels per voxel
        face, its hoist (u = 0) at x0."""
        rows, cols = pat.shape[0] // 2, pat.shape[1] // 2
        for i in range(cols):
            for j in range(rows):
                p = (x0 + i, y, z0 + j)
                self.put(*p, mat)
                self.decal[p] = (pat, 2 * i, 2 * (rows - 1 - j), (1, 0))


# ------------------------------------------------------------------ render

# One voxel is a 4 x 4 pixel hexagon: top, left (+y) and right (+x) faces.
# These tile exactly at steps of (2, 1) along x, (-2, 1) along y and
# (0, -2) along z.
T_PIX = ((1, 0), (2, 0), (1, 1), (2, 1))
L_PIX = ((0, 1), (0, 2), (1, 2), (1, 3))
R_PIX = ((3, 1), (2, 2), (3, 2), (2, 3))


def iso(x, y, z):
    return (x - y) * 2, (x + y) - 2 * z


def _shade(m: Model, p, face: str, flat=False):
    x, y, z = p
    c, glow = m.v[p]
    v = m.v
    if flat and face == "T" and z == 0:
        return c  # pre-lit ground (see ground())
    if glow:
        if face == "T":
            return mix(c, LIGHT, 0.35)
        return c if face == "L" else mix(c, (0xCC, 0x3F, 0x47), 0.18)
    if face == "T":
        out = mix(c, LIGHT, 0.16)
        # Contact shadow where a wall rises beside this top.
        n = sum(((x + dx, y + dy, z + 1) in v) for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
        if n:
            out = mix(out, INK, min(0.34, 0.14 * n))
        return out
    if face == "L":
        out = c
        under = (x, y + 1, z + 1) in v or (x, y + 1, z + 2) in v
    else:
        out = mix(c, INK, 0.36)
        under = (x + 1, y, z + 1) in v or (x + 1, y, z + 2) in v
    if under:  # beneath an eave or ledge
        out = mix(out, INK, 0.3)
    return out


def _decal_colour(dec, face: str, dx: int, dy: int):
    """The painted colour of one face pixel of a cloth voxel. Each visible
    face is two pixels wide and two tall in pattern space: su picks the
    column along the cloth, sv the row."""
    pat, u0, v0, (ax, ay) = dec
    if face == "L":  # the +y face spans x
        su = dx if ax == 1 else 1 - dx if ax == -1 else (1 if ay == 1 else 0)
        sv = dy - 1 - dx
    elif face == "R":  # the +x face spans y
        su = 3 - dx if ay == 1 else dx - 2 if ay == -1 else (1 if ax == 1 else 0)
        sv = dy + dx - 4
    else:
        su, sv = 0, 0
    h, w = pat.shape[0], pat.shape[1]
    c = tuple(int(k) for k in pat[min(h - 1, v0 + max(0, min(1, sv))), min(w - 1, u0 + su)])
    if face == "T":
        return mix(c, LIGHT, 0.16)
    if face == "R":
        return mix(c, INK, 0.3)
    return c


def render(m: Model, outline=True, lines=True, pad=1, flat=False):
    """Returns (rgba image, glow image, anchor). The anchor is the pixel
    where world point (0, 0, 0) lands, for placing the sprite."""
    v = m.v
    pts = sorted(v, key=lambda p: (p[0] + p[1] + p[2], p[2]))
    sxs = [(x - y) * 2 for x, y, _ in pts]
    sys_ = [x + y - 2 * z for x, y, z in pts]
    minx = min(sxs) - 2 - pad
    miny = min(sys_) - 2 - pad
    w = max(sxs) + 2 + pad - minx
    h = max(sys_) + 2 + pad - miny
    col = np.zeros((h, w, 3), np.int32)
    alpha = np.zeros((h, w), bool)
    glow = np.zeros((h, w), bool)
    own: list[list] = [[None] * w for _ in range(h)]
    for p in pts:
        x, y, z = p
        ox = (x - y) * 2 - 2 - minx
        oy = x + y - 2 * z - 2 - miny
        is_glow = v[p][1]
        for face, pix, nb in (
            ("T", T_PIX, (x, y, z + 1)),
            ("L", L_PIX, (x, y + 1, z)),
            ("R", R_PIX, (x + 1, y, z)),
        ):
            if nb in v:
                continue
            c = _shade(m, p, face, flat)
            dec = m.decal.get(p)
            for dx, dy in pix:
                if dec is not None:
                    c = _decal_colour(dec, face, dx, dy)
                col[oy + dy, ox + dx] = c
                alpha[oy + dy, ox + dx] = True
                glow[oy + dy, ox + dx] = is_glow
                own[oy + dy][ox + dx] = p
    if lines:
        # Where a nearer surface passes in front of a farther one (the two
        # voxels do not touch), darken the nearer surface's edge pixel.
        dark = []
        for py in range(h):
            row = own[py]
            for px in range(w):
                p = row[px]
                if p is None:
                    continue
                d = p[0] + p[1] + p[2]
                for qx, qy in ((px + 1, py), (px - 1, py), (px, py + 1), (px, py - 1)):
                    if not (0 <= qx < w and 0 <= qy < h):
                        continue
                    q = own[qy][qx]
                    if q is None or q == p:
                        continue
                    if max(abs(p[0] - q[0]), abs(p[1] - q[1]), abs(p[2] - q[2])) <= 1:
                        continue
                    if q[0] + q[1] + q[2] < d:
                        dark.append((px, py, glow[py, px]))
                        break
        for px, py, g in dark:
            col[py, px] = mix(col[py, px], INK, 0.28 if g else 0.5)
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = col
    img[..., 3] = alpha * 255
    if outline:
        a = alpha
        ring = np.zeros_like(a)
        ring[1:, :] |= a[:-1, :]
        ring[:-1, :] |= a[1:, :]
        ring[:, 1:] |= a[:, :-1]
        ring[:, :-1] |= a[:, 1:]
        ring &= ~a
        img[ring, :3] = INK
        img[ring, 3] = 255
    gl = np.zeros((h, w, 4), np.uint8)
    gl[glow, :3] = col[glow]
    gl[glow, 3] = 255
    return Image.fromarray(img, "RGBA"), Image.fromarray(gl, "RGBA"), (-minx, -miny)


# ------------------------------------------------------------- buildings
# Every 2x2 building stands on x, y in 0..15 and the 3x3 Lantern on 0..23.
# z = 0 is the plot the building sits on.


def plot(m: Model, n: int, mat, inset=1):
    m.box(inset, inset, 0, n - 1 - inset, n - 1 - inset, 0, mat)


def hearth(tier: int = 2) -> Model:
    """The Hearth: a round stone cottage under a thatch cone, a fat chimney
    at the back and the fire showing through the open door. Tier 1 is a
    humble hut; tier 3 adds a stone footing, a red-tiled roof, a round
    annex with its own chimney and a banner."""
    m = Model()
    plot(m, 16, DIRT)
    r, wall = (4.6, 5) if tier == 1 else (5.7, 7)
    if tier >= 3:
        m.cyl(7.5, 7.5, r + 0.6, 1, 2, STONE_L)
    m.cyl(7.5, 7.5, r, 1, wall, STONE)
    m.cyl(7.5, 7.5, r, 1, 1, STONE_D)
    # The open door on the left (+y) wall, red-framed, firelight inside.
    for x in range(5, 10):
        for z in range(1, 6 if tier > 1 else 5):
            m.face_y(x, z, RED)
    for x in range(6, 9):
        for z in range(1, 5 if tier > 1 else 4):
            m.face_y(x, z, FIRE if z < 3 else WINDOW, True)
    m.face_y(7, 1, CORE, True)
    if tier > 1:
        for y in (5, 6, 9, 10):
            for z in (4, 5):
                m.face_x(y, z, WINDOW, True)
    m.box(6, 13, 0, 8, 14, 0, STONE_L)
    # The roof: thatch, or red tiles at tier 3, with a dark lip.
    roof = ROOF_RED if tier >= 3 else THATCH
    m.cyl(7.5, 7.5, r + 1.3, wall + 1, wall + 1, THATCH_D if tier < 3 else STONE_D)
    top = m.cone(7.5, 7.5, r + 0.7, wall + 2, roof, shrink=0.75)
    if tier >= 3:
        m.box(7, 7, top, 8, 8, top + 1, BRASS)
    # The chimney, back left, embers on top and a curl of smoke.
    ch = wall + 10
    m.box(2, 3, 4, 4, 5, ch, STONE_L)
    m.box(2, 3, ch, 4, 5, ch, STONE_D)
    m.box(3, 4, ch, 3, 4, ch, EMBER, True)
    for i, (dx, dy, dz) in enumerate(((0, 0, 2), (-1, 0, 4), (-1, -1, 6))):
        m.put(3 + dx, 4 + dy, ch + dz, ("5a5d75", "4f5269")[i % 2])
    # A log pile on the right and a pot by the door.
    for x in range(11, 15):
        m.put(x, 13, 1, WOOD_L)
        m.put(x, 14, 1, WOOD)
        if x % 2:
            m.put(x, 13, 2, WOOD)
    m.cyl(3.5, 12.5, 1.2, 1, 2, IRON)
    m.put(3, 12, 2, FIRE, True)
    if tier >= 3:
        # A round annex at the back right with its own red cone and smoke.
        m.cyl(12.0, 3.5, 2.6, 1, 8, STONE)
        m.face_x(3, 5, WINDOW, True)
        m.face_x(4, 5, WINDOW, True)
        m.cone(12.0, 3.5, 3.4, 9, ROOF_RED, shrink=0.8)
        # A red banner on a pole by the door.
        m.box(10, 14, 1, 10, 14, 11, WOOD_D)
        m.box(10, 13, 7, 10, 13, 10, RED)
        m.box(10, 12, 8, 10, 12, 10, RED)
    return m


def _anvil_yard(m: Model, ore=True) -> None:
    """An anvil on a stump with a glowing blade, a quench barrel, ore."""
    m.box(11, 9, 1, 12, 10, 2, WOOD)
    m.box(10, 9, 3, 13, 10, 3, IRON)
    m.box(11, 9, 4, 12, 10, 4, STEEL)
    m.put(13, 9, 4, STEEL)
    m.box(10, 10, 5, 13, 10, 5, FIRE, True)
    m.cyl(12.5, 4.5, 1.6, 1, 3, WOOD)
    m.cyl(12.5, 4.5, 1.0, 3, 3, ("3a5a78",))
    if ore:
        m.box(10, 13, 1, 12, 14, 1, ("5a5d75", "6f7c90", "e59a4e"))
        m.put(11, 13, 2, ("6f7c90",))


def forge(tier: int = 2) -> Model:
    """The Forge: a tall stone smithy under a slate shed roof, open at the
    front, the furnace roaring inside and a hot blade on the anvil. Tier 1
    is a squat open smithy under a thatch lean-to; tier 3 adds a second
    chimney, a brass-trimmed roof, a red banner and a grindstone."""
    m = Model()
    plot(m, 16, COBBLE)
    if tier == 1:
        # One back wall, a squat furnace, a lean-to on two posts.
        m.box(1, 1, 1, 2, 13, 6, STONE)
        m.box(3, 3, 1, 5, 7, 4, BRICK)
        m.paint_box(5, 4, 1, 5, 6, 3, FIRE, True)
        m.paint_box(5, 5, 2, 5, 5, 2, CORE, True)
        for y in (2, 12):
            m.box(8, y, 1, 8, y, 6, WOOD_D)
        for x in range(0, 10):
            z = 10 - x // 3
            m.box(x, 0, z, x, 14, z, THATCH)
        m.box(9, 0, 7, 9, 14, 7, THATCH_D)
        m.box(3, 3, 5, 4, 4, 14, BRICK)
        m.box(3, 3, 14, 4, 4, 14, STONE_D)
        m.put(3, 4, 14, EMBER, True)
        m.put(4, 3, 16, EMBER, True)
        _anvil_yard(m)
        return m
    # Back walls (the far x and far y sides), tall.
    m.box(1, 1, 1, 8, 2, 10, STONE)
    m.box(1, 1, 1, 2, 14, 10, STONE)
    # Posts holding the front of the roof.
    for y in (3, 13):
        m.box(8, y, 1, 8, y, 9, WOOD_D)
    # The furnace: a brick block with a big fire mouth on its right face.
    m.box(3, 3, 1, 6, 8, 6, BRICK)
    m.paint_box(6, 4, 1, 6, 7, 4, FIRE, True)
    m.paint_box(6, 5, 2, 6, 6, 3, CORE, True)
    m.paint_box(3, 8, 1, 6, 8, 4, BRICK)
    # Bellows and a tool rack on the back wall.
    m.box(3, 10, 1, 4, 11, 2, WOOD)
    m.box(3, 9, 4, 3, 12, 4, WOOD_D)
    for y in (10, 12):
        m.box(3, y, 5, 3, y, 7, STEEL)
    # The shed roof: high at the back, falling to the front posts.
    for x in range(0, 10):
        z = 14 - x // 2
        m.box(x, 0, z, x, 15, z, ROOF_SLATE)
    # A tall brick chimney out of the furnace, through the roof.
    m.box(3, 3, 7, 5, 5, 22, BRICK)
    m.box(2, 2, 22, 6, 6, 22, STONE_D)
    m.put(4, 4, 22, EMBER, True)
    m.put(4, 4, 24, EMBER, True)
    m.put(5, 3, 25, FIRE, True)
    m.put(3, 4, 27, EMBER, True)
    _anvil_yard(m, ore=tier < 3)
    if tier >= 3:
        # Brass along the roof's high edge, a second chimney, a red banner
        # on the front post and a grindstone wheel in the yard.
        m.box(0, 0, 15, 0, 15, 15, BRASS)
        m.box(6, 11, 9, 7, 12, 21, BRICK)
        m.box(5, 10, 19, 8, 13, 19, BRASS)
        m.box(5, 10, 21, 8, 13, 21, STONE_D)
        m.put(6, 12, 21, EMBER, True)
        m.put(7, 11, 23, EMBER, True)
        m.box(9, 3, 4, 9, 3, 9, RED)
        m.box(9, 4, 5, 9, 4, 9, RED)
        m.put(9, 4, 4, GOLD)
        for dx in range(-3, 4):
            for dz in range(-3, 4):
                d = math.hypot(dx, dz)
                if d <= 3.2:
                    m.put(11 + dx, 13, 4 + dz, STONE_L if d > 2.2 else STONE)
        m.box(11, 12, 4, 11, 14, 4, WOOD_D)
        m.box(11, 14, 1, 11, 14, 3, WOOD_D)
    return m


def orb_cellar(tier: int = 2) -> Model:
    """The Orb Cellar: a mossy stone vault dug into the ground, its arch
    glowing from the hoard below, a great orb held up on its crown. Tier 1
    is an earth mound with a timber door and a small orb on a post; tier 3
    rings the great orb in brass and flanks the door with orb lamps."""
    m = Model()
    plot(m, 16, DIRT)
    if tier == 1:
        for x in range(2, 14):
            for y in range(2, 14):
                for z in range(1, 7):
                    d = (x + 0.5 - 7.5) ** 2 + (y + 0.5 - 7.5) ** 2 + ((z - 0.5) * 1.05) ** 2
                    if d <= 5.4**2:
                        m.put(x, y, z, MOSS if z >= 4 and vhash(x, y, z) % 3 else DIRT)
        m.box(5, 11, 1, 10, 13, 5, WOOD_D)
        m.carve(6, 11, 1, 9, 13, 4)
        m.box(6, 10, 1, 9, 10, 4, ("211d2b",))
        m.box(6, 11, 1, 9, 11, 2, ORB, True)
        m.box(6, 12, 1, 9, 12, 1, WINDOW, True)
        m.box(6, 14, 0, 9, 15, 0, PLANK)
        m.box(7, 7, 6, 8, 8, 8, WOOD_D)
        m.ball(7.5, 7.5, 10.3, 1.9, ORB, True)
        m.cyl(13.0, 4.0, 1.6, 1, 3, WOOD)
        m.cyl(13.0, 4.0, 1.2, 4, 4, ORB, True)
        return m
    for x in range(1, 15):
        for y in range(1, 15):
            for z in range(1, 10):
                d = (x + 0.5 - 7.5) ** 2 + (y + 0.5 - 7.5) ** 2 + ((z - 0.5) * 0.8) ** 2
                if d <= 6.3**2:
                    moss = z >= 5 and vhash(x, y, z) % 5 < 2
                    m.put(x, y, z, MOSS if moss else STONE)
    # A stone portal on the left (+y) side, stairs down into the glow.
    m.box(5, 12, 1, 10, 14, 6, STONE_L)
    m.box(5, 12, 6, 10, 14, 6, STONE_D)
    m.carve(6, 12, 1, 9, 14, 4)
    m.carve(7, 12, 5, 8, 14, 5)
    m.box(6, 11, 1, 9, 11, 5, ("211d2b",))
    for i, z in enumerate((1, 2, 3)):
        m.box(6, 12 - i, z, 9, 12 - i, z, ORB if i else WINDOW, True)
    m.box(6, 14, 0, 9, 15, 0, COBBLE)
    # The crown: a brass cradle holding the great orb.
    m.box(5, 5, 10, 10, 10, 10, STONE_D)
    m.box(5, 5, 11, 10, 10, 11, BRASS)
    m.carve(6, 6, 11, 9, 9, 11)
    m.ball(7.5, 7.5, 14.0, 3.4 if tier >= 3 else 3.1, ORB, True)
    if tier >= 3:
        # A brass ring around the orb's middle, held by four struts.
        for x in range(1, 15):
            for y in range(1, 15):
                d = math.hypot(x + 0.5 - 7.5, y + 0.5 - 7.5)
                if 4.3 <= d <= 5.2:
                    m.put(x, y, 14, BRASS)
        for x, y in ((3, 7), (12, 8), (7, 3), (8, 12)):
            m.box(x, y, 11, x, y, 13, IRON)
        # Orb lamps either side of the portal, gold spilling out the door.
        for x in (3, 12):
            m.box(x, 13, 1, x, 13, 7, STONE_L)
            m.box(x, 13, 8, x, 13, 8, BRASS)
            m.ball(x + 0.5, 13.5, 9.6, 1.2, ORB, True)
        for x, y in ((6, 15), (7, 15), (8, 14), (9, 15), (7, 14)):
            m.put(x, y, 1, GOLD)
    # Barrels and a crate of orbs by the door.
    m.cyl(13.0, 4.0, 1.6, 1, 3, WOOD)
    m.paint_box(11, 2, 2, 15, 6, 2, WOOD_D)
    m.cyl(13.0, 4.0, 1.2, 4, 4, ORB, True)
    m.box(12, 9, 1, 14, 11, 2, PLANK)
    m.box(12, 9, 3, 14, 11, 3, ORB, True)
    m.put(13, 10, 4, ORB, True)
    return m


def _target(m: Model, x: int, y: int, z: int) -> None:
    for dz in range(-2, 3):
        for dx in range(-2, 3):
            r = math.hypot(dx, dz)
            if r <= 2.4:
                c = GOLD if r < 0.7 else RED if r < 1.6 else IVORY
                m.put(x + dx, y, z + dz, c)
    m.box(x - 1, y, 1, x - 1, y, z - 3, WOOD_D)
    m.box(x + 1, y, 1, x + 1, y, z - 3, WOOD_D)


def _rifle_rack(m: Model, x: int, ys) -> None:
    m.box(x, min(ys) - 1, 4, x, max(ys) + 1, 4, WOOD_D)
    for y in ys:
        m.box(x, y, 1, x, y, 2, WOOD_L)
        m.box(x, y, 3, x, y, 5, STEEL)


def gunsmith(tier: int = 2) -> Model:
    """The Gunsmith: a narrow two-storey half-timbered workshop with a
    steep teal roof, a hanging sign and a target in the yard. Tier 1 is a
    one-storey stone shop; tier 3 adds a round corner turret under a teal
    cone, an awning and a second target."""
    m = Model()
    plot(m, 16, COBBLE)
    if tier == 1:
        m.box(3, 3, 1, 11, 10, 6, STONE)
        m.paint_box(3, 10, 1, 11, 10, 1, STONE_D)
        m.paint_box(5, 10, 3, 8, 10, 4, WINDOW, True)
        m.paint_box(11, 5, 1, 11, 7, 4, WOOD_D)
        m.gable(2, 2, 12, 11, 7, "y", ROOF_TEAL, fill=STONE)
        m.box(12, 9, 6, 13, 9, 6, IRON)
        m.box(13, 7, 4, 13, 11, 4, BRASS)
        _rifle_rack(m, 12, (3, 8))
        _target(m, 13, 14, 5)
        return m
    m.box(3, 3, 1, 11, 10, 5, STONE)
    # The jettied upper floor, plaster between dark timbers.
    m.box(2, 2, 6, 12, 11, 11, PLASTER)
    for x in (2, 7, 12):
        m.paint_box(x, 11, 6, x, 11, 11, WOOD_D)
    for y in (2, 6, 11):
        m.paint_box(12, y, 6, 12, y, 11, WOOD_D)
    m.paint_box(2, 11, 6, 12, 11, 6, WOOD_D)
    m.paint_box(12, 2, 6, 12, 11, 6, WOOD_D)
    m.paint_box(2, 11, 11, 12, 11, 11, WOOD_D)
    m.paint_box(12, 2, 11, 12, 11, 11, WOOD_D)
    for i in range(4):
        m.paint(3 + i, 11, 7 + i, WOOD_D)
        m.paint(12, 10 - i, 7 + i, WOOD_D)
    # Windows: two upstairs, a shop front below.
    m.paint_box(9, 11, 8, 10, 11, 9, WINDOW, True)
    m.paint_box(12, 3, 8, 12, 4, 9, WINDOW, True)
    m.paint_box(12, 8, 8, 12, 9, 9, WINDOW, True)
    m.paint_box(5, 10, 2, 8, 10, 4, WINDOW, True)
    m.box(4, 11, 1, 9, 11, 1, WOOD)
    m.paint_box(11, 5, 1, 11, 7, 4, WOOD_D)
    # The roof: ridge along y, steep, with plaster gable ends.
    m.gable(1, 1, 13, 12, 12, "y", ROOF_TEAL, fill=PLASTER)
    m.paint_box(7, 12, 14, 7, 12, 15, WINDOW, True)
    if tier >= 3:
        # A round turret on the back corner, under a tall teal cone.
        m.cyl(2.5, 2.5, 2.6, 1, 18, STONE)
        m.face_x(2, 14, WINDOW, True)
        m.face_x(3, 14, WINDOW, True)
        m.face_y(2, 9, WINDOW, True)
        m.cyl(2.5, 2.5, 3.2, 19, 19, BRASS)
        top = m.cone(2.5, 2.5, 3.0, 20, ROOF_TEAL, shrink=0.6)
        m.box(2, 2, top, 2, 2, top + 2, BRASS)
        # A teal awning over the shop front.
        m.box(4, 12, 5, 9, 12, 5, ROOF_TEAL)
        m.box(4, 13, 4, 9, 13, 4, ROOF_TEAL)
    else:
        # A chimney.
        m.box(3, 4, 14, 4, 5, 19, BRICK)
    # A weathervane.
    m.put(7, 6, 19, IRON)
    m.put(7, 6, 20, IRON)
    m.box(6, 6, 21, 8, 6, 21, BRASS)
    # The sign: a brass rifle hung from a bracket off the right wall.
    m.box(13, 9, 10, 14, 9, 10, IRON)
    m.box(14, 5, 8, 14, 11, 8, BRASS)
    m.box(14, 11, 7, 14, 12, 8, WOOD_L)
    m.put(14, 9, 9, IRON)
    # A rack of rifles against the shop's right wall, targets in the yard.
    _rifle_rack(m, 12, (4, 6, 8))
    _target(m, 13, 14, 5)
    if tier >= 3:
        _target(m, 13, 2, 5)
        m.cyl(1.5, 13.5, 1.3, 1, 3, WOOD)
        m.cyl(1.5, 13.5, 1.3, 2, 2, RED)
    else:
        m.box(1, 13, 1, 2, 14, 2, PLANK)
    return m


HIDE = ("a86543", "9c5d3e", "b07a3f", "94603f")


def _antlers(m: Model, x: int, y0: int, z0: int, big=True) -> None:
    """A pair of antlers facing +x, spread along y from y0 and y0 + 1."""
    beam = ((1, 0), (2, 1), (3, 2), (4, 3), (5, 4), (5, 5), (6, 6), (6, 7))
    tines = ((3, 3), (3, 4), (4, 5), (4, 6), (7, 8), (2, 2))
    if not big:
        beam = ((1, 0), (2, 1), (3, 2), (3, 3), (4, 4))
        tines = ((2, 2), (2, 3), (5, 5))
    for side, base in ((-1, y0), (1, y0 + 1)):
        for dy, dz in beam + tines:
            m.put(x, base + side * dy, z0 + dz, BONE)


def hunters_hall(tier: int = 2) -> Model:
    """Hunters' Hall: a low log longhouse under a steep dark roof, its
    beams crossed above the ridge and great horns over the door. Tier 1
    is a hide tent with antlers on a pole and a campfire; tier 3 adds a
    stone footing, horns on both gables, a totem and a smoke lantern."""
    m = Model()
    plot(m, 16, DIRT)
    if tier == 1:
        m.gable(2, 4, 11, 11, 1, "x", HIDE, fill=HIDE, rise=2)
        m.box(2, 7, 1, 2, 8, 9, WOOD_D)
        m.box(11, 7, 1, 11, 8, 9, WOOD_D)
        m.paint_box(10, 6, 1, 10, 9, 5, WOOD_D)
        m.paint_box(10, 7, 1, 10, 8, 3, FIRE, True)
        m.box(14, 7, 1, 14, 7, 8, WOOD_D)
        _antlers(m, 14, 6, 8, big=False)
        m.box(12, 12, 1, 14, 14, 1, STONE_D)
        m.put(13, 13, 1, EMBER, True)
        m.box(13, 13, 2, 13, 13, 3, FIRE, True)
        m.box(4, 13, 1, 4, 13, 4, WOOD_D)
        m.box(8, 13, 1, 8, 13, 4, WOOD_D)
        m.box(4, 13, 4, 8, 13, 4, WOOD)
        m.box(5, 13, 2, 7, 13, 3, ("bbcad2", "e8dcb0"))
        return m
    if tier >= 3:
        m.box(0, 3, 1, 14, 12, 1, STONE_L)
    for z in range(1, 6):
        m.box(1, 4, z, 13, 11, z, WOOD if z % 2 else WOOD_D)
    m.box(1, 4, 1, 13, 11, 1, STONE_D)
    # The steep roof: ridge along x, two voxels up per step.
    m.gable(0, 3, 14, 12, 6, "x", THATCH_D, fill=WOOD, rise=2)
    # Great antlers over the door, torches either side.
    m.paint_box(13, 6, 1, 13, 9, 4, WOOD_D)
    m.paint_box(13, 7, 1, 13, 8, 3, FIRE, True)
    for y in (4, 11):
        m.box(14, y, 1, 14, y, 4, WOOD_D)
        m.put(14, y, 5, FIRE, True)
    m.box(14, 7, 7, 15, 8, 8, BONE)
    _antlers(m, 15, 7, 8)
    # Purple banners on the long left wall, a rack of pelts in front.
    for x in (3, 10):
        m.paint_box(x, 11, 2, x + 1, 11, 5, BANNER)
    if tier >= 3:
        m.paint_box(6, 11, 2, 7, 11, 5, BANNER)
        # Horns on the back gable too, and a lit smoke lantern on the ridge.
        _antlers(m, 0, 7, 16, big=False)
        m.box(6, 7, 15, 8, 8, 17, WOOD_D)
        m.paint_box(6, 8, 16, 8, 8, 16, FIRE, True)
        m.box(6, 7, 18, 8, 8, 18, THATCH_D)
        # A carved totem with a skull at the front corner.
        for z in range(1, 13):
            m.put(14, 14, z, (WOOD_D, WOOD_L, RED, WOOD_D)[(z // 3) % 4])
        m.box(14, 14, 13, 14, 14, 14, BONE)
        m.put(14, 15, 13, ("211d2b",))
        m.put(13, 14, 15, BONE)
        m.put(15, 14, 15, BONE)
    m.box(4, 13, 1, 4, 13, 5, WOOD_D)
    m.box(9, 13, 1, 9, 13, 5, WOOD_D)
    m.box(4, 13, 5, 9, 13, 5, WOOD)
    m.box(5, 13, 2, 6, 13, 4, ("a86543", "77483c"))
    m.box(7, 13, 3, 8, 13, 4, ("bbcad2", "e8dcb0"))
    return m


def scout_lodge(tier: int = 2) -> Model:
    """The Scout Lodge: a tall timber watchtower on braced stilts, a
    lookout with a lamp, a green roof and a pennant on top. Tier 1 is a
    low lookout platform with a flag; tier 3 adds a balcony halfway up, a
    long red banner and a lit signal lamp on a brass spire."""
    m = Model()
    plot(m, 16, DIRT, inset=3)
    if tier == 1:
        m.box(4, 4, 1, 11, 11, 1, STONE_D)
        for x, y in ((4, 4), (11, 4), (4, 11), (11, 11)):
            m.box(x, y, 1, x, y, 7, WOOD_D)
        for i in range(5):
            m.put(11, 5 + i, 2 + i, WOOD)
            m.put(5 + i, 11, 2 + i, WOOD)
        for z in range(1, 9):
            m.put(6, 12, z, WOOD_L)
            m.put(9, 12, z, WOOD_L)
            if z % 2 == 0:
                m.box(7, 12, z, 8, 12, z, PLANK)
        m.box(3, 3, 8, 12, 12, 8, PLANK)
        for x, y in ((3, 3), (12, 3), (3, 12), (12, 12)):
            m.box(x, y, 9, x, y, 10, WOOD_D)
        m.box(12, 3, 10, 12, 12, 10, WOOD)
        m.box(3, 12, 10, 12, 12, 10, WOOD)
        m.box(4, 4, 9, 4, 4, 19, WOOD_D)
        for i in range(4):
            m.box(4, 5 + i, 19 - i // 2, 4, 5 + i, 19, RED)
        m.box(8, 8, 9, 9, 9, 9, WINDOW, True)
        return m
    m.box(4, 4, 1, 11, 11, 1, STONE_D)
    for x, y in ((4, 4), (11, 4), (4, 11), (11, 11)):
        m.box(x, y, 1, x, y, 14, WOOD_D)
    # Cross braces on the two faces the camera sees.
    for i in range(8):
        m.put(11, 4 + i, 3 + i, WOOD)
        m.put(11, 11 - i, 3 + i, WOOD)
        m.put(4 + i, 11, 3 + i, WOOD)
        m.put(11 - i, 11, 3 + i, WOOD)
    # A ladder up the left (+y) side.
    for z in range(1, 15):
        m.put(6, 12, z, WOOD_L)
        m.put(9, 12, z, WOOD_L)
        if z % 2 == 0:
            m.box(7, 12, z, 8, 12, z, PLANK)
    # The lookout: a plank floor, a rail, corner posts, a lamp.
    m.box(3, 3, 15, 12, 12, 15, PLANK)
    for x, y in ((3, 3), (12, 3), (3, 12), (12, 12)):
        m.box(x, y, 16, x, y, 19, WOOD_D)
    m.box(12, 3, 17, 12, 12, 17, WOOD)
    m.box(3, 12, 17, 12, 12, 17, WOOD)
    m.box(7, 7, 16, 8, 8, 17, WINDOW, True)
    m.box(7, 7, 18, 8, 8, 18, IRON)
    # A small brass spyglass on the rail.
    m.box(12, 9, 18, 14, 9, 18, BRASS)
    # The roof and the pennant.
    top = m.pyramid(2, 2, 13, 13, 20, ROOF_GREEN)
    if tier >= 3:
        # A balcony halfway up, a long banner and a signal lamp on a spire.
        m.box(3, 3, 8, 12, 12, 8, PLANK)
        m.box(12, 3, 9, 12, 12, 9, WOOD)
        m.box(3, 12, 9, 12, 12, 9, WOOD)
        m.box(12, 6, 9, 12, 9, 14, RED)
        m.box(12, 7, 10, 12, 8, 11, GOLD)
        m.box(7, 7, top, 8, 8, top, BRASS)
        m.box(7, 7, top + 1, 8, 8, top + 2, WINDOW, True)
        m.box(7, 7, top + 3, 8, 8, top + 3, BRASS)
        m.box(7, 7, top + 4, 7, 7, top + 9, WOOD_D)
        for i in range(6):
            m.box(7, 8 + i, top + 9 - i // 2, 7, 8 + i, top + 9, RED)
        return m
    m.box(7, 7, top, 7, 7, top + 5, WOOD_D)
    for i in range(4):
        m.box(7, 8 + i, top + 5 - i // 2, 7, 8 + i, top + 5, RED)
    return m


def lantern(look: int = 2) -> Model:
    """The Lantern: a stepped stone plinth, a pillar, and an iron cage
    holding the last piece of the old sun. Five looks (Lantern levels 1-2,
    3-4, 5-6, 7-8, 9-10): it grows taller, gains plinth steps, braziers
    and lamp tiers, and its flame goes from amber to white-gold."""
    m = Model()
    steps = min(3, look)
    for i in range(steps):
        m.box(i * 2, i * 2, i * 2, 23 - i * 2, 23 - i * 2, i * 2 + 1, (STONE_D, STONE, STONE_L)[i])
    base = steps * 2
    # Braziers on the plinth corners that face the camera.
    if look >= 3:
        lo, hi = steps * 2 - 1, 24 - steps * 2
        for x, y in ((hi, lo), (lo, hi), (hi, hi)):
            m.box(x, y, base, x, y, base + 1, IRON)
            m.put(x, y, base + 2, FIRE, True)
    half = 3 if look == 1 else 4 if look < 4 else 5
    lo, hi = 12 - half, 11 + half
    pillar = (4, 7, 8, 10, 12)[look - 1]
    m.box(lo + 1, lo + 1, base, hi - 1, hi - 1, base + pillar, STONE)
    m.box(lo + 1, lo + 1, base, hi - 1, hi - 1, base, STONE_L)
    z = base + pillar
    m.box(lo, lo, z, hi, hi, z, BRASS if look > 1 else IRON)
    flame = (FIRE, WINDOW, WINDOW, GOLD, CORE)[look - 1]
    core = (WINDOW, CORE, CORE, CORE, ("fffcf3",))[look - 1]
    tiers = 1 if look < 4 else 2
    for t in range(tiers):
        h = (8, 10, 12, 10, 11)[look - 1]
        z0 = z + 1
        m.box(lo, lo, z0, hi, hi, z0, IRON)
        m.box(lo + 1, lo + 1, z0 + 1, hi - 1, hi - 1, z0 + h, flame, True)
        m.box(lo + 2, lo + 2, z0 + 3, hi - 2, hi - 2, z0 + h - 2, core, True)
        for x, y in ((lo, lo), (hi, lo), (lo, hi), (hi, hi)):
            m.box(x, y, z0 + 1, x, y, z0 + h + 1, IRON)
        for zz in (z0 + 1, z0 + h // 2 + 1, z0 + h):
            for i in range(lo, hi + 1):
                m.put(i, hi, zz, IRON)
                m.put(hi, i, zz, IRON)
        if look > 1:
            for i in range(lo, hi + 1):
                m.put(i, hi, z0 + h // 2 + 1, BRASS)
                m.put(hi, i, z0 + h // 2 + 1, BRASS)
        z = z0 + h + 1
        m.box(lo - 1, lo - 1, z, hi + 1, hi + 1, z, BRASS if look > 1 else IRON)
        if t < tiers - 1:
            lo, hi = lo + 1, hi - 1
    top = m.pyramid(lo, lo, hi, hi, z + 1, IRON)
    m.box(11, 11, top, 12, 12, top + 1, BRASS)
    m.box(11, 11, top + 3, 12, 12, top + 3, BRASS)
    m.put(11, 12, top + 2, BRASS)
    m.put(12, 11, top + 2, BRASS)
    if look >= 5:
        # A crown of sun rays above the finial.
        for dx, dy in ((-3, 0), (3, 0), (0, -3), (0, 3), (-2, -2), (2, 2), (2, -2), (-2, 2)):
            m.put(11 + (dx > 0) + dx, 11 + (dy > 0) + dy, top + 2, GOLD, True)
        m.box(11, 11, top + 4, 12, 12, top + 5, CORE, True)
    if look >= 4:
        # Banners hanging from the brass band on the two faces we see.
        for y in (lo, hi - 1):
            m.box(hi + 1, y, base + pillar - 4, hi + 1, y, base + pillar - 1, RED)
        for x in (lo, hi - 1):
            m.box(x, hi + 1, base + pillar - 4, x, hi + 1, base + pillar - 1, RED)
    return m


def foundation() -> Model:
    """A building plot before its first level: stakes, a rope, planks."""
    m = Model()
    plot(m, 16, DIRT)
    for x, y in ((2, 2), (13, 2), (2, 13), (13, 13)):
        m.box(x, y, 1, x, y, 3, WOOD_D)
    for i in range(3, 13):
        for x, y in ((i, 2), (i, 13), (2, i), (13, i)):
            m.put(x, y, 2, ROPE)
    m.box(5, 5, 1, 10, 6, 1, PLANK)
    m.box(5, 5, 2, 9, 6, 2, PLANK)
    m.box(9, 9, 1, 11, 10, 1, STONE)
    m.put(10, 9, 2, STONE)
    return m


def lamp_post() -> Model:
    m = Model()
    m.box(3, 3, 0, 4, 4, 0, STONE_D)
    m.box(3, 3, 1, 3, 3, 9, IRON)
    m.box(2, 2, 10, 4, 4, 12, WINDOW, True)
    m.box(2, 2, 13, 4, 4, 13, IRON)
    return m


# ------------------------------------------------------------- decorations
# Ornaments stand on one 8 x 8 cell (the fountain on 16 x 16); statues on a
# 2x2 plot like buildings. Each faces +y (bottom left) as built.

BUSH = ("3e6b48", "4a7a4f", "355e40", "56885a")
WATER = ("3a6ea5", "4479b2", "3466a0")
ARCANE = ("b48cff", "9d6bff", "c7a6ff")
FIG_STONE = ("9aa3b5", "8f98ab", "a4adbf")
FIG_STONE_D = ("6f7c90", "6a768a")
BRONZE = ("b0723a", "a3672f", "bb7d44")
BRONZE_D = ("7a4a2a", "6e4226")
FIG_GOLD = ("ffd575", "f2c75e", "ffe08a")
FIG_GOLD_D = ("e59a4e", "d98e47")
PURPLE = ("6b3fa0", "7a4ab0", "5f3790")


def flag_pole(code: str) -> Model:
    """A flag on a pole: a 7 x 5 voxel cloth painted with the country's
    14 x 10 pattern (tools/town_flags.py), its hoist at the pole."""
    from town_flags import pattern

    m = Model()
    m.box(0, 3, 0, 1, 5, 0, STONE)
    m.box(0, 4, 1, 1, 4, 1, STONE_L)
    m.box(0, 4, 1, 0, 4, 17, IRON)
    m.put(0, 4, 18, GOLD)
    m.cloth(1, 4, 12, pattern(code))
    return m


def banner_pole() -> Model:
    """A tall purple banner hanging from a crossbar, a gold sun on it."""
    pat = np.zeros((18, 10, 3), np.uint8)
    pat[:, :] = rgb(PURPLE[0])
    pat[:, 0] = pat[:, 9] = rgb(PURPLE[2])
    for y, x0, x1 in ((4, 4, 5), (5, 3, 6), (6, 3, 6), (7, 4, 5)):
        pat[y, x0 : x1 + 1] = rgb(GOLD[0])
    for x, y in ((4, 2), (5, 2), (2, 5), (7, 5), (4, 9), (5, 9)):
        pat[y, x] = rgb(GOLD[0])
    for x in range(10):
        pat[16 + (x % 2), x] = rgb(GOLD[0])
        pat[17, x] = rgb(GOLD[0]) if x % 2 == 0 else pat[17, x]
    m = Model()
    m.box(0, 3, 0, 1, 5, 0, STONE)
    m.box(0, 4, 1, 0, 4, 17, WOOD_D)
    m.box(0, 4, 16, 6, 4, 16, WOOD_D)
    m.put(6, 4, 17, BRASS)
    m.cloth(1, 4, 7, pat)
    return m


def shrub() -> Model:
    m = Model()
    m.box(1, 1, 0, 6, 6, 0, DIRT)
    m.ball(3.4, 3.6, 2.4, 2.8, BUSH)
    m.ball(5.4, 5.2, 1.6, 1.6, BUSH)
    m.ball(2.2, 5.6, 1.4, 1.3, BUSH)
    for p in [p for p in m.v if p[2] < 1 and m.v[p][0] != rgb(DIRT[vhash(*p) % len(DIRT)])]:
        m.v.pop(p)
    m.box(1, 1, 0, 6, 6, 0, DIRT)
    return m


def bench() -> Model:
    m = Model()
    m.box(1, 3, 1, 1, 5, 1, WOOD_D)
    m.box(6, 3, 1, 6, 5, 1, WOOD_D)
    m.box(1, 3, 2, 6, 5, 2, PLANK)
    m.box(1, 2, 2, 1, 2, 5, WOOD_D)
    m.box(6, 2, 2, 6, 2, 5, WOOD_D)
    m.box(2, 2, 4, 5, 2, 5, PLANK)
    m.box(1, 3, 3, 1, 5, 3, WOOD_D)
    m.box(6, 3, 3, 6, 5, 3, WOOD_D)
    return m


def flower_bed() -> Model:
    m = Model()
    m.box(1, 1, 0, 6, 6, 1, WOOD_D)
    m.box(2, 2, 1, 5, 5, 1, DIRT)
    blooms = (RED, GOLD, ARCANE, IVORY, RED, GOLD)
    k = 0
    for x in range(2, 6):
        for y in range(2, 6):
            if (x + y) % 2 == 0:
                m.put(x, y, 2, MOSS)
                m.put(x, y, 3, blooms[k % len(blooms)])
                k += 1
            else:
                m.put(x, y, 2, BUSH)
    return m


def brazier() -> Model:
    m = Model()
    for a, b in (((1, 1, 0), (3, 3, 3)), ((6, 1, 0), (4, 3, 3)), ((1, 6, 0), (3, 4, 3)), ((6, 6, 0), (4, 4, 3))):
        m.line(a, b, IRON)
    m.cyl(3.5, 3.5, 2.4, 4, 5, IRON)
    m.cyl(3.5, 3.5, 1.7, 5, 5, EMBER, True)
    m.cyl(3.5, 3.5, 1.5, 6, 6, FIRE, True)
    m.put(3, 4, 7, FIRE, True)
    m.put(4, 3, 7, WINDOW, True)
    m.put(4, 4, 8, CORE, True)
    return m


def lamp() -> Model:
    return lamp_post()


def orb_fountain() -> Model:
    """A round basin of dark water with lit orbs drifting in it and a big
    orb held over the middle (2x2)."""
    m = Model()
    m.cyl(7.5, 7.5, 7.0, 0, 0, COBBLE)
    m.cyl(7.5, 7.5, 6.4, 1, 3, STONE_L)
    m.cyl(7.5, 7.5, 5.4, 2, 3, WATER)
    m.carve(0, 0, 3, 15, 15, 3)
    m.cyl(7.5, 7.5, 6.4, 3, 3, STONE_L)
    m.cyl(7.5, 7.5, 5.4, 3, 3, STONE_L)
    m.carve(3, 3, 3, 12, 12, 3)
    m.cyl(7.5, 7.5, 6.4, 3, 3, STONE)
    for p in [p for p in m.v if p[2] == 3 and (p[0] + 0.5 - 7.5) ** 2 + (p[1] + 0.5 - 7.5) ** 2 < 5.4**2]:
        m.v.pop(p)
    m.cyl(7.5, 7.5, 1.3, 2, 8, STONE)
    m.cyl(7.5, 7.5, 2.6, 9, 9, STONE_L)
    m.cyl(7.5, 7.5, 1.8, 9, 9, WATER)
    m.ball(7.5, 7.5, 12.0, 2.0, ORB, True)
    m.put(7, 8, 12, CORE, True)
    for x, y in ((4, 10), (11, 5), (10, 11), (5, 5)):
        m.put(x, y, 3, ORB, True)
    return m


def _plinth(m: Model, look: int) -> int:
    """The statue's paved plot and low plinth with a plaque on the front;
    returns the z the figure stands on."""
    m.box(1, 1, 0, 14, 14, 0, COBBLE)
    m.box(4, 4, 1, 11, 11, 2, STONE_L)
    m.box(3, 3, 3, 12, 12, 3, STONE)
    trim = (STONE_D, BRASS, GOLD)[look - 1]
    for x in range(6, 10):
        for z in (1, 2):
            m.face_y(x, z, trim)
    if look >= 2:
        for i in range(3, 13):
            m.put(i, 12, 3, trim)
            m.put(12, i, 3, trim)
    return 4


def _fig(look: int):
    """Body, shade and accent materials for a statue's three looks:
    stone, bronze, gold."""
    return (
        (FIG_STONE, FIG_STONE_D, FIG_STONE_D),
        (BRONZE, BRONZE_D, ("4f8f80", "5a9a8a")),
        (FIG_GOLD, FIG_GOLD_D, CORE),
    )[look - 1]


def _person(m: Model, z: int, body, dark, cape=None) -> int:
    """Legs, torso, arms and head of a standing figure facing +y; returns
    the z just above the head."""
    m.box(6, 7, z, 7, 8, z + 4, body)
    m.box(8, 7, z, 9, 8, z + 4, body)
    m.box(5, 6, z + 5, 10, 9, z + 10, body)
    m.box(5, 6, z + 5, 10, 9, z + 5, dark)
    m.box(4, 7, z + 6, 4, 8, z + 10, body)
    m.box(11, 7, z + 6, 11, 8, z + 10, body)
    if cape:
        m.box(5, 5, z + 2, 10, 5, z + 10, cape)
    m.box(6, 6, z + 11, 9, 9, z + 14, body)
    return z + 15


def bulwark(look: int = 1) -> Model:
    """A knight with a plumed helm, a tower shield on the left arm and a
    spear upright on the right."""
    m = Model()
    z = _plinth(m, look)
    body, dark, accent = _fig(look)
    top = _person(m, z, body, dark)
    m.box(4, 6, z + 9, 11, 9, z + 10, dark)
    for x in range(6, 10):
        m.face_y(x, z + 12, dark)
    m.box(7, 7, top, 8, 8, top + 1, RED if look > 1 else dark)
    m.put(7, 6, top + 1, RED if look > 1 else dark)
    # The tower shield on the left arm, rimmed, a sun on its face.
    m.box(3, 10, z + 1, 7, 10, z + 11, body)
    for x in range(3, 8):
        m.put(x, 10, z + 11, dark)
        m.put(x, 10, z + 1, dark)
    for zz in range(z + 1, z + 12):
        m.put(3, 10, zz, dark)
        m.put(7, 10, zz, dark)
    gl = look == 3
    for x, zz in ((5, z + 5), (5, z + 6), (5, z + 7), (4, z + 6), (6, z + 6)):
        m.put(x, 10, zz, accent, gl)
    # The spear in the right hand.
    m.box(12, 8, z, 12, 8, z + 17, WOOD_D if look == 1 else dark)
    m.box(12, 8, z + 18, 12, 8, z + 19, STEEL if look < 3 else accent, gl)
    return m


def mage(look: int = 1) -> Model:
    """A robed figure under a wide pointed hat, staff topped by an arcane
    orb that glows in every look."""
    m = Model()
    z = _plinth(m, look)
    body, dark, accent = _fig(look)
    m.cyl(7.5, 7.5, 3.2, z, z + 2, body)
    m.cyl(7.5, 7.5, 2.8, z + 3, z + 6, body)
    m.cyl(7.5, 7.5, 2.3, z + 7, z + 9, body)
    m.box(4, 7, z + 7, 4, 8, z + 9, body)
    m.box(5, 6, z + 9, 10, 9, z + 9, dark)
    for zz in range(z, z + 9):
        m.face_y(7, zz, dark)
        m.face_y(8, zz, dark)
    m.box(6, 6, z + 10, 9, 9, z + 12, body)
    m.box(5, 9, z + 10, 10, 9, z + 10, body)
    m.cyl(7.5, 7.5, 3.4, z + 13, z + 13, dark)
    m.cone(7.5, 7.5, 2.3, z + 14, body, shrink=0.42)
    # The staff in the right hand and its orb.
    m.line((10, 8, z + 8), (12, 9, z + 8), body)
    m.box(12, 9, z, 12, 9, z + 15, WOOD_D if look == 1 else dark)
    m.ball(12.5, 9.5, z + 17.0, 1.7, ARCANE, True)
    m.put(12, 10, z + 17, CORE, True)
    return m


def huntress(look: int = 1) -> Model:
    """An archer in a hooded cape, bow drawn on the right, an arrow nocked
    and aimed to the front."""
    m = Model()
    z = _plinth(m, look)
    body, dark, accent = _fig(look)
    top = _person(m, z, body, dark, cape=dark)
    # The hood.
    m.box(6, 6, top, 9, 8, top, dark)
    m.box(5, 6, z + 11, 5, 8, z + 14, dark)
    m.box(10, 6, z + 11, 10, 8, z + 14, dark)
    m.box(6, 5, z + 11, 9, 5, top, dark)
    for x in (6, 9):
        m.face_y(x, z + 13, dark)
    # The bow, upright, bowed to the front; the string pulled back.
    wood = WOOD_D if look == 1 else dark
    for zz in range(z + 2, z + 16):
        t = (zz - z - 2) / 13
        m.put(12, 9 + round(2.6 * math.sin(math.pi * t)), zz, wood)
    for zz in range(z + 2, z + 16):
        pull = 1 if abs(zz - (z + 9)) <= 3 else 0
        m.put(12, 8 - pull, zz, IVORY if look < 3 else accent)
    m.box(11, 8, z + 9, 11, 10, z + 9, body)
    m.box(12, 6, z + 9, 12, 13, z + 9, WOOD_L if look == 1 else body)
    m.put(12, 14, z + 9, STEEL if look < 3 else accent, look == 3)
    return m


def sun_shrine(look: int = 1) -> Model:
    """A small open shrine on four slim pillars, a shard of the old sun
    floating inside."""
    m = Model()
    z = _plinth(m, look)
    body, dark, accent = _fig(look)
    for x, y in ((4, 4), (11, 4), (4, 11), (11, 11)):
        m.box(x, y, z, x, y, z + 9, body)
    m.box(3, 3, z + 10, 12, 12, z + 10, dark)
    roof = (ROOF_SLATE, BRONZE, FIG_GOLD)[look - 1]
    top = m.pyramid(3, 3, 12, 12, z + 11, roof)
    m.box(7, 7, top, 8, 8, top + 1, GOLD, look == 3)
    m.box(6, 6, z, 9, 9, z, STONE_L)
    m.box(7, 7, z + 1, 8, 8, z + 1, STONE)
    for zz, r in ((z + 3, 1.0), (z + 4, 1.7), (z + 5, 1.7), (z + 6, 1.7), (z + 7, 1.0)):
        m.cyl(7.5, 7.5, r, zz, zz, GOLD, True)
    m.box(7, 7, z + 8, 8, 8, z + 8, WINDOW, True)
    m.put(7, 8, z + 5, CORE, True)
    m.put(8, 8, z + 4, CORE, True)
    m.put(8, 7, z + 6, CORE, True)
    return m


ORNAMENTS = {
    "shrub": (shrub, 8, (0,)),
    "lamp": (lamp, 8, (0,)),
    "bench": (bench, 8, (0, 1, 2, 3)),
    "flower": (flower_bed, 8, (0,)),
    "brazier": (brazier, 8, (0,)),
    "banner": (banner_pole, 8, (0, 3)),
    "fountain": (orb_fountain, 16, (0,)),
}
MONUMENTS = {"bulwark": bulwark, "mage": mage, "huntress": huntress, "sun": sun_shrine}
# Flags turn only between their two front-facing ways (never mirrored).
FLAG_TURNS = (0, 3)


BUILDINGS = {
    "vital": hearth,
    "power": forge,
    "headstart": orb_cellar,
    "rapid": gunsmith,
    "bounty": hunters_hall,
    "swift": scout_lodge,
}
NAMES = {
    "vital": "Hearth",
    "power": "Forge",
    "headstart": "Orb Cellar",
    "rapid": "Gunsmith",
    "bounty": "Hunters' Hall",
    "swift": "Scout Lodge",
    "lantern": "The Lantern",
    "foundation": "Foundation",
}


# ---------------------------------------------------------------- mockup


def _noise(x: float, y: float, cell: int, seed: int) -> float:
    """Smooth value noise in 0..1, for grass patches on the ground."""
    gx, gy = math.floor(x / cell), math.floor(y / cell)
    fx, fy = x / cell - gx, y / cell - gy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)

    def r(i, j):
        return vhash(i, j, seed) / 0xFFFF

    a = r(gx, gy) + (r(gx + 1, gy) - r(gx, gy)) * fx
    b = r(gx, gy + 1) + (r(gx + 1, gy + 1) - r(gx, gy + 1)) * fx
    return a + (b - a) * fy


GROUND = ("3a2f3a", "413540", "3d323d", "3a2f3a")
GRASS = ("2f3d38", "34433b", "2b3934")


BG = (0x16, 0x13, 0x20)


def ground(tiles_x: int, tiles_y: int, roads: set, lit=False) -> Model:
    m = Model()
    xm, ym = tiles_x * TILE - 1, tiles_y * TILE - 1
    for tx in range(tiles_x):
        for ty in range(tiles_y):
            road = (tx, ty) in roads
            for i in range(TILE):
                for j in range(TILE):
                    x, y = tx * TILE + i, ty * TILE + j
                    tuft = False
                    if road:
                        # Cobbles: offset rows of 3-voxel stones.
                        grout = (x + (y // 2) * 2) % 3 == 0 or y % 2 == 0 and vhash(x, y, 3) % 4 == 0
                        mat = ("3a374b",) if grout else COBBLE
                    else:
                        n = _noise(x, y, 11, 5) * 0.75 + _noise(x, y, 4, 9) * 0.25
                        mat = GRASS if n > 0.58 else GROUND
                        tuft = n > 0.62 and vhash(x, y, 1) % 53 == 0
                    # The town fades into the dark at its edges.
                    edge = min(x, y, xm - x, ym - y)
                    fade = max(0.0, 1.0 - edge / 28.0) ** 1.4
                    c = rgb(mat[vhash(x, y, 0) % len(mat)])
                    if lit:
                        # Lit here, not by render(flat=True), so the edge
                        # fades to exactly the background.
                        c = mix(c, LIGHT, 0.16)
                    m.put_rgb(x, y, 0, mix(c, BG, fade))
                    if tuft and fade < 0.5:
                        m.put(x, y, 1, MOSS)
    return m


def mockup(out: Path, shot: Path | None) -> None:
    out.mkdir(parents=True, exist_ok=True)
    tx_n, ty_n = 24, 32
    lantern_at = (10, 14)
    # A layout like a player's: the six buildings around the Lantern, roads
    # out of its four sides, lamps at the corners.
    layout = [
        ("swift", (6, 7), 5),
        ("vital", (3, 11), 5),
        ("power", (13, 12), 5),
        ("bounty", (8, 17), 2),
        ("headstart", (17, 18), 3),
        ("rapid", (14, 21), 4),
    ]
    roads = set()
    for t in range(3, 27):
        if t < 14 or t > 16:
            roads.add((11, t))
    for t in range(1, 23):
        if t < 10 or t > 12:
            roads.add((t, 15))
    lamps = [(12, 20), (16, 16)]

    g = ground(tx_n, ty_n, roads)
    gimg, _, ganchor = render(g, outline=False, lines=False)

    sprites = []

    def add(model, cell, size, level=0):
        img, glow, anchor = render(model)
        sx, sy = iso(cell[0] * TILE, cell[1] * TILE, 0)
        pos = (ganchor[0] + sx - anchor[0], ganchor[1] + sy - anchor[1])
        # The badge sits at the footprint's front corner.
        bx, by = iso((cell[0] + size) * TILE, (cell[1] + size) * TILE, 0)
        badge = (ganchor[0] + bx, ganchor[1] + by)
        # Draw order: far to near by the footprint's front corner.
        sprites.append((cell[0] + cell[1] + size, img, glow, pos, level, badge))

    add(lantern(2), lantern_at, 3, 3)
    for bid, cell, lvl in layout:
        add(BUILDINGS[bid](), cell, 2, lvl)
    for cell in lamps:
        add(lamp_post(), cell, 1)
    sprites.sort(key=lambda s: s[0])

    w, h = gimg.size
    base = np.asarray(gimg).astype(np.float32) / 255.0
    # Night: the ground cools and darkens away from the Lantern's light.
    lc = iso(lantern_at[0] * TILE + 12, lantern_at[1] * TILE + 12, 0)
    cx, cy = ganchor[0] + lc[0], ganchor[1] + lc[1]
    yy, xx = np.mgrid[0:h, 0:w]

    def lightness(px, py):
        d = np.sqrt(((px - cx) / 240.0) ** 2 + ((py - cy) / 120.0) ** 2)
        return np.clip(1.0 - d, 0.0, 1.0) ** 1.5

    light = lightness(xx, yy)
    night = np.array([0.62, 0.64, 0.86], np.float32)
    warm = np.array([1.25, 1.0, 0.72], np.float32)
    shade = night * (1 - light[..., None]) + warm * light[..., None]
    rgbv = base[..., :3] * shade
    scene = np.zeros((h, w, 4), np.float32)
    scene[..., :3] = np.clip(rgbv, 0, 1) * 255
    scene[..., 3] = base[..., 3] * 255
    scene_img = Image.fromarray(scene.astype(np.uint8), "RGBA")

    glow_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    badges = []
    for _, img, glow, pos, level, badge in sprites:
        px, py = pos
        lit = float(lightness(px + img.width / 2, py + img.height - 8))
        arr = np.asarray(img).astype(np.float32)
        tint = np.array([0.74, 0.76, 0.92]) * (1 - lit) + np.array([1.08, 0.98, 0.86]) * lit
        glowm = np.asarray(glow)[..., 3] > 0
        arr[..., :3] = np.where(glowm[..., None], arr[..., :3], arr[..., :3] * tint)
        scene_img.alpha_composite(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA"), (px, py))
        glow_layer.alpha_composite(glow, (px, py))
        if level:
            badges.append((badge, level))

    acc = np.zeros((h, w, 3), np.float32)
    for radius, k in ((2, 0.5), (8, 0.55)):
        bl = np.asarray(glow_layer.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32)
        acc += bl[..., :3] * (bl[..., 3:4] / 255.0) * k
    halo = np.sqrt(((xx - cx) / 60.0) ** 2 + ((yy - (cy - 46)) / 60.0) ** 2)
    acc += (np.clip(1 - halo, 0, 1) ** 2)[..., None] * np.array([80, 52, 16], np.float32)
    sc = np.asarray(scene_img).astype(np.float32)
    sc[..., :3] = np.clip(sc[..., :3] + acc, 0, 255)
    scene_img = Image.fromarray(sc.astype(np.uint8), "RGBA")
    bg = Image.new("RGBA", scene_img.size, BG + (255,))
    bg.alpha_composite(scene_img)
    scene_img = bg

    # The phone view. In game the Town draws about 2 logical px per art
    # pixel (a whole number of screen pixels); the menu screenshot is 2 px
    # per logical px, so 4 px per art pixel here.
    k = 4
    if shot and shot.exists():
        phone = Image.open(shot).convert("RGBA")
        px0, py0, px1, py1 = 46, 246, 914, 1828
        vw, vh = (px1 - px0) // k, (py1 - py0) // k
        left, top = int(cx - vw / 2), int(cy - vh * 0.56)
        view = Image.new("RGBA", (vw, vh), BG + (255,))
        view.alpha_composite(scene_img.crop((left, top, left + vw, top + vh)))
        view = view.resize((vw * k, vh * k), Image.NEAREST)
        keep = phone.copy()
        phone.paste(view, (px0, py0))
        # Put the hint text and the BUILD button back over the town.
        hint = keep.crop((px0, py0, px1, py0 + 44))
        ha = np.asarray(hint).astype(np.float32)
        lum = ha[..., :3].mean(axis=2)
        mask = Image.fromarray(((lum > 120) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))
        shadow = Image.new("RGBA", hint.size, (0x16, 0x13, 0x20, 200))
        phone.paste(shadow, (px0, py0), mask.filter(ImageFilter.GaussianBlur(3)))
        phone.paste(hint, (px0, py0), Image.fromarray(((lum > 120) * 255).astype(np.uint8)))
        bx0, by0, bx1, by1 = 312, 1708, 649, 1820
        bmask = Image.new("L", (bx1 - bx0, by1 - by0), 0)
        from PIL import ImageDraw, ImageFont

        ImageDraw.Draw(bmask).rounded_rectangle((0, 0, bx1 - bx0 - 1, by1 - by0 - 1), 22, fill=255)
        phone.paste(keep.crop((bx0, by0, bx1, by1)), (bx0, by0), bmask)
        # Level badges like the game's: a gold disc with the number.
        font_path = Path(__file__).resolve().parent.parent / "assets/font/DMSans_700Bold.ttf"
        font = ImageFont.truetype(str(font_path), 24)
        d = ImageDraw.Draw(phone)
        for (bx, by), level in badges:
            sx = px0 + (bx - left) * k
            sy = py0 + (by - top) * k + 4
            if not (px0 < sx < px1 and py0 < sy < py1):
                continue
            d.ellipse((sx - 21, sy - 21, sx + 21, sy + 21), fill=(0x21, 0x1D, 0x2B))
            d.ellipse((sx - 18, sy - 18, sx + 18, sy + 18), fill=(0xE5, 0x9A, 0x4E))
            d.ellipse((sx - 15, sy - 15, sx + 15, sy + 15), fill=(0xFF, 0xD5, 0x75))
            d.text((sx, sy + 1), str(level), font=font, fill=(0x21, 0x1D, 0x2B), anchor="mm")
        phone.save(out / "town_mockup.png")

    # The lineup: every piece on its own, 4x, with a dark card behind.
    pieces = [(bid, BUILDINGS[bid]()) for bid in BUILDINGS]
    pieces += [("lantern", lantern()), ("foundation", foundation())]
    rendered = [(bid, render(mm)) for bid, mm in pieces]
    cell_w = max(r[1][0].width for r in rendered) + 10
    cell_h = max(r[1][0].height for r in rendered) + 20
    cols = 4
    rows = math.ceil(len(rendered) / cols)
    sheet = Image.new("RGBA", (cell_w * cols, cell_h * rows), (0x1B, 0x18, 0x26, 255))
    glow_all = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    for i, (bid, (img, glow, _)) in enumerate(rendered):
        cx0 = (i % cols) * cell_w + (cell_w - img.width) // 2
        cy0 = (i // cols) * cell_h + (cell_h - img.height) - 14
        sheet.alpha_composite(img, (cx0, cy0))
        glow_all.alpha_composite(glow, (cx0, cy0))
    arr = np.asarray(sheet).astype(np.float32)
    bl = np.asarray(glow_all.filter(ImageFilter.GaussianBlur(3))).astype(np.float32)
    arr[..., :3] += bl[..., :3] * (bl[..., 3:4] / 255) * 0.5
    sheet = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    sheet = sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)
    from PIL import ImageDraw, ImageFont

    font_path = Path(__file__).resolve().parent.parent / "assets/font/DMSans_700Bold.ttf"
    font = ImageFont.truetype(str(font_path), 30)
    d = ImageDraw.Draw(sheet)
    for i, (bid, _) in enumerate(rendered):
        x = ((i % cols) * cell_w + cell_w // 2) * 4
        y = ((i // cols) * cell_h + cell_h) * 4 - 6
        d.text((x, y), NAMES[bid], font=font, fill=(0xFF, 0xD5, 0x75), anchor="md")
    sheet.save(out / "town_lineup.png")
    _upgrades_sheet(out, font)
    print("wrote", out)


def _upgrades_sheet(out: Path, font, rows=None, name="town_upgrades.png", min_w=0) -> None:
    """How a building and the Lantern change as they level up."""
    from PIL import ImageDraw

    if rows is None:
        rows = [
            [("Hearth 1-2", hearth(1)), ("Hearth 3-5", hearth(2)), ("Hearth 6+", hearth(3))],
            [("Lantern %s" % t, lantern(i + 1)) for i, t in enumerate(("1-2", "3-4", "5-6", "7-8", "9-10"))],
        ]
    rendered = [[(lbl, render(mm)) for lbl, mm in row] for row in rows]
    cell_w = max(min_w, max(r[1][0].width for row in rendered for r in row) + 10)
    heights = [max(r[1][0].height for r in row) + 22 for row in rendered]
    cols = max(len(row) for row in rendered)
    sheet = Image.new("RGBA", (cell_w * cols, sum(heights)), BG + (255,))
    glow_all = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    labels = []
    y0 = 0
    for row, hgt in zip(rendered, heights):
        off = (cols - len(row)) * cell_w // 2
        for i, (lbl, (img, glow, _)) in enumerate(row):
            x = off + i * cell_w + (cell_w - img.width) // 2
            y = y0 + hgt - img.height - 16
            sheet.alpha_composite(img, (x, y))
            glow_all.alpha_composite(glow, (x, y))
            labels.append((lbl, off + i * cell_w + cell_w // 2, y0 + hgt))
        y0 += hgt
    arr = np.asarray(sheet).astype(np.float32)
    bl = np.asarray(glow_all.filter(ImageFilter.GaussianBlur(3))).astype(np.float32)
    arr[..., :3] += bl[..., :3] * (bl[..., 3:4] / 255) * 0.5
    sheet = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    sheet = sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST)
    d = ImageDraw.Draw(sheet)
    for label, x, y in labels:
        d.text((x * 3, y * 3 - 6), label, font=font, fill=(0xFF, 0xD5, 0x75), anchor="md")
    sheet.save(out / name)


def tiers_sheet(out: Path) -> None:
    """Every building in its three looks, one building per row."""
    from PIL import ImageFont

    out.mkdir(parents=True, exist_ok=True)
    font_path = Path(__file__).resolve().parent.parent / "assets/font/DMSans_700Bold.ttf"
    font = ImageFont.truetype(str(font_path), 22)
    rows = []
    for bid, fn in BUILDINGS.items():
        rows.append([("%s %s" % (NAMES[bid], t), fn(i + 1)) for i, t in enumerate(("1-2", "3-5", "6+"))])
    _upgrades_sheet(out, font, rows, "town_tiers.png")
    # And each building turned to its four facings (its middle look).
    names = ("bottom right", "bottom left", "top left", "top right")
    rows = []
    for bid, fn in BUILDINGS.items():
        model = fn(2)
        row = [None] * 4
        for turn in range(4):
            face = (FACES[bid] + turn) % 4
            row[face] = (names[face], turn_model(model, TILE * 2, turn))
        rows.append(row)
    _upgrades_sheet(out, font, rows, "town_facings.png")
    print("wrote", out / "town_tiers.png", out / "town_facings.png")


def decor_sheets(out: Path) -> None:
    """town_decor.png: the ornaments, then each statue in its three looks.
    town_flags.png: every flag as it stands in the Town, named."""
    from PIL import ImageFont

    from town_flags import FLAGS

    out.mkdir(parents=True, exist_ok=True)
    font_path = Path(__file__).resolve().parent.parent / "assets/font/DMSans_700Bold.ttf"
    font = ImageFont.truetype(str(font_path), 22)
    small = ImageFont.truetype(str(font_path), 15)
    labels = {"shrub": "Shrub", "lamp": "Lamp post", "bench": "Bench", "flower": "Flower bed",
              "brazier": "Brazier", "banner": "Banner pole", "fountain": "Orb fountain"}
    rows = [[(labels[k], fn()) for k, (fn, _, _) in ORNAMENTS.items()]]
    titles = {"bulwark": "Bulwark", "mage": "Mage", "huntress": "Huntress", "sun": "Sun Shrine"}
    for mid, fn in MONUMENTS.items():
        rows.append([("%s %s" % (titles[mid], t), fn(i + 1)) for i, t in enumerate(("stone", "bronze", "gold"))])
    _upgrades_sheet(out, font, rows, "town_decor.png")
    flags = [(FLAGS[c][0], flag_pole(c)) for c in FLAGS]
    per = 10
    _upgrades_sheet(out, small, [flags[i : i + per] for i in range(0, len(flags), per)], "town_flags.png", 52)
    print("wrote", out / "town_decor.png", out / "town_flags.png")


# ---------------------------------------------------------------- export
# The game draws the Town from three textures in assets/town:
#   town_atlas.png   every piece's sprite and, beside it, its light pixels
#   town_bloom.png   every piece's glow, blurred, at half size
#   town_ground.png  the whole grid's ground, night-lit around the Lantern
# and src/ui/menu/town_art.gd says where each piece sits in them.

GRID = (24, 32)
LANTERN_AT = (10, 14)
BLOOM_PAD = 18
LANTERN_HALO = 56


# Which way each model faces as built: 0 bottom right (+x), 1 bottom left
# (+y), 2 top left (-x), 3 top right (-y). One quarter turn (turn_model)
# moves the facing one step clockwise on screen.
FACES = {"vital": 1, "power": 0, "headstart": 1, "rapid": 0, "bounty": 0, "swift": 1}
FACES.update({k: 1 for k in ("bulwark", "mage", "huntress", "sun", "flag", "banner", "bench")})


def turn_model(m: Model, n: int, turns: int) -> Model:
    """The model turned `turns` quarter turns about its footprint's middle
    (n x n voxels): +x goes to +y, so its front swings clockwise on screen."""
    out = Model()
    for (x, y, z), val in m.v.items():
        for _ in range(turns % 4):
            x, y = n - 1 - y, x
        out.v[(x, y, z)] = val
    for (x, y, z), (pat, u0, v0, (ax, ay)) in m.decal.items():
        for _ in range(turns % 4):
            x, y = n - 1 - y, x
            ax, ay = -ay, ax
        out.decal[(x, y, z)] = (pat, u0, v0, (ax, ay))
    return out


def export_pieces() -> dict:
    pieces = {}
    for bid, fn in BUILDINGS.items():
        for tier in (1, 2, 3):
            model = fn(tier)
            for turn in range(4):
                pieces["%s_%d_%d" % (bid, tier, turn)] = turn_model(model, TILE * 2, turn)
    for look in range(1, 6):
        pieces["lantern_%d" % look] = lantern(look)
    pieces["foundation"] = foundation()
    for mid, fn in MONUMENTS.items():
        for look in (1, 2, 3):
            model = fn(look)
            for turn in range(4):
                pieces["%s_%d_%d" % (mid, look, turn)] = turn_model(model, TILE * 2, turn)
    for oid, (fn, n, turns) in ORNAMENTS.items():
        model = fn()
        for turn in turns:
            pieces["%s_%d" % (oid, turn)] = turn_model(model, n, turn)
    from town_flags import FLAGS

    for code in FLAGS:
        model = flag_pole(code)
        for turn in FLAG_TURNS:
            pieces["flag_%s_%d" % (code, turn)] = turn_model(model, TILE, turn)
    return pieces


def _bloom(glow: Image.Image, halo: float = 0.0):
    """The blurred glow of a piece's light pixels, padded, at half size.
    Stored as colour plus strength (alpha), for additive drawing."""
    pad = BLOOM_PAD + (LANTERN_HALO if halo else 0)
    w, h = glow.width + pad * 2, glow.height + pad * 2
    w += w % 2
    h += h % 2
    src = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src.alpha_composite(glow, (pad, pad))
    acc = np.zeros((h, w, 3), np.float32)
    for radius, k in ((2, 0.5), (8, 0.55)):
        bl = np.asarray(src.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32)
        acc += bl[..., :3] * (bl[..., 3:4] / 255.0) * k
    if halo:
        # The Lantern's warm halo, centred on its flame.
        a = np.asarray(src)[..., 3]
        ys, xs = np.nonzero(a)
        if len(xs):
            cx, cy = xs.mean(), ys.mean()
            yy, xx = np.mgrid[0:h, 0:w]
            d = np.sqrt(((xx - cx) / halo) ** 2 + ((yy - cy) / halo) ** 2)
            acc += (np.clip(1 - d, 0, 1) ** 2)[..., None] * np.array([80, 52, 16], np.float32)
    small = acc.reshape(h // 2, 2, w // 2, 2, 3).mean(axis=(1, 3))
    strength = np.clip(small.max(axis=2), 0, 255)
    rgbv = np.where(strength[..., None] > 0, small / np.maximum(strength[..., None], 1e-6) * 255, 0)
    out = np.zeros((h // 2, w // 2, 4), np.uint8)
    out[..., :3] = np.clip(rgbv, 0, 255)
    out[..., 3] = strength
    return Image.fromarray(out, "RGBA"), (-pad, -pad)


def _shelf_pack(sizes: list, width: int):
    """Shelf-pack rectangles (tallest first); returns positions and height."""
    order = sorted(range(len(sizes)), key=lambda i: -sizes[i][1])
    pos = [None] * len(sizes)
    x = y = shelf = 0
    for i in order:
        w, h = sizes[i]
        if x + w > width:
            x, y, shelf = 0, y + shelf + 1, 0
        pos[i] = (x, y)
        x += w + 1
        shelf = max(shelf, h)
    return pos, y + shelf


def _ground_image():
    """The grid's ground, lit for the night around the Lantern."""
    g = ground(GRID[0], GRID[1], set(), lit=True)
    img, _, anchor = render(g, outline=False, lines=False, flat=True)
    w, h = img.size
    base = np.asarray(img).astype(np.float32) / 255.0
    lc = iso(LANTERN_AT[0] * TILE + 12, LANTERN_AT[1] * TILE + 12, 0)
    cx, cy = anchor[0] + lc[0], anchor[1] + lc[1]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt(((xx - cx) / 240.0) ** 2 + ((yy - cy) / 120.0) ** 2)
    light = (np.clip(1.0 - d, 0.0, 1.0) ** 1.5)[..., None]
    shade = np.array([0.62, 0.64, 0.86], np.float32) * (1 - light) + np.array([1.25, 1.0, 0.72], np.float32) * light
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = np.clip(base[..., :3] * shade * 255, 0, 255)
    out[..., 3] = base[..., 3] * 255
    return Image.fromarray(out, "RGBA"), anchor


def _body_top(img: Image.Image) -> int:
    """The first sprite row at least 30% as wide as the sprite: where the
    building's mass starts, under its chimneys, flags and smoke."""
    a = np.asarray(img)[..., 3] > 0
    rows = np.nonzero(a.sum(axis=1) >= 0.3 * img.width)[0]
    return int(rows[0]) if len(rows) else 0


def _flags():
    from town_flags import FLAGS

    return FLAGS


def _r(x, y, w, h) -> str:
    return "Rect2i(%d, %d, %d, %d)" % (x, y, w, h)


def export(assets: Path, gd: Path) -> None:
    assets.mkdir(parents=True, exist_ok=True)
    names = []
    sprites, lits, blooms, anchors, bloom_at, tops = [], [], [], [], [], []
    for key, model in export_pieces().items():
        img, glow, anchor = render(model)
        has_light = np.asarray(glow)[..., 3].any()
        names.append(key)
        sprites.append(img)
        lits.append(glow if has_light else None)
        b, off = _bloom(glow, LANTERN_HALO if key.startswith("lantern") else 0.0) if has_light else (None, (0, 0))
        blooms.append(b)
        bloom_at.append(off)
        anchors.append(anchor)
        tops.append(0 if key.startswith("lantern") else _body_top(img))
    # The atlas: sprites and light layers side by side.
    items = []
    for i in range(len(names)):
        items.append(("s", i, sprites[i]))
        if lits[i] is not None:
            items.append(("l", i, lits[i]))
    pos, height = _shelf_pack([it[2].size for it in items], 1024)
    atlas = Image.new("RGBA", (1024, height), (0, 0, 0, 0))
    rects = {}
    for (kind, i, im), (x, y) in zip(items, pos):
        atlas.alpha_composite(im, (x, y))
        rects[(kind, i)] = (x, y, im.width, im.height)
    atlas.save(assets / "town_atlas.png", optimize=True)
    bitems = [(i, blooms[i]) for i in range(len(names)) if blooms[i] is not None]
    bpos, bheight = _shelf_pack([b.size for _, b in bitems], 512)
    bloom_img = Image.new("RGBA", (512, bheight), (0, 0, 0, 0))
    brects = {}
    for (i, im), (x, y) in zip(bitems, bpos):
        bloom_img.paste(im, (x, y))
        brects[i] = (x, y, im.width, im.height)
    bloom_img.save(assets / "town_bloom.png", optimize=True)
    gimg, ganchor = _ground_image()
    gimg.save(assets / "town_ground.png", optimize=True)

    faces = ", ".join('"%s": %d' % (k, v) for k, v in FACES.items())
    lines = [
        "# gdlint: disable=max-file-lines",
        "extends RefCounted",
        "## Where the Town's pieces sit in assets/town. Generated by",
        "## tools/make_town.py --export; do not edit by hand.",
        "##",
        '## Each piece: [sprite, light, bloom, bloom_at, anchor, body_top].',
        '## "sprite" and "light" (its light pixels, same size; empty when it has',
        '## none) are regions of town_atlas.png; "bloom" is a half-size region of',
        '## town_bloom.png, drawn at twice its size with its top-left at the',
        '## sprite\'s top-left plus "bloom_at"; "anchor" is the sprite pixel where',
        "## the footprint's back corner stands on the ground; \"body_top\" is the",
        "## sprite row where its main mass starts (under chimneys, flags and",
        "## smoke), the top of its tap shape.",
        "",
        "## Which way each building's model faces before it is turned: 0 bottom",
        "## right, 1 bottom left, 2 top left, 3 top right. Sprite keys are",
        "## id_look_turn; each quarter turn moves the facing one step clockwise.",
        "const FACES := {%s}" % faces,
        "",
        "## The flags, in picker order: code -> name (tools/town_flags.py).",
        "const FLAG_NAMES := {%s}" % ", ".join('"%s": "%s"' % (k, v[0]) for k, v in _flags().items()),
        "",
        "## The ground pixel where cell (0, 0)'s back corner stands.",
        "const GROUND_ANCHOR := Vector2i(%d, %d)" % ganchor,
        "",
        "const PIECES := {",
    ]
    for i, key in enumerate(names):
        light = rects.get(("l", i), (0, 0, 0, 0))
        bloom = brects.get(i, (0, 0, 0, 0))
        lines.append(
            '\t"%s": [%s, %s, %s, Vector2i(%d, %d), Vector2i(%d, %d), %d],'
            % (key, _r(*rects[("s", i)]), _r(*light), _r(*bloom), *bloom_at[i], *anchors[i], tops[i])
        )
    lines.append("}")
    gd.write_text("\n".join(lines) + "\n")
    # Match the repo's GDScript style (CI checks it), when gdformat is here.
    import shutil
    import subprocess

    if shutil.which("gdformat"):
        subprocess.run(["gdformat", str(gd)], check=False, capture_output=True)
    else:
        print("note: run gdformat on", gd)
    print("wrote", assets, gd, "atlas", atlas.size, "bloom", bloom_img.size, "ground", gimg.size)


def main(argv: list[str]) -> None:
    if "--export" in argv:
        root = Path(__file__).resolve().parent.parent
        export(root / "assets/town", root / "src/ui/menu/town_art.gd")
        return
    if "--tiers" in argv:
        tiers_sheet(Path(argv[argv.index("--tiers") + 1]))
        return
    if "--decor" in argv:
        decor_sheets(Path(argv[argv.index("--decor") + 1]))
        return
    if "--mockup" in argv:
        shot = Path(argv[argv.index("--shot") + 1]) if "--shot" in argv else None
        mockup(Path(argv[argv.index("--mockup") + 1]), shot)
        return
    print(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
