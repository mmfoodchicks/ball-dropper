extends Node2D
## Final-wave boss. HP-gated phases, three and from ring 6 four (GDD:
## multiple attack phases + arena hazards). setup(area, mega) scales HP per
## campaign area; the mega boss (the Eclipse, end of the 20-wave mega run) is
## bigger, faster and fires denser patterns. Phases:
##   P1  (100-70%): radial bullet rings + aimed fans
##   P2  (70-35%):  adds telegraphed charges and peon summons
##   P3  (35-0%):   adds a rotating bullet spiral and burning hazard zones
##   P4  (20-0%):   Nightfall, from ring 6 (nightfall.gd): rings of shots
##                  close in on the hero instead of the spiral
## After BOSS_ENRAGE_AFTER seconds (twice that for the mega boss) it
## enrages: faster attacks and harder hits, ramping every 15 seconds.

const KitS := preload("res://src/combat/boss_kit.gd")
const Patterns := preload("res://src/combat/boss_patterns.gd")
const ItemFX := preload("res://src/fx/item_fx.gd")
const NightFX := preload("res://src/fx/nightfall_fx.gd")
const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")
const StatusS := preload("res://src/combat/status.gd")
const NightS := preload("res://src/combat/nightfall.gd")

var arena = null
var hp := BalanceS.BOSS_HP
var max_hp := BalanceS.BOSS_HP
var radius := BalanceS.BOSS_RADIUS
var is_elite := true
## The Huntress Statue's bonus is for elites, not bosses.
var is_boss := true
var alive := true
var phase := 1

var flash_t := 0.0
var contact_cd := 0.0
var elapsed := 0.0
## Burn and chill from the hero's shots; the boss slows but never freezes.
var status := StatusS.new()
## Measured each step so the hero can lead its shots.
var vel_estimate := Vector2.ZERO

var _move_state := "drift"
var _charge_t := 0.0
var _charge_dir := Vector2.ZERO
var _orbit_dir := 1.0
var _orbit_flip_t := 3.0
## Seconds without a line of fire; past FLANK_AFTER the boss re-routes to
## a spot that has one (terrain.flank_point), refreshed every second.
const FLANK_AFTER := 2.0
var _no_lof_t := 0.0
var _flank := Vector2.ZERO
var _flank_t := 0.0

var _tex: Texture2D = preload("res://assets/sprites/boss.png")
var _strike_t := 0.0

var kit := KitS.new()
var attacks := Patterns.new()
var _ring_t := 1.6
var _aimed_t := 2.2
var _charge_cd := 3.0
var _summon_t := 4.0
var _spiral_t := 0.0
var _spiral_angle := 0.0
var _hazard_t := 2.5
## Mega boss tuning: attack timers scale by _pace, rings gain _extra shots.
var mega := false
var _pace := 1.0
var _extra := 0
var _draw_scale := 1.0
## Enrage steps so far (0: calm).
var enrage := 0
## The fourth phase's rings (null before it).
var night = null


func setup(area: int, is_mega: bool) -> void:
	mega = is_mega
	attacks.roll(arena.fixed_seed if arena != null else 0)
	status.setup(true, true)
	hp = BalanceS.boss_hp(area, mega)
	max_hp = hp
	if mega:
		# Drawn bigger, but the body keeps the normal boss's radius: at 44 px
		# it could not fit the 72 px gaps between edge crates and walls, so
		# it froze when the hero stood in a corner.
		_pace = 0.8
		_extra = 6
		_draw_scale = 1.35


func step(dt: float, hero) -> void:
	if not alive:
		return
	flash_t = maxf(0.0, flash_t - dt)
	contact_cd = maxf(0.0, contact_cd - dt)
	elapsed += dt
	_strike_t = maxf(0, _strike_t - dt)
	var pre := position
	_update_phase()
	_update_enrage()
	kit.tick(self, hero, dt)
	var burn := status.step(dt)
	if burn > 0.0:
		take_dot(burn)
		if not alive:
			return
	modulate = status.tint()
	if kit.buried or kit.recover > 0.0:
		vel_estimate = Vector2.ZERO
		queue_redraw()
		return
	_move(dt, hero)
	position = arena.terrain.slide(pre, (position - pre) * status.speed_mult(), radius)
	_attacks(dt, hero)
	_contact(hero)
	vel_estimate = (position - pre) / maxf(dt, 0.0001)
	queue_redraw()


