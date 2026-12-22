extends Node
## The Sieve's payouts on every board with the bot's aim (docs/SIEVE_PLAN.md):
##
##     godot --headless --fixed-fps 60 --path . tests/payouts.tscn \
##         -- [--runs=N] [--throw=N] [--sieve=N] [--area=N] [--boards=A-B]
##            [--aim=careless|average|skilled] [--lucky=N] [--hacker]
##            [--oath=N] [--split] [--tight]
##            [--threats=N] [--treasure] [--pair[=TOLLxMULT,...]]
##
## Prints one line per board and a summary: the median, 1 in 10, 1 in 50 and
## 1 in 100 payouts and the highest, how often a Sieve loses balls or pays
## nothing, the jackpot rate and the most balls on screen. Fails if a Sieve
## does not settle, pays past the jackpot cap or loses track of a ball; flags
## (BOARD_OUTLIER) a board whose median is outside x1.5-x4.5 (Fable). --aim
## picks the player (src/dropper/sieve_bot.gd); the default is the average
## one. --oath puts Gatekeeper's Oath gates on each board (2: two ×2 gates,
## -2: two −30 gates; docs/ITEM_WEB.md section 6). --split and --tight own
## Split Peg and Tight Gate (D4b-ii). Also reports the physics time per
## frame: the worst, and the mean above 400 balls.
##
## F4 (docs/THREATS_PLAN.md section 4): --threats=N sets the ring the Sieve's
## threats follow (default 1: treasure balls at their chance; 4 on: cursed
## gates too; 0: neither), and --treasure puts a treasure ball on every
## board. What they paid is its own line. --pair pours every visit whose
## board has room for a cursed gate twice, without it and with it, on the
## same gates and seed, and compares the two: once with the game's own
## numbers, or once for each TOLLxMULT given (--pair=30x5,50x4).
const Run := preload("res://src/run_state.gd")
const BoardGen := preload("res://src/dropper/board_gen.gd")
const Dropper := preload("res://src/dropper/dropper.gd")
const SieveBot := preload("res://src/dropper/sieve_bot.gd")
const SieveThreats := preload("res://src/dropper/sieve_threats.gd")
const Threats := preload("res://src/threats.gd")
const Bank := preload("res://src/balance.gd")

var failed := false
var args := {}
var throw := 120
var sieve := 1
var most_on_screen := 0
var slowest := 0.0
## Physics time per frame on this machine: the worst frame, and the mean
## over frames with more than 400 balls on screen (Fable: frame budget).
var worst_ms := 0.0
var busy_ms := 0.0
var busy_frames := 0


func _ready() -> void:
	Meta.save_path = "user://payouts_test.json"
	Meta.set_muted(true)
	for raw: String in OS.get_cmdline_user_args():
		var parts := raw.trim_prefix("--").split("=")
		args[parts[0]] = parts[1] if parts.size() > 1 else "1"
	throw = int(args.get("throw", "120"))
	sieve = int(args.get("sieve", "1"))
	var last := BoardGen.catalogue().size() - 1
	var first := 0
	if args.has("boards"):
		var span: PackedStringArray = str(args["boards"]).split("-")
		first = int(span[0])
		last = mini(last, int(span[1]) if span.size() > 1 else first)
	if args.has("pair"):
		await _pairs(first, last)
	else:
		await _payouts(first, last)
	get_tree().quit(1 if failed else 0)


# ---------------------------------------------------------------- one Sieve


func _board(def: Dictionary, visit: int) -> Dictionary:
	## The visit's board and gates: the same for every player and trial.
	var dice := RandomNumberGenerator.new()
	dice.seed = visit
	return (
		BoardGen
		. setup(
			dice,
			{
				"board": def["id"],
				"sieve": sieve,
				"area": int(args.get("area", "1")),
				"lucky": int(args.get("lucky", "0")),
				"hacker": args.has("hacker"),
				"oath": int(args.get("oath", "0")),
				"tight": args.has("tight"),
			}
		)
	)


