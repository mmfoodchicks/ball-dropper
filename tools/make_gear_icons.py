#!/usr/bin/env python3
"""Gear icons for the Equipment page: one 32x32 template per item shape.

Item icons are never drawn on the hero, so they use twice the detail of the
game's sprites. Each shape is built from filled primitives (polygons,
ellipses, thick lines), each a "part" of one material. Every part is then
shaded the same way (light from the top left: a rim light on its top-left
edges, shade on its bottom-right ones and a soft gradient across it), and
the whole icon gets a dark outline. The output is letters, one per pixel,
which src/ui/menu/gear_art.gd turns into textures at runtime, tinting the
set-colour letters (D d m l L) with each set's colour.

    python3 tools/make_gear_icons.py            # write src/ui/menu/gear_icons.gd
    python3 tools/make_gear_icons.py --preview out.png
"""

import argparse
import math
import os

from PIL import Image, ImageDraw

N = 32
SS = 4  # supersampling for coverage

# Material ramps, darkest to lightest. Set-colour letters are tinted at
# runtime; the rest are fixed colours (see FIXED in gear_art.gd).
RAMPS = {
    "set": "Ddml",
    "glow": "lLLL",
    "metal": "HGgh",
    "wood": "NBbn",
    "gold": "ZYyz",
    "cream": "cWww",
    "flame": "rfFF",
    "dark": "okkK",
}
FIXED = {
    "o": "1a1220",
    "H": "4a5060",
    "G": "7a8292",
    "g": "b0b8c6",
    "h": "e6eaf0",
    "N": "3a2414",
    "B": "623e22",
    "b": "8e6038",
    "n": "bc8a56",
    "Z": "6e4614",
    "Y": "b07c24",
    "y": "eebe4c",
    "z": "fff0a0",
    "c": "a89878",
    "W": "d8c8a8",
    "w": "fff4d8",
    "r": "d8502a",
    "f": "ffa83c",
    "F": "fff4b8",
    "k": "2a2238",
    "K": "4a4060",
}
TINT_LETTERS = "DdmlL"


class Icon:
    def __init__(self):
        self.mat = [[None] * N for _ in range(N)]
        self.part = [[-1] * N for _ in range(N)]
        self.parts = []
        self.dots = []

    # --------------------------------------------------------- rasterising

    def _cover(self, draw_fn):
        img = Image.new("L", (N * SS, N * SS), 0)
        draw_fn(ImageDraw.Draw(img), SS)
        px = img.load()
        cells = []
        for y in range(N):
            for x in range(N):
                n = sum(
                    px[x * SS + i, y * SS + j] > 127 for i in range(SS) for j in range(SS)
                )
                if n * 2 >= SS * SS:
                    cells.append((x, y))
        return cells

    def _add(self, cells, mat, shade="full", tone=2):
        pid = len(self.parts)
        self.parts.append({"mat": mat, "shade": shade, "tone": tone, "cells": set()})
        for x, y in cells:
            old = self.part[y][x]
            if old >= 0:
                self.parts[old]["cells"].discard((x, y))
            if mat is None:
                self.mat[y][x] = None
                self.part[y][x] = -1
                continue
            self.mat[y][x] = mat
            self.part[y][x] = pid
            self.parts[pid]["cells"].add((x, y))
        return pid

    def poly(self, pts, mat, **kw):
        s = lambda k: [(x * k, y * k) for x, y in pts]
        return self._add(self._cover(lambda d, k: d.polygon(s(k), fill=255)), mat, **kw)

    def ellipse(self, x0, y0, x1, y1, mat, **kw):
        box = lambda k: [x0 * k, y0 * k, x1 * k, y1 * k]
        return self._add(self._cover(lambda d, k: d.ellipse(box(k), fill=255)), mat, **kw)

    def rect(self, x0, y0, x1, y1, mat, **kw):
        return self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], mat, **kw)

    def line(self, pts, width, mat, **kw):
        def fn(d, k):
            pp = [(x * k, y * k) for x, y in pts]
            d.line(pp, fill=255, width=max(1, int(width * k)), joint="curve")
            r = width * k / 2
            for x, y in (pp[0], pp[-1]):
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)

        return self._add(self._cover(fn), mat, **kw)

    def pixels(self, cells, mat, **kw):
        return self._add(cells, mat, **kw)

    def dot(self, x, y, letter):
        self.dots.append((x, y, letter))

    # --------------------------------------------------------- shading

    def letters(self):
        out = [["."] * N for _ in range(N)]
        for pid, p in enumerate(self.parts):
            cells = p["cells"]
            if not cells or p["mat"] is None:
                continue
            ramp = RAMPS[p["mat"]]
            xs = [c[0] for c in cells]
            ys = [c[1] for c in cells]
            cx = (min(xs) + max(xs)) / 2
            cy = (min(ys) + max(ys)) / 2
            w = max(1.0, (max(xs) - min(xs)) / 2)
            h = max(1.0, (max(ys) - min(ys)) / 2)
            for x, y in cells:
                if p["shade"] == "none":
                    t = p["tone"]
                else:
                    s = ((x - cx) / w + (y - cy) / h) / 2
                    t = 3 if s < -0.42 else (1 if s > 0.45 else 2)
                    if p["shade"] == "full":
                        mine = lambda a, b: self.part[b][a] == pid if 0 <= a < N and 0 <= b < N else False
                        if not mine(x + 1, y) or not mine(x, y + 1):
                            t = min(t, 1)
                            if not mine(x + 1, y + 1) and not mine(x + 1, y) and not mine(x, y + 1):
                                t = 0
                        elif not mine(x - 1, y) or not mine(x, y - 1):
                            t = 3
                out[y][x] = ramp[t]
        # The outline: empty cells touching the icon.
        for y in range(N):
            for x in range(N):
                if out[y][x] != ".":
                    continue
                for a, b in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= a < N and 0 <= b < N and self.mat[b][a] is not None:
                        out[y][x] = "o"
                        break
        for x, y, letter in self.dots:
            if 0 <= x < N and 0 <= y < N:
                out[y][x] = letter
        return ["".join(r) for r in out]


