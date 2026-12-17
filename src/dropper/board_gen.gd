class_name BoardGen
extends RefCounted
## The Sieve's boards and ball physics (docs/SIEVE_PLAN.md).
##
## A board is a fixed layout from src/dropper/boards.gd: pegs (and a few
## bumpers), rails, jump pads, teleport pairs and gate slots. Each visit
## picks a board and puts random gates in its slots: multipliers (never run
## out), adds and subtracts (run out), and sometimes a "?" (rolled once,
## hidden until a ball hits it). Physics uses a grid of cells so each ball
## only checks the pegs, rails and sensors near it.

const BalanceS := preload("res://src/balance.gd")
const BoardsS := preload("res://src/dropper/boards.gd")

const PEG_RADIUS := 4.0
const RAIL_HALF := 3.0
const GATE_W := 58.0
const GATE_H := 22.0
const JUMP_W := 54.0
const JUMP_H := 10.0
const PORTAL_R := 13.0
const CELL := 32.0
const GRID_COLS := 16
const JUMP_SPEED_MIN := 560.0
const JUMP_SPEED_MAX := 740.0

## Sensor kinds in a cell's sensor list.
const S_GATE := 0
const S_JUMP := 1
const S_PORTAL := 2


class Ball:
	extends RefCounted
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	## Real balls this one stands for.
	var val := 1
	## Bit per gate id: multipliers (used_mult) and adds or subtracts
	## (used_add) this ball has passed. A jump pad clears the multiplier
	## bits. Copies inherit all of them.
	var used_mult := 0
	var used_add := 0
	var used_jump := 0
	var used_port := 0
	var stuck_t := 0.0
	var stuck_at := Vector2.ZERO
	var nudges := 0
	## After repeated nudges a ball falls through pegs and rails.
	var ghost := false
	var dead := false

	func copy() -> Ball:
		var b := Ball.new()
		b.pos = pos
		b.vel = vel
		b.val = val
		b.used_mult = used_mult
		b.used_add = used_add
		b.used_jump = used_jump
		b.used_port = used_port
		return b


# ---------------------------------------------------------------- boards


static func catalogue() -> Array:
	return BoardsS.BOARDS


static func base_id(def: Dictionary) -> String:
	## Mirrored boards count as the same board (Fable).
	var mirror := str(def.get("mirror", ""))
	return mirror if mirror != "" else str(def["id"])


static func pick(rng: RandomNumberGenerator, avoid: Array) -> Dictionary:
	## A random board whose base is not in `avoid` (boards this run).
	var pool: Array = []
	for def: Dictionary in catalogue():
		if not avoid.has(base_id(def)):
			pool.append(def)
	if pool.is_empty():
		pool = catalogue()
	return pool[rng.randi_range(0, pool.size() - 1)]


static func build(def: Dictionary) -> Dictionary:
	## The board's fixed parts in runtime form, with its grid. No gates yet.
	var pegs := PackedVector2Array()
	var radii := PackedFloat32Array()
	for p: Array in def.get("pegs", []):
		pegs.append(Vector2(float(p[0]), float(p[1])))
		radii.append(float(p[2]) if p.size() > 2 else PEG_RADIUS)
	var rails: Array = []
	for r: Array in def.get("rails", []):
		rails.append(
			{"a": Vector2(float(r[0]), float(r[1])), "b": Vector2(float(r[2]), float(r[3]))}
		)
	var jumps: Array = []
	for j: Array in def.get("jumps", []):
		jumps.append({"x": float(j[0]), "y": float(j[1]), "flash": 0.0})
	var portals: Array = []
	for t: Array in def.get("portals", []):
		(
			portals
			. append(
				{
					"a": Vector2(float(t[0]), float(t[1])),
					"b": Vector2(float(t[2]), float(t[3])),
					"flash": 0.0,
				}
			)
		)
	var slots: Array = []
	for s: Array in def.get("slots", []):
		slots.append(Vector2(float(s[0]), float(s[1])))
	var board := {
		"id": str(def.get("id", "")),
		"base": base_id(def),
		"family": str(def.get("family", "")),
		"pegs": pegs,
		"radii": radii,
		"rails": rails,
		"jumps": jumps,
		"portals": portals,
		"slots": slots,
		"gates": [],
		"limit": 5,
		"phys": {},
	}
	index(board)
	return board