func _update_phase() -> void:
	var frac: float = arena.boss_fraction()
	var new_phase := 1
	if (
		frac <= ThreatsS.NIGHTFALL_AT
		and arena.run.threat_ring >= ThreatsS.RING_NIGHT
		and arena.wardens.size() == 1
		and targetable()
	):
		new_phase = 4
	elif frac <= BalanceS.BOSS_PHASE3_FRAC:
		new_phase = 3
	elif frac <= BalanceS.BOSS_PHASE2_FRAC:
		new_phase = 2
	if new_phase != phase:
		phase = new_phase
		Sfx.play("boss_roar")
		arena.fx.shake(10.0)
		arena.fx.floater(
			position + Vector2(0, -radius - 16), "PHASE %d" % phase, Color(1, 0.5, 0.4), 20
		)
		if phase == 4:
			attacks.cancel()
			night = NightS.new()
			night.setup(self)
			arena.threat_met.emit("nightfall")


func _update_enrage() -> void:
	var after := BalanceS.BOSS_ENRAGE_AFTER * (2.0 if mega else 1.0)
	if elapsed < after:
		return
	var stage := mini(
		1 + int((elapsed - after) / BalanceS.BOSS_ENRAGE_STEP), BalanceS.BOSS_ENRAGE_MAX
	)
	if stage == enrage:
		return
	if enrage == 0:
		Sfx.play("boss_roar")
		arena.fx.shake(12.0)
		arena.fx.floater(position + Vector2(0, -radius - 24), "ENRAGED", Color(1, 0.25, 0.2), 30)
		if arena.run.autoplay:
			print("AUTOPLAY: boss enraged at %ds" % int(elapsed))
	enrage = stage


func _rate() -> float:
	## Attack timer scale: the mega boss's pace, faster as it enrages.
	return _pace / (1.0 + BalanceS.BOSS_ENRAGE_RATE * enrage)


func _harder(damage: float) -> float:
	return damage * (1.0 + BalanceS.BOSS_ENRAGE_DMG * enrage)


func _move(dt: float, hero) -> void:
	match _move_state:
		"drift":
			_orbit_flip_t -= dt
			if _orbit_flip_t <= 0.0:
				_orbit_flip_t = arena.rng.randf_range(2.5, 4.5)
				_orbit_dir = -_orbit_dir
			var to_hero: Vector2 = hero.position - position
			var dist := to_hero.length()
			# Line of fire, not the whole body: a hero hugging a crate is
			# still shootable, and testing the body width there parked the
			# boss at the crate corner forever.
			var no_lof: bool = arena.terrain.blocked(
				position, hero.position, BalanceS.BOSS_LINE_OF_FIRE
			)
			_no_lof_t = _no_lof_t + dt if no_lof else 0.0
			if dist > 360 or no_lof:
				var goal: Vector2 = hero.position
				if _no_lof_t > FLANK_AFTER:
					_flank_t -= dt
					if _flank_t <= 0.0:
						_flank_t = 1.0
						_flank = arena.terrain.flank_point(
							hero.position, position, radius, BalanceS.BOSS_LINE_OF_FIRE
						)
					goal = _flank
				var route: Vector2 = arena.terrain.heading(position, goal, radius)
				position += route * dt * (150.0 if dist > 360 else 85.0)
				return
			var dir := to_hero.normalized()
			var tangent := dir.rotated(PI * 0.5) * _orbit_dir
			var radial := dir * clampf((dist - 180.0) * 0.02, -1.0, 1.0)
			position += (radial + tangent * 0.55).normalized() * BalanceS.BOSS_SPEED * dt
		"windup":
			_charge_t -= dt
			_charge_dir = (hero.position - position).normalized()
			if _charge_t <= 0.0:
				_move_state = "charge"
				_charge_t = 0.55
				Sfx.play("boss_roar", 0.2, -6.0)
		"charge":
			_charge_t -= dt
			position += _charge_dir * 460.0 * dt
			if _charge_t <= 0.0:
				_move_state = "drift"


