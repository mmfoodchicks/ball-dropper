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
const TuneS := preload("res://src/item_tuning.gd")
## The boards, written by tools/make_boards.gd (do not edit by hand).
const BOARDS_PATH := "res://src/dropper/boards.json"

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

static var _catalogue: Array = []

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
	## Split Peg: this ball has split (its twin is born split too).
	var split := false
	## The treasure ball (sieve_threats.gd): what its × gates have made of
	## it so far. 0 on every other ball.
	var prize := 0

	func copy() -> Ball:
		var b := Ball.new()
		b.pos = pos
		b.vel = vel
		b.val = val
		b.used_mult = used_mult
		b.used_add = used_add
		b.used_jump = used_jump
		b.used_port = used_port
		b.split = split
		return b


# ---------------------------------------------------------------- boards


static func catalogue() -> Array:
	## Every board, loaded once. Format: {"boards": [{id, family, mirror,
	## pegs [x, y(, r)], rails [ax, ay, bx, by], jumps [x, y], portals
	## [ax, ay, bx, by], slots [x, y]}]} in board space (x 16-464).
	if _catalogue.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(BOARDS_PATH))
		if data is Dictionary:
			_catalogue = data.get("boards", [])
		if _catalogue.is_empty():
			push_error("no Sieve boards in %s" % BOARDS_PATH)
			_catalogue = [{"id": "empty", "slots": [[90, 400], [240, 400], [390, 400]]}]
	return _catalogue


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
	var widths: Array = []
	var motion: Array = []
	for s: Array in def.get("slots", []):
		# [x, y], [x, y, width] (a lane's gate spans the lane), or a moving
		# slot [x, y, width, amp, period, phase] sliding side to side.
		slots.append(Vector2(float(s[0]), float(s[1])))
		widths.append(float(s[2]) if s.size() > 2 else GATE_W)
		if s.size() >= 6:
			motion.append(Vector3(float(s[3]), float(s[4]), float(s[5])))
		else:
			motion.append(Vector3.ZERO)
	var movers: Array = []
	for m: Dictionary in def.get("movers", []):
		movers.append(_parse_mover(m))
	var tiers: Array = def.get("tiers", [])
	if tiers.size() != slots.size():
		tiers = _derive_tiers(slots, motion)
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
		"slot_w": widths,
		"slot_motion": motion,
		"slot_tier": tiers,
		"movers": movers,
		"gates": [],
		"moving_gates": [],
		"limit": 5,
		"sieve": 1,
		"phys": {},
		"t": 0.0,
	}
	index(board)
	pose(board)
	return board


static func _derive_tiers(slots: Array, motion: Array) -> Array:
	## Level of each slot when the board data has none: 0 for moving slots,
	## then 1, 2, ... down the board, a new level wherever the slots' heights
	## jump by more than 45 px.
	var order: Array = range(slots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return slots[a].y < slots[b].y)
	var tiers: Array = []
	tiers.resize(slots.size())
	var tier := 0
	var last_y := -INF
	for i: int in order:
		if (motion[i] as Vector3).x > 0.0:
			tiers[i] = 0
			continue
		var y: float = slots[i].y
		if y - last_y > 45.0:
			tier += 1
		last_y = y
		tiers[i] = tier
	return tiers


static func _parse_mover(m: Dictionary) -> Dictionary:
	## Movers: "slide" (bar a-b moving side to side by amp), "spin" (bar of
	## half-length len turning about c at speed rad/s) and "bumper" (circle
	## c, r moving side to side by amp). Each moves on a fixed cycle.
	var out := {
		"kind": str(m.get("kind", "slide")),
		"amp": float(m.get("amp", 0.0)),
		"period": maxf(0.5, float(m.get("period", 3.0))),
		"phase": float(m.get("phase", 0.0)),
		"speed": float(m.get("speed", 0.0)),
		"len": float(m.get("len", 0.0)),
		"r": float(m.get("r", 0.0)),
	}
	for key in ["a", "b", "c"]:
		if m.has(key):
			out[key] = Vector2(float(m[key][0]), float(m[key][1]))
	return out


static func sway(amp: float, period: float, phase: float, t: float) -> Vector2:
	## Offset and speed of a side-to-side motion at time t: (x, vx).
	var w := TAU / period
	return Vector2(amp * sin(w * t + phase), amp * w * cos(w * t + phase))


