extends Node2D
## One telegraphed attack. The line or mark is committed when it lights up.
## Beams require a living source. A launched shell can outlive the gunner.
enum { BEAM, SHELL, WELL, PORTAL }
const Bank := preload("res://src/balance.gd")
const BLUE := Color("58e9ff")
const GOLD := Color("ffaf48")
const PINK := Color("f389ff")
var arena
var source
var cause := ""
var kind := 0
var warn_left := 0.0
var done := false
var extent := Vector2.ZERO
var size := 0.0
var damage := 0.0
var _warning := 0.0
var _flash := 0.18
var _fired := false


func launch(who, type: int, at: Vector2, hit: float, delay := 0.0) -> void:
	arena = who.arena
	source = who
	cause = "boss" if who.is_boss else who.kind
	kind = type
	damage = hit
	position = at
	_warning = 0.94 + delay
	size = 46.0 if who.is_boss else 34.0
	match type:
		BEAM:
			position = who.position
			size = 8.0 if who.is_boss else 5.0
			var dir := position.direction_to(at)
			var lo := 0.0
			var hi := 650.0
			for i in 10:
				var mid := (hi + lo) * 0.5
				if arena.terrain.blocked(position, position + dir * mid, size):
					hi = mid
				else:
					lo = mid
			extent = dir * lo
		WELL:
			size = 55.0
			_warning = 1.65
		PORTAL:
			position = arena.terrain.free_point(at, 8)
			extent = position.direction_to(arena.hero.position) * 55.0
	warn_left = _warning
	z_index = 6
	arena.add_child(self)
	arena.hazards.append(self)


func step(dt: float) -> void:
	if done:
		return
	if not _fired and kind != SHELL and (not is_instance_valid(source) or not source.alive):
		done = true
		return
	var hero = arena.hero
	if _fired:
		_flash -= dt
		done = _flash <= 0.0
	elif hero.alive:
		warn_left -= dt
		if kind == WELL and warn_left > 0.35:
			var pull: Vector2 = position - hero.position
			if pull.length() < 200.0:
				hero.position = arena.terrain.slide(
					hero.position, pull.limit_length(dt * 68.0), hero.radius()
				)
		if warn_left <= 0.0:
			_fired = true
			_impact(hero)
	queue_redraw()


func _impact(hero) -> void:
	if kind == PORTAL:
		for i in range(-2, 3):
			var dir := extent.normalized().rotated(i * 0.26)
			arena.spawn_enemy_bullet(position, dir * Bank.ENEMY_BULLET_SPEED, damage, source)
		return
	if kind == WELL:
		for i in 12:
			var dir := Vector2.from_angle(i * TAU / 12)
			arena.spawn_enemy_bullet(position, dir * Bank.ENEMY_BULLET_SPEED, damage, source)
	var nearest := position
	if kind == BEAM:
		nearest = Geometry2D.get_closest_point_to_segment(
			hero.position, position, position + extent
		)
	else:
		arena.fx.burst(position, GOLD if kind == SHELL else PINK, 10, 110.0)
	if hero.position.distance_to(nearest) < size + hero.radius():
		hero.take_damage(damage * arena.enemy_dmg_mult(), false, false, cause)


func _draw() -> void:
	if done:
		return
	var t := 1.0 - clampf(warn_left / _warning, 0.0, 1.0)
	if kind == BEAM:
		draw_line(Vector2.ZERO, extent, Color(BLUE, 0.22), size * 2.0)
		draw_line(Vector2.ZERO, extent, BLUE, size * 2.0 if _fired else 1.2)
		draw_line(Vector2.ZERO, extent * t, Color.WHITE, 3.0 if _fired else 1.5)
		return
	var color := GOLD if kind == SHELL else PINK
	if kind == PORTAL:
		draw_circle(Vector2.ZERO, 13.0, Color(PINK, 0.4))
		draw_arc(Vector2.ZERO, 17.0, t * TAU, (t + 0.8) * TAU, 28, PINK, 3.0)
		for i in range(-2, 3):
			draw_line(Vector2.ZERO, extent.rotated(i * 0.26), Color(PINK, t), 1.5)
		return
	if kind == WELL:
		for i in 3:
			draw_arc(
				Vector2.ZERO,
				200.0 - fmod(t * 3 + i / 3.0, 1.0) * 145,
				0,
				TAU,
				48,
				Color(PINK, 0.40),
				2.0
			)
	draw_circle(Vector2.ZERO, size, Color(color, 0.64 if _fired else 0.13))
	draw_arc(Vector2.ZERO, size, 0, TAU, 32, color, 2.0)
	draw_arc(Vector2.ZERO, size * (1.0 - t) + 1.0, 0, TAU, 32, color, 2.0)
	if kind == SHELL:
		for i in 4:
			var dir := Vector2.from_angle(i * PI / 2)
			draw_line(dir * (size - 5.0), dir * (size + 6.0), GOLD, 2.0)
		draw_circle(Vector2(0, -88 * (1.0 - t)), 4.5, Color.WHITE)
