extends RefCounted
## Dawnlight (docs/PHASE_F_PLAN.md, F5): "The Eclipse is smaller every time."
## Falling in an Eclipse from wave FROM_WAVE on leaves a light in that ring.
## Each light makes the ring's next Eclipse easier; the ring's clear puts
## them out. A first try is never changed, and no try is for nothing, which
## matters most once the Town has nothing left to buy. No autoloads here, so
## the smoke suite can check it.
##
## Dying on purpose wins nothing: reaching FROM_WAVE takes as long as a real
## try, and a real try that fails leaves the same light.

const FROM_WAVE := 10
const MOST := 8
## More damage dealt and less damage taken, a light.
const STEP := 0.05


static func earned(run) -> bool:
	return run.mega and run.wave >= FROM_WAVE


static func dealt(lights: int) -> float:
	return 1.0 + STEP * clampi(lights, 0, MOST)


static func taken(lights: int) -> float:
	return 1.0 - STEP * clampi(lights, 0, MOST)


static func title(lights: int) -> String:
	return "DAWNLIGHT  %d of %d" % [lights, MOST]


static func effect(lights: int) -> String:
	var pct := roundi(100.0 * STEP * lights)
	return "+%d%% damage, −%d%% damage taken" % [pct, pct]


static func panel_lines(lights: int) -> Array:
	## The Eclipse's panel, before the run.
	if lights <= 0:
		return ["Reach wave %d and a light stays here for your next try." % FROM_WAVE]
	return [title(lights), effect(lights)]


static func fall_lines(lights: int) -> Array:
	## The end of an Eclipse that left a light.
	return [title(lights), "In the next Eclipse here: " + effect(lights)]