static func pose(board: Dictionary) -> void:
	## Puts the movers and moving gates where they are at board["t"]. The
	## movers' current shapes go in board["mover_now"] for step_ball.
	var t := float(board["t"])
	var now: Array = []
	var reach := BalanceS.BALL_RADIUS + RAIL_HALF + 2.0
	for m: Dictionary in board["movers"]:
		var p := {"kind": m["kind"]}
		match str(m["kind"]):
			"spin":
				var ang: float = m["phase"] + m["speed"] * t
				var d := Vector2(cos(ang), sin(ang)) * float(m["len"])
				p["a"] = m["c"] - d
				p["b"] = m["c"] + d
				p["c"] = m["c"]
				p["w"] = m["speed"]
				p["v"] = Vector2.ZERO
			"bumper":
				var sw := sway(m["amp"], m["period"], m["phase"], t)
				p["c"] = m["c"] + Vector2(sw.x, 0.0)
				p["r"] = m["r"]
				p["v"] = Vector2(sw.y, 0.0)
			_:
				var sw := sway(m["amp"], m["period"], m["phase"], t)
				p["a"] = m["a"] + Vector2(sw.x, 0.0)
				p["b"] = m["b"] + Vector2(sw.x, 0.0)
				p["v"] = Vector2(sw.y, 0.0)
		if p.has("a"):
			p["box"] = Rect2(p["a"], Vector2.ZERO).expand(p["b"]).grow(reach)
		else:
			p["box"] = Rect2(p["c"], Vector2.ZERO).grow(float(p["r"]) + reach)
		now.append(p)
	board["mover_now"] = now
	for gate: Dictionary in board["moving_gates"]:
		gate["x"] = gate["x0"] + sway(gate["amp"], gate["period"], gate["phase"], t).x


static func advance(board: Dictionary, dt: float) -> void:
	board["t"] = float(board["t"]) + dt
	pose(board)


static func slot_pos(board: Dictionary, i: int, t: float) -> Vector2:
	## Where slot i is at time t (moving slots slide).
	var base: Vector2 = board["slots"][i]
	var m: Vector3 = board["slot_motion"][i]
	if m.x <= 0.0:
		return base
	return base + Vector2(sway(m.x, m.y, m.z, t).x, 0.0)


