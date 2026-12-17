# Main menu redesign — plan

Status: agreed. Revision 1 was reviewed by Fable ("agree with changes");
revision 2 applied those five changes and added the owner's follow-up
requests (a scrolling linear map and a building area). Fable agreed with
revision 2 subject to four changes, which are applied below.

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
- **The map replaces the current story panel.** The premise and the ring
  intro sit in a header at the top of the map.

### The Camp (from Play)

The Wicks' camp at the Lantern. Six building plots surround the Lantern,
drawn in the game's pixel style:

| Building | Effect per level | Max | Replaces |
| --- | --- | --- | --- |
| Hearth | +12 max HP | 10 | Vitality |
| Forge | +8% damage | 10 | Power |
| Gunsmith | +6% fire rate | 8 | Rapid Fire |
| Scout Lodge | +4% move speed | 6 | Swiftness |
| Orb Cellar | +5 starting balls | 10 | Head Start |
| Hunters' Hall | +12% balls from elites | 10 | Elite Bounty |

- **Building and upgrading:** an empty plot shows stakes and a BUILD price.
  Tapping a building opens a card with its level, effect now and next, the
  cost, and an UPGRADE button. Costs are today's meta costs.
- **Art:** each building has its own silhouette: a bonfire hearth, a forge
  with a glowing chimney, a gunsmith's workshop, a lodge tent and
  watchtower, a cellar hatch over glowing orbs, and a hunters' hall with
  trophies. They are drawn at about twice the mockup size, on a ground
  plane with paths and pools of lantern light.
  - Two looks per building (levels 1–5 and 6+), 12 sprites done well,
    plus the Lantern and an empty plot.
  - Labels carry the icon; there is no extra badge beside the building.
- **Save compatibility:** levels stay in `Meta.upgrade_levels` under the
  same ids, so existing saves carry over.
- **Optional, not in this plan:** a Lantern level that unlocks plots, like
  a town hall. It would add a gold sink, so it waits for a balance pass.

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
and feature unlocks. The owner's rule is "your permanents wipe and
everything", so:

- **Wiped:** gold, materials, buildings (the camp returns to empty plots),
  hero levels, equipment, and feature unlocks.
- **Kept:** unlocked heroes, campaign progress, the map trail, settings.
- **Softening, per Fable:**
  - The first Store visit after a wipe is a cheap starter stock.
  - The Lantern's +25% gold per ring still applies.
- **The mega-run confirmation screen** lists exactly what will be wiped.
- Before phase 4 ships, the owner sees the exact wipe list once more,
  since it now includes hero levels and equipment.

If the owner would rather keep buildings or gear across rings, it is a
one-line change in `Meta.advance_area()`.

## Save data

- `Meta` gains:
  - `hero_levels` (`{hero: level}`).
  - `owned_items` (item ids) and `loadout` (`{slot: item_id}`).
  - `settings` (`{music, sfx, haptics}`), replacing `muted`.
  - `store_seed_day`.
- Old saves load with empty values, and `muted` maps to music and SFX at 0.
  A test checks backward compatibility.

## Phases

Each phase ends with tests, autoplay runs, green CI and a Fable review.

1. **Theme and shell, all five tabs present.**
   - Built: the generated frames, fonts and icons, `Theme`, tab bar, top bar,
     EXPAND everywhere with the centred gameplay frame, safe area, the Play
     tab (hero swap, PLAY, MEGA) and Settings (audio buses, music loop,
     haptics, legal text).
   - Stubbed: Store, Equipment, Alliance, Map and Camp ("Opens in the next
     update").
   - The old title screen stays reachable with `--old-title` until the
     playtest is rewritten.
   - New playtest cases: the tab bar, scroll-drag not firing buttons, and
     screen fit at three sizes. First confirm the headless window honours
     480×1040 before building tests on it.
2. **Map and Camp.** The trail, scrolling and fading; the six buildings
   with their art. Buildings take over the old upgrade list.
3. **Equipment and hero levels.** Item data, effects, the paper doll and
   the level track.
4. **Store**, the wipe changes and the starter stock. Then re-run the
   reaction-bot sweep and tune item values.
5. **In-run screens** restyled with the theme.

## Risks

- **Difficulty:** hero levels and equipment add power on top of buildings.
  After phases 3 and 4, re-run the reaction-bot sweep and tune.
- **Content:** about 24 items need names and stats, and 18 building
  sprites need drawing. Items live in one data table.
- **Tests:** the playtest needs rewriting for the new menu (it taps title
  buttons today).
- **Gameplay frame offset:** absolute coordinates in the HUD and joystick
  are the main source of bugs. The playtest drives touches at 480×1040 to
  catch them.