static func setup(rng: RandomNumberGenerator, opts: Dictionary) -> Dictionary:
	## Pick a board and put this visit's random gates in its slots.
	## opts: avoid (Array of board bases), sieve (index in the run), area,
	## lucky (Lucky Gates count), hacker (Gate Hacker), mystery (a "?" is
	## guaranteed), board (a board id to force, for tests and tools).
	var def := {}
	var forced := str(opts.get("board", ""))
	if forced != "":
		for d: Dictionary in catalogue():
			if str(d["id"]) == forced:
				def = d
	if def.is_empty():
		def = pick(rng, opts.get("avoid", []))
	var board := build(def)
	place_gates(rng, board, opts)
	return board


static func place_gates(rng: RandomNumberGenerator, board: Dictionary, opts: Dictionary) -> void:
	var sieve := int(opts.get("sieve", 0))
	var area := int(opts.get("area", 1))
	var lucky := int(opts.get("lucky", 0))
	var limit := BalanceS.gate_limit(sieve)
	board["limit"] = limit
	var slots: Array = board["slots"].duplicate()
	_shuffle(rng, slots)
	var n := slots.size()
	var kinds: Array = []
	var mystery := bool(opts.get("mystery", false)) or rng.randf() < BalanceS.MYSTERY_CHANCE
	if mystery and n > BalanceS.GATE_MULTS_MIN + 2:
		kinds.append("myst")
	var adds := rng.randi_range(BalanceS.GATE_ADDS.x, BalanceS.GATE_ADDS.y)
	var subs := rng.randi_range(BalanceS.GATE_SUBS.x, BalanceS.GATE_SUBS.y)
	for i in adds:
		if n - kinds.size() > BalanceS.GATE_MULTS_MIN:
			kinds.append("add")
	for i in subs:
		if n - kinds.size() > BalanceS.GATE_MULTS_MIN:
			kinds.append("sub")
	while kinds.size() < n:
		kinds.append("mult")
	var gates: Array = []
	for i in n:
		var kind: String = kinds[i]
		var hidden := kind == "myst"
		if hidden:
			kind = str(BalanceS.pick_weighted(rng, BalanceS.MYSTERY_WEIGHTS))
		var gate := make_gate(i, kind, slots[i])
		gate["hidden"] = hidden
		match kind:
			"mult":
				gate["value"] = roll_mult(rng, limit, lucky)
			"add":
				gate["value"] = int(BalanceS.pick_weighted(rng, BalanceS.ADD_WEIGHTS))
				gate["uses"] = rng.randi_range(BalanceS.ADD_USES_MIN, BalanceS.ADD_USES_MAX)
				gate["max_uses"] = gate["uses"]
			"sub":
				var span := BalanceS.sub_range(area, sieve)
				var counter := rng.randi_range(span.x, span.y)
				if bool(opts.get("hacker", false)):
					counter = maxi(1, int(ceil(counter / 2.0)))
				gate["counter"] = counter
				gate["value"] = counter
		gates.append(gate)
	board["gates"] = gates
	index(board)


static func roll_mult(rng: RandomNumberGenerator, limit: int, lucky: int) -> int:
	## Lucky Gates rerolls the value and keeps the best.
	var v := int(BalanceS.pick_weighted(rng, BalanceS.MULT_WEIGHTS))
	for i in lucky:
		v = maxi(v, int(BalanceS.pick_weighted(rng, BalanceS.MULT_WEIGHTS)))
	return mini(v, limit)


static func make_gate(id: int, kind: String, pos: Vector2) -> Dictionary:
	return {
		"id": id,
		"type": kind,
		"x": pos.x,
		"y": pos.y,
		"w": GATE_W,
		"h": GATE_H,
		"value": 0,
		"uses": 0,
		"max_uses": 0,
		"counter": 0,
		"active": true,
		"hidden": false,
		"flash": 0.0,
		"fade": 1.0,
	}


