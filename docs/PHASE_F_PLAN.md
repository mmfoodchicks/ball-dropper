# Phase F: careers, economy, new threats

Phase E made single runs fair at each ring. Phase F makes the whole
journey right: how many runs and hours it takes to get from a fresh
save to ring 6, and how that journey feels. The owner's order:

1. **F1, done:** Guard Pup pack rest, Seeker Eye for the bot, the run
   log in the game (Settings > Records > COPY), the 0.5.0 baseline APK.
2. **F2:** the career simulator (this document).
3. **F3:** the economy pass. Defeat gold, meta prices and Lantern steps,
   tuned against the career sim.
4. **F4:** the new enemies, the elite modifiers, the ring twists, then
   treasure balls and cursed gates, with a rough combat tune. Astra draws
   all of their art (docs/EFFECTS_HANDOFF.md has the rules).
5. **F5:** the final combat retune with the career sim, then an APK.

Every target here is a starting hypothesis until people play it. The
run logs from the baseline APK are the first human data.

Rules carried over:
- Exceptional builds may still dominate.
- No difficulty made only by piling on enemy health.

## F2a: careers in the real game

A **career** is one save played from nothing, run after run, by the
real game. One process plays one run:

```
godot --headless --path . -- --autoplay --turbo --quit-on-end \
  --career=<save file> --policy=guided --bot=average --seed=<n>
```

- `--career=<file>` loads that save instead of wiping one. Each career
  has its own file, so four careers run side by side. The file lives
  in the scratchpad, so a restarted container can carry on where it
  stopped.
- **Before each run** the spend policy buys what it can. The code is
  in `tools/career_bot.gd`. The game loads it with `load()` only in
  career mode, so the export (which leaves out `tools/`) never needs it.
- **After each run** the game prints a `CAREER_ROW {json}` line. It has
  the same columns as the human run log, plus:
  - career, bot, policy and run number;
  - what was bought before this run, and the gold spent by kind:
    Lantern, buildings, statues, gear, hero levels.
- **A driver** (`tools/career.py`) loops runs and seeds (career × 1000 +
  run). It stops at the **first ring 6 boss win**, or at 400 runs. It
  appends rows to `<career>.jsonl`. It can resume after a restart.

### Bots

