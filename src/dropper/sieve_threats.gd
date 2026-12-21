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

var rng := RandomNumberGenerator.new()
var stage := Stage.NONE
## A Shard instead of gold.
var shard := false
## The ball while it falls; then what its × gates came to and what it paid.
var ball = null
var mult := 1
var paid := 0
## This board's cursed gate ({}: none).
var cursed := {}
## Seconds since the board opened, for the drawing.
var clock := 0.0
var _wait := 0.0
var _told := false


func open(d) -> void:
	## Once, when the dropper `d` has its board: roll for both. A Ball Thief
	## caught since the last Sieve makes the treasure ball sure.
	var dice := RandomNumberGenerator.new()
	if d.fixed_seed != 0:
		rng.seed = hash("treasure %d" % d.fixed_seed)
		dice.seed = hash("cursed %d" % d.fixed_seed)
	else:
		rng.randomize()
		dice.randomize()
	var rolled := rng.randf() < ThreatsS.TREASURE_CHANCE
	shard = rng.randf() < ThreatsS.TREASURE_SHARD
	if rolled or d.run.treasure_due:
		d.run.treasure_due = false
		stage = Stage.DUE
	if d.run.threat_ring >= ThreatsS.RING_CURSED and dice.randf() < ThreatsS.CURSED_CHANCE:
		cursed = curse(d.board, dice, d.run.gate_hacker)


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
		_wait = ThreatsS.TREASURE_WAIT
		d.fx.floater(Vector2(240, 190), "LAST BALL: AIM IT!", tint(), 22)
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


func tint() -> Color:
	return SieveFx.SHARD if shard else SieveFx.GOLD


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
			b.prize = ThreatsS.treasure_mult(b.prize * int(gate["value"]), shard)
			gate["flash"] = 1.0
			d._evt["mult"] = maxi(int(d._evt.get("mult", 0)), int(gate["value"]))
			d.fx.floater(b.pos + Vector2(0, -18), "x%d" % b.prize, tint(), 20)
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
	d.fx.floater(at, "+" + SieveFx.prize_text(shard, paid), tint(), 24)
	d.fx.burst(b.pos, tint(), 20, 190.0)
	d._evt["cue"] = "upgrade"


func cash_in(d) -> void:
	## Out of time: it counts as landed where it is, like every other ball.
	if stage in [Stage.DUE, Stage.POISED, Stage.FALLING]:
		_pay(d.run, ball.prize if ball != null else 1)


func _pay(run, times: int) -> void:
	## Kept on a loss, like any gold; the run's gold multipliers come on top.
	stage = Stage.PAID
	ball = null
	mult = times
	if shard:
		paid = times
		run.bonus_shards += paid
		run.treasure_shards += paid
	else:
		paid = ThreatsS.TREASURE_GOLD * times
		run.bonus_gold += paid
		run.treasure_gold += paid


func draw(d, font: Font) -> void:
	## Over everything else on the board: one ball to follow.
	var note := Vector2(BalanceS.BOARD_LEFT + 8.0, BalanceS.BOARD_TOP + 34.0)
	match stage:
		Stage.DUE:
			SieveFx.promise(d, font, note, shard, clock)
		Stage.POISED:
			var at := Vector2(d.aim_x, BalanceS.DROP_Y)
			SieveFx.ready(d, at, shard, clock, _wait / ThreatsS.TREASURE_WAIT)
		Stage.FALLING:
			SieveFx.treasure(d, ball.pos, shard, clock)
			if ball.prize > 1:
				var over: Vector2 = ball.pos + Vector2(0, -24)
				SieveFx.tag(d, font, over, "x%d" % ball.prize, 15, tint())


func outcome() -> Dictionary:
	## For the result screen ({}: this board had none).
	if stage == Stage.NONE:
		return {}
	return {"shard": shard, "mult": mult, "paid": paid, "eaten": stage == Stage.EATEN}


# ---------------------------------------------------------------- cursed gate


static func curse(board: Dictionary, dice: RandomNumberGenerator, hacker: bool) -> Dictionary:
	## Turns one of the board's still subtracts into the cursed gate and
	## returns it ({} if none fits). Only on a level where two lanes or more
	## hold still, so there is a way round it. A "?" keeps its secret and the
	## Oath's gates stay.
	##
	## While it is hungry it is a subtract with a counter of its own ("toll"),
	## so every rule for subtracts holds for it; "cursed" is the × it opens as.
	var lanes := {}
	for si in board["slots"].size():
		if (board["slot_motion"][si] as Vector3).x <= 0.0:
			var level := int(board["slot_tier"][si])
			lanes[level] = int(lanes.get(level, 0)) + 1
	var fits: Array = []
	for gate: Dictionary in board["gates"]:
		if gate["type"] != "sub" or gate["hidden"] or gate.has("amp"):
			continue
		if gate.get("oath", false):
			continue
		if int(lanes.get(int(board["slot_tier"][int(gate["slot"])]), 0)) >= 2:
			fits.append(gate)
	if fits.is_empty():
		return {}
	var pick: Dictionary = fits[dice.randi_range(0, fits.size() - 1)]
	var toll := ThreatsS.CURSED_TOLL
	if hacker:
		toll = maxi(1, int(ceil(toll / 2.0)))
	pick["counter"] = toll
	pick["value"] = toll
	pick["toll"] = toll
	pick["cursed"] = mini(ThreatsS.CURSED_MULT, int(board["limit"]))
	return pick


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
