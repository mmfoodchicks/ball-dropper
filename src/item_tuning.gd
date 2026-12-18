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
