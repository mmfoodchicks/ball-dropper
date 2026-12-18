extends RefCounted
## Numbers for the item effects added in D2 (docs/ITEM_WEB.md section 6).
## The older item numbers (Momentum Coil, Anchor, Static Field...) live in
## balance.gd.

## Recoil Spring: fire rate falls RECOIL_PER for each 1.0 of damage gained
## over the run's start (1% per 2%), and never more than RECOIL_FLOOR.
const RECOIL_PER := 0.5
const RECOIL_FLOOR := 0.6
## Fast as the Wind: +FAST_WIND_PER damage for every point of speed by
## which you beat the enemy's speed plus FAST_WIND_MARGIN, up to
## FAST_WIND_MAX. The boss counts as FAST_WIND_BOSS_SPEED.
const FAST_WIND_PER := 0.005
const FAST_WIND_MARGIN := 100.0
const FAST_WIND_MAX := 0.6
const FAST_WIND_BOSS_SPEED := 120.0
## Marked Rounds: a hit marks for MARK_TIME; blasts, burns, arcs and thorns
## deal MARK_BONUS more to a marked enemy.
const MARK_TIME := 3.0
const MARK_BONUS := 0.3
## Knockback Slug: a hit shoves a regular enemy this far per copy.
const KNOCKBACK_PUSH := 12.0
## Blast Plate: exploders deal this share of their blast.
const EXPLODER_GUARD := 0.5


static func fire_rate(run) -> float:
	## Volleys a second now: Recoil Spring loses 1% for every 2% the damage
	## stands above where the run started, down to its floor. Needs only
	## the run, so the shop (opened after the arena is freed) can show it.
	var rate: float = run.fire_rate
	if run.recoil:
		var over: float = maxf(0.0, run.dmg / maxf(0.01, run.start_dmg) - 1.0)
		rate *= maxf(1.0 - RECOIL_FLOOR, 1.0 - RECOIL_PER * over)
	return rate


## Hot Barrel: firing with a target heats the barrel from 0 to 1 over
## HOT_RISE seconds; with no target it cools in HOT_FALL. Fire rate gains
## up to HOT_MAX.
const HOT_RISE := 15.0
const HOT_FALL := 3.0
const HOT_MAX := 0.3
## The fire-rate ceiling (upgrades.gd CEILS): heat never pushes past it.
const HOT_CEIL := 12.0
## Crowd Surfer: +CROWD_PER damage for every enemy on the field, up to
## CROWD_MAX (read when fired).
const CROWD_PER := 0.03
const CROWD_MAX := 0.6
## Red Line: nothing while more than RED_START of the clock is left,
## rising to RED_MAX at RED_FULL, and RED_MAX in a frenzy. Nothing at the
## boss (no clock).
const RED_START := 0.6
const RED_FULL := 0.2
const RED_MAX := 0.6
## Ball Feed: while firing, FEED_RATE balls a second leave the next Sieve's
## throw; while it has any, +FEED_BONUS damage.
const FEED_RATE := 2.0
const FEED_BONUS := 0.5
## Borrowed Time: each kill adds this many seconds to the wave clock (never
## past its start).
const BORROW_PER_KILL := 0.3
## Gatekeeper's Oath: stored gates for the next Sieve, -OATH_MAX_MINUS..
## OATH_MAX_X2 (a ×2 gate above zero, a −OATH_MINUS gate each below). One
## ×2 at most: two put half the boards past ×4.5 (second reviewer).
const OATH_MAX_X2 := 1
const OATH_MAX_MINUS := 2
const OATH_MINUS := 30
## Ball Bank: balls held back from the last Sieve earn this share at the
## next one.
const BANK_RATE := 0.1
## Doubling Gate: a GATE_W bar GATE_AHEAD px ahead of the hero's movement;
## it fades in or out over GATE_FADE s as the hero moves or stops. A copy
## leaves at GATE_TURN radians from the original; an enemy copy waits
## GATE_SPAWN_IN s before it can act.
const GATE_W := 44.0
const GATE_AHEAD := 80.0
const GATE_FADE := 0.35
const GATE_TURN := 0.14
const GATE_SPAWN_IN := 0.3
## Enemy shots in flight past which the gate stops copying them.
const GATE_ENEMY_SHOT_CAP := 120


static func hot_rate(rate: float, run, heat: float) -> float:
	## Hot Barrel's share on top of the volleys a second.
	if not run.hot_barrel:
		return rate
	var ceil_rate: float = maxf(rate, HOT_CEIL)
	return minf(ceil_rate, rate * (1.0 + HOT_MAX * clampf(heat, 0.0, 1.0)))


