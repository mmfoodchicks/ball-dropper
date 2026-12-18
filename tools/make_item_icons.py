#!/usr/bin/env python3
"""Item icons for the shop cards (docs/PLAYTEST2_PLAN.md, phase D3).

One 32x32 drawing per item, made with the gear icons' parts and shading
(tools/make_gear_icons.py: filled primitives, light from the top left, a
dark outline), tinted with the colour of the item's stage, and written at
twice the size as assets/sprites/items/<id>.png. The icons show what an
item is, never what it combines with: that is for players to find.

    python3 tools/make_item_icons.py                 # write missing PNGs
    python3 tools/make_item_icons.py --force         # redraw every PNG
    python3 tools/make_item_icons.py --preview out.png

An existing icon is never overwritten without --force: the item art may be
redrawn by hand (the owner's art pass), and those files must survive a
new item's icon being added here.
"""

import argparse
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_gear_icons import N, Icon, arc, tint_palette  # noqa: E402

SCALE = 2

# The stage colours (cards and icons): pattern, feed, flight, on hit, body,
# balls, the shop, the clock, the companions.
STAGE_TINT = {
    "pattern": "e8b04a",
    "feed": "e8703c",
    "flight": "5fb0e8",
    "hit": "d8503c",
    "body": "6cc070",
    "balls": "c07ce8",
    "shop": "e8d24a",
    "clock": "b8c4d8",
    "companion": "5cc8b0",
    "pact": "e0405a",
}


def star(cx, cy, r_out, r_in, points=5, rot=-90):
    pts = []
    for k in range(points * 2):
        r = r_out if k % 2 == 0 else r_in
        a = math.radians(rot + k * 180 / points)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def bullet(i, x, y, length, width, mat="gold", tip="metal", angle=0.0):
    """A shot lying along `angle` (degrees), tail at (x, y)."""
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    hw = width / 2
    body_end = (x + dx * length * 0.62, y + dy * length * 0.62)
    tip_end = (x + dx * length, y + dy * length)
    i.poly(
        [
            (x + nx * hw, y + ny * hw),
            (body_end[0] + nx * hw, body_end[1] + ny * hw),
            (body_end[0] - nx * hw, body_end[1] - ny * hw),
            (x - nx * hw, y - ny * hw),
        ],
        mat,
    )
    i.poly(
        [
            (body_end[0] + nx * hw, body_end[1] + ny * hw),
            tip_end,
            (body_end[0] - nx * hw, body_end[1] - ny * hw),
        ],
        tip,
    )


# ------------------------------------------------------------- pattern


def twin_barrel():
    i = Icon()
    i.poly([(4, 18), (12, 18), (10, 29), (3, 29)], "wood")
    i.rect(3, 6, 29, 11, "metal")
    i.rect(3, 13, 29, 18, "metal")
    i.rect(27, 5, 31, 12, "set")
    i.rect(27, 12, 31, 19, "set")
    i.ellipse(28.5, 7, 30.5, 10, "dark", shade="none", tone=0)
    i.ellipse(28.5, 14, 30.5, 17, "dark", shade="none", tone=0)
    i.rect(8, 10, 12, 14, "gold")
    return i


def fan_choke():
    i = Icon()
    i.poly([(2, 13), (12, 11), (12, 21), (2, 19)], "metal")
    i.poly([(11, 10), (19, 4), (19, 28), (11, 22)], "set")
    for ang in (-34, 0, 34):
        a = math.radians(ang)
        bullet(i, 20 + 2 * math.cos(a), 16 + 7 * math.sin(a), 10, 3.2, angle=ang)
    return i


def rear_guard():
    i = Icon()
    i.ellipse(8, 6, 24, 26, "set")
    i.ellipse(12, 10, 20, 22, "cream")
    i.ellipse(14, 13, 18, 19, "dark", shade="none", tone=0)
    i.dot(15, 14, "w")
    bullet(i, 24, 16, 8, 3, angle=0)
    bullet(i, 8, 16, 8, 3, angle=180)
    return i


# ------------------------------------------------------------- feed


def needle_feed():
    i = Icon()
    for k, (x, y) in enumerate([(4, 24), (8, 27), (6, 19), (11, 22), (9, 15)]):
        i.line([(x, y), (x + 17, y - 14)], 1.6, "metal")
        i.dot(int(x + 17), int(y - 14), "h")
    i.rect(2, 24, 11, 30, "set")
    return i


def cannon_bore():
    i = Icon()
    i.ellipse(5, 5, 27, 27, "dark")
    i.ellipse(9, 8, 15, 14, "metal", shade="none", tone=2)
    i.ellipse(10, 9, 12, 11, "metal", shade="none", tone=3)
    i.rect(13, 1, 19, 6, "set")
    i.line([(16, 1), (20, -1)], 1, "cream", shade="none", tone=0)
    return i


def hair_trigger():
    i = Icon()
    i.line(arc(14, 18, 9, 9, 200, 340, 10), 2.2, "metal")
    i.line([(14, 12), (12, 22), (16, 27)], 3, "set")
    i.poly([(22, 2), (17, 12), (21, 12), (18, 22), (27, 9), (23, 9), (26, 2)], "flame")
    return i


def heavy_slug():
    i = Icon()
    i.poly([(4, 10), (18, 10), (18, 24), (4, 24)], "gold")
    i.ellipse(12, 10, 28, 24, "metal")
    i.rect(4, 10, 8, 24, "set")
    i.line([(6, 27), (24, 27)], 2, "dark", shade="none", tone=0)
    return i


# ------------------------------------------------------------- flight


def lob_shell():
    i = Icon()
    pts = arc(16, 26, 13, 20, 180, 360, 14)
    for k in range(0, len(pts) - 1, 2):
        i.line([pts[k], pts[k + 1]], 1.2, "cream", shade="none", tone=1)
    i.ellipse(20, 15, 30, 25, "dark")
    i.rect(23, 12, 27, 16, "set")
    i.dot(25, 11, "F")
    i.rect(1, 27, 10, 30, "wood")
    return i


def orbit_ring():
    i = Icon()
    i.line(arc(16, 16, 13, 13, 0, 360, 28), 1.6, "set", shade="none", tone=2)
    i.ellipse(11, 11, 21, 21, "cream")
    for ang in (30, 150, 270):
        a = math.radians(ang)
        x, y = 16 + 13 * math.cos(a), 16 + 13 * math.sin(a)
        i.ellipse(x - 3, y - 3, x + 3, y + 3, "gold")
    return i


def boomerang():
    i = Icon()
    i.line([(5, 26), (16, 7), (27, 26)], 5, "wood")
    i.line([(5, 26), (16, 7), (27, 26)], 2, "set", shade="none", tone=2)
    i.line(arc(16, 18, 13, 10, 200, 340, 8), 1, "cream", shade="none", tone=1)
    return i


def seeker_eye():
    i = Icon()
    i.poly([(2, 16), (10, 8), (22, 8), (30, 16), (22, 24), (10, 24)], "cream")
    i.ellipse(10, 9, 22, 23, "set")
    i.ellipse(13.5, 12.5, 18.5, 19.5, "dark", shade="none", tone=0)
    i.dot(14, 13, "w")
    i.line(arc(16, 30, 12, 5, 200, 330, 8), 1.4, "gold", shade="none", tone=2)
    return i


def phase_rounds():
    i = Icon()
    i.rect(13, 2, 19, 30, "wood")
    for y in (6, 13, 20, 27):
        i.line([(13, y), (19, y)], 1, "wood", shade="none", tone=0)
    bullet(i, 2, 16, 14, 5, mat="set", tip="set")
    bullet(i, 17, 16, 13, 5, mat="glow", tip="glow")
    return i


def long_barrel():
    i = Icon()
    i.poly([(1, 20), (9, 18), (9, 25), (2, 28)], "wood")
    i.rect(8, 15, 31, 19, "metal")
    i.rect(10, 9, 20, 13, "dark")
    i.ellipse(8, 8, 12, 14, "set")
    i.ellipse(18, 8, 22, 14, "set")
    i.line([(14, 13), (14, 15)], 1.4, "metal", shade="none", tone=1)
    return i


def short_fuse():
    i = Icon()
    i.ellipse(4, 9, 24, 29, "dark")
    i.ellipse(8, 13, 13, 18, "metal", shade="none", tone=2)
    i.rect(11, 6, 17, 10, "set")
    i.line([(14, 6), (18, 3)], 1.4, "cream", shade="none", tone=0)
    i.poly(star(21, 3, 4, 1.6, 4), "flame")
    i.dot(21, 3, "F")
    return i


# ------------------------------------------------------------- on hit


def blast_caps():
    i = Icon()
    i.poly(star(16, 15, 14, 6, 8, rot=-90), "set")
    i.poly(star(16, 15, 9, 4, 8, rot=-68), "flame")
    i.ellipse(12, 11, 20, 19, "flame", shade="none", tone=3)
    i.rect(10, 24, 22, 30, "metal")
    return i


def ember_rounds():
    i = Icon()
    i.poly([(14, 3), (21, 11), (23, 20), (16, 29), (8, 22), (9, 13), (12, 15)], "set")
    i.poly([(15, 10), (19, 16), (19, 22), (15, 26), (11, 21), (12, 16)], "flame")
    bullet(i, 2, 27, 14, 4, angle=-45)
    return i


