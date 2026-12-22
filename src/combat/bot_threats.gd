extends RefCounted
## What the autoplay bot knows about the F4 threats (docs/THREATS_PLAN.md
## section 7), for arena_bot.gd's move(). It meets them the way a person of
## its kind would (run.bot_aim), at its own reaction time: it steps out of
## hostile ground, gives a flashing Hasted elite more room, may take a
## Mimic for a ball, and goes after a Ball Thief when little else presses.
## One per run, kept on the run; its rolls have a generator of their own.

const ThreatsS := preload("res://src/threats.gd")

## How often each kind of player takes a Mimic for a ball.
const FOOLED := {"careless": 1.0, "average": 0.5, "skilled": 0.2}
## Enemies are fled from inside this reach; a Hasted elite's flash and
## sprint widen it, and the push at its edge is this strong.
const REACH := 150.0
const HASTED_REACH := 210.0
const HASTED_EDGE := 0.4
## A wary bot keeps this far from a Mimic it has not spotted, and stands
## still to look at it when the pressure (the flee vector's length) is low.
const MIMIC_WIDE := 80.0
const LOOK_CALM := 0.3
## The Ball Thief is chased below this much pressure, more for a full sack
## and for one that is leaving; how near the bot gets (auto-aim takes the
## nearest); and what each kind of player adds to the pressure it accepts.
const THIEF_CALM := 0.3
const THIEF_SACK := 0.3
const THIEF_LEAVING := 0.35
const THIEF_NEAR := 95.0
const THIEF_KEEN := {"careless": -0.15, "average": 0.0, "skilled": 0.2}

var rng := RandomNumberGenerator.new()
var fooled_odds := 0.5
var keen := 0.0
## Counts for the run's result line.
var elites := 0
var powered := 0
var powers := 0
var mimics_caught := 0
var mimics_spotted := 0
var mimics_fooled := 0
## This think's view of the field.
var _arena = null
var _mimics: Array = []


static func of(a):
	## The run's own, made the first time the threats are on; null without
	## them, so a run with no threats plays as it always did.
	var run = a.run
	if run.threat_ring < ThreatsS.RING_POWERS:
		return null
	if not run.has_meta("bot_threats"):
		var made = new()
		made.begin(a)
		run.set_meta("bot_threats", made)
	var th = run.get_meta("bot_threats")
	th.look(a)
	return th


func begin(a) -> void:
	if a.fixed_seed != 0:
		rng.seed = hash("bot %d" % a.fixed_seed)
	else:
		rng.randomize()
	fooled_odds = float(FOOLED.get(a.run.bot_aim, 0.5))
	keen = float(THIEF_KEEN.get(a.run.bot_aim, 0.0))


func look(a) -> void:
	## Once a think: who is new on the field, and which Mimics lie about.
	_arena = a
	_mimics = []
	for e in a.enemies:
		if not e.alive:
			continue
		if e.kind == "mimic":
			_see_mimic(e)
		elif e.is_elite and e.kind != "thief" and not e.has_meta("bot_met"):
			if e.spawn_t > 0.0:
				continue
			e.set_meta("bot_met", true)
			elites += 1
			if e.powers != null:
				powered += 1
				powers += e.powers.list.size()


func _see_mimic(e) -> void:
	if not e.has_meta("bot_fooled"):
		# Decided once for each Mimic.
		e.set_meta("bot_fooled", rng.randf() < fooled_odds)
		mimics_fooled += 1 if e.get_meta("bot_fooled") else 0
	if e.brain.spotted and not e.has_meta("bot_spotted"):
		e.set_meta("bot_spotted", true)
		mimics_spotted += 1
	if e.brain.caught and not e.has_meta("bot_caught"):
		e.set_meta("bot_caught", true)
		mimics_caught += 1
	if e.disguised and e.spawn_t <= 0.0:
		_mimics.append(e)


func ignores(e) -> bool:
	## Not fled from: a Mimic in disguise looks like a ball, and a Ball
	## Thief never hurts.
	return e.disguised or e.kind == "thief"


