extends Node2D
## Data-driven enemy: every kind in Balance.ENEMY_KINDS shares this script.
## Peons swarm and drop nothing; elites are ball carriers (gold ring).
## Behaviors: chase, weave, hop, turret, blink, charge, orbit_ranged,
## burst_ranged, spawner, shieldcycle, exploder; magnet, mimic and thief
## have a brain of their own (brains.gd). An elite may carry powers
## (powers.gd).

const ItemFX := preload("res://src/fx/item_fx.gd")
const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")
const StatusS := preload("res://src/combat/status.gd")
const ThreatsS := preload("res://src/threats.gd")
const BrainsS := preload("res://src/combat/brains.gd")
const PowersS := preload("res://src/combat/powers.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")

var arena = null
var kind := "scrapper"
## The wave this enemy's stats come from (boss summons use an early wave);
## children it spawns or splits into inherit it.
var stat_wave := 1
var def := {}
var is_elite := false
var is_boss := false
var hp := 10.0
var max_hp := 10.0
var speed := 60.0
var contact_dmg := 6.0
var radius := 10.0
var ball_drop := 0
## Ember Pact's curse: an enraged elite (more HP, faster, harder hits).
var enraged := false
var hit_mult := 1.0
var alive := true
var shape := "circle"
var body_color := Color(1.0, 0.45, 0.3)

## Doubling Gate: `doubled` once it has passed the gate (it never doubles
## again); `copy` for the enemy the gate made (drops nothing, no credit).
var doubled := false
var copy := false

## F4 (docs/THREATS_PLAN.md): the powers it carries and the mind of its own
## (null: none); a Mimic in disguise, which nothing can aim at; and seen by
## the player (tips).
var powers = null
var brain = null
var disguised := false
var seen := false
## A piece or a false ball thrown out: its speed while it fades in.
var _thrown := Vector2.ZERO
## Hasted: how much faster its shot clock runs now.
var _rush := 1.0

var flash_t := 0.0
var spawn_t := 0.45
var contact_cd := 0.0
## Measured each step so the hero can lead its shots.
var vel_estimate := Vector2.ZERO

# Behavior state (only the fields for this kind's behavior are used).
var charge_state := "approach"
var charge_t := 0.0
var charge_cd := 1.5
var charge_dir := Vector2.ZERO
var orbit_dir := 1.0
var shot_cd := 1.2
const StrikeS := preload("res://src/combat/strike.gd")
var sidearm := false
var weapon := 0
var strafe_t := 0.0
var hop_t := 0.0
var blink_t := 2.0
var spawn_timer := 4.0
var shield_t := 0.0
var shielded := false
var fuse_t := -1.0
var weave_seed := 0.0
## Burn and chill from the hero's shots (status.gd).
var status := StatusS.new()
var weave_t := 0.0

var _speed_jitter := 1.0
var _tex: Texture2D = null
var _anim_t := 0.0
var _flip := false
var _strike_t := 0.0