def frost_rounds():
    i = Icon()
    for ang in (0, 60, 120):
        a = math.radians(ang)
        dx, dy = 12 * math.cos(a), 12 * math.sin(a)
        i.line([(16 - dx, 16 - dy), (16 + dx, 16 + dy)], 2.4, "set")
        for s in (-1, 1):
            bx, by = 16 + s * dx * 0.6, 16 + s * dy * 0.6
            for t in (-35, 35):
                b = a + math.radians(t) + (0 if s > 0 else math.pi)
                i.line([(bx, by), (bx + 4 * math.cos(b), by + 4 * math.sin(b))], 1.4, "cream")
    i.ellipse(13, 13, 19, 19, "cream")
    return i


def chain_coil():
    i = Icon()
    for k in range(4):
        y = 7 + k * 5
        i.line(arc(12, y, 8, 3, 0, 360, 14), 1.8, "metal")
    i.rect(10, 2, 14, 6, "set")
    i.line([(20, 8), (26, 13), (22, 16), (29, 23)], 2, "glow", shade="none", tone=3)
    i.dot(29, 24, "L")
    return i


def splinter():
    i = Icon()
    bullet(i, 2, 16, 15, 5)
    for ang, d in ((-40, 5), (0, 7), (40, 5)):
        a = math.radians(ang)
        x, y = 21 + d * math.cos(a), 16 + d * math.sin(a)
        i.poly(
            [(x, y - 2), (x + 5 * math.cos(a), y + 5 * math.sin(a)), (x, y + 2)],
            "set",
        )
    return i


def drill_tip():
    i = Icon()
    i.rect(2, 12, 10, 20, "set")
    i.poly([(10, 10), (30, 16), (10, 22)], "metal")
    for x in (13, 18, 23):
        i.line([(x, 11 + (x - 10) * 0.3), (x + 3, 21 - (x - 10) * 0.3)], 1, "dark", shade="none", tone=0)
    return i


def ricochet():
    i = Icon()
    i.rect(26, 2, 30, 30, "wood")
    i.line([(3, 26), (25, 14), (8, 4)], 1.4, "cream", shade="none", tone=1)
    bullet(i, 12, 9, 9, 3.6, angle=-150)
    i.poly(star(25, 14, 4, 1.5, 4), "set")
    return i


# ------------------------------------------------------------- body


def iron_plating():
    i = Icon()
    i.poly([(4, 5), (28, 5), (28, 18), (16, 29), (4, 18)], "metal")
    i.poly([(8, 9), (24, 9), (24, 17), (16, 24), (8, 17)], "set")
    for x, y in ((6, 7), (26, 7), (6, 17), (26, 17), (16, 27)):
        i.dot(x, y, "h")
    return i


def blast_plate():
    i = Icon()
    i.poly(star(16, 16, 15, 7, 8), "flame", shade="none", tone=1)
    i.poly([(6, 6), (26, 6), (26, 18), (16, 28), (6, 18)], "metal")
    i.poly([(10, 10), (22, 10), (22, 17), (16, 23), (10, 17)], "set")
    return i


def thornhide():
    i = Icon()
    i.ellipse(6, 8, 26, 28, "set")
    for ang in range(0, 360, 45):
        a = math.radians(ang)
        x0, y0 = 16 + 9 * math.cos(a), 18 + 9 * math.sin(a)
        x1, y1 = 16 + 15 * math.cos(a), 18 + 15 * math.sin(a)
        i.poly([(x0 - 2 * math.sin(a), y0 + 2 * math.cos(a)), (x1, y1),
                (x0 + 2 * math.sin(a), y0 - 2 * math.cos(a))], "cream")  # fmt: skip
    i.ellipse(12, 14, 20, 22, "dark", shade="none", tone=1)
    return i


def kinetic_ward():
    i = Icon()
    hexagon = [(16 + 14 * math.cos(math.radians(30 + 60 * k)),
                16 + 14 * math.sin(math.radians(30 + 60 * k))) for k in range(6)]  # fmt: skip
    i.poly(hexagon, "set")
    inner = [(16 + 9 * math.cos(math.radians(30 + 60 * k)),
              16 + 9 * math.sin(math.radians(30 + 60 * k))) for k in range(6)]  # fmt: skip
    i.poly(inner, "glow", shade="none", tone=1)
    i.line([(11, 12), (16, 17), (21, 12)], 1.4, "cream", shade="none", tone=3)
    return i


def second_wind():
    i = Icon()
    i.poly([(6, 28), (12, 16), (20, 6), (28, 2), (24, 12), (18, 22)], "cream")
    i.line([(6, 28), (24, 6)], 1.4, "set", shade="none", tone=1)
    for t in (0.3, 0.5, 0.7):
        x, y = 6 + 18 * t, 28 - 22 * t
        i.line([(x, y), (x - 4, y - 4)], 1, "cream", shade="none", tone=1)
    return i


def heart_jar():
    i = Icon()
    i.rect(9, 3, 23, 7, "wood")
    i.poly([(7, 8), (25, 8), (27, 13), (27, 28), (5, 28), (5, 13)], "glow", shade="none", tone=1)
    i.ellipse(9, 12, 17, 20, "set")
    i.ellipse(15, 12, 23, 20, "set")
    i.poly([(9.5, 17), (22.5, 17), (16, 25)], "set")
    i.dot(12, 14, "L")
    return i


def coal_heart():
    i = Icon()
    i.ellipse(5, 9, 17, 21, "dark")
    i.ellipse(15, 9, 27, 21, "dark")
    i.poly([(5.5, 17), (26.5, 17), (16, 29)], "dark")
    i.line([(10, 14), (14, 19), (18, 15), (22, 21)], 1.4, "flame", shade="none", tone=2)
    i.poly([(12, 2), (16, 8), (20, 3), (19, 10), (13, 10)], "flame")
    return i


def static_field():
    i = Icon()
    i.ellipse(8, 8, 24, 24, "set")
    i.ellipse(11, 11, 17, 17, "glow", shade="none", tone=1)
    for ang in (20, 140, 260):
        a = math.radians(ang)
        x, y = 16 + 11 * math.cos(a), 16 + 11 * math.sin(a)
        i.line([(x, y), (x + 4 * math.cos(a + 0.8), y + 4 * math.sin(a + 0.8)),
                (x + 6 * math.cos(a), y + 6 * math.sin(a))], 1.2, "glow", shade="none", tone=3)  # fmt: skip
    return i


def sprint_boots():
    i = Icon()
    i.poly([(9, 4), (17, 4), (17, 19), (27, 22), (28, 28), (7, 28)], "set")
    i.rect(6, 26, 29, 30, "dark")
    i.poly([(17, 7), (28, 3), (24, 9), (30, 9), (20, 14)], "cream")
    for y in (12, 17, 22):
        i.line([(1, y), (5, y)], 1, "cream", shade="none", tone=1)
    return i


def momentum_coil():
    i = Icon()
    for k in range(5):
        x = 8 + k * 4
        i.line(arc(x, 16, 3, 9, -90, 270, 12), 1.6, "metal")
    i.rect(2, 13, 7, 19, "set")
    i.poly([(27, 9), (31, 16), (27, 23)], "set")
    return i


def anchor():
    i = Icon()
    i.ellipse(13, 1, 19, 7, "metal")
    i.line([(16, 6), (16, 27)], 3, "metal")
    i.line([(9, 10), (23, 10)], 2.4, "set")
    i.line(arc(16, 19, 11, 9, 20, 160, 10), 2.6, "metal")
    i.poly([(3, 21), (8, 19), (5, 26)], "metal")
    i.poly([(29, 21), (24, 19), (27, 26)], "metal")
    return i


def keen_edge():
    i = Icon()
    i.poly([(4, 28), (24, 4), (28, 2), (27, 7), (8, 29)], "metal")
    i.line([(5, 27), (26, 3)], 1, "metal", shade="none", tone=3)
    i.rect(3, 24, 9, 30, "set")
    i.poly(star(22, 9, 5, 1.4, 4), "glow", shade="none", tone=3)
    return i


# ------------------------------------------------- revision 3 (owner)


def whetstone():
    i = Icon()
    i.poly([(3, 21), (24, 15), (29, 20), (8, 27)], "dark")
    i.line([(5, 21), (24, 16)], 1, "dark", shade="none", tone=3)
    i.poly([(4, 13), (22, 5), (27, 3), (25, 8), (6, 16)], "metal")
    i.line([(6, 13), (25, 4)], 1, "metal", shade="none", tone=3)
    i.poly(star(25, 13, 4, 1.2, 4), "glow", shade="none", tone=3)
    i.poly(star(19, 11, 2.5, 0.8, 4), "glow", shade="none", tone=3)
    return i


def light_boots():
    i = Icon()
    # A low running shoe (heel left, toe right), not a tall boot, with a
    # feather riding above it.
    i.poly([(4, 15), (11, 15), (14, 19), (24, 21), (29, 24), (29, 27), (4, 27)], "set")
    i.rect(3, 26, 30, 29, "cream")
    for x in (13, 17, 21):
        i.line([(x, 18.5), (x + 2, 21.5)], 1, "cream", shade="none", tone=2)
    i.poly([(8, 11), (18, 4), (29, 2), (23, 8), (11, 13)], "cream")
    i.line([(10, 11), (27, 3)], 1, "cream", shade="none", tone=0)
    return i


