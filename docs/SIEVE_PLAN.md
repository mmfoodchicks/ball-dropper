# The Sieve overhaul and the shop — plan

Status: revision 4c. Fable agreed with revision 1 subject to changes; they
are applied below and marked (Fable). The owner then decided three things,
marked (owner): a third Sieve before the Warden, no floor, and no double
dipping. Revision 4 replaces the peg boards with route boards after the
owner saw them (section 2, "Route boards").

## What the owner asked for

From the owner, in their words where it matters:

1. **The shop only after the Sieve,** "not after every round. That just
   interrupts play too much."
2. **No random lines.** "Make like 30-100 random but plausible lines plinko
   maps that are pre-determined", with the gates "randomly inserted into
   pre-determined locations on each map".
3. **Multipliers never run out.** A ball goes through a multiplier once,
   "and if a ball gets knocked up by a jump bar that resets its ability to
   go through a multiplier again." "The best feeling is the entire board
   filling with the balls." Lucky drops "should get hundreds".
4. **Adds and subtracts can run out.** "We don't want the players to have
   0 balls." Subtracts start at 5 balls "and could go up to like 30 or 35",
   count down to 0, then switch off.
5. **No divide blocks.**
6. **The "?" block** "shouldn't randomize every time a new ball hits it, it
   should just stay random."
7. **Teleport blocks** that connect in pairs, on the fixed boards (not
   random): "if a ball can go through 2 x2 multipliers then they got lucky".
8. **Random per visit:** adds (run out), multipliers (never run out) and
   subtracts (count down, then off). Everything else is part of the board.

The owner's screenshot of today's Sieve shows why: two random lines cross
in a V and trap a pile of balls, two multipliers read OUT, a subtract sits
at "-0", and the bottom third of the board is empty.

## 1. The shop

- A regular wave clear no longer opens the shop: the arena banks what is on
  the ground and goes straight to the next wave's banner.
- The shop opens after each Sieve (after waves 5 and 10; 5, 10 and 15 in
  the mega run), as it does today after the result screen.
