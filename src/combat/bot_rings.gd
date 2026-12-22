extends RefCounted
## How the autoplay bot meets the boss's Nightfall ring (nightfall.gd): as a
## person would. It notices the ring one reaction time after it appears,
## then makes for the opening, still giving way to whatever comes close,
## until it is out. `a` is the arena.

## How much the way out counts against fleeing from the rest.
const PULL := 2.2
## It aims this far past the ring, so it walks through and not up to it.
const PAST := 60.0


static func sees(a) -> bool:
	## Is there a ring it has noticed and is still inside?
	if a.boss == null or a.boss.night == null or not a.boss.night.out():
		return false
	var night = a.boss.night
	var from: float = a.hero.position.distance_to(night.centre)
	return night.age >= a.run.bot_reaction and from < night.radius_now() + PAST * 0.5


static func way_out(a, flee: Vector2) -> Vector2:
	## `flee`: the bot's push away from enemies, shots and fire.
	var night = a.boss.night
	var goal: Vector2 = night.centre + Vector2.from_angle(night.way) * (night.radius_now() + PAST)
	var way: Vector2 = a.terrain.heading(a.hero.position, goal, a.hero.radius())
	return (way * PULL + flee * 1.4).limit_length(1.0)