def mending_moss():
    i = Icon()
    i.ellipse(3, 17, 15, 29, "set")
    i.ellipse(11, 14, 25, 28, "set")
    i.ellipse(19, 18, 30, 29, "set")
    i.rect(3, 26, 30, 30, "wood")
    i.rect(13, 2, 18, 15, "glow", shade="none", tone=2)
    i.rect(9, 6, 22, 11, "glow", shade="none", tone=2)
    return i


def recoil_spring():
    i = Icon()
    pts = []
    for k in range(9):
        pts.append((3 + k * 2, 9 if k % 2 == 0 else 23))
    i.line(pts, 1.8, "metal")
    i.rect(1, 8, 3, 24, "set")
    i.rect(20, 10, 23, 22, "set")
    bullet(i, 23, 16, 9, 6, "gold", "metal")
    i.line([(9, 28), (2, 28)], 1, "cream", shade="none", tone=2)
    i.poly([(1, 28), (4, 26), (4, 30)], "cream", shade="none", tone=2)
    return i


def fast_wind():
    i = Icon()
    i.line(arc(12, 12, 7, 7, 200, 470, 14), 1.8, "cream")
    i.line([(12, 19), (29, 19)], 1.8, "cream")
    i.line(arc(20, 25, 4, 4, -90, 180, 10), 1.6, "cream")
    i.line([(4, 25), (20, 25)], 1.6, "cream")
    i.poly(star(26, 9, 5, 1.4, 4), "glow", shade="none", tone=3)
    i.line([(2, 14), (6, 14)], 1, "set", shade="none", tone=2)
    i.line([(1, 30), (8, 30)], 1, "set", shade="none", tone=2)
    return i


def colossal():
    i = Icon()
    # A squat iron weight that fills the frame, with a heart stamped on it.
    i.poly([(8, 9), (24, 9), (30, 27), (2, 27)], "metal")
    i.rect(1, 26, 31, 30, "dark")
    i.line(arc(16, 8, 6, 5, 180, 360, 10), 2.4, "metal")
    i.ellipse(10, 14, 16.5, 20, "set")
    i.ellipse(15.5, 14, 22, 20, "set")
    i.poly([(10.5, 18), (21.5, 18), (16, 24)], "set")
    i.dot(12, 15, "L")
    return i


def side_cannons():
    i = Icon()
    # A gun body with shots leaving to both sides.
    i.rect(12, 10, 20, 26, "set")
    i.rect(14, 4, 18, 11, "metal")
    bullet(i, 11, 18, 10, 6, "gold", "metal", angle=180)
    bullet(i, 21, 18, 10, 6, "gold", "metal", angle=0)
    i.rect(11, 25, 21, 29, "dark")
    return i


def knockback_slug():
    i = Icon()
    # A fat slug striking, and the push it gives.
    bullet(i, 2, 16, 16, 10, "gold", "metal")
    for x in (21, 25, 29):
        i.line([(x - 3, 9), (x, 16), (x - 3, 23)], 1.6, "cream", shade="none", tone=2)
    return i


def marked_rounds():
    i = Icon()
    # A target ring with a mark in it.
    i.line(arc(16, 16, 12, 12, 0, 360, 24), 2, "set")
    i.line(arc(16, 16, 6, 6, 0, 360, 16), 1.6, "set")
    i.line([(16, 1), (16, 8)], 1.4, "metal")
    i.line([(16, 24), (16, 31)], 1.4, "metal")
    i.line([(1, 16), (8, 16)], 1.4, "metal")
    i.line([(24, 16), (31, 16)], 1.4, "metal")
    i.line([(13, 13), (19, 19)], 1.6, "glow", shade="none", tone=3)
    i.line([(19, 13), (13, 19)], 1.6, "glow", shade="none", tone=3)
    return i


def wild_eye():
    i = Icon()
    # An eye that won't settle: a rolled pupil and arrows going round.
    i.poly([(2, 16), (9, 9), (16, 7), (23, 9), (30, 16), (23, 23), (16, 25), (9, 23)], "cream")
    i.ellipse(14, 9, 24, 19, "set")
    i.ellipse(17, 11, 21, 15, "dark")
    i.dot(18, 12, "L")
    i.line(arc(16, 16, 14, 14, 200, 290, 8), 1.4, "glow", shade="none", tone=3)
    i.poly([(15, 1), (20, 3), (15, 5)], "glow", shade="none", tone=3)
    i.line(arc(16, 16, 14, 14, 20, 110, 8), 1.4, "glow", shade="none", tone=3)
    i.poly([(17, 31), (12, 29), (17, 27)], "glow", shade="none", tone=3)
    return i

# ------------------------------------------------------------- balls


def hoarder():
    i = Icon()
    i.poly([(6, 12), (26, 12), (29, 28), (3, 28)], "wood")
    i.rect(10, 8, 22, 13, "wood")
    for x, y in ((9, 3), (15, 1), (21, 4), (12, 7), (19, 8)):
        i.ellipse(x - 3, y - 3, x + 3, y + 3, "set")
    return i


def lucky():
    i = Icon()
    for dx, dy in ((0, -6), (6, 0), (0, 6), (-6, 0)):
        i.ellipse(16 + dx - 6, 14 + dy - 6, 16 + dx + 6, 14 + dy + 6, "set")
    i.line([(16, 16), (20, 30)], 1.8, "set")
    i.ellipse(14, 12, 18, 16, "glow", shade="none", tone=2)
    return i


def hacker():
    i = Icon()
    i.rect(3, 6, 29, 14, "set")
    i.rect(3, 6, 6, 30, "metal")
    i.rect(26, 6, 29, 30, "metal")
    i.ellipse(10, 17, 18, 25, "gold")
    i.ellipse(12.5, 19.5, 15.5, 22.5, "dark", shade="none", tone=0)
    i.line([(17, 21), (25, 21), (25, 25)], 2, "gold")
    return i


def mystery_plus():
    i = Icon()
    i.ellipse(4, 4, 28, 28, "set")
    i.line(arc(16, 12, 5, 4.5, 180, 400, 10) + [(16, 18), (16, 20)], 2.6, "cream")
    i.ellipse(14.5, 22, 17.5, 25, "cream")
    return i


def golden():
    i = Icon()
    i.ellipse(6, 3, 26, 23, "gold")
    i.ellipse(10, 7, 22, 19, "gold", shade="none", tone=1)
    i.poly(star(16, 13, 5, 2), "gold", shade="none", tone=3)
    i.poly([(2, 24), (12, 22), (22, 26), (30, 24), (30, 30), (2, 30)], "set")
    return i


def heavy_balls():
    i = Icon()
    i.ellipse(7, 9, 25, 27, "set")
    i.ellipse(10, 12, 15, 17, "glow", shade="none", tone=2)
    for x in (8, 16, 24):
        i.line([(x, 1), (x, 6)], 1.4, "cream", shade="none", tone=1)
    i.poly([(13, 26), (19, 26), (20, 31), (12, 31)], "metal")
    return i


def rubber_balls():
    i = Icon()
    i.ellipse(12, 3, 24, 15, "set")
    i.ellipse(14.5, 5.5, 17.5, 8.5, "glow", shade="none", tone=2)
    i.line(arc(10, 24, 8, 12, 200, 340, 8), 1, "cream", shade="none", tone=1)
    i.rect(1, 27, 31, 30, "wood")
    return i


def magnet_gates():
    i = Icon()
    i.line(arc(16, 14, 10, 10, 180, 360, 12), 6, "set")
    i.rect(3, 13, 9, 24, "set")
    i.rect(23, 13, 29, 24, "set")
    i.rect(3, 22, 9, 27, "metal")
    i.rect(23, 22, 29, 27, "metal")
    for x in (12, 16, 20):
        i.line([(x, 22), (x, 28)], 1, "glow", shade="none", tone=3)
    return i


# ------------------------------------------------------------- batch 1b


def shaky_hands():
    i = Icon()
    i.poly([(1, 13), (9, 12), (9, 20), (1, 19)], "metal")
    i.rect(1, 18, 5, 26, "wood")
    for ang, ln, d in ((-50, 8, 9), (-18, 9, 13), (14, 9, 12), (46, 8, 9)):
        a = math.radians(ang)
        bullet(i, 10 + d * math.cos(a), 16 + d * math.sin(a), ln, 3, angle=ang + 8)
    for y in (6, 27):
        i.line([(2, y), (5, y - 2), (8, y)], 1, "set", shade="none", tone=2)
    return i


def hollow_point():
    i = Icon()
    bullet(i, 3, 16, 20, 9, angle=0)
    i.ellipse(19, 12, 27, 20, "gold")
    i.ellipse(21, 14, 25, 18, "dark", shade="none", tone=0)
    i.poly(star(27, 8, 5, 2, points=4), "set", shade="none", tone=3)
    return i


def big_shot():
    i = Icon()
    i.ellipse(9, 5, 31, 27, "metal")
    i.ellipse(13, 9, 19, 15, "metal", shade="none", tone=3)
    i.ellipse(1, 20, 8, 27, "metal")
    i.line([(3, 8), (7, 8)], 1.6, "set", shade="none", tone=3)
    i.line([(5, 6), (5, 10)], 1.6, "set", shade="none", tone=3)
    return i


def big_game():
    i = Icon()
    i.poly([(6, 22), (6, 11), (11, 16), (16, 8), (21, 16), (26, 11), (26, 22)], "gold")
    i.dot(16, 8, "z")
    i.line(arc(16, 16, 14, 14, 0, 360, 28), 1.4, "set", shade="none", tone=2)
    for x0, y0, x1, y1 in ((16, 0, 16, 5), (16, 27, 16, 31), (0, 16, 4, 16), (28, 16, 31, 16)):
        i.line([(x0, y0), (x1, y1)], 1.4, "set", shade="none", tone=3)
    return i


