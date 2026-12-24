extends "res://tests/playtest_gear.gd"
## The shot pipeline's rules (docs/PLAYTEST2_PLAN.md section 4, phase D1):
## pattern, flight, on-hit payloads, the body, the forms' powers, the
## per-step budgets, self-blasts, and a worst-case timing check. Split from
## the other playtest files to keep them short; tests/playtest.tscn runs
## this script, which inherits every other case.

## The most the worst item mix may cost a step, in _yardstick()s: about
## twice what it costs today (13).
const YARDSTICKS := 26.0

var arena = null
var run = null
var hero = null


func open_spot() -> Vector2:
	## A point with no cover within 300 px in any direction.
	for gy in range(4, 30):
		for gx in range(3, 20):
			var p := Vector2(gx * 120.0, gy * 120.0)
			var clear := true
			for k in 16:
				var to := p + Vector2.from_angle(TAU * k / 16.0) * 300.0
				if not Bank.ARENA_RECT.grow(-20).has_point(to) or arena.terrain.blocked(p, to, 6):
					clear = false
					break
			if clear:
				return p
	return Bank.ARENA_RECT.get_center()


func foe(pos: Vector2, kind := "scrapper"):
	arena._spawn_enemy(kind, pos)
	var e = arena.enemies.back()
	e.position = pos
	e.spawn_t = 0.0
	e.hp = 100000.0
	e.max_hp = 100000.0
	return e


func clear_field() -> void:
	for e in arena.enemies:
		e.alive = false
	for b in arena.bullets:
		b.alive = false
	arena._cleanup()
	arena.fx.clear()


func reset_traits() -> void:
	## Back to a plain shooter.
	for key in [
		"rear_shots", "orbit", "homing", "bounces", "blast", "burn", "chill", "chain", "split"
	]:
		run.set(key, 0)
	for key in [
		"static_k",
		"momentum_k",
		"anchor_k",
		"swarm_every",
		"self_blasts",
		"side_shots",
		"knockback",
		"mark",
		"fast_wind"
	]:
		run.set(key, 0)
	run.coal_ignite = 0.0
	for key in [
		"lob",
		"boomerang",
		"phasing",
		"blast_proof",
		"kiln_bursts",
		"juggernaut",
		"storm",
		"recoil",
		"wild_eye"
	]:
		run.set(key, false)
	run.kinetic_shield = false
	run.spread = Bank.SPREAD_STEP
	run.jitter = 0.0
	run.shot_range = Bank.SHOT_RANGE
	run.projectiles = 1
	run.pierce = 0
	run.thorn_shot = 0.0
	run.thorns = 0.0
	run.coal_heal = 0.0
	run.crit_chance = 0.0
	run.dmg = 10.0
	run.max_hp = 100.0
	run.hp = 100.0
	run.self_damage = 0.0
	run.blasts_dropped = 0
	hero._storm_t = 0.0
	hero._firing = false
	arena.shots.begin_step(1.0)


func fly(ticks: int) -> void:
	for i in ticks:
		arena.shots.begin_step(1.0 / 60.0)
		arena._step_bullets(1.0 / 60.0)
		arena._cleanup()


