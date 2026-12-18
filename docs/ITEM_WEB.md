# The item web

How the items affect one another, worked out on purpose (owner, during D1:
"You need to be deliberate in your thinking of items and how they effect
one another, bad or good. Be creative"). This file is for us. The game never
shows any of it: players find it out (docs/PLAYTEST2_PLAN.md, section 4g).

## 1. The bar

The owner, in their own words:

- "By themselves those ones are great! But if you got both and weren't
  thinking then. Ahh poo for you."
- "I don't want to copy other games. I want them to be unique to this game,
  with unique effects most if not all games haven't done." / "Of course
  there can be overlap but it would be suspicious if everything was from
  another game."

Fable's tests for every item that has a cost (staples and ball items are
exempt):

1. **Great alone.** A clear gain, stated as one number (damage per second,
   or effective health) against the hero with no items.
2. **A good partner** that makes it better than the two apart.
3. **A bad partner** that a player would also want. "Bad" means at least
   one item gives under a quarter of its solo gain, or the pair causes
   self-damage that neither causes alone. It must be visible within a
   wave, and the cause can be read off the two cards.
4. **Proved by a check.** A headless test reports damage per second and
   self-damage for A alone, B alone, and A with B.
5. **Every cost is on the card.** That includes per-shot damage splits and
   fire-rate losses (Twin Barrel, Fan Choke, Chain Coil, Kinetic Ward,
   Static Field).

Partners may be shared. The rules in section 4c of the plan already make
most of them, for example any blast item with any fast feed.

## 2. Where "unique" comes from

Fire, ice, bounce, pierce and homing are the genre's basic verbs, the way
"fire rate" is. The owner accepts those as plain upgrades. What no other
game has is the rest of this one:

- **The Sieve.** Balls, × and − gates, moving gates, the pour.
- **The wave clock.** Overruns stack the next wave on you; a block's last
  wave turns into a frenzy.
- **Balls** as the shop's money.
- **Cover boxes** in the arena.
- **Auto-aim and auto-fire.** The player only moves.

So every new item ties one of those systems to combat. The basic verbs
stay, but each one gets a twist through the rules in plan section 4c:

- your own blasts hurt you;
- the flight order Lob > Orbit > Boomerang;
- cold puts out fire;
- hits caused by other hits are damped.

## 3. The axes

Items push a shared quantity up or down, and other items read it. Most
good and bad pairs are one item pushing an axis that another reads.

| Axis | Pushed up by | Pushed down by | Read by |
|---|---|---|---|
| Damage per shot | Cannon Bore, Heavy Slug, Short Fuse, Whetstone, Recoil Spring | Needle Feed, Twin Barrel, Fan Choke, Drill Tip | Recoil Spring (fire rate falls), blast radius, burn per stack, Thornhide |
| Volleys per second | Needle Feed, Hair Trigger | Cannon Bore, Lob Shell, Chain Coil, Kinetic Ward, Static Field, Recoil Spring | burn and chill stacks, how often self-blasts happen |
| Your speed | Sprint Boots, Light Boots, Fast as the Wind | Colossal, Iron Plating, Thornhide, Anchor (while firing) | Fast as the Wind, Momentum Coil, how well you escape the clock |
| Enemy speed | Frost Rounds, Static Field | — | Fast as the Wind, Doubling Gate (slow enemies cross it more) |
| Distance to enemies | Short Fuse, Thornhide, Static Field, Orbit Ring, Colossal | Long Barrel, Lob Shell, Sprint Boots | self-blasts, Doubling Gate, Wild Eye |
| Enemies on the field | overruns, Doubling Gate | fast clears | Crowd Surfer, Gatekeeper's Oath, blast and chain items |
| Hits you take | Colossal and Thornhide (you let them close), self-blasts | Kinetic Ward, Blast Plate, Iron Plating | Bruise Jar (D4) |
| Wave clock left | fast clears | dawdling, overruns | Red Line, Gatekeeper's Oath, Mending Moss |
| Balls held in a fight | saving in the shop | buying | Ball Feed |

## 4. New items (revision 3, for review)

### The owner's three

| Item | Card | Alone | Good with | Bad with |
|---|---|---|---|---|
| **Fast as the Wind** (Body) | +12% speed. Deal more damage the faster you are than the enemy you hit, up to +60%. | about +16% damage and +12% speed | Sprint and Light Boots, Frost Rounds, Static Field (slower enemies) | **Colossal**, Anchor, Iron Plating: the bonus drops to 0 |
| **Colossal** (Body) | +60% max HP and heal it. −25% speed (each copy). | 1.6× effective health | Thornhide, Iron Plating, Bruise Jar, Coal Heart | **Fast as the Wind**; Gatekeeper's Oath (slow clears) |
| **Recoil Spring** (Feed, one copy only: a second would be worse than the first) | +40% damage. Lose 1% fire rate per 2% damage above your start, down to −60%. | 1.12× damage per second | **Needle Feed** (damage below your start, so it costs nothing: 1.75×), Hair Trigger | **Cannon Bore**: damage per second falls to about 0.7×; Whetstone is wasted |