static func setup(rng: RandomNumberGenerator, opts: Dictionary) -> Dictionary:
	## Pick a board and put this visit's random gates in its slots.
	## opts: avoid (Array of board bases), sieve (index in the run), area,
	## lucky (Lucky Gates count), hacker (Gate Hacker), mystery (a "?" is
	## guaranteed), oath (Gatekeeper's Oath: that many ×2 gates, or −30
	## gates below 0), board (a board id to force, for tests and tools).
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
	board["sieve"] = sieve
	# Each level of lanes gets one multiplier and then a subtract and an add
	# in turn; a moving gate is a multiplier or a subtract (revision 4b).
	var by_tier := {}
	for si in board["slots"].size():
		var t := int(board["slot_tier"][si])
		if not by_tier.has(t):
			by_tier[t] = []
		by_tier[t].append(si)
	var tier_keys: Array = by_tier.keys()
	tier_keys.sort()
	# Moving gates first: a multiplier to chase or a subtract to dodge.
	var moving_kind := {}
	var moving_mult := false
	for si: int in by_tier.get(0, []):
		var k := "mult" if rng.randf() < BalanceS.MOVING_MULT_CHANCE else "sub"
		moving_kind[si] = k
		moving_mult = moving_mult or k == "mult"
	# A level of one lane (a final gate every ball passes) gets none: it is
	# an add or a "?". A moving multiplier takes one level's away.
	var mult_levels: Array = tier_keys.filter(
		func(t: int) -> bool: return t > 0 and by_tier[t].size() >= 2
	)
	_shuffle(rng, mult_levels)
	mult_levels = mult_levels.slice(0, BalanceS.MULT_LEVELS_MAX - (1 if moving_mult else 0))
	var plan: Array = []
	for t: int in tier_keys:
		var group: Array = by_tier[t]
		_shuffle(rng, group)
		var mults := BalanceS.LEVEL_MULTS if mult_levels.has(t) else 0
		var two_lane_drop := rng.randf() >= BalanceS.TWO_LANE_MULT_CHANCE
		if group.size() <= 2 and two_lane_drop and not moving_mult:
			mults = 0
		for j in group.size():
			var kind := "add"
			if t == 0:
				kind = moving_kind[group[j]]
			elif group.size() == 1:
				# Every ball passes it, so never a plain subtract (Fable).
				kind = "add" if rng.randf() < 0.5 else "myst"
			elif j < mults:
				kind = "mult"
			elif (j - mults) % 2 == 0:
				kind = "sub"
			plan.append([group[j], kind])
	# At most GATE_MAX gates (Fable): adds go first, then subtracts; those
	# lanes stay empty, the safe way through.
	for drop_kind in ["add", "sub"]:
		var spare: Array = []
		for i in plan.size():
			if plan[i][1] == drop_kind and int(board["slot_tier"][plan[i][0]]) > 0:
				spare.append(i)
		_shuffle(rng, spare)
		var cut: Array = spare.slice(0, maxi(0, plan.size() - BalanceS.GATE_MAX))
		cut.sort()
		cut.reverse()
		for i: int in cut:
			plan.remove_at(i)
	# The "?" replaces one lane's subtract or add.
	var mystery := bool(opts.get("mystery", false)) or rng.randf() < BalanceS.MYSTERY_CHANCE
	if mystery and not plan.any(func(e: Array) -> bool: return e[1] == "myst"):
		var spots: Array = []
		for i in plan.size():
			if plan[i][1] != "mult" and int(board["slot_tier"][plan[i][0]]) > 0:
				spots.append(i)
		if not spots.is_empty():
			plan[spots[rng.randi_range(0, spots.size() - 1)]][1] = "myst"
	_place_oath(rng, board, plan, int(opts.get("oath", 0)))
	var n := plan.size()
	var order: Array = []
	var kinds: Array = []
	for entry: Array in plan:
		order.append(entry[0])
		kinds.append(entry[1])
	var gates: Array = []
	for i in n:
		var kind: String = kinds[i]
		var hidden := kind == "myst"
		if hidden:
			kind = str(BalanceS.pick_weighted(rng, BalanceS.MYSTERY_WEIGHTS))
		var oath := kind.begins_with("oath")
		if oath:
			kind = "mult" if kind == "oath_x2" else "sub"
		var si: int = order[i]
		var gate := make_gate(i, kind, board["slots"][si], board["slot_w"][si])
		gate["slot"] = si
		var motion: Vector3 = board["slot_motion"][si]
		if motion.x > 0.0:
			gate["x0"] = gate["x"]
			gate["amp"] = motion.x
			gate["period"] = motion.y
			gate["phase"] = motion.z
		gate["hidden"] = hidden
		gate["oath"] = oath
		match kind:
			"mult":
				gate["value"] = 2 if oath else roll_mult(rng, limit, lucky)
			"add":
				gate["value"] = int(BalanceS.pick_weighted(rng, BalanceS.ADD_WEIGHTS))
				gate["uses"] = rng.randi_range(BalanceS.ADD_USES_MIN, BalanceS.ADD_USES_MAX)
				gate["max_uses"] = gate["uses"]
			"sub":
				var span := BalanceS.sub_range(area, sieve)
				if motion.x > 0.0:
					span = BalanceS.moving_sub_range(area, sieve)
				var counter := TuneS.OATH_MINUS if oath else rng.randi_range(span.x, span.y)
				if bool(opts.get("hacker", false)):
					counter = maxi(1, int(ceil(counter / 2.0)))
				gate["counter"] = counter
				gate["value"] = counter
		gates.append(gate)
	if bool(opts.get("tight", false)):
		_tighten(gates)
	board["gates"] = gates
	var sliding: Array = []
	for gate: Dictionary in gates:
		if gate.has("amp"):
			sliding.append(gate)
	board["moving_gates"] = sliding
	index(board)
	pose(board)