func test_shots() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.state = "fight"
	for e in arena.enemies:
		e.alive = false
	arena._spawn_queue.clear()
	arena._cleanup()
	var spot := open_spot()
	hero.position = spot
	hero._aim = Vector2.RIGHT
	reset_traits()

	# ------------------------------------------------ pattern
	run.projectiles = 3
	run.spread = 0.2
	run.rear_shots = 1
	hero._fire_volley()
	var angles: Array = []
	for b in arena.bullets:
		angles.append(snappedf(b.vel.angle(), 0.01))
	angles.sort()
	check(arena.bullets.size() == 4, "three ahead and one behind")
	check(angles.has(-0.2) and angles.has(0.0) and angles.has(0.2), "the fan spreads by run.spread")
	check(angles.has(snappedf(PI, 0.01)) or angles.has(snappedf(-PI, 0.01)), "rear shot flies back")
	clear_field()
	reset_traits()

	# ------------------------------------------------ flight
	run.shot_range = 100.0
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
	var shot = arena.bullets.back()
	fly(8)
	check(not shot.alive or shot.position.distance_to(spot) <= 110.0, "a shot fades at its range")
	clear_field()
	reset_traits()

	run.boomerang = true
	run.shot_range = 120.0
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
	shot = arena.bullets.back()
	var far := 0.0
	var home := INF
	for i in 60:
		fly(1)
		if not shot.alive:
			break
		far = maxf(far, shot.position.distance_to(spot))
		if shot.returning:
			home = minf(home, shot.position.distance_to(hero.position))
	check(far >= 110.0 and far < 140.0 and not shot.alive, "a boomerang flies out and comes home")
	check(home < 20.0, "a boomerang turned by its range gets back to the hero (%.0f)" % home)
	reset_traits()

	run.boomerang = true
	var e1 = foe(spot + Vector2(60, 0))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
	shot = arena.bullets.back()
	for i in 12:
		fly(1)
		if e1.hp < e1.max_hp:
			break
	check(shot.alive and shot.returning, "a boomerang turns home at its first hit")
	clear_field()
	reset_traits()

	run.homing = 2
	e1 = foe(spot + Vector2(200, 70))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
	fly(40)
	check(e1.hp < e1.max_hp, "a seeking shot curves onto an enemy off its line")
	clear_field()
	reset_traits()

	# Cover: phase rounds pass it; ricochet bounces off it.
	var box: Rect2 = arena.terrain.boxes.values()[0]
	var left := Vector2(box.position.x - 40, box.get_center().y)
	hero.position = left
	run.phasing = true
	arena.spawn_bullet(left, Vector2.RIGHT * 545, 10, 4, 0)
	shot = arena.bullets.back()
	fly(12)
	check(shot.alive and shot.position.x > box.position.x + 10, "phase rounds pass through cover")
	clear_field()
	reset_traits()
	run.bounces = 1
	arena.spawn_bullet(left, Vector2.RIGHT * 545, 10, 4, 0)
	shot = arena.bullets.back()
	fly(10)
	check(shot.alive and shot.vel.x < 0.0, "a ricochet bounces off cover")
	clear_field()
	reset_traits()

	# Lob: over cover, bursting where it was aimed, never hurting the hero.
	run.lob = true
	var behind := Vector2(box.end.x + 30, left.y)
	e1 = foe(behind)
	arena.spawn_bullet(
		left, Vector2.RIGHT * 545, 50, 4, 0, false, false, 0, null, left.distance_to(behind)
	)
	shot = arena.bullets.back()
	fly(40)
	check(e1.hp < e1.max_hp and not shot.alive, "a lob lands over cover")
	clear_field()
	reset_traits()
	hero.position = spot
	run.lob = true
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 50, 4, 0, false, false, 0, null, 20.0)
	fly(40)
	check(run.self_damage == 0.0, "a shell at your feet doesn't hurt you")
	check(
		not preload("res://src/upgrades.gd").find("lob_shell")["text"].contains("hurt"),
		"nor does its card say so"
	)
	clear_field()
	reset_traits()
	test_lob_lead(spot)
	await test_lob_combos(spot)

	# Orbit: circles the hero and hits what it passes, more than once.
	run.orbit = 1
	e1 = foe(spot + Vector2(0, Bank.ORBIT_RADIUS))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
	shot = arena.bullets.back()
	var hits_seen := 0
	var last_hp: float = e1.hp
	for i in 120:
		fly(1)
		if e1.hp < last_hp:
			hits_seen += 1
			last_hp = e1.hp
	check(absf(shot.position.distance_to(hero.position) - Bank.ORBIT_RADIUS) < 1.0, "orbit holds")
	check(hits_seen >= 2, "an orbiting shot hits the same enemy again (%d)" % hits_seen)
	clear_field()
	reset_traits()

	# ------------------------------------------------ on hit
	run.blast = 1
	e1 = foe(spot + Vector2(150, 0))
	var e2 = foe(spot + Vector2(170, 12))
	var e3 = foe(spot + Vector2(150, 200))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 100, 4, 0)
	fly(20)
	check(e2.hp < e2.max_hp, "a blast catches the enemy beside the hit")
	check(is_equal_approx(e2.max_hp - e2.hp, 50.0), "a blast deals half the hit")
	check(e3.hp == e3.max_hp, "a blast stops at its radius")
	var e4 = foe(spot + Vector2(-150, 0))
	e4.status.add_chill(e4.status.freeze_at)
	var e5 = foe(spot + Vector2(-160, 10))
	e5.spawn_t = 0.5
	arena.shots.begin_step(1.0)
	arena.shots.blast(e4.position, 30.0)
	check(is_equal_approx(e4.max_hp - e4.hp, 60.0), "a blast shatters a frozen enemy for double")
	check(e5.hp == e5.max_hp, "blasts skip enemies still spawning in")
	check(run.self_damage == 0.0, "a blast far away spares the hero")
	arena.shots.blast(hero.position, 100.0)
	arena.shots.blast(hero.position, 100.0)
	check(is_equal_approx(run.self_damage, 4.0), "own blasts: 4% max HP, once per half second")
	run.blast_proof = true
	arena.shots.begin_step(1.0)
	arena.shots.blast(hero.position, 100.0)
	check(is_equal_approx(run.self_damage, 4.0), "blast-proof shrugs off its own blasts")
	run.blast_proof = false
	run.kinetic_shield = true
	run.shield_recharge = Bank.WARD_RECHARGE
	hero._no_dmg_t = 99.0
	arena.shots.begin_step(1.0)
	arena.shots.blast(hero.position, 100.0)
	check(
		is_equal_approx(run.self_damage, 4.0) and hero._no_dmg_t == 0.0, "a ward eats a self-blast"
	)
	clear_field()
	reset_traits()

	# The budget: no more than BLASTS_PER_FRAME blasts in one step.
	e1 = foe(spot + Vector2(200, 0))
	arena.shots.begin_step(1.0 / 60.0)
	for i in 30:
		arena.shots.blast(e1.position, 1.0)
	check(is_equal_approx(e1.max_hp - e1.hp, Bank.BLASTS_PER_FRAME), "blasts are capped per step")
	check(run.blasts_dropped == 30 - Bank.BLASTS_PER_FRAME, "dropped blasts are counted")
	clear_field()
	reset_traits()

	run.burn = 1
	e1 = foe(spot + Vector2(100, 0))
	for i in 14:
		arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
		fly(12)
	check(e1.status.burn_stacks == Bank.BURN_MAX_STACKS, "burns stack to ten")
	var hp_before: float = e1.hp
	for i in 60:
		e1.step(1.0 / 60.0)
	check(hp_before - e1.hp > 10.0, "burning enemies lose health over time")
	for i in 200:
		e1.step(1.0 / 60.0)
	check(not e1.status.burning(), "a burn ends without new hits")
	clear_field()
	reset_traits()

	run.chill = 1
	e1 = foe(spot + Vector2(100, 0))
	for i in 4:
		arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10, 4, 0)
		fly(12)
	check(e1.status.frozen(), "four chills freeze an enemy")
	var at: Vector2 = e1.position
	for i in 30:
		e1.step(1.0 / 60.0)
	check(e1.position == at, "a frozen enemy cannot move")
	clear_field()
	reset_traits()
	test_chill_rules(spot)

	run.chain = 1
	e1 = foe(spot + Vector2(100, 0))
	e2 = foe(spot + Vector2(100, 90))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 100, 4, 0)
	fly(12)
	check(is_equal_approx(e2.max_hp - e2.hp, 50.0), "a hit arcs to the nearest enemy")
	clear_field()
	reset_traits()

	run.split = 1
	e1 = foe(spot + Vector2(100, 0))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 100, 4, 0)
	fly(1)
	fly(10)
	var shards := 0
	for b in arena.bullets:
		if b.gen == 1:
			shards += 1
	check(shards == 2, "a hit bursts into two shards (%d)" % shards)
	clear_field()
	reset_traits()

	# ------------------------------------------------ body and forms
	run.momentum_k = 1
	hero.moving = true
	check(is_equal_approx(hero.live_bonus(), 0.25), "momentum pays while moving")
	hero.moving = false
	check(is_equal_approx(hero.live_bonus(), -0.25), "momentum costs standing still")
	run.anchor_k = 1
	check(is_equal_approx(hero.live_bonus(), 0.05), "momentum and anchor add, not multiply")
	run.momentum_k = 0
	check(
		is_equal_approx(hero.live_bonus(), Bank.ANCHOR_GAIN - 1.0), "an anchor pays standing still"
	)
	hero.position = spot
	hero._firing = true
	hero.step(0.1, Vector2.RIGHT, Vector2.ZERO)
	var slowed: float = hero.position.distance_to(spot)
	check(
		is_equal_approx(slowed, run.move_speed * 0.1 * Bank.ANCHOR_SLOW),
		"an anchor slows your feet while firing"
	)
	hero.position = spot
	reset_traits()

	run.thorn_shot = 2.0
	e1 = foe(hero.position + Vector2(10, 0))
	e1.contact_cd = 0.0
	e1._try_contact(hero)
	check(is_equal_approx(e1.max_hp - e1.hp, 20.0), "thornhide deals two shots to a toucher")
	clear_field()
	reset_traits()

	run.static_k = 1
	e1 = foe(hero.position + Vector2(80, 0))
	var e_far = foe(hero.position + Vector2(260, 0))
	var a0: Vector2 = e1.position
	var b0: Vector2 = e_far.position
	for i in 20:
		e1.step(1.0 / 60.0)
		e_far.step(1.0 / 60.0)
	var near_moved := a0.distance_to(e1.position)
	var far_moved := b0.distance_to(e_far.position)
	check(near_moved < far_moved * 0.9, "the static field slows enemies near you")
	clear_field()
	reset_traits()

	run.coal_heal = 2.0
	run.hp = 50.0
	e1 = foe(hero.position + Vector2(100, 0))
	e1.status.add_burn(1.0)
	hero.step(0.5, Vector2.ZERO, Vector2.ZERO)
	check(run.hp > 50.5, "coal heart heals beside a burning enemy")
	clear_field()
	reset_traits()

	run.kiln_bursts = true
	run.blast_proof = true
	e1 = foe(spot + Vector2(100, 0))
	e2 = foe(spot + Vector2(120, 10))
	e1.hp = 5.0
	e1.status.add_burn(50.0)
	e1.take_hit(10.0, false)
	check(e2.hp < e2.max_hp, "kilnborn: the burning burst when they fall")
	clear_field()
	reset_traits()

	run.storm = true
	hero.position = spot
	e1 = foe(spot + Vector2(150, 0))
	e2 = foe(spot + Vector2(-150, 0))
	e2.hp = 200000.0
	e2.max_hp = 200000.0
	var rate0: float = run.fire_rate
	run.fire_rate = 0.0
	hero.step(Bank.STORM_PERIOD - 0.1, Vector2.ZERO, Vector2.ZERO)
	check(e2.hp == e2.max_hp, "no storm before its period")
	hero.step(0.2, Vector2.ZERO, Vector2.ZERO)
	check(e2.hp < e2.max_hp and e1.hp == e1.max_hp, "the storm strikes the toughest enemy on time")
	run.fire_rate = rate0
	clear_field()
	reset_traits()

	run.swarm_every = 2
	run.volleys = 1
	hero._fire_volley()
	check(arena.bullets.size() == 1 + Bank.SWARM_SHOTS, "every second volley adds a ring")
	clear_field()
	reset_traits()

	await test_shot_load()
	_finished = true


