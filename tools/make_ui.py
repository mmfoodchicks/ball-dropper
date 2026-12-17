"""Generate the menu theme art: "the Lantern at night".

Frames, buttons and the backdrop are smooth (not pixel art). They are drawn
at TEXEL x the size they appear on screen and supersampled, so they stay
crisp on high-density phones. src/ui/frame_box.gd draws the 9-slice frames
back at 1/TEXEL scale. Icons are game-icons.net SVGs (CC BY 3.0, see
tools/ui_src/icons/CREDITS.md) rasterised with a gradient fill and an ink
outline.

Needs Pillow, numpy and cairosvg:  python3 tools/make_ui.py
"""

import io
import math
import os
import random

import cairosvg
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui")
ICON_SRC = os.path.join(ROOT, "tools", "ui_src", "icons")
TEXEL = 3  # texture pixels per on-screen unit
SUPER = 2  # extra supersampling while drawing

NIGHT0, NIGHT1 = (11, 10, 20), (30, 22, 52)
IRON, IRON_D, IRON_L = (40, 34, 54), (22, 18, 32), (78, 68, 98)
BRASS, BRASS_L, BRASS_D = (185, 135, 58), (246, 206, 122), (104, 68, 28)
AMBER, EMBER, CREAM = (255, 200, 96), (255, 138, 61), (255, 241, 200)
INK = (8, 6, 12)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def vgrad(w, h, top, bot):
    top = tuple(top) + ((255,) if len(top) == 3 else ())
    bot = tuple(bot) + ((255,) if len(bot) == 3 else ())
    t = np.linspace(0, 1, max(1, h))[:, None, None]
    a = np.array(top, float)[None, None, :]
    b = np.array(bot, float)[None, None, :]
    arr = np.broadcast_to(a + (b - a) * t, (h, w, 4)).astype(np.uint8)
    return Image.fromarray(np.ascontiguousarray(arr), "RGBA")


def rr_mask(size, box, r):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle(box, max(0, r), fill=255)
    return m


def ell_mask(size, box):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).ellipse(box, fill=255)
    return m


