extends Node
## The Sieve's payouts on every board with the bot's aim (docs/SIEVE_PLAN.md):
##
##     godot --headless --fixed-fps 60 --path . tests/payouts.tscn \
##         -- [--runs=N] [--throw=N] [--sieve=N] [--area=N] [--boards=A-B]
##
## Prints one line per board and a summary: the median, 1 in 10 and 1 in 50
## payouts, how often a Sieve loses balls or pays nothing, the jackpot rate
## and the most balls on screen. Fails if a Sieve does not settle, pays past
## the jackpot cap or loses track of a ball.
const Run := preload("res://src/run_state.gd")
const BoardGen := preload("res://src/dropper/board_gen.gd")
const Dropper := preload("res://src/dropper/dropper.gd")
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
	var losses := 0
	var zeros := 0
	var jackpots := 0
	var most_on_screen := 0
	var slowest := 0.0
	for bi in range(first, last + 1):
		var def: Dictionary = catalogue[bi]
		var mults: Array = []
		for i in runs:
			var d := Dropper.new()
			d.external_stepping = true
			d.run = Run.build("ranger", {}, {})
			d.run.balls = throw
			d.run.area = area
			d.rng.seed = 45000 + bi * 101 + i
			d.board = BoardGen.setup(d.rng, {"board": def["id"], "sieve": sieve, "area": area})
			add_child(d)
			d.set_aim(d.auto_aim_x())
			d.begin_drop()
			var t := 0.0
			for tick in 3600:
				d.step(1.0 / 60.0)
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
		print("PAYOUT %s (%s): %s" % [def["id"], def.get("family", ""), " ".join(shown)])
	all.sort()
	var n := all.size()
	if n > 0:
		print(
			(
				(
					"PAYOUT_SUMMARY runs=%d median=x%.2f p90=x%.2f p98=x%.2f below1=%.0f%% zero=%.1f%%"
					+ " jackpot=%.1f%% max_on_screen=%d slowest=%.1fs"
				)
				% [
					n,
					all[n / 2],
					all[mini(n - 1, int(n * 0.9))],
					all[mini(n - 1, int(n * 0.98))],
					100.0 * losses / n,
					100.0 * zeros / n,
					100.0 * jackpots / n,
					most_on_screen,
					slowest,
				]
			)
		)
	get_tree().quit(1 if failed else 0)
