extends "res://tests/playtest_body2.gd"
## Batch 2's new systems in a live arena (D4b; docs/ITEM_WEB.md sections 5
## and 6). Split from playtest_body2.gd to keep it short;
## tests/playtest.tscn runs this script, which inherits every other case.

const D4C := [
	"blight",
	"static_charge",
	"cinder_trail",
	"scorched",
	"afterimage",
	"trowel",
	"second_hand",
	"snooze"
]


func test_systems() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.state = "fight"
	arena._spawn_queue.clear()
	clear_field()
	var spot := open_spot()
	hero.position = spot
	reset_traits()
	run.crit_chance = 0.0
	_test_blight(spot)
	_test_static(spot)
	_test_ground_fire(spot)
	_test_afterimage(spot)
	_test_trowel(spot)
	_test_second_hand()
	_test_snooze()
	_sys_plain()
	_finished = true


func _sys_plain() -> void:
	for f: String in D4C:
		run.set(f, false)
	arena.ground.fires.clear()
	arena.ground.walls.clear()
	arena.ground.decoy = null
	arena.ground._image_t = 0.0
	arena.ground._last = Vector2.INF
	arena.ground._trail_d = 0.0
	arena.snooze_t = 0.0
	run.hp = run.max_hp
	hero.iframes = 0.0
	clear_field()


func _test_blight(spot: Vector2) -> void:
	_sys_plain()
	run.blight = true
	var e = foe(spot + Vector2(150, 0))
	e.max_hp = 1000.0
	for i in 4:
		_dealt(e)
	check(e.status.blight == 4 and not e.status.blighted(), "Blight: a stack a hit")
	_dealt(e)
	check(e.status.blighted(), "at 5 it takes hold")
	_dealt(e)
	check(e.status.blight == 5, "and stops there")
	var hp: float = e.hp
	for i in int(1.0 / DT):
		e.status.step(DT)
		e.step(DT)
	check(absf(hp - e.hp - 30.0) < 1.0, "3%% of max HP a second (%.1f)" % (hp - e.hp))
	var elite = foe(spot + Vector2(150, 60))
	elite.is_elite = true
	elite.max_hp = 1000.0
	for i in 5:
		_dealt(elite)
	hp = elite.hp
	for i in int(1.0 / DT):
		elite.step(DT)
	check(absf(hp - elite.hp - 5.0) < 0.5, "0.5%% on an elite (%.1f)" % (hp - elite.hp))
	_sys_plain()


func _test_static(spot: Vector2) -> void:
	_sys_plain()
	run.static_charge = true
	run.chain_extra = 0
	var e = foe(spot + Vector2(150, 0))
	var near: Array = []
	for k in 3:
		near.append(foe(spot + Vector2(150, 0) + Vector2.from_angle(TAU * k / 3.0) * 50.0))
	var far = foe(spot + Vector2(150, 0) + Vector2(0, 150))
	arena.shots.begin_step(DT)
	for i in 4:
		_dealt(e)
	check(e.status.charges == 4, "Static Charge: a charge a hit")
	check(near[0].hp == near[0].max_hp, "nothing yet")
	var dealt := _dealt(e)
	check(e.status.charges == 0, "the 5th discharges")
	var arced := true
	for o in near:
		arced = arced and is_equal_approx(o.max_hp - o.hp, dealt * 0.5)
	check(arced, "into the 3 nearest, for half that hit's damage")
	check(far.hp == far.max_hp, "not a 4th")
	check(near[0].status.charges == 0, "arcs add no charges")
	_sys_plain()


func _test_ground_fire(spot: Vector2) -> void:
	_sys_plain()
	hero.position = spot
	var e = foe(spot + Vector2(150, 0))
	var cold = foe(spot + Vector2(150, 80))
	cold.status.frozen_t = 5.0
	arena.ground.add_fire(e.position, 22.0, 3.0)
	arena.ground.add_fire(cold.position, 22.0, 3.0)
	arena.ground.add_fire(hero.position, 22.0, 3.0)
	var mine: float = run.hp
	arena.ground.step(DT)
	check(e.status.burning(), "ground fire: an enemy in it catches")
	check(not cold.status.burning(), "not a frozen one")
	check(run.hp == mine, "it never burns you")
	var stacks: int = e.status.burn_stacks
	arena.ground.step(DT)
	check(e.status.burn_stacks == stacks, "a stack every 0.5 s, not every step")
	for i in int(3.1 / DT):
		arena.ground.step(DT)
	check(arena.ground.fires.is_empty(), "the patches burn out")
	run.cinder_trail = true
	for i in 9:
		hero.position += Vector2(5, 0)
		arena.ground.step(DT)
	check(arena.ground.fires.size() == 1, "Cinder Trail: embers every 40 px walked")
	run.cinder_trail = false
	arena.ground.fires.clear()
	run.scorched = true
	arena.shots.begin_step(DT)
	arena.shots.blast(spot + Vector2(0, 200), 10.0)
	check(arena.ground.fires.size() == 1, "Scorched Earth: a blast leaves burning ground")
	var f: Dictionary = arena.ground.fires[0]
	var r: float = arena.shots.blast_radius(10.0) * 0.6
	check(is_equal_approx(f["r"], r) and is_equal_approx(f["t"], 2.0), "60% its size, for 2 s")
	for i in 60:
		arena.ground.add_fire(spot, 10.0, 3.0)
	check(arena.ground.fires.size() == TuneS.FIRE_CAP, "48 patches at most")
	_sys_plain()


