extends Node2D
## The companions (D2c; docs/ITEM_WEB.md rule 8 and section 6): small
## bodies that follow the hero and act on their own. They can't be hurt and
## don't block enemies. Their shots are the hero's shots at a share of the
## damage, with the on-hit payloads but no flight, pattern or live bonus
## (shots.gd, spawn_pal), and they count toward the shot cap. At most
## TuneS.PAL_BODY_MAX bodies: the shop stops offering more (upgrades.gd).
##
## The arena steps this while the hero is up, between waves and while
## looting too; only a fight fires, heals, blocks or delivers.

const TuneS := preload("res://src/item_tuning.gd")
const BalanceS := preload("res://src/balance.gd")
const UpgradesS := preload("res://src/upgrades.gd")
const PickupsS := preload("res://src/combat/pickups.gd")
const TEX := {
	"gun": preload("res://assets/sprites/pal_gun_drone.png"),
	"ghost": preload("res://assets/sprites/pal_ghost.png"),
	"fetch": preload("res://assets/sprites/pal_fetch_drone.png"),
	"medic": preload("res://assets/sprites/pal_medic.png"),
	"pup": preload("res://assets/sprites/pal_guard_pup.png"),
	"plinko": preload("res://assets/sprites/ball.png"),
	"courier": preload("res://assets/sprites/pal_courier.png"),
	"parcel": preload("res://assets/sprites/pal_parcel.png"),
}
## Sprites with two frames side by side (spinning rotors).
const FRAMES := {"gun": 2, "fetch": 2, "courier": 2}
## Guard Pup: it hops instead of walking (the owner's ask): hops a second
## while it moves, how high, and how much it squashes on landing.
const HOP_RATE := 11.0
const HOP_HIGH := 8.0
const HOP_SQUASH := 0.16
## The run field that counts each kind of body.
const KINDS := {
	"gun": "gun_drones",
	"ghost": "ghosts",
	"fetch": "fetch_drones",
	"pup": "guard_pups",
	"plinko": "plinko_pals",
	"medic": "medic",
}
## On-screen pixels per sprite pixel (the sprites are baked at 4×).
const ART := 1.5 / 4.0

var arena
var run
var bodies: Array = []
var parcels: Array = []
var courier := {}
var _clock := 0.0
var _medic_t := 0.0
## Seconds into the fight until the Courier sets off; below 0, not coming.
var _courier_in := -1.0
## Enemy shots a pup has already gone for this step.
var _claimed: Array = []


func setup(a) -> void:
	arena = a
	run = a.run


func wanted(kind: String) -> int:
	## Bodies of this kind the run has (one Medic however many copies).
	if kind == "medic":
		return mini(run.medic, 1)
	return int(run.get(KINDS[kind]))


func _sync() -> void:
	## Bodies follow the run's copies: new ones appear at the hero.
	for kind: String in KINDS:
		var have := 0
		for b: Dictionary in bodies:
			have += 1 if b["kind"] == kind else 0
		var want := wanted(kind)
		while have < want:
			bodies.append(_body(kind))
			have += 1
		while have > want:
			for i in range(bodies.size() - 1, -1, -1):
				if bodies[i]["kind"] == kind:
					bodies.remove_at(i)
					break
			have -= 1


func _body(kind: String) -> Dictionary:
	var b := {
		"kind": kind,
		"pos": arena.hero.position,
		"vel": Vector2.ZERO,
		"t": 0.0,
		"aim": Vector2.RIGHT,
		"flash": 0.0,
		"face": 1.0,
		"carry": [],
		"goal": null,
		"hits": {},
		"hop": 0.0,
		"free": 0.0,
		"home": false,
	}
	if kind == "plinko":
		b["vel"] = Vector2.from_angle(arena.rng.randf() * TAU) * TuneS.PLINKO_SPEED
	return b


func new_wave() -> void:
	## A wave starts: the Courier decides whether it comes this time.
	parcels.clear()
	courier = {}
	_courier_in = -1.0
	if run.courier > 0 and arena.rng.randf() < TuneS.courier_chance(run.courier):
		_courier_in = arena.rng.randf_range(TuneS.COURIER_AFTER.x, TuneS.COURIER_AFTER.y)