def arc(cx, cy, rx, ry, a0, a1, steps=12):
    return [
        (cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / steps)),
         cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / steps)))
        for i in range(steps + 1)
    ]


# ------------------------------------------------------------- weapons


def bow():
    i = Icon()
    i.line([(17, 30), (12, 26.5), (9.5, 21), (9, 16), (9.5, 11), (12, 5.5), (17, 2)], 3.2, "wood")
    i.line([(17.5, 3), (17.5, 29)], 1, "cream", shade="none", tone=2)
    i.rect(7.5, 13, 11.5, 19, "set")
    i.ellipse(15, 0.5, 19.5, 4.5, "gold")
    i.ellipse(15, 27.5, 19.5, 31.5, "gold")
    i.line([(4, 16), (26, 16)], 1.4, "wood", shade="none", tone=3)
    i.poly([(25, 12.5), (31, 16), (25, 19.5), (26.5, 16)], "metal")
    i.poly([(2, 12.5), (7, 15.5), (7, 16.5), (2, 19.5), (4, 16)], "set")
    return i


def staff():
    i = Icon()
    i.line([(4, 29), (20, 12)], 3.4, "wood")
    for t in (0.3, 0.62):
        x, y = 4 + 16 * t, 29 - 17 * t
        i.line([(x - 1, y - 1), (x + 1, y + 1)], 1.4, "wood", shade="none", tone=0)
    i.line([(18.5, 13.5), (22, 10)], 4, "gold")
    i.line([(19, 11), (17.5, 5), (20, 2)], 1.8, "gold")
    i.line([(22, 14), (27.5, 14.5), (30, 12)], 1.8, "gold")
    i.ellipse(18.5, 3, 30, 14.5, "set")
    i.ellipse(20.5, 5, 24, 8.5, "glow", shade="none", tone=1)
    i.dot(21, 6, "L")
    i.dot(22, 6, "w")
    return i


def wand():
    i = Icon()
    i.line([(5, 28), (19, 14)], 2.4, "wood")
    i.line([(5, 28), (10, 23)], 2.8, "dark")
    i.line([(17.5, 15.5), (20, 13)], 3.4, "gold")
    star = []
    for k in range(8):
        r = 7 if k % 2 == 0 else 2.6
        a = math.radians(-90 + k * 45)
        star.append((23.5 + r * math.cos(a), 8.5 + r * math.sin(a)))
    i.poly(star, "set")
    i.ellipse(22, 7, 25, 10, "glow", shade="none", tone=2)
    for x, y in ((14, 4), (29, 15), (30, 3)):
        i.dot(x, y, "L")
    i.dot(13, 4, "l")
    i.dot(15, 4, "l")
    i.dot(14, 3, "l")
    i.dot(14, 5, "l")
    return i