func setup(enemy_kind: String, wave: int, arena_ref) -> void:
	arena = arena_ref
	kind = enemy_kind
	stat_wave = wave
	def = BalanceS.enemy_def(kind)
	var tex_path := "res://assets/sprites/enemy_%s.png" % kind
	if ResourceLoader.exists(tex_path):
		_tex = load(tex_path)
	is_elite = def["class"] == "elite"
	status.setup(false, is_elite)
	hp = BalanceS.enemy_hp(kind, wave, arena.run.area)
	max_hp = hp
	speed = float(def["speed"]) * BalanceS.enemy_speed_scale(wave)
	contact_dmg = float(def["dmg"])
	radius = float(def["radius"])
	shape = str(def["shape"])
	body_color = def["color"]
	if is_elite:
		ball_drop = BalanceS.elite_ball_drop(wave, arena.run.elite_ball_mult)
		if def.has("pieces"):
			ball_drop = roundi(ball_drop * ThreatsS.SPLITTER_PAY)
		if arena.run.ember == TuneS.PACT_OWED and kind not in ThreatsS.EXTRAS:
			enrage()
	var rng: RandomNumberGenerator = arena.rng
	_speed_jitter = rng.randf_range(0.9, 1.1)
	orbit_dir = 1.0 if rng.randf() < 0.5 else -1.0
	shot_cd = rng.randf_range(0.8, 1.6)
	strafe_t = rng.randf_range(0.0, 1.7)
	charge_cd = rng.randf_range(1.0, 2.2)
	blink_t = rng.randf_range(0.8, float(def.get("blink_interval", 2.2)))
	hop_t = rng.randf_range(0.0, 1.2)
	spawn_timer = rng.randf_range(2.0, float(def.get("spawn_interval", 5.0)))
	shield_t = rng.randf_range(0.0, 3.0)
	weave_seed = rng.randf() * TAU
	brain = BrainsS.make(str(def["behavior"]), self, arena)


func give_powers(list: Array) -> void:
	## The elite carries these from now on, and more balls for each.
	if list.is_empty():
		return
	powers = PowersS.new()
	powers.setup(self, list, arena)
	ball_drop = roundi(ball_drop * ThreatsS.pay_mult(list.size()))


func throw_out(by: Vector2, over: float) -> void:
	## Thrown `by` from where it stands while it fades in.
	spawn_t = over
	_thrown = by / over


func enrage() -> void:
	## Ember Pact's curse, on an elite as it spawns.
	enraged = true
	hp *= TuneS.EMBER_HP
	max_hp = hp
	speed *= TuneS.EMBER_SPEED
	hit_mult = TuneS.EMBER_DMG
	contact_dmg *= TuneS.EMBER_DMG


func step(dt: float) -> void:
	_anim_t += dt
	_strike_t = maxf(0, _strike_t - dt)
	flash_t = maxf(0.0, flash_t - dt)
	contact_cd = maxf(0.0, contact_cd - dt)
	if spawn_t > 0.0:
		if _thrown != Vector2.ZERO:
			position = arena.terrain.slide(position, _thrown * minf(dt, spawn_t), radius)
		spawn_t -= dt
		queue_redraw()
		return
	var burn := status.step(dt)
	if status.blighted():
		# Blight: a share of max HP a second, like a burn (no mark).
		burn += max_hp * TuneS.BLIGHT_RATE * dt
	if burn > 0.0:
		take_dot(burn)
		if not alive:
			return
	modulate = status.tint()
	if status.frozen():
		# Frozen: no moving, shooting or touching until it thaws.
		vel_estimate = Vector2.ZERO
		queue_redraw()
		return
	var pre := position
	var hero = arena.hero
	if hero != null and hero.alive:
		# Afterimage: a regular enemy near it moves and aims at it instead
		# (touches still find the real you).
		var goal = arena.ground.lure(self)
		if goal == null:
			goal = hero
		if absf(goal.position.x - position.x) > 4 and charge_state != "charge":
			_flip = goal.position.x < position.x
		var sf: float = arena.enemy_speed_mult() * status.speed_mult()
		var run = arena.run
		# Your slows (Static Field, Startle) multiply, down to a floor.
		var held := 1.0
		if run.static_k > 0:
			if position.distance_to(hero.position) < BalanceS.STATIC_RADIUS:
				held *= maxf(0.25, 1.0 - BalanceS.STATIC_SLOW * run.static_k)
		if status.startle_t > 0.0:
			held *= 1.0 - TuneS.STARTLE_SLOW
		sf *= maxf(TuneS.SLOW_FLOOR, held)
		if powers != null:
			_rush = powers.step(dt)
		if def["behavior"] == "shieldcycle":
			shield_t += dt
			var cycle := float(def.get("shield_on", 1.8)) + float(def.get("shield_off", 3.2))
			shielded = fmod(shield_t, cycle) < float(def.get("shield_on", 1.8))
		var far := position.distance_squared_to(goal.position) > 390 * 390
		var chasing := charge_state == "approach" and fuse_t < 0
		if brain != null:
			brain.step(dt, hero, sf)
		elif chasing and (far or arena.terrain.blocked(position, goal.position, radius)):
			if sidearm:
				shot_cd = maxf(shot_cd, 0.4)
			# Approach the last corner before resuming special movement.
			var dir: Vector2 = arena.terrain.heading(position, goal.position, radius)
			var pace := maxf(speed, 135.0 if far else 72.0)
			position += (dir * pace * _hurry(pace, sf) + _separation()) * dt
		else:
			_behave(dt, goal, sf)
			if sidearm:
				_step_shooting(dt, goal, 0.18)
		position = arena.terrain.slide(pre, position - pre, radius)
		# These look where they walk, but a Magnet's open end stays on you.
		if brain != null and kind != "magnet" and absf(position.x - pre.x) > 0.2:
			_flip = position.x < pre.x
		if def["behavior"] != "exploder" and alive:
			_try_contact(hero)
	vel_estimate = (position - pre) / maxf(dt, 0.0001)
	queue_redraw()


