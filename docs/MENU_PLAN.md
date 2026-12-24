# Main menu redesign — plan

Status: phase 1 done (Fable agreed); phase 2a (the trail map) done (Fable
agreed); phase 2b-i (the Town core) built; phase 2b-ii (the Town's 3D pixel
art, approved by the owner) built; phase 2c-i (decorations: ornaments,
flags, Glow and the earned statues) built; phase 3a/3b (gear) and 3c
(hero levels) built; phase 3d (the balance gate and the ring curve) done.
Revision 1 was reviewed by Fable ("agree with changes"); revision 2 applied
those five changes and added the owner's follow-up requests (a scrolling
linear map and a building area). Fable agreed with revision 2 subject to
four changes, which are applied below. Revision 3 turns the Camp into a Town
builder, at the owner's request. Fable agreed with it subject to five
changes, which are applied. The owner decided that the Town survives ring
clears and everything else wipes. Revision 5 keeps the statues at full
strength but makes them slower to raise, at the owner's request. Fable
agreed; its balance gate tripped, and the ring retune moves to phase 3
(see "Balance gate").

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
| Equipment | Equipment tab, top | one hero (its own sets and loadout) | drops, merged at the Forge with gold |

- **The six current permanent upgrades become six buildings**, with the
  same effects, level caps and costs, so balance does not move. The old
  upgrade list on the title screen goes away.
- **The hero level track is new.** It is what "scroll down to upgrade your
  character" controls, and it is why the Equipment tab has its own hero
  swap.