def rod():
    i = Icon()
    i.line([(4, 29), (19, 14)], 3.2, "metal")
    for t in (0.35, 0.55, 0.75):
        x, y = 4 + 15 * t, 29 - 15 * t
        i.line([(x - 2, y - 2), (x + 2, y + 2)], 1.8, "set")
    i.line([(17, 16), (21, 12)], 4, "gold")
    i.poly([(25, 1), (30, 8), (24.5, 17), (19.5, 10)], "set")
    i.poly([(25, 1), (24.5, 17), (19.5, 10)], "glow", shade="flat")
    bolt = [(10, 3), (13, 6), (11, 7), (15, 11)]
    i.line(bolt, 1, "glow", shade="none", tone=3)
    i.line([(28, 18), (30, 21), (28, 22), (31, 26)], 1, "glow", shade="none", tone=3)
    return i


def torch():
    i = Icon()
    i.line([(6, 30), (17, 18)], 4.2, "wood")
    for t in (0.25, 0.5):
        x, y = 6 + 11 * t, 30 - 12 * t
        i.line([(x - 2, y - 2), (x + 2, y + 2)], 2, "set")
    i.poly([(13, 13), (25, 13), (23, 19), (15, 19)], "metal")
    i.rect(12.5, 12, 25.5, 14, "metal")
    i.poly([(19, 0), (25.5, 8), (26, 13), (12, 13), (12.5, 8), (15, 5), (16, 8)], "set")
    i.poly([(19.5, 3.5), (23.5, 9), (23.5, 13), (14.5, 13), (15, 9.5), (17, 7.5)], "flame")
    i.poly([(19.5, 7.5), (21.5, 11), (21, 13), (17, 13), (17, 11)], "flame", shade="none", tone=3)
    i.dot(10, 3, "f")
    i.dot(27, 2, "f")
    return i


def blaster():
    i = Icon()
    i.poly([(8, 17), (14, 17), (12, 28), (5, 28)], "wood")
    i.line([(13, 19), (17, 23), (16, 25)], 1.4, "metal")
    i.rect(2, 8, 24, 18, "set")
    i.rect(5, 6, 20, 9, "metal")
    i.rect(23, 10, 30, 15, "metal")
    i.rect(29, 9, 31, 16, "glow", shade="none", tone=2)
    i.rect(10, 11, 18, 14, "glow")
    i.rect(2, 15.5, 24, 18, "set", shade="none", tone=1)
    i.dot(4, 10, "L")
    return i


def cannon():
    i = Icon()
    i.ellipse(4, 20, 18, 31, "wood")
    i.ellipse(9, 23.5, 13, 27.5, "metal")
    i.ellipse(1, 10, 8, 17, "metal")
    i.poly([(5, 9), (26, 7), (26, 20), (5, 18)], "metal")
    i.ellipse(23, 4.5, 31, 22.5, "metal")
    i.ellipse(26, 9, 30, 18, "dark", shade="none", tone=0)
    for x in (10, 18):
        i.poly([(x, 8.3), (x + 2.5, 8), (x + 2.5, 19.5), (x, 19)], "set")
    i.line([(6, 9), (4, 5), (6, 3)], 1, "cream", shade="none", tone=0)
    i.dot(6, 2, "F")
    i.dot(7, 1, "f")
    i.dot(5, 1, "f")
    return i


# ------------------------------------------------------------- armor