func end_wave() -> void:
	## Parcels are gone when the wave ends, even one a drone is carrying.
	parcels.clear()
	courier = {}
	_courier_in = -1.0
	for b: Dictionary in bodies:
		b["carry"] = b["carry"].filter(func(d: Dictionary) -> bool: return not d.has("stat"))
		if b["goal"] is Dictionary and b["goal"].has("stat"):
			b["goal"] = null


func step(dt: float) -> void:
	_clock += dt
	_sync()
	var k: float = TuneS.OVERCLOCK if run.overclock else 1.0
	var fighting: bool = arena.state == "fight"
	_claimed.clear()
	var index := {}
	for b: Dictionary in bodies:
		var kind: String = b["kind"]
		var i: int = index.get(kind, 0)
		index[kind] = i + 1
		b["flash"] = maxf(0.0, float(b["flash"]) - dt)
		var was: Vector2 = b["pos"]
		match kind:
			"gun":
				_step_gun(b, i, dt, k, fighting)
			"ghost":
				_step_ghost(b, dt, k, fighting)
			"fetch":
				_step_fetch(b, i, dt, k)
			"pup":
				_step_pup(b, i, dt, k, fighting)
			"plinko":
				_step_plinko(b, dt, k, fighting)
			"medic":
				_glide(b, arena.hero.position + Vector2(-20, -22 + 2.0 * sin(_clock * 3.0)), dt)
		var dx: float = b["pos"].x - was.x
		if absf(dx) > 0.05:
			b["face"] = signf(dx)
		if kind == "pup":
			# Hop while moving; when it stops, finish the hop and sit.
			var moving: bool = b["pos"].distance_to(was) > 12.0 * dt
			if moving or absf(sin(float(b["hop"]))) > 0.08:
				b["hop"] = fposmod(float(b["hop"]) + dt * HOP_RATE, PI)
	_step_medic(dt, k, fighting)
	_step_courier(dt, k, fighting)
	_step_parcels(dt)
	queue_redraw()


func _glide(b: Dictionary, goal: Vector2, dt: float, rate := 8.0) -> void:
	b["pos"] = b["pos"].lerp(goal, 1.0 - exp(-rate * dt))


# ---------------------------------------------------------------- shooters


func _step_gun(b: Dictionary, i: int, dt: float, k: float, fighting: bool) -> void:
	## Circles the hero; once a second, the nearest enemy it can see.
	var ang := _clock * 1.6 * k + TAU * i / maxi(1, wanted("gun"))
	_glide(b, arena.hero.position + Vector2.from_angle(ang) * TuneS.GUN_ORBIT + Vector2(0, -8), dt)
	b["t"] -= dt * k
	if not fighting or b["t"] > 0.0:
		return
	var foe = arena.nearest_enemy(b["pos"])
	if foe == null:
		b["t"] = 0.1
		return
	b["t"] = TuneS.PAL_EVERY
	_fire(b, foe, false)


func _step_ghost(b: Dictionary, dt: float, k: float, fighting: bool) -> void:
	## Drifts through walls toward the enemy farthest from the hero (the
	## straggler holding up the clock) and fires at whatever is near it.
	var foe = _farthest()
	var goal: Vector2 = arena.hero.position + Vector2(-26, -24 + 3.0 * sin(_clock * 2.0))
	if foe != null:
		goal = foe.position + foe.position.direction_to(b["pos"]) * TuneS.GHOST_HANG
	b["pos"] = b["pos"].move_toward(goal, TuneS.GHOST_SPEED * k * dt)
	b["t"] -= dt * k
	if not fighting or b["t"] > 0.0:
		return
	var near = _nearest_to(b["pos"], TuneS.GHOST_REACH)
	if near == null:
		b["t"] = 0.1
		return
	b["t"] = TuneS.PAL_EVERY
	_fire(b, near, true)


func _fire(b: Dictionary, foe, phasing: bool) -> void:
	if arena.bullets.size() >= BalanceS.SHOT_CAP:
		return
	var from: Vector2 = b["pos"]
	var dir: Vector2 = from.direction_to(foe.position)
	b["aim"] = dir
	b["flash"] = 0.12
	arena.shots.spawn_pal(
		from + dir * 6.0, dir * run.bullet_speed, run.dmg * TuneS.PAL_SHARE, phasing
	)
	Sfx.play("shoot", 0.1, -14.0)