func _pour(board: Dictionary, visit: int, ring: int, cursed := {}) -> Dictionary:
	## The bot plays one Sieve; then what it paid. `cursed`: a gate of the
	## board that --pair has cursed.
	var d := Dropper.new()
	d.external_stepping = true
	d.fixed_seed = visit
	d.run = Run.build("ranger", {}, {})
	d.run.balls = throw
	d.run.area = int(args.get("area", "1"))
	d.run.threat_ring = ring
	d.run.treasure_due = args.has("treasure")
	d.run.bot_aim = str(args.get("aim", "average"))
	d.run.split_peg = args.has("split")
	d.board = board
	add_child(d)
	if not cursed.is_empty():
		d.threats.cursed = cursed
	# The bot aims, drops, steers and holds or lifts by itself.
	d.bot = SieveBot.new()
	d.bot.start(d, d.run.bot_aim)
	var t := 0.0
	for tick in 3600:
		var t0 := Time.get_ticks_usec()
		d.step(1.0 / 60.0)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst_ms = maxf(worst_ms, ms)
		if d.balls.size() > 400:
			busy_ms += ms
			busy_frames += 1
		t += 1.0 / 60.0
		most_on_screen = maxi(most_on_screen, d.balls.size())
		if d.phase == "settled":
			break
	slowest = maxf(slowest, t)
	var name := "board %s visit %d" % [board["id"], visit]
	_check(d.phase == "settled", name + " did not settle")
	_check(d.potential == d.collected, name + " lost track of balls")
	_check(d.collected <= d.cap, name + " paid past the cap")
	# For comparing players on the same gates (Fable: steering is judged on
	# visits with a moving multiplier).
	var chase := 0
	for gate: Dictionary in d.board["moving_gates"]:
		chase = maxi(chase, int(gate["type"] == "mult"))
	var out := {
		"mult": d.collected / float(throw),
		"jackpot": d.jackpot,
		"chase": chase,
		"split": d.split_gain / float(throw),
		"cursed": d.threats.cursed,
		"treasure": d.threats.outcome(),
	}
	d.queue_free()
	await get_tree().process_frame
	return out


func _check(cond: bool, what: String) -> void:
	if not cond:
		failed = true
		push_error(what)


# ---------------------------------------------------------------- every board


func _payouts(first: int, last: int) -> void:
	var runs := int(args.get("runs", "6"))
	var ring := int(args.get("threats", "1"))
	var catalogue: Array = BoardGen.catalogue()
	var all: Array = []
	for bi in range(first, last + 1):
		var def: Dictionary = catalogue[bi]
		var here: Array = []
		for i in runs:
			var visit := 45000 + bi * 101 + i
			var got: Dictionary = await _pour(_board(def, visit), visit, ring)
			here.append(got)
			print(
				(
					"VISIT %s %d x%.3f moving_mult=%d cursed=%d"
					% [def["id"], i, got["mult"], got["chase"], int(not got["cursed"].is_empty())]
				)
			)
		all.append_array(here)
		var mults := _mults(here)
		var shown := []
		for m: float in mults:
			shown.append("%.1f" % m)
		var med := _at(mults, 0.5)
		print(
			(
				"PAYOUT %s (%s) median x%.2f max x%.1f: %s"
				% [def["id"], def.get("family", ""), med, mults[-1], " ".join(shown)]
			)
		)
		if med < 1.5 or med > 4.5:
			print("BOARD_OUTLIER %s median x%.2f" % [def["id"], med])
	var n := all.size()
	if n == 0:
		return
	print(
		(
			(
				"PAYOUT_SUMMARY %s max_on_screen=%d slowest=%.1fs"
				+ " frame_ms worst=%.1f busy_mean=%.2f split=+%.1f%%"
			)
			% [
				_summary(all),
				most_on_screen,
				slowest,
				worst_ms,
				busy_ms / maxf(1.0, busy_frames),
				(
					100.0
					* all.reduce(func(a: float, r: Dictionary) -> float: return a + r["split"], 0.0)
					/ n
				),
			]
		)
	)
	_treasure_line(all)
	var with_gate := all.filter(func(r: Dictionary) -> bool: return not r["cursed"].is_empty())
	if not with_gate.is_empty():
		print("CURSED_GATES on %d of %d boards" % [with_gate.size(), n])


func _treasure_line(all: Array) -> void:
	## What the treasure balls paid.
	var had := 0
	var eaten := 0
	var gold := 0
	var shards := 0
	var times := 0
	for r: Dictionary in all:
		var t: Dictionary = r["treasure"]
		if t.is_empty():
			continue
		had += 1
		eaten += int(t["eaten"])
		gold += int(t["gold"])
		shards += int(t["shard"] and not t["eaten"])
		times += 0 if t["eaten"] else int(t["mult"])
	if had == 0:
		return
	print(
		(
			(
				"TREASURE on %d of %d boards: gold each=%.0f (x%.2f when it lands) eaten=%.1f%%"
				+ " shards=%d; a Sieve: gold=%.1f shards=%.3f"
			)
			% [
				had,
				all.size(),
				gold / float(had),
				times / maxf(1.0, had - eaten),
				100.0 * eaten / had,
				shards,
				gold / float(all.size()),
				shards / float(all.size()),
			]
		)
	)