def coat(t=1):
    i = Icon()
    if t >= 5:  # a cape behind, gold-hemmed
        i.poly([(4, 8), (28, 8), (31, 30), (1, 30)], "set", shade="none", tone=0)
        i.poly([(1, 27), (31, 27), (31.5, 31), (0.5, 31)], "gold")
    i.poly([(3, 10), (8, 5), (9, 22), (4, 23)], "set")
    i.poly([(29, 10), (24, 5), (23, 22), (28, 23)], "set")
    cuff = "gold" if t >= 3 else "set"
    i.rect(3, 21, 8.5, 24, cuff, shade="none" if t < 3 else "full", tone=3)
    i.rect(23.5, 21, 29, 24, cuff, shade="none" if t < 3 else "full", tone=3)
    i.poly([(8, 4), (24, 4), (23, 18), (26, 30), (6, 30), (9, 18)], "set")
    if t >= 4:  # a fur mantle
        i.ellipse(7, 1, 25, 9, "cream")
    i.poly([(12, 4), (20, 4), (16, 13)], "cream" if t < 4 else "dark")
    i.poly([(11, 3.5), (13.5, 3.5), (16, 13), (13.5, 16)], "set", shade="none", tone=3)
    i.poly([(21, 3.5), (18.5, 3.5), (16, 13), (18.5, 16)], "set", shade="none", tone=1)
    i.rect(8.5, 17, 23.5, 20, "wood" if t < 4 else "set", shade="full" if t < 4 else "none", tone=0)
    i.rect(14, 16.5, 18, 20.5, "gold")
    i.line([(16, 21), (16, 30)], 1, "set", shade="none", tone=0)
    if t >= 3:  # epaulettes and gold buttons
        i.ellipse(2, 3.5, 10.5, 9, "gold")
        i.ellipse(21.5, 3.5, 30, 9, "gold")
        for y in (22, 25, 28):
            i.rect(13, y, 14.5, y + 1.5, "gold", shade="none", tone=2)
    else:
        for y in (22, 25):
            i.dot(14, y, "y")
    if t >= 4:  # a jewelled brooch and a gilt hem
        i.ellipse(13.5, 9.5, 18.5, 14.5, "gold")
        i.ellipse(14.5, 10.5, 17.5, 13.5, "set", shade="none", tone=3)
        i.rect(6, 28.5, 26, 30.5, "gold")
    if t >= 5:  # tassels and filigree
        for x in (3, 6, 26, 29):
            i.line([(x, 9), (x, 12)], 1, "gold", shade="none", tone=2)
        for y in (21, 24, 27):
            i.dot(18, y, "y")
            i.dot(19, y + 1, "Y")
    return i


def robe(t=1):
    i = Icon()
    i.poly([(2, 24), (6, 11), (10, 12), (9, 25)], "set")
    i.poly([(30, 24), (26, 11), (22, 12), (23, 25)], "set")
    i.poly([(8, 10), (24, 10), (29, 30), (3, 30)], "set")
    i.ellipse(8, 0.5, 24, 15, "set")
    if t >= 3:
        i.ellipse(10, 3, 22, 15, "gold")
    i.ellipse(11, 4, 21, 14, "dark", shade="none", tone=1)
    eye = "flame" if t >= 5 else "glow"
    i.ellipse(12.5, 9, 15, 11, eye, shade="none", tone=3)
    i.ellipse(17, 9, 19.5, 11, eye, shade="none", tone=3)
    if t >= 4:  # a gilt-edged capelet over the shoulders
        i.poly([(6, 12), (26, 12), (28, 18), (4, 18)], "set", shade="none", tone=1)
        i.line([(4.5, 18), (27.5, 18)], 1.4, "gold")
    i.poly([(14.5, 15), (17.5, 15), (18.5, 30), (13.5, 30)], "cream")
    if t >= 4:  # runes and gems down the front
        for y in (21, 26):
            i.ellipse(14.5, y, 17.5, y + 3, "set", shade="none", tone=2)
        for y in (24, 29):
            i.dot(16, y, "y")
    else:
        for y in (22, 25, 28):
            i.dot(16, y, "y")
    i.rect(8, 18, 24, 20, "gold")
    i.line([(19, 20), (20, 26)], 1, "gold", shade="none", tone=2)
    i.rect(3, 28, 29, 30, "gold" if t >= 3 else "set", shade="full" if t >= 3 else "none", tone=3)
    if t >= 5:  # a diadem on the hood, gilt cuffs
        i.poly([(10, 4), (16, 1.5), (22, 4), (21, 6), (16, 4), (11, 6)], "gold")
        i.ellipse(14.5, 1, 17.5, 4, "set", shade="none", tone=3)
        i.rect(2, 22, 9, 25, "gold")
        i.rect(23, 22, 30, 25, "gold")
    return i


