extends "res://tests/playtest_batch2.gd"
## Batch 2's body items in a live arena (D4a-ii; docs/ITEM_WEB.md sections
## 5 and 6). Split from playtest_batch2.gd to keep it short;
## tests/playtest.tscn runs this script, which inherits every other case.

const D4B := [
	"pocket_shield",
	"last_gasp",
	"long_stride",
	"skittish",
	"headlong",
	"back_wall",
	"brimful",
	"startle",
	"return_sender",
	"stomp_boots"
]


func test_body2() -> void:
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
	run.dodge = 0.0
	_test_blocks()
	_test_brimful()
	_test_speeds(spot)
	_test_back_wall(spot)
	_test_startle(spot)
	_test_return(spot)
	_test_stomp(spot)
	_test_small_frame(spot)
	_body_plain()
	_finished = true


func _body_plain() -> void:
	for f: String in D4B:
		run.set(f, false)
	run.kinetic_shield = false
	run.hero_scale = 1.0
	hero.blocks = 0
	hero.skittish_t = 0.0
	hero._stride_t = 0.0
	hero._headlong = false
	hero._walled = false
	hero.iframes = 0.0
	run.overheal = 0.0
	run.hp = run.max_hp
	clear_field()


func _hit(amount := 5.0, from_shot := false) -> bool:
	## A hit with no i-frames in the way.
	hero.iframes = 0.0
	return hero.take_damage(amount, false, from_shot)


func _test_blocks() -> void:
	_body_plain()
	run.pocket_shield = true
	arena.start_wave(arena.wave)
	arena.state = "fight"
	arena._spawn_queue.clear()
	check(hero.blocks == 1, "Pocket Shield: a block when a wave starts")
	var hp: float = run.hp
	check(not _hit(), "it blocks the first hit")
	check(run.hp == hp and hero.blocks == 0, "and is spent")
	check(_hit(), "the next hit lands")
	hero.add_block()
	hero.self_hit(1.0)
	check(
		hero.blocks == 1 and run.hp < hp, "your own blast passes it (only the ward's card names it)"
	)
	hero.add_block()
	check(hero.blocks == 1, "one charge per block item")
	# Kinetic Ward and Pocket Shield: one counter, two charges.
	run.kinetic_shield = true
	hero._no_dmg_t = 99.0
	hero._step_blocks()
	check(hero.blocks == 2, "with Kinetic Ward: two charges")
	_hit()
	_hit()
	check(hero.blocks == 0, "each hit spends one")
	hero._no_dmg_t = run.shield_recharge - 0.1
	hero._step_blocks()
	check(hero.blocks == 0, "the ward needs its 5 s")
	hero._no_dmg_t = run.shield_recharge
	hero._step_blocks()
	check(hero.blocks == 1, "then refills one")
	hero.self_hit(1.0)
	check(hero.blocks == 0, "and with the ward, your own blast uses it")
	_body_plain()


func _test_brimful() -> void:
	_body_plain()
	run.brimful = true
	run.hp = run.max_hp
	run.heal(run.max_hp * 0.1)
	hero._step_blocks()
	check(hero.blocks == 0, "Brimful: 10% past full isn't a block yet")
	run.heal(run.max_hp * 0.06)
	hero._step_blocks()
	check(hero.blocks == 1, "15% past full stores one")
	run.heal(run.max_hp * 0.5)
	hero._step_blocks()
	check(hero.blocks == 1 and hero._brim == 0.0, "holding it, the overflow is lost")
	run.hp = run.max_hp * 0.5
	hero.blocks = 0
	run.heal(run.max_hp * 0.3)
	hero._step_blocks()
	check(hero.blocks == 0 and hero._brim == 0.0, "healing below full fills nothing")
	_body_plain()


func _test_speeds(spot: Vector2) -> void:
	_body_plain()
	hero.position = spot
	var s0: float = hero.speed()
	var r0: float = hero.fire_rate()
	run.last_gasp = true
	run.hp = run.max_hp * 0.25
	check(is_equal_approx(hero.speed(), s0 * 1.2), "Last Gasp: +20% speed under 30% HP")
	check(is_equal_approx(hero.fire_rate(), r0 * 1.4), "and +40% fire rate")
	run.hp = run.max_hp * 0.5
	check(is_equal_approx(hero.speed(), s0), "not above 30%")
	run.last_gasp = false
	run.long_stride = true
	for i in int(1.0 / DT):
		hero.step(DT, Vector2.RIGHT, Vector2.ZERO)
	check(is_equal_approx(hero.speed(), s0), "Long Stride: nothing in the first 2 s")
	for i in int(1.1 / DT):
		hero.step(DT, Vector2.LEFT, Vector2.ZERO)
	check(is_equal_approx(hero.speed(), s0 * 1.2), "then +20%, turning or not")
	hero.step(DT, Vector2.ZERO, Vector2.ZERO)
	check(is_equal_approx(hero.speed(), s0), "until you stop")
	run.long_stride = false
	run.skittish = true
	run.pocket_shield = true
	hero.add_block()
	_hit()
	check(hero.skittish_t == 0.0, "Skittish: a blocked hit is not a hit")
	_hit()
	check(is_equal_approx(hero.speed(), s0 * 1.4), "a hit: +40% speed")
	run.last_gasp = true
	run.hp = run.max_hp * 0.25
	check(is_equal_approx(hero.speed(), s0 * 1.6), "speed bonuses add up")
	run.last_gasp = false
	run.hp = run.max_hp
	for i in int(2.05 / DT):
		hero.step(DT, Vector2.ZERO, Vector2.ZERO)
	check(is_equal_approx(hero.speed(), s0), "for 2 s")
	run.skittish = false
	run.headlong = true
	hero.position = spot
	foe(spot + Vector2(200, 0))
	check(hero._toward_enemy(Vector2(1, 0.5)), "Headlong: toward the nearest enemy")
	check(not hero._toward_enemy(Vector2(0, 1)), "not across")
	hero.step(DT, Vector2.RIGHT, Vector2.ZERO)
	check(is_equal_approx(hero.speed(), s0 * 1.2), "+20% speed")
	hero.step(DT, Vector2.LEFT, Vector2.ZERO)
	check(is_equal_approx(hero.speed(), s0), "nothing running away")
	_body_plain()