# ---------------------------------------------------------------- behaviors


func _behave(dt: float, hero, sf: float) -> void:
	match str(def["behavior"]):
		"chase":
			_move_chase(dt, hero, sf)
		"weave":
			_step_weave(dt, hero, sf)
		"hop":
			_step_hop(dt, hero, sf)
		"turret":
			_move_chase(dt, hero, sf)
			_step_shooting(dt, hero, 0.0)
		"blink":
			_move_chase(dt, hero, sf)
			_step_blink(dt, hero)
		"charge":
			_step_charge(dt, hero, sf)
		"orbit_ranged":
			_step_orbit(dt, hero, sf)
			_step_shooting(dt, hero, 0.0)
		"burst_ranged":
			_step_orbit(dt, hero, sf)
			_step_shooting(dt, hero, 0.25)
		"spawner":
			_move_chase(dt, hero, sf)
			_step_spawning(dt)
		"shieldcycle":
			_move_chase(dt, hero, sf)
		"exploder":
			_step_exploder(dt, hero, sf)


func _hurry(pace: float, sf: float) -> float:
	## The speed factor with a Hasted elite's sprint in it: for its walk
	## only (never a charge), and never past the slowest hero.
	if _rush <= 1.0:
		return sf
	return maxf(sf, minf(sf * _rush, ThreatsS.HASTE_TOP / maxf(pace, 1.0)))


func _move_chase(dt: float, hero, sf: float) -> void:
	var dir: Vector2 = (hero.position - position).normalized()
	sf = _hurry(speed * _speed_jitter, sf)
	position += (dir * speed * _speed_jitter * sf + _separation()) * dt


func _step_weave(dt: float, hero, sf: float) -> void:
	weave_t += dt
	var dir: Vector2 = (hero.position - position).normalized()
	var perp := dir.rotated(PI * 0.5) * sin(weave_t * 3.0 + weave_seed) * 0.8
	position += ((dir + perp).normalized() * speed * _speed_jitter * sf + _separation()) * dt


func _step_hop(dt: float, hero, sf: float) -> void:
	hop_t += dt
	var hop := float(def.get("hop_time", 0.45))
	var cycle := hop + float(def.get("rest_time", 0.75))
	if fmod(hop_t, cycle) < hop:
		var dir: Vector2 = (hero.position - position).normalized()
		position += (dir * speed * _speed_jitter * sf + _separation()) * dt


func _step_blink(dt: float, hero) -> void:
	blink_t -= dt
	if blink_t > 0.0:
		return
	blink_t = float(def.get("blink_interval", 2.2))
	var to_hero: Vector2 = hero.position - position
	var dist := to_hero.length()
	var jump := minf(float(def.get("blink_range", 90.0)), maxf(0.0, dist - 40.0))
	if jump > 8.0:
		arena.fx.burst(position, body_color, 5, 90.0)
		position += to_hero.normalized() * jump
		_strike_t = 0.4
		arena.fx.burst(position, body_color, 5, 90.0)