static func red_line(frac: float, frantic: bool, has_clock: bool) -> float:
	## Red Line's bonus for the clock's share left (1 at the start).
	if frantic:
		return RED_MAX
	if not has_clock or frac >= RED_START:
		return 0.0
	if frac <= RED_FULL:
		return RED_MAX
	return RED_MAX * (RED_START - frac) / (RED_START - RED_FULL)


# ---------------------------------------------------------------- companions
## D2c (docs/ITEM_WEB.md rule 8 and section 6).
## A companion shot's share of your damage, and how often each fires.
const PAL_SHARE := 0.35
const PAL_EVERY := 1.0
## Overclock: everything a companion does runs this much faster.
const OVERCLOCK := 1.4
## Bodies on the field at most; the shop stops offering more past it.
const PAL_BODY_MAX := 6
## Gun Drone: its circle round the hero.
const GUN_ORBIT := 34.0
## Ghost: drift speed, how close it hangs off its target, and its reach.
const GHOST_SPEED := 120.0
const GHOST_HANG := 50.0
const GHOST_REACH := 170.0
## Fetch Drone: flight speed, and how far a pile reaches from the ball it
## was sent for (one elite's scatter).
const FETCH_SPEED := 190.0
const FETCH_PILE := 34.0
## Medic: every MEDIC_EVERY s, MEDIC_HEAL of max HP, MEDIC_STEP more a copy.
const MEDIC_EVERY := 8.0
const MEDIC_HEAL := 0.03
const MEDIC_STEP := 0.015
## Courier Drone: the chance a wave (and per extra copy), when it comes,
## its speed, and its parcels ("+X%" summed with the items', capped).
const COURIER_CHANCE := 0.4
const COURIER_STEP := 0.2
const COURIER_AFTER := Vector2(4.0, 10.0)
const COURIER_SPEED := 170.0
const PARCEL_STEP := 0.025
const PARCEL_MAX := 0.10
const PARCEL_STATS := ["fire_rate", "dmg", "move_speed", "max_hp"]
const PARCEL_NAMES := {
	"fire_rate": "FIRE RATE", "dmg": "DAMAGE", "move_speed": "SPEED", "max_hp": "MAX HP"
}
## Guard Pup: its ring round the hero, and the pack's rest after a block.
## The pack shares one rest, a third shorter per extra pup (1.0, 0.75,
## 0.6 s): three pups blocking a shot a second each won every boss fight
## they reached (phase E probe, docs/ITEM_WEB.md section 7).
const PUP_RING := 22.0
const PUP_EVERY := 1.0
const PUP_FASTER := 1.0 / 3.0
const PUP_WATCH := 170.0


static func pup_every(pups: int) -> float:
	return PUP_EVERY / (1.0 + PUP_FASTER * maxi(0, pups - 1))


## Plinko Pal: speed, its leash round the hero, a hit's share of your
## damage, and the rest before it can hit the same enemy again.
const PLINKO_SPEED := 230.0
const PLINKO_LEASH := 130.0
const PLINKO_R := 7.0
const PLINKO_SHARE := 0.45
const PLINKO_REST := 0.5
## How far off straight back at you the ball turns at its leash (radians).
const PLINKO_SPREAD := 0.45
## After bouncing off cover the ball ignores its leash this long.
const PLINKO_FREE := 0.3
## Past this many leashes from you the ball paths home round cover
## until it is back inside one leash.
const PLINKO_HOME := 2.0
## The ball and the Fetch Drone never fall behind a fast hero: at least
## this many times your move speed.
const PAL_KEEP_UP := 1.3