| Bot | Reaction | Sieve aim | Run shop |
|---|---|---|---|
| Novice | 0.45 s | careless | careless (takes anything, pacts too) |
| Average | 0.25 s | average | greedy (today's bot) |
| Experienced | 0.15 s | skilled (`--aim=skilled`) | greedy, its build first |

- The **novice** is the floor for the early game. It must still afford
  a permanent purchase every 1–2 runs. It takes free pacts, which are
  worth about +25 points today, so its pact runs are reported
  separately: the F5 pact retune must not quietly move the floor.
- The **experienced** bot's shop (`--shop=expert`) takes a card that
  adds to its build over a random one: an item it already holds, or its
  most-held stage. It is a better player, not a cheat: the same cards and prices. If it
  beats the average bot by less than about 10 points at r1 fresh, its
  shop gets sharper.

### Spend policies (between runs)

Names as the code has them:
- The **Forge** is the `power` building: +8% damage a level, and its
  level sets the gear star cap.
- **Hunters' Hall** (`bounty`, +12% elite balls) and the **Orb Cellar**
  (`headstart`, +5 starting balls) add run balls. They are not combat
  buildings.

**Guided (the main one):**
1. **The Lantern.** If a step is blocked only by gold or Shards and
   about two runs' income would pay for it, guided saves for it. If a
   step needs building levels, guided buys those first. A step that
   needs a Warden win just waits; guided spends on the rest of the list
   meanwhile. While it saves, a third of the last run's gold stays free
   for the rest of the list; the rest is held.
2. **The combat buildings:** Forge, Hearth, Gunsmith, Scout Lodge,
   cheapest level first.
3. **The run-ball buildings:** Orb Cellar, Hunters' Hall.
4. **Hero levels:** the most power per gold in a ring (+2% HP and
   damage each).
5. **Statues:** placed as soon as earned, then raised, cheapest first.
6. **Glow ornaments,** up to the Glow cap (2 × the Lantern level), the
   most Glow per gold first. They add run gold, not power.
7. **Gear merges.**

**Cheapest-first:** the cheapest purchase of any kind, every time, and
it never saves. This is the lazy contrast.

**Hero-level-heavy:** hero levels first, then the guided list.

**For all three:**
- **Shards** go, in order: Lantern steps (the ring's remaining steps
  are held back), then the career's hero unlock if it needs one, then
  Wider Choice, then Mystery Magnet. Those two reset at every ring
  clear. A random shopper gets little from Wider Choice, so the sim
  undervalues it next to a human.
- **Gear:** the bot keeps the set it has the most stars in, wears each
  slot's best copy of it, and merges whenever the Forge allows it.
- **A meaningful permanent purchase** is a Lantern step, a building
  level, a statue or a gear merge. Glow ornaments and hero levels are
  counted too, but separately.

**The pass bar:** the worst sensible policy finishes within about 1.5×
the guided hours. Poor spending should be noticeably slower, but not a
trap.

### When to move up a ring

A ring is cleared by beating its mega run, which opens after three
boss wins. Two rules, measured side by side:

- **Eager:** try the mega run every time it is open.
- **Patient:** try the mega run once the Town is at the ring's caps
  (the Lantern and every building it allows), or after three runs in a
  row with no permanent purchase.

Eager is the default. A real player probably sits between the two.
The report gives mega attempts per ring for both.

### Time

- Hours = the sum of play time plus the human overhead: menus, shop,
  Town, and time between runs.
- The overhead comes from the owner's run logs: wall time over play
  time, and the gaps between one run's end and the next run's start.
- Until those logs arrive, use a provisional allowance of 1.15 × play
  time plus 45 s per run, marked as provisional in every report.
- When the logs arrive: the owner's wall time over play time, plus the
  gaps between one run's end and the next `t0`. A gap of more than about
  10 minutes is a break, not overhead.

### Validation careers (at least 10, in the background)

| # | Bot | Policy | Hero |
|---|---|---|---|
| 1–5 | average | guided | ranger, bastion, jinx, ember, fern |
| 6–7 | average | cheapest-first | ranger, volt |
| 8 | average | hero-level-heavy | ranger |
| 9 | novice | guided | ranger |
| 10 | experienced | guided | ranger |

- A career on a locked hero starts with that hero unlocked, as if the
  player chose to unlock it first. The report says so.
- **Cost:**
  - About 10 s of wall time per run on one core (measured, with
    `--fixed-fps 60`).
  - After F3 a career should be 150–250 runs, about 25–45 minutes.
  - So 10 careers on 4 cores take about 2 hours.
- **When they run:**
  - now, as the before picture and to calibrate the model;
  - after each F3 price change that the model likes;
  - again at the end of F5, as the final check.

## F2b: the fast model (for the bulk)

Real careers are too slow to tune prices with. The model splits the
journey in two:

- **The economy side**, which F3 changes. Prices, Lantern steps,
  defeat gold, drops and wipes are read from the game itself:
  `tools/dump_economy.gd` writes them to JSON, so the model can never
  drift from the code.
- **The combat side**, which F3 doesn't change. For each ring, run
  type, bot and power point, it holds:
  - the chance to win and to reach the boss;
  - the wave reached;
  - balls, gold, Shards and gear drops.
- **Power points come from saves the real careers reached.** One
  number (hp × damage × rate) would leave out:
  - speed;
  - the run-ball buildings (more balls means more items);
  - Glow;
  - gear-set effects.

  So the grid is not a made-up ladder. It is about 5 saves per ring,
  sampled along the guided and cheapest-first careers, each played on
  16 seeds. The careers' own runs add to it. Between points, the model
  interpolates by gold spent in the ring.
- **Heroes and policies get their own offsets.** Cheapest-first builds
  lopsided Towns, and Bastion is not Jinx.
- **The model plays** 1,000 careers per bot × policy × hero × advance
  rule in seconds, with the real prices.
- **Check:** a single real career can't give a "real median". So each
  real career is checked against the model's p10–p90 band for the same
  bot, policy and hero. Across the 10 careers, the median error in runs
  per ring must be within 25%. If not, the model is wrong, not the game.

F4's new threats change the combat side, so F5 refits it from cells.

## Measures (one report for real and model careers)

`tools/career_report.py` reads the career rows, and the human CSV in
the same columns, and prints:

**The owner's frustration measures (experimental targets):**

| Measure | Target |
|---|---|
| Early runs in a row with no affordable upgrade | at most 2 |
| First meaningful permanent purchase | within 2 runs |
| Town 3 (Lantern 3) | in 6–10 runs |
| Fresh character reaches wave 10 | 70–85% of runs |
| First ring 1 boss win | median 8–15 runs |
| First ring 6 boss win | median 150–250 cumulative runs |
| Poor purchasing | noticeably slower, within 1.5× guided |
| Exceptional builds | can still dominate (top run share stays) |

**Also tracked:**
- **Runs in a row without progress (dry streaks).** A dry run neither
  wins nor pays for anything bought, of any kind; gear drops don't
  count. The p90 should be at most 5 (F3 has the detail). Streaks are
  reported by hero, bot and spend rule.
- Median attempts per ring, for boss wins and for mega tries.
- **The Eclipse ceiling:** the p90 of Eclipse tries per ring stays at
  most 6 (guided, eager).
- Eclipse tries in a row with no Lantern step or building bought since
  the last try.
- Gold held when an Eclipse win clears the ring (the wipe).
- The slowest 10% of careers.
- Gold per hour by ring, to see where players will farm.
- Hours to each ring against GPT's timeline: ring 1 in 1–3 h, ring 2
  in 4–7, ring 3 in 8–13, ring 4 in 15–22, ring 5 in 25–35, ring 6 in
  40–60.
- **Heroes:** every hero's median hours to each ring within about ±35%
  of the median hero. Also reach-boss and mean wave at the fixed cells.
  Also damage taken by hero, to see how much of Bastion's lead is the
  bot eating hits.
- **Pacts (the F5 pass condition):**
  - On paired seeds, taking Ember or Blood at shop 1 must clearly raise
    deaths in block 2 over plain. At D4b-iii it was about 3×.
  - Careers that take pacts must not be much faster.
  - If either fails, deepen the curse rather than cut the reward.

**GPT's win rates (fixed cells, average bot):**

| State | Target | Cell |
|---|---|---|
| Brand-new character | 3–8% | r1, fresh |
| Small Town 3 | 15–25% | r1m |
| Established Town | 40–55% | ring 1 at its caps |
| First attempt at rings 2–5 | 10–20% | each ring's first run in the careers |
| Properly upgraded for the ring | 45–65% | ring N at its caps |
| First attempt at ring 6 | 2–5% | ring 6's first run in the careers |
| Fully upgraded endgame | 65–80% | r6 at full caps |

"At caps" and "first attempt" cells come from the careers' own saves,
so each cell is a state a real career actually reached. The careers
stop at the first ring 6 boss win, so "r6 at full caps" is the last
career save raised to its caps.

## Two name clashes

- **"Warden" is already the ring boss.** The menus say "Beat this ring's
  Warden", and Shards come from Warden kills. The later warden-or-shaman
  enemy idea needs another name.
- **"The Eclipse" is already the mega run.** The menus say "Beat a
  ring's Warden three times to draw out the Eclipse". The owner named
  the ring 6 twist "The Eclipse" too. **Settled (the owner): the mega
  run keeps "the Eclipse", and the ring 6 twist is "The Long Night".**

## Baseline (batch B1, today's game)

There were 11 careers, played on a frozen copy of d6e9e6a. Hours are
provisional.

| Career | Runs to the first ring 6 win | Hours |
|---|---|---|
| ranger, average, guided | 71 | 18.6 |
| bastion, average, guided | 72 | 22.0 |
| jinx, average, guided | 84 | 20.6 |
| ember, average, guided | 87 | 21.9 |
| fern, average, guided | 132 | 58.8 |
| ranger, average, cheapest-first | 140 | 53.9 |
| volt, average, cheapest-first | 121 | 31.0 |
| ranger, average, hero-level-heavy | 89 | 20.5 |
| ranger, novice, guided | 237 | 39.1 |
| ranger, experienced, guided | 81 | 27.2 |
| ranger, average, guided, patient | 95 | 17.7 |

**Against the targets:**
- **Too short overall.** The first ring 6 win comes at a median of 89
  runs and 22 h, against 150–250 runs and 40–60 h.
- **Far too easy early:**
  - the first ring 1 boss win comes at run 1 (target 8–15);
  - Town 3 comes after 3 runs (target 6–10);
  - ring 2 is reached at 1.2 h (target 4–7);
  - every fresh run reaches wave 10 (target 70–85%).
- **Each ring is lopsided.** The ring's three boss wins come quickly,
  then the Eclipse takes 10 to 60+ tries: broken by hero levels in rings
  1–2, and in rings 3–5 mostly by luck at hero level 15 (454 of the 640
  tries were already at level 15, and 19 of the 33 wins came there). The patient rule
  takes fewer Eclipse tries and fewer hours (17.7 h against 18.6–22.0 h).
- **The Eclipse wall is partly the bot (corrected reading).**
  - Only in ring 2 was the Lantern at the ring's cap on most tries (79
    tries, 8 wins), but its buildings and hero levels mostly weren't:
    by f, 33 of those tries were below 0.5 (1 win), 44 at 0.5–0.9 (6
    wins, 14%) and 2 at 0.9 or more. 14% is low, not clearly a wall.
  - Across B1, only 3 careers ever tried the Eclipse at the caps
    (f ≥ 0.9).
  - In rings 3–5 almost no try was at cap. Of 625 tries below cap, 497
    lacked gold only, 107 gold and Shards, 21 Shards only.
  - At cap, rings 3–5 won 4 of 15 tries (27%); below cap, 29 of 625
    (4.6%).
  - Why: the eager bot never saved gold before an Eclipse run, and its
    Shards froze, because Shards come only from Warden wins and eager
    careers stopped playing normal runs.
  - Fixed in the bot: it plays a normal run while the next Lantern
    step lacks Shards, and once the Eclipse is open, after a lost try or
    while Shards are short, the guided bot saves for the whole Lantern
    step (and the building levels it needs). Careers c01 and c09 are
    re-run with this, c06 and c07 (cheapest-first) with the Shards rule
    and the Lantern first, to see the true wall.
