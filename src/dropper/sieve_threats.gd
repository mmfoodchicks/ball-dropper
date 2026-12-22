extends RefCounted
## The Sieve's two F4 threats (docs/THREATS_PLAN.md section 4): the treasure
## ball that may drop last, and the cursed gate. The dropper owns one of
## these and asks it wherever their rules differ from any other ball's or
## gate's. Both roll with generators of their own, so a seeded board without
## them pours exactly as it always did.

const BalanceS := preload("res://src/balance.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")
const SieveFx := preload("res://src/fx/sieve_fx.gd")
const ThreatsS := preload("res://src/threats.gd")

## The treasure ball from the board's opening on: none, waiting for the pour
## to end, hanging at the aim, falling, and how it ended.
enum Stage { NONE, DUE, POISED, FALLING, PAID, EATEN }

## It starts at most this far from the aim: it goes where it is sent.
const JITTER := 3.0
## Its first speed: the aiming preview's, so the dots show its real path.
const START_VEL := Vector2(0.0, 40.0)
## A finger that moves further than this is steering, not tapping.
const TAP_SLOP := 12.0
## The cursed gate in a run's first Sieve: a smaller toll and a smaller ×.
const FIRST_TOLL := 40
const FIRST_MULT := 3

var rng := RandomNumberGenerator.new()
var stage := Stage.NONE
## It holds a Shard as well as its gold.
var shard := false
## The ball while it falls; then what its × gates came to and the gold it
## paid.
var ball = null
var mult := 1
var gold := 0
## This board's cursed gate ({}: none).
var cursed := {}
## Seconds since the board opened, for the drawing.
var clock := 0.0
var _wait := 0.0
var _told := false
## The touch that may turn out to be a tap (-1: none), and where it began.
var _tap := -1
var _tap_at := Vector2.ZERO


func open(d) -> void:
	## Once, when the dropper `d` has its board: roll for both. A Ball Thief
	## caught since the last Sieve makes the treasure ball sure; threat ring 0
	## (paired bot runs) has none.
	var dice := RandomNumberGenerator.new()
	if d.fixed_seed != 0:
		rng.seed = hash("treasure %d" % d.fixed_seed)
		dice.seed = hash("cursed %d" % d.fixed_seed)
	else:
		rng.randomize()
		dice.randomize()
	var rolled: bool = rng.randf() < ThreatsS.TREASURE_CHANCE or d.run.treasure_due
	shard = rng.randf() < ThreatsS.TREASURE_SHARD
	d.run.treasure_due = false
	if rolled and d.run.threat_ring > 0:
		stage = Stage.DUE
	if d.run.threat_ring >= ThreatsS.RING_CURSED and dice.randf() < ThreatsS.CURSED_CHANCE:
		var terms := terms_of(int(d.board["sieve"]))
		cursed = curse(d.board, dice, terms.x, terms.y, d.run.gate_hacker)


func step(d, dt: float) -> void:
	clock += dt
	if not _told:
		# On the first step, not as the board is made: by now main.gd listens.
		_told = true
		if not cursed.is_empty():
			d.threat_met.emit("cursed")
	if d.phase != "dropping":
		return
	if stage == Stage.DUE and d.drops_left <= 0:
		stage = Stage.POISED
		# With no pour before it, DROP has just been tapped for this ball.
		_wait = ThreatsS.TREASURE_WAIT if d.drops_total > 0 else 0.0
		d._evt["cue"] = "mystery"
		d.threat_met.emit("treasure")
	elif stage == Stage.POISED:
		_wait -= dt
		# A full screen holds it back, like the pour.
		if _wait <= 0.0 and d.balls.size() < BalanceS.MAX_SIM_BALLS:
			_drop(d)


# ---------------------------------------------------------------- treasure ball


func poised() -> bool:
	## The pour is over and the treasure ball hangs at the aim.
	return stage == Stage.POISED


func holding() -> bool:
	## The board may not settle yet: the treasure ball is still to come.
	return stage == Stage.DUE or stage == Stage.POISED


func extra() -> int:
	## 1 while it is among the dropper's balls. No limit counts it, so the
	## pour falls the same as without it.
	return int(stage == Stage.FALLING)


func tint() -> Color:
	return SieveFx.SHARD if shard else SieveFx.GOLD


func touch(d, event: InputEvent) -> void:
	## While it hangs, a tap on the board drops it from there at once. A
	## finger that was already down, or one that drags, only steers.
	if not poised():
		_tap = -1
	elif event is InputEventScreenDrag:
		if event.index == _tap and event.position.distance_to(_tap_at) > TAP_SLOP:
			_tap = -1
	elif event is InputEventScreenTouch and event.pressed:
		if event.position.y > d.AIM_TOP:
			_tap = event.index
			_tap_at = event.position
	elif event is InputEventScreenTouch and event.index == _tap:
		_tap = -1
		_wait = 0.0


func _drop(d) -> void:
	## Alone, from the aim as it is now. Worth 0 balls, so no count sees it.
	var at := Vector2(d.aim_x + rng.randf_range(-JITTER, JITTER), BalanceS.DROP_Y)
	ball = BoardGenS.make_ball(at, START_VEL, 0)
	ball.prize = 1
	# Split Peg leaves it whole: it counts as split already.
	ball.split = true
	d.balls.append(ball)
	stage = Stage.FALLING


