#!/usr/bin/env python3
"""Bake the deterministic game atlases with Python and Pillow."""

import os

from creature_frames import CREATURES, creature, boss
from hero_frames import HEROES, hero
from PIL import Image, ImageDraw

SCALE = 4
OUTDIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
OUTLINE = (20, 16, 28, 255)
PALE = (226, 234, 248)


def clamp(v):
    return max(0, min(255, int(v)))


def tint(c, f):
    return (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f))


class Px:
    def __init__(self, size):
        self.s = size
        self.img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        self.p = self.img.load()

    def set(self, x, y, c, a=255):
        if 0 <= x < self.s and 0 <= y < self.s:
            self.p[int(x), int(y)] = (c[0], c[1], c[2], a)

    def get_a(self, x, y):
        if 0 <= x < self.s and 0 <= y < self.s:
            return self.p[x, y][3]
        return 0

    def mask_pixels(self, inside):
        return [(x, y) for y in range(self.s) for x in range(self.s) if inside(x, y)]

    def glow(self, inside, color, spread=2, alpha=60):
        pts = self.mask_pixels(inside)
        for d in range(spread, 0, -1):
            a = int(alpha * (1.0 - (d - 1) / spread))
            for x, y in pts:
                for dx in range(-d, d + 1):
                    for dy in range(-d, d + 1):
                        if abs(dx) + abs(dy) <= d and self.get_a(x + dx, y + dy) == 0:
                            self.set(x + dx, y + dy, color, a)

    def fill(self, inside, base, rim=True):
        pts = self.mask_pixels(inside)
        if not pts:
            return
        ys = [y for (_, y) in pts]
        y0, y1 = min(ys), max(ys)
        h = max(1, y1 - y0)
        for x, y in pts:
            t = (y - y0) / h
            if t < 0.2:
                f = 1.16
            elif t < 0.52:
                f = 1.04
            elif t < 0.82:
                f = 0.92
            else:
                f = 0.62
            self.set(x, y, tint(base, f))
        if rim:
            for x, y in pts:
                if not inside(x - 1, y) and (y - y0) / h < 0.45:
                    self.set(x, y, tint(base, 1.26))

    def outline(self, color=OUTLINE):
        add = []
        for y in range(self.s):
            for x in range(self.s):
                if self.p[x, y][3] >= 200:
                    continue
                if any(
                    self.get_a(x + dx, y + dy) >= 200
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                ):
                    add.append((x, y))
        for x, y in add:
            self.p[x, y] = color

    def dots(self, pts, c, a=255):
        for x, y in pts:
            self.set(x, y, c, a)

    def save(self, name):
        img = self.img.resize((self.s * SCALE, self.s * SCALE), Image.NEAREST)
        img.save(os.path.join(OUTDIR, name + ".png"))
        return img


def circle(cx, cy, r):
    return lambda x, y: (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def bullet(c):
    px = Px(12)
    px.glow(circle(6, 6, 3), c, 2, 110)
    px.fill(circle(6, 6, 4), c)
    px.dots([(5, 5)], PALE)
    px.outline(tuple(tint(c, 0.3)) + (255,))
    return px


def ball_sprite():
    px, c = Px(14), (255, 214, 77)
    px.glow(circle(7, 7, 4), c, 2, 100)
    px.fill(circle(7, 7, 5), c)
    px.dots([(5, 5), (6, 4)], (255, 250, 220))
    px.outline((120, 80, 20, 255))
    return px


def gate_frame():
    w, h = 88, 30
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base = (235, 235, 245, 255)
    dim = (150, 150, 170, 255)
    d.rounded_rectangle([1, 1, w - 2, h - 2], radius=6, outline=base, width=2)
    d.rounded_rectangle(
        [3, 3, w - 4, h - 4], radius=5, outline=(90, 90, 110, 120), width=1
    )
    for x0, x1 in [(0, 5), (w - 6, w - 1)]:
        d.rectangle([x0, 2, x1, h - 3], fill=dim)
        d.rectangle([x0, 2, x1, 6], fill=base)
    img = img.resize((w * SCALE, h * SCALE), Image.NEAREST)
    img.save(os.path.join(OUTDIR, "gate_frame.png"))
    return img


def atlas(name, frames, rows, size=40):
    sheet = Image.new("RGBA", (8 * size, rows * size))
    for row in range(rows):
        for f in range(8):
            pose = frames(f, row)
            assert pose.size == (size, size) and pose.getbbox(), (name, row, f)
            sheet.paste(pose, (f * size, row * size))
    sheet.save(os.path.join(OUTDIR, name + ".png"))


def main():
    os.makedirs(OUTDIR, exist_ok=True)
    gallery = []
    for cid in HEROES:
        atlas("anim_" + cid, lambda f, row: hero(cid, f, row), 9)
        portrait = hero(cid, 0, 0)
        portrait.resize((160, 160), Image.NEAREST).save(
            os.path.join(OUTDIR, "char_" + cid + ".png")
        )
        gallery.append((cid, portrait))
    for cid in CREATURES:
        atlas("enemy_" + cid, lambda f, row: creature(cid, f, row), 5)
        gallery.append((cid, creature(cid, 0, 0)))
    atlas("boss", lambda f, row: boss(1 + row // 5, f, row % 5), 15, 64)
    for phase in (1, 2, 3):
        gallery.append(("phase %d" % phase, boss(phase, 0, 0)))
    bullet((255, 237, 140)).save("bullet_player")
    bullet((255, 115, 140)).save("bullet_enemy")
    ball_sprite().save("ball")
    gate_frame()
    sheet = Image.new("RGBA", (800, 760), "#201e38")
    d = ImageDraw.Draw(sheet)
    for i, (name, img) in enumerate(gallery):
        cx, cy = (i % 5) * 160 + 80, (i // 5) * 152 + 66
        n = 128 if img.width == 64 else 160
        sheet.alpha_composite(
            img.resize((n, n), Image.NEAREST), (cx - n // 2, cy - n // 2)
        )
        d.text((cx, cy + 62), name, fill="#ecedf9", anchor="mm")
    sheet.save(os.path.join(OUTDIR, "sheet_preview.png"))


if __name__ == "__main__":
    main()