func test_shot_load() -> void:
	## The worst mix at once must not stall a frame (Fable: blasts capped
	## per frame, a timed check).
	run.projectiles = 7
	run.rear_shots = 2
	run.blast = 3
	run.burn = 3
	run.chill = 3
	run.chain = 3
	run.split = 3
	run.pierce = 2
	run.bounces = 2
	run.homing = 2
	run.fire_rate = 12.0
	run.blast_proof = true
	run.kiln_bursts = true
	run.swarm_every = 2
	run.storm = true
	# A fixed stream, so the blast counts compare between builds.
	arena.rng.seed = 7
	run.blasts_fired = 0
	run.blasts_dropped = 0
	var spot: Vector2 = hero.position
	for i in 30:
		var e = foe(spot + Vector2.from_angle(TAU * i / 30.0) * (80.0 + 6.0 * i))
		e.hp = 3000.0
		e.max_hp = 3000.0
	var worst := 0
	var total := 0
	var rod := 0
	var peak := 0
	for i in 180:
		var t0 := Time.get_ticks_usec()
		hero.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
		arena.shots.begin_step(1.0 / 60.0)
		for e in arena.enemies.duplicate():
			e.step(1.0 / 60.0)
		arena._step_bullets(1.0 / 60.0)
		arena._cleanup()
		arena.fx.step(1.0 / 60.0)
		var t := Time.get_ticks_usec() - t0
		worst = maxi(worst, t)
		total += t
		rod += _yardstick()
		peak = maxi(peak, arena.bullets.size())
	print(
		(
			"SHOT LOAD: mean %.2f ms, worst %.2f ms, %d shots at most"
			% [total / 180000.0, worst / 1000.0, peak]
		)
	)
	var fired: int = run.blasts_fired + run.blasts_dropped
	print(
		(
			"SHOT LOAD: %d blasts, %d dropped by the budget (%.0f%%)"
			% [fired, run.blasts_dropped, 100.0 * run.blasts_dropped / maxf(1.0, fired)]
		)
	)
	# Held against a fixed bit of work measured in between: a busy machine
	# slows both the same.
	var cost := total / float(rod)
	print("SHOT LOAD: a step costs %.2f yardsticks" % cost)
	check(cost < YARDSTICKS, "the worst item mix steps fast enough (%.2f)" % cost)
	clear_field()
	reset_traits()


