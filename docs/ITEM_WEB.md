# Items: the catalog and how combos happen

This file is for us. The game never shows any of it: players find it out
(docs/PLAYTEST2_PLAN.md, section 4g).

## 1. The owner's direction (revision 4)

The owner, after reading revision 3's planned pairs:

> "I wish there was more. Not every item NEEDS to have an opposite issue,
> some items are great alone, some items need two… it's probably easier
> just to build a ton of items then let the synergies just happen… Sometimes
> 2 items do nothing for each other… it feels like we're manufacturing too
> hard."

Earlier, on uniqueness: "I don't want to copy other games… Of course there
can be overlap but it would be suspicious if everything was from another
game."

So:

- **Many items, each a clear effect of its own.**
  - Some are plain.
  - Some carry a cost.
  - Some do little until something else is there (build-arounds, the
    owner's "some items need two").
- **No item is designed around a partner.** Combinations come from the
  shared rules in section 2, not from pair-specific code. Some pairs are
  great, some are terrible, and many do nothing for each other.
- **Where an item has a cost,** the cost is on its card. What two items do
  together is never on a card.
- **Many items reach into systems only this game has**: the Sieve, the
  wave clock, balls, cover and auto-aim. The genre's basic verbs (fire,
  ice, bounce, pierce, homing) stay as common ground.

Revision 3's "great alone, one good partner, one bad partner" test is
withdrawn.

**Revision 5** (the owner, passing on a 300-item list from another tool):

> "Don't manufacture features just to check a box that that 1 item was
> added. Only add items that are feasible in this game, tailor the features
> to the game and not the game to the features. Change names that you don't
> think flow well with the game. I asked it to make items first and THEN
> find the bad or good synergies."

So an outside item comes in only if it runs on systems the game already
has, under a name in the game's own voice. Section 8 records what was
taken, merged and cut.

**Revision 6** (the owner, on companions, then on how we choose):

> "Why not add drones? Little dudes that either fly around you or fly
> around the map picking up orbs or shooting… They don't even need to be
> drones, a little ghost, a med boost one that heals periodically, a drone
> that 'suspiciously' looks like an Amazon drone that can have a chance to
> randomly drop a small pickup buff like 2.5% fire rate increase, and when
> I say small like small, it shouldn't replace a whole item."

> "I want you and Fable to agree on items to add, I don't want you to add
> every one of them, if it wouldn't fit the game or is too janky then don't
> add it but you both have to agree to add or remove."

So every item in section 5 is one Claude and Fable both agreed to, and any
addition or removal from here on needs both. Companions get their own
shared rules (section 2, rule 8).

## 2. The shared rules (what combinations come from)

These are built (D1, src/combat/shots.gd). Every item is coded against
them, never against another item.

1. **A shot passes through stages:**
   - pattern (how many shots, which way);
   - feed (damage, rate, size);
   - flight (how it travels);
   - on-hit (what a hit sets off).
   Each item changes one stage or one stat, and stages stack.
2. **One flight wins.** Lob > Orbit > Boomerang > Straight. A higher
   flight replaces a lower one; a few known blends exist:
   - Lob + Orbit: shells circle you, then drop at your side.
   - Lob + Boomerang: a shell lands twice.
   - Seeker bends whatever flight wins.
   Overrides are a normal source of "these two do nothing" (Phase Rounds
   and Lob Shell, for instance).
3. **Your own blasts hurt you** (4% of max HP, at most once a second),
   unless something makes you blast-proof.
4. **Cold puts out fire.** Frozen enemies take double from blasts.
5. **Hits made by other hits are damped.** Blasts, arcs and shards never
   set off more blasts or arcs, and chill at half rate.
6. **Live effects read the moment they happen** (your speed, the enemy's
   speed, the clock, the crowd, your balls), so anything that changes those
   changes them.
7. **Stats are rebuilt from what you own,** in a fixed order, so buying
   order never matters:
   1. the base;
   2. flat adds;
   3. "+X%" summed together;
   4. "×N" multipliers;
   5. live effects.
8. **Companions are yours.**
   - Their shots are your shots at a share of your damage. They carry your
     on-hit payloads and can crit, but fly straight: no flight or pattern
     items, and no live bucket.
   - Their hits count as spawned for chill (half rate), like blasts and
     arcs.
   - Their blasts hurt you like yours.
   - They can't be hurt and don't block enemies' bodies.
   - Anything a companion picks up counts as yours.
9. **A shot carries its payloads.** Each shot copies its burn, chill,
   blast, chain and split when it is fired, and its blasts and arcs pass on
   that shot's burn and chill.

## 3. The guardrails (what we do plan)

We plan only what keeps the game working, not the combinations:

- **Budgets per frame:** blasts 10, arcs 24, and SHOT_CAP 200 shots.
  Doubled things obey the shot and enemy caps.
- **No loops.** Spawned hits never spawn more of themselves.
- **No farms.** Nothing created by an item drops balls or gold unless the
  gate has checked it (doubled enemies drop nothing).
- **Staples stay plain** (+20% damage or fire rate, +12% speed, +25 HP,
  +10% crit; additive, stack to 3), so "buy everything plain" is safe but
  never the best build.
- **Floors** (share of the base): speed 0.4, fire rate 0.2, damage 0.15,
  max HP 0.25, shop price 0.6. Glass Jaw on top of every −max HP item
  still leaves a body; Haggler can't make the shop free.
- **Ceilings:** fire rate stops at 12 volleys a second (the worst-case
  shot harness is measured there).
- **Damage-taken reductions multiply,** then stop at the existing 0.35
  floor (Iron Plating, Dig In, Padded Coat, Back to the Wall, Ball Armour,
  gear).
