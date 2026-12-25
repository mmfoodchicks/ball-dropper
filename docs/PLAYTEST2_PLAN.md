# Playtest 2: plan

The owner played the build from d9e4df0 and sent eight points. This plan
covers all of them. Points 6 and 7 (the Sieve controls) and point 4 (shop
refill) are small and already built (d9abf71). Fable agreed to the rest
with changes (revision 2, below); they are folded into the sections.

**Revision 2 (Fable's review):**

- DROP blocks the aim only while aiming.
- Fewer purchases (14–18), and items stack to 3.
- Rerolls are priced off the card price.
- Every item's own cost goes on its card, its self-blast included.
- The self-blast starts at 4% and is shown clearly.
- Pacts are never offered in the last shop.
- Loose balls stay down through an overrun.
- Clock targets are set per block, and elites count for more time.
- The last wave of a block turns frantic when its clock ends (the owner
  chose to keep it).
- Lucky Gates gets a real cost.
- Gear merging and selling go into the pacing model.
- There is a performance check.
- Items arrive in two cuts.
- An interim APK ships after the clock and the economy.

**Revision 3 (the owner, during D1):**

- "That's OK if they lose… that's why you lose, buy outside permanent
  upgrades, go again." The loop is: play, lose, get gear, upgrade, lose,
  upgrade, win; a ring clear resets the upgrades and the next ring starts
  weak again. So a fresh ring is meant to be lost most of the time
  (section 6 targets).
- "I'm not saying you can't have gun upgrades like fire rate increase,
  health increase, damage increase… Say if there was an item that lowered
  your fire rate based on how much damage you deal. It would behoove them
  to pick items or upgrades that give them higher fire rate." Plain stat
  items come back as staples, and costs can scale (section 4b-ii).
- "Like an item called Fast as the Wind, 'deal more damage the faster you
  are than an enemy'… then if there was an item called Colossal that
  'increases health massively, at the cost of movement speed' that would
  be a huge detrimental decision." Both join the pool (section 4b-ii).
- "Those are the kinds of items and buffs you want, by themselves those
  ones are great! But if you got both and weren't thinking then. Ahh poo
  for you." This is the test for the D2 pool: every item is worth buying
  on its own, and the pool holds pairs that turn bad together for a player
  who doesn't think. The D2 review lists, for each costly item, one item
  it is good with and one it is bad with. The list stays in the docs and
  never appears in the game.
- "You need to be deliberate in your thinking of items and how they effect
  one another, bad or good. Be creative." / "But again I don't want to copy
  other games I want them to be unique to this game with unique effects
  most if not all games haven't done." New items tie the game's own
  systems to combat (docs/ITEM_WEB.md, section 2).

**Revision 4 (the owner, after revision 3's planned pairs):** "I wish there
was more. Not every item NEEDS to have an opposite issue… it's probably
easier just to build a ton of items then let the synergies just happen…
it feels like we're manufacturing too hard."

- Items are no longer designed in pairs.
- docs/ITEM_WEB.md is now the catalog: 59 items in batch 1 (D2) and 37
  in batch 2 (D4). Each is coded against the shared rules only.
- A pair report flags crashes, frame drops, runaways and suicides; we fix
  only what breaks the game.
- Revision 3's mandatory good and bad partners are withdrawn. Its sizing
  (staples, recomputed stats, the stats line, Mending Moss on clears)
  stays.

**Revision 5 (the owner, passing on a 300-item list from another tool):**
"Don't manufacture features just to check a box… Only add items that are
feasible in this game, tailor the features to the game and not the game to
the features. Change names that you don't think flow well with the game."

- 51 of the list's items run on systems we already have and join the
  catalog under our names: 20 cheap ones in D2b ("1b"), 31 in batch 2.
- The rest were already here, or need things the game doesn't have (a dash,
  active buttons, a squad of summons, health pickups, destructible cover).
- docs/ITEM_WEB.md section 8 has the full triage.

**Revision 6 (the owner, on companions and on choosing):** "Why not add
drones? Little dudes that either fly around you or fly around the map
picking up orbs or shooting… a little ghost, a med boost one… a drone that
'suspiciously' looks like an Amazon drone" with small parcel buffs; and "I
want you and Fable to agree on items to add… you both have to agree to add
or remove."

- Eight companions, agreed by both, are built as D2c, after D2b. They
  share rules (docs/ITEM_WEB.md section 2, rule 8).
- Revision 5's list was re-checked the same way: two items cut and nine
  renamed.
- Every later addition or removal needs both.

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
- Fable: the DROP rect blocks the aim only while aiming (once the pour
  starts the button is gone and a thumb resting there must steer), and it
  is refreshed when the insets change. The playtest checks both through
  the real input path.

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
- **One heal when the field is finally empty.** The stack clears as the
  newest wave, with that wave's heal and clean-clear bonus, so a player
  who falls behind still gets one way back (Fable).
- **Loose balls stay on the ground** through an overrun. They are banked
  at the next clear, as today, or picked up at the block's end.
- **The last wave of a block.** It cannot push on (the owner), so on its
  own it could still be kited forever.
  - Default: when its hidden clock runs out, the enemies left turn
    frantic, +30% speed and +25% damage, and the HUD says so.
  - The owner is asked whether they want this.
- **Length.** It is set by the wave's size, so big waves get more time:
  `WAVE_CLOCK_BASE + WAVE_CLOCK_PER_PEON × peons + WAVE_CLOCK_PER_ELITE ×
  elites`. It starts at 10 s + 1.0 s per peon + 3 s per elite: 19 s for
  wave 1, 28 s for wave 5, 41 s for wave 10, 50 s for wave 14.
  - The last gate's average bot (which kites like the owner) clears in
    median 7 s, 25 s, 35 s and 30–40 s at those waves.
  - Targets for the average bot at ring 1 entry: under 10% of waves 1–4
    overrun (new players live there), and 20–35% from wave 6 on. The gate
    tunes the three numbers.
  - **0.7.6:** the owner found it too forgiving, and phase E's weaker
    enemies had left the targets behind (0% and 9–12%). Now 4 s + 0.75 s per
    peon + 3.5 s per elite, and 4 s more for the last wave before a Sieve:
    12 s for wave 1, 24 s for wave 5, 36 s for wave 10, 40 s for wave 14.
    Three kinds of bots, 12 runs each: 4–6% of waves 1–4 run out, and from
    wave 6 on 22% for the average one and 34% for the expert, with as many
    wins as before. The 4 s are for new players: of 48 runs by the weakest
    bot, 7 died by wave 5 after a clock had run out, 4 with them (none on
    the old clock). The run log's `clocks` column has the share each wave
    used.
- **HUD.** A thin bar under the wave counter. Its last quarter, 5 s at
  most, pulses red with a tick sound. At zero: "WAVE 7 INCOMING" and a sting.
- **Bot.** When its clock drops below 40%, the bot stops backing off and
  closes to firing range, as a player would. Without this the gate would
  measure only kiting.

## 3. Economy

### 3a. Upgrade prices grow by a share, not a step

- Today each purchase adds 8 balls to the next price, so n items cost
  about 4n². Twice the balls buys about 1.4× the items: the owner's
  9,000-ball run bought about 45.
- **New rule:** `price = UPGRADE_BASE_COST × UPGRADE_GROWTH^bought`,
  starting at 20 × 1.25^n. On ring 1 medians that is about 10 / 15 / 18
  items after the three shops, and 21 on a 9,000-ball run.
- **Targets for the gate** (Fable):
  - 14–18 purchases in a typical ring 1 run (it buys 32 today), about
    10–12 different items;
  - a 2× jackpot adds at most about 4.
  - With 22 different items out of 41, a family would complete in more
    than half of runs, and forms would stop being discoveries. At 10–12
    a run sees one about half the time.
- **Items stack to 3 copies.** Gain and cost both deepen, so buying a card
  you already own is a real choice.
- **Rerolls cost a share of the card price:** 15% of the next item's
  price, doubling within a shop, resetting at the next. Under geometric
  prices a flat wave-based reroll would be nearly free, and players would
  fish every shop for the family member they want.
- **Ring 1 test, before items change:** the probe checks the new prices
  are playable with today's items (the interim APK).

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
  - Hero levels ×2 (full track: about 20,400), or ×1.5 if the model shows
    a typical player under about level 8 at their first mega attempt
    (levels are wiped at a ring clear, and the mega run opens after 3
    wins).
- **Pacing targets** (counting the losses between wins):
  - ring 1 Town to its cap: about 4–5 wins;
  - one hero's track: about 8 wins;
  - no single run worth more than about 1.5 median wins.
- The mega run still opens after 3 wins, so a player who pushes on early
  meets ring 2 with an unfinished Town, which is their call.
- **Check:** a small Python pacing model fed with the gate's gold per win
  and per loss, including gear merges (200–5,000 gold) and sells
  (20–320), which keep their prices.
- **No charging bug.** On a fresh save, 9,000 gold fills the ring 1 Town
  (3,531) and takes one hero to level 12. The owner's "every character"
  must span several runs (Fable asked for this check).
- **Old saves keep what they bought.** Nothing is refunded or taken back;
  the new prices apply from the next purchase.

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
- The old pure-upside bumps (revision 3 brings back a small set of plain
  staples, section 4b-ii, as the answer to the other items' costs).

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
| Staples (plain) | Hair Trigger, Whetstone, Heart Jar, Light Boots, Mending Moss, Keen Edge |
| Unique (revision 3) | Doubling Gate, Crowd Surfer, Gatekeeper's Oath, Wild Eye, Red Line, Ball Feed; D4 after rework: Sieve Echo, Bruise Jar, Mason's Trowel |

Revisions 3 to 6 grow this to the catalog in docs/ITEM_WEB.md: 152 items,
each with its own icon. 59 are in batch 1 (D2), 20 in 1b (added to D2b),
8 companions (D2c) and 65 in batch 2 (D4), cut to 51 in the D4 review.

**Costs.** Nearly every item pays for its gain, Brotato-style. Examples:

| Item | Gain | Cost |
|---|---|---|
| Needle Feed | fire rate ×2.5 | damage ×0.4, small shots |
| Cannon Bore | damage ×2.6, big slow shots | fire rate ×0.45 |
| Iron Plating | −25% damage taken | −12% speed |
| Sprint Boots | +18% speed | −10% max HP |
| Greed Charm | elites drop +40% balls | enemies +10% health |
| Lucky Gates | better Sieve multipliers | the shop shows one card fewer |

### 4b-ii. Staples, scaling costs and the item web (revision 3)

The owner's point: plain upgrades are fine, and the costs on other items
are what make them worth buying. Cannon Bore's slow fire makes fire rate
precious; Sprint Boots' lost HP makes a Heart Jar precious.

The full design is in docs/ITEM_WEB.md:

- the bar each item must pass;
- the axes items push and read;
- the owner's three items and nine new ones tied to systems only this
  game has (the Sieve, the clock, balls, cover, auto-aim);
- the staples;
- the deliberate bad pairs;
- recomputed stats;
- the pair check.

Fable's changes (agreed):

- **Staples** are small (+10%), additive on the base stat, and stack to 3.
  One shop card is always a staple.
- **Stats** are recomputed from item counts, so the order you buy in never
  matters.
- **Mending Moss** heals on a cleared wave, not per second, so it never
  pays for kiting.
- **The shop shows** damage, fire rate, speed and HP.
- **Fast as the Wind** counts only the speed beyond the enemy's plus 100,
  and gives +12% speed itself.
- **Families:** Hair Trigger leaves Storm (Fast as the Wind joins) and
  Heart Jar leaves Iron (Colossal joins).

### 4c. The rules that make combinations good or bad

1. **Your own blasts hurt you.**
   - Any explosion from your shots that reaches you costs 4% of max HP
     (Fable; the gate tunes it), at most once a second (twice at first;
     halved after the pair report, because auto-aim always picks the
     nearest enemy, the one inside your blast), and armour does not reduce
     it.
   - The hero auto-fires and the clock surrounds them, so it must read
     clearly: the blast radius is drawn, the hero flashes its own colour
     with its own sound, and "OWN BLAST" floats up the first few times.
     Blast Caps' and Lob Shell's cards say "Your blasts hurt you too."
   - The gate records self-damage as a share of all damage taken.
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
7. (Dropped: Ball Magnet bending enemy shots would not read on a phone.)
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
- Never offered in the last shop, where no Sieve follows (Fable).
- As built (D4b-iii): pacts are free and don't raise the next price, and
  Debt Pact joined them. Details in docs/ITEM_WEB.md section 6.

### 4g. Presentation (point 8)

- **Card:** an icon, the name, a one-line quote (small and muted; left out
  on screens shorter than 960 px, where a full shop has no room), and one
  plain line
  saying what the item does on its own, numbers included. The plain line
  also gives the cost, e.g. "Shots arc and explode where they land.
  Slower fire." That includes any cost the item has alone, such as "Your
  blasts hurt you too" (Fable); only what two items do together stays
  hidden.
- **Lucky Gates' cost** is real: better multipliers, and bigger subtracts
  too. One card fewer meant nothing once bought cards refill.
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
| B+C | **Interim APK** with a ring 1–2 probe | The owner plays the clock and the economy |
| D1 | Shot pipeline and rules: flight, payloads, statuses, self-blasts | Playtest checks per rule; a timed headless worst case (Needle, Twin, Fan, Splinter, Blast against 30 enemies), with blasts per frame capped |
| D2 | First cut, about 30 items: Pattern, Feed, Flight, On hit, Body; the Kiln, Storm, Iron and Hive forms; gear remap | — |
| D3 | Cards, icons, owned strip, bullet looks | — |
| D4 | Batch 2, 51 items after the D4 review (docs/ITEM_WEB.md section 5): D4a-i shots, D4a-ii body, D4b new systems and the pacts. Families and forms stay dormant | The second reviewer, per part |
| E | Full gate (rings 1–5, careless and average, plus ring 6) and the re-tune (section 5, "Phase E") | The second reviewer; then the APK |

Fable reviews each phase before the next starts.

**Ring 1 check before the round-2 APK (after D2a and D3).** Bar: "not
broken": built-up wins sometimes, most fresh runs reach the boss. 12 runs
per cell, average bot:

| Build | Fresh r1 | Built-up r1m (Town 3, a statue) |
|---|---|---|
| Old pool, base enemies (gate15, for reference) | 1/12 wins, 7 reach the boss | 9/12 wins |
| D2a pool (gate16) | 0/12, 1 reaches | 0/12, 4 reach |
| Staples up, taxes off, the bot skips Orbit Ring (gate17) | 0/12, 3 reach | 3/12, 9 reach |
| Same plus n1 enemies (gate18) | 1/12, 9 reach | 5/12, 10 reach |

The D2a pool bought about half the power per purchase of the old one, and
twelve small taxes multiplied a random build down further (ITEM_WEB
section 5). **n1 is provisional:** elite and peon health growth 1.24/1.22 →
1.20/1.18, boss health 18,000 → 12,000, boss summons gain wave stats from
wave 6 (was 8), boss contact and bullet damage 18/10 → 13/7. The growth
constants apply in every ring, so later rings got easier too; phase E
re-tunes all of it from scratch once D2b and D2c are in.

### Phase E: the re-tune

**Targets** (agreed with the second reviewer). Average bot, reaction 0.25 s,
each ring entered with the kept power a player has on arrival (ring 2:
Town 3, statues 2, gear 2; up to ring 6: Town 10, statues 5, gear 5).

| Cell | Target |
|---|---|
| Fresh ring 1 | 25–50% wins, at least 70% reach the boss, at most 15% die by wave 10 |
| Ring 1 built up (Town 3, a statue) | about 55–80% wins |
| Rings 2–5 on arrival | 50–90% wins |
| Ring 6 | below rings 2–5 |
| Careless bot | at least 15 points fewer reach the boss than the average bot |

Also: overruns plus frantic waves about 1–3 a run, and the loss loop (fresh
runs to Town 3) about 3–5 runs.

**Before the re-tune** (HEAD after D4, 32 seeds a cell): ring 1 won 4/32,
rings 2–6 won 1–2 of 32 each. Of 110 deaths in waves, 69 came on a
block's last wave (10 or 14), 46 of them frantic, and 83 runs had overrun
earlier in that block. Slow clears stacked overruns into a frantic last
wave. Boss deaths came at a median 109 s, with the boss at a median 41% of
its health.

**Probes** (`--seed=N` makes a run repeat exactly; 16 seeds a cell):

| Variant | Settings | Result |
|---|---|---|
| Base | HEAD after D4 | Rings 1/3/5 pooled: 12% wins; overruns plus frantic waves 2.6 a run |
| a–c | Growth 1.16/1.14 or 1.18/1.16, two with boss 9,000 | 19–25% wins |
| d–f | Plus enemy damage ×0.65–0.75 | 17–29%; at ×0.65 and growth 1.20, overruns rose to 3.1 a run |
| g, h | d plus boss 7,000, or boss damage 9/5 | 40%, 38% |
| i | Growth 1.18/1.16, boss 7,500, boss damage 10.5/5.5, enemy damage ×0.75 | 46%; overruns 1.7 a run |
| j | i with boss 7,000 and enemy damage ×0.7 | Ring 1 6/16 (12 reach the boss, none die by wave 10); rings 2–5: 6, 11, 11, 8; ring 6: 6 |
| k | j plus ring damage 1.70 ×1.16 | Rings 2–6: 6, 12, 12, 10, 9 |
| l | j plus ring health ×1.45 a ring | No better (ring 2 can't change: it is the first step alone) |
| **m** | **k plus ring health 2.0 ×1.57 (ring 5 unchanged)** | **Rings 2–4: 12, 11, 12** |

Ring 2 was the weak cell under j and k. A dying run there had 85 max HP,
bled from 62 to 44 HP through waves 11–13 and died on wave 14: attrition,
not a spike. Softer ring damage didn't move it; a smaller first step in
health did.

**What changed** (`balance.gd`):

- Elite and peon health growth: 1.20/1.18 → 1.18/1.16.
- Boss health 12,000 → 7,000; contact and bullet damage 13/7 → 10.5/5.5.
- `ENEMY_DMG_SCALE` 0.7 on all damage the hero takes, in every ring and
  from the boss. Self-blasts are not scaled.
- Ring health 2.25 then ×1.51 a ring → 2.0 then ×1.57 (ring 5 is the same).
  Ring damage 1.85 then ×1.19 → 1.70 then ×1.16. The late steps from ring 6
  are unchanged.

**Loss loop:** a fresh ring 1 run under j earns 1,760 gold on average
(median loss 978, median win 2,798), against 1,034 before. Town 3 costs
8,829 in all, so about 5 runs (it was about 11).

## 6. Questions, answered (Fable's review)

1. **The clock's form:** agreed. The targets are now per block, and elites
   weigh more.
2. **Prices:** 1.18 and 20–24 items was still "buy everything". The plan
   is now 20 × 1.25^n for 14–18 purchases, items stacking to 3, and
   rerolls priced off the card.
3. **The gold root, and dropping the Sieve share:** agreed. The sink
   multipliers are unverified until the pacing model runs.
4. **Own effect on the card:** agreed, extended to the item's own costs.
5. **41 items:** too many for one review step. It is now two cuts. Pacts
   were my addition, not the owner's, so they can slip.
6. **For the owner:** should the last wave of a block turn frantic when
   its clock ends? **Answered: keep it on** (after playing the round-2
   APK).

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
