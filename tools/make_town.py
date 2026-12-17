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

    python3 tools/make_town.py --mockup DIR   # night scene + lineup PNGs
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
ROOF_TEAL = ("2f5d66", "356a72", "2a5560", "3a727a")
ROOF_SLATE = ("3b3850", "343144", "413e57")
ROOF_GREEN = ("3e5f3f", "45694a", "36553a", "4b7050")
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


# ------------------------------------------------------------------ render

# One voxel is a 4 x 4 pixel hexagon: top, left (+y) and right (+x) faces.
# These tile exactly at steps of (2, 1) along x, (-2, 1) along y and
# (0, -2) along z.
T_PIX = ((1, 0), (2, 0), (1, 1), (2, 1))
L_PIX = ((0, 1), (0, 2), (1, 2), (1, 3))
R_PIX = ((3, 1), (2, 2), (3, 2), (2, 3))


def iso(x, y, z):
    return (x - y) * 2, (x + y) - 2 * z


def _shade(m: Model, p, face: str):
    x, y, z = p
    c, glow = m.v[p]
    v = m.v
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


def render(m: Model, outline=True, lines=True, pad=1):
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
            c = _shade(m, p, face)
            for dx, dy in pix:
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


def hearth() -> Model:
    """The Hearth: a round stone cottage under a tall thatch cone, a fat
    chimney at the back and the fire showing through the open door."""
    m = Model()
    plot(m, 16, DIRT)
    m.cyl(7.5, 7.5, 5.7, 1, 7, STONE)
    m.cyl(7.5, 7.5, 5.7, 1, 1, STONE_D)
    # The open door on the left (+y) wall, firelight inside; warm windows.
    for x in range(5, 10):
        for z in range(1, 6):
            m.face_y(x, z, WOOD_D)
    for x in range(6, 9):
        for z in range(1, 5):
            m.face_y(x, z, FIRE if z < 3 else WINDOW, True)
    m.face_y(7, 1, CORE, True)
    for y in (5, 6, 9, 10):
        for z in (4, 5):
            m.face_x(y, z, WINDOW, True)
    m.box(6, 13, 0, 8, 14, 0, STONE_L)
    # A thatch cone with an overhang and a dark band at its lip.
    m.cyl(7.5, 7.5, 7.0, 8, 8, THATCH_D)
    m.cone(7.5, 7.5, 6.4, 9, THATCH, shrink=0.75)
    # The chimney, back left, embers on top and a curl of smoke.
    m.box(2, 3, 5, 4, 5, 17, STONE_L)
    m.box(2, 3, 17, 4, 5, 17, STONE_D)
    m.box(3, 4, 17, 3, 4, 17, EMBER, True)
    for i, (dx, dy, dz) in enumerate(((0, 0, 19), (-1, 0, 21), (-1, -1, 23))):
        m.put(3 + dx, 4 + dy, dz, ("5a5d75", "4f5269")[i % 2])
    # A log pile on the right and a pot by the door.
    for x in range(11, 15):
        m.put(x, 13, 1, WOOD_L)
        m.put(x, 14, 1, WOOD)
        if x % 2:
            m.put(x, 13, 2, WOOD)
    m.cyl(3.5, 12.5, 1.2, 1, 2, IRON)
    m.put(3, 12, 2, FIRE, True)
    return m