Fast as the Wind's rule:

- The bonus is 1% for every 2 points by which your speed exceeds the
  enemy's speed plus 100.
- Your speed includes Anchor's slow while firing. The enemy's speed is its
  stat times its chill and Static Field, never its current velocity, so a
  standing shooter does not count as zero.
- It applies in `shots.hit()` only.

### Unique to this game: first cut (D2)

| Item | Card | Alone | Good with | Bad with (the "ahh poo" pair) |
|---|---|---|---|---|
| **Doubling Gate** (Pattern) | A ×2 gate floats ahead of you as you move. Everything that passes through it doubles: your shots, enemy shots, and enemies. | about a third more shots while you advance; nothing while backing off | Crowd Surfer and Blast Caps (more to hit); Long Barrel (kill them before they reach the gate) | **Static Field**, Thornhide, Colossal: enemies held near you cross the gate and double beside you. Lob Shell is wasted: shells fly over the gate. |
| **Crowd Surfer** (Feed) | +3% damage for every enemy on the field, up to +60%. | about +20–30% in a full wave; nothing against the lone boss | Doubling Gate, Blast Caps, Chain Coil, Splinter | the boss (no item fixes it); a fast-clear build leaves it at about +5% |
| **Gatekeeper's Oath** (Balls) | Clear a wave in time: the next Sieve gets a ×2 gate (at most 2). Run out of time: lose one, or gain a −30 gate. | +1–2 × gates a block for a fast hero | Needle Feed, Fan Choke, Fast as the Wind | **Red Line** (it pays you to let the clock drain); Colossal, Anchor |
| **Wild Eye** (Flight) | +40% damage. Auto-aim picks a random enemy within aim reach (440) instead of the nearest. | 1.4× damage per hit, sometimes on the wrong target | Seeker Eye, Long Barrel, Orbit Ring and Rear Guard (they guard you while you shoot elsewhere) | **Short Fuse**: its range (352) falls short of the aim reach, so far targets are out of range and the shots fade |
| **Red Line** (Feed) | Damage rises as the wave clock drains: nothing while it is over half full, up to +60% in its last fifth. | about +20% on a typical wave | Crowd Surfer (dawdling grows the crowd), Colossal and Iron Plating (survive the dawdle) | **Gatekeeper's Oath** and **Mending Moss**: both pay only for clearing in time |
| **Ball Feed** (Feed) | Each volley spends 1 ball: +50% damage. With no balls, no bonus. | 1.5× damage while you hold balls | Cannon Bore (few volleys, big shots), Twin Barrel and Fan Choke (more shots per volley, same cost) | **Needle Feed**: 2.5× the volleys burns your shop money 2.5× faster; every greed item |

Rules:

- **"In time"** means before the clock ends. On a block's last wave it
  means before the frenzy starts. A wave that overran is never in time,
  and neither is a wave stacked by an overrun.
