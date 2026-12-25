# Who Broke the Sun? Game Design Document

> Title: **Who Broke the Sun?** (until 0.7.1: Orbfall Arena)

| | |
|---|---|
| **Platform** | Mobile (iOS / Android) |
| **Orientation** | Portrait or Landscape (recommended: Portrait for one-hand play) |
| **Genre** | Top-Down Roguelite · Wave-Based Arena Combat · Physics-Based Dropper / Multiplier System |
| **Target session length** | 3–5 minutes per run, designed for fast repeatable sessions |

## Core Fantasy

Fight through escalating enemy waves, collect large quantities of balls as currency, then strategically drop them into a physics-based multiplier board to increase rewards before choosing powerful upgrades and pushing deeper into harder encounters.

## Core Game Loop

1. Combat Phase (Waves)
2. Ball Dropper Phase, the Sieve (after waves 5, 10 and 14)
3. Upgrade Shop (after each Sieve)
4. Repeat with Increased Difficulty
5. Boss Fight (Wave 15)
6. Meta Progression & Restart

---

## Combat Phase

### Arena

- Each five-wave biome has a 2,400 × 3,360 scrolling arena.
- The view follows the hero. Crates and barricades stop both movement and shots.
- Enemies navigate around cover. Red arrows point to off-screen threats.
- Enemy density increases over time

### Player Controls (Mobile)

- **Left thumb:** movement joystick
- **Right thumb:** aim direction or auto-aim
- Optional auto-fire for accessibility

### Player Stats

- Health
- Damage
- Fire Rate
- Movement Speed
- Critical Chance / Effects

### Enemy Types

**Peons**

- Spawn in large numbers
- Low health
- Do not drop balls
- Provide pressure and crowd-control challenges

**Elites**

- Fewer per wave
- Higher health and threat
- Drop balls on death
- Ball drop amount scales with wave number

**Boss (Wave 15)**

- High health
- Multiple attack phases
- Arena hazards
- Drops large rewards on defeat

---

## Ball Economy

### Ball Collection

- Elites and the boss scatter gold balls. Each visible pickup carries a share of the drop.
- Move within 44 pixels after the balls land to bank their value. The gold arrow points to nearby off-screen drops.
- Uncollected balls persist through the biome. After waves 5, 10 and 15, collect them or choose to leave the remaining amount behind.

### Scaling

- Early waves: dozens of balls
- Mid waves: hundreds
- Late waves: thousands+

---

## Dropper Phase: the Sieve (after waves 5, 10 and 14)

The full design and the owner's decisions are in
[SIEVE_PLAN.md](SIEVE_PLAN.md).

### Player Interaction

- Each Sieve throws only the balls earned since the last one
- Tap or drag horizontally to aim, then DROP
- Hold the board to pour and drag to steer; lift to wait (up to 10
  seconds a Sieve), for example until a moving multiplier comes back

### Boards

- About 50 fixed layouts, each also mirrored, picked at random and never
  the same one twice in a run
- Few pegs: lanes, bars and hoppers lead somewhere, so the player picks a
  path and works out which one gives more balls
- Moving parts: sliding bars, spinners and drifting bumpers
- Jump pads and one-way teleports sit at fixed places on some boards

### Gates

The gate slots are fixed on each board; what is in them is rolled each
visit.

- **Multipliers** (x2 to x5) never run out. Each ball passes each
  multiplier once; a jump pad resets that.
- **Adds** give balls and run out after a few uses.
- **Subtracts** start at 5 balls and grow to 35 over the campaign. They
  take balls until the counter reaches 0, then switch off.
- **"?"** is one of those, rolled once and hidden until a ball hits it.
- **Moving gates** slide across the open field: a multiplier to chase or a
  subtract (a bigger one) to dodge.
- There are no dividers. A Sieve pays at most x12 its throw (jackpot).

### Fairness Rules

- Every board is checked in the game's own physics: every lane is
  reached, no lane is starved or takes most of the balls, and no ball can
  get stuck
- Boards that pay too much for a good aim are left out

---

## Upgrade Phase

### Upgrade Selection

- The shop opens after each Sieve, not after regular waves
- Player is offered 3 random upgrades (4 with Wider Choice)
- Upgrades cost balls; buy any number, and each one raises the next price

### Reroll System

- Rerolling costs balls
- Cost doubles with each reroll in a shop
- Rerolls are optional and strategic

### Upgrade Categories

- Weapon modifications
- Passive stat boosts
- Utility abilities
- Dropper modifiers
- Synergy-based upgrades

---

## Progression Structure

### Waves

- 15 waves per run
- Difficulty increases every wave
- Sieve after waves 5, 10 and 14 (the 20-wave mega run: 5, 10, 15 and 19)
- Boss encounter at wave 15; the boss enrages after 3 minutes

---

## Boss Phase

### Boss Design

- Large health pool
- Multiple mechanics
- Forces movement mastery and positioning

### Victory Rewards

- Gold
- Upgrade materials
- Performance-based bonuses

---

## Meta Progression

### Persistent Currencies

- **Gold:** core permanent upgrades
- **Materials:** high-tier unlocks

### Permanent Upgrades

- Base stat increases
- Starting bonuses
- New dropper mechanics
- New gate types
- New playable characters

---

## Retention & Scale

### Why the System Works

- Extremely high numbers feel satisfying
- Player agency in drop placement
- Risk vs reward decisions every run
- Short sessions encourage replay
- Strong visual and audio feedback

### Future Expansion Ideas

- New biomes with unique dropper rules
- Boss-specific dropper boards
- Daily seeded runs
- Challenge modifiers
- Leaderboards or async competition