def forge() -> Model:
    """The Forge: a stone smithy under a slate shed roof, open at the
    front, the furnace glowing inside and the anvil out in the yard."""
    m = Model()
    plot(m, 16, COBBLE)
    # Back walls (the far x and far y sides).
    m.box(1, 1, 1, 8, 2, 7, STONE)
    m.box(1, 1, 1, 2, 14, 7, STONE)
    # Posts holding the front of the roof.
    for y in (3, 13):
        m.box(8, y, 1, 8, y, 7, WOOD_D)
    # The furnace: a brick block against the back wall with a fire mouth
    # on its right (+x) face.
    m.box(3, 3, 1, 6, 7, 5, BRICK)
    m.paint_box(6, 4, 1, 6, 6, 3, FIRE, True)
    m.put(6, 5, 2, CORE, True)
    # Bellows and a tool rack on the back wall.
    m.box(3, 9, 1, 4, 10, 2, WOOD)
    m.box(3, 8, 3, 3, 11, 3, WOOD_D)
    for y in (9, 11):
        m.box(3, y, 4, 3, y, 6, STEEL)
    # The shed roof: high at the back, falling to the front posts.
    for x in range(0, 10):
        z = 11 - x // 2
        m.box(x, 0, z, x, 15, z, ROOF_SLATE)
    # A brick chimney out of the furnace, through the roof.
    m.box(3, 3, 6, 5, 5, 16, BRICK)
    m.box(3, 3, 16, 5, 5, 16, STONE_D)
    m.put(4, 4, 16, EMBER, True)
    m.put(4, 4, 18, EMBER, True)
    m.put(5, 3, 19, FIRE, True)
    # The yard: anvil on a stump, a quench barrel, a heap of ore.
    m.box(11, 9, 1, 12, 10, 2, WOOD)
    m.box(10, 9, 3, 13, 10, 3, IRON)
    m.box(11, 9, 4, 12, 10, 4, STEEL)
    m.put(13, 9, 4, STEEL)
    m.cyl(12.5, 4.5, 1.6, 1, 3, WOOD)
    m.cyl(12.5, 4.5, 1.0, 3, 3, ("3a5a78",))
    m.box(10, 13, 1, 12, 14, 1, ("5a5d75", "6f7c90", "e59a4e"))
    m.put(11, 13, 2, ("6f7c90",))
    return m


def orb_cellar() -> Model:
    """The Orb Cellar: a mossy stone vault dug into the ground, its arch
    glowing from the hoard below, a great orb held up on its crown."""
    m = Model()
    plot(m, 16, DIRT)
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
    m.ball(7.5, 7.5, 14.0, 3.1, ORB, True)
    # Barrels and a crate of orbs by the door.
    m.cyl(13.0, 4.0, 1.6, 1, 3, WOOD)
    m.paint_box(11, 2, 2, 15, 6, 2, WOOD_D)
    m.cyl(13.0, 4.0, 1.2, 4, 4, ORB, True)
    m.box(12, 9, 1, 14, 11, 2, PLANK)
    m.box(12, 9, 3, 14, 11, 3, ORB, True)
    m.put(13, 10, 4, ORB, True)
    return m


def gunsmith() -> Model:
    """The Gunsmith: a narrow two-storey half-timbered workshop with a
    steep teal roof, a hanging sign and a target in the yard."""
    m = Model()
    plot(m, 16, COBBLE)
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
    # A chimney and a weathervane.
    m.box(3, 4, 14, 4, 5, 19, BRICK)
    m.put(7, 6, 19, IRON)
    m.put(7, 6, 20, IRON)
    m.box(6, 6, 21, 8, 6, 21, BRASS)
    # The sign: a bracket off the right wall, a board with a red mark.
    m.box(13, 9, 9, 14, 9, 9, IRON)
    m.box(14, 8, 6, 14, 10, 8, WOOD_L)
    m.put(14, 9, 7, RED)
    # The target on a stand in the yard.
    for dz in range(-2, 3):
        for dx in range(-2, 3):
            r = math.hypot(dx, dz)
            if r <= 2.4:
                c = GOLD if r < 0.7 else RED if r < 1.6 else IVORY
                m.put(13 + dx, 14, 5 + dz, c)
    m.box(12, 14, 1, 12, 14, 2, WOOD_D)
    m.box(14, 14, 1, 14, 14, 2, WOOD_D)
    m.box(1, 13, 1, 2, 14, 2, PLANK)
    return m


