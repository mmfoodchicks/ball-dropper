extends "res://tests/playtest_threats.gd"
## The Sieve's treasure ball and cursed gate (docs/THREATS_PLAN.md
## section 4): the rules on a bare board, where balls fall straight, then
## both in a live run.

const RunS := preload("res://src/run_state.gd")
const SieveBotS := preload("res://src/dropper/sieve_bot.gd")
const SieveThreatsS := preload("res://src/dropper/sieve_threats.gd")
## A gate as wide as the board: every ball passes it.
const WIDE := 440.0

## What the last board from _sieve() told of its threats, in order.
var _met: Array = []


func test_sieve2() -> void:
	_test_treasure_wait()
	_test_treasure_tap()
	_test_treasure_gates()
	_test_treasure_path()
	_test_treasure_pay()
	_test_treasure_limits()
	_test_cursed_toll()
	_test_cursed_rules()
	_test_sieve_players()
	_test_chosen_spots()
	await _test_live_treasure()
	await _test_treasure_screen()
	_finished = true


func _sieve(gates: Array, opts := {}) -> Node2D:
	## A Sieve on a bare board. Gates are [kind, x, y, width, number]; opts:
	## id, throw, treasure (false: none), shard, ring, jumps, portals.
	var slots: Array = []
	for g: Array in gates:
		slots.append([g[1], g[2], g[3]])
	var board := (
		BoardGenS
		. build(
			{
				"id": opts.get("id", "bare"),
				"slots": slots,
				"jumps": opts.get("jumps", []),
				"portals": opts.get("portals", []),
			}
		)
	)
	for i in gates.size():
		var g: Array = gates[i]
		var gate := BoardGenS.make_gate(i, str(g[0]), Vector2(g[1], g[2]), g[3])
		gate["slot"] = i
		gate["value"] = g[4]
		match str(g[0]):
			"add":
				gate["uses"] = 5
				gate["max_uses"] = 5
			"sub":
				gate["counter"] = g[4]
		board["gates"].append(gate)
	BoardGenS.index(board)
	var d = DropperS.new()
	d.external_stepping = true
	d.fixed_seed = 5
	d.run = RunS.build("ranger", {}, {})
	d.run.balls = int(opts.get("throw", 12))
	d.run.threat_ring = int(opts.get("ring", 1))
	d.board = board
	_met = []
	d.threat_met.connect(func(id: String) -> void: _met.append(id))
	add_child(d)
	d.threats.stage = SieveThreatsS.Stage.NONE
	if opts.get("treasure", true):
		d.threats.stage = SieveThreatsS.Stage.DUE
	d.threats.shard = opts.get("shard", false)
	return d


func _until(d, done: Callable, secs := 45.0) -> float:
	## Step until `done` says so; the seconds it took.
	var t := 0.0
	while t < secs and not done.call():
		d.step(DT)
		t += DT
	return t


func _settled(d) -> bool:
	return d.phase == "settled"


func _treasure(d):
	## The treasure ball on the board, or null.
	for b in d.balls:
		if b.prize > 0:
			return b
	return null


