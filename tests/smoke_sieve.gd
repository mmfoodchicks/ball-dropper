extends RefCounted
## The Sieve's checks for tests/smoke.gd (split out to keep files short):
## every board's layout and drain, the gate rolls on each, and the ball
## physics.

const BalanceS := preload("res://src/balance.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_test_boards()
	_test_physics()


# ---------------------------------------------------------------- boards


func _test_boards() -> void:
	var catalogue: Array = BoardGenS.catalogue()
	_report.call(catalogue.size() >= 1, "the Sieve has boards")
	var ids := {}
	for def: Dictionary in catalogue:
		_report.call(not ids.has(def["id"]), "board id %s is unique" % def["id"])
		ids[def["id"]] = true
		_board_layout(BoardGenS.build(def))

	# Gate rolls follow the owner's rules on every board and option set.
	var option_sets := [
		{},
		{"lucky": 2},
		{"hacker": true},
		{"mystery": true},
		{"lucky": 1, "hacker": true, "mystery": true},
	]
	for seed_i in 60:
		var opts: Dictionary = option_sets[seed_i % option_sets.size()].duplicate()
		opts["sieve"] = seed_i % 4
		opts["area"] = 1 + seed_i % 7
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + seed_i
		_board_gates(BoardGenS.setup(rng, opts), opts, seed_i)

	# The same seed gives the same board and gates.
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 42
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 42
	var a := BoardGenS.setup(rng_a, {})
	var b := BoardGenS.setup(rng_b, {})
	_report.call(
		a["id"] == b["id"] and JSON.stringify(a["gates"]) == JSON.stringify(b["gates"]),
		"Sieve setup is seed-deterministic"
	)

	# A run does not repeat a board while others are left.
	if catalogue.size() > 1:
		var seen := []
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var repeat := false
		for i in mini(4, catalogue.size()):
			var board := BoardGenS.setup(rng, {"avoid": seen})
			repeat = repeat or seen.has(board["base"])
			seen.append(board["base"])
		_report.call(not repeat, "a run's Sieves use different boards")

	# Subtract counters: 5 at the start, up to 35 (the owner's range).
	_report.call(BalanceS.sub_range(1, 0).x == 5, "first subtract starts at 5")
	_report.call(BalanceS.sub_range(9, 3).y <= 35, "subtracts top out at 35")
	_report.call(
		BalanceS.sub_range(2, 1).x > BalanceS.sub_range(1, 0).x,
		"subtracts grow with Sieves and rings"
	)


func _board_layout(board: Dictionary) -> void:
	## A board's fixed parts sit inside the walls, gate slots stay clear of
	## pegs, rails, pads and portals, and every aim drains.
	var tag := "board %s" % board["id"]
	var slots: Array = board["slots"]
	_report.call(slots.size() >= 6 and slots.size() <= 10, "%s: 6-10 gate slots" % tag)
	_report.call(
		board["jumps"].size() <= 4 and board["portals"].size() <= 2,
		"%s: few pads and portals" % tag
	)
	var left := BalanceS.BOARD_LEFT
	var right := BalanceS.BOARD_RIGHT
	for i in slots.size():
		var rect := BoardGenS.slot_rect(slots[i])
		_report.call(
			rect.position.x >= left and rect.end.x <= right,
			"%s: slot %d inside the walls" % [tag, i]
		)
		for j in range(i + 1, slots.size()):
			_report.call(
				not rect.intersects(BoardGenS.slot_rect(slots[j])),
				"%s: slots %d/%d overlap" % [tag, i, j]
			)
		var clear := rect.grow(BalanceS.BALL_RADIUS)
		var pegs: PackedVector2Array = board["pegs"]
		for k in pegs.size():
			_report.call(not clear.has_point(pegs[k]), "%s: peg %d in slot %d" % [tag, k, i])
		for seg: Dictionary in board["rails"]:
			for t in 9:
				var p: Vector2 = seg["a"].lerp(seg["b"], t / 8.0)
				_report.call(not clear.has_point(p), "%s: rail crosses slot %d" % [tag, i])
		for jump: Dictionary in board["jumps"]:
			_report.call(
				not clear.intersects(BoardGenS.jump_rect(jump)), "%s: pad on slot %d" % [tag, i]
			)
		for pair: Dictionary in board["portals"]:
			for c: Vector2 in [pair["a"], pair["b"]]:
				_report.call(
					not clear.grow(BoardGenS.PORTAL_R).has_point(c),
					"%s: portal on slot %d" % [tag, i]
				)
	for seg: Dictionary in board["rails"]:
		var d: Vector2 = seg["b"] - seg["a"]
		var slope := rad_to_deg(atan2(absf(d.y), absf(d.x)))
		_report.call(slope >= 19.5, "%s: rail at least 20 degrees from flat (%.1f)" % [tag, slope])
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	board["phys"] = {}
	for x: float in [40.0, 140.0, 240.0, 340.0, 440.0]:
		var probe := BoardGenS.phantom_run(board, x, rng)
		_report.call(
			probe["end"] == "exit", "%s: a ball aimed at %d drains (%s)" % [tag, x, probe["end"]]
		)


func _board_gates(board: Dictionary, opts: Dictionary, seed_i: int) -> void:
	var tag := "seed %d (%s)" % [seed_i, board["id"]]
	var gates: Array = board["gates"]
	var sieve := int(opts.get("sieve", 0))
	var span := BalanceS.sub_range(int(opts.get("area", 1)), sieve)
	var limit := BalanceS.gate_limit(sieve)
	_report.call(gates.size() == board["slots"].size(), "%s: a gate in every slot" % tag)
	var mult_n := 0
	var hidden_n := 0
	var ids := {}
	for gate: Dictionary in gates:
		ids[gate["id"]] = true
		_report.call(int(gate["id"]) < 30, "%s: gate ids fit the ball's bitmask" % tag)
		if gate["hidden"]:
			hidden_n += 1
		match str(gate["type"]):
			"mult":
				mult_n += 1
				var v := int(gate["value"])
				_report.call(
					v >= 2 and v <= limit, "%s: multiplier x2..x%d (got x%d)" % [tag, limit, v]
				)
			"add":
				var v := int(gate["value"])
				var uses := int(gate["uses"])
				_report.call(v >= 2 and v <= 5, "%s: add +2..+5" % tag)
				_report.call(
					uses >= BalanceS.ADD_USES_MIN and uses <= BalanceS.ADD_USES_MAX,
					"%s: add uses in range" % tag
				)
				_report.call(uses == int(gate["max_uses"]), "%s: add starts full" % tag)
			"sub":
				var c := int(gate["counter"])
				var low := span.x
				var high := span.y
				if bool(opts.get("hacker", false)):
					low = int(ceil(low / 2.0))
					high = int(ceil(high / 2.0))
				_report.call(
					c >= low and c <= high, "%s: subtract %d..%d (got %d)" % [tag, low, high, c]
				)
				_report.call(c <= BalanceS.SUB_MAX, "%s: subtract at most 35" % tag)
			_:
				_report.call(false, "%s: unknown gate type %s" % [tag, gate["type"]])
	_report.call(ids.size() == gates.size(), "%s: gate ids unique" % tag)
	_report.call(mult_n >= BalanceS.GATE_MULTS_MIN, "%s: at least 3 multipliers" % tag)
	_report.call(hidden_n <= 1, "%s: at most one ?" % tag)
	if bool(opts.get("mystery", false)):
		_report.call(hidden_n == 1, "%s: Mystery Magnet guarantees a ?" % tag)


# ---------------------------------------------------------------- physics


func _test_physics() -> void:
	# Free fall reaches the exit fast on an open board.
	var open_board := BoardGenS.build({"id": "open"})
	var ball := BoardGenS.make_ball(Vector2(240.0, BalanceS.DROP_Y), Vector2.ZERO, 1)
	var t := 0.0
	while t < 2.5 and ball.pos.y <= BalanceS.BOARD_EXIT_Y:
		t += 1.0 / 60.0
		for s in 3:
			BoardGenS.step_ball(ball, open_board, 1.0 / 180.0)
	_report.call(ball.pos.y > BalanceS.BOARD_EXIT_Y, "free-fall ball exits in <2.5s")

	# Walls contain a fast sideways ball.
	var wild := BoardGenS.make_ball(Vector2(240.0, 300.0), Vector2(800.0, -200.0), 1)
	var contained := true
	for i in 300:
		BoardGenS.step_ball(wild, open_board, 1.0 / 60.0)
		if wild.pos.x < BalanceS.BOARD_LEFT or wild.pos.x > BalanceS.BOARD_RIGHT:
			contained = false
			break
	_report.call(contained, "walls contain fast balls")

	# closest_point_on_segment basics.
	var a := Vector2(0, 0)
	var b := Vector2(10, 0)
	_report.call(
		BoardGenS.closest_point_on_segment(Vector2(5, 5), a, b) == Vector2(5, 0),
		"segment closest point (middle)"
	)
	_report.call(
		BoardGenS.closest_point_on_segment(Vector2(-4, 2), a, b) == Vector2(0, 0),
		"segment closest point (clamped)"
	)

	# A ball landing square on a peg tips off instead of balancing.
	var peg_board := BoardGenS.build({"id": "peg", "pegs": [[240, 400]]})
	var tip := BoardGenS.make_ball(Vector2(240.0, 300.0), Vector2.ZERO, 1)
	for i in 180:
		for s in 3:
			BoardGenS.step_ball(tip, peg_board, 1.0 / 180.0)
	_report.call(tip.pos.y > 420.0, "a ball never balances on a peg")

	# Pegs block: a ball cannot pass through one.
	var hits := 0
	for i in 60:
		var p := BoardGenS.make_ball(Vector2(234.0 + i * 0.2, 380.0), Vector2(0.0, 600.0), 1)
		for s in 6:
			BoardGenS.step_ball(p, peg_board, 1.0 / 180.0)
			if p.pos.distance_to(Vector2(240, 400)) < BalanceS.BALL_RADIUS + 3.9:
				hits += 1
	_report.call(hits == 0, "balls never sink into pegs")

	# A V-shaped trap cannot hold a ball forever (the anti-stuck net).
	var trap := BoardGenS.build(
		{"id": "trap", "rails": [[160, 500, 240, 560], [320, 500, 240, 560]]}
	)
	var trapped := BoardGenS.make_ball(Vector2(240.0, 400.0), Vector2.ZERO, 1)
	var escape_t := 0.0
	while escape_t < 15.0 and trapped.pos.y <= BalanceS.BOARD_EXIT_Y:
		escape_t += 1.0 / 60.0
		for s in 3:
			BoardGenS.step_ball(trapped, trap, 1.0 / 180.0)
		BoardGenS.anti_stuck(trapped, 1.0 / 60.0)
	_report.call(trapped.pos.y > BalanceS.BOARD_EXIT_Y, "V-trap ball escapes via anti-stuck")

	# Portals send a ball out below the other end, heading down.
	var pair := {"a": Vector2(100, 300), "b": Vector2(380, 500), "flash": 0.0}
	var out := BoardGenS.portal_exit(pair, 0, Vector2(50, 300))
	_report.call(
		out[0].y > 500.0 and absf(out[0].x - 380.0) < 1.0, "portal exits below its partner"
	)
	_report.call(out[1].y > 0.0, "portal exit heads down")
	_report.call(
		BoardGenS.jump_velocity(RandomNumberGenerator.new()).y < -500.0, "jump pads throw up"
	)

	# Copies keep every used mask (Fable): a copy cannot re-use a gate.
	var orig := BoardGenS.make_ball(Vector2.ZERO, Vector2.ZERO, 3)
	orig.used_mult = 5
	orig.used_add = 2
	orig.used_jump = 1
	var c = orig.copy()
	_report.call(
		c.used_mult == 5 and c.used_add == 2 and c.used_jump == 1 and c.val == 3,
		"ball copies inherit used gates"
	)