def vest(t=1):
    i = Icon()
    i.poly([(6, 9), (11, 4), (16, 7), (16, 28), (6, 28)], "set")
    i.poly([(26, 9), (21, 4), (16, 7), (16, 28), (26, 28)], "set")
    if t >= 4:  # shoulder guards
        i.ellipse(4, 5, 12, 12, "metal")
        i.ellipse(20, 5, 28, 12, "metal")
    i.poly([(11, 3), (16, 6), (21, 3), (21, 6), (16, 9), (11, 6)], "metal")
    piping = "gold" if t >= 3 else "set"
    for y in (13, 18, 23):
        i.line([(7, y), (15, y)], 1, piping, shade="none", tone=1)
        i.line([(17, y), (25, y)], 1, piping, shade="none", tone=1)
    i.line([(16, 8), (16, 28)], 1.2, "metal", shade="none", tone=2)
    i.rect(15, 11, 17.5, 13.5, "gold")
    i.line([(7, 15.5), (15, 15.5)], 1, "glow", shade="none", tone=2)
    i.line([(17, 15.5), (25, 15.5)], 1, "glow", shade="none", tone=2)
    i.rect(18.5, 20, 24, 24, "set", shade="none", tone=0)
    if t >= 4:  # a medal on a ribbon
        i.rect(9, 16.5, 12, 19.5, "set", shade="none", tone=3)
        star = []
        for k in range(10):
            r = 3.2 if k % 2 == 0 else 1.4
            a = math.radians(-90 + k * 36)
            star.append((10.5 + r * math.cos(a), 22.5 + r * math.sin(a)))
        i.poly(star, "gold")
    if t >= 5:  # a jewelled bandolier
        i.line([(24, 6), (8, 27)], 2, "gold")
        for k in (0.3, 0.62):
            x, y = 24 - 16 * k, 6 + 21 * k
            i.ellipse(x - 1.6, y - 1.6, x + 1.6, y + 1.6, "set", shade="none", tone=3)
    return i


def plate(t=1):
    i = Icon()
    chest = [(9, 9), (23, 9), (25, 15), (23.5, 23), (16, 29.5), (8.5, 23), (7, 15)]
    if t >= 3:  # gilt rims
        i.poly([(8, 8), (24, 8), (26, 15), (24.5, 23.5), (16, 31), (7.5, 23.5), (6, 15)], "gold")
    i.poly(chest, "set")
    i.line([(16, 11), (16, 27)], 1, "glow", shade="none", tone=1)
    i.line([(17, 11), (17, 26)], 1, "set", shade="none", tone=1)
    i.line([(8.5, 23), (16, 29), (23.5, 23)], 1.6, "gold")
    i.line([(10, 17), (14, 19)], 1, "set", shade="none", tone=1)
    i.line([(22, 17), (18, 19)], 1, "set", shade="none", tone=1)
    if t >= 4:  # a great jewel and filigree
        i.line([(10, 13), (12, 15), (10, 18)], 1, "gold", shade="none", tone=2)
        i.line([(22, 13), (20, 15), (22, 18)], 1, "gold", shade="none", tone=2)
        i.ellipse(12, 13, 21, 22, "gold")
        i.ellipse(13.5, 14.5, 19.5, 20.5, "set")
        i.ellipse(14.5, 15.5, 16.5, 17.5, "glow", shade="none", tone=3)
    if t >= 5:  # spikes on the shoulders
        for x in (3, 7.5, 21, 25.5):
            i.poly([(x, 6), (x + 1.75, 0), (x + 3.5, 6)], "gold")
    i.poly([(11, 4), (21, 4), (20.5, 10), (11.5, 10)], "metal")
    i.ellipse(13, 2.5, 19, 6.5, "dark", shade="none", tone=1)
    for x0 in (2, 19):
        if t >= 3:
            i.ellipse(x0 - 0.5, 3, x0 + 11.5, 12.5, "gold")
        i.ellipse(x0 + 1, 9, x0 + 10, 16, "metal")
        i.ellipse(x0, 3.5, x0 + 11, 12, "metal")
        i.dot(int(x0 + 5.5), 6, "y")
    for x, y in ((11, 13), (21, 13), (12, 24), (20, 24)):
        i.dot(x, y, "y")
    return i


