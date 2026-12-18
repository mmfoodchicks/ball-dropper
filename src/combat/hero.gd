extends Node2D
## The player avatar. HP lives on RunState (single source of truth for HUD
## and persistence). Fires automatically at the aim direction: manual right
## stick if held, otherwise auto-aim at the nearest enemy (GDD accessibility).

const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")

var arena = null
var run = null
var alive := true
var god := false

var iframes := 0.0
var moving := false

var _fire_acc := 0.0
var _aim := Vector2.RIGHT
## How far the aimed-at enemy is (a lob lands there).
var _aim_dist := -1.0
var _no_dmg_t := 99.0
var _tex: Texture2D = null
var _anim_t := 0.0
var _flip := false
var _stride := 0.0
var _attack_t := 0.0
var _windup := -1
var _hurt_t := 0.0
## Own blast: the hurt flash turns orange.
var _self_hurt := false
## Was the hero firing last step (Anchor slows the feet while it fires).
var _firing := false
## Stormcaller: time to the next strike.
var _storm_t := 0.0
## Wild Eye: the enemy it settled on, kept until it dies or slips away.
var _wild = null
## Hot Barrel: 0 cold, 1 after HOT_RISE s of firing at a target.
var heat := 0.0
## Ball Feed: balls owed to the feed this second.
var _feed_acc := 0.0
## Where the hero last moved (the Doubling Gate floats that way).
var last_move := Vector2.ZERO
## Batch 2 (D4a-i): how fast you moved last step (Slipstream); Clean
## Barrel's volleys left this wave (arena.gd refills them) and whether this
## volley is one; time since a hit landed on you (Spotless); Echo Step's
## volleys waiting to fire again; Spiral Barrel's turn; Burst Trigger's
## volleys left in this burst and the gap to the next; the shots of the
## volley being fired ([direction, damage]).
var velocity := Vector2.ZERO
var clean_left := 0
var _clean_volley := false
var spotless_t := 0.0
var _echoes: Array = []
var _spiral := 0.0
var _burst_left := 0
var _burst_t := 0.0
var _dirs: Array = []
var _accent: Color


func _ready() -> void:
	_accent = BalanceS.HERO_COLORS[run.character_id]
	var tex_path := "res://assets/sprites/anim_%s.png" % run.character_id
	if ResourceLoader.exists(tex_path):
		_tex = load(tex_path)


func radius() -> float:
	return BalanceS.HERO_RADIUS