func _step_charge(dt: float, hero, sf: float) -> void:
	charge_cd = maxf(0.0, charge_cd - dt)
	match charge_state:
		"approach":
			_move_chase(dt, hero, sf)
			if charge_cd <= 0.0 and position.distance_to(hero.position) < 160.0:
				charge_state = "windup"
				charge_t = 0.5
				Sfx.play("charge_warn", 0.1)
		"windup":
			charge_t -= dt
			charge_dir = (hero.position - position).normalized()
			if charge_t <= 0.0:
				charge_state = "charge"
				charge_t = 0.55
		"charge":
			charge_t -= dt
			position += charge_dir * 380.0 * sf * dt
			if charge_t <= 0.0:
				charge_state = "approach"
				charge_cd = 2.8
				_strike_t = 0.24


func _step_orbit(dt: float, hero, sf: float) -> void:
	# Move-then-hold rhythm: the hold window keeps ranged orbiters hittable.
	strafe_t += dt
	if fmod(strafe_t, 1.7) < 1.1:
		var to_me: Vector2 = position - hero.position
		var ring_pos: Vector2 = hero.position + to_me.normalized().rotated(orbit_dir * 0.5) * 210.0
		var dir: Vector2 = (ring_pos - position).normalized()
		sf = _hurry(speed * _speed_jitter, sf)
		position += (dir * speed * _speed_jitter * sf + _separation()) * dt


func _step_shooting(dt: float, hero, fan: float) -> void:
	# Keep the warning visible after closing to melee or turning a corner.
	if sidearm and position.distance_squared_to(hero.position) < 92.0 * 92.0:
		shot_cd = maxf(0.4, shot_cd)
		return
	if arena.terrain.blocked(position, hero.position, 5) or status.corked():
		return
	shot_cd -= dt * _rush
	if shot_cd > 0.0:
		return
	shot_cd = float(def.get("shot_interval", 2.0))
	_strike_t = 0.4
	var count := int(def.get("burst", 1))
	if sidearm:
		shot_cd = 2.9
		count = 3 if stat_wave >= 11 else (2 if stat_wave >= 6 else 1)
	var damage := BalanceS.enemy_shot_dmg("sentry" if sidearm else kind, arena.wave)
	if sidearm:
		damage *= 0.70
		if weapon != 0:
			shot_cd = 3.65
			var type := StrikeS.BEAM if weapon == 1 else StrikeS.SHELL
			StrikeS.new().launch(self, type, hero.position, damage * hit_mult)
			return
	var aim: Vector2 = (hero.position - position).normalized()
	for i in count:
		var off := (float(i) - (count - 1) * 0.5) * fan
		var dir := aim.rotated(off)
		arena.spawn_enemy_bullet(
			position + dir * (radius + 4.0),
			dir * BalanceS.ENEMY_BULLET_SPEED,
			damage * hit_mult,
			self
		)


func _step_spawning(dt: float) -> void:
	if arena.frantic:
		return
	spawn_timer -= dt
	if spawn_timer > 0.0:
		return
	spawn_timer = float(def.get("spawn_interval", 5.0))
	_strike_t = 0.4
	var child := str(def.get("spawn_kind", "mite"))
	for i in int(def.get("spawn_count", 2)):
		arena.spawn_reinforcement(
			child, position + Vector2(arena.rng.randf_range(-20, 20), 14), stat_wave
		)
	arena.fx.burst(position, body_color, 8, 110.0)