func test_lob_lead(spot: Vector2) -> void:
	## The auto-aim leads a lob by the time a shell is really in the air. Two
	## bot runs hung for good on it: each shell came down where the last enemy
	## had been half a second before.
	var near := Vector2(110, 0)
	for case: Array in [
		["across", near, Vector2(0, 160)],
		["away", near, Vector2(160, 0)],
		["closing in", near, Vector2(-102, 0)],
		["already close", Vector2(45, 0), Vector2(-102, 0)],
	]:
		run.lob = true
		hero.position = spot
		var e1 = foe(spot + case[1])
		e1.vel_estimate = case[2]
		hero._fire_acc = 1.0
		hero.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
		check(hero._aim.x > 0.0, "a lob is aimed at its target's side (%s)" % case[0])
		for i in 32:
			var room: float = e1.position.distance_to(hero.position) - e1.radius - hero.radius()
			if room > 0.0:
				e1.position += case[2] / 60.0
			fly(1)
		check(e1.hp < e1.max_hp, "a lob hits a runner (%s)" % case[0])
		check(run.self_damage == 0.0, "and not you (%s)" % case[0])
		clear_field()
		reset_traits()
	# One that is all over you: the shortest throw, not the longest.
	run.lob = true
	foe(spot + Vector2(5, 0))
	hero._fire_acc = 1.0
	hero.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
	var shell = arena.bullets.back()
	check(shell.lob_from.distance_to(shell.lob_to) < 41.0, "a lob at a touching enemy lands near")
	clear_field()
	reset_traits()