func _press(d, index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	d._unhandled_input(event)


func _slide(d, index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	d._unhandled_input(event)


func _hang(d) -> void:
	## Pour, and stop as the treasure ball hangs at the aim.
	d.begin_drop()
	_until(d, d.threats.poised)


# ---------------------------------------------------------------- the last ball


func _test_treasure_wait() -> void:
	var d = _sieve([])
	d.step(DT)
	check(_met.is_empty(), "a treasure ball isn't told as the board opens")
	d.begin_drop()
	_until(d, func() -> bool: return d.drops_left == 0)
	check(_treasure(d) == null, "it doesn't fall with the pour")
	_until(d, d.threats.poised)
	check(_met == ["treasure"], "told once, as it is about to drop %s" % str(_met))
	var gap := _until(d, func() -> bool: return _treasure(d) != null)
	check(
		absf(gap - ThreatsS.TREASURE_WAIT) <= 2.1 * DT,
		"it hangs for %.2f s (%.2f)" % [ThreatsS.TREASURE_WAIT, gap]
	)
	var ball = _treasure(d)
	check(ball.val == 0 and ball.prize == 1, "worth no balls, times one")
	check(absf(ball.pos.x - d.aim_x) <= SieveThreatsS.JITTER + 0.5, "it falls from the aim")
	_until(d, _settled.bind(d))
	check(d.phase == "settled" and d.collected == 12, "the board settles, the throw untouched")
	check(d.potential == d.collected, "and no ball is lost track of")
	check(_met == ["treasure"], "still told once")
	d.free()
	# Without one, nothing waits.
	d = _sieve([], {"treasure": false})
	d.begin_drop()
	_until(d, _settled.bind(d))
	check(d.result()["treasure"].is_empty() and _met.is_empty(), "a plain board has none")
	d.free()


func _test_treasure_tap() -> void:
	# A drag while it hangs steers it; letting go doesn't drop it.
	var d = _sieve([])
	_hang(d)
	_press(d, 0, Vector2(120, 400), true)
	_slide(d, 0, Vector2(330, 400))
	_press(d, 0, Vector2(330, 400), false)
	d.step(DT)
	check(d.threats.poised() and d.aim_x == 330.0, "a drag steers it and lets it hang")
	_until(d, func() -> bool: return _treasure(d) != null)
	check(absf(_treasure(d).pos.x - 330.0) < 5.0, "it falls where the drag ended")
	d.free()
	# A tap drops it there at once.
	d = _sieve([])
	_hang(d)
	_press(d, 0, Vector2(150, 500), true)
	d.step(DT)
	check(d.threats.poised(), "a finger down is not a tap yet")
	_press(d, 0, Vector2(152, 501), false)
	d.step(DT)
	check(_treasure(d) != null, "a tap drops it at once")
	check(absf(_treasure(d).pos.x - 150.0) < 5.0, "from where the player tapped")
	d.free()
	# The finger that steered the pour may lift, and the status bar isn't the
	# board.
	d = _sieve([])
	d.begin_drop()
	_press(d, 0, Vector2(200, 500), true)
	_until(d, d.threats.poised)
	_press(d, 0, Vector2(200, 500), false)
	_press(d, 1, Vector2(60, 50), true)
	_press(d, 1, Vector2(60, 50), false)
	d.step(DT)
	check(d.threats.poised() and d.aim_x == 200.0, "neither the pour's finger nor the bar taps")
	d.free()


func _test_treasure_gates() -> void:
	# x2 and x3 multiply it; an add, a dry subtract and Split Peg don't touch
	# it.
	var rows := [
		["mult", 240, 200, WIDE, 2],
		["add", 240, 300, WIDE, 9],
		["sub", 240, 400, WIDE, 7],
		["mult", 240, 500, WIDE, 3],
	]
	var d = _sieve(rows, {"throw": 12})
	d.board["gates"][1]["uses"] = 99
	_hang(d)
	_until(d, func() -> bool: return d.balls.is_empty())
	check(not d.board["gates"][2]["active"], "the pour emptied the subtract")
	var uses: int = d.board["gates"][1]["uses"]
	var potential: int = d.potential
	_until(d, _settled.bind(d))
	check(d.threats.outcome()["mult"] == 6, "x2 and x3 make it x6")
	check(d.board["gates"][1]["uses"] == uses, "the add keeps its uses")
	check(d.potential == potential and d.collected == potential, "and no ball is added")
	d.free()
	# A live subtract eats it, and one ball's worth of its counter goes.
	d = _sieve([["mult", 240, 200, WIDE, 2], ["sub", 240, 400, WIDE, 99]], {"shard": true})
	_hang(d)
	_until(d, func() -> bool: return d.balls.is_empty())
	var left: int = d.board["gates"][1]["counter"]
	_until(d, _settled.bind(d))
	check(d.threats.outcome()["eaten"], "a live subtract eats it")
	check(d.board["gates"][1]["counter"] == left - 1, "as one ball")
	check(d.run.bonus_gold == 0 and d.run.bonus_shards == 0, "and it pays nothing")
	check(d.phase == "settled" and d.potential == d.collected, "the board still settles")
	d.free()
	# The cap, and a "?" that shows what it is.
	rows = []
	for i in 4:
		rows.append(["mult", 240, 200 + 120 * i, WIDE, 5])
	d = _sieve(rows, {"throw": 1})
	d.board["gates"][0]["hidden"] = true
	_until_treasure_lands(d)
	check(d.threats.outcome()["mult"] == ThreatsS.TREASURE_CAP, "its × gates stop at the cap")
	check(not d.board["gates"][0]["hidden"], "a ? opens for it")
	d.free()


func _until_treasure_lands(d) -> void:
	## Alone on the board: no pour, so nothing but it touches the gates.
	d.run.balls = 0
	d.begin_drop()
	_until(d, _settled.bind(d))


func _test_treasure_path() -> void:
	# A jump pad throws it back up, and the × counts again.
	var d = _sieve([["mult", 240, 420, WIDE, 2]], {"jumps": [[240, 500]]})
	d.aim_x = 240.0
	d.run.balls = 0
	d.begin_drop()
	_until(d, func() -> bool: return _treasure(d) != null)
	var ball = _treasure(d)
	# Straight down onto the pad, then straight up through the gate.
	_until(d, func() -> bool: return ball.used_jump != 0 or d.phase == "settled")
	check(ball.used_jump != 0 and ball.vel.y < 0.0, "a jump pad throws it up")
	_until(d, _settled.bind(d))
	check(d.threats.outcome()["mult"] == 4, "and the × counts again: x2 twice")
	d.free()
	# A portal carries it.
	d = _sieve([], {"portals": [[240, 300, 80, 500]]})
	d.aim_x = 240.0
	d.run.balls = 0
	d.begin_drop()
	_until(d, func() -> bool: return _treasure(d) != null)
	ball = _treasure(d)
	_until(d, func() -> bool: return ball.used_port != 0 or d.phase == "settled")
	check(ball.used_port != 0 and absf(ball.pos.x - 80.0) < 40.0, "a portal carries it")
	d.free()
	# Magnet Core pulls it like any ball.
	d = _sieve([["mult", 240, 300, 58, 2]])
	d.run.magnet_strength = 400.0
	ball = BoardGenS.make_ball(Vector2(200, 300), Vector2.ZERO, 0)
	ball.prize = 1
	d._apply_magnet(ball, DT)
	check(ball.vel.x > 0.0, "Magnet Core pulls it")
	d.free()
	# Split Peg leaves it whole.
	d = _sieve([])
	d.run.balls = 0
	d.begin_drop()
	_until(d, func() -> bool: return _treasure(d) != null)
	ball = _treasure(d)
	d.board["pegs"] = PackedVector2Array([ball.pos + Vector2(0, 8)])
	d.board["split"] = PackedInt32Array([0])
	d.board["split_flash"] = [0.0]
	d.started_bank = 100
	d._sensors(ball)
	check(d._pending.is_empty() and d.split_gain == 0, "Split Peg doesn't split it")
	d.free()


func _test_treasure_pay() -> void:
	# Gold always; one Shard more if it holds one, however much it is
	# multiplied.
	for shard: bool in [false, true]:
		var rows := [["mult", 240, 200, WIDE, 2], ["mult", 240, 400, WIDE, 3]]
		var d = _sieve(rows, {"shard": shard})
		d.run.bonus_gold = 10
		d.begin_drop()
		_until(d, _settled.bind(d))
		var pay: int = ThreatsS.TREASURE_GOLD * 6
		check(d.run.bonus_gold == 10 + pay, "x6 pays %d gold" % pay)
		check(d.run.treasure_gold == pay, "counted for the run log")
		check(d.run.bonus_shards == int(shard), "%d Shard, never multiplied" % int(shard))
		check(d.run.treasure_shards == int(shard), "counted too")
		var told: Dictionary = d.result()["treasure"]
		check(
			told == {"gold": pay, "mult": 6, "shard": shard, "eaten": false},
			"the result tells it %s" % str(told)
		)
		check(int(d.result()["final"]) == 12 * 6, "beside the pour's own pay")
		d.free()


func _test_treasure_limits() -> void:
	# Out of time while it falls: paid as it is.
	var d = _sieve([["mult", 240, 200, WIDE, 2]])
	_hang(d)
	_until(d, func() -> bool: return _treasure(d) != null and _treasure(d).prize == 2)
	d._timeout = DT * 0.5
	d.step(DT)
	check(d.phase == "settled" and d.balls.is_empty(), "the time limit ends the board")
	check(d.run.treasure_gold == ThreatsS.TREASURE_GOLD * 2, "and it is paid as it is")
	d.free()
	# Out of time before it falls: it still pays once.
	d = _sieve([])
	d.begin_drop()
	d._timeout = DT * 0.5
	d.step(DT)
	check(d.phase == "settled" and d.collected == 12, "a pour cut short counts as landed")
	check(d.run.treasure_gold == ThreatsS.TREASURE_GOLD, "its treasure ball too")
	_until(d, func() -> bool: return d._finished_emitted)
	check(d.run.treasure_gold == ThreatsS.TREASURE_GOLD, "once")
	d.free()
	# A full board holds it back.
	d = _sieve([])
	_hang(d)
	for i in Bank.MAX_SIM_BALLS:
		var filler = BoardGenS.make_ball(Vector2(240, 700), Vector2.ZERO, 0)
		d.balls.append(filler)
	d.threats._wait = 0.0
	d.threats.step(d, DT)
	check(d.threats.poised() and _treasure(d) == null, "a full board holds it back")
	_until(d, _settled.bind(d))
	check(d.phase == "settled" and d.threats.outcome()["gold"] > 0, "then it falls and pays")
	d.free()
	# One ball, and none at all (a caught Ball Thief opens the Sieve).
	d = _sieve([], {"throw": 1})
	d.begin_drop()
	var t := _until(d, _settled.bind(d))
	check(d.phase == "settled" and d.threats.outcome()["gold"] > 0, "a throw of one (%.1f s)" % t)
	d.free()
	d = _sieve([], {"throw": 0})
	d.begin_drop()
	d.step(DT)
	d.step(DT)
	check(_treasure(d) != null, "with nothing to pour, DROP drops it at once")
	_until(d, _settled.bind(d))
	check(d.phase == "settled" and d.threats.outcome()["gold"] > 0, "and the board settles")
	check(int(d.result()["start"]) == 0 and d.result()["mult"] == 0.0, "nothing thrown")
	d.free()


# ---------------------------------------------------------------- cursed gate


func _test_cursed_toll() -> void:
	## Hungry, then open.
	var d = _sieve([["sub", 240, 300, WIDE, 5]], {"treasure": false, "throw": 100})
	var gate: Dictionary = d.board["gates"][0]
	gate["toll"] = 5
	gate["cursed"] = 4
	d.threats.cursed = gate
	d.step(DT)
	d.step(DT)
	check(_met == ["cursed"], "a cursed gate is told once, on the first step %s" % str(_met))
	check(SieveThreatsS.hungry(gate), "hungry at first")
	d.begin_drop()
	_until(d, func() -> bool: return int(gate["counter"]) < 5)
	check(d.potential < 100 and d.collected == 0, "it eats balls like a subtract")
	_until(d, func() -> bool: return not SieveThreatsS.hungry(gate))
	check(gate["type"] == "mult" and int(gate["value"]) == 4, "the toll paid, it opens as x4")
	check(gate["active"] and d.potential >= 95, "and stays")
	_until(d, _settled.bind(d))
	check(d.collected == 95 * 4, "95 balls times 4 (%d)" % d.collected)
	check(d.potential == d.collected, "no ball lost track of")
	d.free()
	# A ball worth several pays several, and what is left passes the open
	# gate.
	d = _sieve([["sub", 240, 300, WIDE, 5]], {"treasure": false, "throw": 100})
	gate = d.board["gates"][0]
	gate["toll"] = 5
	gate["cursed"] = 4
	d.begin_drop()
	var ball = BoardGenS.make_ball(Vector2(240, 300), Vector2.ZERO, 8)
	d.hit_gate(ball, gate)
	check(ball.val == 3 and gate["type"] == "mult", "a ball of 8 pays the 5 and keeps 3")
	d.hit_gate(ball, gate)
	check(d._pending.size() == 3, "which the open gate multiplies")
	# The treasure ball: food for a hungry one, multiplied by an open one.
	var prize = BoardGenS.make_ball(Vector2(240, 300), Vector2.ZERO, 0)
	prize.prize = 1
	d.hit_gate(prize, gate)
	check(prize.prize == 4 and not prize.dead, "an open cursed gate multiplies treasure")
	gate["type"] = "sub"
	gate["counter"] = 3
	prize = BoardGenS.make_ball(Vector2(240, 300), Vector2.ZERO, 0)
	prize.prize = 1
	d.hit_gate(prize, gate)
	check(prize.dead, "a hungry one eats it")
	d.free()
	# The jackpot cap holds.
	var rows := [["sub", 240, 300, WIDE, 5], ["mult", 240, 450, WIDE, 5]]
	d = _sieve(rows, {"treasure": false, "throw": 100})
	d.board["gates"][0]["toll"] = 5
	d.board["gates"][0]["cursed"] = 5
	d.begin_drop()
	_until(d, _settled.bind(d))
	check(d.jackpot and d.collected == 100 * Bank.JACKPOT_MULT, "the jackpot cap holds")
	d.free()


func _opened(seed_i: int, ring: int, wave: int, hacker := false) -> Node2D:
	## A Sieve as the game opens it: a random board for its place in the run.
	var d = DropperS.new()
	d.external_stepping = true
	d.fixed_seed = seed_i
	d.run = RunS.build("ranger", {}, {})
	d.run.threat_ring = ring
	d.run.wave = wave
	d.run.gate_hacker = hacker
	d.run.treasure_due = seed_i % 4 == 0
	add_child(d)
	return d


func _test_cursed_rules() -> void:
	## Which boards have one: from its ring on, at its chance; ring 0 has no
	## treasure ball either.
	var seen := {}
	for ring: int in [0, 1, ThreatsS.RING_CURSED - 1, ThreatsS.RING_CURSED]:
		var cursed := 0
		var treasure := 0
		for i in 40:
			var d := _opened(900 + i, ring, 10)
			cursed += int(not d.threats.cursed.is_empty())
			treasure += int(d.threats.holding())
			check(not d.run.treasure_due, "ring %d: the thief's treasure ball is used up" % ring)
			d.free()
		seen[ring] = [cursed, treasure]
	check(seen[0] == [0, 0], "threat ring 0 has neither %s" % str(seen[0]))
	check(seen[1][0] == 0 and seen[ThreatsS.RING_CURSED - 1][0] == 0, "no cursed gate below 4")
	check(seen[ThreatsS.RING_CURSED][0] > 8, "ring 4 has some %s" % str(seen))
	check(seen[1][1] >= 10 and seen[1][1] < 40, "a thief's Sieve always has a treasure ball")
	check(seen[1][1] == seen[ThreatsS.RING_CURSED][1], "the same seeds have it whatever the ring")
	# A smaller toll and × in the first Sieve; Gate Hacker halves the toll.
	var waves: Array = RunS.build("ranger", {}, {}).dropper_waves()
	for place in 2:
		var terms: Vector2i = SieveThreatsS.terms_of(place)
		for hacker: bool in [false, true]:
			var toll := int(ceil(terms.x / 2.0)) if hacker else terms.x
			var found := 0
			for i in 12:
				var d := _opened(700 + i, ThreatsS.RING_CURSED, waves[place], hacker)
				var gate: Dictionary = d.threats.cursed
				if not gate.is_empty():
					found += 1
					var is_so: bool = (
						int(gate["counter"]) == toll and int(gate["cursed"]) == terms.y
					)
					check(is_so, "Sieve %d: eats %d, opens as x%d" % [place + 1, toll, terms.y])
				d.free()
			check(found > 0, "Sieve %d has cursed gates" % (place + 1))
	check(SieveThreatsS.terms_of(0).y == 3, "x3 in the first Sieve")


# ---------------------------------------------------------------- the bot


func _lanes(id: String, kinds: Array) -> Array:
	## Three lanes side by side: [kind, number] each. (`id` names the board
	## the bot learns.)
	var out: Array = []
	for i in 3:
		out.append([kinds[i][0], 95 + 145 * i, 400, 130.0, kinds[i][1]])
	return [out, {"id": id, "throw": 900}]


func _test_sieve_players() -> void:
	## How the bot values a hungry gate: by what is left of the pour.
	var at := _lanes("bot_a", [["mult", 2], ["add", 1], ["sub", 30]])
	var d = _sieve(at[0], at[1])
	var gate: Dictionary = d.board["gates"][2]
	gate["toll"] = 30
	gate["cursed"] = 5
	var bot = SieveBotS.new()
	bot.start(d, "skilled")
	var over := func(x: float) -> int: return int(round((x - 40.0) / SieveBotS.AIM_STEP))
	var sure: float = bot.lane_value(d.board, over.call(95.0), 150.0, true)
	var hungry: float = bot.lane_value(d.board, over.call(385.0), 150.0, true)
	var small: float = bot.lane_value(d.board, over.call(385.0), 35.0, true)
	check(is_equal_approx(sure, 2.0), "a ×2 lane is worth 2 (%.2f)" % sure)
	check(is_equal_approx(hungry, 4.0), "150 balls, 30 eaten, ×5: 4 (%.2f)" % hungry)
	check(small < 1.0, "a small pour only feeds it (%.2f)" % small)
	check(absf(bot.target - 385.0) < 70.0, "so a big pour goes there (%d)" % bot.target)
	gate["counter"] = 140
	bot._pick(d)
	check(absf(bot.target - 95.0) < 70.0, "but not into a toll of 140 (%d)" % bot.target)
	d.free()


func _test_chosen_spots() -> void:
	## The treasure ball: average and skilled aim again, careless doesn't.
	for who: String in ["careless", "average", "skilled"]:
		var at := _lanes("bot_b", [["mult", 3], ["sub", 500], ["mult", 2]])
		var d = _sieve(at[0], at[1])
		var bot = SieveBotS.new()
		bot.start(d, who)
		d.bot = bot
		d.begin_drop()
		_until(d, d.threats.poised)
		d.set_aim(240.0)
		bot.target = 240.0
		bot._err = 0.0
		_until(d, func() -> bool: return _treasure(d) != null)
		var x: float = _treasure(d).pos.x
		if who == "careless":
			check(absf(x - 240.0) < 6.0, "careless lets it fall (%d)" % x)
		else:
			check(x < 165.0, "%s steers it to the ×3 (%d)" % [who, x])
		d.free()


# ---------------------------------------------------------------- live


func _test_live_treasure() -> void:
	## A caught Ball Thief opens the Sieve even with nothing to throw.
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	run = game.run
	run.balls = 0
	run.banked = 0
	run.jar = 0
	run.treasure_due = true
	game._on_dropper_ready(run.wave)
	await settle()
	check(game.state == "dropper" and game.dropper != null, "a due treasure ball opens the Sieve")
	if game.dropper == null:
		return
	var d = game.dropper
	check(not run.treasure_due and d.threats.holding(), "it is on this board")
	d.external_stepping = true
	touch(0, Vector2(120, 400), true)
	touch(0, Vector2(120, 400), false)
	check(d.aim_x == 120.0, "aimed by a touch")
	tap("DROP TREASURE")
	await settle()
	check(d.phase == "dropping", "DROP works with nothing to pour")
	_until(d, func() -> bool: return game.state == "result")
	check(game.state == "result", "and the Sieve ends")
	await screen("result")
	var gold: int = run.treasure_gold
	check(gold > 0 or d.threats.outcome()["eaten"], "it paid, or a gate ate it")
	check(not _shown("thrown"), "nothing thrown is told")
	game._free_dropper()
	game.screens.hide_all()
	# With balls to pour: the real touches reach the board while it hangs.
	run.balls = 40
	run.banked = 0
	run.treasure_due = true
	game._on_dropper_ready(run.wave)
	await settle()
	d = game.dropper
	d.external_stepping = true
	tap("DROP")
	await settle()
	_until(d, d.threats.poised)
	touch(0, Vector2(200, 400), true)
	drag(0, Vector2(300, 420))
	touch(0, Vector2(300, 420), false)
	check(d.aim_x == 300.0 and d.threats.poised(), "a real drag steers it")
	touch(0, Vector2(180, 420), true)
	touch(0, Vector2(180, 420), false)
	d.step(DT)
	check(_treasure(d) != null and absf(_treasure(d).pos.x - 180.0) < 6.0, "a real tap drops it")
	_until(d, func() -> bool: return game.state == "result")
	await screen("result")
	check(_shown("thrown") and (_shown("TREASURE BALL") or _shown("A gate ate")), "all told")
	game._free_dropper()
	game.screens.hide_all()


func _shown(text: String) -> bool:
	## The result screen has a line that begins with `text`.
	for l in game.screens._boxes["result"].find_children("*", "Label", true, false):
		if l.text.begins_with(text):
			return true
	return false


func _test_treasure_screen() -> void:
	var pour := {"start": 100, "final": 1200, "mult": 12.0, "board": "t", "jackpot": true}
	pour["debt"] = 40
	pour["treasure"] = {"gold": 480, "mult": 12, "shard": true, "eaten": false}
	game.screens.show_result(pour)
	await screen("result")
	check(_shown("+480 gold  (x12)") and _shown("+1 Shard"), "gold, its × and the Shard")
	pour["treasure"] = {"gold": 0, "mult": 1, "shard": true, "eaten": true}
	game.screens.show_result(pour)
	await screen("result")
	check(_shown("A gate ate") and not _shown("+1 Shard"), "eaten: nothing paid")
	pour.erase("treasure")
	game.screens.show_result(pour)
	await screen("result")
	check(not _shown("TREASURE") and not _shown("A gate ate"), "no line without one")
	game.screens.hide_all()
