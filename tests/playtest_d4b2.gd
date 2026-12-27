extends "res://tests/playtest_d4b.gd"
## Batch 2's ball and Sieve items in a live arena (D4b-ii; docs/ITEM_WEB.md
## sections 5 and 6). Split from playtest_d4b.gd to keep it short;
## tests/playtest.tscn runs this script, which inherits every other case.

const BoardGenS := preload("res://src/dropper/board_gen.gd")
const DropperS := preload("res://src/dropper/dropper.gd")
const UpgradesS := preload("res://src/upgrades.gd")
const D4D := [
	"split_peg",
	"tight_gate",
	"ball_armour",
	"ball_rush",
	"ripe_balls",
	"ball_mines",
	"pick_me_up",
	"fools_gold",
	"sieve_echo",
	"bruise_jar"
]


func test_balls() -> void:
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
	_test_ripe(spot)
	_test_pick_me_up(spot)
	_test_rush(spot)
	_test_mines(spot)
	_test_fools_gold()
	_test_armour()
	_test_jar()
	_test_split_peg()
	_test_tight_gate()
	_test_last_sieve()
	_test_echo_tier()
	_balls_plain()
	# Last: opening the board frees the arena.
	await _test_jar_sieve()
	_finished = true


func _balls_plain() -> void:
	for f: String in D4D:
		run.set(f, false)
	arena.pickups.drops.clear()
	arena.pickups.remaining = 0
	arena.pickups._ripe_carry = 0.0
	run.pickup_bonus = 0.0
	run.pickup_carry = 0.0
	hero.rush_piles = 0
	hero.rush_t = 0.0
	run.jar = 0
	run.jar_hits = 0
	run.hp = run.max_hp
	run.crit_chance = 0.0
	run.dodge = 0.0
	hero.iframes = 0.0
	clear_field()


func _pile(pos: Vector2, value: int, age := 0.0) -> Dictionary:
	## A pile on the ground, as an elite's scatter leaves it.
	var d := {"from": pos, "pos": pos, "age": age, "value": value}
	arena.pickups.drops.append(d)
	arena.pickups.remaining += value
	return d


func _age(secs: float) -> void:
	## Let the piles lie (collect() ages them) with the hero out of reach.
	var at: Vector2 = hero.position
	hero.position = at + Vector2(2000, 0)
	for i in int(round(secs / DT)):
		arena.pickups.collect(DT, hero, 1.0, run.ripe_balls)
	hero.position = at


func _test_ripe(spot: Vector2) -> void:
	_balls_plain()
	run.ripe_balls = true
	_pile(spot, 100)
	_age(0.42 + 4.05)
	var paid: int = arena.pickups.collect(DT, hero, 1.0, true)
	check(paid == 120 and arena.pickups.last_ripe == 20, "Ripe Balls: +20%% after 4 s (%d)" % paid)
	check(arena.pickups.last_piles == 1, "one pile counted")
	_pile(spot, 100)
	_age(0.42 + 8.0)
	paid = arena.pickups.collect(DT, hero, 1.0, true)
	check(paid == 130, "blinking piles still pay capped growth (%d)" % paid)
	_pile(spot, 17)
	_age(0.42 + 8.5)
	var carried := _pile(spot, 23, 0.42 + 8.999)
	carried["carried"] = true
	_pile(spot, 11)
	_age(1.0)
	check(arena.pickups.remaining == 34, "only the old loose pile expired")
	check(arena.pickups.drops.size() == 2, "expiry removes the pile")
	carried["carried"] = false
	check(arena.pickups.collect(DT, hero) == 34, "last-moment delivery and young pile pay")
	check(arena.pickups.collect_all() == 0, "sweep cannot bank expired balls")
	_pile(spot + Vector2(300, 0), 100)
	_age(0.42 + 6.1)
	check(arena.pickups.collect_all() == 100, "clearing the fixture returns the original value")
	# Deep Pockets counts only the plain part; the growth comes on top.
	run.pickup_bonus = 0.1
	run.pickup_carry = 0.0
	_pile(spot, 100)
	_age(0.42 + 6.1)
	var before: int = run.balls
	arena._pick_up(DT)
	check(
		run.balls - before == 140,
		"Deep Pockets on the plain 100, then +30 (%d)" % (run.balls - before)
	)
	_balls_plain()
	_pile(spot, 100)
	_age(0.42 + 6.1)
	check(arena.pickups.collect(DT, hero, 1.0, false) == 100, "without it, plain")
	_balls_plain()