static func _place_oath(
	rng: RandomNumberGenerator, board: Dictionary, plan: Array, oath: int
) -> void:
	## Gatekeeper's Oath (docs/ITEM_WEB.md section 6). Its gates go only on
	## levels of two or more lanes that hold still: on a one-lane level every
	## ball would pass them. A ×2 takes an empty lane, then an add's, then
	## a subtract's, on a level with no multiplier if it can, one a level.
	## A −30 takes an add's lane, then a subtract's, never an empty one (the
	## safe way through). Multipliers and "?" are never replaced.
	if oath == 0:
		return
	var lanes := {}
	for si in board["slots"].size():
		var t := int(board["slot_tier"][si])
		lanes[t] = int(lanes.get(t, 0)) + 1
	var good := oath > 0
	var kind_new := "oath_x2" if good else "oath_minus"
	for n in absi(oath):
		var at := {}
		var level_kinds := {}
		for i in plan.size():
			at[int(plan[i][0])] = i
			var t := int(board["slot_tier"][int(plan[i][0])])
			if not level_kinds.has(t):
				level_kinds[t] = []
			level_kinds[t].append(str(plan[i][1]))
		var best := -1
		var best_score := INF
		for si in board["slots"].size():
			var t := int(board["slot_tier"][si])
			if t <= 0 or int(lanes[t]) < 2 or (board["slot_motion"][si] as Vector3).x > 0.0:
				continue
			var kind := str(plan[at[si]][1]) if at.has(si) else "none"
			var order: Array = ["none", "add", "sub"] if good else ["add", "sub"]
			var score := float(order.find(kind))
			if score < 0.0:
				continue
			var here: Array = level_kinds.get(t, [])
			if good and here.has("mult"):
				score += 3.0
			if here.has(kind_new):
				score += 6.0
			score += rng.randf() * 0.5
			if score < best_score:
				best_score = score
				best = si
		if best < 0:
			return
		if at.has(best):
			plan[at[best]][1] = kind_new
		else:
			plan.append([best, kind_new])


static func _tighten(gates: Array) -> void:
	## Tight Gate: the best × gate on show (moving and Oath gates count, a
	## "?" doesn't; a tie goes to the highest) is half as wide and worth
	## half as much again, rounded up.
	var best = null
	for gate: Dictionary in gates:
		if gate["type"] != "mult" or gate["hidden"]:
			continue
		if best == null or int(gate["value"]) > int(best["value"]):
			best = gate
		elif int(gate["value"]) == int(best["value"]) and float(gate["y"]) < float(best["y"]):
			best = gate
	if best == null:
		return
	best["w"] = float(best["w"]) * TuneS.TIGHT_WIDTH
	best["value"] = int(ceil(int(best["value"]) * TuneS.TIGHT_MULT))
	best["tight"] = true


static func add_split_pegs(board: Dictionary) -> PackedInt32Array:
	## Split Peg: green pegs added in the open band under the moving gate's
	## track and above the first roofs, evenly across (five, so a pour
	## anywhere passes one), each slid to the nearest spot clear of rails,
	## lanes, movers, pads, portals and pegs (the boards are built of rails
	## and have almost no pegs of their own). Fixed for each board (no
	## dice, so payouts compare like with like); the grid is rebuilt. A
	## crowded board may get fewer.
	var left := BalanceS.BOARD_LEFT
	var w := BalanceS.BOARD_RIGHT - left
	var out := PackedInt32Array()
	for k in TuneS.SPLIT_PEGS:
		var at := _split_spot(board, left + w * (k + 1) / float(TuneS.SPLIT_PEGS + 1))
		if at.x < 0.0:
			continue
		var pegs: PackedVector2Array = board["pegs"]
		var radii: PackedFloat32Array = board["radii"]
		pegs.append(at)
		radii.append(PEG_RADIUS)
		board["pegs"] = pegs
		board["radii"] = radii
		out.append(pegs.size() - 1)
	if not out.is_empty():
		index(board)
	return out


static func _split_spot(board: Dictionary, x0: float) -> Vector2:
	## The first clear spot near (x0, SPLIT_Y), trying a little higher and
	## lower, then farther to each side. (-1, -1) if there is none.
	for dx: float in [0, -6, 6, -12, 12, -18, 18, -24, 24]:
		for y: float in [240.0, 230.0, 250.0, 220.0, 260.0]:
			var p := Vector2(x0 + dx, y)
			if _split_clear(board, p):
				return p
	return Vector2(-1, -1)