func _step_exploder(dt: float, hero, sf: float) -> void:
	if fuse_t < 0.0:
		_move_chase(dt, hero, sf)
		if position.distance_to(hero.position) < float(def.get("fuse_range", 70.0)):
			fuse_t = float(def.get("fuse_time", 0.8))
			Sfx.play("charge_warn", 0.0, -2.0)
		return
	fuse_t -= dt
	if fuse_t <= 0.0:
		var blast := float(def.get("blast_radius", 90.0))
		# The real you, even if it chased the afterimage here.
		var you = arena.hero
		if you.position.distance_to(position) < blast:
			var guard: float = TuneS.EXPLODER_GUARD if arena.run.exploder_guard else 1.0
			you.take_damage(
				contact_dmg * arena.enemy_dmg_mult() * guard, false, false, kind + " blast"
			)
		arena.fx.burst(position, body_color, 26, 240.0)
		arena.fx.shake(8.0)
		Sfx.play("elite_die", 0.1)
		alive = false
		arena.on_enemy_died(self)


# ---------------------------------------------------------------- shared


func _separation() -> Vector2:
	var push := Vector2.ZERO
	for other in arena.enemies:
		if other == self or not other.alive or other.disguised:
			continue
		var d: Vector2 = position - other.position
		var min_d: float = (radius + other.radius) * 0.9
		var dist := d.length()
		if dist > 0.001 and dist < min_d:
			push += d / dist * (min_d - dist) * 4.0
	return push


func _try_contact(hero) -> void:
	if contact_cd > 0.0 or (brain != null and not brain.touches()):
		return
	if position.distance_to(hero.position) < radius + hero.radius():
		if hero.take_damage(contact_dmg * arena.enemy_dmg_mult(), false, false, kind):
			fed()
		contact_cd = BalanceS.CONTACT_COOLDOWN
		_strike_t = 0.4
		var thorns: float = arena.run.thorns_damage()
		if thorns > 0.0:
			arena.fx.accent(position, Vector2(0, -16), ItemFX.Cue.THORN)
			take_hit(thorns * status.marked_mult(), false)
		if arena.run.juggernaut and alive:
			position = arena.terrain.slide(
				position, (position - hero.position).normalized() * BalanceS.JUGGERNAUT_PUSH, radius
			)


func fed() -> void:
	## A hit of its own, a touch or a shot, landed on the hero (Vampiric).
	if powers != null:
		powers.landed()


func take_dot(amount: float) -> void:
	## Burn: no flash, and it burns through a shield and through plates.
	if not alive:
		return
	if powers != null:
		powers.hurt()
	hp -= amount
	if hp <= 0.0:
		alive = false
		arena.on_enemy_died(self)


func take_hit(amount: float, crit: bool) -> void:
	if not alive or spawn_t > 0.0:
		return
	if shielded or (powers != null and powers.soaks(amount)):
		flash_t = 0.06
		return
	if powers != null:
		powers.hurt()
	if brain != null:
		brain.struck()
		amount *= brain.taken_mult()
	hp -= amount
	flash_t = 0.08
	if crit:
		arena.fx.floater(position + Vector2(0, -radius - 6), "CRIT", Color(1.0, 0.8, 0.3), 13)
	if hp <= 0.0:
		alive = false
		arena.on_enemy_died(self)


# ---------------------------------------------------------------- drawing


func _side() -> float:
	return clampf(roundf(radius * 3.4), 40.0, 64.0)


func show_fall() -> void:
	arena.fx.fall(position, _tex, 4, _side(), _flip)