static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# ---------------------------------------------------------------- the grid


static func cell_key(p: Vector2) -> int:
	var cx := clampi(int((p.x - BalanceS.BOARD_LEFT) / CELL), 0, GRID_COLS - 1)
	var cy := maxi(0, int((p.y - BalanceS.BOARD_TOP + 64.0) / CELL))
	return cy * GRID_COLS + cx


static func _cells_in(rect: Rect2) -> Array:
	var out: Array = []
	var a := cell_key(rect.position)
	var b := cell_key(rect.end)
	var ax := a % GRID_COLS
	var ay := a / GRID_COLS
	var bx := b % GRID_COLS
	var by := b / GRID_COLS
	for cy in range(ay, by + 1):
		for cx in range(ax, bx + 1):
			out.append(cy * GRID_COLS + cx)
	return out


static func _cell(cells: Dictionary, key: int) -> Dictionary:
	if not cells.has(key):
		cells[key] = {"pegs": PackedInt32Array(), "rails": [], "sensors": []}
	return cells[key]


static func index(board: Dictionary) -> void:
	## Put every peg, rail and sensor in the cells a ball touching it could
	## be in, so a ball only checks its own cell.
	var cells := {}
	var r := BalanceS.BALL_RADIUS + 2.0
	var pegs: PackedVector2Array = board["pegs"]
	var radii: PackedFloat32Array = board["radii"]
	for i in pegs.size():
		var g := radii[i] + r
		for key: int in _cells_in(Rect2(pegs[i] - Vector2(g, g), Vector2(g, g) * 2.0)):
			_cell(cells, key)["pegs"].append(i)
	for seg: Dictionary in board["rails"]:
		var box := Rect2(seg["a"], Vector2.ZERO).expand(seg["b"]).grow(RAIL_HALF + r)
		for key: int in _cells_in(box):
			_cell(cells, key)["rails"].append(seg)
	for gate: Dictionary in board["gates"]:
		for key: int in _cells_in(gate_rect(gate).grow(r)):
			_cell(cells, key)["sensors"].append([S_GATE, gate])
	for j in board["jumps"].size():
		for key: int in _cells_in(jump_rect(board["jumps"][j]).grow(r)):
			_cell(cells, key)["sensors"].append([S_JUMP, j])
	for i in board["portals"].size():
		var pair: Dictionary = board["portals"][i]
		for side in 2:
			var c: Vector2 = pair["a"] if side == 0 else pair["b"]
			var g := PORTAL_R + r
			for key: int in _cells_in(Rect2(c - Vector2(g, g), Vector2(g, g) * 2.0)):
				_cell(cells, key)["sensors"].append([S_PORTAL, i, side])
	board["cells"] = cells


static func gate_rect(gate: Dictionary) -> Rect2:
	return Rect2(gate["x"] - gate["w"] * 0.5, gate["y"] - gate["h"] * 0.5, gate["w"], gate["h"])


static func jump_rect(jump: Dictionary) -> Rect2:
	return Rect2(jump["x"] - JUMP_W * 0.5, jump["y"] - JUMP_H * 0.5, JUMP_W, JUMP_H)


static func slot_rect(slot: Vector2) -> Rect2:
	return Rect2(slot.x - GATE_W * 0.5, slot.y - GATE_H * 0.5, GATE_W, GATE_H)


# ---------------------------------------------------------------- physics


static func make_ball(pos: Vector2, vel: Vector2, value: int) -> Ball:
	var b := Ball.new()
	b.pos = pos
	b.vel = vel
	b.val = value
	b.stuck_at = pos
	return b