func _farthest():
	var best = null
	var best_d := -1.0
	for e in arena._live_targets():
		var d: float = e.position.distance_squared_to(arena.hero.position)
		if d > best_d:
			best_d = d
			best = e
	return best


func _nearest_to(from: Vector2, reach: float):
	var best = null
	var best_d := reach * reach
	for e in arena._live_targets():
		var d: float = e.position.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best


# ---------------------------------------------------------------- helpers


func _step_fetch(b: Dictionary, i: int, dt: float, k: float) -> void:
	## Flies out to the pile nearest the hero (balls or a parcel) that the
	## hero can't already reach, brings it in, and lets it go at the hero.
	## What it brings counts as picked up by the hero (rule 8).
	var hero = arena.hero
	var speed: float = TuneS.keep_up(TuneS.FETCH_SPEED, arena.hero.speed()) * k * dt
	if not b["carry"].is_empty():
		b["pos"] = b["pos"].move_toward(hero.position + Vector2(0, -12), speed)
		for d: Dictionary in b["carry"]:
			d["pos"] = b["pos"] + Vector2(0, 9)
		if b["pos"].distance_to(hero.position) < 20.0:
			_release(b)
		return
	if not _still_there(b["goal"]):
		b["goal"] = _next_pile()
	var goal = b["goal"]
	if goal == null:
		var rest := Vector2(24 + 14 * i, -24 + 2.0 * sin(_clock * 3.0 + i))
		_glide(b, hero.position + rest, dt)
		return
	b["pos"] = b["pos"].move_toward(goal["pos"], speed)
	if b["pos"].distance_to(goal["pos"]) < 6.0:
		_grab(b, goal)


func _still_there(goal) -> bool:
	if not goal is Dictionary:
		return false
	if goal.has("stat"):
		return parcels.has(goal)
	return not goal.get("carried", false) and arena.pickups.drops.has(goal)


func _next_pile():
	## The pile nearest the hero, past the hero's own reach, that no other
	## drone is after.
	var hero = arena.hero
	var taken: Array = []
	for b: Dictionary in bodies:
		if b["kind"] == "fetch" and b["goal"] != null:
			taken.append(b["goal"])
	var reach: float = PickupsS.REACH * run.pickup_reach + 8.0
	var best = null
	var best_d := INF
	for d: Dictionary in arena.pickups.drops + parcels:
		if d.get("carried", false) or taken.has(d):
			continue
		if not d.has("stat") and float(d["age"]) < PickupsS.LAND_TIME:
			continue
		var dist: float = d["pos"].distance_to(hero.position)
		if dist > reach and dist < best_d:
			best_d = dist
			best = d
	return best


func _grab(b: Dictionary, goal: Dictionary) -> void:
	b["goal"] = null
	if goal.has("stat"):
		parcels.erase(goal)
		b["carry"] = [goal]
		return
	for d: Dictionary in arena.pickups.drops:
		if d.get("carried", false) or float(d["age"]) < PickupsS.LAND_TIME:
			continue
		if d["pos"].distance_to(goal["pos"]) <= TuneS.FETCH_PILE:
			d["carried"] = true
			b["carry"].append(d)


func _release(b: Dictionary) -> void:
	for d: Dictionary in b["carry"]:
		if d.has("stat"):
			_take_parcel(d)
		else:
			d["pos"] = arena.hero.position
			d["carried"] = false
	b["carry"] = []


func _step_pup(b: Dictionary, i: int, dt: float, k: float, fighting: bool) -> void:
	## Circles close; when rested, steps in front of the nearest enemy shot
	## heading for the hero and eats it.
	var hero = arena.hero
	b["t"] -= dt * k
	var threat = _threat() if fighting and b["t"] <= 0.0 else null
	if threat != null:
		_claimed.append(threat)
		var goal: Vector2 = (
			hero.position + hero.position.direction_to(threat.position) * TuneS.PUP_RING
		)
		_glide(b, goal, dt, 20.0 * k)
	else:
		var ang := -_clock * 2.2 * k + TAU * i / maxi(1, wanted("pup"))
		_glide(b, hero.position + Vector2.from_angle(ang) * TuneS.PUP_RING + Vector2(0, 6), dt)
	if not fighting or b["t"] > 0.0:
		return
	for eb in arena.enemy_bullets:
		if eb.alive and eb.position.distance_to(b["pos"]) < eb.radius + 9.0:
			eb.alive = false
			b["t"] = TuneS.PUP_EVERY
			b["flash"] = 0.25
			arena.fx.burst(eb.position, Color(0.75, 0.95, 1.0), 6, 80.0)
			Sfx.play("bounce", 0.15, -8.0)
			return


