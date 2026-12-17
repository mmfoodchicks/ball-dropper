# Main menu redesign — plan

Status: phase 1 done (Fable agreed); phase 2a (the trail map) done (Fable
agreed); phase 2b-i (the Town core) built; phase 2b-ii (the Town's 3D pixel
art, approved by the owner) built.
Revision 1 was reviewed by Fable ("agree with changes"); revision 2 applied
those five changes and added the owner's follow-up requests (a scrolling
linear map and a building area). Fable agreed with revision 2 subject to
four changes, which are applied below. Revision 3 turns the Camp into a Town
builder, at the owner's request. Fable agreed with it subject to five
changes, which are applied. The owner decided that the Town survives ring
clears and everything else wipes.

## What the owner asked for

Bottom tabs, left to right:

1. **Store.**
2. **Equipment:** weapons, gear, accessories. Scroll down in the same tab to
   upgrade your character. It has a character swap that stays in sync with
   the one on the Play tab.
3. **Play (middle):** the play button, a campaign map, and the chosen
   character, with a way to switch.
4. **Alliance:** not built yet.
5. **Settings:** Google Play and Facebook login, music level, haptic
   feedback, help, privacy, terms.

It must fit the player's phone screen and be themed to the game ("not blue
or lame solid colours").

Follow-up requests:

- **Map:** it scrolls, and it is linear: one trail, not an open map. The
  trail heads toward the top right. Past the point the hero has reached,
  the line fades out, because the hero hasn't been there yet.
- **Buildings:** an area where you build and upgrade buildings that
  permanently upgrade your players.

## How the pieces fit together

There are three permanent power sources, each with a clear home:

| Source | Where | Shared? | Paid with |
| --- | --- | --- | --- |
| Buildings (the Camp) | Play tab → CAMP | all heroes | gold |
| Hero level | Equipment tab, scrolled down | one hero | gold |
| Equipment | Equipment tab, top | all heroes (one loadout) | Store gold |

- **The six current permanent upgrades become six buildings**, with the
  same effects, level caps and costs, so balance does not move. The old
  upgrade list on the title screen goes away.
- **The hero level track is new.** It is what "scroll down to upgrade your
  character" controls, and it is why the Equipment tab has its own hero
  swap.
- **Equipment uses one global loadout.** The hero swap on the Equipment tab
  only changes which hero the stats preview is shown on.

## Layout and screen fit

- **Structure:** a top resource bar (gold, materials, current ring), a
  content area, and a bottom tab bar. Tabs that can overflow scroll
  vertically.
- **Tab bar:** five tabs with an icon and a label, each at least 64 px tall
  at 480 width. Play is a larger raised centre button and is the default
  tab. Alliance shows a padlock.
- **Badges:** a red dot on Store, Equipment and the CAMP button when
  something there is affordable.
- **Currency:** tapping gold or materials in the top bar opens the Store.
- **Fitting any phone:** the window uses `CONTENT_SCALE_ASPECT_EXPAND` all
  the time. There is no runtime aspect switch.
  - The 480-wide layout grows to the phone's real height (480×854 at 9:16,
    480×1040 at 9:19.5) and to extra width on tablets.
  - The top bar anchors to the top and the tab bar to the bottom.
  - **Safe area:** `DisplayServer.get_display_safe_area()` returns screen
    pixels. It is scaled by viewport size ÷ window size and used as padding,
    keeping clear of notches and the gesture bar.
- **Gameplay** (arena, Sieve, in-run shop) is drawn in a centred 480×854
  frame over a themed backdrop that fills the rest of the screen.
  - The world `Node2D` and the HUD and joystick `CanvasLayer`s get the same
    offset.
  - `hud.gd` and `joystick.gd` use absolute coordinates. Touches are
    converted through the layer transform, so dragging anywhere on screen
    still moves the hero, including in the backdrop bands.
  - **Clipping:** under EXPAND nothing hides the world outside the frame
    any more (the floor, enemies spawning just off screen, screen shake).
    The themed backdrop bands are drawn on a layer above the world and
    below the HUD, so they cover anything outside the frame.
  - The Sieve board gets the same frame, bands and touch conversion.
  - Full-bleed gameplay is a separate, later change.