static func _split_clear(board: Dictionary, p: Vector2) -> bool:
	## Room for a ball to pass a peg at p on every side.
	var gap := PEG_RADIUS + BalanceS.BALL_RADIUS * 2.0 + 2.0
	if p.x < BalanceS.BOARD_LEFT + gap or p.x > BalanceS.BOARD_RIGHT - gap:
		return false
	for seg: Dictionary in board["rails"]:
		var q := Geometry2D.get_closest_point_to_segment(p, seg["a"], seg["b"])
		if p.distance_to(q) < gap + RAIL_HALF:
			return false
	for i in board["slots"].size():
		var sw: float = float(board["slot_w"][i]) + 2.0 * (board["slot_motion"][i] as Vector3).x
		if slot_rect(board["slots"][i], sw).grow(gap).has_point(p):
			return false
	for j: Dictionary in board["jumps"]:
		if jump_rect(j).grow(gap).has_point(p):
			return false
	for t: Dictionary in board["portals"]:
		for c: Vector2 in [t["a"], t["b"]]:
			if p.distance_to(c) < PORTAL_R + gap:
				return false
	for m: Dictionary in board["movers"]:
		if _near_mover(m, p, gap):
			return false
	var pegs: PackedVector2Array = board["pegs"]
	for i in pegs.size():
		if p.distance_to(pegs[i]) < board["radii"][i] + gap + 30.0:
			return false
	return true


static func _near_mover(m: Dictionary, p: Vector2, gap: float) -> bool:
	## Whether p is within gap of anywhere a mover sweeps.
	var amp: float = m["amp"]
	match str(m["kind"]):
		"spin":
			return p.distance_to(m["c"]) < float(m["len"]) + gap + RAIL_HALF
		"bumper":
			var c: Vector2 = m["c"]
			var q := Geometry2D.get_closest_point_to_segment(
				p, c - Vector2(amp, 0), c + Vector2(amp, 0)
			)
			return p.distance_to(q) < float(m["r"]) + gap
	var a: Vector2 = m.get("a", Vector2.ZERO)
	var b: Vector2 = m.get("b", Vector2.ZERO)
	var box := Rect2(a, Vector2.ZERO).expand(b).grow_individual(amp, 0, amp, 0)
	return box.grow(gap + RAIL_HALF).has_point(p)


static func roll_mult(rng: RandomNumberGenerator, limit: int, lucky: int) -> int:
	## Lucky Gates rerolls the value and keeps the best.
	var v := int(BalanceS.pick_weighted(rng, BalanceS.MULT_WEIGHTS))
	for i in lucky:
		v = maxi(v, int(BalanceS.pick_weighted(rng, BalanceS.MULT_WEIGHTS)))
	return mini(v, limit)


