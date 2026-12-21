# F4: new threats

The design for phase F4 (docs/PHASE_F_PLAN.md). The owner approved the
list; this file says how each thing works. The art is Astra's
(docs/THREATS_ART.md). Every number is a first guess: F4 ends with a
rough tune, F5 with the final one.

**Three rules for everything here:**
- **It warns before it hurts**, and its picture shows its real reach.
- **It has a counter a player can find**, and reading it well pays.
- **It is not more health.** No threat raises enemy HP across the board.
  The shot cap and the blast budget stay the only hard caps on power.

## 1. What each ring adds

Earlier twists stay in later rings.

| Ring | New |
|---|---|
| 1 | Nothing new in the fights. Treasure balls on the Sieve, in every ring. |
| 2 | Elites can carry a power (section 2) |
| 3 | Splitter, Magnet, Mimic and Ball Thief (section 3); powers a little more often |
| 4 | Cursed gates on the Sieve (section 4) |
| 5 | Elites can carry two powers |
| 6+ | The Long Night (section 5): three powers, corrupted waves, a fourth boss phase, richer rewards |

The player hears about it three times: a line on the ring's map card, a
line on the screen that opens the ring, and a one-line tip the first
time each threat shows up in a career (saved, so once ever).

`run.threat_ring` is the ring these rules read. It is the run's ring,
unless `--threats=N` sets it, so a test can play ring 5's numbers with
no twists and measure what the twists do.

## 2. Elite powers

The six approved modifiers. The game calls them "powers": the elite has
swallowed a sun shard.

| Power | Family | What it does | How you beat it |
|---|---|---|---|
| **Armoured** | shell | 5 plates. Each hit breaks one plate and does nothing else. Burns and Blight go through. | Many small hits. Plates are counted by hits, never by damage. |
| **Regenerating** | shell | Heals 6% of its HP a second once 2.5 s pass without harm (a burn counts as harm). | Finish it. Don't spread fire. |
| **Volatile** | ground | Leaves a charge where it falls: 1.0 s, then a blast (76 px, 14 damage). | Wait a second before you grab its balls. |
| **Molten** | ground | Leaves burning ground as it walks: a patch every 34 px, 0.45 s to heat up, 2.8 s of fire (18 px, 9 a second). | Don't cross its path. |
| **Vampiric** | hunger | Heals 15% of its HP when it lands a hit on you: a touch or a shot. | Don't get hit. A block or a miss gives it nothing. |
| **Hasted** | hunger | Every 4.2 s it flashes for 0.35 s, then runs at 1.7× for 1.3 s. | Step aside at the flash. |

- **One per family.** A combination takes at most one from each family,
  so the worst pairs can't happen: no healing behind plates, no bomb in
  its own fire, no sprinting vampire.
- **Kinds that don't fit a power:**
  - Detonant: no Volatile (it already explodes), Vampiric (its hit kills
    it) or Hasted (no time left to run).
  - Forgemaster: no Armoured (its shield already cycles).
  - Splitter: no Volatile (its pieces would come out inside the blast).
    Its pieces carry no powers.
  - Mimic and Ball Thief: never any.
- **How often** (from wave 2 on, each elite rolls):

| Ring | Carries a power | Of those: one / two / three |
|---|---|---|
| 2 | 25% | all one |
| 3 | 30% | all one |
| 4 | 35% | all one |
| 5 | 45% | 60 / 40 / 0 |
| 6+ | 55% | 40 / 35 / 25 |

- **It pays:** +50% balls for each power it carries.
- **Tells:** an icon for each power above its health bar, and a look on
  the body (plates, dripping fire, a red thread when it feeds, green
  marks while it heals, a flash and after-images when it sprints).
- **Volatile and Molten hurt only you.** The Volatile blast is a hit: it
  can be blocked, missed and halved by the item that halves exploders.
  Burning ground is a hazard, like the boss's: no block, no i-frames, one
  patch at a time however many overlap.

## 3. The four new enemies (ring 3 on)