- **Tests:** the playtest checks that every tab and in-run panel fits with
  nothing clipped at 480×854, 480×1040 and 600×854.

## Theme: "the Lantern at night"

- **Palette:**
  - Night indigo-black `#0b0a14` to `#1a1530`.
  - Ember orange `#ff8a3d`, lantern amber `#ffc860`, brass `#b9873a`.
  - Iron `#3a3446`, sun-cream `#fff1c8`.
  - Rarity: common = iron, rare = arc cyan, epic = Eclipse violet,
    legendary = sun gold.
- **Background:** a night gradient with faint falling-orb streaks (the
  Orbfall), a cracked-sun glow at the top and a vignette. A few drifting
  ember particles in menus only.
- **Frames are smooth and high resolution, not pixel art.** Panels, item
  cards and buttons are 9-slice textures authored at 3× and drawn with 4×
  supersampling, so they scale cleanly to any phone. No CC0 UI kit is
  reachable from this environment (kenney.nl and opengameart.org are
  blocked), so `tools/make_ui.py` draws them.
  - Panels: dark iron with a bevelled brass rim, corner rivets and a thin
    inner amber line.
  - Item cards: one frame per rarity.
  - Buttons: primary is a brass-to-amber gradient with dark text; secondary
    is iron; disabled is smoky.
- **Pixel art stays for world art only:** heroes, enemies, buildings and the
  map's trail markers. They sit inside framed stages, a common mix in this
  genre.
- **Fonts:** Cinzel Bold (OFL, from the `google/fonts` repository) for
  headings and buttons, at 14 px or more. Tab labels, body text and numbers
  use DM Sans Bold at 12 px or more, because thin serifs break up on phones.
- **Icons:** item, tab and currency icons come from game-icons.net
  (`game-icons/icons`, CC BY 3.0).
  - `tools/make_icons` rasterises the chosen SVGs to PNGs ahead of time,
    removing the black background square. It gives them a gradient fill and
    a dark outline. Rarity frames go behind them in the UI.
  - Each author is credited in Settings → Credits.
- **Pipeline:** the tool scripts write PNGs that are committed, like the
  sprite pipeline. `src/ui/theme.gd` builds a Godot `Theme` in code. The
  same theme later restyles the in-run screens (shop, results, pause,
  victory) so the whole game matches.

## Tabs

### Play (centre, default)

- **Hero stage:** the animated hero on a lantern-lit pedestal, with ◀ ▶
  swap arrows, name, stats and the Story motive.
  - Locked heroes show their material price and a "Get in Store" button.
- **Ring chip:** the ring name and "Warden 1/3". Tapping it opens the map.
  The ring is named in the top bar and the chip only; the objective line
  names the Warden.
- **PLAY** sits in the lower third, in thumb reach. MEGA RUN appears beside
  it once unlocked and keeps the existing confirmation screen.
- **Side buttons:** MAP and CAMP, one on each side of the hero.

### The map (from Play)

A single trail that winds upward and to the right, read from the bottom:

- **Nodes:** each ring has four nodes (Warden wins 1, 2, 3, then the
  Eclipse). Each node is a memory step from `story.gd`. Ring boundaries are
  marked with a banner (THE RIM, THE ASHFALL, …), and the scenery tint
  changes with the ring's biome.
- **Behind the hero:** the trail is a solid line in lantern light. Cleared
  nodes show a lit lamp. Tapping one replays its memory line.
- **The hero** stands on the current node.
- **Ahead of the hero:**
  - The next node is a faint dotted line with a "?" marker.
  - After that the line fades into darkness over about one more node.
  - Nothing is drawn past that point, so the map shows only what the hero
    has reached plus a glimpse ahead.