func step(dt: float, move_dir: Vector2, manual_aim: Vector2) -> void:
	if not alive:
		return
	if god:
		run.hp = run.max_hp
	iframes = maxf(0.0, iframes - dt)
	_no_dmg_t += dt
	spotless_t += dt
	_anim_t += dt
	_attack_t = maxf(0, _attack_t - dt)
	_hurt_t = maxf(0, _hurt_t - dt)
	var before := position
	if run.regen > 0.0:
		run.heal(run.regen * dt)
	if run.coal_heal > 0.0 and run.hp < run.max_hp and _near_burning():
		run.heal(run.coal_heal * dt)

	moving = move_dir.length() > 0.05
	if moving:
		last_move = move_dir.normalized()
		position = arena.terrain.slide(
			position, move_dir.limit_length(1.0) * speed() * dt, radius()
		)

	var distance := position.distance_to(before)
	velocity = (position - before) / dt if dt > 0.0 else Vector2.ZERO
	moving = distance > 0.01
	_stride = fmod(_stride + minf(distance / 15.0, dt * 12.0), 8.0)
	var target = _pick_target() if arena.state != "loot" else null
	_aim_dist = position.distance_to(target.position) if target != null else -1.0
	if manual_aim.length() > 0.2:
		_aim = manual_aim.normalized()
	elif target != null:
		# Lead the shot by projected bullet flight time, or orbiting enemies
		# sidestep every bullet.
		var to_t: Vector2 = target.position - position
		var flight: float = to_t.length() / maxf(run.bullet_speed, 1.0)
		var predicted: Vector2 = target.position + target.vel_estimate * flight
		if predicted.distance_squared_to(position) > 0.01:
			_aim = (predicted - position).normalized()
	elif moving:
		_aim = move_dir.normalized()
	# Latch sprite facing only on a clear horizontal aim, so aiming straight
	# up/down doesn't flicker the flip.
	if absf(_aim.x) > 0.2:
		_flip = _aim.x < 0.0

	# Auto-fire while any target exists (or when manually aiming).
	var want_fire := target != null or manual_aim.length() > 0.2
	_firing = want_fire
	if run.hot_barrel:
		# Heats while it has a target to fire at; cools without one.
		var d := dt / TuneS.HOT_RISE if target != null else -dt / TuneS.HOT_FALL
		heat = clampf(heat + d, 0.0, 1.0)
	if run.ball_feed and want_fire:
		_feed(dt)
	var rate: float = fire_rate()
	_windup = -1
	if run.storm:
		# Stormcaller strikes on its own clock while there is a target.
		_storm_t += dt
		if _storm_t >= BalanceS.STORM_PERIOD:
			if target != null:
				_storm_t -= BalanceS.STORM_PERIOD
				arena.storm_strike()
			else:
				_storm_t = BalanceS.STORM_PERIOD
	if want_fire:
		_fire_acc += dt * rate
		if run.burst_fire:
			_step_burst(dt)
		else:
			while _fire_acc >= 1.0:
				_fire_acc -= 1.0
				_fire_volley()
		# Reserve the final third of each firing interval for anticipation.
		if _fire_acc >= 0.66 and not run.burst_fire:
			_windup = clampi(int((_fire_acc - 0.66) * 9.0), 0, 2)
	else:
		# Ready to fire the moment a target shows (one volley stored, with
		# Burst Trigger too). Idle time only finishes the volley in progress:
		# a burst's borrowed volleys are paid back while firing. Paid with
		# idle time, which a plain hero wastes, they were extra volleys
		# whenever kiting lost the target (second reviewer's rule).
		_fire_acc = minf(_fire_acc + dt * rate, minf(floorf(_fire_acc), 0.0) + 0.999)
		_burst_left = 0
	if not _echoes.is_empty():
		_step_echoes(dt)
	queue_redraw()


func _step_burst(dt: float) -> void:
	## Burst Trigger: once a volley is stored, fire three BURST_GAP apart,
	## borrowing two; the pause that follows pays them back at your fire
	## rate, so volleys a second don't change (second reviewer: storing
	## three while idle gave it extra volleys).
	if _burst_left <= 0 and _fire_acc >= 1.0:
		_burst_left = TuneS.BURST_N
		_burst_t = 0.0
	_burst_t -= dt
	while _burst_left > 0 and _burst_t <= 0.0:
		_burst_left -= 1
		_fire_acc -= 1.0
		_burst_t += TuneS.BURST_GAP
		_fire_volley()


func _step_echoes(dt: float) -> void:
	## Echo Step: each volley fires again from where you stood, at half
	## damage, with the same payloads (Grab Bag's draw too).
	for echo: Dictionary in _echoes.duplicate():
		echo["t"] = float(echo["t"]) - dt
		if echo["t"] > 0.0:
			continue
		_echoes.erase(echo)
		arena.shots.grab = str(echo["grab"])
		var from: Vector2 = echo["pos"]
		for shot: Array in echo["dirs"]:
			var dir: Vector2 = shot[0]
			arena.spawn_bullet(
				from + dir * (radius() - 2.0),
				dir * run.bullet_speed,
				float(shot[1]) * TuneS.ECHO_SHARE,
				run.bullet_radius,
				run.pierce,
				false,
				false,
				0,
				null,
				float(echo["reach"])
			)
		arena.shots.grab = ""