- **Normal runs are too easy once a ring opens.** The first normal run
  of rings 2–5 wins 36–55% (target 10–20%), and ring 6's first run won
  4 of 11 (target 2–5%). Normal runs at the ring's caps win 75–100%
  (target 45–65%).
- **Eclipse losses:** 46–68% die at wave 20, with a median of 41–44% of
  the boss's HP left.
- **Eclipse tries in a row with no Lantern step or building bought:**
  7–33, median 12.
- **Gold wiped at each clear** is small until ring 5: medians of about
  200, 500, 700 and 800 gold for rings 1–4, then about 17,000 (1,000 to
  80,000) at ring 5.
- **Cheapest-first is 1.6–1.9× guided** (the bar is 1.5×). It ends with
  about the same Town, but it raises the Lantern late, and the Lantern
  caps every building, so each Eclipse takes more tries.
- **Fern is slow.** It took 132 runs against 71–87 for the other guided
  heroes (the bar is ±35%).
- **The novice takes 237 runs** (2.7× guided) and took pacts in 60 runs.
- **The frustration measures are fine today:** a purchase after every
  run, and no dry streaks.

**Fresh ring 1 cells, 32 seeds:**

| Bot | Wins | Reached the boss | Reached wave 10 |
|---|---|---|---|
| Novice | 1 | 2 | 29 |
| Average | 11 | 20 | 31 |
| Experienced | 18 | 26 | 31 |