func _pose() -> Vector2i:
	var frame := int((_anim_t + weave_seed) * 10) % 8
	if spawn_t > 0.0:
		return Vector2i(frame, 0)
	if brain != null and brain.pose().x >= 0:
		return brain.pose()
	var warning: float = 1.0 if brain == null else brain.wind_up()
	match def["behavior"]:
		"magnet", "mimic", "thief":
			pass
		"charge":
			if charge_state == "windup":
				warning = charge_t / 0.5
			elif charge_state == "charge":
				return Vector2i(3 if charge_t > 0.32 else 4, 2)
		"turret", "orbit_ranged", "burst_ranged":
			warning = shot_cd / 0.3
		"blink":
			warning = blink_t / 0.3
		"spawner":
			warning = spawn_timer / 0.3
		"exploder":
			if fuse_t >= 0:
				warning = fuse_t / float(def["fuse_time"])
		_:
			if contact_cd <= 0 and arena.hero != null:
				var gap: float = (
					position.distance_to(arena.hero.position) - radius - arena.hero.radius()
				)
				warning = gap / maxf(1.0, speed * 0.2)
	if sidearm:
		warning = minf(warning, shot_cd / 0.38)
	if warning < 1.0:
		return Vector2i(clampi(int((1.0 - warning) * 3), 0, 2), 2)
	if _strike_t > 0:
		return Vector2i(clampi(3 + int((0.4 - _strike_t) * 12.5), 3, 7), 2)
	if flash_t > 0:
		return Vector2i(clampi(int((0.08 - flash_t) * 50), 0, 3), 3)
	if def["behavior"] == "hop":
		var hop := float(def["hop_time"])
		var t := fmod(hop_t, hop + float(def["rest_time"]))
		if t < hop:
			return Vector2i(int(t / hop * 8), 1)
	return Vector2i(frame, 1 if vel_estimate.length_squared() > 4 else 0)