func test_lob_combos(spot: Vector2) -> void:
	## Lob with Orbit, Boomerang and Seeker: each bends the shell.
	hero.position = spot
	# Lob + Orbit: the shell circles, out of reach, then drops at your side.
	run.lob = true
	run.orbit = 1
	var e1 = foe(spot + Vector2(Bank.LOB_ORBIT_RADIUS, 0))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 50, 4, 0)
	var shot = arena.bullets.back()
	check(shot.mode == "lob_orbit", "lob with orbit: the shell circles you")
	fly(int(Bank.LOB_ORBIT_TIME * 60.0) - 6)
	check(e1.hp == e1.max_hp and shot.alive, "a circling shell hits nothing on the way")
	fly(12)
	check(not shot.alive and e1.hp < e1.max_hp, "then it drops at your side")
	check(run.self_damage == 0.0, "and does you no harm")
	clear_field()
	reset_traits()
	# Lob + Boomerang: lands, then flies back to land at your feet.
	run.lob = true
	run.boomerang = true
	e1 = foe(spot + Vector2(200, 0))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 50, 4, 0, false, false, 0, null, 200.0)
	shot = arena.bullets.back()
	var turned := false
	for i in 90:
		fly(1)
		if shot.alive and shot.returning:
			turned = true
	check(e1.hp < e1.max_hp and turned, "a boomerang shell lands on its target, then turns home")
	check(not shot.alive and run.self_damage == 0.0, "then lands again at your feet, harmless")
	clear_field()
	reset_traits()
	# Lob + Seeker: the landing point drifts onto a nearby enemy.
	run.lob = true
	run.homing = 1
	e1 = foe(spot + Vector2(200, 60))
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 50, 4, 0, false, false, 0, null, 200.0)
	fly(40)
	check(e1.hp < e1.max_hp, "a seeking shell finds an enemy off its mark")
	clear_field()
	reset_traits()