func _threat():
	## The nearest enemy shot near the hero and flying toward them, that no
	## other pup has gone for.
	var hero = arena.hero
	var best = null
	var best_d := TuneS.PUP_WATCH * TuneS.PUP_WATCH
	for eb in arena.enemy_bullets:
		if not eb.alive or _claimed.has(eb):
			continue
		var off: Vector2 = hero.position - eb.position
		var d := off.length_squared()
		if d < best_d and eb.vel.dot(off) > 0.0:
			best_d = d
			best = eb
	return best


func _step_plinko(b: Dictionary, dt: float, k: float, fighting: bool) -> void:
	## A Sieve ball loose in the arena: bounces off cover, the arena's edge
	## and enemies, kept near the hero by a leash. Plain hits, no payloads.
	var prev: Vector2 = b["pos"]
	var vel: Vector2 = b["vel"]
	var p: Vector2 = prev + vel * k * dt
	var r := TuneS.PLINKO_R
	b["free"] = maxf(0.0, float(b["free"]) - dt)
	var away: float = prev.distance_to(arena.hero.position)
	if away > TuneS.PLINKO_HOME * TuneS.PLINKO_LEASH:
		b["home"] = true
	elif away < TuneS.PLINKO_LEASH:
		b["home"] = false
	if b["home"]:
		# Too far: path back round cover. A freed ball wandered up to
		# 500 px off, out of sight (second reviewer).
		vel = arena.terrain.heading(prev, arena.hero.position, r)
		var step: float = TuneS.keep_up(TuneS.PLINKO_SPEED, arena.hero.speed()) * k * dt
		p = arena.terrain.slide(prev, vel * step, r)
	elif arena.terrain.blocked(prev, p, r):
		if arena.terrain.blocked(prev, Vector2(p.x, prev.y), r):
			vel.x = -vel.x
		else:
			vel.y = -vel.y
		p = prev
		# Off cover, a moment free of the leash: else it turned straight
		# back into the same crate and froze there (second reviewer).
		b["free"] = TuneS.PLINKO_FREE
	var room: Rect2 = BalanceS.ARENA_RECT.grow(-r)
	if p.x < room.position.x or p.x > room.end.x:
		vel.x = -vel.x
		p.x = clampf(p.x, room.position.x, room.end.x)
	if p.y < room.position.y or p.y > room.end.y:
		vel.y = -vel.y
		p.y = clampf(p.y, room.position.y, room.end.y)
	var off: Vector2 = p - arena.hero.position
	var leashed: bool = off.length() > TuneS.PLINKO_LEASH and float(b["free"]) <= 0.0
	if leashed and vel.dot(off) > 0.0:
		# Back toward you, a little to one side, like a pinball off a
		# bumper: straight reflections kept to chords that missed the crowd.
		var spread: float = arena.rng.randf_range(-TuneS.PLINKO_SPREAD, TuneS.PLINKO_SPREAD)
		vel = (-off).rotated(spread)
	var hits: Dictionary = b["hits"]
	for id in hits.keys():
		hits[id] = float(hits[id]) - dt
		if hits[id] <= 0.0:
			hits.erase(id)
	if fighting:
		for e in arena._live_targets():
			var id: int = e.get_instance_id()
			if hits.has(id) or e.position.distance_to(p) >= e.radius + r:
				continue
			hits[id] = TuneS.PLINKO_REST
			e.take_hit(run.dmg * TuneS.PLINKO_SHARE, false)
			b["flash"] = 0.15
			var n: Vector2 = (p - e.position).normalized()
			if vel.dot(n) < 0.0:
				vel = vel.bounce(n)
			Sfx.play("hit", 0.15, -12.0)
	var speed: float = TuneS.keep_up(TuneS.PLINKO_SPEED, arena.hero.speed())
	b["vel"] = vel.normalized() * speed if vel != Vector2.ZERO else vel
	b["pos"] = p


