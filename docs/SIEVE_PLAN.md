# The Sieve overhaul and the shop — plan

Status: revision 3. Fable agreed with revision 1 subject to changes; they
are applied below and marked (Fable). The owner then decided three things,
marked (owner): a third Sieve before the Warden, no floor, and no double
dipping.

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

## 3. Gates

Random gates are placed in the board's slots each visit: 3–5 multipliers,
1–2 adds, 1–2 subtracts, and a "?" with today's chance (or always, with the
"???" upgrade). Every slot gets a gate.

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
- **Teleport pair** (fixed): a ball entering either portal comes out of the
  other with its speed, heading down. Each ball uses each pair once, and
  copies inherit that.
- **Add, +N** (runs out): each ball that passes adds N new balls beside it.
  N is 2–5. It has 3–6 uses, shown as pips, then switches off and fades.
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
fights are checked too.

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
  new aim (Fable).
- **The balance gate is re-run** after this lands: the shop change and the
  new Sieve both change how much power a run builds. Ring entry cells are
  re-measured against the 60–80% band and the ring curve or upgrade price
  is retuned. The gate also reports win rate split by Sieve result (a run
  is now more about Sieve luck), deaths before wave 5 (no upgrades there
  now), boss fight lengths and enrage deaths (Fable).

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