func _fire_volley() -> void:
	## One volley through the pattern stage: the fan ahead, the rear shots,
	## each shot strayed by the jitter, and the forms' extra beats.
	var n: int = run.projectiles
	if run.overcharge and run.hp_frac() > 0.5:
		n += 1
	if _attack_t <= 0.07:
		_attack_t = 0.2
	run.volleys += 1
	var charged: bool = run.burst_interval > 0 and run.volleys % run.burst_interval == 0
	var sure: bool = run.sure_crit_every > 0 and run.volleys % run.sure_crit_every == 0
	var dmg: float = run.dmg
	_dirs = []
	_clean_volley = clean_left > 0
	if _clean_volley:
		clean_left -= 1
	if run.grab_bag:
		arena.shots.grab = str(TuneS.GRAB[arena.rng.randi() % TuneS.GRAB.size()])
	for i in n:
		_shot(_aim.rotated((float(i) - (n - 1) * 0.5) * run.spread), dmg, charged, sure)
	for i in run.rear_shots:
		var back := (-_aim).rotated((float(i) - (run.rear_shots - 1) * 0.5) * run.spread)
		_shot(back, dmg, false, false)
	for i in run.side_shots:
		var off: float = (float(i) - (run.side_shots - 1) * 0.5) * run.spread
		_shot(_aim.rotated(PI * 0.5 + off), dmg, false, false)
		_shot(_aim.rotated(-PI * 0.5 + off), dmg, false, false)
	var swarm: bool = run.swarm_every > 0 and run.volleys % run.swarm_every == 0
	if swarm and arena.bullets.size() < BalanceS.SHOT_CAP:
		for i in BalanceS.SWARM_SHOTS:
			_shot(_aim.rotated(TAU * i / BalanceS.SWARM_SHOTS), dmg, false, false)
	if run.spiral_shots > 0:
		# Spiral Barrel: shots evenly round you, turning a little each volley.
		_spiral = fmod(_spiral + TuneS.SPIRAL_STEP, TAU)
		for i in run.spiral_shots:
			var way := Vector2.from_angle(_spiral + TAU * i / run.spiral_shots)
			_shot(way, dmg * TuneS.SPIRAL_SHARE, false, false)
	if run.echo_step:
		_echoes.append(
			{
				"t": TuneS.ECHO_DELAY,
				"pos": position,
				"dirs": _dirs.duplicate(),
				"grab": arena.shots.grab,
				"reach": _aim_dist
			}
		)
	arena.shots.grab = ""
	_clean_volley = false
	Sfx.play("shoot", 0.08, -6.0)


func _feed(dt: float) -> void:
	## Ball Feed: FEED_RATE balls a second leave the next Sieve's throw
	## (never the balls already thrown once); they still count as earned.
	_feed_acc += dt * TuneS.FEED_RATE
	while _feed_acc >= 1.0:
		_feed_acc -= 1.0
		if run.sieve_throw() > 0:
			run.spend(1)


func live_bonus() -> float:
	## The hero's share of the live damage bucket (docs/ITEM_WEB.md section
	## 3), read when a shot is fired: Momentum Coil pays while moving and
	## costs while standing; Anchor pays while standing; Crowd Surfer counts
	## the field, Red Line reads the clock, Ball Feed pays while it has
	## balls to eat. The bucket's other parts are added at the hit
	## (shots.gd), and the whole sum multiplies damage once.
	var bonus := 0.0
	if run.momentum_k > 0:
		var k: float = BalanceS.MOMENTUM_GAIN - 1.0 if moving else BalanceS.MOMENTUM_LOSS - 1.0
		bonus += k * run.momentum_k
	if run.anchor_k > 0 and not moving:
		bonus += (BalanceS.ANCHOR_GAIN - 1.0) * run.anchor_k
	if run.crowd_surfer:
		bonus += minf(TuneS.CROWD_MAX, TuneS.CROWD_PER * arena.field_count())
	if run.red_line:
		var frantic: bool = arena.frantic and arena.clock_total > 0.0
		bonus += TuneS.red_line(arena.clock_frac(), frantic, arena.has_clock())
	if run.ball_feed and run.sieve_throw() > 0:
		bonus += TuneS.FEED_BONUS
	if _clean_volley:
		bonus += TuneS.CLEAN_BONUS
	if run.spotless:
		var spells: float = floorf(spotless_t / TuneS.SPOTLESS_EVERY)
		bonus += minf(TuneS.SPOTLESS_MAX, TuneS.SPOTLESS_PER * spells)
	return bonus


func speed() -> float:
	## Move speed now: Anchor slows the feet while firing.
	var s: float = run.move_speed
	if _firing and run.anchor_k > 0:
		s *= pow(BalanceS.ANCHOR_SLOW, run.anchor_k)
	return s