def glass_jaw():
    i = Icon()
    i.poly([(6, 6), (26, 6), (24, 20), (16, 27), (8, 20)], "glow")
    i.line([(14, 6), (17, 13), (13, 18), (16, 27)], 1, "dark", shade="none", tone=0)
    i.line([(17, 13), (23, 15)], 1, "dark", shade="none", tone=0)
    i.poly([(26, 1), (22, 8), (25, 8), (21, 15), (30, 6), (27, 6), (30, 1)], "flame")
    return i


def loaded_dice():
    i = Icon()
    i.rect(2, 10, 16, 24, "cream")
    i.poly([(15, 6), (28, 3), (30, 17), (17, 20)], "cream")
    for x, y in ((5, 13), (12, 20), (8, 17)):
        i.dot(x, y, "k")
    for x, y in ((19, 8), (26, 7), (20, 15), (27, 14)):
        i.dot(x, y, "k")
    i.dot(23, 11, "D")
    return i


def tunnel_vision():
    i = Icon()
    i.poly([(2, 6), (20, 11), (20, 21), (2, 26)], "dark")
    i.poly([(4, 9), (18, 13), (18, 19), (4, 23)], "set", shade="none", tone=1)
    i.ellipse(20, 10, 31, 22, "cream")
    i.ellipse(23, 13, 28, 19, "dark", shade="none", tone=0)
    i.dot(24, 14, "w")
    return i


def copper_wire():
    i = Icon()
    i.ellipse(3, 8, 9, 26, "wood")
    i.rect(6, 10, 20, 24, "gold")
    for x in (8, 11, 14, 17):
        i.line([(x, 10), (x + 1, 24)], 1, "gold", shade="none", tone=0)
    i.ellipse(17, 8, 23, 26, "wood")
    i.poly([(27, 2), (22, 12), (26, 12), (22, 22), (31, 9), (27, 9), (30, 2)], "set")
    return i


def deep_freeze():
    i = Icon()
    i.poly([(4, 10), (16, 4), (28, 10), (28, 24), (16, 30), (4, 24)], "metal")
    i.poly([(7, 11), (16, 7), (25, 11), (25, 23), (16, 27), (7, 23)], "cream", shade="none", tone=3)
    i.line([(16, 9), (16, 25)], 1.4, "metal", shade="none", tone=1)
    i.line([(10, 13), (22, 21)], 1.4, "metal", shade="none", tone=1)
    i.line([(22, 13), (10, 21)], 1.4, "metal", shade="none", tone=1)
    i.ellipse(14, 15, 18, 19, "set", shade="none", tone=2)
    return i


def dig_in():
    i = Icon()
    i.poly([(1, 24), (8, 19), (24, 19), (31, 24), (31, 31), (1, 31)], "wood")
    i.line([(22, 2), (17, 16)], 2.4, "wood")
    i.rect(19, 1, 26, 4, "set")
    i.poly([(13, 15), (20, 17), (18, 26), (12, 24)], "metal")
    return i


def padded_coat():
    i = Icon()
    i.poly([(9, 3), (23, 3), (29, 10), (27, 29), (5, 29), (3, 10)], "set")
    i.poly([(13, 3), (19, 3), (16, 9)], "cream")
    for y in (12, 18, 24):
        i.line([(5, y), (27, y)], 1, "set", shade="none", tone=0)
    i.line([(16, 9), (16, 29)], 1, "set", shade="none", tone=0)
    return i


def thick_skin():
    i = Icon()
    i.ellipse(3, 3, 29, 29, "set")
    for cx, cy in ((10, 11), (19, 9), (14, 18), (23, 17), (9, 22), (18, 25)):
        i.line(arc(cx, cy, 5, 4, 200, 340, 6), 1.2, "set", shade="none", tone=3)
    i.line(arc(16, 16, 13, 13, 200, 260, 6), 1, "cream", shade="none", tone=3)
    return i


def close_shave():
    i = Icon()
    i.ellipse(4, 8, 20, 26, "cream")
    i.ellipse(7, 12, 11, 16, "dark", shade="none", tone=0)
    bullet(i, 14, 4, 15, 4, angle=0)
    for y, x0 in ((2, 4), (6, 7)):
        i.line([(x0, y), (x0 + 7, y)], 1, "set", shade="none", tone=2)
    i.line([(22, 12), (28, 18)], 1.2, "set", shade="none", tone=3)
    return i


def poultice():
    i = Icon()
    i.rect(5, 12, 27, 20, "cream")
    i.rect(12, 5, 20, 27, "cream")
    i.ellipse(13, 13, 19, 19, "set")
    i.poly([(22, 2), (31, 1), (29, 9), (22, 9)], "set")
    i.line([(21, 10), (29, 2)], 1, "set", shade="none", tone=0)
    return i


def scoop():
    i = Icon()
    i.line([(2, 4), (14, 14)], 2.6, "wood")
    i.poly([(12, 13), (30, 13), (27, 25), (15, 25)], "metal")
    for x, y in ((18, 11), (24, 11), (21, 7)):
        i.ellipse(x - 3, y - 3, x + 3, y + 3, "set")
    return i


def deep_pockets():
    i = Icon()
    i.poly([(4, 8), (28, 8), (26, 30), (6, 30)], "wood")
    i.poly([(4, 8), (28, 8), (24, 16), (8, 16)], "wood", shade="none", tone=3)
    i.line([(9, 12), (23, 12)], 1, "wood", shade="none", tone=0)
    for x, y in ((12, 5), (18, 3), (24, 6), (8, 24)):
        i.ellipse(x - 3, y - 3, x + 3, y + 3, "set")
    return i


def feather_balls():
    i = Icon()
    i.line([(5, 28), (25, 4)], 1.2, "cream", shade="none", tone=1)
    i.poly([(25, 4), (14, 10), (8, 22), (12, 22), (22, 14), (27, 6)], "cream")
    for k in range(4):
        y = 10 + k * 3.5
        i.line([(19 - k * 3, y), (14 - k * 3, y + 2)], 1, "cream", shade="none", tone=0)
    i.ellipse(20, 20, 30, 30, "set")
    return i


def haggler():
    i = Icon()
    i.poly([(4, 10), (12, 3), (29, 3), (29, 17), (12, 17)], "cream")
    i.ellipse(9, 8, 13, 12, "dark", shade="none", tone=0)
    i.line([(16, 10), (25, 10)], 2, "set", shade="none", tone=1)
    i.line([(10, 10), (3, 24)], 1, "wood", shade="none", tone=2)
    i.ellipse(9, 19, 23, 31, "gold")
    i.ellipse(12, 22, 20, 28, "gold", shade="none", tone=1)
    return i


def extra_shelf():
    i = Icon()
    i.rect(1, 22, 31, 26, "wood")
    i.rect(3, 26, 6, 31, "wood")
    i.rect(26, 26, 29, 31, "wood")
    for x in (3, 10, 17):
        i.rect(x, 9, x + 6, 22, "cream")
    i.rect(24, 9, 30, 22, "set")
    i.line([(27, 12), (27, 19)], 1.2, "cream", shade="none", tone=3)
    i.line([(25, 15.5), (29, 15.5)], 1.2, "cream", shade="none", tone=3)
    return i


def second_look():
    i = Icon()
    i.rect(2, 4, 16, 24, "cream")
    i.line([(5, 9), (13, 9)], 1, "set", shade="none", tone=1)
    i.line([(5, 13), (11, 13)], 1, "set", shade="none", tone=1)
    i.line([(21, 22), (29, 30)], 3, "wood")
    i.ellipse(11, 9, 27, 25, "metal")
    i.ellipse(14, 12, 24, 22, "glow")
    return i


# ------------------------------------------------------------- batch 1 (D2b)


def doubling_gate():
    i = Icon()
    i.ellipse(13, 24, 19, 30, "cream")
    i.line([(16, 24), (16, 18)], 1, "cream", shade="none", tone=1)
    i.rect(3, 13, 29, 18, "set")
    i.rect(2, 10, 6, 21, "metal")
    i.rect(26, 10, 30, 21, "metal")
    i.line([(14, 13), (9, 8)], 1, "cream", shade="none", tone=1)
    i.line([(18, 13), (23, 8)], 1, "cream", shade="none", tone=1)
    i.ellipse(5, 2, 11, 8, "cream")
    i.ellipse(21, 2, 27, 8, "cream")
    return i


def hot_barrel():
    i = Icon()
    i.rect(2, 16, 22, 24, "metal")
    i.rect(22, 15, 27, 25, "metal")
    i.rect(13, 17, 22, 23, "set", shade="none", tone=3)
    i.rect(22, 16, 27, 24, "set", shade="none", tone=2)
    for x in (8, 15, 22):
        i.line([(x, 13), (x - 2, 10), (x, 7), (x - 2, 4), (x, 1)], 1, "cream", shade="none", tone=1)
    return i


def crowd_surfer():
    i = Icon()
    for x, y in ((1, 22), (8, 20), (15, 22), (22, 20), (26, 23)):
        i.ellipse(x, y, x + 7, y + 8, "set")
    i.ellipse(12, 11, 20, 19, "cream")
    i.poly([(16, 1), (22, 9), (10, 9)], "gold")
    return i


