extends RefCounted
## Owns one boss's signature move, including the warning before it lands.
## Never holds the owner. A dead Warden leaves no timer on the arena.
const Strike := preload("res://src/combat/strike.gd")
const Bank := preload("res://src/balance.gd")
enum { BASIC, GUARD, BURROW, TRIO, BATTERY, LASER, GRAVITY, CROSSFIRE }

var kind := BASIC
var seat := 0
var shield := false
var buried := false
var _timer := 3.0
var _stage := 0
var _turn := 0
var _target := Vector2.ZERO
var _last := Vector2.ZERO
var recover := 0.0


static func choose(fixed_seed: int) -> int:
	var dice := RandomNumberGenerator.new()
	if fixed_seed:
		dice.seed = hash("encounter %d" % fixed_seed)
	else:
		dice.randomize()
	return dice.randi_range(BASIC, CROSSFIRE)


static func spawn(a, style: int) -> void:
	a.run.boss_flawless = a.run.hp_frac() >= 0.5
	a.wardens.clear()
	for i in 3 if style == TRIO else 1:
		var b = a.BossS.new()
		b.arena = a
		b.setup(a.run.area, a.run.mega)
		b.kit.kind = style
		b.kit.seat = i
		if style == TRIO:
			b.max_hp /= 3.0
			b.hp = b.max_hp
			b._draw_scale *= 0.78
			b.radius *= 0.78
			b.kit._timer = 1.0 + i * 1.35
			b._orbit_dir = -1.0 if i == 1 else 1.0
			var offset := Vector2.from_angle(-PI / 2 + TAU * i / 3) * 195
			b.position = a.terrain.free_point(a.hero.position + offset, b.radius)
		else:
			b.position = a._edge_point(b.radius + 2.0)
		b.z_index = 4
		a.add_child(b)
		a.wardens.append(b)
	a.boss = a.wardens[0]
	a.fx.shake(8.0)


static func fraction(a) -> float:
	if a.boss == null:
		return 0.0
	var left := 0.0
	for b in a.wardens:
		if b.alive:
			left += maxf(b.hp, 0.0)
	var full: float = a.boss.max_hp * (3 if a.boss.kit.kind == TRIO else 1)
	return clampf(left / full, 0.0, 1.0)


func tick(b, hero, dt: float) -> void:
	recover = maxf(0.0, recover - dt)
	if shield:
		shield = b.arena.enemies.any(func(e): return e.alive)
	if buried:
		_dive(b, hero, dt)
		return
	if b.phase == 4 or b._move_state != "drift" or kind == BASIC:
		return
	if kind == GUARD:
		if not shield and _stage < 2 and b.hp <= b.max_hp * (0.78 if _stage == 0 else 0.38):
			_stage += 1
			b.arena.spawn_summons(5 if b.mega else 3)
			shield = not b.arena.enemies.is_empty()
			b.attacks.cancel()
		return
	_timer -= dt
	if _timer > 0.0 or b.attacks._pulse >= 0:
		return
	_turn += 1
	_timer = maxf(2.3, 4.6 * b._rate())
	match kind:
		TRIO:
			_timer = maxf(2.3, (3.8 if b.arena.wardens.size() > 1 else 2.7) * b._rate())
			match seat:
				0:
					_beam(b, hero, false)
				1:
					_shells(b, hero, 1)
				2:
					b.attacks.begin(b.position.angle_to_point(hero.position), 1, false)
		BURROW:
			buried = true
			_stage = 0
			_timer = 3.6
			_last = b.position
			b.vel_estimate = Vector2.ZERO
			Sfx.play("charge_warn")
		BATTERY:
			_shells(b, hero, 3 if b.mega or b.phase >= 2 else 2)
		LASER:
			_beam(b, hero, true)
		GRAVITY:
			Strike.new().launch(b, Strike.WELL, hero.position, _hit(b))
		CROSSFIRE:
			var axis := Vector2.from_angle(_turn * PI / 3.0)
			for i in 2:
				var at: Vector2 = hero.position + axis * (-154 if i == 0 else 154)
				Strike.new().launch(b, Strike.PORTAL, at, _hit(b), i * 0.38)


func _hit(b) -> float:
	return b._harder(Bank.BOSS_BULLET_DMG)


func _shells(b, hero, count: int) -> void:
	var axis := Vector2.from_angle(PI * _turn / 4)
	for i in count:
		var at: Vector2 = hero.position + axis * [0.0, 83.0, -83.0][i]
		Strike.new().launch(b, Strike.SHELL, at, _hit(b), 0.27 * i)


func _beam(b, hero, wide: bool) -> void:
	var aim: Vector2 = hero.position - b.position
	Strike.new().launch(b, Strike.BEAM, hero.position, _hit(b))
	if wide:
		for side in [-1, 1]:
			var at: Vector2 = b.position + aim.rotated(side * 0.48)
			Strike.new().launch(b, Strike.BEAM, at, _hit(b), 0.28)


func _dive(b, hero, dt: float) -> void:
	_timer -= dt
	if _stage < 3 and _timer <= 3.6 - 0.95 * _stage:
		_stage += 1
		_target = hero.position
		if _stage == 3:
			_target = b.arena.terrain.free_point(_target, b.radius)
		Strike.new().launch(b, Strike.SHELL, _target, _hit(b))
	_last = _last.move_toward(_target, 265.0 * dt)
	if _timer <= 0.0:
		b.position = _target
		buried = false
		_timer = 7.5
		recover = 0.75
		b.contact_cd = recover
		b.arena.fx.burst(b.position, Strike.GOLD, 18, 110.0)


func draw(b) -> void:
	if buried:
		var offset: Vector2 = _last - b.position
		for i in 3:
			var r := 8.0 + fmod(b.elapsed * 44.0 + i * 10, 30.0)
			b.draw_arc(offset, r, 0, TAU, 24, Color(Strike.GOLD, 1.0 - r / 40.0), 2.0)
		if _stage == 3:
			b.draw_arc(_target - b.position, b.radius + 5.0, 0, TAU, 36, Strike.GOLD, 3.0)
	elif shield:
		for e in b.arena.enemies:
			if e.alive:
				b.draw_line(Vector2.ZERO, e.position - b.position, Color(Strike.BLUE, 0.48), 2.0)
		var r: float = b.radius * b._draw_scale + 16.0
		b.draw_circle(Vector2.ZERO, r, Color(Strike.BLUE, 0.23))
		b.draw_arc(Vector2.ZERO, r, b.elapsed, b.elapsed + TAU, 8, Strike.BLUE, 3.5)
	elif kind == TRIO:
		var color: Color = [Strike.BLUE, Strike.GOLD, Strike.PINK][seat]
		b.draw_arc(
			Vector2.ZERO, b.radius + 9.0, -PI / 2, TAU * b.hp / b.max_hp - PI / 2, 48, color, 4.0
		)