static func step_ball(ball: Ball, board: Dictionary, dt: float) -> void:
	## Integrates one ball for dt (call with substeps): gravity, walls, pegs
	## and rails. Sensors (gates, pads, portals) are handled by the caller.
	## Upgrades may change the physics through board["phys"].
	var phys: Dictionary = board["phys"]
	var gravity := float(phys.get("g", BalanceS.GRAVITY))
	var bounce := float(phys.get("bounce", 1.0))
	var vel := ball.vel
	vel.y += gravity * dt
	vel = vel.limit_length(BalanceS.MAX_BALL_SPEED)
	var pos := ball.pos + vel * dt
	var r := BalanceS.BALL_RADIUS

	if pos.x - r < BalanceS.BOARD_LEFT:
		pos.x = BalanceS.BOARD_LEFT + r
		vel.x = absf(vel.x) * clampf(BalanceS.WALL_RESTITUTION * bounce, 0.2, 0.92)
	elif pos.x + r > BalanceS.BOARD_RIGHT:
		pos.x = BalanceS.BOARD_RIGHT - r
		vel.x = -absf(vel.x) * clampf(BalanceS.WALL_RESTITUTION * bounce, 0.2, 0.92)
	# Soft ceiling so thrown balls stay on screen.
	if pos.y - r < BalanceS.BOARD_TOP - 26.0:
		pos.y = BalanceS.BOARD_TOP - 26.0 + r
		vel.y = absf(vel.y) * 0.3

	if not ball.ghost:
		var cell = board["cells"].get(cell_key(pos))
		if cell != null:
			var pegs: PackedVector2Array = board["pegs"]
			var radii: PackedFloat32Array = board["radii"]
			for i: int in cell["pegs"]:
				var d := pos - pegs[i]
				var min_d := r + radii[i]
				var d2 := d.length_squared()
				if d2 >= min_d * min_d:
					continue
				var dist := sqrt(d2)
				var n := d / dist if dist > 0.001 else Vector2.UP
				pos = pegs[i] + n * min_d
				var vn := vel.dot(n)
				if vn < 0.0:
					var rest := (
						BalanceS.BUMPER_RESTITUTION
						if radii[i] > PEG_RADIUS + 1.0
						else BalanceS.PEG_RESTITUTION
					)
					vel -= n * vn * (1.0 + clampf(rest * bounce, 0.1, 0.92))
					# A ball landing square on a peg's top tips off one side,
					# chosen by where it is, so pegs never balance a ball.
					if n.y < -0.9 and absf(vel.x) < 30.0:
						vel.x += 40.0 if int(pos.x * 7.0 + pos.y * 3.0) % 2 == 0 else -40.0
			for seg: Dictionary in cell["rails"]:
				var cp := closest_point_on_segment(pos, seg["a"], seg["b"])
				var d := pos - cp
				var min_d := r + RAIL_HALF
				if d.length_squared() >= min_d * min_d:
					continue
				var dist := d.length()
				var n := d / dist if dist > 0.001 else Vector2.UP
				pos = cp + n * min_d
				var vn := vel.dot(n)
				if vn < 0.0:
					var rest := clampf(BalanceS.LINE_RESTITUTION * bounce, 0.1, 0.92)
					vel -= n * vn * (1.0 + rest)
					vel *= 0.99

	ball.pos = pos
	ball.vel = vel


static func closest_point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return a
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return a + ab * t


static func anti_stuck(ball: Ball, dt: float) -> bool:
	## Safety net: a ball that stays within 20 pixels for a second gets a
	## nudge; after three it falls through pegs and rails. Returns true
	## when it nudged. Valid boards never need it (tools/make_boards.gd).
	if ball.pos.distance_squared_to(ball.stuck_at) > 400.0:
		ball.stuck_at = ball.pos
		ball.stuck_t = 0.0
		return false
	ball.stuck_t += dt
	if ball.stuck_t < 1.0:
		return false
	ball.stuck_t = 0.0
	ball.nudges += 1
	var side := 1.0 if int(ball.pos.x) % 2 == 0 else -1.0
	ball.vel += Vector2(side * 90.0, -160.0)
	if ball.nudges > 3:
		ball.ghost = true
	return true


static func jump_velocity(rng: RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randf_range(-160.0, 160.0), -rng.randf_range(JUMP_SPEED_MIN, JUMP_SPEED_MAX))