def red_line():
    i = Icon()
    i.ellipse(3, 4, 29, 30, "cream")
    i.poly([(16, 17)] + arc(16, 17, 11, 11, -60, 0, 6), "set")
    i.line([(16, 17), (25, 11)], 2, "dark", shade="none", tone=0)
    i.ellipse(14, 15, 18, 19, "metal")
    i.rect(14, 1, 18, 4, "metal")
    return i


def ball_feed():
    i = Icon()
    for k, (x, y) in enumerate(((1, 24), (6, 19), (11, 14))):
        i.ellipse(x, y, x + 6, y + 6, "gold")
    i.rect(15, 8, 29, 16, "metal")
    i.rect(13, 15, 20, 23, "metal")
    i.rect(21, 10, 29, 14, "set", shade="none", tone=3)
    return i


def ball_bank():
    i = Icon()
    i.rect(4, 11, 28, 30, "metal")
    i.rect(6, 13, 26, 28, "set")
    i.ellipse(11, 16, 21, 26, "metal")
    i.line([(16, 18), (16, 21)], 1.2, "dark", shade="none", tone=0)
    i.line([(12, 11), (20, 11)], 1.4, "dark", shade="none", tone=0)
    i.ellipse(13, 1, 19, 7, "gold")
    return i


def borrowed_time():
    i = Icon()
    i.rect(5, 2, 27, 5, "wood")
    i.rect(5, 27, 27, 30, "wood")
    i.poly([(8, 5), (24, 5), (17, 16), (15, 16)], "cream")
    i.poly([(15, 16), (17, 16), (24, 27), (8, 27)], "cream")
    i.poly([(11, 7), (21, 7), (16, 13)], "gold", shade="none", tone=2)
    i.poly([(16, 21), (22, 27), (10, 27)], "gold")
    i.line([(16, 15), (16, 22)], 1, "gold", shade="none", tone=2)
    return i


def gatekeepers_oath():
    i = Icon()
    i.line(arc(16, 15, 11, 11, 180, 360, 12), 4, "set")
    i.rect(3, 14, 7, 30, "set")
    i.rect(25, 14, 29, 30, "set")
    i.ellipse(11, 12, 19, 20, "gold")
    i.ellipse(13.5, 14.5, 16.5, 17.5, "dark", shade="none", tone=0)
    i.line([(15, 20), (15, 29)], 2.4, "gold")
    i.line([(15, 25), (19, 25)], 1.6, "gold")
    i.line([(15, 28), (18, 28)], 1.6, "gold")
    return i



# ------------------------------------------------------------- companions


def _rotors(i, y=3):
    i.line([(3, y), (11, y)], 1.4, "metal", shade="none", tone=3)
    i.line([(21, y), (29, y)], 1.4, "metal", shade="none", tone=3)
    i.line([(7, y), (10, y + 6)], 1.2, "dark", shade="none", tone=1)
    i.line([(25, y), (22, y + 6)], 1.2, "dark", shade="none", tone=1)


def gun_drone():
    i = Icon()
    _rotors(i)
    i.ellipse(7, 8, 25, 24, "metal")
    i.ellipse(10, 11, 22, 21, "set")
    i.ellipse(13, 13, 19, 19, "gold")
    i.rect(14, 22, 18, 30, "dark")
    return i


def ghost():
    i = Icon()
    i.poly(
        [(6, 14), (8, 6), (16, 2), (24, 6), (26, 14), (26, 30), (22, 26), (18, 30), (14, 26),
         (10, 30), (6, 26)],
        "cream",
    )
    i.ellipse(10, 10, 14, 16, "dark")
    i.ellipse(18, 10, 22, 16, "dark")
    i.ellipse(14, 18, 18, 22, "set")
    return i


def fetch_drone():
    i = Icon()
    _rotors(i)
    i.ellipse(7, 8, 25, 22, "set")
    i.ellipse(12, 11, 20, 17, "gold")
    i.line([(13, 21), (11, 27), (14, 30)], 1.4, "metal", shade="none", tone=2)
    i.line([(19, 21), (21, 27), (18, 30)], 1.4, "metal", shade="none", tone=2)
    i.ellipse(13, 25, 19, 31, "gold")
    return i


def medic():
    i = Icon()
    i.ellipse(3, 3, 29, 29, "cream")
    i.rect(13, 7, 19, 25, "set")
    i.rect(7, 13, 25, 19, "set")
    return i


def courier_drone():
    i = Icon()
    i.line([(2, 3), (10, 3)], 1.4, "metal", shade="none", tone=3)
    i.line([(22, 3), (30, 3)], 1.4, "metal", shade="none", tone=3)
    i.line([(6, 3), (10, 9)], 1.2, "dark", shade="none", tone=1)
    i.line([(26, 3), (22, 9)], 1.2, "dark", shade="none", tone=1)
    i.rect(8, 8, 24, 13, "metal")
    i.rect(8, 16, 24, 30, "wood")
    i.rect(15, 16, 17, 30, "cream", shade="none", tone=2)
    i.rect(8, 22, 24, 24, "cream", shade="none", tone=2)
    i.line([(12, 13), (12, 16)], 1, "dark", shade="none", tone=1)
    i.line([(20, 13), (20, 16)], 1, "dark", shade="none", tone=1)
    return i


def guard_pup():
    i = Icon()
    i.ellipse(3, 14, 22, 27, "wood")
    i.ellipse(14, 5, 29, 19, "wood")
    i.ellipse(12, 6, 17, 17, "dark")
    i.ellipse(25, 11, 30, 15, "dark")
    i.ellipse(20, 9, 23, 12, "dark")
    i.rect(13, 18, 23, 21, "set")
    i.rect(5, 26, 8, 31, "wood")
    i.rect(16, 26, 19, 31, "wood")
    i.line([(4, 17), (1, 10)], 2, "wood", shade="none", tone=2)
    return i


def plinko_pal():
    i = Icon()
    for x, y in ((5, 22), (16, 26), (27, 22), (10, 14), (22, 14)):
        i.ellipse(x - 2, y - 2, x + 2, y + 2, "metal")
    i.ellipse(10, 2, 22, 14, "gold")
    i.line([(6, 10), (2, 18)], 1, "set", shade="none", tone=3)
    i.line([(26, 10), (30, 18)], 1, "set", shade="none", tone=3)
    return i


def overclock():
    i = Icon()
    i.ellipse(4, 4, 28, 28, "metal")
    i.ellipse(8, 8, 24, 24, "set")
    for k in range(8):
        a = math.radians(k * 45)
        i.rect(16 + 13 * math.cos(a) - 2, 16 + 13 * math.sin(a) - 2,
               16 + 13 * math.cos(a) + 2, 16 + 13 * math.sin(a) + 2, "metal")
    i.poly([(18, 9), (12, 17), (16, 17), (14, 24), (21, 14), (17, 14)], "gold")
    return i

# ------------------------------------------------------------- batch 2, D4a-i


def echo_step():
    i = Icon()
    i.ellipse(14, 4, 22, 15, "glow", shade="none", tone=2)
    i.ellipse(15, 15, 20, 19, "glow", shade="none", tone=2)
    i.ellipse(3, 14, 11, 25, "set")
    i.ellipse(4, 25, 9, 29, "set")
    bullet(i, 13, 25, 15, 3.6)
    bullet(i, 22, 11, 9, 3, mat="glow", tip="glow")
    return i


def spiral_barrel():
    i = Icon()
    pts = []
    for k in range(26):
        a = math.radians(k * 26)
        r = 1.5 + k * 0.48
        pts.append((16 + r * math.cos(a), 16 + r * math.sin(a)))
    i.line(pts, 2.4, "set")
    i.ellipse(13, 13, 19, 19, "metal")
    bullet(i, 24, 4, 7, 3.2, angle=-40)
    bullet(i, 8, 28, 7, 3.2, angle=140)
    return i


def burst_trigger():
    i = Icon()
    for x in (1, 10, 19):
        bullet(i, x, 12, 9, 4.2)
    for x in (6, 14, 22):
        i.ellipse(x, 22, x + 4, 26, "set")
    return i


def clean_barrel():
    i = Icon()
    i.rect(2, 13, 23, 21, "metal")
    i.rect(21, 11, 28, 23, "set")
    i.ellipse(25, 14, 28, 20, "dark", shade="none", tone=0)
    i.poly(star(9, 7, 6, 2, points=4, rot=0), "glow")
    i.poly(star(24, 27, 4, 1.5, points=4, rot=0), "glow")
    return i


def gold_round():
    i = Icon()
    i.ellipse(5, 5, 27, 27, "gold")
    i.ellipse(9, 8, 15, 14, "cream", shade="none", tone=3)
    i.poly(star(16, 17, 6, 2.6), "set")
    return i


def opening_shot():
    i = Icon()
    i.ellipse(11, 2, 31, 22, "set")
    i.line([(21, 6), (21, 18)], 2.6, "cream")
    i.line([(18, 9), (21, 6)], 2.2, "cream")
    bullet(i, 1, 30, 15, 3.6, angle=-40)
    return i


def stare_down():
    i = Icon()
    i.poly([(2, 17), (9, 10), (16, 8), (23, 10), (30, 17), (23, 24), (16, 26), (9, 24)], "cream")
    i.ellipse(10, 11, 22, 23, "set")
    i.ellipse(13, 14, 19, 20, "dark", shade="none", tone=0)
    i.dot(14, 15, "w")
    i.line([(5, 7), (14, 4)], 2, "dark", shade="none", tone=1)
    i.line([(18, 4), (27, 7)], 2, "dark", shade="none", tone=1)
    return i