func push(e, d: float) -> float:
	## How hard to back away from an enemy `d` away: 0 beyond its reach.
	## A Hasted elite that flashes or sprints is given room from the edge.
	if e.powers != null and (e.powers.flashing() or e.powers.sprinting()):
		return 0.0 if d >= HASTED_REACH else lerpf(1.0, HASTED_EDGE, d / HASTED_REACH)
	return maxf(0.0, (REACH - d) / REACH)


func ground(pos: Vector2) -> Vector2:
	## Out of molten ground and Volatile charges.
	return _arena.hostile.push(pos) * 1.5


func bait(pos: Vector2):
	## The nearest Mimic this bot takes for a ball, or null.
	var best = null
	var best_d := INF
	for m in _mimics:
		var d := pos.distance_squared_to(m.position)
		if m.get_meta("bot_fooled") and d < best_d:
			best_d = d
			best = m
	return best


func ball(pos: Vector2) -> Vector2:
	## Where the nearest "ball" lies: a pile, or a Mimic that fools the bot.
	var a = _arena
	var m = bait(pos)
	if m == null:
		return a.pickups.closest(pos)
	if a.pickups.remaining <= 0:
		return m.position
	var pile: Vector2 = a.pickups.closest(pos)
	if pos.distance_squared_to(pile) <= pos.distance_squared_to(m.position):
		return pile
	return m.position


func wary(pos: Vector2, pressure: float):
	## A Mimic the bot has seen through. Null: none in the way. A zero
	## vector: stand still and look at it (that spots it). Else the way
	## around it.
	var out = null
	for m in _mimics:
		if m.get_meta("bot_fooled"):
			continue
		var d := pos.distance_to(m.position)
		var seen: bool = not _arena.terrain.blocked(pos, m.position, 2.0)
		if d < ThreatsS.MIMIC_LOOK - 6.0 and d > ThreatsS.MIMIC_REACH + 6.0 and seen:
			if pressure < LOOK_CALM:
				return Vector2.ZERO
		if d < MIMIC_WIDE:
			var away: Vector2 = (pos - m.position) / d if d > 0.5 else Vector2.RIGHT
			var push: Vector2 = away * (1.0 + (MIMIC_WIDE - d) / MIMIC_WIDE)
			out = push if out == null else out + push
		elif pressure < 0.01 and d < 320.0 and _arena.pickups.remaining == 0:
			# Nothing else to do: go and catch it.
			var to: Vector2 = _arena.terrain.heading(pos, m.position, _arena.hero.radius()) * 0.7
			out = to if out == null else out + to
	return out


func chase(pos: Vector2, pressure: float) -> Vector2:
	## Toward the Ball Thief when little else presses: more so with a full
	## sack or when it is leaving.
	var a = _arena
	var t = a.director.thief()
	if t == null or t.spawn_t > 0.0:
		return Vector2.ZERO
	var calm: float = THIEF_CALM + keen + THIEF_SACK * t.brain.size() / 4.0
	if t.brain.way != Vector2.INF:
		calm += THIEF_LEAVING
	if pressure >= calm or pos.distance_to(t.position) < THIEF_NEAR:
		return Vector2.ZERO
	return a.terrain.heading(pos, t.position, a.hero.radius())


static func report(run) -> Dictionary:
	## The threats' part of the AUTOPLAY_RESULT line.
	var hurt := {}
	for cause: String in run.hurt_by:
		hurt[cause] = roundi(float(run.hurt_by[cause]))
	var out := {
		"threat_ring": run.threat_ring,
		"hurt_by": hurt,
		"thieves": run.thieves,
		"thieves_caught": run.thieves_caught,
		"thieves_away": run.thieves_away,
		"thief_lost": run.thief_lost,
		"mimics": run.mimics,
		"mimic_bites": run.mimic_bites,
		"corrupt_waves": run.corrupt_waves,
		"corrupt_clean": run.corrupt_clean,
		"night_caches": run.night_caches,
	}
	if run.has_meta("bot_threats"):
		var th = run.get_meta("bot_threats")
		out["elites_met"] = th.elites
		out["elites_powered"] = th.powered
		out["powers_met"] = th.powers
		out["mimics_fooled"] = th.mimics_fooled
		out["mimics_spotted"] = th.mimics_spotted
		out["mimics_caught"] = th.mimics_caught
	return out