static func portal_exit(pair: Dictionary, side: int, vel: Vector2) -> Array:
	## Where a ball entering `side` of the pair comes out, and its velocity:
	## just below the other portal, heading down.
	var out: Vector2 = pair["b"] if side == 0 else pair["a"]
	var speed := maxf(140.0, absf(vel.y) * 0.6)
	return [out + Vector2(0.0, PORTAL_R + BalanceS.BALL_RADIUS + 2.0), Vector2(vel.x * 0.3, speed)]


# ---------------------------------------------------------------- phantoms


static func phantom_run(
	board: Dictionary, x: float, rng: RandomNumberGenerator, limit_s := 12.0
) -> Dictionary:
	## One ball with no gate effects, but jump pads and portals on, as a
	## validation and aiming probe. Returns the gate slots it passed (in
	## order, by slot index), pads and portals used, and how it ended:
	## "exit", "timeout" or "stuck" (held within 20 px for 2 s).
	var ball := make_ball(
		Vector2(x + rng.randf_range(-6.0, 6.0), BalanceS.DROP_Y),
		Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(20.0, 60.0)),
		1
	)
	var slots: Array = board["slots"]
	var passed: Array = []
	## Slots passed since the last jump pad (a throw resets them).
	var seen := {}
	var pads := 0
	var ports := 0
	var t := 0.0
	var dt := 1.0 / 60.0
	var hold_t := 0.0
	var hold_at := ball.pos
	var end := "timeout"
	while t < limit_s:
		t += dt
		for s in 3:
			step_ball(ball, board, dt / 3.0)
		if ball.pos.y > BalanceS.BOARD_EXIT_Y:
			end = "exit"
			break
		if ball.pos.distance_squared_to(hold_at) > 400.0:
			hold_at = ball.pos
			hold_t = 0.0
		else:
			hold_t += dt
			if hold_t > 2.0:
				end = "stuck"
				break
		for i in slots.size():
			if not seen.has(i) and slot_rect(slots[i]).grow(4.0).has_point(ball.pos):
				seen[i] = true
				passed.append(i)
		for j in board["jumps"].size():
			if ball.used_jump & (1 << j):
				continue
			if jump_rect(board["jumps"][j]).grow(2.0).has_point(ball.pos):
				ball.used_jump |= 1 << j
				pads += 1
				ball.vel = jump_velocity(rng)
				# A thrown ball may pass every slot again.
				seen = {}
				passed.append(-1)
		for k in board["portals"].size():
			if ball.used_port & (1 << k):
				continue
			var pair: Dictionary = board["portals"][k]
			for side in 2:
				var c: Vector2 = pair["a"] if side == 0 else pair["b"]
				if ball.pos.distance_squared_to(c) < PORTAL_R * PORTAL_R:
					ball.used_port |= 1 << k
					ports += 1
					var out := portal_exit(pair, side, ball.vel)
					ball.pos = out[0]
					ball.vel = out[1]
					break
	return {"passed": passed, "pads": pads, "ports": ports, "end": end, "t": t}


static func aim_score(board: Dictionary, x: float, rng: RandomNumberGenerator, balls := 8) -> float:
	## Expected multiplier of a ball aimed at x, from phantom runs against
	## this visit's gates: the bot's aim (and a hint for tuning).
	var by_slot := {}
	for gate: Dictionary in board["gates"]:
		by_slot[Vector2(gate["x"], gate["y"])] = gate
	var slots: Array = board["slots"]
	var total := 0.0
	for i in balls:
		var run := phantom_run(board, x, rng, 8.0)
		var value := 1.0
		var seen := {}
		for idx: int in run["passed"]:
			if idx < 0:
				seen = {}
				continue
			if seen.has(idx):
				continue
			seen[idx] = true
			var gate: Dictionary = by_slot.get(slots[idx], {})
			if gate.is_empty() or not gate["active"]:
				continue
			match str(gate["type"]):
				"mult":
					value *= float(gate["value"])
				"add":
					value += 0.5
				"sub":
					value *= 0.4
		total += value
	return total / balls