static func make_gate(id: int, kind: String, pos: Vector2, width := GATE_W) -> Dictionary:
	return {
		"id": id,
		"type": kind,
		"x": pos.x,
		"y": pos.y,
		"w": width,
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
		if gate.has("amp"):
			continue  # moving gates are checked on their own
		for key: int in _cells_in(gate_rect(gate).grow(r)):
			_cell(cells, key)["sensors"].append([S_GATE, gate])
	for j in board["jumps"].size():
		for key: int in _cells_in(jump_sense(board["jumps"][j]).grow(r)):
			_cell(cells, key)["sensors"].append([S_JUMP, j])
	# Teleports are one-way (Fable): only the entry, "a", takes balls in; a
	# ball passing the exit, "b", just falls on.
	for i in board["portals"].size():
		var c: Vector2 = board["portals"][i]["a"]
		var g := PORTAL_R + r
		for key: int in _cells_in(Rect2(c - Vector2(g, g), Vector2(g, g) * 2.0)):
			_cell(cells, key)["sensors"].append([S_PORTAL, i, 0])
	board["cells"] = cells


static func gate_rect(gate: Dictionary) -> Rect2:
	return Rect2(gate["x"] - gate["w"] * 0.5, gate["y"] - gate["h"] * 0.5, gate["w"], gate["h"])


static func jump_rect(jump: Dictionary) -> Rect2:
	return Rect2(jump["x"] - JUMP_W * 0.5, jump["y"] - JUMP_H * 0.5, JUMP_W, JUMP_H)


static func jump_sense(jump: Dictionary) -> Rect2:
	## Where a pad catches a ball: taller than the pad, so a ball at full
	## speed (15 px a frame) cannot skip it (Fable).
	return jump_rect(jump).grow_individual(2.0, 8.0, 2.0, 8.0)


static func slot_rect(slot: Vector2, width := GATE_W) -> Rect2:
	return Rect2(slot.x - width * 0.5, slot.y - GATE_H * 0.5, width, GATE_H)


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
					# Like a peg, a rail's end (a lane wall's top) never
					# balances a ball.
					var at_end: bool = cp == seg["a"] or cp == seg["b"]
					if at_end and n.y < -0.9 and absf(vel.x) < 30.0:
						vel.x += 40.0 if int(pos.x * 7.0 + pos.y * 3.0) % 2 == 0 else -40.0

		# Moving parts: bounce off them relative to their own motion.
		for m: Dictionary in board.get("mover_now", []):
			if not (m["box"] as Rect2).has_point(pos):
				continue
			var contact: Vector2
			var min_d: float
			if m.has("a"):
				contact = closest_point_on_segment(pos, m["a"], m["b"])
				min_d = r + RAIL_HALF
			else:
				contact = m["c"]
				min_d = r + float(m["r"])
			var d := pos - contact
			if d.length_squared() >= min_d * min_d:
				continue
			var dist := d.length()
			var n := d / dist if dist > 0.001 else Vector2.UP
			pos = contact + n * min_d
			var surface: Vector2 = m["v"]
			if m.has("w"):
				var arm: Vector2 = contact - m["c"]
				surface = Vector2(-arm.y, arm.x) * float(m["w"])
			var rel := vel - surface
			var vn := rel.dot(n)
			if vn < 0.0:
				var rest := (
					BalanceS.BUMPER_RESTITUTION
					if m["kind"] == "bumper"
					else BalanceS.LINE_RESTITUTION
				)
				rel -= n * vn * (1.0 + clampf(rest * bounce, 0.1, 0.92))
				vel = rel + surface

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
	## order, by slot index; -1 marks a jump pad's throw), the pads and
	## portals used (counts and bitmasks), and how it ended: "exit",
	## "timeout" or "stuck" (held within 20 px for 2 s). board["phys"] may
	## hold "magnet": a pull toward slots within 80 px (Magnet Gates).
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
	var magnet := float(board["phys"].get("magnet", 0.0))
	# Moving parts run on the probe's own clock, from a random phase; the
	# board's clock is put back afterwards.
	var saved_t := float(board["t"])
	var t0 := rng.randf_range(0.0, 30.0)
	var has_motion: bool = not board["movers"].is_empty()
	for m: Vector3 in board["slot_motion"]:
		has_motion = has_motion or m.x > 0.0
	while t < limit_s:
		if magnet > 0.0:
			_pull_to_slots(ball, slots, magnet, dt)
		for s in 3:
			if has_motion:
				# Movers advance every substep (Fable).
				board["t"] = t0 + t + dt * (s + 1) / 3.0
				pose(board)
			step_ball(ball, board, dt / 3.0)
		t += dt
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
			if seen.has(i):
				continue
			var sp: Vector2 = slots[i] if not has_motion else slot_pos(board, i, t0 + t)
			if slot_rect(sp, board["slot_w"][i]).grow(4.0).has_point(ball.pos):
				seen[i] = true
				passed.append(i)
		for j in board["jumps"].size():
			if ball.used_jump & (1 << j):
				continue
			if jump_sense(board["jumps"][j]).has_point(ball.pos):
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
			if ball.pos.distance_squared_to(pair["a"]) < PORTAL_R * PORTAL_R:
				ball.used_port |= 1 << k
				ports += 1
				var out := portal_exit(pair, 0, ball.vel)
				ball.pos = out[0]
				ball.vel = out[1]
	if has_motion:
		board["t"] = saved_t
		pose(board)
	return {
		"passed": passed,
		"pads": pads,
		"ports": ports,
		"pad_mask": ball.used_jump,
		"port_mask": ball.used_port,
		"end": end,
		"t": t,
	}


static func _pull_to_slots(ball: Ball, slots: Array, strength: float, dt: float) -> void:
	## Magnet Gates in a probe: a pull toward the nearest slot within 80 px.
	var best_d := 80.0
	var pull := Vector2.ZERO
	for slot: Vector2 in slots:
		var d := ball.pos.distance_to(slot)
		if d < best_d and d > 4.0:
			best_d = d
			pull = (slot - ball.pos).normalized() * strength
	ball.vel += pull * dt


static func preview(board: Dictionary, x: float, max_y: float) -> PackedVector2Array:
	## The path of one ball dropped at x with the board as it is now (movers
	## held still), until it passes max_y or 2.5 s: the aiming guide.
	var ball := make_ball(Vector2(x, BalanceS.DROP_Y), Vector2(0.0, 40.0), 1)
	var pts := PackedVector2Array()
	for frame in 150:
		for s in 3:
			step_ball(ball, board, 1.0 / 180.0)
		if frame % 3 == 0:
			pts.append(ball.pos)
		if ball.pos.y > max_y:
			break
	return pts
