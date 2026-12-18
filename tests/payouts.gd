extends Node
## The Sieve's payouts on every board with the bot's aim (docs/SIEVE_PLAN.md):
##
##     godot --headless --fixed-fps 60 --path . tests/payouts.tscn \
##         -- [--runs=N] [--throw=N] [--sieve=N] [--area=N] [--boards=A-B]
##            [--aim=careless|average|skilled] [--lucky=N] [--hacker]
##            [--oath=N] [--split] [--tight]
##
## Prints one line per board and a summary: the median, 1 in 10 and 1 in 50
## payouts, how often a Sieve loses balls or pays nothing, the jackpot rate
## and the most balls on screen. Fails if a Sieve does not settle, pays past
## the jackpot cap or loses track of a ball; flags (BOARD_OUTLIER) a board
## whose median is outside x1.5-x4.5 (Fable). --aim picks the player
## (src/dropper/sieve_bot.gd); the default is the average one. --oath puts
## Gatekeeper's Oath gates on each board (2: two ×2 gates, -2: two −30
## gates; docs/ITEM_WEB.md section 6). --split and --tight own Split Peg
## and Tight Gate (D4b-ii). Also reports
## the physics time per frame: the worst, and the mean above 400 balls.
const Run := preload("res://src/run_state.gd")
const BoardGen := preload("res://src/dropper/board_gen.gd")
const Dropper := preload("res://src/dropper/dropper.gd")
const SieveBot := preload("res://src/dropper/sieve_bot.gd")
const Bank := preload("res://src/balance.gd")

var failed := false


func _ready() -> void:
	Meta.save_path = "user://payouts_test.json"
	Meta.set_muted(true)
	var args := {}
	for raw: String in OS.get_cmdline_user_args():
		var parts := raw.trim_prefix("--").split("=")
		args[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var runs := int(args.get("runs", "6"))
	var throw := int(args.get("throw", "120"))
	var sieve := int(args.get("sieve", "1"))
	var area := int(args.get("area", "1"))
	var catalogue: Array = BoardGen.catalogue()
	var first := 0
	var last := catalogue.size() - 1
	if args.has("boards"):
		var span: PackedStringArray = str(args["boards"]).split("-")
		first = int(span[0])
		last = mini(last, int(span[1]) if span.size() > 1 else first)
	var all: Array = []
	## Split Peg's share of each throw it added (--split).
	var split_share := 0.0
	var losses := 0
	var zeros := 0
	var jackpots := 0
	var most_on_screen := 0
	var slowest := 0.0
	## Physics time per frame on this machine: the worst frame, and the mean
	## over frames with more than 400 balls on screen (Fable: frame budget).
	var worst_ms := 0.0
	var busy_ms := 0.0
	var busy_frames := 0
	for bi in range(first, last + 1):
		var def: Dictionary = catalogue[bi]
		var mults: Array = []
		for i in runs:
			var d := Dropper.new()
			d.external_stepping = true
			d.run = Run.build("ranger", {}, {})
			d.run.balls = throw
			d.run.area = area
			d.run.bot_aim = str(args.get("aim", "average"))
			d.run.split_peg = args.has("split")
			d.rng.seed = 45000 + bi * 101 + i
			d.board = (
				BoardGen
				. setup(
					d.rng,
					{
						"board": def["id"],
						"sieve": sieve,
						"area": area,
						"lucky": int(args.get("lucky", "0")),
						"hacker": args.has("hacker"),
						"oath": int(args.get("oath", "0")),
						"tight": args.has("tight"),
					}
				)
			)
			add_child(d)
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
			if d.phase != "settled":
				failed = true
				push_error("board %s run %d did not settle" % [def["id"], i])
			if d.potential != d.collected:
				failed = true
				push_error("board %s run %d lost track of balls" % [def["id"], i])
			if d.collected > d.cap:
				failed = true
				push_error("board %s run %d paid past the cap" % [def["id"], i])
			var m: float = d.collected / float(throw)
			mults.append(m)
			# Per visit, for comparing players on the same gates (Fable:
			# steering is judged on visits with a moving multiplier).
			var chase := 0
			for gate: Dictionary in d.board["moving_gates"]:
				chase = maxi(chase, int(gate["type"] == "mult"))
			print("VISIT %s %d x%.3f moving_mult=%d" % [def["id"], i, m, chase])
			split_share += d.split_gain / float(throw)
			all.append(m)
			losses += int(m < 1.0)
			zeros += int(d.collected == 0)
			jackpots += int(d.jackpot)
			d.queue_free()
			await get_tree().process_frame
		mults.sort()
		var shown := []
		for m: float in mults:
			shown.append("%.1f" % m)
		var med: float = mults[mults.size() / 2]
		print(
			(
				"PAYOUT %s (%s) median x%.2f max x%.1f: %s"
				% [def["id"], def.get("family", ""), med, mults[-1], " ".join(shown)]
			)
		)
		if med < 1.5 or med > 4.5:
			print("BOARD_OUTLIER %s median x%.2f" % [def["id"], med])
	all.sort()
	var n := all.size()
	if n > 0:
		print(
			(
				(
					"PAYOUT_SUMMARY runs=%d median=x%.2f mean=x%.3f p90=x%.2f p98=x%.2f"
					+ " below1=%.0f%% zero=%.1f%% jackpot=%.1f%% max_on_screen=%d slowest=%.1fs"
					+ " frame_ms worst=%.1f busy_mean=%.2f split=+%.1f%%"
				)
				% [
					n,
					all[n / 2],
					all.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / n,
					all[mini(n - 1, int(n * 0.9))],
					all[mini(n - 1, int(n * 0.98))],
					100.0 * losses / n,
					100.0 * zeros / n,
					100.0 * jackpots / n,
					most_on_screen,
					slowest,
					worst_ms,
					busy_ms / maxf(1.0, busy_frames),
					100.0 * split_share / n,
				]
			)
		)
	get_tree().quit(1 if failed else 0)
