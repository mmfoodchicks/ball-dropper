extends RefCounted
## The Sieve's autoplay player, with a person's limits (Fable, docs/
## SIEVE_PLAN.md section 7). What it knows:
##  - the gates it can see: values, adds' uses and subtracts' counters,
##    never what a hidden "?" holds;
##  - how the board shares its balls between lanes from each drop point: a
##    table learned once per board from gate-less balls, as a player learns
##    it from watching; not where this visit's balls will go.
## How it acts: it sees moving gates REACT seconds late, decides again every
## 0.2-0.25 s, drags the aim at most DRAG px/s, misses its mark by about
## AIM_ERR px. Once DROP is tapped everything pours (the owner), so the
## levers left are when to tap DROP and where to steer.
## Three players:
##  - careless: aims anywhere, never steers;
##  - average: picks the best drop point by working out the top lane and
##    the level under it, stays there, and follows a moving multiplier only
##    while it passes over that lane;
##  - skilled: works out the whole board again and again (so it moves on
##    when an add runs out), leads moving multipliers by the fall time, and
##    holds DROP for up to WAIT_MAX seconds until a moving multiplier is
##    coming over its spot (Fable's review).

const BalanceS := preload("res://src/balance.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")

const REACT := 0.3
const DRAG := 400.0
const AIM_ERR := 12.0
## Drop points the table covers: 40, 60, ... 440.
const AIM_STEP := 20.0
const AIM_COUNT := 21
## Gate-less balls per drop point when learning a board.
const LEARN_BALLS := 10
## A skilled player only changes its mind for a clearly better spot.
const SWITCH_GAIN := 1.08
## The skilled player taps DROP once a moving multiplier is likely to meet
## the pour (at least MEET_CHANCE of it), or after WAIT_MAX seconds.
const WAIT_MAX := 3.4
const MEET_CHANCE := 0.5

## Learned tables by board id and physics: {paths, share}.
static var _tables := {}

var policy := "average"
var rng := RandomNumberGenerator.new()
var target := 240.0
var _decide_t := 0.0
var _aim_t := 0.0
var _err := 0.0
var _paths: Array = []
var _share: Array = []
## Average: the drop point it chose and the top lane under it.
var _home := 240.0
var _lane_x := 240.0
var _lane_half := 40.0


static func policy_for(name: String) -> String:
	## Command-line names: random is careless, best is skilled.
	match name:
		"careless", "random":
			return "careless"
		"skilled", "best":
			return "skilled"
	return "average"


static func aim_x(i: int) -> float:
	return 40.0 + AIM_STEP * i


func start(d, name: String) -> void:
	## Called once the board is set up, before the drop.
	policy = policy_for(name)
	rng.seed = d.rng.randi()
	target = d.aim_x
	if policy == "careless":
		target = rng.randf_range(40.0, 440.0)
		return
	var learned := learn(d.board)
	_paths = learned["paths"]
	_share = learned["share"]
	_pick(d)
	_decide_t = rng.randf_range(0.2, 0.25)


static func learn(board: Dictionary) -> Dictionary:
	## Which lane gates the balls from each drop point pass, from gate-less
	## balls with the moving parts at random times. Moving gates are left
	## out: the player watches those instead. -1 marks a jump pad's throw.
	var key := "%s|%s" % [board["id"], str(board["phys"])]
	if _tables.has(key):
		return _tables[key]
	var probe := RandomNumberGenerator.new()
	probe.seed = hash(key)
	var motion: Array = board["slot_motion"]
	var paths: Array = []
	var share: Array = []
	for i in AIM_COUNT:
		var runs: Array = []
		var frac := {}
		for k in LEARN_BALLS:
			var run := BoardGenS.phantom_run(board, aim_x(i), probe, 8.0)
			var path := PackedInt32Array()
			var once := {}
			for s: int in run["passed"]:
				if s >= 0 and (motion[s] as Vector3).x > 0.0:
					continue
				path.append(s)
				if s >= 0 and not once.has(s):
					once[s] = true
					frac[s] = float(frac.get(s, 0.0)) + 1.0 / LEARN_BALLS
			runs.append(path)
		paths.append(runs)
		share.append(frac)
	var out := {"paths": paths, "share": share}
	_tables[key] = out
	return out