**Splitter** (elite, takes an elite's place). A slow slime. When it falls
it breaks into two halves thrown to either side, and each half into two
bits: 1, 2, 4. The bits hold the balls, 1.25× an elite's pay in all.
- HP 46, then 17 and 6 a piece: about one and a half elites together.
- If the arena is full, a piece that can't come out drops its balls.
- Counter: pierce, chains, blasts; have room before you break it.
- Unlike the sporeling (a peon that drops two mites), it is an elite, it
  splits twice, and its pay is in the pieces.

**Magnet** (elite, takes an elite's place, one at a time). Slow, and
keeps 150 px off. Its field (140 px) is on for 3 s, off for 2 s. While it
is on, your straight shots that pass through bend toward it (4.5 rad/s,
stronger than one Seeker Eye).
- HP 80, weak touch. It soaks the shots meant for the enemies around it.
- Counter: kill it first, shoot past it while the field is off, or use
  shots it can't bend: lobs, orbits, blasts and arcs. A frozen or corked
  Magnet has no field.

**Mimic** (an extra, one at a time). When an elite falls, 6% of the time
one of the balls that fly out is a Mimic. It lies 45–70 px from the heap.
- **Tells:** it blinks now and then, it wiggles, its shadow is too small,
  it never glints or bobs, and the HUD's "On ground" count and arrow
  leave it out. Fetch Drones ignore it, Ball Mines put no mark on it and
  Ripe Balls don't swell it.
- **In disguise nothing aims at it:** not auto-aim, Seeker Eye, arcs,
  lightning, blasts or companions. Only a shot that touches it wakes it.
- **Come within 46 px** and its mouth opens (0.5 s), then it leaps
  (90 px, 15 damage) and hops after you.
- **Shoot it first** (the right stick aims) and it is stunned for 1.4 s,
  takes 1.5× damage meanwhile and pays 1.5×.
- If it is the last enemy left it gives up after 1.5 s, so a wave never
  hangs on it.

**Ball Thief** (an extra, at most one a block, 40% of blocks). Announced
by name, a laugh and an arrow at the screen's edge.
- It runs to the nearest ball pile and stuffs it in its sack. With none
  on the ground it comes for you: a touch does no damage but takes 10% of
  what you have earned since the last Sieve (3 to 40 balls), at most
  twice. It never touches the bank.
- Its sack grows with what it holds, and the number floats above it.
- After 18 s, or as soon as it is the last enemy, it opens an exit about
  300 px off and runs for it. If it gets there, the sack is gone.
- **Kill it** and it drops everything, plus an elite's pay, plus a
  treasure ball in the next Sieve.
- It is faster than most enemies (128 px/s) but slower than any hero, and
  it stops for 0.25 s at each pile.
- A pile with Ball Mines goes off under it. It can't take what a Fetch
  Drone carries.

Both extras add an elite's 3 s to the wave clock when they appear.

## 4. The Sieve

**Treasure ball** (every ring). 30% of Sieves have one, and the Sieve
after a dead Ball Thief always does. It drops last, alone, from where you
aim, so the pour ends on one ball worth steering.
- **Gold** (82%): worth 40 gold. Every × gate it passes multiplies it, up
  to 12×, the Sieve's own cap. The run's gold multipliers apply on top.
- **Shard** (18%): worth 1 Shard, multiplied the same way, at most 3.
- Adds ignore it. A live subtract eats it. Split Peg doesn't split it.
- It is kept on a loss, like any gold. A few runs' worth of small extra
  pay, most often seen as "one more thing to steer".

**Cursed gate** (ring 4 on, 55% of boards, one a board). It takes the
place of a subtract on a level with two or more lanes that hold still.
It is **hungry** first: it eats the first 30 balls (dropped balls, like
any subtract). Then it opens as a **×5** for the rest of the pour (×4 in
the first Sieve, which tops out at ×4).
- A big pour sent straight at it does better than a ×2 lane. A small
  pour, or a careless one, just feeds it.
- Its label shows both: "−30" with "×5" under it.
- Gate Hacker halves the 30. Tight Gate and Lucky Gates don't count it.
- The jackpot cap (12×) holds.

The payouts harness gets the top 1% and the maximum, as agreed.

## 5. The Long Night (ring 6 on)

Ring 5 becomes "The Emberheart" and ring 6 "The Long Night" on the map
(today both are "The Heartward" with a number).

- **Three powers** on an elite (the table in section 2).
- **Corrupted waves.** Half of the blocks have one, never the run's first
  wave, the boss, or the Ball Thief's wave. The banner says CORRUPTED
  WAVE and the floor turns violet.
  - Every elite in it carries at least two powers.
  - Every regular enemy leaves a dark pool where it falls: 0.6 s to form,
    2.6 s of harm (20 px, 8 a second). So where you kill matters.
  - **Clear it before its clock runs out** for a Night Cache: 1 Shard and
    a 3★ piece of gear, kept even if the run is lost.
- **A fourth boss phase, Nightfall,** for the Warden and the Eclipse, at
  20% HP. The spiral stops. Every 3 s a ring of 24 shots appears 230 px
  around you with an opening four shots wide, waits 0.8 s, then closes on
  the spot where you stood. The fans and charges go on.
- **Richer rewards:** a win pays 1 more Shard, and its gear copy is 2★.

## 6. Limits and frame cost

- Hostile ground (molten patches and dark pools): 24 patches in all, the
  oldest goes first. They are crimson and violet, never the orange of
  your own fire.
- One Magnet, one Mimic and one Ball Thief at a time, two Splitters a
  wave. No extras in the boss wave.
- Enemy count stays under the 30 cap. Pieces and extras count.

## 7. Bots

The bots must meet the threats the way people do, or F5 tunes the wrong
game.
- They steer out of hostile ground and Volatile rings, at their own
  reaction time.
- A Mimic fools them half the time (they walk to it as if it were balls).
- They go after a Ball Thief when nothing presses them.
- The Sieve bot sees a cursed gate as its card describes it, and aims
  again for the treasure ball.
- The run log gains the thief's outcome, Mimic bites, caches and
  treasure, and the new causes of death.

## 8. How it is checked

- Rules: every power, kind and gate in the playtest suites, with the item
  meetings above.
- Payouts by board with and without cursed gates, for the three bots.
- Paired seeds at rings 2–6, with the twists on and off (`--threats=1`):
  win rate, clear times, damage by cause, balls and gold. The rough tune
  aims to take a good part of the way from today's 94–97% at the caps to
  F5's 45–65% with these, before any stat moves.
