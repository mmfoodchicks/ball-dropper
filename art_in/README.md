# Astra's pieces that code has to cut first

The game ignores this folder. Two scripts turn the sheets into what it loads:

- `python3 tools/build_art.py`: `menu_icons.png` into `assets/ui/icons/`,
  the two `app_icon_*.png` into `assets/app_icon/`.
- `python3 tools/make_town.py --export`: the four `statue_*.png` into the
  Town, in stone, bronze and gold.

Astra: a new version of one of these goes here under the same name. The
sizes are in [docs/ASTRA_LIST.md](../docs/ASTRA_LIST.md). Claude runs the
scripts.
