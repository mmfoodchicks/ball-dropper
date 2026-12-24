# F4: new threats

The design for phase F4 (docs/PHASE_F_PLAN.md). The owner approved the
list. Fable and a second reviewer went through every rule, and what is
below is what all three agreed on (section 9 says what changed and why).
The art is Astra's (docs/THREATS_ART.md). The numbers live in
`src/threats.gd`; if this file and that one differ, the code is right.
Every number is a first guess: F4 ends with a rough tune, F5 with the
final one.

**Three rules for everything here:**
- **It warns before it hurts**, and its picture shows its real reach.
- **It has a counter a player can find**, and reading it well pays.
- **It is not more health.** No threat raises enemy HP across the board.
  The shot cap and the blast budget stay the only hard caps on power.

## 1. What each ring adds

Earlier twists stay in later rings.

| Ring | New |
|---|---|
| 1 | Nothing new in the fights. Treasure balls in the Sieve, in every ring. |
| 2 | Elites can carry a power (section 2) |
| 3 | Splitter, Mimic and Ball Thief (section 3); powers a little more often |
| 4 | Magnet; cursed gates in the Sieve (section 4) |
| 5 | Elites can carry two powers |
| 6+ | The Long Night (section 5): three powers, corrupted waves in the dark, a fourth boss phase, richer rewards |

The player hears about it three times: a line on the ring's map card, a
line on the story screen and on the screen that opens the ring, and a
one-line tip the first time each threat shows up in a career (saved, so
once ever).

`run.threat_ring` is the ring these rules read. It is the run's ring,
unless `--threats=N` sets it, so a test can play ring 5's numbers with
another ring's twists. `--threats=0` means none at all, treasure balls
included.

## 2. Elite powers

The six approved modifiers. The game calls them "powers": the elite has
swallowed a sun shard.

| Power | Family | What it does | How you beat it |
|---|---|---|---|
| **Armoured** | shell | 5 plates. Each hit breaks one plate and does nothing else; a hit worth 30% of its health breaks two. | Many small hits, or a few heavy ones. Burns, Blight and other statuses go through. |
| **Regenerating** | shell | Heals 6% of its health a second once 1.8 s pass without harm (a burn counts as harm). Its bar shows the slice it wins back. | Finish it. Don't spread fire. |
| **Vampiric** | shell | Heals 15% of its health when it lands a hit on you, a touch or a shot, once in 2 s at most. | Don't get hit. A block or a miss gives it nothing. |
| **Volatile** | ground | Leaves a charge where it falls: 1.0 s, then a blast (84 px, 14 damage). | Wait a second before you grab its balls. |
| **Molten** | ground | Leaves burning ground as it walks: a patch every 34 px, 0.45 s to heat up, 7 s of fire (28 px, 10 a second). The first 0.2 s in it are free. | Don't cross its path. |
| **Hasted** | pace | Every 4.2 s it flashes for 0.35 s, then runs for 1.3 s at up to 2.2× its speed. Its shots come faster too. | Step aside at the flash. |

- **One per family.** So a third power is always Hasted on top of a shell
  and a ground power, and the worst pairs can't happen: no healing behind
  plates, no bomb in its own fire.
- **A sprint never passes 140 px a second.** The slowest hero runs at 148,
  so you can always walk away. Only its walk speeds up, never a charge.
- **Kinds that don't fit a power:**
  - Detonant: no Volatile (it already explodes), Vampiric (its hit kills
    it) or Hasted (no time left to run).
  - Forgemaster: no Armoured (its shield already cycles).
  - Splitter: no Volatile (its pieces would come out inside the blast).
    Its pieces carry no powers.
  - Broodmother: no Regenerating, Vampiric or Hasted. Auto-aim takes her
    brood first, so she would heal behind it.
  - Spitter and Oracle: no Volatile, and Magnet: no Volatile, Vampiric or
    Hasted. Pay for nothing: a blast where nobody stands, a sprint that
    never arrives.
  - Mimic and Ball Thief: never any.
- **How often** (from wave 2 on, each elite rolls):

| Ring | Carries a power | Of those: one / two / three |
|---|---|---|
| 2 | 25% | all one |
| 3 | 30% | all one |
| 4 | 35% | all one |
| 5 | 45% | 60 / 40 / 0 |
| 6+ | 55% | 40 / 35 / 25 |

- **At once:** one elite with three powers (15% bigger, with an outline)
  and two Molten ones at most.