# ---------------------------------------------------------------- with and without


func _pairs(first: int, last: int) -> void:
	## The same visits without a cursed gate and with one, for each trial.
	var trials: Array = []
	if str(args["pair"]) == "1":
		trials.append(Vector2i(Threats.CURSED_TOLL, SieveThreats.opens_as(sieve)))
	else:
		for part: String in str(args["pair"]).split(","):
			var nums := part.split("x")
			trials.append(Vector2i(int(nums[0]), int(nums[1])))
	var catalogue: Array = BoardGen.catalogue()
	var plain: Array = []
	var cursed := {}
	for trial: Vector2i in trials:
		cursed[trial] = []
	var visits := 0
	for bi in range(first, last + 1):
		var def: Dictionary = catalogue[bi]
		for i in int(args.get("runs", "4")):
			visits += 1
			var visit := 45000 + bi * 101 + i
			if SieveThreats.fits(_board(def, visit)).is_empty():
				continue
			plain.append(await _pour(_board(def, visit), visit, 0))
			var line := ""
			for trial: Vector2i in trials:
				var board := _board(def, visit)
				var dice := RandomNumberGenerator.new()
				dice.seed = hash("cursed %d" % visit)
				var hacker := args.has("hacker")
				var gate := SieveThreats.curse(board, dice, trial.x, trial.y, hacker)
				if line == "":
					line = (
						"PAIR %s %d %s x%.3f"
						% [def["id"], i, _spot(board, gate), plain[-1]["mult"]]
					)
				var got: Dictionary = await _pour(board, visit, 0, gate)
				cursed[trial].append(got)
				var opened := int(gate["type"] == "mult")
				line += " | %dx%d x%.3f opened=%d" % [trial.x, trial.y, got["mult"], opened]
			print(line)
	print("PAIR_FITS %d of %d visits have room for a cursed gate" % [plain.size(), visits])
	if plain.is_empty():
		return
	print("PAIR_SUMMARY without: %s" % _summary(plain))
	var base := _at(_mults(plain), 0.5)
	for trial: Vector2i in trials:
		var med := _at(_mults(cursed[trial]), 0.5)
		print(
			(
				"PAIR_SUMMARY toll=%d mult=x%d: %s ratio=%.3f"
				% [trial.x, trial.y, _summary(cursed[trial]), med / maxf(0.01, base)]
			)
		)


func _spot(board: Dictionary, gate: Dictionary) -> String:
	## Where the cursed gate stands: its level from the top, the best × shown
	## beside it, and what the best shown × of the levels above come to.
	var tiers: Array = board["slot_tier"]
	var here := int(tiers[int(gate["slot"])])
	var best := {}
	var levels := {}
	for t: int in tiers:
		if t > 0:
			levels[t] = true
	for g: Dictionary in board["gates"]:
		if g["type"] == "mult" and not g["hidden"] and not g.has("amp"):
			var t := int(tiers[int(g["slot"])])
			best[t] = maxi(int(best.get(t, 1)), int(g["value"]))
	var above := 1
	var rank := 1
	for t: int in levels:
		if t < here:
			rank += 1
			above *= int(best.get(t, 1))
	return "level=%d/%d beside=%d above=%d" % [rank, levels.size(), int(best.get(here, 1)), above]


# ---------------------------------------------------------------- numbers


func _mults(rows: Array) -> Array:
	var out: Array = rows.map(func(r: Dictionary) -> float: return r["mult"])
	out.sort()
	return out


func _at(sorted: Array, share: float) -> float:
	return sorted[mini(sorted.size() - 1, int(sorted.size() * share))]


func _jackpots(rows: Array) -> int:
	return rows.filter(func(r: Dictionary) -> bool: return r["jackpot"]).size()


func _summary(rows: Array) -> String:
	var m := _mults(rows)
	var n := float(m.size())
	return (
		(
			"runs=%d median=x%.2f mean=x%.3f p90=x%.2f p98=x%.2f p99=x%.2f max=x%.2f"
			+ " below1=%.0f%% zero=%.1f%% jackpot=%.1f%%"
		)
		% [
			m.size(),
			_at(m, 0.5),
			m.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / n,
			_at(m, 0.9),
			_at(m, 0.98),
			_at(m, 0.99),
			m[-1],
			100.0 * m.filter(func(x: float) -> bool: return x < 1.0).size() / n,
			100.0 * m.filter(func(x: float) -> bool: return x <= 0.0).size() / n,
			100.0 * _jackpots(rows) / n,
		]
	)