The experienced bot is +22 points over average, so it passes the
10-point rule.

## F3: the agreed method

**f** is how much of a ring's upgrades a career owns: 0 at the last
ring's caps with no hero levels, 1 at this ring's caps with hero level
15, below 0 when it is behind the last ring's caps. It is weighted by
gold at today's prices (the Lantern steps, the building levels and the
hero levels), and stays at today's prices when F3 changes them, so a
price change never moves a win rate by itself. Below 0 the shortfall
is measured against the last ring's upgrades, because those are what is
missing: f = −1 is the last ring's whole sink behind, hero levels
included. (Ring 6 adds no Town, so dividing by its own hero levels alone
put ring 6 careers at f −3 to −7.)

**Tune against a target curve**, on four conditions:

1. **Measure today's slope first.** Fixed cells at f = 0, ½ and 1 of
   the ring's upgrades, for rings 2 and 4, 32 seeds each, plus the
   Eclipse at f = 0 and 1. The target endpoints are adopted only if
   that slope can reach them.
2. **f includes hero levels** (about 20,000 gold a ring), not only the
   Town and gear.
3. **Income comes from B1's gold** by ring, result and wave, as a
   lookup weighted by the target mix of wins and losses. Shards follow
   Warden wins.
4. **The bot is fixed first** (done: normal runs while short of
   Shards, and saving for the whole Lantern step once the Eclipse is
   open, after a lost try or while Shards are short), and c01, c06, c07
   and c09 re-run.

**Runs per ring (tuned in runs, checked in hours):**

| Ring | Runs | Ring | Runs |
|---|---|---|---|
| 1 | 15–20 | 4 | 35–45 |
| 2 | 20–25 | 5 | 45–60 |
| 3 | 25–35 | 6 | 15–25 to the first boss win |

That is 155–210 runs in total.