func _attacks(dt: float, hero) -> void:
	if kit.shield:
		return
	if kit.kind == KitS.TRIO and phase < 4:
		attacks.step(dt, self)
		return
	_ring_t -= dt
	if phase == 4:
		# Nightfall already closes passages. Keep its original ring and fan.
		if _ring_t <= 0.0:
			_ring_t = 3.4 * _rate()
			_strike_t = 0.5
			var count := 18 + _extra
			var base: float = arena.rng.randf() * TAU
			for i in count:
				_shoot(Vector2.from_angle(base + TAU * i / count))
	else:
		if _ring_t <= Patterns.WARN and _move_state == "drift" and attacks._pulse < 0:
			_ring_t = maxf(1.45, (2.6 if phase < 3 else 3.4) * _rate())
			attacks.begin(position.angle_to_point(hero.position), phase, mega)
		attacks.step(dt, self)
	_aimed_t -= dt
	if (
		_aimed_t <= 0.0
		and not arena.terrain.blocked(position, hero.position, BalanceS.BOSS_LINE_OF_FIRE)
	):
		_aimed_t = 1.5 * _rate()
		_strike_t = 0.5
		var aim: Vector2 = (hero.position - position).normalized()
		_fire_fan(aim)
	if phase < 4 and kit.kind != KitS.BASIC:
		return
	if phase >= 2:
		if _move_state == "drift":
			_charge_cd -= dt
			if _charge_cd <= 0.0 and attacks._pulse < 0 and (night == null or not night.out()):
				_charge_cd = 4.2 * _rate()
				_move_state = "windup"
				_charge_t = 0.6
				Sfx.play("charge_warn", 0.0, -2.0)
		_summon_t -= dt
		if _summon_t <= 0.0:
			_summon_t = 6.0 * _pace
			arena.spawn_summons(4 if mega else 3)
	if phase == 3:
		_spiral_t -= dt
		if _spiral_t <= 0.0:
			_spiral_t = 0.09
			_spiral_angle += 0.38
			_shoot(Vector2.from_angle(_spiral_angle))
			_shoot(Vector2.from_angle(_spiral_angle + PI))
	if phase >= 3:
		_hazard_t -= dt
		if _hazard_t <= 0.0:
			_hazard_t = 5.0 * _rate()
			arena.spawn_hazard(hero.position)
			arena.spawn_hazard(arena.random_arena_point())
	if night != null:
		night.step(dt, hero, _move_state != "drift")


func _fire_fan(aim: Vector2) -> void:
	match attacks.fan if phase < 4 else 0:
		1:
			# Twin fans, safe straight down the middle.
			for side in [-1, 1]:
				for i in (3 if mega else 2):
					_shoot(aim.rotated(side * (0.21 + 0.18 * i)))
		2:
			# Fast outside, slower centre. A sidestep clears the centre lane.
			for i in range(-2, 3):
				_shoot(aim.rotated(i * (0.23 if mega else 0.16)), 0.70 + 0.18 * abs(i))
		_:
			var fan := [-0.44, -0.22, 0.0, 0.22, 0.44] if mega else [-0.22, 0.0, 0.22]
			for off in fan:
				_shoot(aim.rotated(off))


func _shoot(dir: Vector2, speed_scale := 1.0) -> void:
	arena.spawn_enemy_bullet(
		position + dir * (radius + 6.0),
		dir * BalanceS.ENEMY_BULLET_SPEED * speed_scale,
		_harder(BalanceS.BOSS_BULLET_DMG),
		self
	)


func _contact(hero) -> void:
	if contact_cd > 0.0 or not hero.alive:
		return
	if position.distance_to(hero.position) < radius + hero.radius():
		hero.take_damage(_harder(BalanceS.BOSS_CONTACT_DMG), false, false, "boss")
		contact_cd = BalanceS.CONTACT_COOLDOWN
		var thorns: float = arena.run.thorns_damage()
		if thorns > 0.0:
			take_hit(thorns * status.marked_mult(), false)


func targetable() -> bool:
	return alive and not kit.shield and not kit.buried


