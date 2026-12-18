# Playtest 2: plan

The owner played the build from d9e4df0 and sent eight points. This plan
covers all of them. Points 6 and 7 (the Sieve controls) and point 4 (shop
refill) are small and already built (d9abf71). The rest waits for Fable's
agreement.

The owner's words, in short:

1. "I like it so far."
2. "We need to make it more difficult. There needs to be a timer: if you
   don't beat the wave within a time frame it starts the next wave,
   including the elites. 1–5 but doesn't go to 6 (Sieve), 6–10 but doesn't
   go to 11 (Sieve), 11–14, (Sieve), (boss). I was just able to run
   backwards and dodge and get through it all. If I have to watch behind
   me if I take too long it gets immensely harder."
3. "The ball and gold economy is atrocious. The number you get isn't an
   issue, it's the scaling after purchases." Two 4× multipliers in a row
   gave about 9,000 balls and "like 15 pages" of upgrades. One run gave
   9,000 gold: "I fully leveled my town, and fully leveled up every
   character. Where's the fun in that?"
4. "We shouldn't punish players for buying every upgrade. If they purchase
   an upgrade it should reload with a new one automatically. It's only when
   they see ones they don't want they have to reroll."
5. "I don't like the idea of having built-in synergies and buffs. Players
   need to discover it." The examples are the Binding of Isaac's: an item
   that grows with each copy until it becomes something new, and Ipecac,
   which is great alone, unkillable with Pyromaniac and a disaster with Soy
   Milk. "We shouldn't punish the player for buying items they think are
   good, they need to discover: oh, maybe I don't buy these two buffs
   because it's going to wreck my run. Everything we have is just fire
   rate, protection and health. I can't think of any negatives to just
   buying everything."
6. "On the Sieve drop players shouldn't have to hold down the drop button.
   If they hit drop let it fly, all of them."
7. "I would put the arrow where I want the balls to drop, then once I hit
   drop it would rubberband the dropper back to the middle."
8. "Do an overhaul on the purchases: make icons for each purchase, drop the
   synergy tag and make players discover stuff on their own. Research other
   roguelite games and see how they do the item stuff, but don't 1:1 copy
   other games."

## 1. Done already (d9abf71)

- **One DROP pours everything.** Hold-to-pour and its 10 s of waiting are
  gone. Dragging still steers the pour. The skilled Sieve bot loses its
  lift-and-wait; it still leads moving multipliers.
- **The rubber band was a bug.** The DROP button sits in the middle of the
  screen, and the press that tapped it also reached the board, which set
  the aim to the press: the middle. Presses that start on the button no
  longer aim.
- **A bought card is replaced in place** by a card not already on show (and
  not the one just bought). Rerolling is for cards the player does not
  want.
- The research suggested leaving bought slots empty (Brotato does), but
  the owner asked for refills, so refills stay.

## 2. The wave clock

- **The rule.** Every regular wave has a clock. When it runs out before the
  wave is cleared, the next wave starts on top of it: banner-free, its full
  spawn list (elites included) from the screen edges all around, so the
  player has to watch behind them. Its clock then starts.
- **Blocks.** The clock never pushes past the last wave before a Sieve: 5,
  10 and 14 (and 15 and 19 in the mega run). On those waves it is hidden
  and the HUD says "SIEVE NEXT". The boss has no clock; its enrage already
  does that job.
- **Stacking is the penalty.** An overrun wave is never "cleared" on its
  own, so it loses its clear heal (15%) and its clean-clear bonus. A slow
  player can end up with three waves on screen at once. The alive cap (30)
  still holds; the rest of the queue waits.
- **Length.** It is set by the wave's size, so big waves get more time:
  `WAVE_CLOCK_BASE + WAVE_CLOCK_PER_ENEMY × enemies`, starting at 10 s +
  1.0 s per enemy: 17 s for wave 1, 24 s for wave 5, 33 s for wave 10,
  40 s for wave 14.
  - The last gate's average bot (which kites like the owner) clears in
    median 7 s, 25 s, 35 s and 30–40 s at those waves, so these starting
    numbers would overrun about half the late waves.
  - The gate tunes the two numbers, aiming for the average bot to overrun
    20–35% of waves at ring 1 entry.
