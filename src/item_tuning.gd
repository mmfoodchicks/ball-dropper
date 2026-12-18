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
