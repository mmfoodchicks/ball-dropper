# Item effects: handoff for the art pass

The owner has asked Astra to redo the in-game effects that items cause. This
note says where each effect is drawn and what has to stay true while it
changes. The item icons (`assets/icons/items/`) are already Astra's.

## 1. How effects are made

Almost every effect is drawn in code, in a Godot `_draw()` function, with
circles, arcs and lines. Only a few use image files:

| Image | Used for |
|---|---|
| `assets/sprites/pal_*.png` | The companions (Gun Drone, Ghost, Fetch Drone, Medic, Guard Pup, Courier and its parcel) |
| `assets/sprites/gate_frame.png` | The Doubling Gate |
| `assets/sprites/ball.png` | Ball pickups and the Plinko Pal |

An effect can stay as drawing code, or become a sprite or sprite sheet. Put
new PNGs in `assets/sprites/` and `preload` them in the file that draws the
effect. Pixel art needs no import settings: the project's default texture
filter is already "nearest".

## 2. Where each effect lives

| File | What it draws |
|---|---|
| `src/combat/bullet.gd` `_draw` | How a shot looks: its glow, the lobbed arc with a shadow (Lob Shell), a charged shot, the Gold Round, Hang Fire's ring, Phase Rounds' see-through shots, and enemy shots |
| `src/combat/shots.gd` `shot_tint` | A shot's colour from its strongest payload: blast or lob orange, burn amber, chill ice blue, chain pale yellow, phasing violet, plain gold. The `fx` calls in this file are the hit effects (bursts, blast rings, chain zaps) |
| `src/fx/fx.gd` | Shared pieces: particle bursts, blast rings, chain and lightning zaps, floating text, screen shake, death falls. A change here changes many items at once |
| `src/combat/ground.gd` | Things on the floor: Cinder Trail and Scorched Earth fire patches, Mason's Trowel walls, the Afterimage decoy |
| `src/combat/hero.gd` `_draw` and its `fx` calls | Block charges from Kinetic Ward, Pocket Shield and Brimful (a ring, plus a pip for each when there are more), Back to the Wall's stone arc, hurt flashes, the attack flash |
| `src/combat/enemy.gd` `_draw` | Static Charge sparks, the Ember Pact glow on enraged elites, the elite ring, shields, an exploding enemy's fuse and blast warning |
| `src/combat/companions.gd` `_draw` | The companions and the Courier's parcels |
| `src/combat/doubling_gate.gd` | The Doubling Gate |
| `src/combat/arena.gd` | Arena-wide text and bursts: oath lines, wave and frenzy banners, ball pickups |
| `src/dropper/dropper.gd` | The Sieve board and its items (pegs, gates, ball effects) |

## 3. What has to stay true

- **Looks only.** Don't change what an effect does: no damage, timing,
  speed, radius or spawn changes. If a look needs a number, make it a local
  `const` in the file that draws it.
- **Warnings show the real reach.** A blast ring, an exploding enemy's fuse circle, a
  boss hazard and a fire patch are drawn at the size they actually hit.
  Players read these, so keep using the same radius values.
- **Enemy shots must never look like yours.** Yours are warm (gold, amber,
  ice); enemy shots are pink-red. Keep them easy to tell apart at a glance.
- **Phones.** A strong build puts 100+ shots on screen, and effects stack
  on top of that. Keep each shot's draw cheap, cap particle counts, and
  don't create objects every frame. Avoid a shader per bullet.
- **Colours.** Payload colours (section 2) match the icons and the card
  stage colours. If one changes, change it everywhere it appears.

## 4. Working alongside the balance pass

Claude is re-tuning difficulty (phase E) in these files at the same time.
Please leave them alone, to avoid merge conflicts:

- `src/balance.gd`, `src/run_state.gd`, `src/item_tuning.gd`
- `src/item_data.gd`, `src/upgrades.gd`, `src/main.gd`
- `tests/`, `docs/PLAYTEST2_PLAN.md`, `docs/ITEM_WEB.md`

Commit in small pieces, one area at a time, and push to
`claude/orbfall-arena-design-ijvqf5`. If a push is refused, pull and merge;
never force-push. Before each push:

- `gdformat src tests` and `gdlint src tests` should come back clean.
- If Godot can run, `godot --headless --fixed-fps 60 --path . tests/playtest.tscn`
  should end with 0 failures. If it can't, say so in the commit message
  and Claude will run the tests after pulling.