- **HUD.** A thin bar under the wave counter. Its last 5 s pulse red, with
  a tick sound. At zero: "WAVE 7 INCOMING" and a sting.
- **Bot.** When its clock drops below 40%, the bot stops backing off and
  closes to firing range, as a player would. Without this the gate would
  measure only kiting.

## 3. Economy

### 3a. Upgrade prices grow by a share, not a step

- Today each purchase adds 8 balls to the next price, so n items cost
  about 4n². Twice the balls buys about 1.4× the items: the owner's
  9,000-ball run bought about 45.
- **New rule:** `price = UPGRADE_BASE_COST × UPGRADE_GROWTH^bought`,
  starting at 12 × 1.18^n. Twice the balls then buys only about 4 more
  items.
- **Targets for the gate:**
  - about 20–24 items in a typical ring 1 run (it buys 32 today);
  - a 2× jackpot adds at most about 5.
  - The items get stronger (section 4), so fewer of them is right.
- **Rerolls** keep their rule: (3 + wave) × 2^r, doubling within a shop and
  resetting at the next.

### 3b. Gold from balls is a square root

- Today every ball earned converts at 1.2 gold (0.5 on a loss), with Sieve
  gains at a third.
  - A median ring 1 win pays 5,353 gold.
  - The whole ring 1 Town to its cap costs about 3,100.
  - A hero's whole level track costs about 10,200.
  - So one win fills the Town, which is what the owner saw.