func _test_back_wall(spot: Vector2) -> void:
	_body_plain()
	run.back_wall = true
	hero.position = spot
	hero.step(DT, Vector2.ZERO, Vector2.ZERO)
	check(not hero._walled, "Back to the Wall: nothing in the open")
	var hp: float = run.hp
	_hit(10.0)
	var open_taken: float = hp - run.hp
	run.hp = run.max_hp
	var box: Rect2 = arena.terrain.boxes.values()[0]
	hero.position = Vector2(box.position.x - hero.radius() - 12.0, box.get_center().y)
	hero.step(DT, Vector2.ZERO, Vector2.ZERO)
	check(hero._walled, "next to a crate it pays")
	hp = run.hp
	_hit(10.0)
	check(is_equal_approx(hp - run.hp, open_taken * 0.75), "−25% damage taken")
	hero.position = spot
	_body_plain()


func _test_startle(spot: Vector2) -> void:
	_body_plain()
	run.startle = true
	hero.position = spot
	var near = foe(spot + Vector2(150, 0))
	var far = foe(spot + Vector2(0, 280))
	run.pocket_shield = true
	hero.add_block()
	_hit()
	check(near.status.startle_t == 0.0, "Startle: a blocked hit is not a hit")
	_hit()
	check(is_equal_approx(near.status.startle_t, TuneS.STARTLE_TIME), "a hit slows enemies near")
	check(far.status.startle_t == 0.0, "not those past 250 px")
	near.status.step(TuneS.STARTLE_TIME + 0.01)
	check(near.status.startle_t == 0.0, "for 1.5 s")
	_body_plain()


func _test_return(spot: Vector2) -> void:
	_body_plain()
	run.return_sender = true
	hero.position = spot
	var shooter = foe(spot + Vector2(300, 0), "spitter")
	shooter.shot_cd = 99.0
	var speed: float = Bank.ENEMY_BULLET_SPEED
	arena.spawn_enemy_bullet(spot + Vector2(40, 0), Vector2(-speed, 0), 5.0, shooter)
	var before: int = arena.bullets.size()
	hero.iframes = 0.0
	for i in 30:
		arena._step_bullets(DT)
		if arena.bullets.size() > before:
			break
	check(arena.bullets.size() == before + 1, "Return to Sender: the shot comes back")
	var back = arena.bullets.back()
	check(back.gen == 1 and back.live == 0.0, "as a spawned shot with no live bonus")
	check(back.vel.normalized().dot(Vector2.RIGHT) > 0.99, "at the shooter")
	var hp: float = shooter.hp
	for i in int(1.0 / DT):
		arena.shots.begin_step(DT)
		arena._step_bullets(DT)
	check(is_equal_approx(hp - shooter.hp, run.dmg), "for your shot damage")
	clear_field()
	shooter = foe(spot + Vector2(300, 0), "spitter")
	shooter.shot_cd = 99.0
	run.pocket_shield = true
	hero.add_block()
	arena.spawn_enemy_bullet(spot + Vector2(40, 0), Vector2(-speed, 0), 5.0, shooter)
	before = arena.bullets.size()
	hero.iframes = 0.0
	for i in 30:
		arena._step_bullets(DT)
	check(arena.bullets.size() == before, "a blocked shot doesn't come back")
	_body_plain()


func _test_stomp(spot: Vector2) -> void:
	_body_plain()
	run.stomp_boots = true
	hero.position = spot
	arena.shots.begin_step(DT)
	var fired: int = run.blasts_fired
	hero._stomp_d = TuneS.STOMP_EVERY - 1.0
	hero.step(DT, Vector2.RIGHT, Vector2.ZERO)
	check(run.blasts_fired == fired, "Stomp Boots: with nobody near, just dust")
	check(hero._stomp_d < 10.0, "every 150 px")
	var e = foe(hero.position + Vector2(40, 0))
	var hp: float = e.hp
	var mine: float = run.hp
	var own: int = run.self_blasts
	arena.shots.begin_step(DT)
	arena.shots.stomp(hero.position)
	check(run.blasts_fired == fired + 1, "a blast at your feet")
	check(is_equal_approx(hp - e.hp, run.dmg * 0.5), "for half your damage")
	check(run.hp == mine and run.self_blasts == own, "it doesn't hurt you")
	_body_plain()


func _test_small_frame(spot: Vector2) -> void:
	_body_plain()
	hero.position = spot
	run.hero_scale = TuneS.SMALL_SCALE
	hero.step(DT, Vector2.ZERO, Vector2.ZERO)
	check(is_equal_approx(hero.radius(), Bank.HERO_RADIUS * 0.7), "Small Frame: 30% smaller")
	check(is_equal_approx(hero.scale.x, 0.7), "and drawn so")
	_body_plain()
	hero.step(DT, Vector2.ZERO, Vector2.ZERO)