def hunters_hall() -> Model:
    """Hunters' Hall: a low log longhouse under a steep dark roof, its
    beams crossed above the ridge and great horns over the door."""
    m = Model()
    plot(m, 16, DIRT)
    for z in range(1, 6):
        m.box(1, 4, z, 13, 11, z, WOOD if z % 2 else WOOD_D)
    m.box(1, 4, 1, 13, 11, 1, STONE_D)
    # The steep roof: ridge along x, two voxels up per step.
    m.gable(0, 3, 14, 12, 6, "x", THATCH_D, fill=WOOD, rise=2)
    # A horned skull over the door, torches either side.
    m.paint_box(13, 6, 1, 13, 9, 4, WOOD_D)
    m.paint_box(13, 7, 1, 13, 8, 3, FIRE, True)
    for y in (4, 11):
        m.box(14, y, 1, 14, y, 4, WOOD_D)
        m.put(14, y, 5, FIRE, True)
    m.box(14, 7, 7, 15, 8, 9, BONE)
    m.put(15, 7, 8, INK_HEX)
    m.put(15, 8, 8, INK_HEX)
    for side, base in ((-1, 7), (1, 8)):
        for dy, dz in ((1, 0), (2, 0), (3, 1), (4, 2), (4, 3), (4, 4), (3, 5), (1, 1), (2, 1)):
            m.put(15, base + side * dy, 8 + dz, BONE)
    # A red banner on the long left wall and a rack of pelts.
    m.paint_box(6, 11, 2, 7, 11, 5, RED)
    m.box(3, 13, 1, 3, 13, 4, WOOD_D)
    m.box(9, 13, 1, 9, 13, 4, WOOD_D)
    m.box(3, 13, 4, 9, 13, 4, WOOD)
    m.box(4, 13, 2, 5, 13, 3, ("a86543", "77483c"))
    m.box(7, 13, 2, 8, 13, 3, ("bbcad2", "778599"))
    return m