- **Scenery:** ring-tinted props along the trail (dead lamp posts and rock
  in the Rim, cinder piles in the Ashfall, and so on), so the backdrop is
  never an empty field.
- **Memory counter:** "5 memories recovered", with no total. A total would
  reveal what lies past the fade, and the rings go on past 16 steps.
- **Scrolling:** a vertical drag (with fling) inside a `ScrollContainer`.
  The scenery layer drifts slightly sideways as you scroll, so climbing the
  trail reads as heading to the top right.
  The map opens centred on the hero. A "return to hero" button appears
  when the hero is off screen. The far end of the scroll is capped just
  past the faded part, so the player cannot scroll into empty sky.
- **The map replaces the current story panel.** As built (phase 2a), the
  header holds BACK, the title and the memory count; the story moved onto
  the trail itself so the trail keeps its height:
  - Tapping the Lantern (the bottom node) shows the premise.
  - Tapping a ring's name banner shows that ring's intro, plus the
    objective and gold bonus for the current ring.
  - Tapping a lamp shows its memory. One card at a time, at the bottom of
    the frame; tap it to close.
  - A one-line hint at the top of the frame says what can be tapped and
    hides after the first tap.
  - The Play page's chip now reads THE TRAIL with Warden progress and the
    memory count, so the ring is named only in the top bar.

### The Town (from Play, the CAMP button)

Revision 3, from the owner's follow-up: "If we keep buildings I'd want them
to be placable, unlockable, and movable, maybe we can add decorations and
places [for] roads. Like a townhall type building with requirements to
level up and maybe materials they need to grind for."

The camp becomes a small town builder around the Lantern. **The Town is
never wiped by a ring clear.** The owner decided this: "Keep the Town, wipe
everything else" (see Campaign wipe). It is the long-term spine of the
game.

**The grid**

- The town is a top-down grid of 32 px tiles, 24 × 32 tiles, larger than
  the screen. One finger drags to pan; it opens centred on the Lantern.
  Pinch zoom (0.75× to 1.5×) comes later if it is wanted.
- Pixel-art tiles and sprites in the same style and scale as the arena.
- **Footprints:** buildings are 2×2 or 3×3 tiles, decorations 1×1, roads
  1×1. Roads auto-join with their neighbours.

**Placing and moving**

- **BUILD** opens a bottom drawer with tabs: Buildings, Decor, Roads. Locked
  entries show the Lantern level that unlocks them.
- Picking an entry shows a ghost that follows the finger and snaps to the
  grid: green where it fits, red where it overlaps. ✓ places it, ✗ cancels.
- **Moving:** tap a placed building or decoration, then MOVE; the same ghost
  flow runs, and moving is free. STORE puts a decoration back in the
  drawer.
- **Roads:** a paint mode; drag to lay road tiles, with an explicit erase
  toggle.
- **Touch rules:**
  - The ghost spawns at screen centre, not under the finger. Dragging the
    ghost moves it; dragging anywhere else pans. ✓ and ✗ ride with the
    ghost, and the view auto-pans when the ghost nears an edge.
  - In road paint mode, one finger paints and two fingers pan.
  - A touch counts as a pan only after it moves about 10 px, so tapping to
    select a building is reliable.
  - The Android back button cancels the current placement.
  - The view can pan past the grid edge by the drawer's height, so the
    bottom rows are reachable while the drawer is open.
- Tapping a building also shows its card: level, effect now and next,
  costs, UPGRADE.

**The Lantern (town hall)**

- It stands in the middle and cannot be moved.
- Its level (1–10) gates the rest of the town:
  - Which buildings and decorations can be built.
  - The highest level any building can reach, which equals the Lantern
    level.
- **The Lantern's own cap follows the campaign:** level 3 in ring 1, plus 2
  for each ring cleared. Ring 1 cannot be farmed into a full town. A full
  town is about the old "every upgrade at 8–10" profile (roughly 2.7×
  damage output and +120 HP), which would cancel about two rings of 1.6×
  enemy health.