- **New rule:** `gold from balls = GOLD_BALL_ROOT × √(balls earned)`,
  starting at 30 for a win and 14 for a loss. The Sieve-share discount
  goes, since the root already flattens jackpots. Waves, the boss bonus,
  performance, the Lantern bonus and Glow are unchanged.

  | Balls earned | Gold from balls (win) |
  |---|---|
  | 4,700 (median run) | about 2,060 |
  | 9,000 (the owner's jackpot run) | about 2,850, only 1.4× |

- **Sinks get dearer:**
  - Town buildings and Lantern steps ×2.5 (ring 1 to cap: about 7,800).
  - Hero levels ×2 (full track: about 20,400).
- **Pacing targets** (counting the losses between wins):
  - ring 1 Town to its cap: about 4–5 wins;
  - one hero's track: about 8 wins;
  - no single run worth more than about 1.5 median wins.
- The mega run still opens after 3 wins, so a player who pushes on early
  meets ring 2 with an unfinished Town, which is their call.
- **Check:** a small Python pacing model fed with the gate's gold per win
  and per loss.

## 4. Items: the overhaul

Research (summary in section 7) says the games that make players fear
some combinations do it with rules, not pairs:

- Isaac's shot-changing items settle by one override order and shared
  multipliers.
- Brotato's items carry real minuses.
- Risk of Rain damps chain reactions.

Enter the Gungeon's hand-written pairs (our current model) only ever
reward players, so they make players hunt items, never avoid them.

### 4a. What goes

- The 16 scripted `SYNERGIES` pairs and the "◆ SYNERGY?" hint.
- Category tags on cards.
- Every pure-upside stat bump.

### 4b. A shot in five stages

Every item changes one stage, or a stat with a cost. Interactions then
come from rules that hold for every item.

| Stage | Items (working names) |
|---|---|
| Pattern | Twin Barrel, Fan Choke, Rear Guard |
| Feed | Needle Feed, Cannon Bore, Hair Trigger, Heavy Slug |
| Flight | Lob Shell, Orbit Ring, Boomerang Fins, Seeker Eye, Phase Rounds, Long Barrel, Short Fuse |
| On hit | Blast Caps, Ember Rounds, Frost Rounds, Chain Coil, Splinter, Drill Tip, Ricochet Lining |
| Body | Iron Plating, Blast Plate, Thornhide, Kinetic Ward, Second Wind, Heart Jar, Coal Heart, Static Field, Sprint Boots, Momentum Coil, Anchor |
| Balls | Greed Charm, Lucky Gates, Golden Touch, Ball Magnet, Loaded Dice |
| Grows | Ember Pup, Spark Drone |
| Pacts | Ember Pact, Blood Oath |

That is 41 items, each with its own icon.

**Costs.** Nearly every item pays for its gain, Brotato-style. Examples:

| Item | Gain | Cost |
|---|---|---|
| Needle Feed | fire rate ×2.5 | damage ×0.4, small shots |
| Cannon Bore | damage ×2.6, big slow shots | fire rate ×0.45 |
| Iron Plating | −25% damage taken | −12% speed |
| Sprint Boots | +18% speed | −10% max HP |
| Greed Charm | elites drop +40% balls | enemies +10% health |
| Lucky Gates | better Sieve multipliers | the shop shows one card fewer |

The few plain items (Heart Jar, Hair Trigger) are small.

### 4c. The rules that make combinations good or bad

1. **Your own blasts hurt you.**
   - Any explosion from your shots that reaches you costs 7% of max HP,
     at most twice a second, and armour does not reduce it.
   - Blast radius grows with the shot's damage.
   - Blast Plate (and the Kiln form) make you immune.
   - So Needle Feed + Blast Caps is a storm of tiny blasts at point blank:
     a disaster when enemies are close.
   - Cannon Bore + Lob Shell makes huge blasts: brilliant, but dangerous
     up close.
   - This is the owner's Ipecac case, made by rules.
2. **Flight items settle by one order, Lob > Orbit > Boomerang >
   Straight.** Seeker Eye bends whichever path wins.
   - Lob + Orbit: shells circle you, then drop at your side. Suicide
     alone, a ring of fire with Blast Plate.
   - Lob + Boomerang: each shell lands twice, at the target and back at
     your feet.
   - Lob + Seeker: shells land on enemies (great).
   - Phase Rounds + Lob: nothing (shells already fly over walls). A wasted
     buy is a lesson too.
3. **Cold puts out fire.** A chilling hit removes burn stacks, so Frost +
   Ember undoes itself. Frozen enemies take double damage from a blast,
   so Frost + Blast is strong.
4. **Burn stacks per hit (up to 10).** Many small hits (Needle, Twin, Fan)
   love it; Cannon Bore barely uses it.
5. **Spawned hits are damped.** Shards and chain arcs carry on-hit effects
   at half strength and never spawn more of themselves (Risk of Rain's
   lesson; it also protects frame rate).
   - Splinter + Blast: the shards explode too, which means more damage and
     more risk.
   - Pierce + Blast: a blast at every enemy pierced.
6. **Opposites cancel.**
   - Momentum Coil: +25% damage moving, −25% standing.
   - Anchor: +30% damage standing still, −30% speed while firing.
   - Owning both is a straight loss.
   - Anchor also fights the wave clock's pressure to close in.
7. **Ball Magnet pulls enemy shots a little too.** Orbit Ring eats them;
   without it you take more hits.
8. **Kinetic Ward blocks one hit every 5 s, and your own blast counts as a
   hit.** Blast builds waste it.
9. **Static Field** slows enemies near you, so they linger where your own
   blasts land.

### 4d. Hidden families: three different members transform the hero

- Five families. Membership is never shown; only names and icon motifs
  hint at it. There is no progress counter.
- On the third member: a banner with the form's name, a new tint and
  aura on the hero, and one new ability.

| Family | Members | Form |
|---|---|---|
| Kiln | Ember Rounds, Blast Caps, Lob Shell, Cannon Bore, Coal Heart | **Kilnborn:** immune to your own blasts and to burning; enemies that die burning burst into flame. Turns the most dangerous build safe: the owner's Pyromaniac. |
| Storm | Chain Coil, Static Field, Spark Drone, Hair Trigger, Seeker Eye | **Stormcaller:** lightning strikes the strongest enemy on screen every 2.5 s. |
| Iron | Iron Plating, Thornhide, Heart Jar, Anchor, Drill Tip | **Juggernaut:** walking into enemies hurts and knocks them back; cannot be slowed; −10% speed. |
| Hive | Twin Barrel, Needle Feed, Splinter, Fan Choke, Ember Pup | **Swarm:** every 8th volley also fires a ring of 8 shots. |
| Coin | Greed Charm, Lucky Gates, Loaded Dice, Golden Touch, Ball Magnet | **High Roller:** crits knock a ball loose; non-crit damage −10%. |

### 4e. Items that grow with copies (Isaac's Cube of Meat)

The owner's "it levels up every time, then at 3 times it goes
ballistic":

- **Ember Pup:**
  1. orbits you and blocks shots;
  2. chases and bites;
  3. becomes the **Hearth Hound**, which breathes fire (and so carries
     burn).
- **Spark Drone:**
  1. a drone fires weak shots;
  2. its shots carry your on-hit effects;
  3. becomes the **Twin Drones**.

### 4f. Pacts: curse first, reward after (Hades' Chaos, fitted to our blocks)

- **Ember Pact:** the next block's elites are enraged; after the next
  Sieve, +1 shot forever.
- **Blood Oath:** lose 30% max HP now; after the next Sieve, get it back
  plus 50%.
- At most one pact per shop. They are bought before an easy block.

### 4g. Presentation (point 8)

- **Card:** a 64 px icon, the name, a one-line quote, and one plain line
  saying what the item does on its own, numbers included. The plain line
  also gives the cost, e.g. "Shots arc and explode where they land.
  Slower fire."
- **Never shown:** interactions, families, forms. The research found
  Isaac's maker regrets hiding even an item's own effect ("this idea
  simply doesn't work at all"), so cards say what the item does alone.
  Players discover what items do together.
- **Bullets show their stages:** colour for the payload (orange burn, pale
  blue chill, yellow chain, red blast), shape and trail for the flight. On
  a small screen players learn by watching.
- **Owned items** show as an icon strip (with stack counts) in the shop
  and on the pause screen.
- **Icons** come from `tools/make_item_icons.py`: 32×32 pixel art from
  shaded primitives, like the gear icons, written as PNGs and shown at
  2×.
- **Later, not now:** a Collection page that fills in as items, forms and
  growths are found.

### 4h. What else changes

- **Gear sets** start the run with in-run items ("two" and "four"). Each
  is remapped to a new item that cannot make a disaster with the set's
  other grant.
- **Shop bot:**
  - The **average** bot buys at random but skips a short list of known
    disasters: what a player learns in a few runs.
  - The **careless** bot buys at random and finds them the hard way.
  - The gate reports both, plus each item's pick rate against win rate
    (the research's last recommendation).

## 5. Phases

| Phase | Contents | Checks |
|---|---|---|
| A | Sieve controls, shop refill | Done |
| B | Wave clock, HUD, bot closing in | Playtest, a ring 1 probe |
| C | Price curve; gold root and sink costs | Pacing model |
| D1 | Shot pipeline and rules: flight, payloads, statuses, self-blasts | Playtest checks per rule |
| D2 | The 41 items, families and forms, growing items, pacts; gear remap | — |
| D3 | Cards, icons, owned strip, bullet looks | — |
| E | Full gate (rings 1–5, careless and average, plus ring 6) | Fable; then the APK |

Fable reviews each phase before the next starts.

## 6. Questions for Fable

1. The clock's form (base + per enemy) and the 20–35% overrun target.
2. Geometric prices at 1.18 and the 20–24 item target.
3. The gold root and the ×2.5 / ×2 sink costs, against the pacing targets.
4. Showing each item's own effect on its card (against Isaac-style
   quotes only).
5. Whether 41 items is too many for one pass. The alternative is about 30
   now, the rest later.

## 7. Research summary (roguelite items)

- **Isaac:**
  - Shot-changing items settle by override order and multipliers.
  - Ipecac + Pyromaniac and Ipecac + Soy Milk come from rules, not pairs.
  - Transformations need 3 different items from a hidden set.
  - Cube of Meat levels up with copies.
  - In 2025 descriptions were added after the first pickup, because hiding
    everything "simply doesn't work at all" (Edmund McMillen).
- **Enter the Gungeon:** hand-written pairs, upside only, plus drop rates
  tilted toward completing them. This is our current model, and it never
  makes a player avoid an item.
- **Vampire Survivors:** evolutions (weapon at max level + passive) are
  hidden until found. Slot caps stop "take everything".
- **Brotato:** items carry real minuses, and a stat helps only the weapons
  that scale with it. The shop has free locks and a reroll price that
  rises within a shop and resets at the next.
- **Risk of Rain 2:** hyperbolic stacking for chances. Proc coefficients
  damp chain reactions. Lunar items trade a big downside for power, and
  some downsides turned out toothless (a pitfall).
- **Hades:** Chaos boons are a curse for a few rooms, then a blessing.
- **Slay the Spire:** boss relics trade a structural cost for power.
  Metrics keep "every card in its place".
- **Balatro:** order matters. **Dead Cells:** cursed chests.