# ---------------------------------------------------------------- Medic, Courier


func medic_on() -> bool:
	## The Medic works while the wave clock is running: not once it ran out
	## (an overrun or a frenzy), and not once the boss enrages.
	if arena.frantic or arena._overran:
		return false
	return arena.boss == null or not arena.boss.alive or arena.boss.enrage == 0


func _step_medic(dt: float, k: float, fighting: bool) -> void:
	if run.medic <= 0 or not fighting or not medic_on():
		return
	_medic_t += dt * k
	if _medic_t < TuneS.MEDIC_EVERY:
		return
	_medic_t -= TuneS.MEDIC_EVERY
	if run.hp >= run.max_hp:
		return
	var healed: float = run.heal(run.max_hp * TuneS.medic_heal(run.medic))
	if healed > 0.0:
		for b: Dictionary in bodies:
			if b["kind"] == "medic":
				b["flash"] = 0.4
		arena.fx.floater(
			arena.hero.position + Vector2(0, -34), "+%d HP" % roundi(healed), Color("7cf0a0"), 14
		)


func _step_courier(dt: float, k: float, fighting: bool) -> void:
	if _courier_in >= 0.0 and fighting:
		_courier_in -= dt
		if _courier_in < 0.0:
			send_courier()
	if courier.is_empty():
		return
	courier["pos"] = courier["pos"].move_toward(courier["goal"], TuneS.COURIER_SPEED * k * dt)
	if courier["pos"].distance_to(courier["goal"]) > 1.0:
		return
	if courier["leg"] == "in":
		parcels.append({"pos": courier["goal"], "stat": courier["stat"], "age": 0.0})
		Sfx.play("ball_tick", 0.1)
		courier["leg"] = "out"
		courier["goal"] = courier["exit"]
	else:
		courier = {}


func send_courier() -> void:
	## The Courier flies in over the hero's shoulder, drops a parcel within
	## sight and leaves. A parcel names a stat not yet at its cap.
	var open: Array = []
	for stat: String in TuneS.PARCEL_STATS:
		if float(run.parcels.get(stat, 0.0)) < TuneS.PARCEL_MAX - 0.0001:
			open.append(stat)
	if open.is_empty():
		return
	var hero = arena.hero
	var dir := Vector2.from_angle(arena.rng.randf() * TAU)
	var spot: Vector2 = hero.position + dir * arena.rng.randf_range(90.0, 170.0)
	spot.x = clampf(spot.x, BalanceS.ARENA_RECT.position.x + 30, BalanceS.ARENA_RECT.end.x - 30)
	spot.y = clampf(spot.y, BalanceS.ARENA_RECT.position.y + 30, BalanceS.ARENA_RECT.end.y - 30)
	spot = arena.terrain.free_point(spot, 14.0)
	courier = {
		"pos": spot + Vector2(-260, -300),
		"goal": spot,
		"exit": spot + Vector2(260, -300),
		"leg": "in",
		"stat": open[arena.rng.randi() % open.size()],
	}


func _step_parcels(dt: float) -> void:
	var hero = arena.hero
	for i in range(parcels.size() - 1, -1, -1):
		var p: Dictionary = parcels[i]
		p["age"] = float(p["age"]) + dt
		if hero.alive and p["pos"].distance_to(hero.position) < 20.0:
			parcels.remove_at(i)
			_take_parcel(p)


func _take_parcel(p: Dictionary) -> void:
	## +2.5% to the parcel's stat for the run, summed with the items' "+X%"
	## and capped (upgrades.gd, compute). Extra max HP comes filled.
	var stat: String = p["stat"]
	var had := float(run.parcels.get(stat, 0.0))
	run.parcels[stat] = minf(TuneS.PARCEL_MAX, had + TuneS.PARCEL_STEP)
	var max_before: float = run.max_hp
	UpgradesS.recompute(run)
	if run.max_hp > max_before:
		run.hp = minf(run.max_hp, run.hp + run.max_hp - max_before)
	var label := "+%.1f%% %s" % [TuneS.PARCEL_STEP * 100.0, TuneS.PARCEL_NAMES[stat]]
	arena.fx.floater(arena.hero.position + Vector2(0, -40), label, Color("f0c27a"), 15)
	Sfx.play("upgrade", 0.05, -6.0)