func take_dot(amount: float) -> void:
	if not targetable():
		return
	hp -= amount
	if hp <= 0.0:
		alive = false
		arena.on_boss_died(self)


func take_hit(amount: float, crit: bool) -> void:
	if not targetable():
		return
	hp -= amount
	flash_t = 0.06
	if crit:
		arena.fx.floater(position + Vector2(0, -radius - 8), "CRIT", Color(1.0, 0.8, 0.3), 14)
	if hp <= 0.0:
		alive = false
		arena.on_boss_died(self)


func show_fall() -> void:
	arena.fx.fall(position, _tex, _row() + 4, 112 * _draw_scale, false, 1.2)


func _row() -> int:
	## This phase's first row on the sheet (five a phase). Without rows for
	## the fourth, it fights on in the third's.
	return mini(phase, _tex.get_height() / 320) * 5 - 5


func _pose() -> Vector2i:
	var row := _row()
	if _move_state == "windup":
		return Vector2i(clampi(int((0.6 - _charge_t) * 5), 0, 2), row + 2)
	if _move_state == "charge":
		return Vector2i(3 if _charge_t > 0.3 else 4, row + 2)
	if _strike_t > 0.2:
		return Vector2i(clampi(int((0.5 - _strike_t) * 10) + 3, 3, 5), row + 2)
	var until := minf(_aimed_t, _ring_t)
	if until < 0.3:
		return Vector2i(clampi(int((0.3 - until) * 10), 0, 2), row + 2)
	if _strike_t > 0:
		return Vector2i(6 if _strike_t > 0.1 else 7, row + 2)
	if flash_t > 0:
		return Vector2i(0 if flash_t > 0.03 else 1, row + 3)
	return Vector2i(int(elapsed * 10) % 8, row + (1 if phase >= 3 else 0))


func _tint() -> Color:
	## Over the sheet. The fourth phase is painted in its night colours, for
	## both bosses; without those rows it is darkened here.
	if flash_t > 0:
		return Color(1.35, 1.25, 1.25)
	if phase == 4:
		return NightFX.DUSK if _row() < 15 else Color.WHITE
	# The Eclipse: dimmed, cold violet.
	return Color(0.75, 0.6, 1.0) if mega else Color.WHITE


func _draw() -> void:
	kit.draw(self)
	if kit.buried:
		return
	var core: Color
	match phase:
		1:
			core = Color(0.7, 0.42, 1.0)
		2:
			core = Color(1.0, 0.62, 0.24)
		3:
			core = Color(1.0, 0.3, 0.43)
		_:
			core = NightFX.MOON
	if phase < 4:
		attacks.draw(self, radius * _draw_scale + 5.0)
	if night != null:
		NightFX.ring(self, night, night.centre - position)
	if _move_state == "windup":
		var pulse := 0.5 + 0.5 * sin(_charge_t * 40.0)
		draw_line(Vector2.ZERO, _charge_dir * 500.0, Color(1.0, 0.3, 0.2, 0.35 * pulse), 4.0)
		draw_circle(Vector2.ZERO, radius * _draw_scale + 8.0, Color(1.0, 0.3, 0.2, 0.3 * pulse))
	var pose := _pose()
	var aura := radius * _draw_scale
	draw_circle(Vector2.ZERO, aura + 6.0, Color(core.r, core.g, core.b, 0.16))
	if enrage > 0:
		# Enraged: a red ring that pulses faster as it ramps.
		var beat := 0.5 + 0.5 * sin(elapsed * (5.0 + enrage))
		draw_arc(
			Vector2.ZERO, aura + 10.0, 0, TAU, 48, Color(1.0, 0.2, 0.15, 0.4 + 0.4 * beat), 3.0
		)
	draw_arc(Vector2.ZERO, aura + 4.0, 0, TAU, 48, Color(1.0, 0.82, 0.24, 0.65), 2.0)
	if phase == 4:
		NightFX.corona(self, aura, elapsed)
	var half := 56.0 * _draw_scale
	draw_texture_rect_region(
		_tex,
		Rect2(-half, -half, half * 2.0, half * 2.0),
		Rect2(pose * 64, Vector2i(64, 64)),
		_tint()
	)
	ItemFX.ailments(self, status, aura, elapsed)