func fire_rate() -> float:
	## Volleys a second now (Recoil Spring and Hot Barrel; item_tuning.gd).
	## The shop shows the cold barrel.
	return TuneS.hot_rate(TuneS.fire_rate(run), run, heat)


func _pick_target():
	## The nearest enemy auto-aim can see; with Wild Eye, a random one,
	## held until it dies or slips out of sight.
	if not run.wild_eye:
		return arena.nearest_enemy(position)
	var keep = _wild
	if keep != null and (not keep.alive or position.distance_to(keep.position) > run.aim_reach):
		keep = null
	if keep != null and arena.terrain.blocked(position, keep.position, run.bullet_radius):
		keep = null
	if keep == null:
		keep = arena.random_target(position, arena.rng.randf())
	_wild = keep
	return keep


func _shot(dir: Vector2, dmg: float, charged: bool, sure: bool) -> void:
	if run.jitter > 0.0:
		dir = dir.rotated(arena.rng.randfn(0.0, run.jitter))
	_dirs.append([dir, dmg])
	var speed: float = run.bullet_speed
	if run.slipstream:
		# Slipstream: your movement toward the shot's way is added to it.
		speed += maxf(0.0, velocity.dot(dir)) * TuneS.SLIP_SHARE
	arena.spawn_bullet(
		position + dir * (radius() - 2.0),
		dir * speed,
		dmg,
		run.bullet_radius,
		run.pierce,
		charged,
		sure,
		0,
		null,
		_aim_dist
	)


func _near_burning() -> bool:
	for e in arena.enemies:
		if e.alive and e.status.burning():
			if e.position.distance_to(position) < BalanceS.COAL_RADIUS:
				return true
	var b = arena.boss
	return (
		b != null
		and b.alive
		and b.status.burning()
		and b.position.distance_to(position) < BalanceS.COAL_RADIUS
	)


func self_hit(amount: float) -> void:
	## Caught by your own blast: no flinch and no i-frames (it must not
	## shield you), but a ready ward takes it like any hit.
	if not alive or god:
		return
	if run.kinetic_shield and _no_dmg_t >= run.shield_recharge:
		_no_dmg_t = 0.0
		arena.fx.floater(position + Vector2(0, -22), "BLOCKED", Color(0.5, 0.9, 1.0), 14)
		return
	spotless_t = 0.0
	run.hp -= amount
	run.self_damage += amount
	run.damage_taken += amount
	run.wave_damage += amount
	_hurt_t = 0.12
	_self_hurt = true
	Sfx.play("self_blast", 0.1)
	arena.fx.burst(position, Color(1.0, 0.55, 0.2), 8, 110.0)
	if run.self_blasts <= BalanceS.SELF_BLAST_NOTES:
		arena.fx.floater(position + Vector2(0, -24), "OWN BLAST", Color(1.0, 0.6, 0.25), 15)
	if arena.boss != null and run.hp < run.max_hp * 0.5:
		run.boss_flawless = false
	_check_down()


func take_damage(amount: float, from_hazard := false, from_shot := false) -> void:
	## `from_shot`: an enemy's bullet (Padded Coat), not a touch or a blast.
	if not alive or god:
		return
	if not from_hazard and iframes > 0.0:
		return
	if run.kinetic_shield and not from_hazard and _no_dmg_t >= run.shield_recharge:
		_no_dmg_t = 0.0
		arena.fx.floater(position + Vector2(0, -22), "BLOCKED", Color(0.5, 0.9, 1.0), 14)
		Sfx.play("bounce", 0.1)
		return
	if run.dodge > 0.0 and not from_hazard and arena.rng.randf() < run.dodge:
		# Close Shave: the hit misses, and you get the same safe beat a
		# hit would give, so a miss really replaces a hit.
		iframes = BalanceS.HERO_IFRAMES + run.iframe_bonus
		arena.fx.floater(position + Vector2(0, -22), "MISS", Color(0.85, 0.9, 1.0), 14)
		return
	_no_dmg_t = 0.0
	spotless_t = 0.0
	# Damage-taken reductions multiply, then stop at the floor.
	var mult: float = run.dmg_taken_mult
	if not moving:
		mult *= run.still_taken_mult
	if from_shot:
		mult *= run.shot_taken_mult
	var taken: float = amount * maxf(mult, BalanceS.DMG_TAKEN_FLOOR) * run.area_dmg_mult
	run.hp -= taken
	run.wave_damage += taken
	run.damage_taken += taken
	if arena.frantic:
		run.frantic_damage += taken
	if arena.boss != null and run.hp < run.max_hp * 0.5:
		run.boss_flawless = false
	if not from_hazard:
		_hurt_t = 0.24
		_self_hurt = false
		iframes = BalanceS.HERO_IFRAMES + run.iframe_bonus
		Sfx.play("hurt", 0.1)
		Sfx.buzz(40)
		arena.fx.shake(7.0)
		arena.fx.burst(position, Color(0.45, 0.85, 1.0), 6, 90.0)
	_check_down()