func test_chill_rules(spot: Vector2) -> void:
	## Cold puts out fire; elites take twice the chill; a thawed enemy can't
	## be frozen again at once; spawned chill (blasts, arcs, shards) is damped.
	var e1 = foe(spot + Vector2(100, 0))
	e1.status.add_burn(20.0)
	e1.status.add_chill(1)
	check(not e1.status.burning(), "a chill puts out a burn")
	clear_field()
	e1 = foe(spot + Vector2(100, 0))
	e1.is_elite = true
	e1.status.setup(false, true)
	e1.status.add_chill(Bank.CHILL_FREEZE_AT)
	check(not e1.status.frozen(), "an elite shrugs off four chills")
	e1.status.add_chill(Bank.CHILL_FREEZE_AT)
	check(e1.status.frozen(), "and freezes at eight")
	for i in int((Bank.FREEZE_TIME + 0.1) * 60.0):
		e1.status.step(1.0 / 60.0)
	check(not e1.status.frozen(), "a freeze thaws")
	e1.status.add_chill(Bank.CHILL_FREEZE_AT * 2)
	check(not e1.status.frozen(), "and can't freeze again straight after thawing")
	clear_field()
	e1 = foe(spot + Vector2(100, 0))
	for i in Bank.CHILL_FREEZE_AT * 2 - 1:
		e1.status.add_chill(1, true)
	check(not e1.status.frozen(), "spawned chill builds at half the rate")
	e1.status.add_chill(1, true)
	check(e1.status.frozen(), "but still freezes in the end")
	clear_field()


func _yardstick() -> int:
	## What a fixed bit of work costs now, in microseconds.
	var t0 := Time.get_ticks_usec()
	var x := 1.0
	for i in 12000:
		x = fmod(x * 1.01 + 0.5, 7.0)
	return maxi(1, Time.get_ticks_usec() - t0)
