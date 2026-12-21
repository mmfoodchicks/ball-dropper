# Implementation Notes

How the [game design document](GAME_DESIGN.md) maps onto the Godot 4
prototype, plus the interpretation calls made where the GDD leaves room.
All numbers quoted here live in `src/balance.gd` — that file is the single
tuning surface.

## GDD → code map

| GDD system | Where | Status |
|---|---|---|
| Core loop state machine | `src/main.gd` | ✅ title → combat … (waves 5/10/14: Sieve → shop) → boss (15) → victory/defeat → meta |
| Scrolling arena | `src/combat/arena.gd`, `terrain.gd`, `floor.gd` | 2,400 × 3,360 world with shared collision and navigation geometry |
| Move / aim / auto-aim / auto-fire | `src/ui/joystick.gd`, `src/combat/hero.gd` | ✅ dynamic sticks: the first finger anywhere moves (one-handed with either thumb; the GDD said left thumb only), a second finger aims; auto-aim + auto-fire when no aim finger; keyboard fallback |
| Player stats (HP/dmg/fire rate/speed/crit) | `src/run_state.gd` | ✅ plus pierce, projectiles, crit damage, damage taken, regen |
| Peons (swarm, no drops) | `src/combat/enemy.gd` | ✅ separation-steered chasers |
| Elites drop wave-scaled balls | `src/combat/enemy.gd` (`brute`, `spitter`) | ✅ charger + ranged kiter archetypes, gold carrier ring |
| Ground pickups | `src/combat/pickups.gd` | Landing animation, proximity collection and unbanked total |
| Scarce balls, skill-weighted | `Balance.elite_ball_drop`, `Balance.clean_clear_bonus` | ✅ elites pay `3+2w`; a clean wave clear pays up to `10+8w` (×1.5 when flawless), shrinking to 0 at 25% max HP lost that wave, so clean play out-earns the guaranteed drops; balls still on the ground at a regular wave's end are banked before the shop; boss drops 300. Banks stay in the hundreds (was 20k+); asserted in smoke tests |
| Boss on the final wave: phases + hazards | `src/combat/boss.gd`, `hazard.gd` | ✅ 3 HP-gated phases: rings/fans → charges + summons → spiral + burn zones; 18,000 HP × area scale; summons use wave-8 stats; mega mode (the Eclipse) ×5 HP, 30% bigger, ~20% faster attacks, denser rings, 5-shot fans, more summons |
| The Sieve after waves 5, 10 and 14 | `Balance.dropper_waves`, `RunState.dropper_waves` | ✅ mega run: 5, 10, 15 and 19; each throws only the balls earned since the last (docs/SIEVE_PLAN.md) |
| Choose exact drop position (tap/drag) | `src/dropper/dropper.gd` | ✅ hold to pour, lift to wait (10 s a Sieve), drag to steer mid-pour |
| Fixed route boards | `src/dropper/boards.json` from `tools/make_boards.gd` | ✅ 51 layouts plus mirrors: lanes, hoppers, moving bars, spinners, bumpers, jump pads, one-way teleports; checked in the game's own physics |
| Gates rolled per visit | `board_gen.gd` `place_gates` | ✅ multipliers never run out (once per ball, a pad resets); adds run out; subtracts count 5–35 balls then switch off; "?" rolls once; moving multipliers and subtracts |
| Fairness | `tools/make_boards.gd`, `tests/payouts.gd` | ✅ every lane reached (15–70% of balls), no stuck balls, outlier boards dropped by measured payouts; anti-stuck nudges in play |
| Autoplay Sieve player | `src/dropper/sieve_bot.gd` | ✅ careless, average and skilled, with a person's limits (docs/SIEVE_PLAN.md section 7) |
| Upgrade shop after each Sieve | `src/upgrades.gd`, `src/ui/screens.gd`, `src/main.gd` | ✅ upgrades cost balls (`10 + 10×bought`, no purchase cap); 3 offered per shop, buy any number; 35 upgrades across the 5 GDD categories ("Wider Choice" unlock makes it 4), plus 16 hidden positive/negative synergy pairs (`UpgradePool.SYNERGIES`) revealed only after committing |
| New biomes (GDD future idea) | `Balance.BIOMES`, `Balance.ENEMY_KINDS`, `arena.gd` | ✅ 3 biomes shuffled per run (one per 5-wave segment): arena tint + per-biome rosters over 15 data-driven enemy kinds with 11 behavior archetypes |
| Reroll costs balls, escalating | `Balance.reroll_cost` | ✅ `3 + wave` base, ×2 per reroll within a shop; the bot rerolls while it can still buy |
| 15 waves, difficulty per wave | `Balance` wave formulas | ✅ counts + speed scale per wave; enemy HP compounds ×1.24 (elites) / ×1.22 (others) per wave so it keeps pace with multiplicative upgrades; no free hero growth |
| Campaign: areas, mega run, area wipe (owner request) | `Balance` campaign section, `src/autoload/meta.gd`, `src/main.gd` | ✅ 3 boss wins in an area unlock the 20-wave MEGA RUN vs the Eclipse; a confirmation screen warns first; beating him clears the area: gold, Shards, hero levels and feature unlocks wipe (the Town, gear and unlocked characters stay), the next area's enemies are tougher (`Balance.area_hp_mult`), and each cleared area adds +25% gold forever (+50% from ring 5) |
| Story (owner request) | `src/story.gd`, `docs/STORY.md`, story screen in `src/ui/screens.gd` | ✅ The Orbfall: Wicks, the Lamplighter, Wardens and the Eclipse. The Lantern relighting fallen Wicks explains runs; the ring toll explains the area wipe; one memory per boss shard drip-feeds the mystery (16, then endless); Lamplighter lines react to how a run ended; each hero has a motive. Research and sources in docs/STORY.md |
| Victory rewards: gold, materials, performance | `src/main.gd` `_on_boss_defeated` | ✅ waves + boss + 1.2 gold per ball earned (bank + balls spent in the shop) + HP-based performance bonus; 3 materials (+1 for keeping HP ≥50% through the boss) |
| Meta: gold upgrades / material unlocks | `src/autoload/meta.gd` | ✅ 6 stat tracks; unlocks: guaranteed ??? gate, 4th upgrade option, character BLITZ |
| New playable characters | `Balance.CHARACTERS` | ✅ RANGER, EMBER and FERN start unlocked. BLITZ, BASTION, JINX and VOLT cost materials |
| Strong audio/visual feedback | `src/autoload/sfx.gd`, `src/fx/fx.gd` | ✅ procedural SFX, floaters, bursts, shake, gate flashes |
| Daily seeds / leaderboards | — | ⏳ future |