- **Requirements to level it up:** gold, Shards, and named conditions such
  as "Forge level 3" or "Clear the Ashfall Warden once".
- A smoke test checks that every Lantern level's requirements can be met
  with what the previous level unlocks.

**Buildings**

| Building | Effect per level | Unlocks at Lantern |
| --- | --- | --- |
| Hearth | +12 max HP | 1 |
| Forge | +8% damage | 1 |
| Orb Cellar | +5 starting balls | 2 |
| Gunsmith | +6% fire rate | 2 |
| Hunters' Hall | +12% balls from elites | 3 |
| Scout Lodge | +4% move speed | 4 |

- The six are today's permanent upgrades with the same effects. Their level
  caps rise with the Lantern instead of being fixed.
- **Power comes from levels, not placement.** Effects are read from
  `Meta.upgrade_levels`. A saved layout is validated on load; overlapping
  or out-of-bounds pieces are re-placed automatically. A broken layout
  never removes power.
- Each can be built once. More building types (for example a Watchtower
  for the clean-clear bonus) can come later; the data table allows it.
- **Save compatibility:** levels stay in `Meta.upgrade_levels` under the
  same ids. An old save with upgrade levels gets those buildings placed
  automatically around the Lantern, and its Lantern level is set high
  enough to allow them.

**Decorations and roads**

- Lamp posts, banners, fences, braziers, statues, shrubs, an orb fountain
  and so on, unlocked by Lantern level and bought with gold.
- Each decoration adds **Glow**. Total Glow gives a small gold bonus at
  run end, capped at +10%, so decorating is worth something without being
  required.
- Roads are cosmetic and cheap.

**Materials to grind**

