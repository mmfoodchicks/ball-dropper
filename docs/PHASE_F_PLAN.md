# Phase F: careers, economy, new threats

Phase E made single runs fair at each ring. Phase F makes the whole
journey right: how many runs and hours it takes to get from a fresh
save to ring 6, and how that journey feels. The owner's order:

1. **F1, done:** Guard Pup pack rest, Seeker Eye for the bot, the run
   log in the game (Settings > Records > COPY), the 0.5.0 baseline APK.
2. **F2, done:** the career simulator (this document).
3. **F3, done (0.5.1):** the economy pass. Lantern and ring gold, tuned
   against the career sim.
4. **F4, done (0.6.0):** the new enemies, the elite modifiers, the ring
   twists, treasure balls and cursed gates, with a rough combat tune
   (docs/THREATS_PLAN.md), and better pay for lost runs. The art is a
   placeholder until Astra's arrives (docs/THREATS_ART.md).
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
- **Cost:** about 20 s of wall time per run on one core (measured, with
  `--fixed-fps 60`). Today's careers take about 25 minutes. After F5 one
  should be about 200 runs, a little over an hour, so 10 careers on 4
  cores take about 3 hours.
- **When they run:**
  - before F3, as the before picture and to check the model (B1, done);
  - after F3, as a spot check of the new prices;
  - at the end of F5, as the final check.

## F2b: the fast model (for the bulk)

Real careers are too slow to tune prices with (about 25 minutes each).
`tools/career_model.py` plays 1,000 in a few seconds. It splits the
journey in two:

- **The economy side** comes from the game itself. `tools/dump_economy.gd`
  writes the prices, caps and rules to JSON, so the model can't drift
  from the code. The model spends as the bot does, by the same three
  policies: Lantern, buildings, hero levels, statues (opened by deeds),
  Glow and gear merges (from simulated drops).
- **The combat side** is one curve per ring and run type: the chance to
  win at f, the share of the ring's upgrades owned (F3 defines f). Two
  curves exist: the targets, and today's combat
  (`tools/curves/measured_0.5.0.json`, from the B1 careers and the fixed
  cells).
- **Gold and play time** are drawn from real career rows of the same
  ring, run type and result, moved to the current ring multiplier.

**Checked against the real careers**, on today's combat:
- Guided careers take a median of 88 runs in the model. The real ones
  took 71–87 (Fern: 132).
- Cheapest-first takes 1.16× guided in the model, about 1.2× for real.
- Statue levels at runs 5, 10, 20, 40 and 60 are 2, 4, 8, 10 and 12 in
  the model; the real careers had 2, 3, 8, 8–10 and 12.

F4 changes the combat, so F5 measures the curves again.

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

## Baseline (batch B1, version 0.5.0)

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

## F3: the economy (done, 0.5.1)

**What changed in the game:**

| | 0.5.0 | 0.5.1 |
|---|---|---|
| Raising the Lantern to level 3 | 1,500 gold | 2,500 gold |
| Run gold in ring 5 | ×2.0 | ×2.25 |
| Run gold in ring 6 | ×2.25 | ×2.75 |
| Lantern steps from ring 6 on | gold, buildings, Shards, sometimes a Warden win | gold and buildings only |

Run gold still grows by 25% a ring up to ring 4, and now by 50% a ring
from ring 5 on (`AREA_GOLD_LATE_RING`).

**What it gives** (the model on the target win rates, 1,000 careers):

| Measure | Target | 0.5.0 prices | 0.5.1 prices |
|---|---|---|---|
| Runs in rings 1–6 | 15–20, 20–25, 25–35, 35–45, 45–60, 15–25 | 21, 20, 24, 38, 62, 33 | 22, 19, 23, 39, 58, 27 |
| Runs in all | 155–210 | 207 (p90 248) | 197 (p90 226) |
| Hours to rings 2–6 | 4–7, 8–13, 15–22, 25–35, 40–60 | 3, 7, 13, 24, 42 | 4, 7, 13, 24, 41 |
| Runs before Lantern 3 | 6–10 | 5 | 6 |
| Runs before the first buy, p90 | at most 2 | 1 | 1 |
| Longest dry streak, p90 | at most 5 | 5 | 4 |
| Ring 6 runs when entered below Lantern 10 | — | 56 (p90 156) | 52 (p90 86) |

