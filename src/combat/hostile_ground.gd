extends Node2D
## Ground that hurts the hero, and only the hero (docs/THREATS_PLAN.md
## sections 2, 5 and 6): the trail of a Molten elite, the dark pools of a
## corrupted wave, and the charge a Volatile elite leaves where it falls.
## Crimson and violet, never the orange of the hero's own fire. Every patch
## warms up before it hurts, and is drawn at its real reach.

const ThreatsS := preload("res://src/threats.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")
const TuneS := preload("res://src/item_tuning.gd")

const MOLTEN := 0
const DARK := 1

var arena = null
## {pos, kind, age, warm, life, r, dps, cause}
var patches: Array = []
## {pos, t}: Volatile charges, counting down.
var charges: Array = []


func add_patch(pos: Vector2, kind: int) -> void:
	var dark := kind == DARK
	(
		patches
		. append(
			{
				"pos": pos,
				"kind": kind,
				"age": 0.0,
				"warm": ThreatsS.POOL_WARM if dark else ThreatsS.MOLTEN_WARM,
				"life": ThreatsS.POOL_LIFE if dark else ThreatsS.MOLTEN_LIFE,
				"r": ThreatsS.POOL_R if dark else ThreatsS.MOLTEN_R,
				"dps": ThreatsS.POOL_DPS if dark else ThreatsS.MOLTEN_DPS,
				"cause": "dark pool" if dark else "molten ground",
			}
		)
	)
	if patches.size() > ThreatsS.PATCH_CAP:
		patches.pop_front()


func add_charge(pos: Vector2) -> void:
	charges.append({"pos": pos, "t": ThreatsS.VOLATILE_FUSE})
	Sfx.play("charge_warn", 0.0, -2.0)


func step(dt: float) -> void:
	var hero = arena.hero
	var worst := 0.0
	var cause := ""
	for p: Dictionary in patches:
		p["age"] = float(p["age"]) + dt
		# One patch hurts at a time, however many overlap.
		if live(p) and float(p["dps"]) > worst:
			if hero.position.distance_to(p["pos"]) < float(p["r"]):
				worst = p["dps"]
				cause = p["cause"]
	patches = patches.filter(func(p): return p["age"] < p["warm"] + p["life"])
	if worst > 0.0 and hero.alive:
		hero.take_damage(worst * dt, true, false, cause)
	for c: Dictionary in charges:
		c["t"] = float(c["t"]) - dt
		if c["t"] <= 0.0:
			_burst(c["pos"])
	charges = charges.filter(func(c): return c["t"] > 0.0)
	queue_redraw()


func live(p: Dictionary) -> bool:
	## Past its warm-up: it hurts now.
	return p["age"] >= p["warm"]


func _burst(pos: Vector2) -> void:
	## A Volatile charge goes off: a hit like an exploder's (a block, a miss
	## and Blast Plate all work on it).
	var hero = arena.hero
	var col: Color = ThreatsS.POWERS["volatile"]["color"]
	arena.fx.ring(pos, ThreatsS.VOLATILE_R, col)
	arena.fx.burst(pos, col, 22, 220.0)
	arena.fx.shake(6.0)
	Sfx.play("elite_die", 0.1)
	if hero.alive and hero.position.distance_to(pos) < ThreatsS.VOLATILE_R:
		var guard: float = TuneS.EXPLODER_GUARD if arena.run.exploder_guard else 1.0
		hero.take_damage(
			ThreatsS.VOLATILE_DMG * arena.enemy_dmg_mult() * guard, false, false, "volatile blast"
		)


func fade() -> void:
	## The wave is over: the ground goes quiet (charges still go off).
	patches.clear()
	queue_redraw()


func push(pos: Vector2, margin := 14.0) -> Vector2:
	## The bot's way out: away from ground that hurts or is about to, and
	## from charges it can still outrun.
	var out := Vector2.ZERO
	for p: Dictionary in patches:
		var d := pos.distance_to(p["pos"])
		var reach: float = float(p["r"]) + margin
		if d < reach:
			var away: Vector2 = (pos - p["pos"]).normalized() if d > 0.5 else Vector2.RIGHT
			out += away * (0.6 + (reach - d) / reach)
	for c: Dictionary in charges:
		var d := pos.distance_to(c["pos"])
		var reach := ThreatsS.VOLATILE_R + margin
		if d < reach:
			var away: Vector2 = (pos - c["pos"]).normalized() if d > 0.5 else Vector2.RIGHT
			out += away * 2.0
	return out


func _draw() -> void:
	for p: Dictionary in patches:
		var warm := clampf(float(p["age"]) / float(p["warm"]), 0.0, 1.0)
		var left := float(p["warm"]) + float(p["life"]) - float(p["age"])
		ThreatFX.patch(self, p["kind"], p["pos"], p["r"], p["age"], warm, clampf(left / 0.4, 0, 1))
	for c: Dictionary in charges:
		ThreatFX.charge(self, c["pos"], ThreatsS.VOLATILE_R, c["t"], ThreatsS.VOLATILE_FUSE)
