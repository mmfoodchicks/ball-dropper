extends Node2D
## Ground that hurts the hero, and only the hero (docs/THREATS_PLAN.md
## section 2): the trail of a Molten elite and the charge a Volatile elite
## leaves where it falls. Crimson, never the orange of the hero's own fire.
## A patch warms up before it hurts, spares a graze, and is drawn at its
## real reach.

const ThreatsS := preload("res://src/threats.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")
const TuneS := preload("res://src/item_tuning.gd")

var arena = null
## {pos, age}: molten ground.
var patches: Array = []
## {pos, t}: Volatile charges, counting down.
var charges: Array = []
## How long the hero has stood in live ground without a break.
var _inside := 0.0


func add_patch(pos: Vector2) -> void:
	patches.append({"pos": pos, "age": 0.0})
	if patches.size() > ThreatsS.PATCH_CAP:
		patches.pop_front()


func add_charge(pos: Vector2) -> void:
	charges.append({"pos": pos, "t": ThreatsS.VOLATILE_FUSE})
	Sfx.play("charge_warn", 0.0, -2.0)


func step(dt: float) -> void:
	var hero = arena.hero
	var inside := false
	for p: Dictionary in patches:
		p["age"] = float(p["age"]) + dt
		# However many overlap, the ground hurts once.
		inside = inside or (live(p) and hero.position.distance_to(p["pos"]) < ThreatsS.MOLTEN_R)
	patches = patches.filter(func(p): return p["age"] < ThreatsS.MOLTEN_WARM + ThreatsS.MOLTEN_LIFE)
	_inside = _inside + dt if inside else 0.0
	if _inside >= ThreatsS.GROUND_GRACE and hero.alive:
		hero.scorch(ThreatsS.MOLTEN_DPS * dt, "molten ground")
	for c: Dictionary in charges:
		c["t"] = float(c["t"]) - dt
		if c["t"] <= 0.0:
			_burst(c["pos"])
	charges = charges.filter(func(c): return c["t"] > 0.0)
	queue_redraw()


func live(p: Dictionary) -> bool:
	## Past its warm-up: it hurts now.
	return p["age"] >= ThreatsS.MOLTEN_WARM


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
	## The wave is over: the ground goes quiet and charges fizzle out, so
	## nothing is left to go off in the next one.
	for c: Dictionary in charges:
		arena.fx.burst(c["pos"], Color(0.62, 0.6, 0.66), 7, 70.0)
	patches.clear()
	charges.clear()
	_inside = 0.0
	queue_redraw()


func push(pos: Vector2, margin := 14.0) -> Vector2:
	## The bot's way out: away from ground that hurts or is about to, and
	## from charges.
	var out := Vector2.ZERO
	for p: Dictionary in patches:
		out += _away(pos, p["pos"], ThreatsS.MOLTEN_R + margin)
	for c: Dictionary in charges:
		out += _away(pos, c["pos"], ThreatsS.VOLATILE_R + margin) * 1.6
	return out


func _away(pos: Vector2, from: Vector2, reach: float) -> Vector2:
	var d := pos.distance_to(from)
	if d >= reach:
		return Vector2.ZERO
	var dir := (pos - from) / d if d > 0.5 else Vector2.RIGHT
	return dir * (0.6 + (reach - d) / reach)


func _draw() -> void:
	for p: Dictionary in patches:
		var warm := clampf(float(p["age"]) / ThreatsS.MOLTEN_WARM, 0.0, 1.0)
		var left: float = ThreatsS.MOLTEN_WARM + ThreatsS.MOLTEN_LIFE - float(p["age"])
		ThreatFX.patch(self, p["pos"], ThreatsS.MOLTEN_R, p["age"], warm, clampf(left / 0.4, 0, 1))
	for c: Dictionary in charges:
		ThreatFX.charge(self, c["pos"], ThreatsS.VOLATILE_R, c["t"], ThreatsS.VOLATILE_FUSE)