- **Shards** (today's "materials", renamed): pieces of the old sun from
  Warden kills. They are the material to grind: rare, needed for the
  Lantern's levels, and they still buy heroes in the Store.
- Gold stays the main cost of building upgrades.
- **No Scrap for now.** A common material from elites would track gold
  almost exactly and add a fourth number on screen with no new decision.
  It comes back only if Lantern pacing needs a second lever.

**Art and time**

- **Art direction (owner, after 2b-i):** "unique design and 3D pixel". Each
  building is a small voxel model built in code (`tools/make_town.py`) and
  rendered to a 2:1 isometric pixel sprite in the cast's palette, with lit
  tops, shaded walls, edge lines and the ink outline. The Town view becomes
  isometric; the rules keep their square cells. Mockups:
  `docs/mockups/town_mockup.png` (in the menu at about 2 logical px per
  art pixel), `docs/mockups/town_lineup.png` and
  `docs/mockups/town_upgrades.png`. The owner approved this style ("Yes go
  for it"); 2b-ii builds it. `docs/mockups/town_tiers.png` shows every
  building's three looks.
- **Fable's art notes, applied to the mockup:**
  - Scale: about 2 logical px per art pixel, rounded so each art pixel is
    a whole number of screen pixels (uneven pixels read as amateur).
  - One bright accent per building (Hearth red, Forge fire, Orb Cellar
    gold, Gunsmith teal, Hunters' Hall purple banners, Scout Lodge green
    and a red pennant); distinct silhouettes (tall Forge, long Hall with
    antlers, Gunsmith with a rifle rack and brass rifle sign).
  - Calm ground that fades into the dark at the town's edge; level badges
    at the footprint's front corner, never over a door.
  - Three looks per building (levels 1–2, 3–5, 6+) that change the
    silhouette, and five Lantern looks (1–2 … 9–10) so each ring's cap
    shows a new one: taller, more lamp tiers, amber to white-gold.
- **Fable's notes for the isometric view:** mapping in two static
  functions with a round-trip test; ground, roads and decor drawn flat
  first, then standing pieces sorted by "A is behind B if A.maxX ≤ B.minX
  or A.maxY ≤ B.minY" (x + y alone breaks between 3×3 and 2×2); taps test
  sprite rectangles front to back, then fall back to the cell; the ghost
  draws on top, ✓/✗ in screen space; pan clamped in cell space; glow as
  one additive layer of pre-made textures (no Light2D), flickered by alpha.
- **Phase 2b art:** each building in three looks (levels 1–2, 3–5 and 6+),
  and the Lantern in five looks. Plus about 12 decorations, a road tile set (16
  auto-join pieces) and ground tiles.
- No build timers. Upgrades are instant.

**As built in 2b-ii** (the art)

- Pipeline: `python3 tools/make_town.py --export` models every piece and
  writes three textures to `assets/town` (`town_atlas.png`: each sprite and,
  beside it, its light pixels; `town_bloom.png`: each piece's glow, blurred,
  at half size; `town_ground.png`: the whole grid's ground, lit for the
  night around the Lantern) plus the generated table
  `src/ui/menu/town_art.gd` that says where each piece sits.
  `--tiers DIR` draws the looks sheet. 24 pieces: six buildings in three
  looks (levels 1–2, 3–5, 6+), five Lantern looks (levels 1–2 … 9–10), and
  a foundation for a building placed at level 0.
- The view (`src/ui/menu/town_view.gd`) follows Fable's notes. The mapping
  and draw order live in `src/ui/menu/town_iso.gd` (pure; the smoke suite
  checks the round trip and the Lantern-versus-building order on every
  side). Layers, back to front: ground, the Lantern's warm halo (additive,
  wider as it rises), the pieces (sorted, ghost on top), their glow
  (additive, flickering by alpha), then an unscaled overlay for badges,
  foundation signs and ✓ / ✗.
- Scale: about 2 logical px per art pixel, rounded so one art pixel is a
  whole number of screen pixels, and the world snapped to whole screen
  pixels while panning.
- Lighting: the ground is baked with the night tint and the Lantern's
  light; each piece is tinted by the same light at its footprint, except
  its windows and fires, which are drawn over untinted. The ground fades
  to the night colour at the grid's edge, and the view's background is
  that colour, so there is no seam.
- Taps: front to back, each piece's footprint diamond raised to the top of
  its sprite, then the cell under the finger. (Not texture pixels: those
  cannot be read in headless tests, so the shape is the same everywhere.)
- Foundations carry a sign with the building's icon, so a level-0 piece
  (and the ghost of one) says what it will become.
- Tapping a piece opens its card and pans just enough to keep the piece
  above the card.
- Pan is clamped in cell space: the view's middle stays within a cell of
  the grid.
- After Fable's 2b-ii review (agreed, no must-fix):
  - ✓ / ✗ stay 8 px inside the view; near an edge they move above the ghost.
  - The selection draws its footprint's front edges again, over the pieces.
  - The view rescales on the window's resize too (split screen, foldables),
    and keeps the same ground in its middle through any resize.
  - Tap shapes stop at each piece's main mass (the art table's `body_top`),
    not its flag or smoke; taps rebuild a stale layout first.
  - The view opens a little below the Lantern, so less night shows.
  - A building that reaches a new look (levels 1, 3 and 6), or the Lantern
    reaching one, washes gold and throws sparks.
- Facing (owner's request): every building can face bottom right, bottom
  left, top left or top right. The export renders each model in four
  quarter turns (72 building sprites; keys `id_look_turn`), and
  `town_art.gd`'s `FACES` says which way each model faces unturned. The
  save keeps a `"turn"` (0–3) per placed building; moving keeps it, and
  `validate` wraps or drops bad values. Two ways to turn:
  - the TURN button on a building's card (the card says "faces …"), and
  - the amber arrow button while placing or moving, with an amber arrow on
    the ground at the ghost's front edge (a foundation has no front, so
    the arrow shows which way it will face). The arrow is long with a
    shaft, so the isometric squash cannot make it read sideways.
  The three placing buttons sit ✗ left, ✓ right and the arrow below the
  ghost; if any would be cut off, all three form one row above it, kept
  inside the view together. `--tiers DIR` also draws `town_facings.png`.