**The win curves** (the model's default, `TARGET` in
`tools/career_model.py`):
- **Normal runs** rise in a straight line from the first-attempt target
  at f = 0 to the at-caps target at f = 1, and keep falling below f = 0
  (4% at f = −1 in rings 2–5). A career that clears a ring by luck
  below its caps enters the next ring behind and pays for it there.
- **The Eclipse is convex with a small floor:** 0% at f = −1, 1.5% at
  0, 10% at ½, 22% at ¾, 42.5% at 1. In B1, ring 5 tries below f = 0
  won 2.2% (8 of 366), and rings 2–3 at f 0–0.25 won 4–7%. The floor
  stays above zero, so an exceptional build can still win early.
- **No gate** on the Eclipse: it stays open after the third Warden
  win. The falling curve and the nudge do the gate's job more softly.

**The Eclipse:**
- At the ring's caps it should win 35–50%.
- **Ceiling:** the p90 of Eclipse tries made at the caps (f ≥ 0.9, at
  today's prices, in both the model and the report) stays at most 6,
  counted over careers that tried there (the report says how many). The
  pooled win rate at the caps checks the 35–50% directly.
  An eager player makes more tries below the caps by choice while
  building; those are reported, and frustration is guarded by the
  streak measure below.
- **The F5 combat target:** cut its gap to a normal run at the same
  power from about 85 points to about 15. The knobs are
  `MEGA_BOSS_HP_MULT` (5.0 today) and the scaling of waves 16–20.

**A nudge, not prices,** for cheapest-first spenders (done):
- The Eclipse confirm shows the next Lantern step, what is still to
  go, and, when Shards are short, that they come from beating this
  ring's Warden. The Town's Lantern panel shows how much gold and how
  many Shards are still to go, with the same hint.
- The bot learns the nudge: cheapest-first raises the Lantern first
  whenever it can. Cheapest-first is then measured again. If it still
  misses the 1.5× bar, the lever is Shards.
- **Measured (closed for now):** with the nudge and the Shards rule,
  c06 took 86 runs (22.5 h) and c07 104 (24.4 h): about 1.2–1.3× guided
  in runs and 1.1–1.3× in hours. B1's 1.6–1.9× came from Shard
  starvation, not poor buying. On today's easy combat, buying badly
  costs little, so the bar is checked again on the final combat
  (validation careers 6–7).
- **Whole-step saving starved hero levels.** Re-run with it, c01 made
  29 Eclipse tries in ring 4 at hero level 2 (B1: 9 tries at 7–8), with
  a dry streak of 7. The guided list bought hero levels last, after
  statues, Glow and merges. Hero levels now come right after the
  buildings, and a third of each run's gold stays free while saving;
  c01 is re-run with both.

**Dry streaks (the frustration gate):** a dry run neither wins nor pays
for anything bought before the next run: a Lantern step, a building
level, a hero level, Glow, a statue or a merge. Gear drops don't count
(nearly every loss drops a 1-star piece). The longest dry streak should
have a p90 of at most 5.
- The Town-only streak (no win, no Lantern step or building level) is
  reported as a guide to step size, not a gate. Losses alone make it
  long: the expected longest losing streak in a 40-run ring is about 8
  at 25% wins and 12 at 15%.
- In today's prices on the target curves, half the Town-only dry runs
  in rings 4–5 wait for Shards: they are wiped at each clear, and the
  first step of a ring needs 4–5 at a 15% win rate. Most of the rest
  wait for a 16,000–30,000 gold step with every building already at the
  Lantern's level.
- The model leaves out Glow, statues and merges, so it overstates both
  streaks until the B3 careers show by how much.
- A saving run is not counted as progress: whether a run covers 20% of
  the step it saves for changed the streak by at most one run.

**Held for the owner** until the nudge is measured: should an Eclipse
loss that reaches its boss give 1 Shard?

**The ring 6 Lantern lock (for the owner).** A career that clears ring 5
below Lantern 10 cannot raise the Lantern in ring 6 until it beats ring
6's Warden: the steps need a win in this ring and Shards, and a clear
wipes both. With hero level 15 and every building at its Lantern cap,
nothing is left to buy, and gold piles up. In the model (target curve,
eager, 1,000 careers), 14% of careers enter ring 6 this way: ring 6
takes them a median of 39 runs (p90 122), with a longest dry streak p90
of 106. Careers entering at Lantern 10 take 21 (p90 40), dry p90 9.
Today's easy combat hides it: 13 of the 14 real ring 6 entries came in
at Lantern 7–9 and won in 1–7 runs. The options:
- (a) A warning on ring 5's Eclipse confirm that the Lantern cannot rise
  in ring 6 before a win there.
- (b) In ring 6, the Lantern steps need only gold and building levels
  (no win, no Shards). In the model: those careers take 33 runs (p90
  59), dry p90 13; the overall dry p90 falls from 28 to 15; total runs
  barely move (162 to 161). Clearing early still costs about 10 runs.
- (c) A clear keeps the Shards the Lantern still needs, and ring 6
  drops the win need. Same result as (b), but it also changes the wipe.
  (Keeping the Shards alone changes nothing: the win need still locks.)
The reviewer and I lean to (b), with (a) if no rule should change. F3
reports rings 4–6 split by entry (at the last ring's cap or below) and
tunes ring 6's gold against careers that entered at the cap.

**Ring 6's progression (settled, the owner):** hero levels and gear
only. The Town is finished in ring 5 (the Lantern tops out at 10), so
ring 6's run target (15–25 to the first Warden win) is tuned with hero
level cost and ring 6's gold, not with Town prices.

**The F3 direction (agreed):**
1. Halve the Lantern steps' Shards. Halving only each ring's first step
   is worse, since eager careers still buy the last ring's steps.
2. Count hero levels, Glow, statues and merges as progress (above).
3. Tune with the Lantern steps' gold, defeat gold, hero level cost by
   ring (`hero.N`: hero levels are the fine-grained sink that refills
   each ring) and each ring's gold.
4. Flatter building growth only sparingly: dearer early levels push the
   first purchase and Town 3 late.

A first try (`shards=0.5 lantern=0.6 loss_gold=1.3`, hero levels ×1.6,
2.2, 2.8, 3.4 and 4.0 in rings 2–6) gives a median of 154 runs and a
dry-streak p90 of 7 (5 in rings 4–5). It still needs work: Town 3 comes
at run 3 (target 6–10), rings 4–5 are short of their targets, and ring
6 swells to 40 runs.

**Then the economy knobs**, per ring where the rings differ:
- The Town's added cost per ring at today's prices is 8.8k, 24.3k,
  53.8k, 109.2k, 90.1k and 0, plus 20.4k of hero levels every ring.
  Ring 5 is cheaper than ring 4 (the Lantern cap is cut to 10, and the
  Gunsmith and Scout Lodge are finished by ring 4), and ring 6 adds
  nothing. Uniform knobs can't give 35–45, then 45–60, then 15–25 runs.
- So the knobs are: each ring's gold (`ring_gold.N`, over today's
  `area_gold_mult` of 1.0–2.5), each Lantern step's gold
  (`lantern.N`), defeat gold against victory gold, building cost
  growth, and hero level cost.
- `tools/career_model.py` tunes them; spot careers check them. The
  patient rule is reported beside eager (a saving run doesn't count as
  quiet), but humans aren't assumed to be patient: the Eclipse opens
  right after the third win.

## F3–F5 in brief

- **F3, economy:**
  - Defeat gold rises, so a lost run still moves the career on.
  - Meta prices and the Lantern steps are set against the frustration
    measures.
  - Tuned in the model, then checked with spot careers.
- **F4, new threats.** The reviewer's ring twists:
  - ring 2: elite modifiers. Volatile, Molten, Armoured (a shell that
    breaks after N hits), Vampiric, Regenerating, Hasted.
  - ring 3: the new enemies. Splitter; Mimic with tells (a blink, a
    wiggle, a tiny shadow, its mouth opening before it bites); Ball
    Thief, which grows a sack and drops it all plus a little more;
    Magnet as an elite.
  - ring 4: cursed gates.
  - ring 5: modifier combinations.
  - ring 6, **The Long Night**:
    - bosses gain an extra attack phase;
    - elites can carry three compatible modifiers;
    - occasional corrupted waves;
    - more rare materials and gear.

    Its design is agreed with the reviewer first.
  - Treasure balls join the Sieve.
  - Astra draws every sprite and effect.
- **F5, the final tune:**
  - combat constants against the win-rate cells and the career
    measures, then the 10 validation careers, then the APK.
  - Pacts are checked against their pass condition.

**Not in phase F:**
- Prestige, which stays on the post-launch roadmap.
- The cut list: Stalker, Burrower, Blinking and Summoner modifiers,
  jackpot and destructible gates, bank-or-gamble, the mastery tracks,
  and the full monster journal (a small bestiary later). Warden or
  shaman and the necromancer are for later.