def scout_lodge() -> Model:
    """The Scout Lodge: a tall timber watchtower on braced stilts, a
    lookout with a lamp, a green roof and a pennant on top."""
    m = Model()
    plot(m, 16, DIRT, inset=3)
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
    m.box(7, 7, top, 7, 7, top + 5, WOOD_D)
    for i in range(4):
        m.box(7, 8 + i, top + 5 - i // 2, 7, 8 + i, top + 5, RED)
    return m


def lantern() -> Model:
    """The Lantern: a stepped stone plinth, a pillar, and an iron cage
    holding the last piece of the old sun."""
    m = Model()
    m.box(0, 0, 0, 23, 23, 0, STONE_D)
    m.box(2, 2, 1, 21, 21, 2, STONE)
    m.box(4, 4, 3, 19, 19, 4, STONE_L)
    m.box(4, 4, 4, 19, 19, 4, STONE)
    # Braziers on the plinth corners that face the camera.
    for x, y in ((18, 5), (5, 18), (18, 18)):
        m.box(x, y, 5, x, y, 6, IRON)
        m.put(x, y, 7, FIRE, True)
    # The pillar with a brass band.
    m.box(8, 8, 5, 15, 15, 13, STONE)
    m.box(8, 8, 5, 15, 15, 5, STONE_L)
    m.box(7, 7, 13, 16, 16, 13, BRASS)
    # The cage: a dark iron floor, corner posts, glowing panes, a band.
    m.box(7, 7, 14, 16, 16, 14, IRON)
    m.box(8, 8, 15, 15, 15, 26, WINDOW, True)
    m.box(9, 9, 18, 14, 14, 23, CORE, True)
    for x, y in ((7, 7), (16, 7), (7, 16), (16, 16)):
        m.box(x, y, 15, x, y, 27, IRON)
    for z in (15, 20, 26):
        for i in range(7, 17):
            for x, y in ((i, 16), (16, i)):
                m.put(x, y, z, IRON)
    for i in range(7, 17):
        m.put(i, 16, 20, BRASS)
        m.put(16, i, 20, BRASS)
    # The cap, brass rim, a ring finial.
    m.box(6, 6, 27, 17, 17, 27, BRASS)
    top = m.pyramid(7, 7, 16, 16, 28, IRON)
    m.box(11, 11, top, 12, 12, top + 1, BRASS)
    m.box(11, 11, top + 3, 12, 12, top + 3, BRASS)
    m.put(11, 12, top + 2, BRASS)
    m.put(12, 11, top + 2, BRASS)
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


def ground(tiles_x: int, tiles_y: int, roads: set) -> Model:
    m = Model()
    for tx in range(tiles_x):
        for ty in range(tiles_y):
            road = (tx, ty) in roads
            for i in range(TILE):
                for j in range(TILE):
                    x, y = tx * TILE + i, ty * TILE + j
                    if road:
                        # Cobbles: offset rows of 3-voxel stones.
                        grout = (x + (y // 2) * 2) % 3 == 0 or y % 2 == 0 and vhash(x, y, 3) % 4 == 0
                        m.put(x, y, 0, ("3a374b",) if grout else COBBLE)
                        continue
                    n = _noise(x, y, 11, 5) * 0.75 + _noise(x, y, 4, 9) * 0.25
                    if n > 0.58:
                        m.put(x, y, 0, GRASS)
                        if vhash(x, y, 1) % 23 == 0:
                            m.put(x, y, 1, MOSS)
                    else:
                        m.put(x, y, 0, GROUND)
                        if vhash(x, y, 2) % 97 == 0:
                            m.put(x, y, 1, ("4f5269",))
    # Earth under the two edges the camera sees: the town is a diorama.
    xm, ym = tiles_x * TILE - 1, tiles_y * TILE - 1
    for z in range(-5, 0):
        mat = ("2b2433", "2f2737") if z > -3 else ("231d2b", "261f2e")
        for x in range(tiles_x * TILE):
            m.put(x, ym, z, mat)
        for y in range(tiles_y * TILE):
            m.put(xm, y, z, mat)
    return m


def mockup(out: Path, shot: Path | None) -> None:
    out.mkdir(parents=True, exist_ok=True)
    tx_n, ty_n = 24, 32
    lantern_at = (10, 14)
    # A layout like a player's: the six buildings around the Lantern, roads
    # out of its four sides, lamps at the corners.
    layout = [
        ("swift", (7, 7), 5),
        ("vital", (3, 11), 5),
        ("power", (14, 11), 5),
        ("bounty", (7, 18), 2),
        ("headstart", (18, 18), 3),
        ("rapid", (14, 22), 4),
    ]
    roads = set()
    for t in range(3, 27):
        if t < 14 or t > 16:
            roads.add((11, t))
    for t in range(1, 23):
        if t < 10 or t > 12:
            roads.add((t, 15))
    lamps = [(9, 13), (13, 13), (9, 17)]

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

    add(lantern(), lantern_at, 3, 3)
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
    bg = Image.new("RGBA", scene_img.size, (0x16, 0x13, 0x20, 255))
    bg.alpha_composite(scene_img)
    scene_img = bg

    # The phone view. In game the Town draws 1.5 logical px per art pixel;
    # the menu screenshot is 2 px per logical px, so 3 px per art pixel.
    k = 3
    if shot and shot.exists():
        phone = Image.open(shot).convert("RGBA")
        px0, py0, px1, py1 = 46, 246, 914, 1828
        vw, vh = (px1 - px0) // k, (py1 - py0) // k
        left, top = int(cx - vw / 2), int(cy - vh * 0.5)
        view = Image.new("RGBA", (vw, vh), (0x16, 0x13, 0x20, 255))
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
            sx = px0 + (bx - left) * k + 4
            sy = py0 + (by - top) * k - 30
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
    print("wrote", out)


def main(argv: list[str]) -> None:
    if "--mockup" in argv:
        shot = Path(argv[argv.index("--shot") + 1]) if "--shot" in argv else None
        mockup(Path(argv[argv.index("--mockup") + 1]), shot)
        return
    print(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