- If the bank is empty at a Sieve, the board is skipped and the shop still
  opens (today's rule).
- Waves 1–5 are played without upgrades. Starting balls (Headstart, hero
  level milestones) go into the first Sieve instead, where they multiply.
- Code: `main._on_shop_ready` continues instead of opening the shop; the
  signal keeps its name. Playtest cases that expect a shop after a regular
  wave change to expect the next banner. **Built (S1).**
- **A third Sieve before the Warden (owner, on Fable's point).** With the
  last shop after wave 10, balls from waves 11–14 could never be spent in a
  normal run. Every block of waves ends in a Sieve except the last, which
  ends in the boss, so the last Sieve comes just before it: after waves 5,
  10 and 14 (the mega run: 5, 10, 15 and 19), each followed by the shop.
- **No double dipping (owner).** Each Sieve throws only the balls earned
  since the last one; what is left after the shop stays in the bank but is
  never thrown again. The owner's example: 34 balls from waves 1–5 hit x2
  then x3; after the shop, 158 are left. Waves 6–10 earn 79, so the second
  Sieve throws 79, and what it returns is added to the 158. The last Sieve
  follows the same rule for waves 11–14. Starting balls count as earned
  before the first Sieve.
  - Code: the run keeps `banked`, the part of the bank already thrown. A
    Sieve throws `balls - banked`; afterwards everything is banked. A
    purchase lowers `banked` to at most the bank. The HUD shows the bank
    and, separately, the balls waiting for the next Sieve.

## 2. Boards

- **40 fixed boards at launch** (the owner said 30–100; more can be added
  at any time, since each is data). A board is picked at random for each
  Sieve, never the same one twice in a run.
- **A board holds:**
  - **pegs** (round, radius 4), the plinko part;
  - **rails** (straight segments: ramps, funnels, lane walls), placed so
    that no two touch at an angle that can hold a ball;
  - **jump bars** (fixed): a pad that throws a ball back up;
  - **teleport pairs** (fixed, 0–2 per board): entering one portal puts the
    ball out of the other, moving down;
  - **gate slots** (fixed, 6–10 per board): the places where the random
    gates go each visit.
- **Families,** so the 40 feel different: the classic staggered peg
  triangle, funnels into lanes, switchback ramps, split lanes, diamond peg
  clusters, an hourglass, bumper fields and cascading shelves. Each family
  makes several boards (mirrored, denser, different slot rows).
- **Boards fill the full height** (the play area is 448 × 712 pixels) and
  keep the drop zone at the top clear.
- **How they are made:** `tools/make_boards.py` builds candidate boards
  from the families with fixed seeds and writes `src/dropper/boards.gd`
  (data only). A Godot check then simulates every board (below), and only
  passing boards are kept. A contact sheet of all boards is rendered for
  review.
- **Geometry rules, so traps cannot be built (Fable):**
  - no cups: no two rails, or a rail and a wall, meet with both sides
    rising from the joint;
  - every rail is at least 20° from horizontal;
  - any two solid parts either join or are at least 14 pixels apart (the
    ball's radius is 5);
  - pegs and rails stay clear of slots, portals and the walls;
  - a jump bar never throws a ball out of the top, and a thrown ball can
    reach at least one gate slot.
- **Every board must pass, in simulation:**
  - no trap: 200 balls from 12 aim points all reach the bottom within 12
    seconds, with jump bars and teleports on and no help from the
    anti-stuck nudge; any ball that stays within 20 pixels for 2 seconds
    fails the board;
  - the same under Heavy Balls, Rubber Balls and Magnet Gates;
  - every gate slot is reached by at least 5% of balls from some aim
    point, and every slot from at least two aim points;
  - every teleport and jump bar is reached;
  - aim matters: aim points differ in which slots they reach, and no
    single aim point is best on every board;
  - a 150-ball drop that doubles twice clears well inside the 40-second
    timeout.
  The current anti-stuck nudge stays as a safety net only.
- **Mirrored boards count as the same board** for "never twice in a run".

### Route boards (owner, revision 4)

The first generated set was peg fields with windows for gates. The owner:
"I think you're taking plinko too seriously. There should be little amount
of dots, most of the obstacles should be bars that lead somewhere with the
player being able to pick their own path. Add moving obstacles and other
factors. The player genuinely needs to make a decision or mental math to
see which path will give them more balls and when it's ok to take risks.
Add moving math gates too so the player has to move the balls to try to
follow the multiplier or dodge it."

So every board is now a **route map made of bars**:

- **Levels of lanes.** Below an open top field, the board is two or three
  levels. Each level is a row of 2-4 lanes (two upright bars) with
  **hoppers** on top: sloped bars that meet in peaks, so every ball falls
  into exactly one lane. Each lane holds one gate. Where you drop decides
  your lane; where a lane empties decides the next one.
- **Routes branch and merge.** A lane that empties onto a peak below splits
  its balls about half and half (a gamble); one that empties into a hopper
  keeps them together; a **deflector** bar under a lane shifts its stream
  into the next lane over. Wide lanes merging into one make a big final
  gate.
- **Few dots.** Pegs only where a bar would not do; bumpers as features.
- **Moving gates** in the open top field: a gate that slides left and right
  (period 2.5-4.5 s). The player drags the pour point during the drop to
  follow a multiplier or dodge a subtract. Values are rolled like any gate.
- **Moving obstacles:** sliding bars (a short sloped bar that moves side to
  side in the space between levels, sending a stream one way or the other
  as it passes), spinners (a bar turning about its middle, in a wide lane
  or the top field) and moving bumpers. Each moves on a fixed cycle, so it
  can be read and timed.
- **Other factors** as before: jump pads at the bottom of a lane throw its
  balls back up through its gate (multipliers again), teleports carry a
  lane's balls up to another route, "?" gates hide their roll.
- **The decision:** all gates except "?" are visible before the drop, so a
  player can do the math (x2 then -12, or +4 then x3, or a "?" that loops
  through a teleport) and choose safe or risky. Aim matters much more than
  on the peg boards; the payout test reports best aim and random aim apart.
- **Geometry rules,** extended: bars may now join, but never in a cup (both
  bars rising from the joint); peaks and bends are fine. A moving part's
  whole sweep keeps 14 px from every other part and wall, so nothing can
  pinch a ball. Moving gates sweep only open space.
- **Families** (as built): ladder (four lanes over three: outer lanes keep
  their stream, middle lanes split on a peak), split (two lanes over three,
  the lower peaks under the upper lanes), merge (four lanes over two, outer
  lanes bending inward, then one big final gate every ball passes),
  crossfire (three over three, bent lanes meeting in the middle, a drifting
  bumper in the top field), loop (a teleport from a bottom lane back to the
  top, and pads), gauntlet (three levels with a sliding bar to time),
  mixer (spinners in the top field and between levels), drift (two moving
  gates and a sliding bar) and lopsided (two narrow lanes on one side, one
  wide lane that splits on the other). 51 boards plus mirrors (102).
- Data: `src/dropper/boards.json`, written by `tools/make_boards.gd` (in
  GDScript, so the check uses the game's own physics), reviewed on a
  contact sheet from `tools/board_sheet.py`.

**Revision 4c (Fable's review of the first route boards):**

- **The whole height is used.** Levels spread down the board: the last
  level starts near y 570-600, and the slack goes to the open field,
  longer lanes and wider gaps. The lowest gate now sits at a median y of
  657 (it was 550), with pads below it on about a third of the boards.
- **Teleports are one-way.** Only the entry (a ring in a bottom lane,
  under its gate) takes balls in; the exit above a top lane is a fainter
  ring with an arrow, and poured balls fall past it. (Two-way, a pour that
  hit the top end skipped every gate.)
- **Hold to pour, lift to wait.** After DROP the pour waits for a finger
  ("HOLD TO POUR" with a draining wait bar); lifting the last finger
  pauses it; when the Sieve's 10 seconds of waiting are used up, it pours
  on its own.
- **Validator:** every lane gate sees 15-70% of all balls (a moving gate at
  least 5%; a level of one lane is exempt). Long ramps across the board
  were tried and dropped (the helper was removed): on a lane board they
  also catch the lanes they pass under and starve the lane below their
  start.
- **No board a good player farms:** tests/payouts.gd measures every board,
  and bases whose best-aim median is over x4.5 are left out at merge
  (`--drop`; this set: crossfire_2, drift_5). The generator's own
  best-aim estimate is only a loose sanity cap (x6).
- **Measured** over the 102 boards (16 drops each, throw 120): best aim
  median x3.1, 0.7% below x1, jackpot 1.0%; random aim median x1.9, 7.5%
  below x1, jackpot 0.2%.

**Fable's changes to revision 4 (agreed):**

- **At most 8 gates a board** (`GATE_MAX`). Boards may have up to 12
  slots; the lanes left without a gate are the safe route. Moving slots
  always get a gate.
- **Hold to pour.** After DROP, a finger on the board pours and steers;
  lifting it pauses the pour, up to 10 seconds in all, so a player can wait
  for a sliding bar or a moving gate. A drop takes at least 4.5 seconds to
  pour, so there is time to steer. The bot never pauses.
- **Readable math.** Gate labels are drawn above the balls on a dark plate
  at 18 px; a dotted preview shows where a ball dropped at the aim goes;
  movers are orange with their track drawn faintly.
- **Moving parts** are under 200 px/s, advance every physics substep, and
  balls bounce off them relative to their own motion. Moving gates stay in
  the top field (y about 200-270) and sweep at most 60% of the width.
- **Clearance** of 14 px is measured surface to surface, for movers over
  their whole cycle; spinners are exempt from the 20-degree rule.
- **Lanes:** at most 4 across at the top and 3 on lower levels, so each
  gate is wide enough to read and hit.
- **Payout targets** (`tests/payouts.gd`): random aim median x1.6-2.0
  with at most 20% of drops below x1; best aim median x2.6-3.2 with at most
  5% below x1; on each board best aim pays 1.3-2.5 times random aim; the
  best fixed route at most x8; a jackpot in at most 1% of drops at best aim.

## 3. Gates

Random gates are placed in the board's slots each visit, **by level**
(revision 4b, after the first payout test of the route boards paid x5.3 at
best aim, because a route through two multipliers was always there):

- each level of lanes gets **one multiplier**; on a board of three levels
  only two of them do, and a level of only two lanes gets one half the
  time (its multiplier is too easy to find);
- the level's other lanes get a **subtract**, then an **add**, in turn;
- a **moving gate** is a multiplier to chase (40%) or a subtract to dodge.
  A moving multiplier takes one level's multiplier away, and the level
  left keeps its own even with two lanes (Fable: following it earns value
  instead of adding it). A moving subtract counts twice the lane range,
  at most 35, so dodging it matters;
- a **"?"** takes the place of one lane's subtract or add, with today's
  chance (or always, with the "???" upgrade);
- at most **8 gates** (Fable); past that, adds and then subtracts are left
  out, and those lanes are the safe way through.

Values: x2 80%, x3 15%, x4 4%, x5 1% (capped at x4 in a run's first
Sieve); adds +2 to +5 with 2-5 uses.

Measured with `tests/payouts.gd`: see revision 4c above. Pads lift a
board's best-aim median from about x3.1 to x3.9, so about a third of the
boards have one. A level of one lane (merge's final gate) never gets a
multiplier: it is an add or a "?", half and half, never a plain subtract,
since every ball passes it (Fable).

- **Multiplier, xN** (never runs out):
  - A ball that passes becomes N balls: it keeps going and N-1 copies spawn
    beside it with a small spread. This is what fills the board.
  - Multipliers stack: x2, then through a teleport, then another x2 is x4.
  - **Each ball passes each multiplier once.** Copies inherit which
    multipliers the ball has used, so they cannot re-use them either.
  - **A jump bar resets that:** a ball thrown up by a jump bar may use
    every multiplier again.
  - Values: x2 common, x3 less so, x4 and x5 rare. The first Sieve of a run
    tops out at x4, later ones at x5. Lucky Gates rerolls the value and
    keeps the best, as today.
  - Multipliers no longer have charges, no "OUT", and no "best multiplier
    only" rule: today a ball through x2 then x3 counts as x3; now it is x6.
- **Jump bar** (fixed): throws a ball up. **Each ball uses each jump bar
  once,** and copies inherit that, so a ball cannot loop forever. It clears
  the ball's used multipliers, not its used jump bars or teleports. **A
  used jump bar is not solid for that ball** (it passes through), so a ball
  can never come to rest on one (Fable).
- **Every spawned ball inherits the passing ball's used set** (multipliers,
  adds, jump bars and teleports), whether a multiplier or an add spawned
  it (Fable).
- **Teleport pair** (fixed, one-way since revision 4c): a ball entering the
  entry portal comes out below the exit, heading down. Each ball uses each pair once, and
  copies inherit that.
- **Add, +N** (runs out): each ball that passes adds N new balls beside it.
  N is 2–5. It has 2–5 uses (revision 4b), shown as pips, then switches
  off and fades.
  Each ball passes each add once.
- **Subtract, -N** (runs out): it deletes balls that pass until its counter
  reaches 0, then switches off and fades. No "-0" left on the board.
  - **The counter grows through the campaign:** 5 at the first Sieve of
    ring 1, rising with each Sieve and ring to at most 35. Gate Hacker
    halves it, as today.
  - **No floor (owner):** "a player can hit 0 if it's their fault", from a
    wrong path or an unlucky "?". They just get no upgrades from that
    Sieve. Subtracts still run out, and aim decides how many balls meet
    them. (Fable had suggested a floor at x0.8; the owner chose otherwise.)
- **"?"** (random): it rolls once, when the board is set up, between a
  multiplier (x2–x4), an add and a subtract, and stays that for every ball.
  It shows "?" until the first ball hits it, then shows what it is.
- **No divide gates.** Today's "?" effects that are not gates (split, warp,
  gold, gates +1) are dropped; the "?" is now a hidden gate.
- **Spent gates fade away;** a gate that still works is never grey.

## 4. Many balls

- Up to **600 balls on screen** (today 420). Physics uses a grid so each
  ball only checks the pegs and rails near it.
- **Each ball on screen carries a share of the throw (Fable).** At most 150
  balls are dropped, each worth throw ÷ 150 (rounded, so the total is
  exact). A 400-ball throw drops 150 balls worth 2 or 3 each. That leaves room for
  two doublings on screen before the 600 cap, so the board visibly fills
  even late in the campaign.
- **Gate numbers count balls on screen** (the drop's ball size). "+5" adds
  five balls of the drop's size, and "-12" removes twelve as they pass (a
  larger ball loses twelve balls' worth, not all of itself). So adds and
  subtracts mean the same at any throw size, and the owner's 5-to-35
  subtract range keeps its weight late in the campaign.
- Past 600, a multiplier or add puts the extra balls inside the passing
  ball instead (it is drawn larger), so the count is always right and the
  frame rate holds.
- **Jackpot cap (Fable):** a Sieve pays at most x12 of the drop. Without a
  cap, five multipliers and two jump bars could in theory reach millions.
  Hitting it shows "JACKPOT" and the rest of the balls still fall for the
  show but add nothing.
- **Sound and drawing:** gate sounds are throttled per frame (as today) and
  balls are drawn in one batch. Checked on a phone, not only headless.
- The board still ends when every ball is out, with today's 40-second
  safety timeout (balls still in play then are counted).

## 5. Gold

Balls left at the end of a run turn into gold, so a lucky Sieve would also
flood the meta economy. **Balls a Sieve adds count at a third of the usual
gold rate** (the run tracks them). Balls from enemies count as today. A
Sieve that pays below x1 counts its loss in full against the Sieve gains
(never below zero gains). The upgrades shop needs no change for this: its
price rises with every upgrade, so four times the balls buys about twice
the upgrades.

- **Quitting mid-Sieve** banks what has landed plus what is still in play
  or queued (today it adds `collected` and `queue_left`; carried values
  change that sum).
- **Old "?" effects are removed with their code:** `MYSTERY_GOLD_PER_BALL`,
  `MYSTERY_BUFF_TIME`, the dropper's gold bonus and the victory screen's
  "??? gates" gold line (Fable).

## 6. Boss enrage

The stall hunt (384 logged runs) found no hang, but slow boss fights:
Bastion's ring 3 boss fight had a median of 88 seconds, one in ten over 3
minutes and a worst of 7. A tanky hero with little damage can neither die
nor finish. **The boss enrages late:** after 180 seconds (Fable: 120 would
touch over a quarter of Bastion's fights) its attacks come faster and hit
harder, ramping gently every 15 seconds, with a red "ENRAGED" banner. The
mega boss, with five times the health, enrages after 360 seconds. The
gate re-run reports fight lengths and enrage deaths, and ring 1 new-player
fights are checked too. **Built:** each 15 s step divides the boss's attack
timers by 1 + 0.1 x step and multiplies its bullet and contact damage by
1 + 0.1 x step, up to 10 steps; "ENRAGED" floats over it with a roar and
it wears a pulsing red ring; autoplay logs "boss enraged at Ns".

## 7. Tests and balance

- **Smoke tests for every gate rule:** a multiplier spawns N-1 copies and
  never switches off; a ball cannot use the same multiplier twice; a jump
  bar resets that once; copies inherit used gates; a teleport moves the
  ball to its partner once; an add runs out; a subtract counts down and
  switches off; "?" rolls once and keeps its roll; a Sieve throws only
  what was earned since the last one.
- **The board check** (section 2) runs in CI over all 40 boards.
- **A payout test** over all boards with fixed seeds and the bot's aim:
  - targets: median about x2, one Sieve in ten x4 or more, one in fifty x8
    or more, and the x12 jackpot cap holds. With no floor, it reports how
    often a Sieve pays below x1 and how often it pays 0, by aim: a good aim
    should rarely lose balls, a bad one can;
  - it reports the largest payout on every board;
  - and the frame budget: the busiest Sieve stays under 600 balls on
    screen.
- **The bot** logs the board and the payout of each Sieve, and uses the
  new aim (Fable). **Built** as `src/dropper/sieve_bot.gd`, with a
  person's limits (Fable): it knows the gates it can see (never a hidden
  "?") and how the board shares balls between lanes from each drop point
  (learned once per board from gate-less balls, as a player learns it by
  watching), not where this visit's balls will go. It sees moving gates
  0.3 s late, decides again every 0.2-0.25 s, drags the aim at most
  400 px/s, misses by about 12 px and waits at most 6 s of the 10. Three
  players (`--aim=` for the bot and `tests/payouts.gd`):
  - careless: aims anywhere, never steers or waits;
  - average (the default): picks the drop point that works out best over
    the top lane and the level under it, stays there, and follows a
    moving multiplier only while it is over that lane;
  - skilled: works out the whole board again and again (so it moves on
    when an add runs out), leads moving multipliers by the fall time,
    lifts while a moving subtract is under the pour, and lifts while a
    moving multiplier whose track crosses its spot is away from it.
  First measurement, before the moving-gate change above: careless x2.0,
  average x3.2, skilled x3.4, and skilled beat average by only 1.05 on
  the median board. Steering added about 5%, too little for a feature
  the owner asked for by name (Fable). Measured after it, over the 102
  boards (16 drops each, throw 120):

  | Player | Median | 1 in 10 | 1 in 50 | Below x1 | Jackpot |
  | --- | --- | --- | --- | --- | --- |
  | careless | x1.7 | x3.5 | x5.8 | 13.3% | 0.2% |
  | average | x2.5 | x5.0 | x8.4 | 0.4% | 0.7% |
  | skilled | x2.9 | x5.6 | x9.3 | 0.1% | 0.8% |

  - On the same visits (seeds match across players), where a moving
    multiplier rolled: careless x1.78, average x2.28, skilled x2.83, so
    following it is worth 1.24 times (Fable's target 1.15-1.25). Where
    none rolled: skilled 1.05 times average.
  - Fairness (Fable: skilled at most about 1.5 times average on any
    board, or the bot reads what a person cannot): median board 1.10,
    highest 1.47 (drift_4), none over 1.5.
  - Choosing the lane still pays most: average gets 1.56 times careless
    on the median board.
- **The balance gate is re-run** after this lands: the shop change and the
  new Sieve both change how much power a run builds. Ring entry cells are
  re-measured against the 60–80% band and the ring curve or upgrade price
  is retuned. The gate also reports win rate split by Sieve result (a run
  is now more about Sieve luck), deaths before wave 5 (no upgrades there
  now), boss fight lengths and enrage deaths (Fable). **Done** (Fable
  agreed each step):
  - **The bot's shopper rerolls.** It used to buy only the cards offered
    and never reroll, so with shops only after Sieves it ended runs with
    thousands of balls unspent. Now, with the offer bought out, it
    rerolls while a reroll and the next upgrade are affordable: kept
    balls only buy dearer upgrades later, and spending costs no gold.
  - **The Sieve payout stays** (average player x2.5, above). With
    rerolling at the old price step (4) runs bought 44-59 upgrades
    against 3d's 33-35, the count the ring curve was tuned at.
  - **Price step 4 to 8** (`UPGRADE_COST_STEP`): about 32-40 upgrades a
    run, 10-14 at each of the three shops. Rerolls stay as they are; their
    price doubles within a shop.
  - **The ring curve stays** (a steeper 1.57/1.22 from ring 3 was tried:
    no measurable change at rings 3-4 and ring 5 fell to 47%).
  - Results (Ranger, reaction 0.25, average Sieve player, 32 runs; 3d in
    brackets):

    | Cell | Wins | Upgrades | Gold per win |
    | --- | --- | --- | --- |
    | Ring 1, new player | 21/32, 66% [84%] | 32 | 5,353 |
    | Ring 1, careless player | 15/32, 47% (steeper curve run; ring 1 is unaffected) | 27 | 4,701 |
    | Ring 1, careless, Lantern 1 | 27/32, 84% | 27.5 | 4,412 |
    | Ring 2 entry | 21/32, 66% [72%] | 34 | 8,013 |
    | Ring 3 entry | 26/32, 81% [69%] | 40 | 12,108 |
    | Ring 3 entry, careless | 9/16, 56% | 26.5 | |
    | Ring 3 entry, skilled | 14/16, 88% | 43.5 | |
    | Ring 4 entry | 25/32, 78% [62%] | 40.5 | 14,023 |

  - **What changed:** rings 1-2 now lose some runs before the boss (8 of
    64 against 1 of 64 in 3d), since there are no upgrades until the
    first Sieve; rings 3-4 earn more balls (the Town and gear raise
    income, and the Sieve multiplies it) and buy about 40 upgrades. No
    cell moved significantly against 3d (Fable's Fisher tests).
  - **Aim is worth about 25 points** at ring 3 (careless 56%, average
    81%). Ring 1 careless stays above Fable's 40% line, so there is no
    onboarding lever; one Lantern level takes it to 84%.
  - **Luck:** by the second Sieve's payout (the biggest throw), wins
    pooled over rings are 59% / 77% / 87% from the lowest third to the
    highest. Real, but not deciding.
  - **Deaths before wave 5:** 1 in 128 average-player runs.
  - **Boss fights:** medians 40-68 s; 4 of 119 went past the 180 s
    enrage. Careless ring 1 fights run longer (6 of 27 past 180 s, 2
    deaths after it): the ring 1 enrage timer is the lever if new players
    find the boss suddenly unfair.
  - **Gold per ring 1 win** (5,353) is inside the 4,400-7,200 the Town
    costs were set against, so the Sieve's gold share stays at a third.
  - **Ring 5 entry** (town 9, statues 5, 5-star gear) wins 25/31 (81%) on
    the kept curve, against 15/32 on the steeper one, so it needs no
    change (Fable's line was 55%). Rings 3-5 sit at the top of the band
    for the average player; the careless player is about 25 points lower,
    so device play decides whether to tighten them.
  - **Bot fix found by the gate:** after a Sieve wave the arena waits for
    every ball on the ground. A person can tap LEAVE; the bot could not,
    and one run in about 350 hung on a ball it could not reach. The bot
    now leaves after 20 seconds of looting. Gate summaries count its
    "left N balls on the ground" line: if it shows up often, the bot is
    under-collecting, the gate reads low, and real players may also be
    losing balls to awkward spots.
  - **Same commit:** the ring 5 control ran in a separate copy of the
    project at d9e4df0's balance (1.51/1.19, step 8), the same as every
    other cell above.
  - **Next pass (Fable):**
    - If device play also finds rings 3-5 easy, raise `AREA_HP_FIRST` and
      `AREA_DMG_FIRST` a little, not the scale: the scale compounds, and
      a 4% step moved ring 5 from 81% to 47%.
    - Ring 6 and the mega run are not yet measured under this economy.
      Run one 32-run ring 6 cell before players can reach it; the late
      climb is the likeliest place for a wall.
    - Ask device testers whether the ring 1 boss turns unfair at the
      enrage.

## Phases

1. **S1 — shop and boss enrage.** Small and separate.
2. **S2 — the new Sieve engine:** board data format, pegs, jump bars,
   teleports, the gate rules, ball copies, the grid, drawing and the bot's
   aim. Tested on a few hand-made boards.
3. **S3 — the 40 boards:** the generator, the board check, the contact
   sheet, and the payout test tuned to its targets.
4. **S4 — gold rate and the balance gate;** then the APK. **No APK in
   between (Fable):** S1 alone is the old Sieve with fewer shops and
   untested balance.

## Risks

- **Performance:** 600 balls with pegs on a phone. The grid and a fixed
  substep keep it bounded; the playtest checks the frame time.
- **Runaway payouts:** stacking is bounded by "each multiplier once per
  ball, reset only by each jump bar once". The payout test watches the top
  end.
- **Boards that look random:** the families are hand-shaped; the contact
  sheet is reviewed before they ship, and the owner can veto any.
