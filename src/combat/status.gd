extends RefCounted
## Burn and chill on one enemy or the boss (the shot pipeline's on-hit
## statuses, docs/PLAYTEST2_PLAN.md section 4c).
##  - Burn: each hit adds a stack (up to BURN_MAX_STACKS) and refreshes the
##    burn; every stack deals the strongest per-stack damage seen so far,
##    per second, until BURN_TIME passes without a new hit.
##  - Chill: each hit adds stacks, each stack slows by CHILL_SLOW, and at
##    `freeze_at` stacks (twice as many for an elite) a regular enemy
##    freezes for FREEZE_TIME: no moving, shooting or touching. After it
##    thaws it cannot freeze again for THAW_GUARD seconds. The boss never
##    freezes; its slow stops at BOSS_CHILL_MAX.
##  - Cold puts out fire (rule 3): a chill removes the burn.
##  - Spawned hits (blasts, chain arcs, shards) are damped (rule 5): their
##    chill lands only on every second one.
##  - Cork (D4a-i) silences a shooter; Wildfire passes burns on at death.

const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")

var burn_stacks := 0
var burn_per_stack := 0.0
var burn_t := 0.0
var chill_stacks := 0
var chill_t := 0.0
var frozen_t := 0.0
var thaw_guard := 0.0
## Marked Rounds: time left on the mark.
var mark_t := 0.0
## Cork (D4a-i): silenced for cork_t; can't be corked again until
## cork_guard runs out.
var cork_t := 0.0
var cork_guard := 0.0
## Startle (D4a-ii): slowed for startle_t (enemy.gd reads it with Static
## Field).
var startle_t := 0.0
## D4b-i: Blight's stacks (they never fade), Static Charge's charges, and
## the time before ground fire can set another burn.
var blight := 0
var charges := 0
var fire_guard := 0.0
var freeze_at := BalanceS.CHILL_FREEZE_AT
var is_boss := false
var _damped := false


func setup(boss: bool, elite: bool) -> void:
	is_boss = boss
	freeze_at = BalanceS.CHILL_FREEZE_AT * (2 if elite else 1)


func add_burn(per_stack: float) -> void:
	burn_stacks = mini(BalanceS.BURN_MAX_STACKS, burn_stacks + 1)
	burn_per_stack = maxf(burn_per_stack, per_stack)
	burn_t = BalanceS.BURN_TIME


func add_chill(stacks: int, spawned := false, freeze_mult := 1.0) -> bool:
	## True when this chill froze the target (for FREEZE_TIME times
	## Deep Freeze's `freeze_mult`).
	if spawned:
		_damped = not _damped
		if _damped:
			return false
	_put_out()
	if frozen_t > 0.0:
		return false
	chill_stacks += stacks
	chill_t = BalanceS.CHILL_TIME
	if is_boss or thaw_guard > 0.0:
		chill_stacks = mini(chill_stacks, freeze_at - 1)
		return false
	if chill_stacks >= freeze_at:
		chill_stacks = 0
		chill_t = 0.0
		frozen_t = BalanceS.FREEZE_TIME * freeze_mult
		return true
	return false


func catch_fire(src) -> void:
	## Wildfire: a dying enemy's burns join this one's, up to the cap, at
	## the hotter of the two. Ice doesn't catch (cold puts out fire).
	if frozen_t > 0.0:
		return
	burn_stacks = mini(BalanceS.BURN_MAX_STACKS, burn_stacks + src.burn_stacks)
	burn_per_stack = maxf(burn_per_stack, src.burn_per_stack)
	burn_t = maxf(burn_t, src.burn_t)


func cork() -> bool:
	## True when this hit corks it (not while silenced or guarded).
	if is_boss or cork_guard > 0.0:
		return false
	cork_t = TuneS.CORK_TIME
	cork_guard = TuneS.CORK_TIME + TuneS.CORK_GUARD
	return true


func corked() -> bool:
	return cork_t > 0.0


func _put_out() -> void:
	burn_stacks = 0
	burn_per_stack = 0.0
	burn_t = 0.0


func burning() -> bool:
	return burn_t > 0.0 and burn_stacks > 0


func frozen() -> bool:
	return frozen_t > 0.0


func blighted() -> bool:
	return blight >= TuneS.BLIGHT_AT


func mark(t: float) -> void:
	mark_t = maxf(mark_t, t)


func marked_mult() -> float:
	## Blasts, burns, arcs and thorns hit a marked enemy harder.
	return 1.0 + TuneS.MARK_BONUS if mark_t > 0.0 else 1.0


func speed_mult() -> float:
	if frozen_t > 0.0:
		return 0.0
	var slow := BalanceS.CHILL_SLOW * chill_stacks
	if is_boss:
		slow = minf(slow, BalanceS.BOSS_CHILL_MAX)
	return maxf(0.2, 1.0 - slow)


func step(dt: float) -> float:
	## Advances the timers; returns the burn damage dealt this step.
	mark_t = maxf(0.0, mark_t - dt)
	cork_t = maxf(0.0, cork_t - dt)
	cork_guard = maxf(0.0, cork_guard - dt)
	startle_t = maxf(0.0, startle_t - dt)
	fire_guard = maxf(0.0, fire_guard - dt)
	if frozen_t > 0.0:
		frozen_t -= dt
		if frozen_t <= 0.0:
			frozen_t = 0.0
			thaw_guard = BalanceS.THAW_GUARD
	else:
		thaw_guard = maxf(0.0, thaw_guard - dt)
	if chill_t > 0.0:
		chill_t -= dt
		if chill_t <= 0.0:
			chill_stacks = 0
	if burn_t <= 0.0:
		return 0.0
	burn_t -= dt
	var dmg := burn_per_stack * burn_stacks * dt * marked_mult()
	if burn_t <= 0.0:
		burn_stacks = 0
		burn_per_stack = 0.0
	return dmg


func tint() -> Color:
	## The look of the status on the body: frozen ice, chill blue, burn
	## amber, blighted a sickly green, corked a dull brown, startled a pale
	## yellow.
	if frozen_t > 0.0:
		return Color(0.62, 0.86, 1.0)
	if chill_stacks > 0:
		return Color(0.8, 0.92, 1.0)
	if burning():
		return Color(1.0, 0.78, 0.55)
	if blighted():
		return Color(0.74, 0.92, 0.5)
	if corked():
		return Color(0.8, 0.68, 0.56)
	if startle_t > 0.0:
		return Color(1.0, 0.95, 0.7)
	return Color(1, 1, 1)