def straggler():
    i = Icon()
    for x, y in ((2, 3), (9, 2), (4, 10)):
        i.ellipse(x, y, x + 7, y + 7, "dark", shade="full", tone=1)
    i.line(arc(22, 21, 8, 8, 0, 360, 18), 1.6, "set")
    i.ellipse(18, 17, 26, 25, "set")
    i.line([(22, 10), (22, 14)], 1.4, "set", shade="none", tone=2)
    i.line([(22, 28), (22, 31)], 1.4, "set", shade="none", tone=2)
    i.line([(11, 21), (15, 21)], 1.4, "set", shade="none", tone=2)
    return i


def spotless():
    i = Icon()
    i.poly([(5, 5), (16, 2), (27, 5), (26, 18), (16, 30), (6, 18)], "metal")
    i.poly([(9, 8), (16, 6), (23, 8), (22, 17), (16, 25), (10, 17)], "set")
    i.poly(star(16, 14, 6, 2.2, points=4, rot=0), "glow")
    return i


def hang_fire():
    i = Icon()
    i.line([(16, 0), (16, 9)], 1.4, "metal", shade="none", tone=2)
    bullet(i, 9, 12, 15, 5)
    i.line(arc(16, 12, 11, 11, 200, 340, 8), 1.2, "glow", shade="none", tone=2)
    i.rect(9, 21, 13, 30, "set")
    i.rect(19, 21, 23, 30, "set")
    return i


def slipstream():
    i = Icon()
    for y, x0 in ((8, 1), (16, 4), (24, 1)):
        i.line([(x0, y), (x0 + 11, y)], 1.6, "glow", shade="none", tone=2)
    i.line(arc(16, 16, 15, 9, 200, 250, 6), 1.4, "glow", shade="none", tone=3)
    bullet(i, 13, 16, 18, 5)
    return i


def long_shot():
    i = Icon()
    for x in range(1, 17, 4):
        i.rect(x, 15, x + 2, 17, "set")
    bullet(i, 17, 16, 14, 4.4)
    i.line([(2, 24), (30, 24)], 1.4, "metal")
    for x in (2, 9, 16, 23, 30):
        i.line([(x, 22), (x, 27)], 1.2, "metal")
    return i


def swell_shot():
    i = Icon()
    i.ellipse(1, 14, 6, 19, "set")
    i.ellipse(7, 11, 15, 21, "set")
    i.ellipse(16, 5, 31, 27, "set")
    i.ellipse(19, 8, 24, 13, "glow", shade="none", tone=3)
    return i


def eggshell():
    i = Icon()
    i.ellipse(7, 2, 25, 30, "cream")
    i.line([(7, 17), (11, 14), (14, 18), (18, 13), (21, 17), (25, 14)], 1.6, "dark",
           shade="none", tone=0)
    i.poly(star(22, 6, 4, 1.5, points=4, rot=0), "set")
    return i


def near_miss():
    i = Icon()
    i.ellipse(3, 16, 17, 30, "dark", shade="full", tone=1)
    bullet(i, 1, 9, 22, 3.8)
    i.poly(star(20, 14, 9, 3.5, points=7), "flame")
    i.poly(star(20, 14, 4, 1.8, points=7), "gold")
    return i


def undertow():
    i = Icon()
    pts = []
    for k in range(30):
        a = math.radians(k * 24)
        r = 14 - k * 0.42
        pts.append((16 + r * math.cos(a), 16 + r * math.sin(a)))
    i.line(pts, 2.2, "set")
    i.ellipse(12, 12, 20, 20, "dark", shade="full", tone=1)
    return i


def wildfire():
    i = Icon()

    def flame(x, y, s):
        i.poly([(x, y), (x + 4 * s, y - 6 * s), (x + 3 * s, y - 11 * s), (x + 7 * s, y - 7 * s),
                (x + 9 * s, y - 13 * s), (x + 11 * s, y - 4 * s), (x + 10 * s, y)], "flame")

    flame(2, 30, 1.1)
    flame(20, 18, 0.8)
    i.line(arc(18, 24, 10, 12, 200, 300, 8), 1.4, "set", shade="none", tone=2)
    return i


def cork():
    i = Icon()
    i.poly([(8, 4), (24, 4), (22, 28), (10, 28)], "wood")
    i.rect(8, 4, 24, 8, "set")
    for x, y in ((12, 12), (18, 15), (14, 20), (19, 23), (12, 25)):
        i.dot(x, y, "b")
    return i


def grab_bag():
    i = Icon()
    i.poly([(6, 12), (26, 12), (29, 28), (16, 31), (3, 28)], "set")
    i.poly([(10, 6), (22, 6), (20, 12), (12, 12)], "set")
    i.line([(9, 12), (23, 12)], 2, "metal")
    for (x, y), mat in zip(((9, 17), (17, 16), (11, 23), (19, 23)),
                           ("flame", "glow", "gold", "metal")):
        i.ellipse(x, y, x + 5, y + 5, mat)
    return i


# ------------------------------------------------- batch 2, D4a-ii (body)


def pocket_shield():
    i = Icon()
    i.ellipse(8, 2, 24, 18, "metal")
    i.ellipse(12, 6, 20, 14, "set")
    i.poly([(4, 12), (28, 12), (26, 29), (6, 29)], "wood")
    i.line([(6, 15), (26, 15)], 1, "dark", shade="none", tone=1)
    i.line([(16, 15), (16, 27)], 1, "dark", shade="none", tone=1)
    return i


def small_frame():
    i = Icon()
    i.ellipse(13, 10, 19, 16, "cream")
    i.poly([(12, 17), (20, 17), (19, 23), (13, 23)], "set")
    for (x0, y0), (x1, y1) in (((2, 2), (8, 8)), ((30, 2), (24, 8)),
                               ((2, 30), (8, 24)), ((30, 30), (24, 24))):  # fmt: skip
        i.line([(x0, y0), (x1, y1)], 1.6, "metal", shade="none", tone=2)
        i.poly([(x1, y1), (x1 - (x1 - x0) * 0.5, y1), (x1, y1 - (y1 - y0) * 0.5)], "metal")
    return i


def last_gasp():
    i = Icon()
    i.ellipse(4, 5, 17, 18, "dark")
    i.ellipse(15, 5, 28, 18, "dark")
    i.poly([(4.5, 13), (27.5, 13), (16, 28)], "dark")
    i.poly([(10, 21), (22, 21), (16, 28)], "set")
    i.line([(9, 10), (13, 14), (16, 9), (19, 15), (23, 11)], 1.2, "cream", shade="none", tone=2)
    return i


def long_stride():
    i = Icon()
    for x, y in ((2, 25), (11, 18), (22, 8)):
        i.ellipse(x, y, x + 6, y + 6, "set")
        i.ellipse(x + 1, y - 3, x + 3, y - 1, "set")
        i.ellipse(x + 4, y - 3, x + 6, y - 1, "set")
    for y in (6, 10):
        i.line([(26, y + 14), (31, y + 14)], 1, "cream", shade="none", tone=1)
    return i


def skittish():
    i = Icon()
    i.poly([(13, 3), (21, 3), (19, 20), (15, 20)], "set")
    i.ellipse(14, 23, 20, 29, "set")
    for y in (8, 14, 20):
        i.line([(2, y), (9, y)], 1.2, "cream", shade="none", tone=1)
    i.poly(star(26, 8, 4, 1.4, 4), "glow", shade="none", tone=3)
    return i


def headlong():
    i = Icon()
    i.ellipse(18, 10, 30, 22, "dark")
    i.dot(22, 15, "flame")
    i.dot(26, 15, "flame")
    i.line([(2, 16), (13, 16)], 3, "set")
    i.poly([(11, 9), (18, 16), (11, 23)], "set")
    return i


def back_wall():
    i = Icon()
    for row, y in enumerate(range(2, 30, 7)):
        off = 0 if row % 2 == 0 else 5
        for x in range(-5 + off, 32, 10):
            i.rect(max(1, x), y, min(31, x + 8), y + 5, "wood")
    i.poly([(9, 9), (23, 9), (23, 19), (16, 27), (9, 19)], "set")
    i.poly([(12, 12), (20, 12), (20, 18), (16, 23), (12, 18)], "metal")
    return i


def brimful():
    i = Icon()
    i.poly([(7, 10), (25, 10), (23, 29), (9, 29)], "metal")
    i.poly([(9, 13), (23, 13), (21.5, 27), (10.5, 27)], "set")
    i.ellipse(6, 6, 26, 13, "set")
    for x, y in ((5, 16), (27, 18), (4, 23)):
        i.ellipse(x - 1.5, y - 1.5, x + 1.5, y + 1.5, "set")
    hexagon = [(16 + 5 * math.cos(math.radians(30 + 60 * k)),
                5 + 5 * math.sin(math.radians(30 + 60 * k))) for k in range(6)]  # fmt: skip
    i.poly(hexagon, "glow", shade="none", tone=2)
    return i


def startle():
    i = Icon()
    for r in (14, 10):
        i.line(arc(16, 16, r, r, 200, 340, 10), 1.4, "set", shade="none", tone=2)
        i.line(arc(16, 16, r, r, 20, 160, 10), 1.4, "set", shade="none", tone=2)
    i.poly([(14, 7), (18, 7), (17.5, 19), (14.5, 19)], "cream")
    i.ellipse(14, 21, 18, 25, "cream")
    return i