Rings 1 and 6 stay two runs over their targets and rings 2–3 one or two
under. The targets are starting guesses, so that is close enough until
F5 sets the real win rates.

**Changed in 0.7.0:** lost runs pay more since 0.6.0, so Lantern 3 came
after 4 runs again. It costs 4,000 gold now (was 2,500), which gives 6, and
Lantern 4 costs 4,500 (was 3,000), because each step has to cost more than
the last. Neither changes the length of the whole journey.

The other ways to play stay in range too: patient 199 runs,
cheapest-first and hero-levels-first 212 (1.08× guided, inside the 1.5×
bar), win odds 1.4× easier 174, 1.4× harder 219. On today's easy combat
the median is 88, so the length of the journey now waits on F5's
combat, not on prices.

**Three real careers on the new prices agree with the model** (batch
B6: two heroes guided, one cheapest-first; average bot, today's combat).
They reached the first ring 6 win after 90, 82 and 83 runs, 21 to 23
hours; the model says 88 on today's combat. Lantern 3 came at run 3, 2
and 5, no career had more than two dry runs in a row, and none ever went
two early runs without a buy. Their Eclipse tries (9–32 in ring 4, 13–22
in ring 5) are the slow part, and that is F5's to fix. All three won
ring 6 at Lantern 8 or 9 within seven runs, so none needed the ring 6
Lantern rule below; only the model has tested it so far.

**The prices should survive F5, if a loss still pays the same.** Today
the median loss reaches wave 14 or 15 in every ring, whatever its win
rate, so a ring's gold per loss is steady. F5's harder combat will end
losses earlier, and defeat gold then rises to make up for it (below).

**Lost runs pay more, and quitting less (0.6.0).** The owner approved
better rewards for failed runs. They could not go in alone: a run's gold
counted the balls it started with, so starting a run and quitting in wave
1, over and over, paid 1.1 to 2.9 times as much a minute as playing. The
rule now (`src/balance.gd`, `src/run_pay.gd`):
- **Only balls won in the run count**, not the ones it started with.
  That holds for wins too, which costs them about 1%.
- **A fall pays** 12 gold a wave, plus r × the square root of the balls
  won, plus up to 150 for the share of the boss's health taken. r climbs
  from 12 to 17 over the first ten cleared waves (it was 14).
- **Quitting pays** 20% of that, and 8% more for each cleared wave, so all
  of it after ten. Gold found on the way is always paid in full. The pause
  screen says what quitting pays right now.
- The ring's and the Town's multipliers apply on top, as before, and the
  end screen shows where the gold came from.

Measured on 320 normal runs at the fixed cells of rings 2 to 5, with 12
seconds of menus between runs:

| | 0.5.1 | Now |
|---|---|---|
| Gold of an honest loss | 100% | 116–128% on average, 110% at worst |
| Best quitting, against honest play | 1.1–2.9× | 0.7–1.0× |
| Best dying on purpose, against honest play | 0.7–1.8× | 0.7–1.0× |

Where the bot wins under half its runs (rings 3 and 5 straight from the
last ring's caps), ending early still pays 1.25 to 1.45 times as much as
playing on, down from 2.6 to 2.9.

In the career model this moves the first ring 6 win from run 87 to 83 on
today's combat, and from 198 to 170 on the target curve (target 155–210).
F5's harder combat ends losses earlier, so F5 sets the last value of r:
the gold per lost normal run was 1,000, 1,080, 1,710, 1,970, 2,320 and
2,880 in rings 1–6 (the B1 averages at 0.5.1's multipliers).

**Tried and left alone:**
- **The Lantern's Shards.** Halving them barely helps: the relative
  misses against the targets add up to 0.89, against 0.94 at 0.5.0's
  prices and about 0.45 for the change above.
- **Hero level prices, and cheaper Lantern steps to 9 and 10:** less
  gain than ring gold.
- **A Shard for an Eclipse loss that reaches its boss** (once held for
  the owner; closed, no). Over three seeds it moved the median by at
  most 3 runs and the dry streak not at all.

An earlier direction (half the Shards, Lantern steps at 0.6×, defeat
gold 1.3×, dearer hero levels) came from a model without statues, Glow
and merges. It showed dry streaks of about 30 runs that real careers
don't have, so it was dropped.

**The ring 6 Lantern rule (settled).** A clear wipes Shards and Warden
wins. A career that cleared ring 5 below Lantern 10 could raise it only
after beating ring 6's Warden, which it was too weak to do. From ring 6
on the steps therefore ask only for gold and building levels
(`TownS.catch_up_ring`), and the Lantern panel says so. Clearing ring 5
early still costs about 25 runs.

**Ring 6's progression (settled, the owner):** hero levels and gear
only. The Town is finished in ring 5 (the Lantern tops out at 10).

### How it was tuned

**f** is how much of a ring's upgrades a career owns: 0 at the last
ring's caps with no hero levels, 1 at this ring's caps with hero level
15, below 0 when it is behind the last ring's caps. It is weighted by
gold (the Lantern steps, the building levels and the hero levels). Below
0 the shortfall is measured against the last ring's upgrades: f = −1 is
the last ring's whole sink behind, hero levels included. **f is always
counted at 0.5.0's prices** (`tools/curves/economy_0.5.0.json`), so a
price change never moves a win rate by itself.

**The win curves** (the model's default, `TARGET` in
`tools/career_model.py`):
- **Normal runs** rise in a straight line from the first-attempt target
  at f = 0 to the at-caps target at f = 1, and keep falling below f = 0
  (4% at f = −1 in rings 2–5). A career that clears a ring by luck
  below its caps enters the next ring behind and pays for it there.
- **The Eclipse is convex with a small floor:** 0% at f = −1, 1.5% at
  0, 10% at ½, 22% at ¾, 42.5% at 1. The floor stays above zero, so an
  exceptional build can still win early.
- **No gate** on the Eclipse: it stays open after the third Warden
  win. The falling curve and the nudge do the gate's job more softly.

**The Eclipse ceiling:** at the ring's caps it should win 35–50%, and
the p90 of tries made there (f ≥ 0.9) stays at most 6, over the careers
that tried there. An eager player makes more tries below the caps by
choice while building; those are reported, and the dry streak guards
the frustration.

**The nudge** (done): the Eclipse confirm shows the next Lantern step,
what is still to go, and, when Shards are short, that they come from
beating this ring's Warden. The Town's Lantern panel says the same.

**Dry streaks (the frustration gate):** a dry run neither wins nor pays
for anything bought before the next run: a Lantern step, a building
level, a hero level, Glow, a statue or a merge. Gear drops don't count
(nearly every loss drops a 1-star piece). The longest dry streak should
have a p90 of at most 5. The Town-only streak (no win, no Lantern step
or building level) is reported as a guide to step size, not a gate:
losses alone make it long.

**What the re-run careers taught the bot:**
- It plays a normal run while the next Lantern step lacks Shards.
- Once the Eclipse is open, it saves for the whole Lantern step after a
  lost try or while Shards are short.
- It buys hero levels right after buildings, and keeps a third of each
  run's gold free while saving (what is left carries over). Before that,
  c01 made 29 Eclipse tries in ring 4 at hero level 2.
- With these, cheapest-first takes 86 and 104 runs, about 1.2–1.3×
  guided. B1's 1.6–1.9× was Shard starvation, not poor buying. The bar
  is checked again on the final combat (validation careers 6–7).

## F4 and F5 in brief

- **F4, new threats.** The list as it was approved (docs/THREATS_PLAN.md
  has the settled design: the Magnet now comes in ring 4, for one):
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

  - Treasure balls join the Sieve.
  - Astra draws every sprite and effect.
  - How each one works is in docs/THREATS_PLAN.md, agreed with the
    reviewer before it is built.
- **F5, the final tune:** combat constants against the win-rate cells and
  the career measures, then the 10 validation careers, then the APK. See
  "F5: the final tune" at the end of this file.

**Fixed cells on 0.5.0's combat** (average bot, 32 seeds; Lantern and
buildings at the level shown):

| Run | Ring | Lantern | Hero level | f | Wins |
|---|---|---|---|---|---|
| Normal | 2 | 3 | 0 | 0 | 50% |
| | 2 | 4 | 7 | 0.30 | 84% |
| | 2 | 5 | 15 | 1 | 97% |
| | 3 | 3 | 0 | −0.54 | 9% |
| | 3 | 4 | 7 | −0.25 | 56% |
| | 3 | 5 | 15 | 0.28 | 97% |
| | 4 | 7 | 0 | 0 | 69% |
| | 4 | 8 | 7 | 0.40 | 97% |
| | 4 | 9 | 15 | 1 | 94% |
| | 5 | 7 | 0 | −0.84 | 41% |
| | 5 | 8 | 7 | −0.44 | 66% |
| | 5 | 9 | 15 | 0.18 | 88% |
| Eclipse | 2 | 3 | 0 | 0 | 3% |
| | 2 | 4 | 7 | 0.30 | 22% |
| | 2 | 5 | 15 | 1 | 72% |
| | 3 | 7 | 15 | 1 | 53% |
| | 4 | 7 | 0 | 0 | 9% |
| | 4 | 8 | 7 | 0.40 | 25% |
| | 4 | 9 | 15 | 1 | 50% |
| | 5 | 10 | 15 | 1 | 3% |

**Not in phase F:**
- Prestige, which stays on the post-launch roadmap.
- The cut list: Stalker, Burrower, Blinking and Summoner modifiers,
  jackpot and destructible gates, bank-or-gamble, the mastery tracks,
  and the full monster journal (a small bestiary later). Warden or
  shaman and the necromancer are for later.

## F5: the final tune (0.7.0, then 0.7.1)

**What was wrong at 0.6.0** (average bot, threats on, 8 to 12 seeds a cell):
58 to 92% wins on entering a ring (target 10–20%) and 83 to 100% at its caps
(target 45–65%). The Eclipse fell from 88% in ring 1 to 12% in ring 5.

**The lever is damage.** Each was tried alone: harder hits, more health,
faster fire, more elites. Only harder hits made the game harder without
longer fights; more health punished strong builds, and the other two did
almost nothing.

**How the numbers were found.** One logistic model was fitted to every run
of every version tried (1,338 in the end): a constant per cell, plus slopes
for damage and enemy health. It then gave the numbers for each ring, the
career model checked the length of the journey, and the next version was
measured.

**What changed:**
- `ENEMY_DMG_SCALE`, `AREA_HP` and `AREA_DMG`: every ring has its own
  numbers (table in docs/MENU_PLAN.md, "Ring difficulty").
- `MEGA_BOSS_HP`: the Eclipse has 3 Wardens' health in ring 1, then 2.5,
  1.8, and 1.6 from ring 4 on (was 5 everywhere). It never shrinks from ring
  to ring.
- No single blast takes more than 40% of the health a hero enters a ring
  with, outside a frenzy: Detonant, Volatile, molten ground and Nightfall
  got lower base damage.
- Hero levels go on to 30 in ring 6, at 5% a level, so the Long Night has
  something to climb.
- Lantern 3 and 4 cost more (see F3).

**Tried and left out:** slower enemy growth after wave 14 (no effect in the
model), a 1.5 times price for hero levels in ring 6 (3 more runs, one more
rule to learn).

**Accepted misses:** at full upgrades ring 1 is always won (its Eclipse is
the test by then) and ring 2 about 85%. Ring 2's entry sits near 8%. No
single number fixes both of ring 2's ends.

**What the ten careers on 0.7.0 said.** Nine beat ring 6, after a median of
132 runs and 17.7 hours; the careless bot stopped at 400 runs in ring 5.
- The Eclipse was a wall: the worst career needed 9, 24, 52, 38 and 81 tries
  in rings 1 to 5. At full upgrades the average bots won 8 of 56.
- Town 3 came after a median of 7.5 runs, so its price stays.
- Corrupted waves were cleared in time 43 of 60 times (72%, goal 35–60%).
  To be read again from the next careers.
- Only the careless bot took pacts, so they are still unjudged.

## F5, second round (0.7.1)

- **Dawnlight** (`src/dawnlight.gd`): every Eclipse lost at wave 10 or later
  leaves a light, at most 8: +5% damage and 5% less damage taken each, in
  this ring's Eclipse only. Gone when the ring is cleared.
- **A softer second half** (`BalanceS.MEGA_EASE`): from wave 10 on an Eclipse
  hits for 75% in rings 3, 4 and 6 and later, 60% in ring 5, the boss too.
  Easing the waves alone did next to nothing.
- **A frenzy always ends:** nothing hatches or regenerates in it, and from
  its third minute its damage grows by 10% every 30 s. One run had been in
  the same frenzy for 50 minutes.
- **Rings 6 and later are checkpoints** (the owner): hero levels stay. Rings
  1 to 5 go on wiping them (the owner agreed): the first 15 levels, about
  20,400 gold, are each new ring's climb.
- **Lob Shell** keeps its -20% fire rate, but its own burst no longer hurts
  you. On 20 paired seeds in rings 2 and 3 it won 60 and 50% with the
  self-damage, 95 and 85% without; no Lob at all, 80 and 80%. With Boomerang
  12% became 88% (8 seeds). With Orbit Ring the kiting bot still loses every
  time, in wave 5 instead of wave 2.

Eclipse wins at each ring's caps, all seven heroes, 28 runs a cell:

| Ring | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| 0.7.0 | – | – | 32% | 11% | 0% | – |
| 0.7.1, no lights | 25% | 32% | 50% | 36% | 29% | 46% |
| 0.7.1, 4 lights | – | – | – | 61% | 67% | – |

**What the ten careers on 0.7.1 said** (batch B8, same heroes, bots and
policies as on 0.7.0):

| | 0.7.0 | 0.7.1 |
|---|---|---|
| Beat ring 6 | 9 of 10 | 10 of 10 |
| Most Eclipse tries, rings 1–5, without the careless bot | 9, 12, 19, 38, 42 | 6, 6, 7, 7, 5 |
| Most Eclipse tries, rings 1–5, all ten | 9, 24, 52, 38, 81 | 6, 6, 13, 7, 10 |
| Runs to the first ring 6 win, median | 132 | 106 |
| Hours, median | 17.7 | 15.7 |
| Runs before Town 3, median | 7.5 | 7 |
| Corrupted waves in time | 43 of 60 (72%) | 57 of 93 (61%) |

- **Dawnlight does its job.** Eclipse wins by lights held, nine careers:
  7 of 45 with none, 8 of 38 with one, 11 of 30 with two, 9 of 19 with three,
  10 of 17 with four or more.
- **The journey is much shorter than its goal**, from the first ring on:

  | Median | Goal | 0.7.1 |
  |---|---|---|
  | First ring 1 boss win | run 8–15 | run 5.5 |
  | Hours to ring 2 | 4–7 | 1.5 |
  | Hours to ring 4 | 15–22 | 7.1 |
  | Hours to the first ring 6 win | 40–60 | 15.7 |
  | Runs to the first ring 6 win | 155–210 | 106 |

  All ten bots try the Eclipse as soon as it opens, and a person takes longer
  per run than a bot. Prices are not the lever: on these win rates the career
  model gives 137 runs, 132 with a quarter less gold everywhere and 147 with
  1.5 times the Shards. Players leave a ring before its Town is full; one who
  fills it first takes about 175. The owner plays it before anything changes.
  First lever to test then: the wins needed before the Eclipse opens (3).
- **Corrupted waves stay as they are:** 61% on 93 waves can't be told from
  60%. To be read again from people's runs.
- Only the careless bot took pacts again, so they are still unjudged.
