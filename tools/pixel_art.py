"""Pixel primitives for the cast. Anchors and joints use integer pixels."""

import math
from PIL import Image

# Ink, deep leather, leather, bronze, brass, gold, ivory, white,
# cool steel ramp, skin ramp and a warm red ramp.
COMMON = dict(
    zip(
        "kbBtoGiwvmMSusSFqrR",
        (
            "211d2b 412e39 77483c a86543 e59a4e ffd575 fff1bd fffcf3 "
            "343144 4f5269 778599 bbcad2 a85b48 de8b5f ffb878 ffdaa0 752738 cc3f47 ff7853"
        ).split(),
    )
)
WAVE = [0, 1, 2, 1, 0, -1, -2, -1]


# The local origin is the collar (or the center of a creature).
class Cell:
    def __init__(self, colors, size=40):
        self.n = size
        self.pal = {**COMMON, **dict(zip("dahHLC", colors.split()))}
        self.data = {}
        self.offset = (0, 0)

    def at(self, x, y):
        self.offset = (x, y)

    def dot(self, x, y, c):
        x, y = round(x + self.offset[0]), round(y + self.offset[1])
        self.data[x, y] = c

    def stamp(self, x, y, pattern):
        for j, row in enumerate(pattern.strip().split()):
            for i, c in enumerate(row):
                if c != ".":
                    self.dot(x + i, y + j, c)

    def box(self, x, y, w, h, c):
        for j in range(h):
            for i in range(w):
                self.dot(x + i, y + j, c)

    def line(self, x, y, u, v, c, width=1):
        steps = max(1, abs(u - x), abs(v - y))
        for j in range(steps + 1):
            self.box(
                x + round((u - x) * j / steps) - width // 2,
                y + round((v - y) * j / steps) - width // 2,
                width,
                width,
                c,
            )

    def disc(self, x, y, rx, ry, c):
        for j in range(-ry, ry + 1):
            w = int((rx + 0.28) * math.sqrt(1 - (j / (ry + 0.28)) ** 2))
            self.box(x - w, y + j, w * 2 + 1, 1, c)

    def spark(self, x, y, c="L", r=2):
        self.line(x - r, y, x + r, y, c)
        self.line(x, y - r, x, y + r, c)
        self.dot(x, y, "w")

    def crescent(self, x, y, r, start, end, c="w", thick=2):
        for angle in range(start, end, 2):
            a = math.radians(angle)
            for t in range(
                1 + int(thick * math.sin(math.pi * (angle - start) / (end - start)))
            ):
                self.dot(
                    x + math.cos(a) * (r - t),
                    y + math.sin(a) * (r - t),
                    c if t == 0 else "L",
                )

    def finish(self):
        n = self.n
        image = Image.new("RGBA", (n, n))
        pixel = image.load()
        inks = {
            key: tuple(bytes.fromhex(value)) + (255,) for key, value in self.pal.items()
        }
        for (x, y), c in self.data.items():
            u, v = x + n // 2, y + n // 2
            if not (0 <= u < n and 0 <= v < n):
                raise ValueError((x, y, c))
            if (
                c not in "wL"
                or sum(
                    (x + a, y + b) in self.data
                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))
                )
                >= 3
            ):
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if (
                        (x + a, y + b) not in self.data
                        and 0 <= u + a < n
                        and 0 <= v + b < n
                    ):
                        pixel[u + a, v + b] = inks["k"]
            pixel[u, v] = inks[c]
        return image