- **Caps on new money:**
  - Split Peg at +20% a pour (the cut Ping Pegs' cap);
  - Ripe Balls at +30% a pile, only on balls you pick up yourself (the
    wave-end sweep pays base value);
  - Deep Pockets on pickups only, never on balls it made, with a
    fractional carry so small piles still count.
- **Companions:** at most 6 bodies on the field, and their shots count
  toward the shot cap. Courier parcels are "+X%" in the summed tier, like
  staples, and stop at +10% per stat.
- **The shop's own items** (Haggler, Extra Shelf, Second Look) don't raise
  the next price, so buying them is never a hidden loss.
- **Needs.** Items that do nothing alone (Copper Wire without arcs, Deep
  Freeze without chill, Overclock without a companion) carry a "needs"
  field. Players may buy them anyway; the average shop bot skips them, the
  careless one doesn't.
- **Every item's own cost is on its card.**
- **Live bonuses share one bucket.** Every "+X% damage" that depends on
  the moment (who you hit, how you move, the clock) is added together
  before it multiplies your damage once. What belongs to you (Momentum
  Coil, Anchor) is read when the shot is fired, so a slow Orbit Ring shot
  keeps your stance from that moment. What belongs to the target or the
  world (Fast as the Wind, Big Game, Straggler) is read when it hits. Each
  new live item says which it is; Crowd Surfer and Red Line are read when
  fired. The live items are Crowd Surfer, Red Line, Ball Feed, Fast as the
  Wind, Momentum Coil, Anchor, Big Game, Clean Barrel, Opening Shot, Stare
  Down, Straggler, Long Shot and Spotless. Multiplied with each other they could
  reach about 6×; summed they stay near 3×.
- **What stacks:**
  - "×N" items and flight items are one copy each; a second Needle Feed or
    Lob Shell is never offered.
  - "+X" items stack to 3.

## 4. Listening: the pair report

`tests/pairs.gd` (D2) lets the game speak, and we read the answer.

- It runs items for 20 seconds against a fixed crowd, twice: standing in
  contact and kiting.
  - **Per change:** every single item, every item at its most copies, and
    each new or changed item against all others (about 100 runs).
  - **In full** (every pair): at the end of D2a, the end of D2b, and in
    phase E.
- It writes damage per second, self-damage, hits taken, peak shots and
  dropped blasts to a table. Frame time stays in the worst-case harness,
  because bots running alongside make timing meaningless.
- It flags only:
  - crashes and script errors;
  - load: shots at the cap, or blasts dropped every step;
  - runaways (damage per second over 4× the better single item);
  - suicides (self-damage over half of max HP in 20 seconds);
  - unkillable (standing in contact for 20 seconds with health not
    falling).
- We fix crashes and load problems. Runaways and suicides are looked at
  and usually left alone: if they can be read off the two cards, they are
  the owner's "ahh poo". Everything else stays as found.
- The gate reports each item's pick rate against win rate, so items that
  are simply too strong or too weak show up there.
- Run it with `godot --headless --fixed-fps 60 --path . tests/pairs.tscn --
  --pairs=full|singles|<item id> --out=<csv>`. Sieve items are left out
  (they do nothing in the arena). The full run is the default and takes
  about five minutes; it is run in full after every item change (there is
  no sampled run).
- It runs on one fixed map and resets the hero for every trial, so two
  runs of the same code give the same table. Until D2b-ii the arena laid
  out its crates from a fresh seed each time, and two runs of the same
  code differed on most rows (damage taken in contact anywhere from 138 to
  180, kiting damage by about ±10%); compare only reports made since.
- **First full run (end of D2a, 43 arena items, 1,948 trials):**
  - no script errors;
  - no load (24 shots at most, no dropped blasts);
  - 46 suicides, every one with Blast Caps or Lob Shell fired at enemies
    in contact;
  - two runaways in contact (Lob Shell with Orbit Ring or Seeker Eye, about
    4.4× the better single).
  All are on the cards ("your blasts hurt you too"), so all stay as found.
  (Since 0.7.1 a shell's own burst spares you; Blast Caps still doesn't.)

## 5. The catalog

One line per item, as its card would say it. "1" is built in D2a or D2b,
"1b" joins D2b (revision 5, cheap to build), and "2" is built in D4.
Numbers are first drafts for the gate.

**No token taxes (after the first ring-1 check).** An item carries a cost
only when the cost is the item: Needle Feed, Cannon Bore, Lob Shell, the
per-shot split of Twin Barrel and Fan Choke, Colossal, Sprint Boots, Iron
Plating, Short Fuse, Recoil Spring, Second Wind, Heavy Slug. The small
−8% to −15% taxes on twelve others, and Seeker Eye's slower shots, are
gone: together they multiplied a random build down to about a third
before any gains, and five items sat below a plain hero on their own.
That was the manufacturing the owner objected to ("some items are great
alone"). The staples went back to the old stat sizes (+20% damage, +20%
fire rate, +12% speed, +25 HP, +10% crit) at the same time.

### Staples (plain; stack to 3; one shop card is always a staple)

| Item | Card | Batch |
|---|---|---|
| Hair Trigger | +20% fire rate. | 1 |
| Whetstone | +20% damage. | 1 |
| Light Boots | +12% speed. | 1 |
| Heart Jar | +25 max HP and heal 25. | 1 |
| Mending Moss | Clear a wave in time: heal 12% of max HP. | 1 |
| Keen Edge | +10% crit chance. | 1 |

### Pattern

| Item | Card | Batch |
|---|---|---|
| Twin Barrel | +1 shot per volley. Each shot −20% damage. | 1 |
| Fan Choke | +2 shots in a wide fan. Each shot −30% damage. | 1 |
| Rear Guard | +1 shot fires behind you. | 1 |
| Side Cannons | +1 shot to each side. | 1 |
| Doubling Gate | A ×2 gate floats ahead of you. Shots and regular enemies that pass through it double; copies drop nothing. | 1 |
| Echo Step | Every volley fires again 0.3 s later from where you stood, at half damage. | 2 |
| Spiral Barrel | +2 shots at 60% damage that sweep round you in a spiral, a little further each volley. | 2 |
| Burst Trigger | Fire in bursts of three quick volleys, then a pause. +15% damage. | 2 |
| Shaky Hands | +3 shots, sprayed wide. Each shot −45% damage. | 1b |

### Feed

| Item | Card | Batch |
|---|---|---|
| Needle Feed | Fire rate ×2.5. Damage ×0.5, small shots. | 1 |
| Cannon Bore | Damage ×2.8, big slow shots. Fire rate ×0.45. | 1 |
| Heavy Slug | +35% damage. Shots fly 15% slower. | 1 |
| Recoil Spring | +40% damage. Lose 1% fire rate per 2% damage above your start, down to −60%. (One copy.) | 1 |
| Hot Barrel | Firing without a break heats the barrel: up to +30% fire rate after 15 s. With no target in reach it cools. | 1 |
| Crowd Surfer | +3% damage for every enemy on the field, up to +60%. | 1 |
| Red Line | Damage rises as the wave clock drains: up to +60% in its last fifth, and in a frenzy. Nothing at the boss. | 1 |
| Ball Feed | While firing, spend 2 balls a second from your next Sieve throw: +50% damage. With none left, no bonus. | 1 |
| Clean Barrel | The first 5 volleys of each wave deal +200% damage. | 2 |
| Gold Round | Each shot has a 5% chance to be a gold ball: ×4 damage, and a kill with it drops 3 balls. | 2 |
| Hollow Point | Crits deal +40% more damage. | 1b |
| Big Shot | Shots are 30% bigger. | 1b |
| Big Game | +35% damage to elites and the boss. | 1b |
| Glass Jaw | +80% damage. −45% max HP. (One copy.) | 1b |
| Loaded Dice | Crit rolls get a second try. | 1b |
| Opening Shot | Your first hit on each enemy deals +60%. | 2 |
| Stare Down | Each hit in a row on the same enemy: +5% damage, up to +40%. A new target starts it over. | 2 |
| Straggler | +40% damage to an enemy with no other enemy close by. | 2 |
| Spotless | +5% damage for every 3 s without taking damage, up to +40%. Any damage starts it over, your own blasts too. | 2 |

### Flight

| Item | Card | Batch |
|---|---|---|
| Lob Shell | Shots arc over walls and burst where they land. Fire rate −20%. | 1 |
| Orbit Ring | Shots circle you for 2.5 s instead of flying out. | 1 |
| Boomerang Fins | Shots fly out and come back through you, hitting both ways. Range −25%. | 1 |
| Seeker Eye | Shots curve toward enemies. | 1 |
| Phase Rounds | Shots pass through walls. | 1 |
| Long Barrel | Range +40%, shots 25% faster. | 1 |
| Short Fuse | +40% damage. Range −45%. | 1 |
| Wild Eye | +40% damage. Auto-aim picks a random enemy in reach instead of the nearest. | 1 |
| Hang Fire | Shots stop after 240 px and hang in the air for 1.5 s, hitting everything that walks into them. | 2 |
| Slipstream | Running while you fire throws your shots faster and farther. | 2 |
| Tunnel Vision | +40% damage. Auto-aim only reaches 260 px (normally 440). | 1b |
| Long Shot | Hits deal +1% damage for every 10 px the shot flew, up to +50%. | 2 |
| Swell Shot | Shots grow as they fly, up to twice their size. Shots fly 20% slower. | 2 |

### On hit

| Item | Card | Batch |
|---|---|---|
| Blast Caps | Shots explode on hit for half their damage. Bigger hits, bigger blasts. Your blasts hurt you too. | 1 |
| Ember Rounds | Hits set enemies burning; burns stack up to 10. | 1 |
| Frost Rounds | Hits chill and slow enemies; four chills freeze them. | 1 |
| Chain Coil | Hits arc to a nearby enemy for half damage. | 1 |
| Splinter | Hits burst into 2 shards (40% damage each). | 1 |
| Drill Tip | Shots pierce 2 more enemies. | 1 |
| Ricochet Lining | Shots bounce off walls twice. Shots fly 10% slower. | 1 |
| Knockback Slug | Hits shove enemies back a little (not elites or the boss). | 1 |
| Marked Rounds | Enemies you hit take +30% from blasts, burns, arcs and thorns for 3 s. | 1 |
| Blight | Hits stack blight; at 3 an enemy loses 3% of its max HP a second (not the boss). | 2 |
| Eggshell | +40% damage. Shots shatter on anything: no pierce, no bounce. | 2 |
| Static Charge | Hits charge an enemy; the 5th discharges into 3 enemies nearby for half that hit's damage. | 2 |
| Copper Wire | Arcs reach 60% farther and jump to one more enemy. | 1b |
| Deep Freeze | Freezes last twice as long. | 1b |
| Near Miss | A shot that passes close to an enemy bursts once, for half damage. Your blasts hurt you too. | 2 |
| Undertow | Hits pull nearby enemies toward the one you hit (not elites or the boss). | 2 |
| Wildfire | An enemy that dies burning passes its burns to the nearest enemy. | 2 |
| Cork | Hits stop an enemy from shooting for 1.5 s, then it can't be corked for 3 s (not the boss). | 2 |
| Grab Bag | Each volley carries one of burn, chill, arc or blast, at random. Your blasts hurt you too. | 2 |

### Body

| Item | Card | Batch |
|---|---|---|
| Iron Plating | −25% damage taken. −12% speed. | 1 |
| Blast Plate | Half damage from exploders; none from your own blasts. −10% max HP. | 1 |
| Thornhide | Enemies that touch you take twice your shot damage. −8% speed. | 1 |
| Kinetic Ward | Blocks one hit every 5 s. Your own blasts count as hits. | 1 |
| Second Wind | Once a run, get back up at 40% HP. −15% max HP. | 1 |
| Coal Heart | +25 max HP. 15% of hits set a burn. Heal near burning enemies. | 1 |
| Static Field | Enemies near you move 30% slower. | 1 |
| Sprint Boots | +25% speed. −10% max HP. | 1 |
| Momentum Coil | +25% damage while moving. −25% while standing still. | 1 |
| Anchor | +30% damage while standing still. −30% speed while firing. | 1 |
| Colossal | +60% max HP and heal it. −25% speed. | 1 |
| Fast as the Wind | +12% speed. Deal more damage the faster you are than the enemy you hit, up to +60%. | 1 |
| Afterimage | Every 4 s you leave an afterimage; regular enemies near it chase it for 1 s. | 2 |
| Pocket Shield | Block the first hit of every wave. | 2 |
| Small Frame | You are 30% smaller. −15% max HP. | 2 |
| Last Gasp | Under 30% HP: +40% fire rate and +20% speed. | 2 |
| Dig In | −30% damage taken while standing still. | 1b |
| Padded Coat | −40% damage from enemy shots. | 1b |
| Thick Skin | After a hit, you stay safe 0.5 s longer. | 1b |
| Close Shave | 10% of hits miss you. | 1b |
| Poultice | +30% healing from everything. | 1b |
| Long Stride | After 2 s on the move, +20% speed until you stop. | 2 |
| Skittish | Take a hit: +40% speed for 2 s. | 2 |
| Headlong | +20% speed while moving toward the nearest enemy. | 2 |
| Stomp Boots | Every 150 px you walk sets off a blast at your feet for half your damage. It doesn't hurt you. | 2 |
| Back to the Wall | −25% damage taken while you're next to cover. | 2 |
| Brimful | Healing past full HP charges a block: every 15% of max HP of it blocks one hit. Holds one. | 2 |
| Startle | Take a hit: enemies within 250 px slow 40% for 1.5 s (not the boss). | 2 |
| Return to Sender | Enemy shots that hit you fly back at the shooter for your shot damage. | 2 |
| Cinder Trail | You leave embers as you walk; enemies standing in them catch fire. | 2 |
| Scorched Earth | Your blasts leave burning ground for 2 s. | 2 |

### The clock

| Item | Card | Batch |
|---|---|---|
| Borrowed Time | Kills add 0.3 s to the wave clock. An overrun brings one more elite. | 1 |
| Gatekeeper's Oath | Wave cleared in time: next Sieve gets a ×2 gate (one at most). Out of time: lose it, or get a −30 gate. | 1 |
| Second Hand | The wave clock runs 25% slower while you stand still. | 2 |
| Snooze | Once a block, the first overrun waits 10 s before the next wave joins. You're still out of time. | 2 |

### Balls and the Sieve

| Item | Card | Batch |
|---|---|---|
| Hoarder | Elites drop 30% more balls. | 1 |
| Lucky Gates | Higher multipliers on the Sieve, and bigger subtracts too. | 1 |
| Soft Gates | Subtract gates on the Sieve take half as much. | 1 |
| Mystery Plus | A ? gate on every Sieve board. | 1 |
| Golden Touch | +15% gold from the run's balls. | 1 |
| Heavy Balls | Sieve balls fall faster and bounce less. | 1 |
| Rubber Balls | Sieve balls bounce wildly off everything. | 1 |
| Magnet Gates | Sieve gates pull nearby balls toward them. | 1 |
| Ball Bank | Balls you kept from the last Sieve earn 10% at the next one. | 1 |
| Split Peg | The Sieve gets green pegs that split a ball in two the first time it touches one, up to +20% a pour. | 2 |
| Ball Armour | Balls you keep unspent from the shop: −1% damage taken for every 10, up to −25%. | 2 |
| Sieve Echo | +1% damage for every 10% your last Sieve grew your balls, up to +30%. | 2 |
| Bruise Jar | Each hit you take jars balls equal to the wave number (10 hits a block); they join your next Sieve. | 2 |
| Mason's Trowel | Every 8th kill leaves a low wall where the enemy fell for 8 s. It stops enemy shots, not bodies. | 2 |
| Scoop | Pick up balls from 50% farther away. | 1b |
| Deep Pockets | +10% balls from everything you pick up. | 1b |
| Feather Balls | Sieve balls fall slower. | 1b |
| Ball Rush | Each ball pile you pick up: +5% fire rate for 12 s, up to +40%. | 2 |
| Ripe Balls | Ball piles grow 10% every 2 s on the ground, up to +30%. The wave-end sweep pays them plain. | 2 |
| Ball Mines | Enemies set off ball piles they step on: a blast for 2× your damage. The balls are lost; it hurts you too. | 2 |
| Pick-Me-Up | Every 4 balls you pick up heals 1 HP. | 2 |
| Fool's Gold | Elites and clean clears give 50% more balls. Enemies move 15% faster. | 2 |
| Tight Gate | The Sieve's best × gate is half as wide and worth 50% more (rounded up). | 2 |

### The shop

| Item | Card | Batch |
|---|---|---|
| Haggler | Shop prices −15%. | 1b |
| Extra Shelf | +1 card in the shop. | 1b |
| Second Look | Your first reroll in each shop is free. | 1b |

None of the three raises the next price.

### Companions (revision 6; built in D2c)

Each copy of a body companion adds one more (up to 3); the Medic and the
Courier Drone get stronger per copy instead.

| Item | Card | Batch |
|---|---|---|
| Gun Drone | A drone circles you and fires at the nearest enemy you can see, once a second, for 35% of your damage. | c |
| Ghost | A ghost drifts through walls to the enemy farthest from you. Its shots go through cover: 35% of your damage. | c |
| Fetch Drone | A drone flies out to balls and parcels on the ground and brings them in, one pile at a time. | c |
| Medic | Heals 3% of max HP every 8 s (+1.5% per extra copy). Stops when the wave clock runs out. | c |
| Courier Drone | Once a wave, maybe: drops a parcel nearby. Walk over it for +2.5% to one stat for the run. Gone at wave end. | c |
| Guard Pup | A pup circles close and blocks enemy shots: one a second for the pack, a third faster per extra pup. | c |
| Plinko Pal | A Sieve ball bounces around near you, hitting enemies for 45% of your damage. | c |
| Overclock | Your companions act 40% faster. | c |

### Pacts (plan section 4f)

| Item | Card | Batch |
|---|---|---|
| Ember Pact | Elites get +50% HP, +20% speed and +30% damage until the next Sieve. After it: +1 shot per volley for good. | 2 |
| Blood Oath | −50% max HP until the next Sieve. After it: +50% max HP for good, and heal the gain. | 2 |
| Debt Pact | Get 300 balls now. The next Sieve's gain is halved. | 2 |

The pacts are free (the curse is their price) and don't raise the next
price; at most one a shop, never in the last (section 6, D4b-iii).

That is 138 items:

- 59 in batch 1 (including the 8 existing Sieve items);
- 20 in 1b (revision 5);
- 8 companions, "c" (revision 6);
- 51 in batch 2 (65 in the first catalog; 13 cut in the D4 review and
  Snake Shot after the first pair report, section 8).

D4 is built in three parts (agreed with the second reviewer):

- **D4a-i, shots (19):** Echo Step, Spiral Barrel, Burst Trigger, Clean
  Barrel, Gold Round, Opening Shot, Stare Down, Straggler, Spotless, Hang
  Fire, Slipstream, Long Shot, Swell Shot, Eggshell, Near Miss, Undertow,
  Wildfire, Cork, Grab Bag.
- **D4a-ii, body (11):** Pocket Shield, Small Frame, Last Gasp, Long
  Stride, Skittish, Headlong, Back to the Wall, Brimful, Startle, Return to
  Sender, Stomp Boots.
- **D4b, new systems (21):** Blight, Static Charge, Cinder Trail, Scorched
  Earth, Second Hand, Snooze, Split Peg, Tight Gate, Ball Armour, Ball
  Rush, Ripe Balls, Ball Mines, Pick-Me-Up, Fool's Gold, Sieve Echo, Bruise
  Jar, Mason's Trowel, Ember Pact, Blood Oath, Debt Pact, Afterimage.

Gold Round and Debt Pact go through the no-farms check before they ship.

**Build order (Fable):**

- **D2a:** recomputed stats, the staple slot, the gear remap, the shop
  bot, and the items that fit the D1 pipeline (all of batch 1 except those
  listed under D2b).
- **Then D3's minimum:** cards with icons, and the stats line. An APK goes
  to the owner after that.
- **D2b:** Doubling Gate, Ball Feed, Gatekeeper's Oath, Red Line, Crowd
  Surfer, Hot Barrel, Borrowed Time and Ball Bank, then the twenty "1b"
  items.
- **D2c:** the companions.
- None of 1b, the companions or batch 2 delays the APK after D3's minimum.

**Families and forms** stay dormant through D4. The owner's revision 4
("let the synergies just happen… manufacturing too hard") speaks against
them, so whether they come back at all is decided with the owner after the
phase E gate. The D1 form code is left in, unused.

## 6. Item rules worth writing down

- **Fast as the Wind:**
  - 1% damage for every 2 points by which your speed exceeds the enemy's
    speed plus 100, up to +60%.
  - Your speed includes Anchor's slow while firing; the enemy's is its
    stat times its chill and Static Field.
  - It applies in `shots.hit()` only.
- **Recoil Spring:** "start" is the damage after gear-set grants. One copy
  only.
- **"In time":**
  - Before the clock ends; on a block's last wave, before the frenzy.
  - A wave that overran, or one stacked by an overrun, is never in time.
- **Gatekeeper's gates:**
  - Placed by the Sieve generator's lane rules, and checked by the
    payouts harness (`--oath=N`).
  - An overrun or a frenzy removes the stored ×2 gate first, then adds a
    −30 gate.
  - As built, one counter from −2 to 1: a clear in time adds one, running
    out of time (an overrun or a frenzy) takes one away. So a clear in time
    takes a −30 back before it stores a ×2, and −30s stop at two (Fable:
    four on a small throw would be ruin).
  - One ×2 at most (second reviewer). On the second Sieve (throw 200, 612
    visits each) one ×2 moved the median from ×2.60 to ×3.62; two moved it
    to ×4.13 (p90 ×7.78) and put 49 boards past the outlier line, against
    7 with none. Two −30s: median ×2.38, 1% of throws below ×1.
  - The gates go only on levels of two or more lanes that hold still. A ×2
    takes an empty lane, then an add's, then a subtract's, on a level with
    no multiplier if it can, one a level. A −30 takes an add's or a
    subtract's lane, never an empty one (the safe way through). Soft Gates
    halves a −30 like any subtract. A skipped Sieve (nothing to throw)
    takes the stored gates with it.
- **Wild Eye's reach** is the fixed aim distance (440 px), not the shot
  range.
- **The Doubling Gate:**
  - A 44 px bar floats 80 px ahead of the hero in the direction they move,
    and fades while they stand still. It uses the Sieve's gate art.
  - Each shot or enemy doubles once. Elites and the boss never double.
    Copies obey the shot and enemy caps.
  - Copies carry a "doubled" mark (not a shard generation).
  - Doubled enemies drop nothing and give no kill credit.
  - Each doubling shows a "×2" pop and a gate flash.
- **Mending Moss** heals on clears, not per second, so it never pays for
  kiting.
- **Coal Heart's** own burn is one stack at the base burn share, however
  many Ember Rounds you hold.
- **The aim reach (440 px)** is written in three places (the hero's aim,
  the nearest-enemy search and Wild Eye's search). Tunnel Vision (1b) turns
  it into one run stat used by all three.
- **Floors:** besides the named floors in section 3, any stat that starts
  above zero keeps at least 10% of its base, so stacked "−X%" can never
  zero out shot range or shot speed.
- **Tunnel Vision** makes the aim reach a run stat (normally 440). Wild
  Eye's reach is that stat, so the two together pick among fewer enemies.
- **Fool's Gold** speeds enemies through the same multiplier the frenzy
  uses, so Fast as the Wind and Static Field read it.
- **Padded Coat** needs enemy shots to say they are shots when they hit
  (contact and hazards don't count).
- **Ground fire** (Cinder Trail, Scorched Earth) is one shared rule: a
  patch sets burns on enemies standing in it. Cold puts it out like any
  fire. It never burns you.
- **Poultice** comes with one heal function that every heal goes through
  (wave clears, Fern, Coal Heart, items, the Medic).
- **Batch 1b as built (D2b-i):**
  - Copies: Glass Jaw, Tunnel Vision, Loaded Dice, Shaky Hands, Copper
    Wire, Deep Freeze, Dig In, Padded Coat, Feather Balls, Extra Shelf and
    Second Look take one copy; Thick Skin, Close Shave, Scoop and Big Game
    take two; the rest take three.
  - Close Shave: a miss gives the same safe time a hit would, so it
    really replaces a hit (a shorter beat let the next touch land at once,
    and the item did nothing in contact).
  - Padded Coat counts enemy bullets only; touches, exploders and hazards
    are not shots.
  - Extra Shelf brings the shop to four items plus the staple and is only
    offered without the fourth-card unlock: five cards fill the phone.
  - Shop items (and Sieve-only items) are not offered after the last
    Sieve, since no shop or board follows; Scoop and Deep Pockets still
    are, because balls still pay gold.
  - Second Look's free reroll comes first; paid ones then start from the
    first price.
  - Big Game and Fast as the Wind are read at the hit, so a shot fired at
    a grunt that lands on an elite gets the bonus. Big Game stops at two
    copies: three would be +105% at the boss, where runs are decided.
- **The rest of batch 1 as built (D2b-ii):**
  - Copies: one each, but Ball Bank (two).
  - Borrowed Time and Gatekeeper's Oath are a new stage, "the clock"
    (silver cards). After the last Sieve only the boss is left, with no
    clock and no board, so clock items, Red Line, Ball Bank and Ball Feed
    are not offered then (Ball Feed: no balls come in after it, so there is
    nothing for it to eat; second reviewer).
  - Hot Barrel's heat belongs to the hero: it rises while there is a
    target and cools without one. The shop's stats line shows the cold
    barrel.
  - Crowd Surfer counts the boss as one enemy, and doubled enemies, since
    they are on the field (Fable).
  - Ball Feed eats only the next Sieve's throw (never balls already thrown
    once) and counts what it eats as earned, like a shop buy. If it eats
    the whole throw, the Sieve is skipped and the shop still opens.
  - Borrowed Time's elite joins the incoming wave's queue. A doubled enemy
    buys no time.
  - Ball Bank pays as the Sieve opens, on the balls kept back since the
    last one; the interest stays kept back, so it is not thrown.
  - The Doubling Gate is its own node in the arena. Things count as
    crossing it only when they move from one side to the other within a
    few pixels of the bar, so the bar swinging round as you turn doubles
    nothing. A copy leaves 8° from the original, which turns 8° the other
    way; a doubled enemy fades in for 0.3 s before it can act (Fable).
    Every doubling flashes the gate; a doubled enemy also pops a "×2" (at
    most four a second: one for every shot would bury the screen). Lob
    and orbit shots don't cross it. Enemy shots stop doubling past 120 in
    flight.
- **Batch 2's statuses** (Blight, Static Charge, Hex) are counters and
  timers on the enemy's status, beside burn, chill and the mark. An enemy
  shows one tint, so they need a priority order.
- **Companions:**
  - The Ghost heads for the enemy farthest from you, so it clears the
    stragglers that hold up the clock.
  - The Medic stops when the clock runs out (an overrun or a frenzy) and
    at the boss's enrage, so it never pays for kiting.
  - The Courier Drone's chance is 40% a wave, +20% per extra copy. A
    parcel names its stat (fire rate, damage, speed or max HP). The art is
    a plain quadcopter with a taped brown box: no logo, no brand.
  - Plinko Pal's hits are plain damage with no payloads, which keeps it
    apart from the Gun Drone.
- **The companions as built (D2c):**
  - One node, `src/combat/companions.gd`, steps and draws them all.
    Stage "companion" (teal cards). Numbers are in `item_tuning.gd`.
  - Bodies: one per copy of the Gun Drone, Ghost, Fetch Drone, Guard Pup
    and Plinko Pal, and one Medic however many copies. Six at most: past
    that the shop offers no new body, but still a second Medic, the
    Courier and Overclock. A buy that reaches the cap swaps any other body
    card on show for a fresh card (second reviewer: with two on the shelf
    both could be bought, for seven).
  - Companion shots are spawned shots (gen 1): your burn, chill, blast and
    chain, half-rate chill, can crit, never split (no loops), no live
    bucket at fire or at the hit (Big Game and Fast as the Wind skip
    them). They count toward the shot cap, and the Doubling Gate doubles
    them like any shot of yours.
  - Gun Drone: circles 34 px out; aims with your reach and sight.
  - Ghost: hangs 50 px off the enemy farthest from you, 120 px/s, and
    fires at whatever is within 170 px of it.
  - Fetch Drone: goes only for piles past your own reach. One pile is the
    balls within 34 px of the one it was sent for (an elite's scatter),
    or one parcel. It lets them go at your feet, so they count as yours.
  - Medic: timer runs only in a fight with the clock running; no heal
    above full HP.
  - Courier: decides as the wave starts, comes 4–10 s into the fight and
    drops 90–170 px from you. A parcel names a stat still under +10%; with
    all four there, it doesn't come.
  - Guard Pup: when rested, steps between you and the nearest enemy shot
    flying at you within 170 px, and eats it.
  - Plinko Pal: 230 px/s, bounces off cover, the arena's edge and
    enemies, on a 130 px leash round you; the same enemy at most every
    0.5 s; 45% of your damage. At the leash it turns back toward you, up
    to 26° to one side: plain reflections kept it on chords that missed
    the crowd round you (+1% in the first harness run). After bouncing off
    cover it ignores the leash for 0.3 s: else it turned straight back
    into the same crate and froze while you kited (second reviewer: 2.2 s
    a trial on average, worst 5.4 s; now worst 0.12 s). It bounces off
    enemies rather than passing through them: through, it only paid when
    standing in a crowd, and a Sieve ball bounces off pegs. Past two
    leashes (260 px) it paths home round cover until it is back inside
    one: freed by those pauses it wandered up to 500 px off, out of sight
    (second reviewer). Now 265 px at most while you kite, worst freeze
    0.08 s.
  - The Plinko Pal and the Fetch Drone move at least 1.3 times your speed,
    so a fast hero never outruns them.
  - Overclock speeds up everything they do (fire, flight, the Medic's
    timer, the pup's rest, the ball), but not the Courier's chance.
  - Looks: rotors spin, the ghost and the Medic bob, the Guard Pup hops
    (the owner's ask) with a squash as it lands, the gun turns to its
    target and flashes, the Medic pulses when it heals, the pup rings when
    it blocks, parcels drop in and bob.
  - The pair report now steps the companions. Two harness bugs hid them at
    first: the arena stayed "hero_dead" after a trial's death, so they
    stood idle. Singles against plain (31.4 contact, 21.1 kited): Gun
    Drone +11% / +16% (three: +35% / +41%), Ghost +11% / +17% (three:
    +35% / +51%). Whetstone is +20% both ways. The Plinko Pal, averaged
    over 8 seeds after the fixes above: +3.5 / +2.0 dps (three: +8.4 /
    +4.5), against the Gun Drone's +3.9 / +3.2. The Medic, pup, Fetch
    Drone and Courier don't show in dps.
  - For phase E (second reviewer): three Medics heal about 0.75% of max
    HP a second against the boss until it enrages; three pups block up to
    three shots a second.
  - Phase E probe (ring 1, 16 paired seeds, taken at shop 1): three Medics
    8 wins against 6 plain, fine. Three pups 11 wins, and 11 of 11 boss
    fights won, so the pack now shares one rest after a block: 1.0 s, a
    third faster per extra pup (0.75, 0.6 s; `TuneS.pup_every`).

- **The shot items of batch 2 as built (D4a-i):**
  - Numbers are in `item_tuning.gd`. One copy each, except Spiral Barrel
    and Undertow (two).
  - Echo Step: the volley's shots (after any stray) fire again 0.3 s later
    from where you stood, each at half its own damage (a Spiral shot's
    echo is 30%), with the same Grab Bag draw. An echo never echoes; its
    live bonus is read when it fires.
  - Spiral Barrel: two unaimed shots evenly round you at 60% damage,
    turning about 32° a volley (four with two copies). At full damage it
    tripled your damage when surrounded (92.7 against Fan Choke's 64.2 in
    the pair report); at 60% it sits level with Fan Choke.
  - Burst Trigger: once a volley is stored, three fire 0.07 s apart,
    borrowing two that the pause pays back, so volleys a second don't
    change. Idle it stores one volley like any hero: storing three gave
    it 15% more volleys while kiting (second reviewer). Idle time only
    finishes the volley in progress, so the borrowed volleys are paid back
    while firing; paid with idle time, which a plain hero wastes, they
    still came to 19% more while kiting. Freezing the whole debt instead
    left it 5% short of plain; this way it is +15% kiting as well, and a
    plain hero is unchanged.
  - Clean Barrel: +200% in the live bucket for 5 volleys (the card says
    "+200%", not "triple": live bonuses add). They refill when
    a wave starts after a break, not when one joins by an overrun.
  - Gold Round: 5% of fired shots (not shards or companion shots) are
    gold, ×4 their damage outside the live bucket, like a crit. A kill
    with one drops 3 balls; a doubled enemy drops nothing. The card said
    "a ball", but only elites drop balls otherwise (5 to 31), so one ball
    meant nothing.
  - Read at the hit: Opening Shot (once per enemy; companion shots don't
    use it up), Stare Down (your shot hits in a row on one enemy: the
    first plain, each after +5%), Straggler (no other enemy within 90 px,
    edge to edge) and Long Shot (a straight shot's path, an orbit's arc, a
    shell's straight line).
  - Spotless is read when fired: +5% per whole 3 s since a hit landed on
    you. A blocked or missed hit is not a hit; your own blast that lands
    is.
  - Hang Fire: a straight shot stops after 240 px (past the 210 px ring
    ranged orbiters hold) for 1.5 s and hits
    every enemy that walks into it (no pierce spent), like a trap; a
    boomerang then heads home. Orbit and Lob win over it.
  - Slipstream: your speed toward the shot's way is added to it, and its
    reach grows to match. Sideways movement isn't carried, so aim stays
    true, and backing away never slows a shot: at first it did, and a shot
    thrown while you kited backwards ran out at 394 px, inside the 440 px
    aim reach.
  - Swell Shot: the radius grows evenly to twice its size over 320 px.
  - Eggshell: +40% (first +50%, the best plain pick for any build without
    pierce or bounce; Short Fuse, Tunnel Vision and Wild Eye pay for their
    +40%). No pierce or bounce for any shot, shards included. An orbit
    shot breaks on its first hit, and a boomerang doesn't come back.
  - Near Miss: a fired shot that passes within 26 px of an enemy without
    hitting it bursts once there: 46 px, half its damage with its live
    bonus, its burn and chill. A shot still closing in doesn't burst.
  - Undertow: enemies within 110 px of the one hit slide 12 px toward it
    (24 with two copies), stopping at its edge.
  - Wildfire: a burning enemy's stacks join the nearest enemy within
    170 px that isn't frozen when it dies (to the cap, at the hotter
    damage).
  - Cork: any hit by your shots (companions' too) silences a regular
    enemy for 1.5 s, then it can't be corked for 3 s. Corked enemies show
    a dull brown.
  - Grab Bag: each volley draws one of burn, chill, arc or blast, and
    every shot in it carries one more copy; the shots show its colour. Its
    blasts hurt you like any, so the card says so.

- **The body items of batch 2 as built (D4a-ii):**
  - Numbers are in `item_tuning.gd`. One copy each.
  - One block counter (second reviewer): Kinetic Ward, Pocket Shield and
    Brimful each add one charge, and one hit spends one, whichever filled
    it. The ward refills a missing charge after 5 s unhurt (a block or a
    hit restarts its clock), Pocket Shield fills one when a wave starts
    after a break (not an overrun's join, like Clean Barrel), Brimful as
    below. Your own blast uses a charge only with Kinetic Ward, the one
    card that names that cost. A ring shows a held charge, with a pip each
    when there are more. So Pocket Shield with Kinetic Ward holds two
    charges, and the ward brings back one every 5 s unhurt: the shared rule
    working as meant.
  - One definition of a hit: an enemy's touch, shot or blast, or your own
    blast, that lands. A blocked or missed hit is not a hit, and the
    boss's burning ground is not one either (it burns every frame).
    Skittish, Startle and Return to Sender read it. Spotless starts over on
    any damage, the burning ground too, so its card says "without taking
    damage" and "hit" keeps one meaning (second reviewer).
  - Brimful: healing past full HP fills a missing charge at 15% of max HP
    of overflow; while every charge is held the overflow is lost. Any
    overflow at all refilled it the next frame with regen gear (second
    reviewer).
  - Small Frame: your radius ×0.7 for every hit test and for walls, and
    the hero is drawn at that size.
  - Speed: Last Gasp (+20% under 30% HP), Long Stride (+20% after 2 s of
    holding a move, turning or not, until you let go), Skittish (+40% for
    2 s after a hit) and Headlong (+20% while your move is within 60° of
    the nearest enemy, seen or not) add up and multiply speed once. Last
    Gasp's +40% fire rate stops at the 12 volleys a second ceiling, like
    Hot Barrel. Companions keep up with your speed now, not your base
    speed: with all four you run at twice base, and the Fetch Drone fell
    behind (second reviewer).
  - Back to the Wall: −25% damage taken (with the other reductions, above
    the floor) within 30 px of a crate, edge to edge; a stone arc shows
    when it pays.
  - Startle: a hit slows regular enemies within 250 px by 40% for 1.5 s,
    with a pale ring and a pale tint on them. Static Field and Startle
    multiply and never slow an enemy below 25%; a chill comes on top, as
    with Static Field. Not the boss, which Static Field doesn't slow
    either.
  - Return to Sender: an enemy or boss shot that lands as a hit sends a
    shot from you at the shooter, for your shot damage. It is a spawned
    shot (gen 1: no live bonus, no split, no flight items) with your
    on-hit payloads, and it reaches the shooter past your range. A blocked
    or missed shot sends nothing (second reviewer).
  - Stomp Boots: every 150 px your feet move, a 64 px blast at them for
    half your damage with the live bonus, like Near Miss: a blast like any
    other (Marked Rounds, the blast budget), but it never hurts you. With
    no enemy in reach it only kicks up dust.
  - The pair report can't see most of these (its crowd only touches, and
    it stands still or kites in a circle): Startle cut damage taken in
    contact from 180 to 138 (Static Field 132) and Last Gasp lifted contact
    damage from 31.4 to 33.5; the rest read as plain.

- **The new combat systems of batch 2 as built (D4b-i):**
  - Numbers are in `item_tuning.gd`. One copy each. Ground fire, the
    Trowel's walls and the afterimage live in one node,
    `src/combat/ground.gd`, drawn under the bodies. The shots' stepping
    moved from arena.gd to shots.gd to make room (unchanged).
  - Blight: a stack per shot hit (yours, shards, companions'; not blasts
    or arcs), to 3, never fading. At 3 the enemy loses 3% of its max HP a
    second through the burn path (no flash, through shields; Marked
    Rounds doesn't touch it), elites alike. Never the boss: its HP grows
    with the ring, not your build, and 0.5% of a ring-1 boss was twice a
    plain hero's damage (second reviewer). A blighted enemy shows a
    sickly green. As first built it took 5 stacks and 0.5% on elites, so
    it did next to nothing: regulars die in 1–4 hits, and a wave-15
    crusher lost 4.5 HP a second. Now it is the elite melter (a wave-10
    crusher loses 11 HP a second, a third of a plain hero's damage).
  - Static Charge: a charge per shot hit; the hit that makes 5 discharges
    as Chain Coil arcs to the 3 nearest others (Copper Wire's extra jump
    and reach too), each half that hit's damage, on the chain budget, with
    Marked Rounds. Arcs add no charges. Charges show as sparks round the
    enemy.
  - Ground fire (Cinder Trail, Scorched Earth): a patch gives an enemy in
    it one burn stack at the burn share of your damage, at most every
    0.5 s; frozen enemies don't catch; it never burns you. 48 patches at
    most (the oldest goes). Cinder Trail drops a 22 px patch every 40 px
    you walk, for 3 s; Scorched Earth leaves a patch of 60% a blast's
    radius for 2 s (Stomp Boots' too). A probe with six chasers following
    you round a circle: Cinder Trail dealt 12 dps at 200 px across and
    5 at 320 px at base damage (a plain hero kites at 21).
  - Afterimage: every 4 s in a fight a still copy of you, for 1 s. A
    regular enemy within 300 px of it moves, paths and aims at it (an
    exploder fuses there and hurts only the real you, if you're in its
    blast); touches still find the real you. Elites and the boss ignore it.
  - Mason's Trowel: every 8th kill (copies don't count, as for kill
    credit) leaves a 64 px wall across the line to you, for 8 s, 4 at
    most. Enemy shots that cross it break; nothing else does, and enemies'
    line-of-fire checks don't see it.
  - Second Hand: the wave clock runs at 75% while you aren't moving.
  - Snooze: once a block (up to the next Sieve), the first overrun is out
    of time all the same (no Oath, no heal, no clean clear; the Medic
    stops), but the joining wave waits 10 s. The clock line says
    "SNOOZE 10" counting down (second reviewer: adding 10 s to the clock
    would have stretched every in-time reward).
  - The pair report measures Blight against each enemy's own max HP (its
    crowd's 1,000,000 HP made 3% a runaway): 31.9 / 21.5 against plain
    31.4 / 21.1. Static Charge 40.7 / 23.4 (Chain Coil 46.4 / 29.6). The
    rest need movement, blasts, shooters or a clock the harness doesn't
    have.
- **The ball and Sieve items of batch 2 as built (D4b-ii):**
  - Numbers are in `item_tuning.gd`. One copy each, all "balls" cards.
    The economy set the numbers: an elite drops 3 + 2×wave balls in about
    4 piles, about 2 elites a wave; the clean-clear bonus is paid, never
    picked up; block 1 earns about 270 balls and a Sieve returns about
    ×2.8 on average. So several first cards did next to nothing (20 balls
    an HP healed 4 HP in five waves; 50 balls per 1% armour gave 2–6%).
  - Not offered after the last Sieve (no piles or board left): all but
    Ball Armour and Sieve Echo, which still work at the boss.
  - Split Peg: the boards are built of rails and have almost no pegs, so
    the item adds five green pegs of its own, in the open band under the
    moving gate's track and above the first roofs (y 220–260), evenly
    across, each slid to the nearest spot clear of rails, lanes, movers,
    pads and portals (all 102 boards get five). A ball touching one for
    the first time splits in two (the twin is born split: no loops), up
    to +20% of the throw a pour; then the pegs go grey. Aiming the pour at
    a green peg is the skill. In tests/payouts.tscn (612 pours of 300, the
    average bot, which aims at gates, not pegs) it split 15% of the throw
    and the mean pour went from ×3.15 to ×3.47 (+10%); with three pegs it
    split 10% (+6%), since most pours missed them.
  - Tight Gate: the best × gate on show (moving and Oath gates count, a
    "?" doesn't; a tie goes to the highest) is half as wide, with pinch
    marks, and worth half as much again, rounded up (×2 → ×3, ×3 → ×5,
    ×4 → ×6, ×5 → ×8). Measured on the same pours: doubling took the
    mean from ×3.15 to ×4.33 (+37%, jackpots 0.8% → 4.1%); +1 gave +8%
    (the bot's aim makes the narrow gate cost less than an even flow
    would); ×1.5 gives +16%, beside Lucky Gates' +14%.
  - Ball Armour counts `banked`, the balls kept back from the shop
    (second reviewer: the whole bank fills with pickups every block, so it
    would have reached −25% whatever you spent). Nothing in block 1. It
    multiplies into damage taken above the 0.35 floor.
  - Ball Rush: each pile picked up (yours and the Fetch Drone's) is a
    +5% fire-rate stack, all lasting 12 s from the last pile, up to +40%.
    It sums with Last Gasp, then stops at the same ceiling. Tuned in an
    autoplay run that owned it from the start (`--items=ball_rush`): at
    +4% for 8 s it averaged +7% over fight time, at +5% for 12 s +12–13%
    (the agreed target was 12–15%; a plain staple is +20% always).
  - Ripe Balls: a pile grows 10% every 2 s after it lands, up to +30%,
    paid when you (or the Fetch Drone, which hands piles to you) pick it
    up, with the fraction carried; the wave-end sweep pays plain. Deep
    Pockets counts only the plain part. Ripe piles swell and glow orange.
  - Ball Mines: a landed pile on the ground (not one a drone carries) goes
    off when any enemy's body comes within 8 px: the balls are lost and
    it blasts for 2× your damage with the live bonus, as your own blast
    (it hurts you; Kinetic Ward and Spotless read it; the blast budget
    holds).
  - Pick-Me-Up heals 1 HP for every 4 balls a pickup pays, Ripe's growth
    included and Deep Pockets' not (second reviewer), through the one heal
    function.
  - Fool's Gold: +50% on elite drops (summed with Hoarder) and on the
    clean-clear bonus; enemies move 15% faster through the frenzy's
    multiplier.
  - Sieve Echo: each Sieve sets the run's echo (+1% for every whole 10%
    the throw grew, 0 to +30%, 0 after a losing one) and rebuilds the
    stats, so it is "+X%" damage like a staple's (second reviewer) and
    companions, shards and Stomp Boots read it. Set whether owned or not,
    so buying it pays for the last Sieve at once.
  - Bruise Jar: a hit that lands (not blocked, missed or a hazard's burn;
    your own blasts count) jars the wave number in balls, for 10 hits a
    block, shown as "+N JAR". The jar empties into the bank as the next
    board opens (so the DROP count shows it, and a jar alone opens a
    board), then a new block starts. After the last Sieve (the boss wave)
    hits jar nothing: no board is left to empty it (second reviewer).
- **The pacts as built (D4b-iii, agreed with the second reviewer):**
  - A new stage, "pact" (red cards), one copy each, weight 5. A pact is
    free and doesn't raise the next price, like the shop's own items: a
    pact pays late and curses a block, so at a price it would lose to a
    plain card (Twin Barrel gives +1 shot now). The card reads "FREE —
    TAKE IT", and a shop with a pact on show opens even when nothing
    else is affordable.
  - One a shop: once a pact is drawn no other is (refills and rerolls
    included), and once one is taken none is offered until the next shop
    (`run.pact_shop`, reset as a shop opens). Never after the last Sieve,
    where no Sieve would come to keep it. So a run sees at most two (three
    in the mega run), and they never overlap: each is kept at the next
    Sieve, before the next shop.
  - The curse starts when the pact is taken; the reward comes as the next
    Sieve's board opens (beside Bruise Jar), with a floater, even when
    that board is skipped. Dying in the cursed block forfeits it.
  - **Ember Pact:** elites spawned while it is owed are enraged: ×1.5 HP,
    ×1.2 speed, ×1.3 damage (contact, shots and blasts), the usual balls,
    an ember glow and a red ring. Kept: +1 shot per volley, no damage
    cost (the strongest reward in the game, so the curse is what gets
    tuned, never the reward).
  - **Blood Oath:** −50% max HP while owed, then +50% for good (both "+X%"
    like the items'), and the max HP gained is healed. Planned at −30%,
    but that block cost the bot almost nothing, so the curse deepened
    (not the reward), as agreed.
  - **Debt Pact:** +300 balls at once, banked so the next Sieve doesn't
    throw them (no farm: one copy, a fixed amount, never thrown). That
    Sieve keeps half its gain (the half taken rounds against you; a
    losing pour is unchanged); the board says "DEBT: GAIN HALVED" and the
    result shows "DEBT PACT −N". Against a ×3.1 mean Sieve on a 650-ball
    throw, the half costs about 500–700 balls: power now for less later.
  - The average bot never takes a pact. The probes take one at shop 1
    (`--take=id@1`, block 2 cursed) on paired seeds (`--seed=N`, which
    seeds every arena and board and the biome order). 60 seeds each:

    | Taken at shop 1 | Wins | Died in block 2 | Block-2 damage |
    |---|---|---|---|
    | Nothing | 8 | 5 | 48 |
    | Ember Pact | 19 | 15 | 77 |
    | Blood Oath (−50%) | 14 | 18 | 42 (of less HP) |
    | Debt Pact | 12 | 4 | 51 |

    Ember Pact and Blood Oath are real gambles: about a quarter of runs
    fall in the cursed block (plain: one in twelve), for far more wins.
    Debt Pact costs about 230 balls over the run (Sieve 2 gained 797 on
    average against plain's 1,261) for an easier next block: a timing
    trade, the safe pact. Twin Barrel bought at shop 1 (20 seeds): 6 wins,
    none fell in block 2.

## 7. What players have found (log)

Combinations noticed in testing or play go here as they turn up. This is a
record, not a requirement. Known from the rules so far:

- Lob Shell + Orbit Ring: shells drop at your side.
- Lob Shell + Phase Rounds: nothing (both already clear walls).
- Ember Rounds + Frost Rounds: the chill puts the fire out.
- Recoil Spring + Needle Feed: the cost never applies.
- Colossal + Fast as the Wind: the bonus falls to nothing.
- From the first full pair report (contact unless noted):
  - Lob Shell + Orbit Ring, Seeker Eye or Boomerang Fins: shells land among
    the crowd at your feet, for about 4× the damage and a lot of
    self-damage.
  - Blast Caps alone, fought in contact, costs about half your health in
    20 s; kited, it doesn't.
  - Cannon Bore + Thornhide: thorns use your shot damage, so big shots
    make big thorns (about 2.6×).
  - Side Cannons + Blast Caps, and Blast Caps + Drill Tip: more hits, more
    blasts (about 2.5×, also 2.2× kited).
- After the taxes came off (contact unless noted):
  - The two Lob Shell runaways stay (156 and 159 dps); nothing new.
  - Seeker Eye alone, kited, deals about 18–21 dps against a plain 22–26.
    It is the one item besides Orbit Ring that makes a kiting player worse
    on its own. A faster turn (3, 6 and 10 rad/s) changed nothing, so the
    cause is not the turn rate. Until it is found, the gate's bot does not
    buy it on its own (like Orbit Ring), so it does not drag the gate.
    Phase E: taken at shop 1 on 16 paired ring 1 runs it changed nothing
    (6 wins and 12 reaching the boss, the same as without), so the bot buys
    it again.
- End of D2b (79 items, the first report on one fixed map, 3,974 trials):
  - no script errors, no load (32 shots at most, no dropped blasts);
  - 61 suicides and the same two Lob Shell runaways; the new items show
    up only beside Blast Caps;
  - plain is 31.4 dps in contact and 21.1 kited. Crowd Surfer gives about
    +24% both ways against the 8-enemy crowd. Hot Barrel gives +18% in
    contact but +5% kited, since the kiter keeps losing its target and the
    barrel cools. Its heat never lifts the fire rate past the ceiling
    (12 a second);
  - the Doubling Gate reads as plain here. The first report never stepped
    the gate at all (second reviewer); the harness now steps it, and
    counts a copy's damage from the hp it was made with. It still reads
    plain, because the stander never shows the gate and the kiter's gate
    points along its circle, away from the crowd. Walking into the crowd
    (the reviewer's run), it gave +13% (8 of 8 enemies copied), and +31%
    beside Crowd Surfer;
  - Red Line and Ball Feed need a clock and balls the harness doesn't
    have. These are judged by the playtest checks and the owner's play;
  - Borrowed Time can't be farmed: a copy buys no time, the clock never
    goes past its start, and the overrun elite comes with it. Overrunning
    on purpose for that elite's balls doesn't pay either: it gives up one
    wave's heal and clean-clear bonus (up to 10 + 8 × wave balls) for one
    elite's drop (3 + 2 × wave), so 58–90 balls against 15–23 in waves
    6–10 (second reviewer).

## 8. The outside list (revision 5)

The owner passed on a 300-item list made by another tool, with the
direction quoted in section 1. Here is what happened to it.

**Taken, under our names (51),** each agreed by Claude and Fable. Each runs
on something the game already has:

| Their item | Ours | What it uses |
|---|---|---|
| Hollow Point | Hollow Point | crit damage |
| Expanded Chamber | Big Shot | shot size (bigger shots also catch on cover) |
| Giant Slayer | Big Game | elites and the boss |
| Glass Heart | Glass Jaw | max HP |
| Loaded Dice | Loaded Dice | crits |
| Unstable Magazine | Shaky Hands | spread and aim jitter |
| Blind Rage | Tunnel Vision | auto-aim reach |
| Opening Statement | Opening Shot | the hit |
| Adaptive Calibration, Mark of Ruin | Stare Down | auto-aim holding one target |
| Predator's Eye | Straggler | the crowd |
| Perfectionist | Spotless | being hit (and your own blasts) |
| Distance Charge | Long Shot | how far a shot flew (orbits count) |
| Bubble Rounds, Growing Bullet | Swell Shot | shot size |
| Wormhole Rounds | Skipping Stone | flight and cover |
| Superconductor | Copper Wire | arcs |
| Deep Freeze | Deep Freeze | freezes |
| Proximity Fuse | Near Miss | blasts |
| Gravity Well, Singularity, Gravity Mine | Undertow | crowds |
| Wildfire, Contagion | Wildfire | burns |
| Null Substance | Cork | ranged enemies |
| Unstable Reactor | Grab Bag | the four on-hit payloads (each shot carries its own) |
| Hardened Shell | Dig In | standing still |
| Kinetic Absorber | Padded Coat | enemy shots |
| Phase Cloak | Thick Skin | your safe time after a hit |
| Evasion Module | Close Shave | hits |
| Medic's Badge | Poultice | every heal |
| Turbo Boots, Marathon Core | Long Stride | moving |
| Escape Velocity | Skittish | being hit |
| Coward's Compass, turned round | Headlong | running at the crowd (the original paid for kiting) |
| Seismic Boots | Stomp Boots | walking |
| Fortification Kit | Back to the Wall | cover |
| Overheal Tank | Brimful | heals and the ward |
| Hourglass | Startle | being hit |
| Deflection Matrix | Return to Sender | enemy shots |
| Plasma Trail, Fire Puddle | Cinder Trail | burns on the ground |
| Scorched Earth | Scorched Earth | blasts and burns |
| Pocket Magnet, Orb Vacuum, Long Reach | Scoop | ground balls |
| Lucky Pocket, Salvager, Orb Refinery | Deep Pockets | ground balls |
| Feather Orb | Feather Balls | Sieve physics |
| Orb Battery, Collector's Momentum | Ball Rush | picking up balls mid-wave |
| Patient Collector | Ripe Balls | balls on the ground |
| Orb Insurance, Final Sweep | Lost and Found | the "leave behind" choice |
| Volatile Orb | Ball Mines | balls on the ground |
| Vital Exchange | Pick-Me-Up | picking up balls |
| Greed Core, Cursed Magnet | Fool's Gold | balls and enemy speed |
| Repulsion Peg | Bumpers | Sieve pegs |
| Lucky Bounce | Ping Pegs | Sieve pegs |
| Narrow Gate | Tight Gate | Sieve gates |
| Discount Card | Haggler | the shop |
| Extra Shelf | Extra Shelf | the shop |
| Reroll Token | Second Look | the shop's reroll |

**Already here (about 90).** Most of their offensive, projectile, status
and defensive items are ones we have under other names. Some examples:

- Tungsten Core is Whetstone; Precision Lens is Keen Edge.
- Momentum Drive and Siege Mount are Momentum Coil and Anchor.
- Ghost Ammunition is Phase Rounds; Return Spring is Boomerang Fins.
- Ember, Cryogenic and Venom Capsules are Ember Rounds, Frost Rounds and
  Rot Rounds.
- Spiked Armor is Thornhide; Reactive Shield is Kinetic Ward; Second Heart
  is Second Wind.
- Rubber and Lead Coating are Rubber Balls and Heavy Balls; Magnetic Peg
  is Magnet Gates.
- Debt Collector is Debt Pact; Investment Account is Ball Bank.
- Frostbite and Brittle Armor are the existing rules (four chills freeze;
  frozen enemies take double from blasts).

**Cut (about 155),** because they need something the game doesn't have:

- **A dash or an ability button.** The game is one thumb: move, and the
  hero fires on their own. That rules out all 15 active items, the dash
  items, ability cooldowns, Board Shuffle and Precision Release.
- **Things the arena doesn't have:**
  - cover you can destroy;
  - health pickups;
  - enemy armor and damage types;
  - knockback on the hero, or acceleration;
  - a luck stat;
  - item rarity;
  - selling or trading items;
  - new weapon kinds (beams, shockwave rings).
- **Too familiar.** The owner warned it would be suspicious if everything
  came from another game, so these are left out:
  - lifesteal (Vampire Fang);
  - damage from missing HP (Berserker's Mark, Adrenal Gland);
  - shots that cost HP (Blood Engine);
  - death explosions (Combustion, Volatile Chemicals);
  - kill-streak frenzies (Endless Hunger; our old Frenzy was removed for
    the same reason).
- **Randomness for its own sake** (Chaos Heart, Chaos Crystal, Fortune
  Cookie, Chaos Board, Quantum Misfire). Mixed Rounds keeps one random
  item, on the payloads we already have.
- **Opposites built on purpose** (Wide Gate next to Narrow Gate, Streak
  Bonus next to Sequential Bonus). The owner asked us not to build items
  around their opposite.
- **Agreed cuts after review:**
  - Barbed Rounds: a fourth new status, when batch 2 already brings three.
  - Overheat: the same idea as Hot Barrel.

**The D4 review (Claude and the second reviewer, before building batch
2).** 13 catalog items were cut, against what is built now:

- **Built since, so doubled:**
  - Pinball Arena: the Plinko Pal is the same ball in the same arena.
  - Alarm Bell: Red Line has the same trigger and payoff, and the item
    leaned toward paying for a missed clock.
- **Does nothing here:**
  - Wraparound: shots reach 640 px and the arena is 2400×3360, so a
    wrapped shot came back off screen.
  - Lost and Found: the wave-end sweep already banks every ball on the
    ground at full value.
- **One idea, two items:**
  - Ping Pegs (Split Peg kept).
  - Accelerant (Long Shot kept).
  - Bumpers (Rubber Balls kept): random kicks change nothing on average.
  - Sticky Charge: a delayed Blast Caps that went off next to you.
  - Hex Rounds: Cork's job as an invisible −25%.
- **Pays for missing the clock:** Overtime Pay. The clock is the owner's
  own difficulty ask.
- **Too janky:**
  - Ghost Walk: you stop inside crates, shots spawn in cover, and enemies
    can't follow.
  - Snake Shot (cut after the first pair report): a weave can only pull an
    auto-aimed shot off its target. Kiting damage fell 34% at a 16 px
    weave and still 24% at 10 px, with nothing gained in contact.
  - Wall Crawler: shots sliding along cover look like a glitch.
  - Skipping Stone: a weaker Phase Rounds that also skips enemies.
- **Reworked:** Return to Sender is now thorns for shots (you still take
  the hit), since 15% avoided plus a counter-shot was a better Close
  Shave. Sieve Echo, Bruise Jar and Mason's Trowel got their reworked
  cards.
- **Rules settled for batch 2:**
  - Pacts are not offered after the last Sieve; Debt Pact is one copy.
  - A blocked or missed hit is not a hit (Spotless, Skittish, Startle,
    Last Gasp, Bruise Jar). Pocket Shield, Brimful and Kinetic Ward share
    one block counter.
  - The Fetch Drone picks up as you (rule 8); the wave-end sweep does not.
  - Clean Barrel's volleys refill only when a wave starts after a break,
    not when one joins by an overrun.

**Companions (revision 6).** At first we cut the summons as a squad system
the game didn't have. The owner then asked for companions, so they are now
a family with shared rules (section 2, rule 8):

- Attack Drone became the Gun Drone, Collection Drone the Fetch Drone,
  Healing Drone the Medic, and Shield Drone and Protective Halo the Guard
  Pup. Overclock Signal and Commander Chip merged into Overclock.
- The owner added the Ghost and the Courier Drone.
- **Cut:**
  - Bomber and Tesla Drone: a Gun Drone with Blast Caps or Chain Coil does
    it.
  - Repair Bot, Repair Network and Symbiotic Link: companions can't be
    hurt.
  - Extended Battery and Remote Detonator: companions don't expire.
  - Swarm Controller: copies already add bodies.
  - Decoy: Afterimage covers it.
  - Mini Turret, Spider Bot, Swarm Nest, Parasite Egg and Scout Drone:
    bodies with no new job.

**Their method matches ours.** They made the items first and found the
combinations afterwards:

- their "event hooks" are our shared rules (section 2);
- their safeguards are our guardrails (section 3). Two we lacked are now
  added: a max HP floor and caps on new money.

Their named combos are mostly built on cut items, so they stay unwritten.
The pair report will find ours.

**Their hero notes fit as they stand.** Every hero can take any item, and
each hero's own trait leans somewhere without forcing it:

- Ember's bursts lean toward the blast items.
- Fern's elite heal leans toward Poultice and Big Game.
- Volt's pierce leans toward Long Shot.
- Jinx's gate luck leans toward Loaded Dice and Tight Gate.