# ------------------------------------------------------------- accessories


def charm():
    i = Icon()
    i.line(arc(16, 9, 7, 8, 180, 360, 14), 1.2, "wood", shade="none", tone=1)
    i.ellipse(13, 8, 19, 13, "gold")
    i.poly([(16, 11), (23, 21), (22.5, 26), (16, 30.5), (9.5, 26), (9, 21)], "set")
    i.poly([(16, 12), (12, 21), (16, 28)], "glow", shade="flat")
    i.dot(13, 18, "L")
    return i


def ring():
    i = Icon()
    i.ellipse(5, 11, 27, 31, "gold")
    i.ellipse(9.5, 15.5, 22.5, 27, None)
    i.poly([(11, 8), (21, 8), (19, 14), (13, 14)], "gold")
    i.ellipse(10.5, 1, 21.5, 11.5, "set")
    i.ellipse(12.5, 3, 16, 6.5, "glow", shade="none", tone=2)
    i.dot(13, 4, "w")
    return i


def gem():
    i = Icon()
    i.poly([(9, 5), (23, 5), (29, 12), (3, 12)], "set", shade="none", tone=3)
    i.poly([(9, 5), (14, 5), (12, 12), (3, 12)], "glow", shade="none", tone=1)
    i.poly([(18, 5), (23, 5), (29, 12), (20, 12)], "set", shade="none", tone=2)
    i.poly([(3, 12), (29, 12), (16, 30)], "set", shade="none", tone=2)
    i.poly([(3, 12), (12, 12), (16, 30)], "set", shade="none", tone=3)
    i.poly([(20, 12), (29, 12), (16, 30)], "set", shade="none", tone=1)
    i.line([(3, 12), (29, 12)], 1, "set", shade="none", tone=0)
    i.dot(10, 7, "w")
    i.dot(11, 7, "L")
    return i


def amulet():
    i = Icon()
    for k in range(6):
        t = k / 6
        i.ellipse(2 + 10 * t, 1 + 12 * t, 4.5 + 10 * t, 3.5 + 12 * t, "gold", shade="flat")
        i.ellipse(27.5 - 10 * t, 1 + 12 * t, 30 - 10 * t, 3.5 + 12 * t, "gold", shade="flat")
    i.ellipse(7, 12, 25, 30, "gold")
    i.ellipse(9.5, 14.5, 22.5, 27.5, "gold", shade="none", tone=1)
    i.ellipse(11, 16, 21, 26, "set")
    i.ellipse(12.5, 17.5, 16, 21, "glow", shade="none", tone=2)
    i.dot(13, 18, "w")
    return i


def flask():
    i = Icon()
    i.ellipse(4, 10, 28, 31, "dark")
    i.rect(12.5, 5, 19.5, 13, "dark")
    i.poly([(5.5, 17), (26.5, 17), (27, 22), (23, 28.5), (9, 28.5), (5, 22)], "set")
    i.line([(6, 17), (26, 17)], 1, "glow", shade="none", tone=3)
    i.rect(11.5, 1, 20.5, 6, "wood")
    i.line([(8, 14), (10, 12)], 1, "cream", shade="none", tone=3)
    i.dot(14, 8, "w")
    i.dot(14, 9, "w")
    for x, y in ((12, 22), (17, 25), (20, 21), (15, 19)):
        i.dot(x, y, "L")
    return i


def coin():
    i = Icon()
    i.ellipse(4, 6, 30, 31, "gold", shade="none", tone=0)
    i.ellipse(2, 3, 28, 28, "gold")
    i.ellipse(5.5, 6.5, 24.5, 24.5, "gold", shade="none", tone=1)
    i.ellipse(6.5, 7.5, 23.5, 23.5, "gold")
    i.poly([(15, 9), (21, 15.5), (15, 22), (9, 15.5)], "set")
    i.poly([(15, 9), (15, 22), (9, 15.5)], "glow", shade="flat")
    i.dot(8, 7, "z")
    i.dot(7, 8, "z")
    return i


