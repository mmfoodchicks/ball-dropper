"""Bake looping fire, blight, frost and charge animations into a single atlas."""

from pathlib import Path
from PIL import Image, ImageDraw

out = Image.new("RGBA", (128, 64))
for f in range(8):
    frame = Image.new("RGBA", (16, 64))
    d = ImageDraw.Draw(frame)
    for x, h in [(4, 5), (8, 9), (11, 4)]:
        for y in range(h + [0, 1, 2, 1, 0, -1, -2, -1][(f + x) % 8]):
            u = x + [0, 1, 1, 0, -1, -1, 0, 0][(y - f + x) % 8]
            w = max(0, 3 - y * 3 // h)
            d.line((u - w, 13 - y, u + w, 13 - y), "#ec4125")
            if w:
                d.line((u - w + 1, 13 - y, u + w - 1, 13 - y), "#ff9428")
    d.polygon([(5, 13), (8 + f % 2, 7), (9, 11), (11, 13)], "#fff68c")
    for x in [3, 12]:
        d.point((x, 7 - (f + x) % 8), "#ffe659")
    for x in (4, 11):
        t = (f + x * 3) % 8
        y = 29 - t
        x += int(t in (2, 3, 4))
        if t < 6:
            r = 1 + t // 3
            d.ellipse((x - r, y - r, x + r, y + r), "#67c239", "#2a572d")
            d.point((x, y - 1), "#ecff92")
        else:
            for s in (-1, 1):
                d.point((x + s * (t - 4), y - 2), "#aaff59")
                d.point((x + s * 2, y + 1), "#67c239")
    for x, h, s in [(8, 11, 0), (5, 7, -3), (11, 6, 3)]:
        tip = 46 - h
        d.polygon(
            [
                (x - 3, 45),
                (x - 3, tip + 4),
                (x + s, tip),
                (x + 2, tip + 4),
                (x + 2, 45),
            ],
            "#468fda",
        )
        d.polygon(
            [(x - 2, 44), (x - 2, tip + 4), (x + s, tip), (x, tip + 4)], "#affaff"
        )
        d.line((x + s, tip, x + 1, tip + 3), "#f4ffff")
    d.line((3 + f, 42 - f, 5 + f, 42 - f), "white")
    d.line((4 + f, 41 - f, 4 + f, 43 - f), "white")
    r = [2, 3, 4, 3, 2, 2, 1, 2][f]
    d.line((8 - r, 56, 8 + r, 56), "#ffdf47")
    d.line((8, 56 - r, 8, 56 + r), "#ffdf47")
    d.rectangle((7, 55, 9, 57), "#fffade")
    out.paste(frame, (16 * f, 0))
out.save(Path(__file__).resolve().parents[1] / "assets/sprites/item_fx.png")
