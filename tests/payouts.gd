extends Node
## Reproducible batches using real boards, steering, bounce and mystery effects.
## godot --headless --fixed-fps 60 tests/payouts.tscn
const Run := preload("res://src/run_state.gd")
const Board := preload("res://src/dropper/board_gen.gd")
const Dropper := preload("res://src/dropper/dropper.gd")
var failed := false


func _ready() -> void:
	Meta.save_path = "user://payouts_test.json"
	Meta.set_muted(true)
	for wave in [5, 10]:
		var payouts := []
		for i in 24:
			var d := Dropper.new()
			d.external_stepping = true
			d.run = Run.build("ranger", {}, {})
			d.run.wave = wave
			d.run.balls = 420
			add_child(d)
			d.rng.seed = 45000 + i
			d.board = Board.generate_validated(d.rng, {"wave": wave})
			d.begin_drop()
			for tick in 2500:
				if tick % 12 == 0:
					d.set_aim(d._auto_aim_x())
				d.step(1.0 / 60.0)
				if d.phase == "settled":
					break
			if d.phase != "settled" or d.collected > 420 * d.board.limit:
				failed = true
				push_error("Payout or settlement failed for board %d" % i)
			payouts.append(d.collected)
			d.queue_free()
			await get_tree().process_frame
		payouts.sort()
		print("Wave ", wave, " / 420 balls / ", payouts)
	get_tree().quit(1 if failed else 0)