def pouch():
    i = Icon()
    i.ellipse(4, 12, 28, 31, "wood")
    i.poly([(11, 6), (21, 6), (20, 14), (12, 14)], "wood")
    i.line([(13, 7), (12.5, 12)], 1, "wood", shade="none", tone=1)
    i.line([(19, 7), (19.5, 12)], 1, "wood", shade="none", tone=1)
    i.rect(10, 12, 22, 14.5, "set")
    i.line([(13, 14), (9, 19), (11, 20)], 1.4, "set")
    i.line([(19, 14), (23, 19), (21, 20)], 1.4, "set")
    i.ellipse(13, 1, 19, 6.5, "gold")
    i.ellipse(12, 19, 20, 27, "set", shade="flat")
    i.dot(8, 17, "n")
    i.dot(9, 16, "n")
    return i


def lens():
    i = Icon()
    i.line([(18, 18), (29, 29)], 4.4, "wood")
    i.line([(17, 17), (20.5, 20.5)], 5, "gold")
    i.ellipse(1, 1, 23, 23, "metal")
    i.ellipse(4, 4, 20, 20, "set", shade="none", tone=3)
    i.ellipse(4, 4, 20, 20, "glow", shade="flat")
    i.line(arc(12, 12, 5.5, 5.5, 190, 260, 6), 1.2, "cream", shade="none", tone=3)
    i.dot(15, 16, "l")
    return i


def boots():
    i = Icon()
    for k in range(3):
        y = 6 + k * 3.6
        i.poly([(0.5 + k, y + 1.5), (10, y - 1), (10, y + 2), (1.5 + k, y + 4)], "cream")
    i.poly([(9, 4), (20, 4), (20, 18), (28, 21), (29, 27), (9, 27)], "set")
    i.rect(8, 2, 21, 7, "set", shade="none", tone=3)
    i.rect(8, 26, 30, 30, "wood")
    for y in (10, 14):
        i.line([(12, y), (17, y + 2)], 1, "cream", shade="none", tone=3)
        i.line([(17, y), (12, y + 2)], 1, "cream", shade="none", tone=3)
    i.rect(8, 22.5, 29, 24, "set", shade="none", tone=1)
    i.dot(25, 23, "y")
    return i


def die():
    i = Icon()
    i.poly([(16, 2), (29, 9), (16, 16), (3, 9)], "set", shade="none", tone=3)
    i.poly([(3, 9), (16, 16), (16, 31), (3, 24)], "set", shade="none", tone=2)
    i.poly([(29, 9), (16, 16), (16, 31), (29, 24)], "set", shade="none", tone=1)
    i.line([(3, 9), (16, 16), (29, 9)], 1, "glow", shade="none", tone=3)
    i.line([(16, 16), (16, 31)], 1, "set", shade="none", tone=0)
    pips = [(15, 8), (16, 8), (15, 9), (16, 9)]
    for x, y in ((7, 15), (11, 22), (20, 14), (22, 19), (25, 24)):
        pips += [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
    i.pixels(pips, "cream", shade="none", tone=2)
    return i


def glove():
    i = Icon()
    i.poly([(22, 14), (28, 10), (30, 13), (25, 20)], "set")
    for x0, top in ((7, 4), (11.5, 2), (16, 3), (20.5, 6)):
        i.rect(x0, top, x0 + 4, 14, "set")
        i.rect(x0, top + 5, x0 + 4, top + 7.5, "metal")
    i.poly([(7, 12), (25, 12), (25, 21), (21, 24), (11, 24), (7, 21)], "set")
    i.rect(9.5, 14, 22.5, 17, "metal")
    i.rect(8, 23, 24, 31, "metal")
    i.line([(8, 26.5), (24, 26.5)], 1, "metal", shade="none", tone=0)
    i.dot(16, 15, "y")
    return i


def belt():
    i = Icon()
    i.poly([(0, 12), (32, 10), (32, 20), (0, 22)], "wood")
    i.line([(0, 13.5), (32, 11.5)], 1, "wood", shade="none", tone=3)
    i.line([(0, 20.5), (32, 18.5)], 1, "wood", shade="none", tone=3)
    for x in (3, 27):
        i.ellipse(x, 14.5, x + 2, 16.5, "dark", shade="none", tone=0)
    i.rect(9, 6, 23, 26, "gold")
    i.rect(11.5, 8.5, 20.5, 23.5, None)
    i.rect(11.5, 11.5, 20.5, 20, "wood", shade="none", tone=1)
    i.ellipse(12, 11, 20, 20.5, "set")
    i.ellipse(13.5, 12.5, 16, 15, "glow", shade="none", tone=3)
    return i


SHAPES = {
    "bow": bow, "staff": staff, "wand": wand, "rod": rod, "torch": torch,
    "blaster": blaster, "cannon": cannon, "coat": coat, "robe": robe,
    "vest": vest, "plate": plate, "charm": charm, "ring": ring, "gem": gem,
    "amulet": amulet, "flask": flask, "coin": coin, "pouch": pouch,
    "lens": lens, "boots": boots, "die": die, "glove": glove, "belt": belt,
}  # fmt: skip


# Armor also changes shape as it is merged up (the owner: "more gilded and
# extravagant as you upgrade it"): new pieces at 3, 4 and 5 stars, saved as
# "<shape>@<stars>". gear_art.gd adds the gilding every item gets by stars.
TIERED = ("coat", "robe", "vest", "plate")


def render():
    out = {}
    for name, fn in SHAPES.items():
        out[name] = fn().letters()
        if name in TIERED:
            for t in (3, 4, 5):
                out["%s@%d" % (name, t)] = fn(t).letters()
    return out


def hexrgb(h):
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def tint_palette(tint):
    t = hexrgb(tint)
    mix = lambda a, b, k: tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))
    pal = {k: hexrgb(v) for k, v in FIXED.items()}
    pal["D"] = mix(t, (0, 0, 0), 0.62)
    pal["d"] = mix(t, (0, 0, 0), 0.36)
    pal["m"] = t
    pal["l"] = mix(t, (255, 255, 255), 0.38)
    pal["L"] = mix(t, (255, 255, 255), 0.7)
    return pal