func _test_afterimage(spot: Vector2) -> void:
	_sys_plain()
	run.afterimage = true
	hero.position = spot
	var g = arena.ground
	g._image_t = TuneS.IMAGE_EVERY - 0.01
	g.step(DT)
	check(g.decoy != null and g.decoy.position == spot, "Afterimage: a copy where you stood")
	var e = foe(spot + Vector2(0, 150))
	var elite = foe(spot + Vector2(0, -150))
	elite.is_elite = true
	var far = foe(spot + Vector2(400, 0))
	check(g.lure(e) == g.decoy, "a regular enemy near it chases it")
	check(g.lure(elite) == null, "not an elite")
	check(g.lure(far) == null, "not one past 300 px")
	hero.position = spot + Vector2(0, 260)
	var before: float = e.position.distance_to(spot)
	for i in 10:
		e.step(DT)
	check(e.position.distance_to(spot) < before, "it walks to the copy, not to you")
	for i in int(1.0 / DT):
		g.step(DT)
	check(g.decoy == null, "for 1 s")
	hero.position = spot
	_sys_plain()


func _test_trowel(spot: Vector2) -> void:
	_sys_plain()
	run.trowel = true
	hero.position = spot
	var g = arena.ground
	g._kills = 0
	var e = foe(spot + Vector2(150, 0))
	e.copy = true
	arena.on_enemy_died(e)
	check(g._kills == 0, "Mason's Trowel: a doubled copy doesn't count")
	e.copy = false
	for i in TuneS.TROWEL_EVERY - 1:
		g.on_kill(e)
	check(g.walls.is_empty(), "nothing for 7 kills")
	g.on_kill(e)
	check(g.walls.size() == 1, "the 8th leaves a wall")
	var w: Dictionary = g.walls[0]
	var across: float = absf((w["b"] - w["a"]).normalized().dot(Vector2.RIGHT))
	check(across < 0.01, "across the line to you")
	var speed: float = Bank.ENEMY_BULLET_SPEED
	arena.spawn_enemy_bullet(e.position + Vector2(40, 0), Vector2(-speed, 0), 5.0, e)
	var shot = arena.enemy_bullets.back()
	for i in 20:
		arena._step_bullets(DT)
	check(not shot.alive and run.hp == run.max_hp, "an enemy shot breaks on it")
	check(not g.stops(spot, spot + Vector2(0, 40), 4.0), "elsewhere shots fly on")
	for i in TuneS.TROWEL_EVERY * 5:
		g.on_kill(e)
	check(g.walls.size() == TuneS.TROWEL_MAX, "4 walls at most")
	for i in int((TuneS.TROWEL_TIME + 0.1) / DT):
		g.step(DT)
	check(g.walls.is_empty(), "for 8 s")
	_sys_plain()


func _test_second_hand() -> void:
	_sys_plain()
	arena._start_clock(arena.wave)
	var left: float = arena.clock_left
	hero.moving = false
	arena._step_clock(1.0)
	check(is_equal_approx(left - arena.clock_left, 1.0), "the clock runs at full pace")
	run.second_hand = true
	left = arena.clock_left
	arena._step_clock(1.0)
	check(is_equal_approx(left - arena.clock_left, 0.75), "Second Hand: 75% standing still")
	hero.moving = true
	left = arena.clock_left
	arena._step_clock(1.0)
	check(is_equal_approx(left - arena.clock_left, 1.0), "full pace on the move")
	hero.moving = false
	_sys_plain()


func _test_snooze() -> void:
	_sys_plain()
	run.snooze = true
	run.snooze_block = -1
	var w: int = arena.wave
	var overruns: int = run.overruns
	arena._overrun()
	check(arena.snooze_t > 9.9 and arena.wave == w, "Snooze: the next wave waits")
	check(run.overruns == overruns + 1 and arena._overran, "the wave is out of time all the same")
	arena._step_clock(5.0)
	check(arena.wave == w, "still waiting at 5 s")
	arena._step_clock(5.1)
	check(arena.wave == w + 1 and arena.snooze_t <= 0.0, "then it joins")
	arena._overrun()
	check(arena.wave == w + 2 and arena.snooze_t <= 0.0, "once a block")
	_sys_plain()
	arena._spawn_queue.clear()
	clear_field()