**As built in 2b-i** (where it differs from or adds to the above)

- Code: the rules are in `src/town.gd` (pure static functions, no nodes);
  the screen is `src/ui/menu/town_page.gd` (header, cards, drawer) and
  `src/ui/menu/town_view.gd` (the grid, pan, ghost, placeholder art).
- The Lantern is 3×3 at the centre; every building is 2×2. 3×3 buildings
  can come later.
- **Building cap = the lower of the Lantern level and the old upgrade
  maximum** (Hearth and Forge 10, Gunsmith 8, Scout Lodge 6 and so on), so
  no building passes today's ceiling.
- **Placing is free.** A newly placed building is a foundation (level 0)
  until its first UPGRADE. Buying a level for a building that is not
  placed yet places it automatically in the nearest free spot.
- **Lantern steps 2 and 3 cost gold only** (250 and 600, needing Hearth and
  Forge at 1, then at 2). Shards start at step 4, which also needs a Warden
  kill in the current ring. Later steps need a number of buildings at a
  level ("3 buildings at level 4") or a named building, plus one Warden kill
  in every other step.
- Decor and Roads tabs are shown in the drawer but disabled until 2c.
- `--town=N` sets the Lantern to N and every building it unlocks to its
  cap, for bot runs. It does not check the ring's cap; pass a level the
  ring allows.
- **Gold sink:** in ring 1 the Lantern and buildings reach the ring cap
  for roughly one win's gold (Fable's estimate), after which gold has
  nothing to buy and is burned at the clear. Decorations (2c) are that
  sink: gold only, Glow capped at +10%, never combat power.
- **Bot sweep** (reaction-0.25 bot, 8 runs per cell). Two runs:
  - `--meta=N`: all six buildings at level N. This is an upper bound,
    because it includes buildings that a Lantern-N town has not unlocked.
  - `--town=N`: the real Town. Lantern N, and only the buildings it
    unlocks, each at its cap. Run on the 2b-i build.

  | Ring | Level | `--meta=N` wins | `--town=N` wins |
  | --- | --- | --- | --- |
  | 1 | 0 / 1 (fresh start) | 5/8 | 5/8 |
  | 1 | 2 | 8/8 | 7/8 |
  | 1 | 3 (ring-1 cap) | 8/8 | 8/8 |
  | 2 | 3 | 7/8 | 7/8 |
  | 2 | 5 (ring-2 cap) | 8/8 | 8/8 |
  | 3 | 5 | 6/8 | 7/8 |
  | 3 | 7 (ring-3 cap) | 7/8 | 7/8 |

  Every loss in both runs was at the Warden (wave 15). The real Town
  tracks the upper bound closely. With a fresh town the bot wins ring 1
  about five times in eight. At its cap the bot wins rings 1 and 2 every
  time and ring 3 seven times in eight. The bot sees everything and never
  tires, so these are not player win rates. Eight runs per cell is a small
  sample: 5/8 could be anywhere from about 25% to 90%.

  The caps (3 / 5 / 7) stay. They limit how strong a town can get; they
  are not the difficulty setting. If later rings are too easy for real
  players, raise `AREA_HP_SCALE` rather than lower the caps. At the start
  of rings 2 and 3 (town 3 and town 5) the bot already wins 7/8, so it
  barely needs to raise the Lantern there. Re-check this once equipment
  and hero levels add power.

  Both sweeps are 15-wave Warden runs and do not cover the Eclipse. The
  only Eclipse data is Fable's small `--meta` sample at each cap: ring 1
  at level 3 won 4/4 and ring 2 at level 5 won 2/2.

### Equipment (left of centre)

A paper doll, top to bottom:

1. **Hero swap:** ◀ ▶ arrows. Both swaps write `Meta.selected_character`,
   so they always agree. The swap changes the stats preview and the hero
   level track below.