def preview(icons, path, scale=4):
    tints = ["5fb0e8", "e8603c", "6cc070", "e8e060", "c07ce8", "e85a8c"]
    pad = 6
    cols = len(tints)
    names = list(icons)
    cell = N * scale + pad
    img = Image.new("RGB", (cols * cell + pad + 70, len(names) * cell + pad), (36, 30, 48))
    d = ImageDraw.Draw(img)
    for r, name in enumerate(names):
        d.text((4, pad + r * cell + N * scale // 2 - 6), name, fill=(255, 240, 200))
        for c, t in enumerate(tints):
            pal = tint_palette(t)
            ox, oy = 70 + pad + c * cell, pad + r * cell
            d.rectangle([ox - 1, oy - 1, ox + N * scale, oy + N * scale], fill=(22, 18, 30))
            for y, row in enumerate(icons[name]):
                for x, ch in enumerate(row):
                    if ch in pal:
                        d.rectangle(
                            [ox + x * scale, oy + y * scale, ox + x * scale + scale - 1,
                             oy + y * scale + scale - 1],
                            fill=pal[ch],
                        )  # fmt: skip
    img.save(path)


def write_gd(icons, path):
    lines = [
        "# gdlint: disable=max-file-lines,max-line-length",
        "extends RefCounted",
        "## Gear icon templates, 32x32, one letter per pixel. Generated by",
        "## tools/make_gear_icons.py; edit the tool, not this file. Letters:",
        "## . clear, o outline, D d m l L the set colour (dark to light), the rest",
        "## fixed colours (FIXED).",
        "",
        "const SIZE := %d" % N,
        'const TINTED := "%s"' % TINT_LETTERS,
        "const FIXED := {",
    ]
    lines += ['\t"%s": Color("%s"),' % (k, v) for k, v in FIXED.items()]
    lines += ["}", "", "const SHAPES := {"]
    for name, rows in icons.items():
        lines.append('\t"%s":' % name)
        lines.append("\t[")
        lines += ['\t\t"%s",' % row for row in rows]
        lines.append("\t],")
    lines += ["}", ""]
    with open(path, "w") as f:
        f.write("\n".join(lines))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview")
    args = ap.parse_args()
    icons = render()
    if args.preview:
        preview(icons, args.preview)
        return
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    write_gd(icons, os.path.join(root, "src", "ui", "menu", "gear_icons.gd"))
    print("wrote %d icons" % len(icons))


if __name__ == "__main__":
    main()