func _test_pick_me_up(spot: Vector2) -> void:
	_balls_plain()
	run.pick_me_up = true
	run.hp = run.max_hp - 50.0
	_pile(spot, 40, 1.0)
	arena._pick_up(DT)
	check(absf(run.max_hp - run.hp - 40.0) < 0.01, "Pick-Me-Up: 40 balls heal 10 HP")
	run.ripe_balls = true
	run.hp = run.max_hp - 50.0
	_pile(spot, 40)
	_age(0.42 + 6.1)
	arena._pick_up(DT)
	check(absf(run.max_hp - run.hp - 37.0) < 0.01, "Ripe's growth heals too (52 paid: 13 HP)")
	run.hp = run.max_hp - 50.0
	_pile(spot + Vector2(300, 0), 40, 1.0)
	arena.pickups.collect_all()
	check(run.hp == run.max_hp - 50.0, "the sweep heals nothing")
	_balls_plain()


func _test_rush(spot: Vector2) -> void:
	_balls_plain()
	var plain: float = hero.fire_rate()
	run.ball_rush = true
	for k in 3:
		_pile(spot + Vector2(k * 3, 0), 10, 1.0)
	arena._pick_up(DT)
	check(hero.rush_piles == 3, "Ball Rush: a stack a pile (%d)" % hero.rush_piles)
	check(absf(hero.fire_rate() / plain - 1.15) < 0.001, "+5%% fire rate each")
	hero.rush(20)
	check(absf(hero.fire_rate() / plain - 1.4) < 0.001, "up to +40%%")
	hero.rush_t = DT * 0.5
	hero.step(DT, Vector2.ZERO, Vector2.ZERO)
	check(hero.rush_piles == 0 and hero.fire_rate() == plain, "gone 12 s after the last pile")
	hero.rush(1)
	check(absf(hero.rush_t - TuneS.RUSH_TIME) < 0.001, "a new pile starts the 12 s over")
	run.ball_rush = false
	hero.rush_piles = 0
	hero.rush_t = 0.0
	_pile(spot, 10, 1.0)
	arena._pick_up(DT)
	check(hero.rush_piles == 0, "without it, no stacks")
	_balls_plain()


func _test_mines(spot: Vector2) -> void:
	_balls_plain()
	run.ball_mines = true
	arena.shots._blasts_left = 20
	var at := spot + Vector2(160, 0)
	_pile(at, 30, 1.0)
	_pile(at + Vector2(0, 90), 30, 0.1)
	var held := _pile(at + Vector2(0, -90), 30, 1.0)
	held["carried"] = true
	var e = foe(at)
	var e2 = foe(at + Vector2(0, 90))
	var e3 = foe(at + Vector2(0, -90))
	var hp: float = e.hp
	arena.shots.step_mines()
	var want: float = run.dmg * TuneS.MINE_SHARE
	check(
		absf(hp - e.hp - want) < 0.5, "Ball Mines: a blast for 2× your damage (%.1f)" % (hp - e.hp)
	)
	check(arena.pickups.drops.size() == 2, "the pile is gone")
	check(arena.pickups.remaining == 60, "and its balls are lost (%d)" % arena.pickups.remaining)
	check(e2.hp == e2.max_hp, "a pile still landing is not armed")
	check(e3.hp == e3.max_hp, "nor one a drone carries")
	clear_field()
	arena.pickups.drops.clear()
	arena.pickups.remaining = 0
	run.hp = run.max_hp
	_pile(spot + Vector2(10, 0), 30, 1.0)
	foe(spot + Vector2(10, 0))
	arena.shots.step_mines()
	check(run.hp < run.max_hp, "your own blast: it hurts you too")
	run.ball_mines = false
	_pile(spot + Vector2(160, 0), 30, 1.0)
	var e4 = foe(spot + Vector2(160, 0))
	arena.step(DT)
	check(
		e4.hp == e4.max_hp and arena.pickups.drops.size() == 1, "without it, piles are only balls"
	)
	_balls_plain()


func _test_fools_gold() -> void:
	_balls_plain()
	check(arena.enemy_speed_mult() == 1.0, "enemies at their own pace")
	run.fools_gold = true
	check(absf(arena.enemy_speed_mult() - 1.15) < 0.001, "Fool's Gold: enemies 15% faster")
	arena.frantic = true
	var both: float = Bank.FRANTIC_SPEED * 1.15
	check(absf(arena.enemy_speed_mult() - both) < 0.001, "through the frenzy's multiplier")
	arena.frantic = false
	run.wave_damage = 0.0
	var before: int = run.balls
	arena.state = "fight"
	arena._is_boss_wave = false
	arena._check_cleared()
	var flawless := int(round(Bank.clean_clear_max(run.wave) * Bank.FLAWLESS_MULT))
	var got: int = run.balls - before
	check(got == int(round(flawless * 1.5)), "a clean clear pays 50%% more (%d)" % got)
	arena.state = "fight"
	var picked: Array = run.picked_upgrades.duplicate()
	run.picked_upgrades.append("fools_gold")
	UpgradesS.recompute(run)
	check(
		absf(run.elite_ball_mult - run.base["elite_ball_mult"] - 0.5) < 0.001,
		"elites drop 50% more"
	)
	run.picked_upgrades = picked
	UpgradesS.recompute(run)
	_balls_plain()