def return_sender():
    i = Icon()
    i.line(arc(16, 15, 10, 10, 180, 360, 12) + [(26, 22)], 2.6, "set")
    i.poly([(21, 21), (31, 21), (26, 28)], "set")
    bullet(i, 13, 26, 10, 3.6, angle=180)
    return i


def stomp_boots():
    i = Icon()
    i.poly(star(17, 27, 9, 3.5, points=7), "flame", shade="none", tone=1)
    i.poly([(9, 2), (18, 2), (18, 14), (27, 17), (28, 23), (7, 23)], "set")
    i.rect(6, 21, 29, 25, "dark")
    for x in (3, 31):
        i.line([(x, 26), (x, 30)], 1, "cream", shade="none", tone=1)
    return i


# ------------------------------------------- batch 2, D4b-i (new systems)


def blight():
    i = Icon()
    i.ellipse(6, 4, 26, 22, "set")
    i.ellipse(10, 9, 15, 14, "dark", shade="none", tone=1)
    i.ellipse(17, 9, 22, 14, "dark", shade="none", tone=1)
    i.poly([(14, 16), (18, 16), (16, 19)], "dark", shade="none", tone=1)
    for x, h in ((9, 7), (16, 10), (23, 6)):
        i.poly([(x - 2, 20), (x + 2, 20), (x, 20 + h)], "set")
    return i


def static_charge():
    i = Icon()
    i.ellipse(9, 9, 23, 23, "set")
    i.line([(17, 11), (13, 17), (18, 17), (14, 23)], 1.6, "glow", shade="none", tone=3)
    for ang in (-60, 30, 150, 240):
        a = math.radians(ang)
        x, y = 16 + 12 * math.cos(a), 16 + 12 * math.sin(a)
        i.line([(x, y), (x + 3 * math.cos(a + 1.2), y + 3 * math.sin(a + 1.2)),
                (x + 6 * math.cos(a), y + 6 * math.sin(a))], 1.2, "glow", shade="none", tone=3)  # fmt: skip
    return i


def cinder_trail():
    i = Icon()
    for x, y in ((3, 24), (13, 17), (23, 9)):
        i.ellipse(x, y, x + 6, y + 6, "dark")
        i.ellipse(x + 1, y + 1, x + 4, y + 4, "flame", shade="none", tone=2)
    i.poly([(22, 30), (25, 22), (27, 26), (29, 20), (31, 30)], "flame")
    return i


def scorched_earth():
    i = Icon()
    i.ellipse(2, 18, 30, 30, "dark")
    i.line([(8, 24), (13, 22), (16, 26), (21, 23), (25, 25)], 1, "flame", shade="none", tone=2)
    i.poly([(9, 22), (12, 12), (14, 16), (16, 6), (19, 15), (21, 11), (23, 22)], "flame")
    i.poly([(13, 22), (15, 15), (17, 19), (19, 22)], "gold")
    return i


def afterimage():
    i = Icon()
    i.ellipse(5, 6, 13, 14, "glow", shade="none", tone=1)
    i.poly([(4, 15), (14, 15), (13, 27), (5, 27)], "glow", shade="none", tone=1)
    i.ellipse(17, 5, 26, 14, "cream")
    i.poly([(16, 15), (27, 15), (26, 28), (17, 28)], "set")
    for y in (12, 18, 24):
        i.line([(10, y), (15, y)], 1, "cream", shade="none", tone=1)
    return i


def masons_trowel():
    i = Icon()
    for row, y in enumerate((20, 25)):
        off = 0 if row % 2 == 0 else 5
        for x in range(1 + off, 30, 10):
            i.rect(x, y, min(31, x + 8), y + 4, "wood")
    i.poly([(5, 15), (20, 4), (27, 9), (14, 17)], "metal")
    i.line([(20, 10), (25, 15)], 2, "set")
    i.rect(24, 14, 30, 18, "set")
    return i


def second_hand():
    i = Icon()
    i.ellipse(3, 3, 29, 29, "set")
    i.ellipse(6, 6, 26, 26, "cream")
    i.line([(16, 16), (16, 8)], 1.6, "dark", shade="none", tone=0)
    i.line([(16, 16), (21, 19)], 1.6, "dark", shade="none", tone=0)
    i.dot(16, 16, "dark")
    for ang in range(0, 360, 90):
        a = math.radians(ang)
        i.dot(round(16 + 8.5 * math.cos(a)), round(16 + 8.5 * math.sin(a)), "dark")
    return i


def snooze():
    i = Icon()
    i.ellipse(2, 9, 22, 29, "set")
    i.ellipse(5, 12, 19, 26, "cream")
    i.line([(12, 19), (12, 14)], 1.4, "dark", shade="none", tone=0)
    i.line([(12, 19), (15, 21)], 1.4, "dark", shade="none", tone=0)
    i.line([(20, 3), (26, 3), (20, 9), (26, 9)], 1.4, "glow", shade="none", tone=3)
    i.line([(26, 11), (30, 11), (26, 15), (30, 15)], 1.2, "glow", shade="none", tone=3)
    return i



def _ball(i, x, y, r=3.5, mat="gold"):
    i.ellipse(x - r, y - r, x + r, y + r, mat)


def split_peg():
    i = Icon()
    _ball(i, 16, 6)
    i.ellipse(12, 12, 20, 20, "metal")
    i.line([(13, 21), (8, 25)], 1.4, "set", shade="none", tone=2)
    i.line([(19, 21), (24, 25)], 1.4, "set", shade="none", tone=2)
    _ball(i, 6, 27)
    _ball(i, 26, 27)
    return i


def tight_gate():
    i = Icon()
    i.rect(11, 10, 21, 22, "set")
    i.rect(13, 12, 19, 20, "dark", shade="none", tone=0)
    i.poly([(2, 10), (9, 16), (2, 22)], "metal")
    i.poly([(30, 10), (23, 16), (30, 22)], "metal")
    _ball(i, 16, 4, 3)
    _ball(i, 16, 27, 3)
    return i


def ball_armour():
    i = Icon()
    i.poly([(4, 5), (28, 5), (27, 17), (16, 30), (5, 17)], "metal")
    i.poly([(7, 8), (25, 8), (24, 16), (16, 26), (8, 16)], "set")
    for x, y in ((12, 12), (20, 12), (16, 19)):
        _ball(i, x, y, 2.6)
    return i


def ball_rush():
    i = Icon()
    _ball(i, 20, 16, 8)
    for y, x0 in ((9, 3), (16, 1), (23, 3)):
        i.line([(x0, y), (x0 + 8, y)], 1.6, "flame", shade="none", tone=2)
    i.ellipse(16, 11, 20, 15, "glow", shade="none", tone=3)
    return i


def ripe_balls():
    i = Icon()
    _ball(i, 16, 19, 10)
    i.line([(16, 9), (17, 4)], 1.6, "wood")
    i.poly([(17, 5), (25, 1), (28, 5), (21, 8)], "set")
    i.ellipse(10, 13, 15, 18, "glow", shade="none", tone=3)
    return i


def ball_mines():
    i = Icon()
    _ball(i, 14, 19, 10)
    i.rect(19, 7, 24, 11, "metal")
    i.line([(22, 7), (25, 3)], 1.2, "wood", shade="none", tone=1)
    i.poly(star(26, 3, 3.5, 1.5, points=4, rot=0), "flame", shade="none", tone=3)
    i.ellipse(8, 13, 13, 18, "glow", shade="none", tone=3)
    return i


def pick_me_up():
    i = Icon()
    _ball(i, 12, 20, 9)
    i.ellipse(17, 3, 24, 10, "flame")
    i.ellipse(23, 3, 30, 10, "flame")
    i.poly([(17, 7), (30, 7), (23.5, 15)], "flame")
    i.ellipse(7, 15, 11, 19, "glow", shade="none", tone=3)
    return i


def fools_gold():
    i = Icon()
    i.poly([(5, 18), (10, 8), (20, 5), (28, 12), (26, 24), (14, 28)], "gold")
    i.poly([(10, 12), (18, 9), (22, 16), (14, 20)], "gold", shade="none", tone=3)
    i.line([(18, 14), (14, 22), (19, 25)], 1, "dark", shade="none", tone=0)
    i.poly(star(26, 5, 4, 1.5, points=4, rot=0), "glow", shade="none", tone=3)
    return i


def sieve_echo():
    i = Icon()
    for r in (14, 10):
        i.line(arc(16, 16, r, r, 200, 340, 9), 1.6, "set", shade="none", tone=2)
        i.line(arc(16, 16, r, r, 20, 160, 9), 1.6, "set", shade="none", tone=2)
    _ball(i, 16, 16, 5)
    return i


def bruise_jar():
    i = Icon()
    i.rect(10, 3, 22, 7, "wood")
    i.poly([(8, 8), (24, 8), (27, 13), (27, 29), (5, 29), (5, 13)], "cream")
    for x, y in ((11, 24), (17, 25), (22, 23), (14, 19), (20, 18)):
        _ball(i, x, y, 2.8)
    i.ellipse(7, 11, 13, 16, "set", shade="none", tone=1)
    return i

def _scroll(i):
    """The pacts' shared contract: a paper sheet between two rolls."""
    i.poly([(7, 9), (25, 9), (25, 27), (7, 27)], "cream")
    i.rect(5, 6, 27, 10, "wood")
    i.rect(5, 26, 27, 30, "wood")
    for y in (14, 18):
        i.line([(10, y), (22, y)], 1.0, "dark", shade="none")