func hit(d, b, gate: Dictionary) -> void:
	## A gate it passes: a × multiplies it, an add does nothing, and a live
	## subtract eats it (a hungry cursed gate is one).
	d._reveal(gate)
	match str(gate["type"]):
		"mult":
			var bit := 1 << int(gate["id"])
			if b.used_mult & bit:
				return
			b.used_mult |= bit
			b.prize = ThreatsS.treasure_mult(b.prize * int(gate["value"]))
			gate["flash"] = 1.0
			d._evt["mult"] = maxi(int(d._evt.get("mult", 0)), int(gate["value"]))
			d.fx.floater(b.pos + Vector2(0, -18), "x%d" % b.prize, SieveFx.GOLD, 20)
			d.fx.burst(b.pos, tint(), 10, 130.0)
		"sub":
			d._subtract(b, gate)
			if b.dead:
				stage = Stage.EATEN
				ball = null
				d.fx.floater(b.pos + Vector2(0, -18), "TREASURE EATEN!", SieveFx.CURSE, 18)
				d.fx.burst(b.pos, tint(), 16, 150.0)


func land(d, b) -> void:
	## At the bottom.
	_pay(d.run, b.prize)
	var at := Vector2(clampf(b.pos.x, 90.0, 390.0), BalanceS.BOARD_EXIT_Y - 26.0)
	d.fx.floater(at, "+%d GOLD" % gold, SieveFx.GOLD, 24)
	if shard:
		d.fx.floater(at - Vector2(0, 28), "+1 SHARD", SieveFx.SHARD, 24)
	d.fx.burst(b.pos, tint(), 20, 190.0)
	d._evt["cue"] = "upgrade"


func cash_in(d) -> void:
	## Out of time: it counts as landed where it is, like every other ball.
	if stage in [Stage.DUE, Stage.POISED, Stage.FALLING]:
		_pay(d.run, ball.prize if ball != null else 1)


func _pay(run, times: int) -> void:
	## Gold always, and its one Shard if it holds one: the × gates never
	## multiply that. Kept on a loss; the run's gold multipliers come on top.
	stage = Stage.PAID
	ball = null
	mult = times
	gold = ThreatsS.TREASURE_GOLD * times
	run.bonus_gold += gold
	run.treasure_gold += gold
	if shard:
		run.bonus_shards += 1
		run.treasure_shards += 1


func draw(d, font: Font) -> void:
	## Over everything else on the board: one ball to follow.
	match stage:
		Stage.DUE:
			var note := Vector2(BalanceS.BOARD_LEFT + 8.0, BalanceS.BOARD_TOP + 34.0)
			SieveFx.promise(d, font, note, shard, clock)
		Stage.POISED:
			var at := Vector2(d.aim_x, BalanceS.DROP_Y)
			SieveFx.ready(d, font, at, shard, clock, _wait / ThreatsS.TREASURE_WAIT)
		Stage.FALLING:
			SieveFx.treasure(d, ball.pos, shard, clock)
			if ball.prize > 1:
				var over: Vector2 = ball.pos + Vector2(0, -24)
				SieveFx.tag(d, font, over, "x%d" % ball.prize, 15, SieveFx.GOLD)


func outcome() -> Dictionary:
	## For the result screen ({}: this board had none).
	if stage == Stage.NONE:
		return {}
	return {"gold": gold, "mult": mult, "shard": shard, "eaten": stage == Stage.EATEN}


# ---------------------------------------------------------------- cursed gate


static func terms_of(sieve: int) -> Vector2i:
	## Its toll and the × it opens as, by the Sieve's place in the run.
	if sieve <= 0:
		return Vector2i(FIRST_TOLL, FIRST_MULT)
	return Vector2i(ThreatsS.CURSED_TOLL, ThreatsS.CURSED_MULT)


static func fits(board: Dictionary) -> Array:
	## The gates that could be the cursed one: still subtracts beside the
	## first × from the top (one that holds still, not a "?"). So the choice
	## is the sure × or the hungry one, there is always a way round, and no ×
	## above makes the toll cheap. The Oath's gates stay.
	var tiers: Array = board["slot_tier"]
	var level := 99
	for gate: Dictionary in board["gates"]:
		if gate["type"] == "mult" and _in_sight(gate):
			level = mini(level, int(tiers[int(gate["slot"])]))
	var out: Array = []
	for gate: Dictionary in board["gates"]:
		if gate["type"] != "sub" or not _in_sight(gate) or gate.get("oath", false):
			continue
		if int(tiers[int(gate["slot"])]) == level:
			out.append(gate)
	return out


static func _in_sight(gate: Dictionary) -> bool:
	return not gate["hidden"] and not gate.has("amp")


static func curse(
	board: Dictionary, dice: RandomNumberGenerator, toll: int, times: int, hacker: bool
) -> Dictionary:
	## Turns one of those subtracts into the cursed gate and returns it ({}:
	## none fits). While it is hungry it is a subtract with a counter of its
	## own (`toll`), so every rule for subtracts holds for it; then it opens
	## as a × gate worth `times`.
	var pool := fits(board)
	if pool.is_empty():
		return {}
	var gate: Dictionary = pool[dice.randi_range(0, pool.size() - 1)]
	if hacker:
		toll = maxi(1, int(ceil(toll / 2.0)))
	gate["counter"] = toll
	gate["value"] = toll
	gate["toll"] = toll
	gate["cursed"] = mini(times, int(board["limit"]))
	return gate


static func hungry(gate: Dictionary) -> bool:
	return gate.has("cursed") and gate["type"] == "sub"


func open_gate(d, gate: Dictionary) -> void:
	## The toll is paid: from now on it is a × gate like any other.
	gate["type"] = "mult"
	gate["value"] = gate["cursed"]
	gate["opened"] = clock
	gate["flash"] = 1.0
	var at := Vector2(gate["x"], gate["y"])
	d.fx.floater(at + Vector2(0, -30), "x%d OPEN!" % int(gate["value"]), SieveFx.GOLD, 26)
	d.fx.burst(at, SieveFx.GOLD, 28, 230.0)
	d._evt["cue"] = "second_wind"
