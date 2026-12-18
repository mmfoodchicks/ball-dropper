extends Node2D
## Batch 2's things on the ground (D4b-i; docs/ITEM_WEB.md section 6): fire
## patches (Cinder Trail and Scorched Earth share one rule), Mason's
## Trowel's low walls and the Afterimage decoy. One node steps and draws
## them all, under the bodies.

const ItemFX := preload("res://src/fx/item_fx.gd")
const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")


class Decoy:
	## What a lured enemy sees instead of you: a still copy that takes no
	## harm (enemy.gd hands it to the moves and shots meant for you).
	var position := Vector2.ZERO
	var alive := true
	var t := 0.0
	var pose := Vector2i.ZERO
	var flip := false

	func radius() -> float:
		return 12.0

	func take_damage(_amount: float, _hazard := false, _shot := false) -> bool:
		return false


var arena = null
var run = null
## Fire patches: {pos, r, t, life}. Ground fire sets burns on enemies in it,
## never on you; frozen enemies don't catch.
var fires: Array = []
## Mason's Trowel walls: {a, b, t}. They stop enemy shots only.
var walls: Array = []
## Afterimage: the decoy while it lasts.
var decoy = null
var _trail_d := 0.0
var _last := Vector2.INF
var _image_t := 0.0
var _kills := 0


func step(dt: float) -> void:
	_step_fires(dt)
	for w: Dictionary in walls:
		w["t"] = float(w["t"]) - dt
	walls = walls.filter(func(w): return w["t"] > 0.0)
	_step_image(dt)
	queue_redraw()


func add_fire(pos: Vector2, r: float, life: float) -> void:
	## A burning patch; the oldest goes past the cap.
	fires.append({"pos": pos, "r": r, "t": life, "life": life})
	if fires.size() > TuneS.FIRE_CAP:
		fires.pop_front()


func _step_fires(dt: float) -> void:
	var hero = arena.hero
	if run.cinder_trail and hero.alive:
		# Cinder Trail: embers every so far you walk.
		if _last != Vector2.INF:
			_trail_d += hero.position.distance_to(_last)
		_last = hero.position
		if _trail_d >= TuneS.CINDER_EVERY:
			_trail_d = 0.0
			add_fire(hero.position, TuneS.CINDER_R, TuneS.CINDER_TIME)
	for f: Dictionary in fires:
		f["t"] = float(f["t"]) - dt
	fires = fires.filter(func(f): return f["t"] > 0.0)
	if fires.is_empty():
		return
	var per: float = run.dmg * BalanceS.BURN_SHARE
	for e in arena._live_targets():
		if not e.alive or e.status.fire_guard > 0.0 or e.status.frozen():
			continue
		for f: Dictionary in fires:
			if e.position.distance_to(f["pos"]) < float(f["r"]) + e.radius * 0.5:
				e.status.add_burn(per)
				e.status.fire_guard = TuneS.FIRE_GUARD
				break


func on_kill(e) -> void:
	## Mason's Trowel: every 8th kill (arena.gd skips doubled copies) leaves
	## a low wall where the enemy fell, across the line to you.
	if not run.trowel:
		return
	_kills += 1
	if _kills % TuneS.TROWEL_EVERY != 0:
		return
	var to_hero: Vector2 = arena.hero.position - e.position
	var across := to_hero.normalized().orthogonal() if to_hero.length() > 0.01 else Vector2.RIGHT
	var half := across * TuneS.TROWEL_LEN * 0.5
	walls.append({"a": e.position - half, "b": e.position + half, "t": TuneS.TROWEL_TIME})
	if walls.size() > TuneS.TROWEL_MAX:
		walls.pop_front()
	arena.fx.burst(e.position, Color(0.72, 0.68, 0.6), 8, 80.0)


func stops(from: Vector2, to: Vector2, r: float) -> bool:
	## An enemy shot that crosses a wall breaks on it.
	for w: Dictionary in walls:
		var pts := Geometry2D.get_closest_points_between_segments(from, to, w["a"], w["b"])
		if pts[0].distance_to(pts[1]) < TuneS.TROWEL_THICK * 0.5 + r:
			return true
	return false


func _step_image(dt: float) -> void:
	if decoy != null:
		decoy.t -= dt
		if decoy.t <= 0.0:
			decoy = null
	var hero = arena.hero
	if not run.afterimage or not hero.alive or arena.state != "fight":
		return
	_image_t += dt
	if _image_t >= TuneS.IMAGE_EVERY:
		_image_t = 0.0
		decoy = Decoy.new()
		decoy.position = hero.position
		decoy.t = TuneS.IMAGE_TIME
		decoy.pose = hero._pose()
		decoy.flip = hero._flip


func lure(e):
	## What e chases: the afterimage for a regular enemy near it, else null.
	if decoy == null or e.is_elite:
		return null
	if e.position.distance_to(decoy.position) > TuneS.IMAGE_R:
		return null
	return decoy


func _draw() -> void:
	for f: Dictionary in fires:
		var k: float = clampf(float(f["t"]) / float(f["life"]), 0.0, 1.0)
		var r: float = f["r"]
		var flick := 0.85 + 0.15 * sin(float(f["t"]) * 23.0 + r)
		draw_circle(f["pos"], r, Color(1.0, 0.42, 0.12, 0.22 * k))
		draw_circle(f["pos"], r * 0.55 * flick, Color(1.0, 0.68, 0.25, 0.3 * k))
		var age: float = f["life"] - f["t"]
		ItemFX.stamp(self, ItemFX.FIRE, f["pos"], age, k)
		if r >= 18:
			for side in [-1, 1]:
				ItemFX.stamp(
					self,
					ItemFX.FIRE,
					f["pos"] + Vector2(side * 0.48, 0.18) * r,
					age + 0.35 + side * 0.16,
					k
				)
	for w: Dictionary in walls:
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		var k: float = clampf(float(w["t"]) / 1.0, 0.25, 1.0)
		draw_line(a, b, Color(0.32, 0.29, 0.26, k), TuneS.TROWEL_THICK)
		draw_line(a, b, Color(0.72, 0.68, 0.6, k), TuneS.TROWEL_THICK - 4.0)
		var mid := (a + b) * 0.5
		var step := (b - a).normalized() * 10.0
		for i in range(-2, 3):
			var p := mid + step * i
			var n := (b - a).normalized().orthogonal() * (TuneS.TROWEL_THICK * 0.5 - 2.0)
			draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.9, 0.65, k))
			draw_line(p - n, p + n, Color(0.42, 0.38, 0.34, k), 1.0)
	if decoy != null and arena.hero._tex != null:
		var k: float = clampf(decoy.t / TuneS.IMAGE_TIME, 0.0, 1.0)
		for i in 4:
			var y := fposmod(i * 12 + k * 48, 48) - 24
			draw_rect(
				Rect2(decoy.position + Vector2(-13, y), Vector2(26, 1)),
				Color(0.5, 0.95, 1, k * 0.55)
			)
		draw_set_transform(decoy.position, 0, Vector2(-1 if decoy.flip else 1, 1))
		draw_texture_rect_region(
			arena.hero._tex,
			Rect2(-28, -28, 56, 56),
			Rect2(decoy.pose * 40, Vector2i(40, 40)),
			Color(0.6, 0.85, 1.0, 0.55 * k)
		)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