# D4a-i, the shot items of batch 2 (docs/ITEM_WEB.md section 6).
## Echo Step: the second volley's delay and its share of your damage.
const ECHO_DELAY := 0.3
const ECHO_SHARE := 0.5
## Spiral Barrel: how far the sweeping pair turns each volley (radians),
## and their share of your damage (unaimed, but all hit when surrounded).
const SPIRAL_STEP := 0.55
const SPIRAL_SHARE := 0.6
## Burst Trigger: volleys per burst and the gap between them. The pause
## refills the burst at your fire rate, so volleys a second don't change.
const BURST_N := 3
const BURST_GAP := 0.07
## Clean Barrel: volleys at the start of a wave, and their live bonus
## (+200%: triple damage).
const CLEAN_VOLLEYS := 5
const CLEAN_BONUS := 2.0
## Gold Round: the chance a shot is gold, its damage, the balls a kill drops.
const GOLD_CHANCE := 0.05
const GOLD_MULT := 4.0
const GOLD_BALLS := 3
const GOLD_TINT := Color(1.0, 0.82, 0.25)
## Opening Shot, Stare Down, Straggler: live bonuses read at the hit.
const OPENING := 0.6
const STARE_PER := 0.05
const STARE_MAX := 0.4
const STRAGGLER := 0.4
## No other enemy closer than this (edge to edge) makes a straggler.
const STRAGGLER_GAP := 90.0
## Spotless: read when fired.
const SPOTLESS_PER := 0.05
const SPOTLESS_EVERY := 3.0
const SPOTLESS_MAX := 0.4
## Hang Fire: where a shot stops, and for how long. Past the 210 px ring
## that ranged orbiters hold round you (second reviewer).
const HANG_AT := 240.0
const HANG_TIME := 1.5
## Slipstream: the share of your movement toward the shot's way that it
## carries (backing away never slows a shot).
const SLIP_SHARE := 1.0
## Long Shot: +1% per 10 px flown.
const LONG_PER := 0.001
const LONG_MAX := 0.5
## Swell Shot: the distance over which a shot doubles in size.
const SWELL_DIST := 320.0
## Near Miss: how close counts, the burst's share and its size.
const NEAR_GAP := 26.0
const NEAR_SHARE := 0.5
const NEAR_RADIUS := 46.0
## Undertow: reach and pull per copy (px).
const UNDERTOW_R := 110.0
const UNDERTOW_PULL := 12.0
## Wildfire: how far a dying enemy's burns can jump.
const WILDFIRE_REACH := 170.0
## Cork: silence, then a spell when it can't be corked again.
const CORK_TIME := 1.5
const CORK_GUARD := 3.0
## Grab Bag: the payloads a volley can carry.
const GRAB := ["burn", "chill", "chain", "blast"]

# D4a-ii, the body items of batch 2 (docs/ITEM_WEB.md section 6).
## Brimful: healing past full HP fills a block charge at this share of max
## HP (second reviewer: regen gear heals every frame, so any overflow at
## all refilled the block on the next frame).
const BRIM_FILL := 0.15
## Small Frame: your size.
const SMALL_SCALE := 0.7
## Last Gasp: under this share of max HP, the fire rate and speed it adds.
const GASP_AT := 0.3
const GASP_RATE := 0.4
const GASP_SPEED := 0.2
## Long Stride: seconds on the move before it pays, and the speed.
const STRIDE_AFTER := 2.0
const STRIDE_SPEED := 0.2
## Skittish: speed after a hit, and for how long.
const SKITTISH_SPEED := 0.4
const SKITTISH_TIME := 2.0
## Headlong: speed while your move is within 60 degrees of the nearest
## enemy.
const HEADLONG_SPEED := 0.2
const HEADLONG_COS := 0.5
## Back to the Wall: damage taken within this gap of a crate.
const WALL_TAKEN := 0.75
const WALL_GAP := 30.0
## Startle: after a hit, enemies this close slow for a while.
const STARTLE_R := 250.0
const STARTLE_SLOW := 0.4
const STARTLE_TIME := 1.5
## Static Field and Startle together never slow an enemy below this.
const SLOW_FLOOR := 0.25
## Stomp Boots: a blast at your feet every so far walked, at this share of
## your damage (with the live bonus, like Near Miss), in this radius.
const STOMP_EVERY := 150.0
const STOMP_SHARE := 0.5
const STOMP_RADIUS := 64.0

# D4b-i, the new combat systems of batch 2 (docs/ITEM_WEB.md section 6).
## Blight: stacks to BLIGHT_AT; then a share of max HP a second, elites
## alike (second reviewer: regulars die before 5 hits, and elites are what
## it is for); never the boss, whose HP grows with the ring, not your build.
const BLIGHT_AT := 3
const BLIGHT_RATE := 0.03
## Static Charge: the hit that brings the charges to STATIC_AT discharges
## as arcs to STATIC_ARCS others, each a share of that hit's damage.
const STATIC_AT := 5
const STATIC_ARCS := 3
const STATIC_SHARE := 0.5
## Ground fire: patches on the field at most; an enemy in one gets a burn
## stack this often.
const FIRE_CAP := 48
const FIRE_GUARD := 0.5
## Cinder Trail: a patch every so far you walk, its radius and life.
const CINDER_EVERY := 40.0
const CINDER_R := 22.0
const CINDER_TIME := 3.0
## Scorched Earth: a blast's patch, as a share of its radius, and its life.
const SCORCH_SHARE := 0.6
const SCORCH_TIME := 2.0
## Afterimage: how often, how long, and how near a regular enemy must be
## to chase it.
const IMAGE_EVERY := 4.0
const IMAGE_TIME := 1.0
const IMAGE_R := 300.0
## Mason's Trowel: a wall every so many kills, its size, life and count.
const TROWEL_EVERY := 8
const TROWEL_LEN := 64.0
const TROWEL_THICK := 12.0
const TROWEL_TIME := 8.0
const TROWEL_MAX := 4
## Second Hand: the clock's pace while you stand still.
const SECOND_HAND := 0.75
## Snooze: how long the overrun's join waits, once a block.
const SNOOZE_TIME := 10.0