2. **The doll:** the hero in the middle with four slots around it: WEAPON,
   ARMOR, ACCESSORY ×2. Tapping a slot filters the inventory to that slot.
   Tapping an item shows its stats with EQUIP or UNEQUIP.
3. **Inventory grid:** owned items, sorted by slot then rarity.
4. **Hero level** (scrolled down): one LEVEL UP button for the shown hero.
   - Each level gives +2% max HP and +2% damage to that hero. The cap is
     level 15, so the full track is +30% of each.
   - The cost is gold: 120 × 1.22^level, about 10,200 gold to reach the
     cap and about 3,400 for the first ten levels. For comparison, the Forge
     gives +80% damage for about 21,800. Tuned after the bot sweep.
   - Locked heroes show the track greyed out.

Item stats are small by design. Equipment is a third power layer, and a
fresh bot already wins ring 1 13 times out of 14.

- Weapon: +damage %, +fire rate %, +pierce, +projectiles.
- Armor: +max HP, −damage taken %.
- Accessory: +crit, +move speed, +elite balls %, +clean-clear bonus %,
  +gold %.
- Rarity (common, rare, epic, legendary) scales the values.
- Effects apply in `RunState.build`, after buildings and hero level, and are
  smoke-tested.

### Store (leftmost)

- **Gold, items:** a daily selection of 4 items (seeded by date) plus a
  small stock that is always available.
- **Materials, unlocks:** heroes and features (the existing
  `META_UNLOCKS`).
- **Prices** are tuned to current income: roughly 1,000 gold per loss and
  4,000 per win.
- **No real-money purchases.** They need Google Play Billing, a developer
  account and its plugin.

### Alliance

- A locked tab with a padlock and a themed "Not built yet" banner. No
  functionality.

### Settings

- **Accounts:** "Sign in with Google Play Games" and "Continue with
  Facebook" buttons, disabled and labelled "Not available in this build".
  - Real sign-in needs the Play Games Services and Facebook SDK plugins,
    app IDs and developer accounts. Until then, saves stay on the device.
- **Audio:**
  - New Music and SFX audio buses, with a slider for each, plus mute.
  - **A real music loop** ships with this, so the Music slider does
    something. It is generated by a tool script: quiet, ambient, a slow
    lantern-glow pad with a sparse plucked motif, looping seamlessly. Music
    defaults to a low volume, and the file is a single drop-in
    replacement if better music turns up.
- **Haptics:** an on/off toggle. `Input.vibrate_handheld` fires on hits
  taken, elite kills and Sieve gates only, throttled to one buzz every
  80 ms. The Android export gains the VIBRATE permission.
- **Help:** the how-to-play guide.
- **Legal and credits:** Privacy, Terms, and Credits (game-icons authors,
  fonts, music).
  - The privacy text is accurate for this build: no account, no network
    (the export has internet off), progress stored only on the device.
- **Reset save:** moved here, behind a double confirmation.

## Campaign wipe

A ring clear (mega win) already wipes gold, materials, permanent upgrades
and feature unlocks. The owner's decision: **"Keep the Town, wipe
everything else."** So:

- **Wiped (the Lantern's toll):** gold, unspent Shards, hero levels,
  equipment, and feature unlocks. Players will spend everything on the
  Town before a mega run; the confirmation screen says so.
- **Kept:** the Town (layout, buildings, Lantern level, decorations),
  unlocked heroes, campaign progress, the map trail, settings.
- **Why the Town stays:** each ring's enemies have 1.6× the health, so the
  player needs some power that carries over. The Town is that power, and
  it is paced by the Lantern's requirements. The per-ring climb (gold, gear
  and hero levels) still starts fresh, so each ring stays a new challenge.
- **Softening:** the first Store visit after a wipe is a cheap starter
  stock, and the Lantern's +25% gold per ring still applies.
