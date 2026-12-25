# Who Broke the Sun?

**Who Broke the Sun?** is a portrait-mode,
top-down roguelite where you fight 15 escalating waves, earn balls from elite
kills and clean wave clears, multiply them on physics-based dropper boards
(the Sieve, every five waves) and spend them on upgrades after each Sieve —
boss on wave 15, persistent gold/material meta between runs.

- Design document: [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md)
- Design → code mapping and tuning notes: [`docs/IMPLEMENTATION_NOTES.md`](docs/IMPLEMENTATION_NOTES.md)

## Playtest builds

Android uses the ARM64 debug preset and a separate playtest package. Windows
uses a single x86-64 executable with embedded game data. Progress is local
to each installation. Gold, materials, unlocks, sound, selected hero and
run records persist. Leaving the app pauses play. Ending the process ends
the current run.

## Running it

1. Install [Godot 4.4+](https://godotengine.org/download) (standard build).
2. Open this folder in the editor (`project.godot`) and press **F5**, or run
   `godot --path .` from a terminal.

The window is the phone-shaped 480×854 design resolution.

### Scrolling combat and pickups

Each five-wave area is 2,400 × 3,360 world pixels. Use crates and barricades
to break line of sight. Red arrows point to enemies and gold arrows lead to
loose balls. Walk over landed drops to collect them. At each area exit, you
can stay to collect all the remaining balls or leave them behind.

On the dropper, steer the stream as green charge bars empty. Each ball earns
only its strongest multiplier. Wave 5 tops out at ×4 and wave 10 at ×6.
The red gates scale with the bank.

### Character animation

Run `python3 tools/make_sprites.py` with Pillow installed to regenerate the
art. Original pixel maps, palettes and poses live in `tools/hero_frames.py`
and `tools/creature_frames.py`. Every row has eight frames.

- Heroes use 40×40 cells in `anim_<id>.png`. Rows 0–2 cover idle, run and
  attack. Rows 3–6 keep the feet moving through four firing poses. Rows 7
  and 8 show recoil from damage and defeat. The menu previews the same art.
- Enemies use 40×40 cells in `enemy_<id>.png`. The five rows cover idle,
  movement, attack, hit and defeat. The boss has three sets of these rows
  with 64×64 cells in `boss.png`.
- Idle and menu poses advance at 10 fps. In combat, distance drives the
  stride and attacks follow the actual firing, hop and charge timers.
  Defeat animations persist separately after collision and targeting end.

The UI uses DM Sans Bold under the SIL Open Font License in `assets/font/OFL.txt`.

### Content at a glance

- **Campaign + story** (`docs/STORY.md`). The sun broke and fell as the
  Orbfall; Wardens hoard its light, and the Lamplighter relights the Wicks
  (your heroes) who go down to bring it home. Beat a ring's Warden (the
  wave-15 boss) 3 times to unlock the **MEGA RUN**: 20 waves and the
  Eclipse. Beating it opens the gate to the next ring, which costs the
  Lantern everything: gold, materials, permanent upgrades and feature
  unlocks (heroes stay; the game asks first). Each ring has tougher
  enemies (x1.7 HP) and adds +25% gold forever. Every boss shard reveals a
  memory of how the sun broke. Tap the ring line on the title for the story.
- **7 playable characters**. Ranger, Ember and Fern are available immediately.
  Every fourth Ember volley deals area damage. Fern heals 4 HP on an elite
  kill. Unlock Blitz, Bastion, Jinx and Volt with materials from boss wins.
- **3 biomes** (Foundry / Mire / Void), shuffled per run, one per 5-wave
  segment. Each tints the arena and supplies its own enemy roster.
- **15 enemy kinds** — 9 peon-class (swarmers, weavers, turrets, hoppers,
  splitters, teleporters, tanks) and 6 ball-dropping elites (charger,
  shield-cycler, sniper, brood spawner, self-detonator, burst caster) — plus
  the universal 3-phase boss.
- **Ball economy** — balls are scarce (a few hundred per run) and are the
  upgrade currency. Elites pay a small guaranteed drop; clearing a wave
  without taking damage pays a bonus that can out-earn all elite drops
  (×1.5 for a flawless wave), so better play buys more.
  A shop opens after every wave: no purchase limit, but each upgrade bought
  adds 4 balls to the next price (`Balance.upgrade_cost`).
- **35 in-run upgrades** across the 5 GDD categories, with **16 hidden
  synergy pairs** (8 beneficial, 8 detrimental, Isaac-style): offer cards
  hint "◆ SYNERGY?" when a pick would complete a pair, but the polarity is
  only revealed after committing.

### Controls

| Input | Combat | Dropper |
|---|---|---|
| First finger anywhere / WASD·arrows | move (either thumb, one-handed) | — |
| Second finger while moving | manual aim + fire | — |
| No aim input | auto-aim + auto-fire | — |
| Tap / drag anywhere | — | set drop position (also mid-drop) |
| DROP button | — | release the whole ball bank |

Mouse emulates touch. Escape or Android Back pauses and resumes combat or the board.
Use How to Play on the title screen for the guide and save reset.

## Verification

Run the checks below from the project root. CI uses Godot 4.4.1.
The playtest builds use 4.7.2.