class Art:
    """A canvas measured in on-screen units; drawn at TEXEL * SUPER."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.k = TEXEL * SUPER
        self.im = Image.new("RGBA", (int(w * self.k), int(h * self.k)), (0, 0, 0, 0))

    def s(self, v):
        return int(round(v * self.k))

    def box(self, x0, y0, x1, y1):
        return [self.s(x0), self.s(y0), self.s(x1) - 1, self.s(y1) - 1]

    def fill_rr(self, x0, y0, x1, y1, r, top, bot=None):
        bot = bot or top
        m = rr_mask(self.im.size, self.box(x0, y0, x1, y1), self.s(r))
        g = vgrad(self.im.size[0], self.s(y1) - self.s(y0), top, bot)
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        layer.paste(g, (0, self.s(y0)))
        self.im.paste(layer, (0, 0), m) if False else self._comp(layer, m)

    def fill_ell(self, x0, y0, x1, y1, top, bot=None):
        bot = bot or top
        m = ell_mask(self.im.size, self.box(x0, y0, x1, y1))
        g = vgrad(self.im.size[0], max(1, self.s(y1) - self.s(y0)), top, bot)
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        layer.paste(g, (0, self.s(y0)))
        self._comp(layer, m)

    def _comp(self, layer, mask):
        a = np.array(layer.getchannel("A"), float) * (np.array(mask, float) / 255.0)
        layer.putalpha(Image.fromarray(a.astype(np.uint8), "L"))
        self.im.alpha_composite(layer)

    def stroke_rr(self, x0, y0, x1, y1, r, col, width):
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).rounded_rectangle(
            self.box(x0, y0, x1, y1), self.s(r), outline=col, width=max(1, self.s(width))
        )
        self.im.alpha_composite(layer)

    def glow(self, cx, cy, rx, ry, col, alpha):
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse(self.box(cx - rx, cy - ry, cx + rx, cy + ry), fill=col + (alpha,))
        self.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(self.s(min(rx, ry) * 0.45))))

    def rivet(self, x, y, r=3.0):
        self.fill_ell(x - r - 1, y - r - 1, x + r + 1, y + r + 1, INK)
        self.fill_ell(x - r, y - r, x + r, y + r, BRASS_L, BRASS_D)
        self.fill_ell(x - r * 0.6, y - r * 0.75, x + r * 0.05, y - r * 0.1, CREAM + (190,))

    def save(self, name):
        out = self.im.resize((int(self.w * TEXEL), int(self.h * TEXEL)), Image.LANCZOS)
        out.save(os.path.join(OUT, name))
        return out


# ---------------------------------------------------------------- frames


def panel(name, fill, rivets=True, inner=True, radius=12, size=48):
    a = Art(size, size)
    e = size
    a.fill_rr(0, 0, e, e, radius, INK)
    a.fill_rr(1.5, 1.5, e - 1.5, e - 1.5, radius - 1.5, BRASS_L, BRASS_D)
    a.fill_rr(4.5, 4.5, e - 4.5, e - 4.5, radius - 4, INK)
    a.fill_rr(5.5, 5.5, e - 5.5, e - 5.5, radius - 5, fill[0], fill[1])
    if inner:
        a.stroke_rr(8.5, 8.5, e - 8.5, e - 8.5, radius - 8, AMBER + (70,), 1)
    if rivets:
        for x, y in [(10, 10), (e - 10, 10), (10, e - 10), (e - 10, e - 10)]:
            a.rivet(x, y, 2.6)
    a.save(name)


def button(name, top, bot, rim, gloss=46, radius=12, size=48, pressed=False):
    a = Art(size, size)
    e = size
    a.fill_rr(0, 0, e, e, radius, INK)
    if pressed:
        top, bot = lerp(top, INK, 0.18), lerp(bot, INK, 0.12)
    a.fill_rr(2, 2, e - 2, e - 2, radius - 2, top, bot)
    if gloss and not pressed:
        a.fill_rr(5, 4, e - 5, e * 0.46, radius - 4, (255, 255, 255, gloss))
    a.stroke_rr(2, 2, e - 2, e - 2, radius - 2, rim + (150,), 1)
    if pressed:
        a.fill_rr(2, 2, e - 2, 6, radius - 2, (0, 0, 0, 60))
    a.save(name)


def round_button(name, size=44):
    a = Art(size, size)
    a.fill_ell(0, 0, size, size, INK)
    a.fill_ell(2, 2, size - 2, size - 2, IRON_L, IRON_D)
    a.fill_ell(5, 4, size - 5, size * 0.5, (255, 255, 255, 20))
    layer = Image.new("RGBA", a.im.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse(a.box(2, 2, size - 2, size - 2), outline=BRASS + (200,), width=a.s(1.2))
    a.im.alpha_composite(layer)
    a.save(name)


def orb(name, size=88, lit=True):
    """The raised PLAY tab: brass ring around a glowing orb."""
    a = Art(size, size)
    c = size / 2
    a.fill_ell(0, 0, size, size, INK)
    a.fill_ell(2.5, 2.5, size - 2.5, size - 2.5, BRASS_L, BRASS_D)
    ri = c - 8
    a.fill_ell(c - ri - 1.5, c - ri - 1.5, c + ri + 1.5, c + ri + 1.5, INK)
    hot, cold = (CREAM, EMBER) if lit else ((200, 170, 120), (110, 60, 30))
    steps = 36
    for k in range(steps, 0, -1):
        t = k / steps
        r = ri * t
        ox, oy = ri * 0.22 * (1 - t), -ri * 0.22 * (1 - t)
        a.fill_ell(c - r + ox, c - r + oy, c + r + ox, c + r + oy, lerp(hot, cold, t))
    a.fill_ell(c - ri * 0.55, c - ri * 0.85, c + ri * 0.15, c - ri * 0.35, (255, 255, 255, 70))
    a.save(name)


def badge(name, size=14):
    a = Art(size, size)
    a.fill_ell(0, 0, size, size, INK)
    a.fill_ell(1.5, 1.5, size - 1.5, size - 1.5, (255, 92, 72), (190, 28, 30))
    a.fill_ell(4, 3, size - 6, size * 0.45, (255, 255, 255, 90))
    a.save(name)


def slider_parts():
    a = Art(24, 12)
    a.fill_rr(0, 0, 24, 12, 6, INK)
    a.fill_rr(1.5, 1.5, 22.5, 10.5, 4.5, IRON_D, (14, 11, 22))
    a.save("slider_track.png")
    a = Art(24, 12)
    a.fill_rr(0, 0, 24, 12, 6, INK)
    a.fill_rr(1.5, 1.5, 22.5, 10.5, 4.5, (255, 214, 120), (226, 118, 38))
    a.save("slider_fill.png")
    a = Art(26, 26)
    a.fill_ell(0, 0, 26, 26, INK)
    a.fill_ell(2, 2, 24, 24, BRASS_L, BRASS_D)
    a.fill_ell(6, 5, 16, 11, (255, 255, 255, 110))
    a.save("slider_grabber.png")


def toggle(name, on):
    a = Art(52, 28)
    a.fill_rr(0, 0, 52, 28, 14, INK)
    if on:
        a.fill_rr(2, 2, 50, 26, 12, (255, 214, 120), (226, 118, 38))
    else:
        a.fill_rr(2, 2, 50, 26, 12, IRON_D, (14, 11, 22))
    kx = 38 if on else 14
    a.fill_ell(kx - 11, 3, kx + 11, 25, INK)
    a.fill_ell(kx - 10, 4, kx + 10, 24, CREAM if on else IRON_L, BRASS_L if on else IRON_D)
    a.save(name)


# ---------------------------------------------------------------- backdrop


def backdrop(name, w=480, h=1040, scale=1.5):
    """Night gradient, cracked sun at the top, falling orb streaks."""
    W, H = int(w * scale), int(h * scale)
    k = scale
    y = np.linspace(0, 1, H)[:, None]
    x = np.linspace(-1, 1, W)[None, :]
    mix = np.clip(1 - np.abs(y - 0.45) * 1.6, 0, 1)
    vig = np.clip(1 - 0.45 * (x * x + ((y - 0.42) * 1.6) ** 2), 0.55, 1)
    rgb = np.zeros((H, W, 3))
    for i in range(3):
        rgb[..., i] = (NIGHT0[i] + (NIGHT1[i] - NIGHT0[i]) * mix) * vig
    im = Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")
    cx, cy = W // 2, int(150 * k)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    R = int(190 * k)
    for r in range(R, 0, -2):
        t = 1 - r / R
        g.ellipse([cx - r, cy - r, cx + r, cy + r], fill=lerp(EMBER, AMBER, t) + (int(70 * t**1.8),))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(6 * k)))
    sun = Image.new("RGBA", (W * 2, H * 2), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sun)
    c2 = (cx * 2, cy * 2)
    r2 = int(46 * k * 2)
    sd.ellipse([c2[0] - r2, c2[1] - r2, c2[0] + r2, c2[1] + r2], fill=CREAM + (240,))
    u = k * 2
    crack = [(-30, -22), (-14, -8), (-18, 6), (2, 14), (8, 34)]
    sd.line([(c2[0] + px * u, c2[1] + py * u) for px, py in crack], fill=(90, 40, 22), width=int(2.2 * u), joint="curve")
    sd.line([(c2[0] - 14 * u, c2[1] - 8 * u), (c2[0] + 16 * u, c2[1] - 26 * u)], fill=(90, 40, 22), width=int(1.6 * u))
    im.alpha_composite(sun.resize((W, H), Image.LANCZOS))
    rng = random.Random(7)
    st = Image.new("RGBA", (W * 2, H * 2), (0, 0, 0, 0))
    sd = ImageDraw.Draw(st)
    for i in range(70):
        x0, y0 = rng.uniform(0, W * 2), rng.uniform(40 * u, H * 2 - 60 * u)
        ln = rng.uniform(14, 40) * u
        a0 = rng.randrange(60, 150)
        for j in range(12):
            t0, t1 = j / 12, (j + 1) / 12
            sd.line(
                [(x0 - ln / 3 * (1 - t0), y0 - ln * (1 - t0)), (x0 - ln / 3 * (1 - t1), y0 - ln * (1 - t1))],
                fill=AMBER + (int(a0 * t1),),
                width=max(1, int(1.4 * u)),
            )
        rr = (1.6 if i % 3 else 2.4) * u
        sd.ellipse([x0 - rr, y0 - rr, x0 + rr, y0 + rr], fill=CREAM + (220,))
    im.alpha_composite(st.resize((W, H), Image.LANCZOS))
    im.convert("RGB").save(os.path.join(OUT, name), optimize=True)


# ---------------------------------------------------------------- icons

AMBER_G = ((255, 230, 150), (225, 122, 40))
BRONZE_G = ((250, 230, 180), (190, 140, 70))
GREY_G = ((150, 140, 168), (82, 74, 100))
SHARD_G = ((225, 205, 255), (130, 90, 230))
GOLD_G = ((255, 236, 150), (205, 135, 40))
CREAM_G = ((255, 246, 220), (210, 190, 150))

# (output name, svg file, gradient, outline width in screen units)
ICONS = [
    ("tab_store", "delapouite_shop", AMBER_G),
    ("tab_gear", "lorc_battle-gear", AMBER_G),
    ("tab_alliance", "lorc_flying-flag", GREY_G),
    ("tab_settings", "lorc_cog", AMBER_G),
    ("padlock", "lorc_padlock", CREAM_G),
    ("gold", "delapouite_two-coins", GOLD_G),
    ("shard", "lorc_crystal-growth", SHARD_G),
    ("map", "lorc_treasure-map", AMBER_G),
    ("camp", "delapouite_village", AMBER_G),
    ("stat_hp", "skoll_hearts", BRONZE_G),
    ("stat_dmg", "lorc_crossed-swords", BRONZE_G),
    ("stat_rate", "lorc_rolling-energy", BRONZE_G),
    ("stat_speed", "lorc_sprint", BRONZE_G),
    ("stat_level", "lorc_gear-hammer", BRONZE_G),
    ("music", "delapouite_musical-notes", AMBER_G),
    ("sfx", "delapouite_speaker", AMBER_G),
    ("haptics", "delapouite_vibrating-smartphone", AMBER_G),
    ("help", "sbed_help", AMBER_G),
    ("story", "lorc_scroll-unfurled", AMBER_G),
    ("privacy", "delapouite_padlock-open", AMBER_G),
    ("terms", "delapouite_scroll-quill", AMBER_G),
    ("credits", "delapouite_spell-book", AMBER_G),
    ("reset", "delapouite_trash-can", ((255, 170, 150), (190, 60, 50))),
    ("account", "delapouite_person", GREY_G),
    ("lantern", "lorc_lantern-flame", AMBER_G),
    ("trophy", "lorc_trophy", AMBER_G),
    ("sunrise", "lorc_sunrise", AMBER_G),
    ("anvil", "lorc_anvil", AMBER_G),
    ("campfire", "lorc_campfire", AMBER_G),
    ("info", "delapouite_info", AMBER_G),
]


def icon(out_name, svg_name, grad, size=32, outline=1.6):
    """size is the on-screen size; the PNG is TEXEL x that."""
    with open(os.path.join(ICON_SRC, svg_name + ".svg")) as f:
        svg = f.read()
    # game-icons ship a black background square; keep only the glyph.
    svg = svg.replace('<path d="M0 0h512v512H0z"/>', "")
    px = size * TEXEL * SUPER
    pad = int(outline * TEXEL * SUPER) + 2
    glyph = Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=px - 2 * pad, output_height=px - 2 * pad)))
    a = Image.new("L", (px, px), 0)
    a.paste(glyph.getchannel("A"), (pad, pad))
    ring = a.filter(ImageFilter.MaxFilter(2 * (pad - 2) + 1))
    im = Image.new("RGBA", (px, px), INK + (0,))
    im.putalpha(ring)
    fill = vgrad(px, px, grad[0], grad[1])
    fill.putalpha(a)
    im.alpha_composite(fill)
    im.resize((size * TEXEL, size * TEXEL), Image.LANCZOS).save(os.path.join(OUT, "icons", out_name + ".png"))


def main():
    os.makedirs(os.path.join(OUT, "icons"), exist_ok=True)
    panel("panel.png", (IRON, IRON_D))
    panel("panel_plain.png", (IRON, IRON_D), rivets=False, inner=False)
    panel("panel_bar.png", (IRON_D, (14, 11, 22)), rivets=False, inner=False, radius=10)
    panel("panel_chip.png", ((52, 40, 66), (30, 24, 42)), rivets=False, inner=False, radius=16)
    panel("panel_inset.png", ((26, 21, 36), (18, 15, 26)), rivets=False, inner=False, radius=10)
    panel("panel_warm.png", ((96, 66, 34), (56, 36, 20)), rivets=False, inner=False, radius=10)
    for state, pressed in (("", False), ("_pressed", True)):
        button("btn_primary%s.png" % state, (255, 214, 120), (226, 118, 38), CREAM, pressed=pressed)
        button("btn_secondary%s.png" % state, IRON_L, IRON_D, BRASS, gloss=18, pressed=pressed)
        button("btn_mega%s.png" % state, (176, 120, 255), (78, 40, 150), (225, 205, 255), pressed=pressed)
        button("btn_danger%s.png" % state, (200, 80, 70), (110, 30, 30), (255, 190, 170), gloss=22, pressed=pressed)
    button("btn_disabled.png", (58, 52, 66), (36, 32, 44), (90, 82, 100), gloss=0)
    round_button("round.png")
    orb("orb.png")
    badge("badge.png")
    slider_parts()
    toggle("toggle_on.png", True)
    toggle("toggle_off.png", False)
    backdrop("backdrop.png")
    for name, svg, grad in ICONS:
        icon(name, svg, grad)
    print("wrote", len(os.listdir(OUT)) - 1, "frames and", len(ICONS), "icons to", OUT)


if __name__ == "__main__":
    main()