- **The mega-run confirmation screen** lists exactly what will be wiped.
- **In code since 2b-i:** a ring clear no longer wipes `upgrade_levels`
  (the building levels) or `town`. The toll text says so, and the ring 1–3
  bot sweep was re-run (see the Town's as-built notes). Hero levels and
  equipment do not exist yet; they join the wipe in phases 3 and 4.
- Before phase 4 ships, the owner sees the exact wipe list once more.

## Save data

- `Meta` gains:
  - `town`: `{lantern: level, placed: [{id, kind, x, y}], roads: [[x, y]],
    owned_decor: {id: count}}`. Built in 2b-i (lantern and placed
    buildings); `Town.validate` heals it on every load.
  - `materials` is shown as Shards.
  - `hero_levels` (`{hero: level}`).
  - `owned_items` (item ids) and `loadout` (`{slot: item_id}`).
  - `settings` (`{music, sfx, haptics}`). Built in phase 1. `muted` stays as
    a master mute on top of the sliders, so the in-run mute button still
    works.
  - `store_seed_day`.
- Old saves load with empty values (settings fall back to their defaults).
  A test checks backward compatibility.

## Phases

Each phase ends with tests, autoplay runs, green CI and a Fable review.

1. **Theme and shell, all five tabs present.**
   - Built: the generated frames, fonts and icons, `Theme`, tab bar, top bar,
     EXPAND everywhere with the centred gameplay frame, safe area, the Play
     tab (hero swap, PLAY, MEGA) and Settings (audio buses, music loop,
     haptics, legal text).
   - Stubbed: Equipment (hero swap only) and Alliance.
   - As built, Store, Map and Camp are not stubs. They hold working versions
     of today's features (Shard unlocks, the story list, the gold upgrade
     list), so nothing the old title screen offered is lost before phases
     2–4 replace them.
   - The old title screen stays reachable with `--old-title` until the
     playtest is rewritten.
   - New playtest cases: the tab bar, scroll-drag not firing buttons, and
     screen fit at three sizes. First confirm the headless window honours
     480×1040 before building tests on it.
2. **Map and Town.**
   - 2a: the trail map (scrolling, fading).
   - 2b-i: the Town core with placeholder art. Grid, pan, place and move,
     the Lantern and its ring-capped levels, the six buildings, the
     migration of old saves, and a `--town=N` bot flag. Bot sweep on rings
     1–3 before it ships. Buildings take over the old upgrade list.
     Built. The playtest was split in two to stay under the lint line limit:
     `tests/playtest_core.gd` holds the harness and the run cases,
     `tests/playtest.gd` the menu, frame, map and Town cases.
   - 2b-ii: the Town art, after the owner approves one Town mockup screen.
     Built (see the Town's as-built notes).
   - 2c: decorations, Glow, and roads (the late-ring gold sink). Decor
     gets the same saved `"turn"` as buildings from the start, so saves need
     no second migration.
3. **Equipment and hero levels.** Item data, effects, the paper doll and
   the level track.
4. **Store**, the wipe changes and the starter stock. Then re-run the
   reaction-bot sweep and tune item values.
5. **In-run screens** restyled with the theme.

## Risks

- **Difficulty:** hero levels and equipment add power on top of buildings.
  After phases 3 and 4, re-run the reaction-bot sweep and tune.
- **Content:** about 24 items need names and stats. The Town needs about 17
  building and Lantern sprites, 12 decorations and a road tile set.
- **Town power across rings:** buildings now carry over, so their total
  power grows over the whole campaign. The Lantern's ring conditions cap
  it. Both 2b-i sweeps (`--meta=N` and `--town=N`) support the caps;
  re-run them on rings 2 and 3 once equipment and hero levels add power.
  Items live in one data table.
- **Tests:** the playtest needs rewriting for the new menu (it taps title
  buttons today).
- **Gameplay frame offset:** absolute coordinates in the HUD and joystick
  are the main source of bugs. The playtest drives touches at 480×1040 to
  catch them.