- **Gatekeeper's gates** are placed by the Sieve generator's lane rules,
  at most two a Sieve, and the payouts harness checks them. An overrun
  removes a stored ×2 gate first; only with none stored does it add a −30
  gate (the owner's top subtract size).
- **Wild Eye's reach** is the fixed aim distance (440 px), never the shot
  range.

**The Doubling Gate:**

- The gate is a bar 44 px wide that floats 80 px ahead of the hero in the
  direction they move. It eases into place and fades out while the hero
  stands still. It uses the Sieve's gate art.
- Advancing on enemies doubles your shots and the enemies you run into.
  Backing away gives nothing, which works against the kiting the owner
  disliked.
- Each shot or enemy doubles at most once. Elites and the boss never
  double, and copies obey SHOT_CAP and the arena's enemy cap.
- Copies carry a "doubled" mark, separate from shard generation, so they
  still split and blast like any shot.
- Doubled enemies drop nothing and give no kill credit (no ball farm; the
  gate revisits this).
- Each doubling is loud: a "×2" pop and a gate flash, so the player links
  the extra enemy to the gate.
- Lob shells fly over it. Orbit shots (46–74 px) never reach it.

### Unique to this game: second cut (D4, reworked first)

- **Sieve Echo:** next block's damage follows the last Sieve. As first
  written, some of hundreds of balls touch nearly every gate, so the board
  decides, not the pour, and boards carry more − gates than × gates. It
  needs a rule based on the share of balls through each gate.
- **Bruise Jar:** every hit you take drops balls into the next Sieve. One
  ball per hit is noise against throws of 270–1,400, so the amount must
  scale with the wave or the throw.
- **Mason's Trowel:** kills raise cover. As written, your own boxes eat
  your shots, and "crumble at wave end" never comes during an overrun
  stack. Try low walls that block only enemy shots.

### Staples (plain, Fable's sizing)

Staples are additive on the base stat and stack to 3. One shop card is
always a staple, and a bought staple refills with a different one.

| Staple | Gain |
|---|---|
| Hair Trigger | +10% fire rate |
| Whetstone | +10% damage |
| Light Boots | +10% speed |
| Heart Jar | +20 max HP, heal 20 |
| Mending Moss | heal 12% of max HP when you clear a wave before its clock ends |
| Keen Edge | +6% crit chance |

Mending Moss heals on clears, not per second, so it never pays for kiting.
The costly versions are bigger: Heavy Slug is +35% damage with slower
shots, and Sprint Boots is +25% speed for −10% max HP.

## 5. Fixes to the first-draft items (the great-alone test)

| Item | Was | Now | Alone |
|---|---|---|---|
| Needle Feed | rate ×2.5, damage ×0.4 (1.0×) | rate ×2.5, damage ×0.5, small shots | 1.25×, plus 2.5× the burn and chill stacks |
| Cannon Bore | damage ×2.6, rate ×0.45 (1.17×) | damage ×2.8, rate ×0.45, big shots | 1.26×, and big shots rarely miss |
| Coal Heart | heal near burning enemies (needs a burn source) | +25 max HP; 15% of hits set a burn; heal 1.5 HP/s near burning enemies; −8% fire rate | it lights its own fires |
| Blast Plate | immune to your own blasts (worthless alone) | take half damage from exploders and none from your own blasts; −10% max HP | exploders are common from ring 1 |

## 6. The "ahh poo" pairs

Two items a player would want, worse together than either alone, with the
cause readable from the two cards:

| Pair | What happens | Read from |
|---|---|---|
| Colossal + Fast as the Wind | the speed bonus drops to 0 | "−25% speed" + "faster than the enemy" |
| Recoil Spring + Cannon Bore | damage per second ≈ 0.7× | "lose fire rate per damage" + "damage ×2.8" |
| Lob Shell + Orbit Ring | shells drop at your side and burn you | "your blasts hurt you" + "shots circle you" |
| Needle Feed + Blast Caps | a storm of point-blank blasts when enemies close in | "fire rate ×2.5" + "your blasts hurt you" |
| Doubling Gate + Static Field | slowed enemies cross the gate and double next to you | "everything that passes doubles" + "enemies near you slow" |
| Red Line + Gatekeeper's Oath | one pays you to let the clock drain, the other punishes it | "as the clock drains" + "run out of time" |
| Ball Feed + Needle Feed | your shop money burns 2.5× faster | "each volley spends a ball" + "fire rate ×2.5" |
| Wild Eye + Short Fuse | random targets out of range, shots fade | "random enemy in reach" + "range −45%" |
| Momentum Coil + Anchor | a straight loss | "−25% standing" + "−30% speed while firing" |
| Ember Rounds + Frost Rounds | cold puts out every burn on a direct hit | the tints: the orange never stays |
| Kinetic Ward + Blast Caps | your own blasts use up the ward | "your own blasts count as hits" |

Mild cases (wasted, not harmful): Phase Rounds + Lob Shell, Doubling Gate +
Lob Shell, Whetstone + Recoil Spring, Crowd Surfer + Gatekeeper's Oath (a
late wave already holds 20 or more enemies without an overrun). These are
not anyone's bad partner.

## 7. Stats are recomputed, never applied in order

Fable's must-fix: buying the same items in a different order must give the
same hero. `run.recompute()` rebuilds every stat from the item counts:

1. The base (hero, level, gear, Town).
2. Flat adds (Heart Jar's +20 HP, +1 shot, +2 pierce).
3. "+X%" items, summed together and applied once (staples, Colossal's
   +60% HP, Sprint Boots' −10% HP, the speed costs).
4. "×N" multipliers (Needle Feed, Cannon Bore, the per-shot damage
   splits).
5. Live effects, read at the moment they happen: Recoil Spring's fire
   rate, Fast as the Wind, Crowd Surfer, Red Line, Ball Feed, Anchor and
   Momentum.

Recoil Spring's "start" is the damage after gear-set grants.

The shop shows a stats line with damage, fire rate, speed and HP, plus the
change the focused card would make.

## 8. Checking it

- `tests/pairs.gd` (D2):
  - for each pair in section 6 and each good partner in section 4, run 20
    seconds against a fixed crowd, twice: once standing in contact and
    once kiting, judging the pair by the worse of the two;
  - report damage per second, self-damage and hits taken for A, B, and
    A + B;
  - fail if a listed bad pair meets neither part of the bad rule (section
    1, test 3), or a good pair is not better than both singles.
- The gate's careless bot buys at random and meets these pairs; the
  average bot skips the bad pairs in section 6.