# ---------------------------------------------------------------- acting


func step(d, dt: float) -> void:
	## Steer the aim like a finger on the board, and tap DROP once.
	if d.phase == "aim":
		_aim_t += dt
		_move(d, dt)
		var ready := (_aim_t >= 0.4 and absf(d.aim_x - target) < 8.0) or _aim_t > 2.0
		if ready and policy == "skilled" and _aim_t < WAIT_MAX and not _mover_meets(d):
			# Wait for the mover, following it as it comes round.
			_decide_t -= dt
			if _decide_t <= 0.0:
				_decide_t = rng.randf_range(0.2, 0.25)
				_pick(d)
			return
		if ready:
			d.begin_drop()
		return
	if d.phase != "dropping":
		return
	_decide_t -= dt
	if _decide_t <= 0.0:
		_decide_t = rng.randf_range(0.2, 0.25)
		match policy:
			"average":
				_follow(d)
			"skilled":
				_pick(d)
	_move(d, dt)


func _move(d, dt: float) -> void:
	var goal := clampf(target + _err, 40.0, 440.0)
	d.set_aim(move_toward(d.aim_x, goal, DRAG * dt))


func _set_target(x: float) -> void:
	if absf(x - target) > 1.0:
		_err = rng.randfn(0.0, AIM_ERR)
	target = x


# ---------------------------------------------------------------- deciding


func _units(d) -> float:
	## Balls of the pour still to come, in dropped balls.
	if d.phase == "aim":
		return float(mini(d.run.sieve_throw(), BalanceS.DROP_MAX_VISIBLE))
	return float(d.drops_left)


func _pick(d) -> void:
	## Average decides once; skilled re-decides every time.
	var deep := policy == "skilled"
	var n := maxf(1.0, _units(d))
	var best := -1.0
	var best_i := 0
	var here := -1.0
	var here_i := clampi(int(round((target - 40.0) / AIM_STEP)), 0, AIM_COUNT - 1)
	for i in AIM_COUNT:
		var v := lane_value(d.board, i, n, deep)
		if deep:
			v *= _moving_factor(d, aim_x(i), true)
		if v > best:
			best = v
			best_i = i
		if i == here_i:
			here = v
	if deep and d.phase == "dropping" and best < here * SWITCH_GAIN:
		return
	_set_target(aim_x(best_i))
	if not deep:
		_home = aim_x(best_i)
		_find_lane(d.board)


func lane_value(board: Dictionary, i: int, n: float, deep: bool) -> float:
	## The balls one dropped ball at drop point i ends with, worked out from
	## the shown gates along the learned paths. Adds and subtracts are shared
	## by the n balls still to pour; shallow stops a level under the top lane.
	var by_slot := {}
	for gate: Dictionary in board["gates"]:
		by_slot[int(gate["slot"])] = gate
	var tiers: Array = board["slot_tier"]
	var share: Dictionary = _share[i]
	var total := 0.0
	var paths: Array = _paths[i]
	for path: PackedInt32Array in paths:
		var v := 1.0
		var seen := {}
		var used := {}
		var first := -1
		for s in path:
			if s < 0:
				seen = {}
				continue
			if seen.has(s):
				continue
			seen[s] = true
			if first < 0:
				first = int(tiers[s])
			if not deep and int(tiers[s]) > first + 1:
				continue
			var gate: Dictionary = by_slot.get(s, {})
			if gate.is_empty() or not gate["active"] or gate["hidden"]:
				continue
			var through := maxf(1.0, n * float(share.get(s, 0.0)))
			match str(gate["type"]):
				"mult":
					v *= float(gate["value"])
				"add":
					if not used.has(s):
						used[s] = true
						var hits := maxf(1.0, through * v)
						v += float(gate["value"]) * minf(float(gate["uses"]), hits) / through
				"sub":
					if not used.has(s):
						used[s] = true
						v = maxf(0.0, v - float(gate["counter"]) / through)
		total += v
	return total / maxf(1.0, paths.size())