# ---------------------------------------------------------------- drawing


func _draw() -> void:
	for p: Dictionary in parcels:
		var at: Vector2 = p["pos"]
		draw_circle(at + Vector2(0, 6), 5.0, Color(0, 0, 0, 0.35))
		var land := minf(1.0, float(p["age"]) / 0.25)
		_sprite("parcel", at - Vector2(0, (1.0 - land) * 18.0 + absf(sin(_clock * 3.0)) * 1.5))
	for b: Dictionary in bodies:
		_draw_body(b)
	if not courier.is_empty():
		var at: Vector2 = courier["pos"]
		draw_circle(at + Vector2(0, 22), 6.0, Color(0, 0, 0, 0.25))
		_sprite("courier", at, 1.0, 0 if courier["leg"] == "in" else 1)


func _draw_body(b: Dictionary) -> void:
	var kind: String = b["kind"]
	var at: Vector2 = b["pos"]
	var flash: float = b["flash"]
	match kind:
		"gun", "fetch":
			draw_circle(at + Vector2(0, 12), 4.0, Color(0, 0, 0, 0.3))
			if kind == "gun":
				var aim: Vector2 = b["aim"]
				draw_line(at + Vector2(0, 2), at + Vector2(0, 2) + aim * 9.0, Color("2a2f3a"), 2.5)
				if flash > 0.0:
					draw_circle(at + Vector2(0, 2) + aim * 11.0, 3.0, Color(1, 0.9, 0.5, 0.9))
			_sprite(kind, at, b["face"])
		"ghost":
			var bob := Vector2(0, 2.0 * sin(_clock * 2.5 + at.x * 0.01))
			_sprite(kind, at + bob, b["face"], 0, Color(1, 1, 1, 0.78))
		"medic":
			if flash > 0.0:
				draw_arc(
					at, 10.0 + (0.4 - flash) * 30.0, 0, TAU, 20, Color(0.5, 1, 0.7, flash * 2), 2
				)
			_sprite(kind, at)
		"pup":
			# A hop: up and down, a squash as it lands, and a shadow that
			# shrinks while it is in the air.
			var up := absf(sin(float(b["hop"])))
			var land := 1.0 - clampf(up * 4.0, 0.0, 1.0)
			var squash := Vector2(1.0 + HOP_SQUASH * land, 1.0 - HOP_SQUASH * land)
			draw_circle(at + Vector2(0, 7), 5.0 * (1.0 - 0.3 * up), Color(0, 0, 0, 0.3 - 0.12 * up))
			if flash > 0.0:
				draw_arc(at, 11.0, 0, TAU, 16, Color(0.75, 0.95, 1.0, flash * 3.0), 2)
			_sprite(kind, at - Vector2(0, HOP_HIGH * up), b["face"], 0, Color.WHITE, squash)
		"plinko":
			draw_circle(at, 11.0, Color(1, 0.85, 0.4, 0.18 + flash))
			draw_texture_rect(
				TEX["plinko"], Rect2(at.round() - Vector2(8, 8), Vector2(16, 16)), false
			)


func _sprite(
	kind: String, at: Vector2, face := 1.0, frame := -1, mod := Color.WHITE, squash := Vector2.ONE
) -> void:
	## A sprite centred on `at`, flipped to face left when face < 0, and
	## squashed from its feet; sheets with two frames flick between them
	## unless `frame` picks one.
	var tex: Texture2D = TEX[kind]
	var frames: int = FRAMES.get(kind, 1)
	var w: float = tex.get_width() / float(frames)
	var h: float = tex.get_height()
	if frame < 0:
		frame = int(_clock * 14.0) % frames
	var src := Rect2(w * mini(frame, frames - 1), 0, w, h)
	var size := Vector2(w, h) * ART
	var feet: Vector2 = (at + Vector2(0, size.y * 0.5)).round()
	draw_set_transform(feet, 0.0, Vector2((face if face != 0.0 else 1.0) * squash.x, squash.y))
	draw_texture_rect_region(tex, Rect2(Vector2(-size.x * 0.5, -size.y), size), src, mod)
	draw_set_transform(Vector2.ZERO)