```sh
godot --headless --import
godot --headless --fixed-fps 60 tests/playtest.tscn

# Pure-logic suite: balance formulas, board generation + fairness
# validation, ball physics termination, upgrade pool, save roundtrip.
godot --headless --path . --script res://tests/smoke.gd

# Sample 24 deterministic 420-ball streams per board tier.
godot --headless --fixed-fps 60 tests/payouts.tscn

# Full end-to-end run: a bot plays title -> waves 1-15 -> both dropper
# boards -> upgrades -> boss -> victory at 8x speed and exits 0 on success.
godot --headless --path . -- --autoplay --god --turbo --quit-on-end
# Same for the 20-wave mega run, which must clear the area.
godot --headless --path . -- --autoplay --god --turbo --quit-on-end --mega
# Balance checks: --reaction=0.25 (human-like bot), --meta=N (every Town
# building at level N), --town=N (Lantern at N, every building and statue it
# allows at its cap; --statues=N sets the statues to level N instead and
# --no-statues leaves them out),
# --shop=none (never buy), --area=N, --hero=ID.

# --old-title starts on the legacy title screen instead of the main menu.

# Menu screenshots (needs a display; Xvfb works):
xvfb-run -a -s "-screen 0 1400x2400x24" godot --path . --rendering-driver opengl3 tests/menu_shots.tscn -- --out=/tmp/shots

# Normal damage and a fresh profile. Change the hero ID to test another hero.
godot --headless --fixed-fps 60 -- --autoplay --hero=ember --turbo --quit-on-end
```

Static checks: `pip install "gdtoolkit==4.*"` then `gdlint src tests` and
`gdformat --check src tests` (a `.gdlintrc` is included).

## Local exports

Install matching Godot export templates and configure the Android SDK, JDK
and local debug keystore for the Android build. The presets use the
Compatibility renderer. The playtest ID is `com.mmfoodchicks.orbfallarena.playtest`:
it keeps the old name on purpose, so updates install over older builds and
saves stay.
Keep signing credentials outside Git.

```sh
mkdir -p build
godot --headless --export-debug Android build/Who-Broke-the-Sun.apk
godot --headless --export-release Windows build/Who-Broke-the-Sun.exe
godot --headless --export-release Linux build/Who-Broke-the-Sun.x86_64
```

No local toolchain: run the `apk` workflow from the Actions tab. It exports
the same Android debug preset in CI, signed with that image's throwaway
debug key, and attaches the APK to the run as an artifact.

### Device checks before release

- Check readability and touch targets on a tall phone and a small screen.
- Hold both sticks, background the app, return and resume. Check audio
  and verify that no movement sticks after a finger lifts over the HUD.
- Steer both boards through dense gate chains. Watch frame pacing and audio.
- Win or lose, spend rewards, close the app and check the shop after relaunch.

## Project layout

```
project.godot          # portrait 480x854 design, canvas_items + expand stretch
main.tscn              # single minimal scene; everything is built from code
src/
  main.gd              # core-loop state machine + autoplay/turbo harness
  balance.gd           # EVERY tuning knob and scaling formula
  run_state.gd         # one run's stats, bank, flags
  upgrades.gd          # in-run upgrade pool (5 GDD categories) + offers
  autoload/meta.gd     # gold, Shards, Town, building levels, deeds, unlocks (JSON save)
  town.gd              # Town rules: grid, placement, Lantern steps and caps
  town_decor.gd        # decorations: ornaments, Glow, statues and their deeds
  autoload/sfx.gd      # procedural sound effects, buses, haptics
  autoload/music.gd    # the music: a loop for each place, layers that follow the health
  combat/              # arena controller, hero, enemies, boss, bullets, hazards
  dropper/             # board generation + validation, ball physics, gates
  ui/                  # HUD, virtual joysticks, in-run screens (built in code)
  ui/menu/             # main menu: tab bar, pages, trail map (map_page,
                       # trail_map), the Town (town_page, town_view, town_iso,
                       # town_art: generated)
  ui/ui_theme.gd       # the menu Theme: generated frames, Cinzel + DM Sans
  fx/                  # floating numbers, particles, screen shake
tests/smoke.gd         # headless logic test suite (smoke_decor.gd: decorations)
tests/playtest*.gd     # touch-driven playtest: core harness + run cases, menu cases
tests/menu_shots.tscn  # renders every menu page at 3 screen sizes (needs a display)
tools/make_ui.py       # generates assets/ui (frames, buttons, backdrop)
tools/build_art.py     # cuts art_in/ into the menu icons and the app icon
tools/make_town.py     # voxel Town art: --export writes assets/town and
                       # src/ui/menu/town_art.gd; --tiers / --mockup / --decor
                       # draw sheets
tools/town_flags.py    # flags and banners as 14x10 pixel patterns, by code
tools/make_music.py    # generates the menu music loop (make_fight_music.py: the waves')
tools/make_shots.py    # generates each hero's shot sound
tools/make_score.py    # generates the fight's tension layers, the boss's and the Sieve's
                       # music (synth.py: the instruments)
docs/                  # design doc, implementation notes, MENU_PLAN.md
```

## Open design questions

Parked decisions where the GDD allows more than one reading — current
prototype behavior noted; see `docs/IMPLEMENTATION_NOTES.md` for detail:

1. **Upgrade cadence** — a ball-priced shop after every wave, no purchase
   cap, linear price growth. There is no automatic per-wave damage or
   fire-rate growth: upgrades and permanent meta perks carry all power, so
   a run that skips upgrades should lose. Is the late game too hard for
   real players?
2. **Post-boss dropper** — the GDD lists boss-specific boards under future
   ideas; currently the boss bank converts straight to gold on victory.
3. **Defeat consolation** — dying still pays `wave×12` plus 0.5 gold per
   ball earned (bank + balls spent in the shop) so early runs progress the
   meta. Keep?
4. **Reroll pricing** — `3 + wave` balls, doubling per reroll within a shop.
   Cheap enough to be tempting, expensive enough to sting?
5. **Orientation** — portrait-locked per the GDD recommendation; landscape
   would need a HUD relayout only.