func _test_armour() -> void:
	_balls_plain()
	var plain := _hurt(20.0)
	run.ball_armour = true
	run.banked = 0
	check(absf(_hurt(20.0) - plain) < 0.001, "Ball Armor: nothing kept back, nothing off")
	run.banked = 105
	check(absf(_hurt(20.0) / plain - 0.9) < 0.001, "105 kept back: −10%")
	run.banked = 5000
	check(absf(_hurt(20.0) / plain - 0.75) < 0.001, "up to −25%")
	run.banked = 0
	_balls_plain()


func _test_jar() -> void:
	_balls_plain()
	var wave: int = run.wave
	run.bruise_jar = true
	run.wave = 7
	_hurt(5.0)
	check(
		run.jar == 7 and run.jar_hits == 1, "Bruise Jar: a hit jars the wave number (%d)" % run.jar
	)
	run.pocket_shield = true
	hero.blocks = 1
	_hurt(5.0)
	check(run.jar == 7, "a blocked hit jars nothing")
	run.pocket_shield = false
	hero.blocks = 0
	run.hp = run.max_hp
	hero.take_damage(5.0, true)
	check(run.jar == 7, "nor a hazard's burn")
	hero.self_hit(2.0)
	check(run.jar == 14, "your own blast does")
	for i in 12:
		_hurt(5.0)
	check(run.jar_hits == 10 and run.jar == 70, "10 hits a block (%d)" % run.jar)
	var before: int = run.balls
	check(run.empty_jar() == 70 and run.balls == before + 70, "the jar joins the bank")
	check(run.jar == 0 and run.jar_hits == 0, "and a new block starts")
	run.wave = run.dropper_waves().back()
	run.jar_hit()
	check(run.jar == run.wave, "the last Sieve's own wave still jars")
	run.wave += 1
	run.jar_hit()
	check(run.jar == run.wave - 1, "but not after it: no board is left to empty it")
	run.jar = 0
	run.jar_hits = 0
	run.balls = before
	run.wave = wave
	_balls_plain()


func _split_board() -> Dictionary:
	## A board with all its split pegs.
	var rng := RandomNumberGenerator.new()
	for def: Dictionary in BoardGenS.catalogue():
		var b := BoardGenS.setup(rng, {"board": def["id"]})
		var pegs: PackedVector2Array = b["pegs"].duplicate()
		var radii: PackedFloat32Array = b["radii"].duplicate()
		if BoardGenS.add_split_pegs(b).size() == TuneS.SPLIT_PEGS:
			# Put the board back as it was: the dropper adds them itself.
			b["pegs"] = pegs
			b["radii"] = radii
			BoardGenS.index(b)
			return b
	return {}


func _test_split_peg() -> void:
	var board := _split_board()
	check(not board.is_empty(), "Split Peg: a board with all its split pegs")
	if board.is_empty():
		return
	var d = DropperS.new()
	d.external_stepping = true
	d.run = run
	run.split_peg = true
	var keep_balls: int = run.balls
	var keep_banked: int = run.banked
	run.balls = 100
	run.banked = 0
	d.board = board
	add_child(d)
	check(d.board["split"].size() == 5, "five green pegs added")
	d.begin_drop()
	var peg: Vector2 = d.board["pegs"][d.board["split"][0]]
	var ball = BoardGenS.make_ball(peg + Vector2(0, -8), Vector2.ZERO, 15)
	d._sensors(ball)
	check(ball.split and d._pending.size() == 1, "a touch splits the ball in two")
	check(d.split_gain == 15 and d.potential == 115, "worth as much again (%d)" % d.split_gain)
	check(d._pending[0].split, "the twin is born split: no loops")
	d._sensors(ball)
	check(d._pending.size() == 1, "a ball splits once")
	var b2 = BoardGenS.make_ball(peg + Vector2(0, -8), Vector2.ZERO, 15)
	d._sensors(b2)
	check(d.split_gain == 20, "up to +20%% of the throw (%d)" % d.split_gain)
	var b3 = BoardGenS.make_ball(peg + Vector2(0, -8), Vector2.ZERO, 15)
	d._sensors(b3)
	check(d.split_gain == 20 and d._pending.size() == 2, "then the pegs go dull")
	d.queue_free()
	run.split_peg = false
	var d2 = DropperS.new()
	d2.external_stepping = true
	d2.run = run
	d2.board = _split_board()
	add_child(d2)
	check(d2.board["split"].is_empty(), "without it, no split pegs")
	d2.queue_free()
	run.balls = keep_balls
	run.banked = keep_banked