func _find_lane(board: Dictionary) -> void:
	## The top lane under the average player's drop point.
	var top := 99
	for s in board["slots"].size():
		var t := int(board["slot_tier"][s])
		if t > 0:
			top = mini(top, t)
	var best_d := INF
	for s in board["slots"].size():
		if int(board["slot_tier"][s]) != top:
			continue
		var sx: float = board["slots"][s].x
		if absf(sx - _home) < best_d:
			best_d = absf(sx - _home)
			_lane_x = sx
			_lane_half = float(board["slot_w"][s]) * 0.5 + 7.0


func _follow(d) -> void:
	## Average: chase a moving multiplier where it is seen, only while it is
	## over the chosen lane; otherwise go back home.
	var goal := _home
	for gate: Dictionary in d.board["moving_gates"]:
		if gate["type"] != "mult" or not gate["active"] or gate["hidden"]:
			continue
		var seen := _seen(d.board, gate)
		if absf(seen.x - _lane_x) <= _lane_half:
			goal = seen.x
	_set_target(goal)


# ---------------------------------------------------------------- moving gates


func _seen(board: Dictionary, gate: Dictionary) -> Vector2:
	## Where a moving gate was REACT seconds ago, and its speed then.
	var sw := BoardGenS.sway(gate["amp"], gate["period"], gate["phase"], float(board["t"]) - REACT)
	return Vector2(float(gate["x0"]) + sw.x, sw.y)


func _fall_time(board: Dictionary, y: float) -> float:
	var g := float(board["phys"].get("g", BalanceS.GRAVITY))
	var h := maxf(0.0, y - BalanceS.DROP_Y)
	var v0 := 40.0
	return (-v0 + sqrt(v0 * v0 + 2.0 * g * h)) / g


func _predict(board: Dictionary, gate: Dictionary, lead: float) -> float:
	## The seen position run on at the seen speed for `lead` seconds, folded
	## back at the ends of its track: a person's guess, not the truth.
	var seen := _seen(board, gate)
	var lo := float(gate["x0"]) - float(gate["amp"])
	var hi := float(gate["x0"]) + float(gate["amp"])
	var x := seen.x + seen.y * (REACT + lead)
	for k in 4:
		if x > hi:
			x = 2.0 * hi - x
		elif x < lo:
			x = 2.0 * lo - x
	return clampf(x, lo, hi)


func _hit_chance(board: Dictionary, gate: Dictionary, x: float) -> float:
	## Share of a pour at x that crosses the gate where it is expected.
	var t := _fall_time(board, float(gate["y"]))
	var gx := _predict(board, gate, t)
	var spread := 26.0 + 60.0 * t * 0.6
	var half := float(gate["w"]) * 0.5
	var overlap := minf(x + spread, gx + half) - maxf(x - spread, gx - half)
	return clampf(overlap / (2.0 * spread), 0.0, 1.0)


func _mover_meets(d) -> bool:
	## True when no shown moving multiplier is worth waiting for, or one is
	## expected over the aim when the first balls reach it.
	var any := false
	for gate: Dictionary in d.board["moving_gates"]:
		if gate["type"] != "mult" or not gate["active"] or gate["hidden"]:
			continue
		if float(gate["value"]) <= 1.0:
			continue
		any = true
		if _hit_chance(d.board, gate, d.aim_x) >= MEET_CHANCE:
			return true
	return not any


func _moving_factor(d, x: float, lead: bool) -> float:
	var f := 1.0
	for gate: Dictionary in d.board["moving_gates"]:
		if not gate["active"] or gate["hidden"]:
			continue
		var p := _hit_chance(d.board, gate, x) if lead else 0.0
		match str(gate["type"]):
			"mult":
				f *= 1.0 + p * (float(gate["value"]) - 1.0)
			"sub":
				f *= 1.0 - p * 0.6
			"add":
				f *= 1.0 + p * 0.1
	return f