def ember_pact():
    i = Icon()
    _scroll(i)
    i.poly([(16, 3), (23, 13), (24, 21), (16, 28), (8, 21), (9, 13), (12, 16)], "set")
    i.poly([(16, 11), (20, 17), (20, 22), (16, 26), (12, 22), (12, 17)], "flame")
    return i


def blood_oath():
    i = Icon()
    _scroll(i)
    i.poly([(16, 6), (22, 16), (23, 21), (20, 26), (12, 26), (9, 21), (10, 16)], "set")
    i.ellipse(12, 18, 15, 22, "set", shade="none", tone=3)
    return i


def debt_pact():
    i = Icon()
    _scroll(i)
    for x, y in ((11, 21), (17, 22), (22, 20), (14, 16), (20, 15)):
        _ball(i, x, y, 3.0)
    i.ellipse(21, 2, 31, 12, "set")
    i.line([(24, 7), (28, 7)], 1.4, "cream", shade="none")
    return i


ITEMS = {
    "twin_barrel": ("pattern", twin_barrel),
    "fan_choke": ("pattern", fan_choke),
    "rear_guard": ("pattern", rear_guard),
    "needle_feed": ("feed", needle_feed),
    "cannon_bore": ("feed", cannon_bore),
    "hair_trigger": ("feed", hair_trigger),
    "heavy_slug": ("feed", heavy_slug),
    "lob_shell": ("flight", lob_shell),
    "orbit_ring": ("flight", orbit_ring),
    "boomerang": ("flight", boomerang),
    "seeker_eye": ("flight", seeker_eye),
    "phase_rounds": ("flight", phase_rounds),
    "long_barrel": ("flight", long_barrel),
    "short_fuse": ("flight", short_fuse),
    "blast_caps": ("hit", blast_caps),
    "ember_rounds": ("hit", ember_rounds),
    "frost_rounds": ("hit", frost_rounds),
    "chain_coil": ("hit", chain_coil),
    "splinter": ("hit", splinter),
    "drill_tip": ("hit", drill_tip),
    "ricochet": ("hit", ricochet),
    "iron_plating": ("body", iron_plating),
    "blast_plate": ("body", blast_plate),
    "thornhide": ("body", thornhide),
    "kinetic_ward": ("body", kinetic_ward),
    "second_wind": ("body", second_wind),
    "heart_jar": ("body", heart_jar),
    "coal_heart": ("body", coal_heart),
    "static_field": ("body", static_field),
    "sprint_boots": ("body", sprint_boots),
    "momentum_coil": ("body", momentum_coil),
    "anchor": ("body", anchor),
    "keen_edge": ("feed", keen_edge),
    "hoarder": ("balls", hoarder),
    "lucky": ("balls", lucky),
    "hacker": ("balls", hacker),
    "mystery_plus": ("balls", mystery_plus),
    "golden": ("balls", golden),
    "heavy_balls": ("balls", heavy_balls),
    "rubber_balls": ("balls", rubber_balls),
    "magnet_gates": ("balls", magnet_gates),
    "whetstone": ("feed", whetstone),
    "light_boots": ("body", light_boots),
    "mending_moss": ("body", mending_moss),
    "recoil_spring": ("feed", recoil_spring),
    "fast_wind": ("body", fast_wind),
    "colossal": ("body", colossal),
    "side_cannons": ("pattern", side_cannons),
    "knockback_slug": ("hit", knockback_slug),
    "marked_rounds": ("hit", marked_rounds),
    "wild_eye": ("flight", wild_eye),
    "shaky_hands": ("pattern", shaky_hands),
    "hollow_point": ("feed", hollow_point),
    "big_shot": ("feed", big_shot),
    "big_game": ("feed", big_game),
    "glass_jaw": ("feed", glass_jaw),
    "loaded_dice": ("feed", loaded_dice),
    "tunnel_vision": ("flight", tunnel_vision),
    "copper_wire": ("hit", copper_wire),
    "deep_freeze": ("hit", deep_freeze),
    "dig_in": ("body", dig_in),
    "padded_coat": ("body", padded_coat),
    "thick_skin": ("body", thick_skin),
    "close_shave": ("body", close_shave),
    "poultice": ("body", poultice),
    "scoop": ("balls", scoop),
    "deep_pockets": ("balls", deep_pockets),
    "feather_balls": ("balls", feather_balls),
    "haggler": ("shop", haggler),
    "extra_shelf": ("shop", extra_shelf),
    "second_look": ("shop", second_look),
    "doubling_gate": ("pattern", doubling_gate),
    "hot_barrel": ("feed", hot_barrel),
    "crowd_surfer": ("feed", crowd_surfer),
    "red_line": ("feed", red_line),
    "ball_feed": ("feed", ball_feed),
    "ball_bank": ("balls", ball_bank),
    "borrowed_time": ("clock", borrowed_time),
    "gatekeepers_oath": ("clock", gatekeepers_oath),
    "gun_drone": ("companion", gun_drone),
    "ghost": ("companion", ghost),
    "fetch_drone": ("companion", fetch_drone),
    "medic": ("companion", medic),
    "courier_drone": ("companion", courier_drone),
    "guard_pup": ("companion", guard_pup),
    "plinko_pal": ("companion", plinko_pal),
    "overclock": ("companion", overclock),
    "echo_step": ("pattern", echo_step),
    "spiral_barrel": ("pattern", spiral_barrel),
    "burst_trigger": ("pattern", burst_trigger),
    "clean_barrel": ("feed", clean_barrel),
    "gold_round": ("feed", gold_round),
    "opening_shot": ("feed", opening_shot),
    "stare_down": ("feed", stare_down),
    "straggler": ("feed", straggler),
    "spotless": ("feed", spotless),
    "hang_fire": ("flight", hang_fire),
    "slipstream": ("flight", slipstream),
    "long_shot": ("flight", long_shot),
    "swell_shot": ("flight", swell_shot),
    "eggshell": ("hit", eggshell),
    "near_miss": ("hit", near_miss),
    "undertow": ("hit", undertow),
    "wildfire": ("hit", wildfire),
    "cork": ("hit", cork),
    "grab_bag": ("hit", grab_bag),
    "pocket_shield": ("body", pocket_shield),
    "small_frame": ("body", small_frame),
    "last_gasp": ("body", last_gasp),
    "long_stride": ("body", long_stride),
    "skittish": ("body", skittish),
    "headlong": ("body", headlong),
    "back_wall": ("body", back_wall),
    "brimful": ("body", brimful),
    "startle": ("body", startle),
    "return_sender": ("body", return_sender),
    "stomp_boots": ("body", stomp_boots),
    "blight": ("hit", blight),
    "static_charge": ("hit", static_charge),
    "cinder_trail": ("body", cinder_trail),
    "scorched_earth": ("body", scorched_earth),
    "afterimage": ("body", afterimage),
    "masons_trowel": ("body", masons_trowel),
    "second_hand": ("clock", second_hand),
    "snooze": ("clock", snooze),
    "split_peg": ("balls", split_peg),
    "tight_gate": ("balls", tight_gate),
    "ball_armour": ("balls", ball_armour),
    "ball_rush": ("balls", ball_rush),
    "ripe_balls": ("balls", ripe_balls),
    "ball_mines": ("balls", ball_mines),
    "pick_me_up": ("balls", pick_me_up),
    "fools_gold": ("balls", fools_gold),
    "sieve_echo": ("balls", sieve_echo),
    "bruise_jar": ("balls", bruise_jar),
    "ember_pact": ("pact", ember_pact),
    "blood_oath": ("pact", blood_oath),
    "debt_pact": ("pact", debt_pact),
}


def to_image(rows, tint, scale=SCALE):
    pal = tint_palette(tint)
    img = Image.new("RGBA", (N * scale, N * scale), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                d.rectangle(
                    [x * scale, y * scale, x * scale + scale - 1, y * scale + scale - 1],
                    fill=pal[ch] + (255,),
                )
    return img


def preview(path, scale=4):
    cols = 8
    names = list(ITEMS)
    cell = N * scale + 30
    rows = (len(names) + cols - 1) // cols
    img = Image.new("RGB", (cols * cell + 10, rows * cell + 10), (36, 30, 48))
    d = ImageDraw.Draw(img)
    for k, name in enumerate(names):
        stage, fn = ITEMS[name]
        ox, oy = 10 + (k % cols) * cell, 10 + (k // cols) * cell
        d.rectangle([ox - 2, oy - 2, ox + N * scale + 1, oy + N * scale + 1], fill=(22, 18, 30))
        icon = to_image(fn().letters(), STAGE_TINT[stage], scale)
        img.paste(icon, (ox, oy), icon)
        d.text((ox, oy + N * scale + 4), name[:18], fill=(255, 240, 200))
    img.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview")
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    if args.preview:
        preview(args.preview)
        return
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "assets", "sprites", "items")
    os.makedirs(out, exist_ok=True)
    wrote = 0
    for name, (stage, fn) in ITEMS.items():
        path = os.path.join(out, name + ".png")
        if os.path.exists(path) and not args.force:
            continue
        to_image(fn().letters(), STAGE_TINT[stage]).save(path)
        wrote += 1
    print("wrote %d icons to %s (%d kept)" % (wrote, out, len(ITEMS) - wrote))


if __name__ == "__main__":
    main()