# D4b-ii, balls and the Sieve (docs/ITEM_WEB.md section 6).
## Split Peg: green pegs added across a board, and the most they add a
## pour (a share of the throw).
const SPLIT_PEGS := 5
const SPLIT_CAP := 0.2
## Tight Gate: the best × gate's width share, and its value times this,
## rounded up (×2 → ×3, ×3 → ×5, ×4 → ×6, ×5 → ×8). Doubling added 37% to
## the average pour; this adds 15%, like Lucky Gates' 14%.
const TIGHT_WIDTH := 0.5
const TIGHT_MULT := 1.5
## Ball Armour: balls kept back from the shop per 1% damage taken off, and
## the most off.
const ARMOUR_PER := 10
const ARMOUR_STEP := 0.01
const ARMOUR_MAX := 0.25
## Ball Rush: fire rate a pile, the most, and how long after the last pile.
const RUSH_PER := 0.05
const RUSH_MAX := 0.4
const RUSH_TIME := 12.0
## Ripe Balls: a pile's growth a step, the step, and the most.
const RIPE_STEP := 0.1
const RIPE_EVERY := 2.0
const RIPE_MAX := 0.3
## Ball Mines: a pile's blast in hits of your damage, and how far past an
## enemy's body it feels a pile.
const MINE_SHARE := 2.0
const MINE_REACH := 8.0
## Pick-Me-Up: balls picked up for each HP healed.
const PICK_PER_HP := 4.0
## Fool's Gold: more balls from elites and clean clears; enemies' speed.
const FOOL_BALLS := 0.5
const FOOL_SPEED := 1.15
## Sieve Echo: damage for every 10% the last Sieve grew the throw, and the
## most.
const ECHO_PER := 0.01
const ECHO_MAX := 0.3
## Bruise Jar: hits a block that fill the jar (the wave number each).
const JAR_HITS := 10

# ---------------------------------------------------------------- pacts
# D4b-iii (docs/ITEM_WEB.md section 6). A pact is free and doesn't raise
# the next price: its curse is the price. The curse starts when it is
# taken; the reward comes when the next Sieve's board opens.

## Ember Pact: elites spawned before the next Sieve are enraged.
const EMBER_HP := 1.5
const EMBER_SPEED := 1.2
const EMBER_DMG := 1.3
## Blood Oath: max HP while owed, then for good (a "+X%" like the items').
## At −30% the cursed block cost the bot almost nothing (2 deaths in it of
## 20, as plain); at −50% it is a real gamble (18 of 60 against 5, for 14
## wins against 8), like Ember Pact's (D4b-iii probes).
const BLOOD_OWED := -0.5
const BLOOD_KEPT := 0.5
## Debt Pact: balls now (banked, so the next Sieve doesn't throw them); the
## next Sieve keeps only this share of its gain.
const DEBT_BALLS := 300
const DEBT_KEEP := 0.5
## Pact states (run.ember, run.blood, run.debt).
const PACT_NONE := 0
const PACT_OWED := 1
const PACT_KEPT := 2


static func armour(banked: int) -> float:
	## Ball Armour's share of damage taken off for the balls kept back.
	return minf(ARMOUR_MAX, floori(maxi(0, banked) / float(ARMOUR_PER)) * ARMOUR_STEP)


static func ripe_share(landed_for: float) -> float:
	## Ripe Balls: a pile's growth after lying this long since it landed.
	if landed_for <= 0.0:
		return 0.0
	return minf(RIPE_MAX, floorf(landed_for / RIPE_EVERY) * RIPE_STEP)


static func echo_share(growth: float) -> float:
	## Sieve Echo: +1% for every whole 10% of growth, never below 0.
	return clampf(floorf(growth * 10.0 + 0.0001) * ECHO_PER, 0.0, ECHO_MAX)


static func medic_heal(copies: int) -> float:
	## The Medic's heal, as a share of max HP.
	if copies <= 0:
		return 0.0
	return MEDIC_HEAL + MEDIC_STEP * (copies - 1)


static func courier_chance(copies: int) -> float:
	## The chance the Courier comes in a wave.
	if copies <= 0:
		return 0.0
	return minf(1.0, COURIER_CHANCE + COURIER_STEP * (copies - 1))


static func keep_up(base: float, move_speed: float) -> float:
	## A companion's speed, kept ahead of yours (second reviewer).
	return maxf(base, PAL_KEEP_UP * move_speed)