- **It pays:** +15% balls for each power it carries.
- **Tells:** an icon for each power above its health bar, and a look on
  the body (plates, dripping fire, a red thread when it feeds, green
  marks while it heals, a flash and after-images when it sprints).
- **Volatile and Molten hurt only you.** The Volatile blast is a hit: it
  can be blocked, missed and halved by the item that halves exploders.
  Burning ground is a hazard, like the boss's: no block, no i-frames, one
  patch at a time however many overlap. Both vanish when the wave is
  cleared.

## 3. The four new enemies

**Splitter** (ring 3 on; takes 14% of the elites' places, two a wave at
most). A slow slime. When it falls it breaks into two halves thrown to
either side, and each half into two bits: 1, 2, 4. The bits hold the
balls, 1.25× an elite's pay in all.
- Health 46, then 17 and 6 a piece: about one and a half elites together.
- If the arena is full, a piece that can't come out drops its balls.
- Counter: pierce, chains, blasts; have room before you break it.
- Unlike the sporeling (a peon that drops two mites), it is an elite, it
  splits twice, and its pay is in the pieces.

**Magnet** (ring 4 on; takes 10% of the elites' places, one at a time).
Slow, health 60, and keeps 150 px off. Its field (140 px) is on for 2 s
and off for 3 s, with half a second's warning. While it is on, your
straight shots that pass through bend toward it, and it takes 1.5× damage
from everything.
- Counter: shoot it while the field is on, or past it while it is off. A
  frozen or corked Magnet has no field. Lobs, orbits, blasts and arcs
  don't bend.
- **On trial:** if the measurements show that all it does is make waves
  longer, it is cut.

**Mimic** (ring 3 on; an extra, one at a time). When an elite falls, 6% of
the time one of the balls that fly out is a Mimic. It lies 45–70 px from
the heap.
- **Tells:** it blinks now and then, it wiggles, its shadow is too small,
  it never glints or bobs, and the HUD's "On ground" count and arrow
  leave it out. Fetch Drones ignore it, Ball Mines put no mark on it and
  Ripe Balls don't swell it.
- **In disguise nothing aims at it**, and shots, blasts and companions
  pass it by. Two things find it out: a shot or shell you aim by hand
  (the right stick), and standing still within 110 px for 0.4 s, which
  opens its eyes for good and lets auto-aim find it.
- **Come within 46 px** and its mouth opens. After 0.6 s it leaps (90 px,
  15 damage); its line locks for the last 0.3 s, so a step aside beats
  it. Then it hops after you.
- **Shoot it first** and it is stunned for 1.4 s, takes 1.5× damage
  meanwhile and pays 1.5×.
- If it is the last enemy left it gives up after 1.5 s, so a wave never
  hangs on it.

**Ball Thief** (ring 3 on; an extra, one a block at most, 40% of blocks).
Announced by name, with a laugh.
- It runs to the nearest ball pile and stuffs it in its sack. With none
  on the ground it comes for you: a touch does no damage but takes 10% of
  what you have earned since the last Sieve (3 to 150 balls), at most
  twice. It never touches the bank.
- Its sack grows with what it holds, and the number floats above it. Off
  screen it has an arrow of its own at the screen's edge: with a ball on
  it once it carries any, blinking when it leaves.
- After 10 s, or as soon as it is the last enemy, it opens an exit about
  300 px off and runs for it. There it stops to wave goodbye for 0.6 s:
  the last chance. Then the sack is gone.
- **Kill it** and it drops everything, plus an elite's pay, plus a
  treasure ball in the next Sieve. What it took from your pockets goes
  straight back there.
- 110 health and always 128 px a second: faster than most enemies, slower
  than any hero, and it stops for 0.25 s at each pile.
- A pile with Ball Mines goes off under it. It can't take what a Fetch
  Drone carries.

Both extras add an elite's 3 s to the wave clock when they appear.

## 4. The Sieve

**Treasure ball** (every ring). 30% of Sieves have one, and the Sieve
after a dead Ball Thief always does, even with nothing else to drop. It
waits a second with the aim line showing, then drops last and alone, so
the pour ends on one ball worth steering.
- It pays 40 gold. Every × gate it passes multiplies that, up to 12×, the
  Sieve's own cap. The run's gold multipliers apply on top.
- One in ten also holds a Shard. Always one: gates don't multiply it.
- Adds ignore it. A live subtract eats it. Split Peg doesn't split it.
- It is kept on a loss, like any gold. If you quit while the Sieve pours,
  it counts as landed, like the rest of the pour.

**Cursed gate** (ring 4 on, 55% of boards, one a board). It takes the
place of a subtract that stands right beside the first × gate from the
top, so the choice is the sure × or the hungry one, and there is always a
way round it (92% of boards have such a spot).
It is **hungry** first: it eats the first 70 balls (dropped balls, like
any subtract). Then it opens as a **×4** for the rest of the pour. In a
run's first, smaller Sieve it eats 50 and opens as a ×3.
- A big pour sent straight at it does better than the sure lane. A small
  pour, or a careless one, just feeds it.
- Its label shows both: "−70" with "×4" under it.
- Gate Hacker halves the toll. Tight Gate and Lucky Gates don't count it.
- The jackpot cap (12×) holds.
- **The bar it has to pass:** a board with one pays at most 1.25× what the
  same board pays without it. Measured in pairs on every board that has
  room for one (medians, ring 5):

| Toll, × | Best aim | Average aim | Careless aim | Opened (best aim) |
|---|---|---|---|---|
| 30, ×5 (first planned) | 1.92 | | | 89% |
| 50, ×4 | 1.43 | | | 68% |
| 65, ×4 | 1.24 | 1.26 | 1.19 | 57% |
| **70, ×4** | **1.18** | **1.24** | **1.17** | **48%** |
| 40, ×3 in the first Sieve | 1.25 | 1.25 | | 64% |
| **50, ×3 in the first Sieve** | **1.14** | **1.17** | | **51%** |

## 5. The Long Night (ring 6 on)

Ring 5 is "The Emberheart" and ring 6 "The Long Night" on the map.

**Three powers** on an elite (the table in section 2).

**Corrupted waves.** Half of the blocks have one, from wave 6 on, never
the boss's wave or the Ball Thief's. Every elite in it carries at least
one power, and two of them at most carry more.
- **It is dark.** The light reaches 230 px around you. Beyond it you see
  only pairs of eyes, and nothing aims by itself: not auto-aim, Seeker
  Eye or companions. Your shots still hit whatever they touch, and the
  right stick can aim into the dark.
- **Nothing strikes from where you can't answer.** An enemy that fires, or
  is about to charge, sprint or blow up, is lit until 1 s after, so
  auto-aim finds it. Shooters show as soon as their loading ring does.
- **Every warning shows above the dark:** charge lines, the sprint's
  flash, Volatile rings, burning ground, a Magnet's field, a Ball Thief's
  way out, and all enemy shots.
- **Each elite you fell lights the whole field for 4 s.** So the dark asks
  a question: which one first?
- **Clear it before its clock runs out** for a Night Cache: 1 Shard and a
  2★ piece of gear, kept even if the run is lost. One a run.

**A fourth boss phase, Nightfall,** for the Warden and the Eclipse, at 20%
health. The light shrinks as in a corrupted wave (the boss is always
lit), and the spiral stops. Every 4 s a ring of 32 shots (10 damage)
appears 230 px around you with an opening four shots wide. For 0.45 s it
fills in and can't hurt, so you see it before it counts. Then it is shut
but for the opening. After 0.8 s it closes on the spot where you stood,
at 180 px a second at most.
- The opening lies at the end of a straight walk with no wall, crate, boss
  or arena edge in it, and away from fires where it can. If no way out is
  open, no ring comes.
- The boss doesn't charge while a ring is out.
- Shots that reach the middle vanish there.

**Richer rewards.** A win pays 1 more Shard, and its gear copy is 3★.

**Shards keep their use.** Ring 6's Lantern asks only for gold and
buildings, and the unlocks are bought early, so Shards would pile up. From
ring 6 on they can stand in for missing copies when you merge gear: a
missing copy at star N costs 2^(N−1) Shards (1, 2, 4, 8), so a Shard is
always worth one 1★ copy. In earlier rings it would be a trap (the Lantern
needs them), so it isn't offered there.

## 6. Limits and frame cost

- Molten ground: 32 patches in all, the oldest goes first. Crimson, never
  the orange of your own fire.
- One Magnet, one Mimic and one Ball Thief at a time, two Splitters a
  wave. No extras in the boss wave.
- Enemy count stays under the 30 cap. Pieces and extras count.
- The dark is one mesh that never changes, with no shader.

## 7. Bots

The bots must meet the threats the way people do, or F5 tunes the wrong
game.
- They steer out of hostile ground and Volatile rings, at their own
  reaction time, and through the opening of Nightfall's rings.
- A Mimic fools an average one half the time (it walks to it as if it
  were a ball), a careless one always, a skilled one now and then.
- They go after a Ball Thief when nothing presses them.
- In the dark they aim no farther than a player's auto-aim does.
- The Sieve bot sees a cursed gate as its card describes it, and aims
  again for the treasure ball.
- They never aim by hand, so a person does a little better against Mimics
  and in the dark. The Thief's health and the Mimic's pay are not tuned
  on bots alone.

The run log gains the thieves met, caught and lost, Mimic bites, corrupted
waves and those cleared in time, caches, treasure, and what did the
damage.

## 8. How it is checked

- Rules: every power, kind and gate in the playtest suites, with the item
  meetings above. A seeded run without threats plays exactly as before.
- Payouts by board with and without cursed gates, for the three bots.
- Paired seeds at rings 2–6, with and without the threats: win rate, clear
  times, damage by cause, balls and gold.
- What the numbers should show (first guesses):

| Measure | Target |
|---|---|
| Win rate lost to the threats, rings 2–4 | a few points |
| The same, rings 5–6 | up to about 10 |
| Ball Thieves an average bot catches | about half |
| Damage from hostile ground, where Molten appears | at least 5% of all |
| Corrupted waves cleared in time at full upgrades | 35–60% |

The rest of the way from today's 94–97% wins at full upgrades to F5's
45–65% is F5's.

## 9. What the reviews changed

The first version of this plan went to Fable and a second reviewer. Both
had to agree to each change.

| Before | Now | Why |
|---|---|---|
| Corrupted waves left dark pools where enemies fell | They are dark | The pools were one more thing on the floor, and Molten does that already. The dark changes how you play. |
| Vampiric shared a family with Hasted | It is a shell | "Heals when it hits you" is a way to last. Now a three-power elite always has one of each kind. |
| +50% balls a power | +15% | At +50%, and still at +25%, the threats paid for more upgrades than they cost. |
| Armour counted hits only | A heavy hit breaks two plates | Slow, heavy builds paid five shots for what fast ones clear in a blink. |
| Molten 2.8 s, 18 px, 9 a second | 7 s, 28 px, 10 a second, a graze is free | It did next to nothing to a moving player. |
| Volatile 18 damage, Molten 20 a second, Nightfall 18 a shot | 14, 10 and 10 | Phase F's final tune makes every hit 2.6 to 3.3 times as hard, and these already hurt enough. The Detonant's blast went from 22 to 15 too. No blast takes more than 40% of the health a hero enters a ring with. |
| A sprint had no ceiling | 140 px a second at most | At later waves it outran the slowest heroes. |
| Magnet in ring 3, 80 health, on 3 s of 5 | Ring 4, 60 health, on 2 s of 5, takes 1.5× while on | Three new kinds in one ring were enough, and it mostly soaked up time. Now its field is also your chance. |
| Any shot that touched a Mimic woke it | Only one aimed by hand; or stand still and look | Stray shots found it for you. The owner wants observant players rewarded. |
| The Thief just left | It stops to wave | The last chance, and the best moment of it. |
| The Thief had 50 health and stayed 18 s | 110 and 10 s | The bot caught nine in ten, and half was the plan. At 130 it caught 55%, but only one in five in waves 11–14. |
| A touch took 40 balls at most | 150 | A tenth of a late block is over 100 balls: 40 scared nobody. |
| Caches in any block, 3★, no limit | From wave 6, 2★, one a run | Else players clear the first block, quit and start again. |
| 18% of treasure balls held up to 3 Shards | 10%, always one | Three Shards from one lucky ball upset the Lantern's prices. |
| Shards lost their use in ring 6 | They stand in for gear copies | The new rewards would have been worth nothing. |
| Nightfall every 3 s | Every 4 s, with safeguards | Two rings could overlap, and the opening could face a crate. |
| Its 24 shots were harmless until they moved | 32 shots, harmless only while they fill in | A fast hero ran out between them before the ring woke. |
| A cursed gate ate 30 balls, then paid ×5 | 70 balls, then ×4 | It paid 1.9 times a plain board, and hit the jackpot cap in one Sieve of fifteen. |
| It could stand on any level with two lanes | Beside the first × only | Lower down, a × above it had already multiplied the balls, and the toll cost next to nothing. |