- **Each hero has its own gear and loadout** (revision 7: four sets per
  hero, worn only by that hero). The hero swap on the Equipment tab shows
  that hero's doll, sets and items.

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
  enemy health (since 3d the rings follow their own curve; see "Ring
  difficulty").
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
  required. (Revision 4 below sets the details and adds monuments.)
- Roads are cosmetic and cheap.

**Materials to grind**

- **Shards** (today's "materials", renamed): pieces of the old sun from
  Warden kills. They are the material to grind: rare, needed for the
  Lantern's levels, and they still buy heroes in the Store.
- Gold stays the main cost of building upgrades.
- **No Scrap for now.** A common material from elites would track gold
  almost exactly and add a fourth number on screen with no new decision.
  It comes back only if Lantern pacing needs a second lever.
- **Refining is merging gear** (revision 6, the owner's choice): two copies
  of an item make one a star higher. There is no separate ore. See
  Equipment.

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
- **Lantern steps 2 and 3 cost gold only** (needing Hearth and Forge at 1,
  then at 2). Shards start at step 4, which also needs a Warden kill in the
  current ring. Later steps need a number of buildings at a level ("3
  buildings at level 4") or a named building, plus one Warden kill in every
  other step. The prices are in `TownS.LANTERN_STEPS`. From ring 6 on, the
  steps ask only for gold and buildings (docs/PHASE_F_PLAN.md, F3).
- Decor and Roads tabs are shown in the drawer but disabled until 2c.
- `--town=N` sets the Lantern to N and every building it unlocks to its
  cap, for bot runs. It does not check the ring's cap; pass a level the
  ring allows.
- **Gold sink:** in ring 1 the Lantern and buildings reach the ring cap
  for roughly one win's gold (Fable's estimate), after which gold has
  nothing to buy and is burned at the clear. Decorations (2c) are that
  sink: ornaments cost gold only, with Glow capped at +10%. (Revision 4
  adds earned monuments that do give combat power; see Decorations.)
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

### Decorations (revision 4, phase 2c)

The owner, after 2b-ii: "go for decorations, like country flags, statues,
some of them will be rewards they have to grind out to level up, like a
mage statue to increase magic power or a bulwark statue to increase
character defense or reduce damage taken."

This replaces the old rule that decorations are never combat power. There
are two families: **ornaments** (bought with gold, for looks and Glow) and
**monuments** (earned statues whose levels give combat power). Fable
agreed with ten changes, all applied below.

**Ornaments**

- Bought with gold and unlocked by the Lantern. 1×1 unless noted.
  "Turns" is how many ways each one can face; symmetrical pieces have no
  TURN button.

  | Ornament | Lantern | Gold | Glow | Turns |
  | --- | --- | --- | --- | --- |
  | Flag (the player picks the country) | 1 | 120 | 1 | 2 |
  | Shrub | 1 | 80 | 1 | 1 |
  | Lamp post (lit) | 1 | 150 | 2 | 1 |
  | Bench | 2 | 120 | 1 | 4 |
  | Flower bed | 2 | 100 | 1 | 1 |
  | Brazier (fire) | 3 | 250 | 2 | 1 |
  | Banner pole | 3 | 200 | 1 | 2 |
  | Orb fountain (2×2, lit) | 5 | 1500 | 6 | 1 |

- **Each copy costs 15% more** than the last of the same kind (stored
  ones count), so ornaments stay a gold sink. At most 120 ornaments in
  all.
- **Glow:** only the first three placed copies of each kind give Glow.
  Each Glow point adds 0.5% run gold. The cap is 2 points per Lantern
  level (so +1% per Lantern level, +10% at Lantern 10). Stored ornaments
  give none. The drawer's header shows "Glow 12 / 20 · +6% gold", and so
  does the Lantern's card.
- **Flags:**
  - The rule for countries is **UN member and observer states**, minus
    flags whose script or fine religious emblem cannot be drawn at 14×10
    pixels (Saudi Arabia, Iran, Iraq, Afghanistan, the Holy See and the
    like). This gives a standing answer for disputed places: Taiwan,
    Kosovo and Western Sahara are outside it.
  - **No country is left out for its politics** (the owner left the call
    on "problematic" flags such as Russia, China, Israel and North Korea to
    us). A flag is a player's home, not a stance, and dropping one country
    would itself be the stance. Russia, China and Israel stay in. Palestine
    (a UN observer state) is in beside Israel, so the one conflict most
    likely to be read into the list is drawn even-handedly.
  - **The set is chosen by where players are,** not by politics. North
    Korea is eligible but not in the set, because almost nobody there can
    reach an app store. Any eligible flag can be added by name.
  - **Towns are private for now,** so nobody sees another player's flag.
    The owner plans multiplayer that lets players view each other's Towns
    (see Alliance), and the flag rules are set for that already:
    - every flag comes from this fixed list, with no uploads or custom
      text, so there is nothing new to moderate when Towns become visible;
    - a Settings switch, "Show other players' country flags": on by
      default; when off, other players' country flags are drawn as the
      Town banner. Animal and silly banners always show;
    - if a storefront ever needs it, the same switch can be forced off for
      that region.
  - **Banners for players who would rather not fly a country** (the
    owner: "add animals and some silly ones"):
    - eight animals: Wolf, Fox, Bear, Cat, Owl, Frog, Rabbit and Fish;
    - eight silly ones: Smiley, Pizza, Rubber Duck, Pirate, Checkered,
      Surrender (a white flag), Donut and Mustache.
    They cost and behave like any flag. A country has its two-letter ISO
    code and every banner a longer one (`flag_is_country`). The picker
    lists BANNERS first (the Town's, then animals, then silly ones), then
    COUNTRIES.
  - Never on the list: historical, separatist, extremist or protest flags,
    or symbols widely read as one. Only country flags, the Town banner and
    the animal and silly banners.
  - The first set is 59 countries, from widely played ones. It is a
    selection, not a judgement: any eligible country is just more art. Each is a
    small pattern in `tools/town_flags.py`, so more can be added by name.
  - The Town's own banner (the Lantern on amber) is also on the list. It
    is the default and the fallback.
  - The lineup (`docs/mockups/town_flags.png`) is settled by the rule
    above; the owner left the call to us.
  - A flag is never shown from behind: a mirrored Irish flag would be
    Côte d'Ivoire. So flags face only the two front-facing ways, bottom
    left and bottom right.
  - The drawer's Flag row opens a grid of flags. The card names the
    country ("Flag of Japan").
- An ornament's card has MOVE, TURN (when it turns) and STORE. STORE puts
  it back in the drawer, and placing a stored one again is free. No
  selling.
- **Place another:** after ✓ the ghost stays for another copy of the same
  ornament, priced afresh, until ✗ (or until gold runs out).
- Gold is wiped at a ring clear, so ornaments are the late-ring gold sink.

**Monuments (earned statues)**

- 2×2, one of each, moved and turned like buildings, never stored or sold.
- Each grows from a **deed**: a lifetime count kept forever (never wiped
  by a ring clear). Deeds count from the first run, before the Lantern
  unlocks the statue, so several levels can be waiting. When the deed
  passes a mark, the next level opens:
  - Level 1 is free: the statue appears in the drawer, ready to place.
  - Later levels need RAISE, which costs gold (400 / 1,200 / 3,000 /
    6,000). Level 5 costs about one ring-1 win, so it competes with the
    Lantern inside a ring (gold is wiped at the clear).
  - Like buildings, no monument can pass the Lantern's level, so ring 1
    tops out at level 3.

  | Monument | Per level (max 5) | Deed | Marks | Lantern |
  | --- | --- | --- | --- | --- |
  | Bulwark Statue | 3% less damage taken | waves cleared, from wave 4 on | 12, 35, 90, 200, 440 | 2 |
  | Mage Statue | +1% crit chance and +10% crit damage | critical hits landed (at most 800 a run) | 300, 1,000, 2,800, 6,300, 14,000 | 3 |
  | Huntress Statue | +8% damage to elites | elites slain | 40, 115, 300, 680, 1,500 | 4 |
  | Sun Shrine | +0.2 HP per second | Wardens felled | 1, 2, 6, 13, 28 | 5 |

- **Slow to raise, not weak (the owner, revision 5):** "instead of cutting
  them to be useless just make it harder or longer to upgrade so that
  strength feels deserved."
  - At a normal pace (about 11 waves past the third, 350 crits, 38 elites
    and 0.7 Warden kills a run) the marks open levels after about 1, 3, 8,
    18 and 40 runs. The first levels come quickly; the last two take most
    of the grind. Level 5 is roughly five hours of play.
  - A player reaching ring 2 normally (about 6 runs) has statues near
    level 2, and one reaching ring 3 (about 12 runs) near level 3. The
    gate below tests those levels.
  - **Crits count at most 800 a run** (about twice a typical run). Bot runs
    landed 77 to 3,116 crits, depending on the crit upgrades a run picks
    up; uncapped, a crit build would reach level 5 in under five runs.
  - **Slower marks never lower a level a save already holds.** `validate`
    keeps the saved level; the statue just waits for its deed to pass the
    next mark.
- **"Magic power":** the game has no magic stat yet. The Mage Statue gives
  "arcane strikes" (critical chance and damage) for now. If Equipment
  (phase 3) adds spells or staves, it can move to that stat. The owner
  confirms this reading.
- **Deeds are counted at every run's end** (a win, a loss or quitting):
  - waves cleared, counting only waves 4 and later, so quitting early
    cannot farm them;
  - crits landed (a new run counter, at most 800 a run);
  - elites slain;
  - each Warden or Eclipse kill.
  Old saves start at zero.
- **Effects are snapshot at run start**, like buildings: `RunState.build`
  takes the monument levels. The Huntress bonus applies to elite enemies
  only, not to the Warden or the Eclipse. The Play page's hero stats
  include the monuments, so the reward is visible.
- The monument's card shows its level, its effect now and next, the deed
  as a bar ("Critical hits 340 / 1,000") and RAISE. The BUILD button
  counts statues ready to place, and a statue gets a dot when it can be
  raised now: deed passed, Lantern high enough and the gold in hand (no
  dot for a raise the player cannot afford).
- **Balance gate (revision 5):** the bot flag `--statues=N` sets every
  statue the Lantern opens to level min(N, cap); `--no-statues` sets none.
  Each cell is 32 runs with the ranger at reaction 0.25, and it trips at
  31/32 or more. Cells test the levels a normal player holds on entering
  a ring: ring 2 (town 3) at level 2 and ring 3 (town 5) at level 3.
- **Gate result, revision 5: it tripped, and the rework shipped anyway by
  decision.** `AREA_HP_SCALE` 1.7, full-strength effects, slow marks.

  | Cell | No statues | Statues at the expected level |
  | --- | --- | --- |
  | Ring 2 entry (town 3) | 28/32 | **31/32** (level 2) |
  | Ring 3 entry (town 5) | 26/31 (one run timed out) | **32/32** (level 3) |
  | Ring 3 entry, ceiling | — | 16/16 (level 5, for information) |

  - **What tripped it is the base game, not mainly the statues.** Without
    statues the bot already wins about 85% on entering rings 2 and 3, so a
    31/32 trip line sits about three wins above the baseline and cannot
    tell a strong statue from noise. The ring 3 lift (26/31 to 32/32) is
    probably real; the ring 2 lift is within chance. Either way it is the
    deserved strength the owner asked for.
  - **Decision (Fable agreed):** no `AREA_HP_SCALE` change now. Phase 3
    adds gear and hero levels to the same curve, so tuning it now would be
    done twice, and a higher scale today would mostly punish players who
    have no statues yet.
  - **Until phase 3, rings 2 and beyond are easier than intended.** The
    owner is told so with the next build.
  - Median health left on a win: ring 2 entry 129 without statues and 118
    with them; ring 3 entry 159 and 180; the level 5 ceiling 207.
  - Every loss in every cell was at the Warden (wave 15). If waves 1–14 of
    rings 2 and 3 feel dull in play, the phase 3 retune should move
    difficulty earlier in the run, not only raise enemy health.
- **Hard rule for phase 3:** it does not ship until this gate is re-run
  with statues and gear at their expected levels and the retune is done.
  The gate changes form there: a trip line near the baseline fires by
  luck, so phase 3 sets a **target band** instead. The bot's ring-entry win
  rate at expected power must land between 60% and 80% over 32 runs, and
  `AREA_HP_SCALE` (or wave pacing) is tuned to land in it. That also keeps
  the owner's earlier goal that a ring should take more than one attempt.
- **Earlier gate (revision 4, for the record):** `--town=N` set every
  statue to its cap, 16 runs per cell, and entering a ring at 16/16
  tripped it. Ranger, reaction 0.25, wins out of runs; "statues" means
  every statue the Lantern opens, at its cap.

  | Build | Ring 2 at town 3 | Ring 3 at town 5 | Ring 2 at 5 | Ring 3 at 7 |
  | --- | --- | --- | --- | --- |
  | First effects (3% / 1%+10% / 8% / 0.2), scale 1.6, statues | 14/16 | **16/16** | 8/8 | 8/8 |
  | Same, no statues | — | 12/16 | — | — |
  | Trimmed effects (2% / 1%+6% / 6% / 0.12), scale 1.6, statues | 14/16 | **32/32** | — | — |
  | Trimmed effects, **scale 1.7**, statues | 14/16 | 15/16 | 8/8 | 8/8 |
  | Same, no statues | 14/16 | 14/16 | — | — |

  - At level 5 each statue is worth about two thirds of one in-run pick
    (the in-run Regeneration pick is +1.5 HP/s; the in-run Bulwark pick is
    ×0.85 damage taken). Four of them from the first wave was too much, so all
    four were trimmed by about a third.
  - Trimming alone still won 32/32. With the revision 4 marks a player who
    reached ring 3 normally (about 12 runs) had statues near level 4, so
    the rings assumed them, and `AREA_HP_SCALE` went from 1.6 to 1.7 (ring
    2 enemies +6% health, ring 3 +13%, ring 4 +20%). Ring 1 is unchanged.
  - The owner then asked for full strength with slower raising instead
    (revision 5, above). The trimmed effects were reverted; 1.7 stayed.
  - **1.7 is a judgement, not a measured result.** Sixteen runs are noisy:
    without statues, ring 3 entry won 12/16 at 1.6 and 14/16 at the
    tougher 1.7, so the rows differ by less than the noise. Read each cell
    as give or take two. What the data does show is that statues at cap
    took ring 3 entry from about three in four to every run at 1.6 (16/16
    with the first effects, 32/32 trimmed), and that 1.7 brings it back
    off 16/16. Re-check when equipment
    and hero levels add power (phase 3).
  - Every loss was at the Warden (wave 15).
  - **Ring 4 entry** (town 7, statues at cap), at Fable's request since
    the scale compounds (ring 4 enemies +20% health): 16/16 at 1.6 and
    15/16 at 1.7. The new scale does not wall ring 4.

**Art**

- The same voxel pipeline.
- A flag is a 7×5-voxel cloth on a pole. Its pattern is painted at two
  pixels per voxel face, so the flag reads as 14×10 pixels.
- Each statue is a figure on a plinth in three materials: stone (levels
  1–2), bronze (3–4) and gold (5, with lit details). Designs:
  - Bulwark: a knight behind a tower shield.
  - Mage: a robed figure with a staff and a glowing orb.
  - Huntress: an archer with a drawn bow.
  - Sun Shrine: a small shrine holding a shard of the old sun.

**Saved shape**

- `town` gains:
  - `decor: [{uid, id, v, x, y, turn}]`, where `uid` names the copy in
    taps and moves and `v` is the variant (a country code for flags, ""
    otherwise), and `next_uid`;
  - `stock: {"id" or "flag:code": count}` for stored ornaments;
  - `bought: {id: count}`, the copies ever bought, which sets the next
    price;
  - `monuments: {id: level}`.
  Monuments stand in `placed` with the buildings, since each is unique.
- `Meta` gains `deeds: {waves, crits, elites, wardens}`, kept through ring
  clears and reset only by a full wipe. The save's `version` becomes 2.
- `Town.validate` heals all of it, but **never deletes a paid ornament**:
  - one that overlaps or is out of bounds goes to `stock`;
  - a flag with an unknown country becomes a stocked Town banner;
  - a monument with a level is placed if it is missing.
- `fits`, `free_spot` and every automatic placement treat decor as
  occupied.

**Phases**

- 2c-i: ornaments, flags, Glow, the four monuments, deeds, the Decor tab
  and the cards.
- 2c-ii: roads (paint mode). No save-shape tie to phase 3 (`roads` is a
  new key inside `town`), so it can slot in at any point; phase 3a goes
  first, since only phase 3 brings the balance gate back into band. To
  settle when built: whether a road tile blocks placement, which changes
  `validate` and `free_spot`.

**As built in 2c-i** (where it differs from or adds to the above)

- Code: `src/town_decor.gd` holds the tables and pure helpers (prices,
  Glow, deeds, raise rules, effect text, sprite keys). `src/town.gd` keeps
  the grid: decor takes cells, and `fits`, `free_spot` and `validate` count
  it. `Meta` does the buying, placing, moving, storing and raising, and
  records deeds at every run's end. `RunState.build` applies the statues;
  the arena counts crits and applies the Huntress bonus to elites only.
  Like Executioner, the Huntress bonus is on bullet hits (not splash or
  thorns).
- The drawer has three tabs: BUILDINGS, DECOR and ROADS (greyed, "coming in
  the next update"). The Decor tab lists the statues not yet standing (with
  their deed progress, or "Lantern N"), then every ornament with its price,
  a stored count, or CHOOSE for flags. When all four statues stand it says
  so. The Glow line clamps to the cap and says how many points wait on the
  Lantern ("Glow 10 / 10 · +5% run gold · 14 more wait on the Lantern").
- The flag picker is a 4-column grid of every flag as it stands in the
  Town, each named, with a stored count, in two sections: BANNERS, then
  COUNTRIES. A flag's card names the country or banner.
- The BUILD button counts statues ready to place; a statue ready to raise
  gets a green dot beside its level badge.
- The Play page shows each standing statue as a chip under the hero's
  stats: the statue's own sprite and its effect in short ("−10% damage
  taken"), two to a row.
- Quitting a run from the dropper, its result or the shop counts the wave
  just cleared as a deed.
- Loading is stable: `next_uid` follows the highest ornament uid. The one
  case where `validate` drops ornaments is a corrupted save holding more
  than 120.
- Flags draw black as a charcoal so it reads against the night ground and
  the dark pole.
- Starting any placement closes an open card, so the ghost is never hidden.
- Statue marks follow the owner's "slow to raise, not weak" rule; the Mage
  marks use the bot's median of about 350 crits a run (see above).
- Tests: `tests/smoke_decor.gd` (rules, healing saves, statues, effects,
  Meta and the save) runs inside the smoke suite; the playtest's
  `test_decor` drives the Decor tab, place-another, flags, the ornament card,
  MOVE, a statue's placing and RAISE, the Play page's statue line and a
  reload. `tests/menu_shots.gd` renders a dressed ring-3 plaza, the Decor
  tab, the flag picker, the cards and a flag ghost.

### Equipment (left of centre)

A paper doll, top to bottom:

1. **Hero swap:** ◀ ▶ arrows. Both swaps write `Meta.selected_character`,
   so they always agree. The swap changes the stats preview and the hero
   level track below.
2. **The doll:** the hero in the middle with four slots around it: WEAPON,
   ARMOR, ACCESSORY ×2. Tapping a slot filters the inventory to that slot.
   Tapping an item shows its stats with EQUIP or UNEQUIP.
3. **Inventory grid:** owned items, sorted by slot, then set, then stars.
4. **Hero level** (scrolled down): one LEVEL UP button for the shown hero.
   - Each level gives +2% max HP and +2% damage to that hero. The cap is
     level 15, so the full track is +30% of each.
   - **Night levels (phase F):** from ring 6 on, where the Town has nothing
     left to sell, levels go on to 30. Levels 16 to 30 give +5% each, so
     the full track there is +105%, for 4,000 gold a level and 3% more each
     time (about 74,400 for all 15).
   - The cost is gold: 120 × 1.22^level, about 10,200 gold to reach the
     cap and about 3,400 for the first ten levels. For comparison, the Forge
     gives +80% damage for about 21,800. Tuned after the bot sweep.
   - Locked heroes show the track greyed out.
   - **The owner's question (3c): hero copies from chests, or gold?** Fable
     and I recommended gold, and the owner agreed ("Sure I like that").
     In ring 1 every building to its cap costs about 3,100 gold while one
     win pays 4,400–7,200, so most of a ring's gold has nothing to buy and
     is wiped anyway; the level track uses it. Hero copies would repeat
     gear's collect-and-merge loop, need a chest system, and would have to
     be kept, adding a fourth kept power layer. Chests, if wanted later,
     fit the Store as gear for a chosen hero.
   - **As built (3c):** levels are saved per hero (`Meta.hero_levels`,
     healed on load) and wiped at a ring clear; the toll now names them.
     **Milestones:** levels 5, 10 and 15 each add +5 starting balls (Fable's
     idea, so a level feels like a step without a new currency). The panel
     sits right under the doll (Fable: so it stays one screen from the top
     as the gear list grows): a 15-segment track with taller milestone
     segments, the bonus now, the next step, LEVEL UP with its price (or
     why it waits), and "Levels last until the ring is cleared." The Play
     page's stats include the level. Bot flag `--level=N`;
     AUTOPLAY_RESULT gains `hero_level`. The 3d gate runs with levels at an
     expected value (Fable suggests 10) as well as gear and statues.

**Gear, revision 6: stars, merging and sets.** The owner, on refining:
"standard is duplicate gear. Then different gear does different things and
the more of a set you collect it makes it stronger." And: "each * you raise
the gear if all the gear is 1 star get a bonus, all gear in that set is 2*
etc. So you get a bonus for the number of gear you have in a set." This
replaces the old rarity tiers. Not built yet; it is phase 3. Fable agreed
with six changes, which are applied below.

- **Revision 7, class sets (the owner, starting phase 3): "give them like
  4 distinct sets that are unique to the specific class that give them
  certain buffs based on their class."** Every hero has four sets of its
  own, 28 in all, and only that hero can wear them. Each hero's four sets
  are four ways to play that hero, and its first set (the signature)
  bends the hero's own trait at 4 pieces.
- **A set is four pieces:** a weapon, an armor and two different
  accessories, so one full set fills the doll. Each item has its own
  effect ("different gear does different things"), from one small stat
  vocabulary (damage, fire rate, move speed, max HP, crit chance, crit
  damage, damage to elites, damage taken, regeneration, balls from elites,
  ball gold, starting balls, thorns, shot speed and size, and the class
  stats: Ember's burst damage and area, Fern's heal per elite). Item names
  and 1★ values live in one table, `src/gear.gd`.
- **Set bonuses** (every piece past the first counts):
  - 2 pieces: start each run with an in-run upgrade;
  - 3 pieces: a small stat;
  - 4 pieces: a second upgrade, or the signature's class twist;
  - set stars: the set's stat once more per set star.

  | Hero | Set | Style | 2 pieces | 3 pieces | 4 pieces | Per set star |
  | --- | --- | --- | --- | --- | --- | --- |
  | Ranger | Wayfinder ◆ | all-round | Swift Boots | +3% damage | Adrenaline, and every fifth volley always crits | +3% damage |
  | Ranger | Longwatch | precision | Sharpshooter | +5% crit damage | Deadly Precision | +1.5% crit chance |
  | Ranger | Lampkeeper | survival | Vitality | +10 max HP | Regeneration | 2% less damage taken |
  | Ranger | Trailblazer | the board | Ball Hoarder | +2 starting balls | Magnet Gates | +4% ball gold |
  | Ember | Wildfire ◆ | bursts | Hair Trigger | +10% burst damage | bursts every third volley, not fourth | +8% burst damage |
  | Ember | Cinder | crits | Sharpshooter | +5% crit damage | Frenzy | +8% crit damage |
  | Ember | Hearthguard | defence | Vitality | +10 max HP | Kinetic Shield | +8 max HP |
  | Ember | Ashfall | elites | Hollow Points | +6% vs elites | Executioner | +4% vs elites |
  | Fern | Bloom ◆ | heal per elite | Regeneration | +1 HP per elite | heal per elite doubled | +1 HP per elite |
  | Fern | Thornroot | thorns | Thorns | +5 thorns | Bulwark | +4 thorns |
  | Fern | Canopy | control | Static Field | 2% less damage taken | Kinetic Shield | 2% less damage taken |
  | Fern | Harvest | the board | Ball Hoarder | +5% balls from elites | Lucky Gates | +5% balls from elites |
  | Blitz | Overcharge ◆ | fire rate | Hair Trigger | +4% fire rate | Multishot, and +1 projectile while above half health | +3% fire rate |
  | Blitz | Slipstream | speed | Swift Boots | +3% move speed | Momentum | +2% move speed |
  | Blitz | Spray | projectiles | Multishot | +3% damage | Flak Loader | +3% damage |
  | Blitz | Daredevil | crits | Sharpshooter | +2% crit chance | Deadly Precision | +1.5% crit chance |
  | Bastion | Rampart ◆ | armor | Bulwark | +10 max HP | his armor trait counts twice (8% → about 15% less damage taken; 12% → 23% before the 3d trim) | 2% less damage taken |
  | Bastion | Siegebreaker | heavy hits | Heavy Caliber | +5% crit damage | Cannonball | +3% damage |
  | Bastion | Juggernaut | push through | Vitality | +3% move speed | Momentum | +8 max HP |
  | Bastion | Warden's Oath | elites | Hollow Points | +6% vs elites | Executioner | +4% vs elites |
  | Jinx | High Roller ◆ | crits and gates | Sharpshooter | +5% crit damage | +1 lucky gate, and crits pay 1 gold each (at most 200 a run) | +8% crit damage |
  | Jinx | Jackpot | gold | Golden Touch | +4% ball gold | Lucky Gates | +4% ball gold |
  | Jinx | Wildcard | the board | Mystery Magnet | +2 starting balls | Gate Hacker | +2 starting balls |
  | Jinx | Black Cat | luck and speed | Swift Boots | +2% crit chance | Frenzy | +1.5% crit chance |
  | Volt | Arc ◆ | pierce | Ricochet | +5% shot speed | Piercing Rounds, doubling his pierce (with Ricochet: Pinball) | +3% damage |
  | Volt | Conduit | static | Static Field | 2% less damage taken | Kinetic Shield | 2% less damage taken |
  | Volt | Railgun | big hits | Heavy Caliber | +5% crit damage | Hollow Points | +8% crit damage |
  | Volt | Overload | fire rate | Hair Trigger | +4% fire rate | Multishot | +3% fire rate |

  ◆ marks the signature set. Pairs chosen so the 2- and 4-piece upgrades
  never make a bad synergy together; several make good ones on purpose
  (Hollow Points with Executioner is "Cull", Thorns with Bulwark "Iron
  Maiden", Ricochet with Pierce "Pinball", Golden Touch with Lucky Gates
  "Jackpot", Heavy Caliber with Cannonball "Siege", Multishot with Flak
  "Bullet Storm"). Numbers are drafts for the bot sweep.
- **Fable's review of revision 7** (agreed with changes, all applied):
  - Full sets that complete a good synergy get it free: Ashfall and
    Warden's Oath get Cull, Siegebreaker Siege, Spray Bullet Storm. Spray
    is the one to watch: a Blitz in it starts with four extra projectiles
    at −30% damage. The 3d gate sweeps it, Rampart, Ashfall and a crit set
    on their own (`--set=<id>`).
  - **Damage taken has a floor:** never below 35% of the hit, however
    reductions stack (a 5★ Rampart with two Bulwarks and a level 5
    Bulwark Statue is about 42%).
  - **Jinx's crit gold is capped** at 200 a run; it is run bonus gold, so
    the Lantern and Glow multipliers apply to it like the ??? gates.
  - **Ranger's signature twist is visible:** every fifth volley always
    crits (it was +2% to base stats, which read as filler).
  - **Every hero starts with two signature pieces:** when a hero is first
    available (a starting hero, or one unlocked in the Store), it gets
    its signature weapon and armor at the current ring's star (1★ in ring
    1). A hero unlocked late is not empty-handed against ring 3's health.
    Given once per hero, even if sold.
  - **The set being built:** the set with the most pieces equipped; ties
    and an empty doll go to the signature set.
  - The card says "Drops are for the hero you play": a player who plays
    several heroes splits drops between them.
  - Granted upgrades use up stack caps (Multishot 1 of 3); a smoke check
    covers `eligible` reading picked plus granted.
  - The owner is told the count: 28 sets, 112 items, since they said
    "like 4". Trimming is a data edit in `src/gear.gd`.
- **A hero's gear drops for that hero:** a run's drops come from the
  hero played, so a player who sticks with one hero builds sets fastest.
  Each hero has 16 items, fewer than the 24 Fable simulated for shared
  sets, so sets fill at least as fast as that simulation shows.
- **Each hero has its own loadout,** since gear is locked to its hero.
  Locked heroes show their sets greyed out.
- **Stars and merging (refining).** Most items drop at 1★. Two copies of
  the same item at the same star merge at the Forge into one copy a star
  higher, for gold. An item's effect is its 1★ value times its stars, so a
  5★ Longwatch Bow (+1.5% crit chance at 1★) gives +7.5%. A 5★ item takes
  16 copies, so each copy is worth less as stars rise, which is the safe
  direction. The total still adds up: Fable estimated a full 5★ crit set
  with a level 5 Mage Statue at roughly +40% damage before its upgrades
  (arithmetic, not a run), which is why gear goes through the phase 3
  gate.
- **The Forge caps the stars:** 2★ at Forge level 2, 3★ at 4, 4★ at 6 and
  5★ at 8. The Lantern already caps the Forge per ring, so ring 1 tops out
  at 2★, ring 2 at 3★, ring 3 at 4★ and ring 4 at 5★. A found item above
  the cap works at the cap until the Forge catches up.
- **Set bonuses grow two ways:**
  - **Pieces:** every piece past the first counts. 2 pieces of a set
    equipped give its 2-piece bonus (an in-run upgrade from the start), 3
    pieces add a small stat, and all 4 add the 4-piece upgrade and set
    stars. Two half sets or one full set is a real choice.
  - **Granted upgrades** count as picked for stack caps (one that cannot
    stack leaves the run's pick pool) and for synergies, good and bad,
    on purpose: an Ember in Cinder (Frenzy) starts one pick from
    Overdrive, and also one from Power Drain. The "◆ SYNERGY?" hint works for them. They are
    tracked apart from bought upgrades, so they do not raise the shop's
    prices (`upgrade_cost` counts purchases only) or the "upgrades
    bought" stat.
  - **Set stars (the owner's rule):** with the full set equipped, the set's
    star is its lowest piece's star. All four at 1★ gives set star 1, all
    at 2★ or more gives set star 2, and so on to 5. Each set star adds the
    set's mastery bonus once more. Raising the weakest piece is what moves
    a set up.
- **Where items come from** (for the hero played): a win gives a 1★
  item; a loss gives one if it reached wave 10, and so does quitting at
  that point.
  - **Drops build sets, not just stars.** Half the time a drop comes from
    the set being built (the set with the most pieces equipped), favouring
    its pieces the player does not own yet; otherwise it is any item. With
    nothing equipped, every drop is any item. Fable simulated 2,000
    campaigns (gear kept, one drop per run): a plain "copy of an equipped
    item" rule finished a set by ring 4 only 40% of the time, while this
    rule finished one by ring 1 71% of the time and by ring 2 99%.
  - **A Warden drops at the current cap:** a (ring + 1)★ item, so 2★ in
    ring 1 and 5★ in ring 4. Supply then rises with the ring, as the
    copies needed per star do.
  - **Only the ring's first three Warden wins give it** (the trail's
    three Warden nodes, `MEGA_UNLOCK_WINS`). Later wins in the same ring
    give the plain 1★ drop. Fable's point: without a limit, replaying
    ring 4's Warden farms 5★ copies.
  - **The player can aim drops** (Fable): AIM on a set in the sets panel
    sends the set-directed half of drops to that set instead of the set
    being built. Tapping it again clears the aim. It is saved per hero.
  - Even so, set star 5 is a **long-tail goal**. With this Warden rule
    the simulation averaged set star about 2.9 by ring 4 and 4.1 by
    ring 6 at six runs a ring (3.5 and 4.4 at ten), with pieces near
    4.1★ and 4.7★. So gear power arrives quickly, and the 3d gate assumes
    pieces near the Forge cap in each ring.
  - The Store's daily items (phase 4) lean towards the set being built. A
    spare copy can be sold for gold. Drop rates are set from bot data, like
    the statue marks.
- **The card shows the plan for the set:** "Longwatch 3/4 · set ★★",
  each bonus with a tick when it is active, and what the next set star
  needs ("all pieces at ★★★").
- **Gear stays at a ring clear** (the owner: "gear stays"), like the
  Town. A full 5★ set is 64 copies, far more than one ring of about six
  runs gives, so wiping gear would make merging and set stars mostly
  unreachable (Fable's simulation: no set past about 2★). The Forge cap
  still makes each ring a step up, and gold and hero levels still wipe.
  - **Spare copies must not become a gold bank across the wipe.** Gold
    wipes and gear does not, so a player could hoard spares and sell them
    right after a ring clear. Sell prices stay small against a ring's gold
    income. Checked in 3b: a copy sells for 20 gold at 1★ up to 320 at 5★,
    while a ring of six runs (three wins) brings about 15,000 gold, so even
    a hoard of 20 spares at 3★ sells for 1,600.
  - The mega-run toll text gains "Gear is kept" in 3a.
- Effects apply in `RunState.build`, after buildings and hero level, and are
  smoke-tested. Gear power goes through the phase 3 balance gate (the
  60–80% target band).
- No item is equipped twice: the same item cannot fill both accessory
  slots.
- **As built (3a/3b):**
  - Code: `src/gear.gd` (the table, stars, set bonuses, twists, drops,
    healing), Meta's gear actions (equip, merge, sell, drops, starter
    pieces), `src/ui/menu/gear_page.gd` (the page) and
    `src/ui/menu/gear_art.gd` (icons). Tests: `tests/smoke_gear.gd` and
    the playtest's `test_gear`.
  - **Icons are 32x32, twice the game's sprite detail** (the owner: they
    are never drawn on the hero, so they need not match its pixel size).
    `tools/make_gear_icons.py` builds them from shaded shapes into
    `gear_icons.gd`; the set colour is applied at runtime.
  - **Gear gets more gilded as it is merged up** (the owner's idea):
    2★ edges it in gold, 3★ turns its steel to gold, 4★ adds sparkles and
    5★ a glow in the set's colour. Armor also gains pieces at 3★, 4★ and
    5★ (epaulettes, jewels and medals, then a cape, a diadem, a bandolier
    or shoulder spikes).
  - **Worn gear shows on the doll only** (the owner); taken off, it goes
    back into the list. Tapping a doll slot opens its card and filters the
    list to what fits.
  - **An up arrow marks a copy that has its merge pair** (the owner):
    green when it can merge now, grey while the Forge cap or gold holds it
    back. Worn copies show it on the doll.
  - The game fonts have no star glyph, so stars are drawn pips, and text
    says "2-star".
  - The ring-clear toll now reads "Your Wicks, Town and gear come with
    you."
  - **The doll shows the hero** between its slots: weapon and an
    accessory on the left, armor and the other accessory on the right
    (Fable).
  - **The card says what a merge gives** ("Merged to 3-star: +8% damage
    to elites"), and why a merge waits.
  - **SELL asks twice** for a copy at 2★ or more, or the last copy of its
    item: the button turns to "SURE? +N" (Fable).
  - **Crit gold has its own result line,** "lucky crits", instead of
    being counted with the ??? gates.
  - **Damaged saves heal:** null, text or fractional numbers, a copy in
    two slots and unknown items are all repaired on load (smoke-tested).
  - Bot flags: `--gear=N` puts the hero's signature set on at N stars,
    past the Forge cap, without changing the Forge (so building sweeps
    stay clean); `--set=<id>` picks another of its sets, and an unknown
    one stops the bot. Without them the bot has its two starter pieces,
    as a new player does. AUTOPLAY_RESULT gains `granted` and
    `gear_found`.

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
- **Later (the owner): multiplayer, including viewing other players'
  Towns.** Not planned in detail yet. It needs accounts, a server and
  online saves, so it comes after real sign-in (see Settings). What is
  already settled for it: Town layouts are plain saved data
  (`town.placed`, `town.decor`), so a visited Town can be drawn by the
  same view, read-only; flags are covered under Decorations. A visited
  Town is untrusted data: it goes through `Town.validate` before it is
  drawn, and an unknown flag code falls back to the Town banner. Any free
  text (a Town name, chat) would need moderation and comes with that plan.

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

## Ring difficulty (phase 3d)

The phase 3 hard rule: re-run the balance gate with statues, gear and hero
levels at their expected values and retune the rings into the target band.
Done in 3d; Fable reviewed the data and the curve.

- **The gate.** Ranger, reaction 0.25, entering each ring at the power a
  normal player holds then: the Town at the previous ring's Lantern cap,
  statues at level 2, 3, 4 and 5 for rings 2 to 5, the signature set at
  the Forge's star cap, and hero level 0 (levels wipe at a ring clear).
  **Target: 60–80% wins over 32 runs for these Ranger entry cells.** Other
  heroes and sets may land between 50% and 90% (Fable). Entry is the
  ring's weakest moment: ring 3 goes from 69% to about 88% at hero
  level 10, so a ring gets easier as it is played.
- **The curve.** Each ring has its own numbers up to ring 6, then a gentle
  climb, because kept power stops growing:

  | Ring | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | **Enemy health (phase F, now)** | 1 | 2.4 | 3.4 | 5.0 | 6.0 | 7.8 | 8.97 | 10.3 |
  | **Damage the hero takes (phase F, now)**, with `ENEMY_DMG_SCALE` 2.3 | 2.3 | 3.15 | 3.8 | 4.65 | 4.81 | 6.21 | 6.64 | 7.11 |
  | Enemy health (phase E) | 1 | 2.0 | 3.14 | 4.93 | 7.74 | 8.90 | 10.2 | 11.8 |
  | Damage the hero takes, with `ENEMY_DMG_SCALE` 0.7 (phase E) | 0.7 | 1.19 | 1.38 | 1.60 | 1.86 | 1.99 | 2.13 | 2.28 |
  | Enemy health (3d) | 1 | 2.25 | 3.40 | 5.13 | 7.75 | 8.91 | 10.2 | 11.8 |
  | Enemy damage (3d) | 1 | 1.85 | 2.20 | 2.62 | 3.12 | 3.34 | 3.57 | 3.82 |
  | Old (health only) | 1 | 1.7 | 2.89 | 4.91 | 8.35 | 14.2 | 24.1 | 41.0 |

  `AREA_HP` and `AREA_DMG` hold rings 1 to 6; past ring 6 each ring
  multiplies by `AREA_HP_LATE` 1.15 and `AREA_DMG_LATE` 1.07.
  `ENEMY_DMG_SCALE` scales all damage the hero takes, in every ring.
  Phase E set it to 0.7 for win rates of about half (under the 3d
  numbers, with the item overhaul's pool and the wave clock, rings 2–6
  won 1–2 of 32). The owner then asked for a harder game, so phase F set
  it to 2.3 (docs/PHASE_F_PLAN.md, F5). Until then one formula with a
  first step and a scale made the climb; the measured targets need steps
  of their own.
- **Why the first step in health is the biggest.** Clearing ring 1 is the biggest
  jump in kept power (the Town fills out from Lantern 3 to 5, and gear
  goes from the starter pieces to a set). A single compounding scale
  could not put rings 2 and 4 in the band together: at 1.8× per ring
  health with 1.4× damage, ring 2 won 31/32 while ring 4 won 9/16.
- **Why enemies now hit harder too.** With gear and levels, the old 1.7×
  health scale made every ring entry near certain (32/32 on rings 2 and 3,
  16/16 on ring 4), and winners kept over half their health. More health
  alone only made fights longer. Ring damage applies after the hero's own
  reductions and their 35% floor: the floor limits the hero's reductions,
  and the ring's damage is enemy strength.
- **Why the late climb.** Kept power stops growing around ring 5 (Lantern
  10, 5-star gear, statues at 5). A full compounding scale would give
  ring 6 about 13× health with nothing left to buy (Fable). Ring 6 at the
  gentler climb wins 56%, a little below ring 5's 75%, so later rings
  stay a slow climb rather than a wall.
- **Thorns scale with the ring.** They dealt a flat amount while enemy
  health grows, so Thornroot faded every ring (Fable). Thorns are now
  multiplied by the ring's health scale (`RunState.thorns_damage`). Flat
  regeneration and heal per elite fade only as fast as max health does,
  and Bloom wins 62% at ring 3, so they stay flat.

**Final results** (wins, then the 95% interval). The gate was re-run after
the Sieve overhaul and the shop change; the curve stayed and the upgrade
price step went from 4 to 8 (docs/SIEVE_PLAN.md, section 7):

| Cell | Wins | Notes |
| --- | --- | --- |
| Ring 1, new player (no Town, starter gear) | 27/32 (84%, 68–93%) | kept: see below |
| Ring 2 entry (town 3, statues 2, gear 2★) | 23/32 (72%, 55–84%) | |
| Ring 3 entry (town 5, statues 3, gear 3★) | 22/32 (69%, 51–82%) | |
| Ring 4 entry (town 7, statues 4, gear 4★) | 20/32 (62%, 45–77%) | |
| Ring 5 entry (town 9, statues 5, gear 5★) | 12/16 (75%, 51–90%) | |
| Ring 6 entry (town 10, statues 5, gear 5★) | 9/16 (56%, 33–77%) | late climb |
| Ring 3 entry at hero level 10 | 14/16 (88%, 64–97%) | levels help |
| Ring 2 mega, when it unlocks (town 3, level 5) | 6/16 (38%, 18–61%) | |
| Ring 2 mega, end of ring (town 5, statues 3, 3★, level 10) | 16/16 (100%, 81–100%) | |

Ring 3 entry by set (other heroes at the same power):

| Set | Wins | Median health left |
| --- | --- | --- |
| Spray (Blitz) | 14/16 (88%, 64–97%) | 68 |
| Overcharge (Blitz, signature) | 12/16 (75%, 51–90%) | 142 |
| Ashfall (Ember) | 9/16 (56%, 33–77%) | 91 |
| Longwatch (Ranger) | 9/16 (56%, 33–77%) | 118 |
| Bloom (Fern) | 10/16 (62%, 39–82%) | 152 |
| Thornroot (Fern, thorns scaled) | 12/16 (75%, 51–90%) | 171 |
| Juggernaut (Bastion) | 14/16 (88%, 64–97%) | 266 |
| Rampart (Bastion, signature) | 31/32 (97%, 84–99%) | about 200–240 |
| Juggernaut, Bastion's armor trimmed, final curve | 29/32 (91%, 76–97%) | 213 |
| Rampart, Bastion's armor trimmed, final curve | 27/31 (87%, 71–95%) | 188 |

- **Measured on a curve within 3% of the final one,** with one
  exception. Ring 2 entry used the final step and the mega-at-unlock cell
  one about 2.5% softer. Rings 3 to 6 and most sets used 2.2 × 1.53 health
  and 1.8 × 1.21 damage, 0.4–2.2% off the final curve in those rings. The
  level 10, Spray, Ashfall and Longwatch cells came from gate B (2.1 × 1.6
  and 1.7 × 1.28), which is within about 1% of the final curve in ring 3.
  **The exception** is the end-of-ring mega cell, a ring 2 cell from gate
  B, so 7–9% softer than the final ring 2. Ring 1 does not depend on the
  curve.
- **Ring 2's 72% is probably a little low.** The two slightly softer
  steps gave 84% and 91%, which is not in order, so run-to-run noise here
  is about ten points. The true rate is likely in the high 70s, still in
  the band.
- **Rings 5 and 6 are 16-run cells,** so their intervals are wide.
- **The climb never stops.** The designed campaign is rings 1 to 5, where
  kept power grows. Each ring after that adds 15% health and 7% damage
  with nothing new to buy, so the win rate keeps falling slowly: an
  endless mode, which is the intent.
- **Ring 1 stays above the band, on purpose.** It is a new player's first
  ring, with no Town and only the starter pieces, and the bot reacts in a
  quarter second. Fable's fallback if play shows it too easy: give the
  starter weapon plus an accessory from another set, so the first run does
  not get the 2-piece bonus free. Base numbers stay, since they move every
  ring.
- **The mega boss is a choice, not a wall.** At the moment it unlocks it
  wins 38%; with the rest of the ring built it wins every time. A player
  can try it early or build up first, which is the reward for playing the
  ring out. It needs no damage multiplier of its own.
- **Spray stays.** Blitz's signature set wins 75%, so Spray's 88% is within
  noise, and it wins with the least health left: strong but fragile.
- **Bastion's armor trait is trimmed** from 12% to 8% less damage taken
  (`dmg_taken_mult` 0.92). Rampart was the only set above 90% (31/32), but
  Bastion without it won 88% too (Juggernaut), so the hero is strong, not
  only the set (Fable's test). Since Rampart's twist counts his trait
  twice, the trim hits it hardest: 97% to 87%. Juggernaut stayed about the
  same (91%), and ring 1 from scratch is 15/16 with the trim. **Watch
  Bastion:** he sits at the top of the 50–90% band, and his wins end with
  the most health left. If play agrees, trim his health (145) next.
- **Almost every loss is at the Warden** (wave 15; the mega's at wave 20).
  The gate measures the boss more than the ring. If later rings' waves
  1–14 feel dull in play, move some of the scale from the boss to the
  waves (Fable).
- **Follow-ups (Fable, not blocking):** re-measure the end-of-ring mega
  on the final curve, take rings 5 and 6 to 32 runs, and keep the ring 1
  starter trim unapplied until the owner has played it.
- **A rare stall.** One trimmed-Rampart run gave no result in 900 seconds
  (the revision 5 statue gate had one too, also ring 3), about one run in
  350. Twenty-four re-runs of that setup with full logs all finished
  within two minutes. The arena prints `AUTOPLAY-STALL` lines when a wave
  runs long, so a logged hunt of a few hundred runs is under way to find
  the cause.
- **Gate history:**
  - Gate A, the old 1.7× health-only scale with gear and levels: ring 1
    14/16, ring 2 32/32, ring 3 32/32, ring 4 16/16, ring 3 at level 10
    16/16, and every set 16/16.
  - Probes: damage 1.3× or 1.5× per ring with 1.7× health gave ring 2
    14/16 and ring 3 12/16; 1.8× health and 1.4× damage per ring gave ring
    2 31/32, ring 3 25/32 and ring 4 9/16; a first step of 2.3 × 1.45
    health and 1.9 × 1.15 damage gave ring 2 12/24, ring 3 19/24 and ring
    4 12/16.
  - Gate B, first step 2.1 × 1.6 health and 1.7 × 1.28 damage: ring 2
    27/32, ring 3 21/32, ring 4 10/16, ring 3 at level 10 14/16, ring 2
    mega 16/16.
  - Gate C, 2.2 × 1.53 and 1.8 × 1.21: ring 2 29/32 (so ring 2 needed a
    bigger step), ring 4 9/16. Gate D on the same curve gave rings 3 to 6
    above. Final ring 2 step, 2.25 and 1.85: 23/32.
- Tools: the bot's `--level=N`, `--gear=N`, `--set=<id>`, `--statues=N`,
  `--town=N`, `--area=N` and `--mega`. A run is paced by the clock, not
  the CPU, so many run side by side.

## Campaign wipe

A ring clear (mega win) already wipes gold, materials, permanent upgrades
and feature unlocks. The owner's decision: **"Keep the Town, wipe
everything else."** So:

- **Wiped (the Lantern's toll):** gold, unspent Shards, hero levels (only
  when clearing rings 1 to 5), and feature unlocks. Players will spend everything on the Town and
  their gear before a mega run; the confirmation screen says so.
- **Kept:** the Town (layout, buildings, Lantern level, decorations),
  **gear** (every copy, its stars and each hero's loadout; the owner,
  revision 6),
  unlocked heroes, campaign progress, the map trail, settings.
- **Ring 6 and later are checkpoints (the owner, 0.7.1):** clearing them
  keeps hero levels. Levels 16 to 30 are ring 6's whole climb (about 74,000
  gold); without them ring 7 would start at level 0 against tougher enemies.
- **Why the Town and gear stay:** each ring's enemies are much tougher
  (ring 2 has 2.25× ring 1's health and hits 1.85× as hard; see "Ring
  difficulty"), so the player needs some power that carries over. The Town is
  that power, paced by the Lantern's requirements, and gear is the second,
  paced by the Forge's star cap (which the Lantern caps per ring). The
  per-ring climb (gold and hero levels) still starts fresh, so each ring
  stays a new challenge.
- **Softening:** the first Store visit after a wipe is a cheap starter
  stock, and the Lantern's gold bonus still applies: +25% per ring, +50%
  per ring from ring 5 on.
- **The mega-run confirmation screen** lists exactly what will be wiped.
- **In code since 2b-i:** a ring clear no longer wipes `upgrade_levels`
  (the building levels) or `town`. The toll text says so, and the ring 1–3
  bot sweep was re-run (see the Town's as-built notes). Hero levels joined
  the wipe in 3c (`Meta.advance_area`). Gear is never wiped.
- Before phase 4 ships, the owner sees the exact wipe list once more.

## Save data

- `Meta` gains:
  - `town`: `{lantern: level, placed: [{id, kind, x, y}], roads: [[x, y]],
    owned_decor: {id: count}}`. Built in 2b-i (lantern and placed
    buildings); `Town.validate` heals it on every load.
  - `materials` is shown as Shards.
  - `hero_levels` (`{hero: level}`).
  - `gear` (`[{uid, id, star}]`, one entry per copy) and `loadouts`
    (`{hero: {weapon, armor, acc1, acc2: uid}}`, one per hero since gear
    is locked to its hero; revision 7). Gear lasts the whole
    campaign, so it is healed on load like the Town (built in 3a): loadout
    uids that no longer exist are emptied, stars are clamped to 1–5, an
    unknown item id is dropped from the loadout, and a copy is never
    deleted.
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
     `tests/playtest.gd` the menu, frame, map and Town cases (the Equipment
     cases are in `tests/playtest_gear.gd`).
   - 2b-ii: the Town art, after the owner approves one Town mockup screen.
     Built (see the Town's as-built notes).
   - 2c: decorations, Glow, and roads (the late-ring gold sink). Decor
     gets the same saved `"turn"` as buildings from the start, so saves need
     no second migration.
3. **Equipment and hero levels.** Item data, effects, the paper doll and
   the level track.
   - Revision 6 (gear sets, stars and merging) sets the scope. Built in
     parts: 3a items, sets, stars, merging and the doll; 3b drops and
     selling; 3c hero levels; 3d the gate and the retune. Art: an icon
     per item, star pips and a set-coloured frame.
   - Before it ships: re-run the balance gate with statues and gear at
     their expected levels and retune the rings into the 60–80% target band
     (see "Balance gate" under Decorations). This is a hard rule. Done in
     3d: see "Ring difficulty".
4. **Store**, the wipe changes and the starter stock. Then re-run the
   reaction-bot sweep and tune item values.
5. **In-run screens** restyled with the theme.

## Risks

- **Difficulty:** hero levels and equipment add power on top of buildings.
  After phases 3 and 4, re-run the reaction-bot sweep and tune.
- **Content:** about 24 items need names and stats. The Town needs about 17
  building and Lantern sprites, 12 decorations and a road tile set.
- **Town power across rings:** buildings, statues and gear now carry
  over, so their total power grows over the whole campaign. The Lantern's
  ring conditions cap it (gear through the Forge's star cap). Both 2b-i sweeps (`--meta=N` and `--town=N`) support the caps;
  re-run them on rings 2 and 3 once equipment and hero levels add power.
  Items live in one data table.
- **Tests:** the playtest needs rewriting for the new menu (it taps title
  buttons today).
- **Gameplay frame offset:** absolute coordinates in the HUD and joystick
  are the main source of bugs. The playtest drives touches at 480×1040 to
  catch them.