func _best_mult(gates: Array) -> Dictionary:
	var best := {}
	for g: Dictionary in gates:
		if g["type"] == "mult" and not g["hidden"]:
			if best.is_empty() or int(g["value"]) > int(best["value"]):
				best = g
			elif int(g["value"]) == int(best["value"]) and float(g["y"]) < float(best["y"]):
				best = g
	return best


func _test_tight_gate() -> void:
	var rng := RandomNumberGenerator.new()
	var plain := {}
	var tight := {}
	for def: Dictionary in BoardGenS.catalogue():
		rng.seed = 11
		var a := BoardGenS.setup(rng, {"sieve": 1, "board": def["id"]})
		rng.seed = 11
		var b := BoardGenS.setup(rng, {"sieve": 1, "board": def["id"], "tight": true})
		if not _best_mult(a["gates"]).is_empty():
			plain = a
			tight = b
			break
	check(not plain.is_empty(), "Tight Gate: a board with a × gate")
	if plain.is_empty():
		return
	var was := _best_mult(plain["gates"])
	var now: Dictionary = {}
	var marked := 0
	for g: Dictionary in tight["gates"]:
		if g.get("tight", false):
			now = g
			marked += 1
	check(marked == 1, "one gate is tightened")
	var want := int(ceil(int(was["value"]) * 1.5))
	var got := int(now.get("value", 0))
	check(got == want, "worth 50%% more, rounded up (x%d)" % got)
	check(absf(float(now.get("w", 0)) - float(was["w"]) * 0.5) < 0.01, "and half as wide")
	check(float(now.get("y", -1)) == float(was["y"]), "the best × gate on show")


func _test_last_sieve() -> void:
	var keep: int = run.wave
	run.wave = run.dropper_waves().back()
	for id: String in ["ball_armour", "sieve_echo"]:
		check(
			UpgradesS.eligible(run, UpgradesS.find(id)),
			"%s is still offered after the last Sieve" % id
		)
	for id: String in D4D:
		if id in ["ball_armour", "sieve_echo"]:
			continue
		check(
			not UpgradesS.eligible(run, UpgradesS.find(id)), "%s is not, after the last Sieve" % id
		)
	run.wave = keep
	check(UpgradesS.eligible(run, UpgradesS.find("split_peg")), "before it, Split Peg is")


func _test_echo_tier() -> void:
	## Sieve Echo is "+X%" damage like a staple (second reviewer), rebuilt
	## at each Sieve.
	var keep := [
		run.balls,
		run.banked,
		run.sieve_gain,
		run.picked_upgrades.duplicate(),
		run.granted_upgrades.duplicate()
	]
	run.echo = 0.0
	run.granted_upgrades = []
	run.picked_upgrades = ["sieve_echo"]
	UpgradesS.recompute(run)
	var d0: float = run.dmg
	run.bank_sieve(100, 280)
	check(absf(run.echo - 0.18) < 0.0001, "Sieve Echo: ×2.8 is +18%% (%.3f)" % run.echo)
	check(absf(run.dmg / d0 - 1.18) < 0.001, "in the damage stat itself (%.3f)" % (run.dmg / d0))
	run.bank_sieve(100, 130)
	check(absf(run.echo - 0.03) < 0.0001, "a whole 10%% step at a time (%.3f)" % run.echo)
	run.bank_sieve(100, 2000)
	check(absf(run.echo - 0.3) < 0.0001, "up to +30%")
	run.bank_sieve(100, 60)
	check(run.echo == 0.0 and absf(run.dmg - d0) < 0.001, "a losing Sieve: nothing")
	run.picked_upgrades = []
	run.bank_sieve(100, 280)
	UpgradesS.recompute(run)
	check(absf(run.dmg - d0) < 0.001, "without it, the growth pays no damage")
	run.echo = 0.0
	run.balls = keep[0]
	run.banked = keep[1]
	run.sieve_gain = keep[2]
	run.picked_upgrades = keep[3]
	run.granted_upgrades = keep[4]
	UpgradesS.recompute(run)


func _test_jar_sieve() -> void:
	## A jar with nothing else earned still opens the board.
	_balls_plain()
	run.banked = run.balls
	run.jar = 30
	run.bank_rate = 0.0
	game._on_dropper_ready(run.wave)
	await settle()
	check(game.dropper != null and run.sieve_throw() == 30, "Bruise Jar: the jar opens the board")
	check(run.jar == 0, "and is emptied into the throw")
	if game.dropper != null:
		game.hud.dropper = null
		game.dropper.queue_free()
		game.dropper = null
	await settle()
