#!/usr/bin/env python3
"""Cut the sheets in art_in/ into the files the game loads.

    python3 tools/build_art.py

- menu_icons.png (12 x 3 of 32 px) becomes assets/ui/icons/NAME.png, each
  drawn 3 times as large with hard edges: the menu shows them smaller, at
  any size, and stays even that way.
- app_icon_front.png and app_icon_back.png (108 x 108 px, 4 times as large)
  become assets/app_icon/: the two layers Android cuts to shape, the
  one-colour layer for themed icons, and the plain icon for the rest.

The statues are cut by tools/make_town.py --export.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART_IN = ROOT / "art_in"
INK = (0x21, 0x1D, 0x2B)

ICON = 32
ICON_SCALE = 3
ICONS = (
    "account anvil camp campfire credits gold haptics help info lantern map music",
    "padlock privacy reset sfx shard stat_dmg stat_hp stat_level stat_rate stat_speed story sunrise",
    "tab_alliance tab_gear tab_settings tab_store terms trophy",
)

APP = 108
# The plain icon shows this much of the 108, as a phone does: 3 times as large.
APP_PLAIN = 72
APP_SCALE = 3
APP_CORNER = 11


def menu_icons(out: Path) -> int:
    sheet = Image.open(ART_IN / "menu_icons.png").convert("RGBA")
    n = 0
    for row, names in enumerate(ICONS):
        for col, name in enumerate(names.split()):
            x, y = col * ICON, row * ICON
            cell = sheet.crop((x, y, x + ICON, y + ICON))
            side = ICON * ICON_SCALE
            cell.resize((side, side), Image.NEAREST).save(out / (name + ".png"), optimize=True)
            n += 1
    return n


def app_icon(out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    layers = {}
    for name in ("front", "back"):
        big = Image.open(ART_IN / ("app_icon_%s.png" % name)).convert("RGBA")
        big.save(out / (name + ".png"), optimize=True)
        layers[name] = big.resize((APP, APP), Image.NEAREST)
    # Themed icons: Android paints whatever is solid here in one colour, so
    # the outline and the cracks stay open.
    mono = Image.new("RGBA", (APP, APP), (255, 255, 255, 0))
    for y in range(APP):
        for x in range(APP):
            p = layers["front"].getpixel((x, y))
            if p[3] and p[:3] != INK:
                mono.putpixel((x, y), (255, 255, 255, 255))
    mono.resize((APP * 4, APP * 4), Image.NEAREST).save(out / "mono.png", optimize=True)
    # Everything that takes one flat picture: the two layers, corners off.
    flat = layers["back"].copy()
    flat.alpha_composite(layers["front"])
    edge = (APP - APP_PLAIN) // 2
    flat = flat.crop((edge, edge, edge + APP_PLAIN, edge + APP_PLAIN))
    r = APP_CORNER
    for y in range(APP_PLAIN):
        for x in range(APP_PLAIN):
            dx = max(r - x - 0.5, x + 0.5 - (APP_PLAIN - r), 0)
            dy = max(r - y - 0.5, y + 0.5 - (APP_PLAIN - r), 0)
            if dx * dx + dy * dy > r * r:
                flat.putpixel((x, y), (0, 0, 0, 0))
    side = APP_PLAIN * APP_SCALE
    flat.resize((side, side), Image.NEAREST).save(out / "icon.png", optimize=True)


def main() -> None:
    n = menu_icons(ROOT / "assets/ui/icons")
    app_icon(ROOT / "assets/app_icon")
    print("wrote", n, "menu icons and the app icon")


if __name__ == "__main__":
    main()