func _draw() -> void:
	if brain != null and brain.draw_disguise():
		return
	var a := 1.0
	if spawn_t > 0.0:
		a = clampf(1.0 - spawn_t / 0.45, 0.1, 1.0) * 0.6
	var body := Color(body_color.r, body_color.g, body_color.b, a)
	var core := body.darkened(0.45)

	if def["behavior"] == "charge" and charge_state == "windup":
		var pulse := 0.5 + 0.5 * sin(charge_t * 40.0)
		draw_circle(Vector2.ZERO, radius + 5.0, Color(1.0, 0.3, 0.2, 0.35 * pulse))
		draw_line(Vector2.ZERO, charge_dir * 209.0, Color(1, 0.44, 0.18, 0.55), 3)
	if status.charges > 0:
		# Static Charge: a spark for each charge held.
		for i in status.charges:
			var at := Vector2.from_angle(TAU * i / TuneS.STATIC_AT - PI * 0.5) * (radius + 6.0)
			ItemFX.stamp(self, ItemFX.SPARK, at, _anim_t + i * 0.17, a)
	if fuse_t >= 0.0:
		var fpulse := 0.5 + 0.5 * sin(fuse_t * 50.0)
		var blast := float(def["blast_radius"])
		draw_circle(Vector2.ZERO, blast, Color(1, 0.25, 0.25, 0.08 + 0.08 * fpulse))
		draw_arc(Vector2.ZERO, blast, 0, TAU, 48, Color(1, 0.35, 0.25, 0.85), 2)
		draw_arc(
			Vector2.ZERO,
			blast * fuse_t / float(def["fuse_time"]),
			0,
			TAU,
			48,
			Color(1, 0.6, 0.45, 0.65),
			1.5
		)

	if enraged:
		# Ember Pact: a flickering ember glow under the elite.
		var flick := 0.5 + 0.5 * sin(_anim_t * 9.0 + weave_seed)
		draw_circle(Vector2.ZERO, radius + 8.0, Color(1.0, 0.28, 0.12, (0.12 + 0.1 * flick) * a))
		for i in 3:
			var ang := _anim_t * 2.2 + TAU * i / 3.0
			var at := Vector2.from_angle(ang) * (radius + 6.0) + Vector2(0, -3.0 * flick)
			ItemFX.stamp(self, ItemFX.FIRE, at, _anim_t + i * 0.22, 0.85 * a)
	if powers != null:
		powers.draw_under(radius, a)
	if brain != null:
		brain.draw_under(a)
	if _tex != null:
		var side := _side()
		var pose := _pose()
		if def["behavior"] == "blink" and blink_t < 0.3:
			a *= 0.6 + 0.38 * sin(blink_t * 40)
		var ranged: bool = sidearm or def["behavior"] in ["turret", "orbit_ranged", "burst_ranged"]
		if weapon != 0:
			var color := StrikeS.BLUE if weapon == 1 else StrikeS.GOLD
			draw_circle(Vector2(0, -radius - 6), 3.5, color)
		if ranged and shot_cd < 0.38:
			draw_arc(
				Vector2.ZERO,
				radius + 2,
				-PI / 2,
				TAU * (1 - shot_cd / 0.38) - PI / 2,
				24,
				Color("ff8375"),
				2
			)
		draw_set_transform(Vector2(0, radius * 0.9), 0, Vector2(1, 0.28))
		draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.4 * a))
		draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if _flip else 1, 1))
		var tint := Color(1, 1, 1, a)
		if flash_t > 0 and pose.y != 3:
			tint = Color(1.5, 1.4, 1.4, a)
		draw_texture_rect_region(
			_tex, Rect2(-side / 2, -side / 2, side, side), Rect2(pose * 40, Vector2i(40, 40)), tint
		)
	elif kind in ThreatsS.KINDS:
		ThreatFX.body(self, kind, radius, _anim_t + weave_seed, a, _flip)
	else:
		match shape:
			"circle":
				draw_circle(Vector2.ZERO, radius, body)
				draw_circle(Vector2.ZERO, radius * 0.55, core)
			"triangle":
				_draw_poly(3, radius + 2.0, body, core)
			"square":
				draw_rect(Rect2(-radius, -radius, radius * 2.0, radius * 2.0), body)
				draw_rect(Rect2(-radius * 0.5, -radius * 0.5, radius, radius), core)
			"diamond":
				_draw_poly(4, radius + 3.0, body, core)
			"hex":
				_draw_poly(6, radius + 2.0, body, core)
			"spike":
				_draw_star(radius + 4.0, body)
				draw_circle(Vector2.ZERO, radius * 0.45, core)

	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	ItemFX.ailments(self, status, radius, _anim_t + weave_seed)
	if shielded:
		draw_arc(Vector2.ZERO, radius + 6.0, 0, TAU, 24, Color(0.5, 0.9, 1.0, 0.9), 3.0)
	if is_elite or ball_drop > 0:
		var ring := Color(1.0, 0.38, 0.18, 0.95 * a) if enraged else Color(1.0, 0.82, 0.24, 0.9 * a)
		draw_arc(Vector2.ZERO, radius + 4.0, 0, TAU, 24, ring, 2.0)
	if flash_t > 0.0 and _tex == null:
		draw_circle(Vector2.ZERO, radius, Color(1, 1, 1, 0.65))
	if is_elite and hp < max_hp:
		var w := radius * 2.0
		var frac := clampf(hp / max_hp, 0.0, 1.0)
		var bar_y := -radius - 10.0
		draw_rect(Rect2(-w * 0.5, bar_y, w, 3.0), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-w * 0.5, bar_y, w * frac, 3.0), Color(0.4, 1.0, 0.5, 0.9))
	if powers != null:
		powers.draw_over(radius, a)
	if brain != null:
		brain.draw_over(a)


func _draw_poly(sides: int, r: float, body: Color, core: Color) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in sides:
		var ang := -PI * 0.5 + TAU * i / sides
		pts.append(Vector2.from_angle(ang) * r)
		cols.append(body)
	draw_polygon(pts, cols)
	draw_circle(Vector2.ZERO, r * 0.4, core)


func _draw_star(r: float, body: Color) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 8:
		var ang := TAU * i / 8.0
		var rad := r if i % 2 == 0 else r * 0.5
		pts.append(Vector2.from_angle(ang) * rad)
		cols.append(body)
	draw_polygon(pts, cols)