## Interpretation calls (flagged in README too)

- **A ball-priced upgrade shop opens after each Sieve** (the owner: a shop
  every wave interrupted play). Upgrades used to be two free picks per run while balls
  piled up into the tens of thousands; now balls are scarce and spending
  them on upgrades competes with saving them to multiply on the dropper.
  There is no purchase cap: linear price growth means extra balls from good
  play (clean clears, good drops) become more upgrades. Total cost is
  quadratic, so upgrades grow with the square root of balls earned:
  slower than proportional, but far less compressed than a geometric curve.
- **End-of-run gold counts balls earned** (bank + balls spent in the shop),
  so buying upgrades never shrinks meta progress. Defeat pays `wave×12` +
  0.5 gold per ball earned; victory 1.2 per ball plus fixed bonuses.
- **Boss balls are not thrown:** the last Sieve comes before the boss, and
  boss balls convert at victory; boss-specific boards are listed as future
  expansion in the GDD.
- **Elites exist from wave 1** so the player can begin collecting immediately.

## The chunking model (large banks, mobile-safe)

Simulating 20k rigid bodies isn't viable on phones. The Sieve drops at most
`DROP_MAX_VISIBLE = 150` balls, each carrying an equal share of the throw,
and keeps at most `MAX_SIM_BALLS = 600` on screen; past that, copies ride
inside the ball that made them.

- A multiplier xN adds N-1 copies of the ball, each with its value.
- Subtract counters count dropped balls: a `-15` gate takes 15 dropped
  balls' worth, then switches off.

Physics is a bespoke circle-vs-segment integrator (`board_gen.gd`) rather
than Godot physics: deterministic, headless-testable, and ~100× cheaper
than RigidBody2D for this shape of problem.

## Economy reference (defaults)

| Knob | Value |
|---|---|
| Elite drop | `(8 + 2w) · w^1.15 · bounty` → w1 ≈ 10, w5 ≈ 114, w10 ≈ 396, w14 ≈ 750 |
| Elites per wave | `1 + floor((w-1)/3)`, cap 6 |
| Boss ball drop | 300 |
| Upgrade price | `10 + 10 × upgrades bought this run` |
| Reroll | `3 + wave`, ×2 each within a shop |
| Victory gold | `180 + 300 + 10%·bank·(1+golden touch) + up to 200 performance` |
| Defeat gold | `12·wave + 5%·bank` |
| Meta costs | 80–120 gold base, ×1.5–1.6 per level; unlocks 3/5/8 materials |

A starting hero gains 10% of base damage and 7% of base fire rate per wave
after the first, multiplied by upgrade bonuses. This keeps the run close to
the 3–5 minute target across the three biomes. Multiplier chains can produce
large payouts. Human difficulty and economy tuning still need device sessions.

The wave 10 offer excludes perks that require another board. Hoarder and
Golden Touch remain useful. Three synergy pairs now work before the boss.
Lucky Gates plus Golden Touch increases conversion gold, Heavy Balls plus
Ricochet slows shots, and Magnet Gates plus Kinetic Shield extends recharge.
Fresh autoplay runs use a separate save.

## Verification story

- `tests/smoke.gd` (headless, no rendering): balance scaling targets, 40
  generated boards × option combos hold every invariant + pass solvability
  validation, seed determinism, wall containment, V-trap escape, upgrade
  pool integrity, meta save roundtrip.
- `--autoplay --god --turbo --quit-on-end` plays a real full run through the
  actual game scenes with a kiting bot and exits 0 only after victory flow +
  meta rewards complete.
- `gdparse`/`gdlint`/`gdformat` clean (config in `.gdlintrc`).
- CI: `.github/workflows/verify.yml` runs all of the above on every push.

- `tests/playtest.tscn` covers panel placement, simulated touch and button input,
  pause, retry, shop persistence, hero atlases, special abilities, the dropper,
  rerolls and a boss death inside an active hazard.

Remaining device checks are listed in the README. This build focuses on
offline single-player. Ads, multiplayer and online saves are outside this build.