func _check_down() -> void:
	if run.hp <= 0.0:
		if run.second_wind_ready:
			run.second_wind_ready = false
			run.hp = run.max_hp * run.second_wind_frac
			iframes = 1.5
			Sfx.play("second_wind")
			arena.fx.floater(position + Vector2(0, -24), "SECOND WIND", Color(0.5, 1.0, 0.7), 18)
			arena.fx.burst(position, Color(0.5, 1.0, 0.7), 20, 200.0)
		else:
			run.hp = 0.0
			alive = false
			arena.on_hero_died()


func show_fall() -> void:
	arena.fx.fall(position, _tex, 8, 56.0, _flip, 1.1)


func _pose() -> Vector2i:
	if _hurt_t > 0:
		return Vector2i(clampi(int((0.24 - _hurt_t) / 0.03), 0, 7), 7)
	var action := _windup
	if _attack_t > 0.0 and (_attack_t > 0.09 or action < 0):
		action = clampi(3 + int((0.2 - _attack_t) * 25), 3, 7)
	if moving:
		# Columns always follow the feet. Changing arm pose cannot reset a step.
		var run_rows := [3, 3, 3, 4, 5, 6, 6, 1]
		return Vector2i(int(_stride), run_rows[action] if action >= 0 else 1)
	if action >= 0:
		return Vector2i(action, 2)
	return Vector2i(int(_anim_t * 10) % 8, 0)


func _draw() -> void:
	var a := 1.0
	if iframes > 0.0:
		a = 0.78 + 0.22 * sin(iframes * 40.0)
	if _tex != null:
		var pose := _pose()
		draw_circle(Vector2.ZERO, 20.0, Color(_accent, 0.11))
		draw_arc(Vector2.ZERO, 19.0, 0.35, PI - 0.35, 22, Color(_accent, 0.75), 2.0)
		draw_set_transform(Vector2(0, 15), 0, Vector2(1, 0.28))
		draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.45))
		draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if _flip else 1, 1))
		var tint := Color(1, 1, 1, a)
		if _hurt_t > 0:
			tint = Color(1.0, 0.7, 0.35, a) if _self_hurt else Color(1.0, 0.56, 0.62, a)
		draw_texture_rect_region(
			_tex, Rect2(-28, -28, 56, 56), Rect2(pose * 40, Vector2i(40, 40)), tint
		)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if _attack_t > 0.0:
			draw_circle(_aim * 22.0, 24.0 * _attack_t, Color(_accent, 0.8))
	else:
		draw_circle(Vector2.ZERO, radius() + 4.0, Color(0.35, 0.85, 1.0, 0.14 * a))
		draw_circle(Vector2.ZERO, radius(), Color(0.35, 0.85, 1.0, a))
		draw_circle(Vector2.ZERO, radius() * 0.5, Color(0.9, 1.0, 1.0, a))
	# Aim tick.
	var tip := _aim * 27.0
	draw_line(_aim * 20.0, tip, Color(_accent, a), 2.0)
	if run.kinetic_shield and _no_dmg_t >= run.shield_recharge:
		draw_arc(Vector2.ZERO, 21.0, 0, TAU, 32, Color("82dbfc"), 1.5)
