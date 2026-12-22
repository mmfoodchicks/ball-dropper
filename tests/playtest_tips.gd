extends "res://tests/playtest_night.gd"
## The first-time tips, the ring twists on the map and the story, and what a
## Long Night run pays (docs/THREATS_PLAN.md sections 1 and 5).
## tests/playtest.tscn runs this script, which inherits every other case.

const TipS := preload("res://src/ui/threat_tip.gd")

var tip = null


func test_tips() -> void:
	tip = game.hud.tip
	await _test_tip_shows()
	await _test_tip_moves()
	await _test_tip_ends()
	await _test_tip_sieve()
	_finished = true


func begin(ring: int, mega := false) -> void:
	## A fresh run in `ring`, its fight held still.
	game._free_arena()
	game._free_dropper()
	Meta.area = ring
	Meta.area_wins = Bank.MEGA_UNLOCK_WINS if mega else 0
	game.start_run("ranger", mega)
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	await settle()


func wait(secs: float) -> void:
	for i in roundi(secs * 60.0):
		await get_tree().process_frame


func on_screen(point: Vector2) -> void:
	## Stand the hero at this point of the gameplay frame.
	hero.position = point - arena.position


func hero_box() -> Rect2:
	return Rect2(hero.position + arena.position, Vector2.ZERO).grow(28.0)


func stick_box(stick) -> Rect2:
	return Rect2(stick._origin, Vector2.ZERO).grow(stick.RADIUS + stick.KNOB_R)


func saved_met() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string(Meta.save_path))
	return data.get("met", []) if data is Dictionary else []


# ---------------------------------------------------------------- the tips


func _test_tip_shows() -> void:
	## The first time ever: a panel with its name and line, one at a time.
	Meta.wipe()
	await begin(3)
	check(not tip.visible, "no tip before a threat")
	arena.threat_met.emit("volatile")
	arena.threat_met.emit("splitter")
	arena.threat_met.emit("volatile")
	# A Splitter's pieces have no tip of their own.
	arena.threat_met.emit("splitter_half")
	await settle()
	check(tip.visible and tip.showing == "volatile", "the first threat met is told first")
	check(tip.queue == ["splitter"], "the next one waits, once: %s" % [tip.queue])
	check(tip.rect().position.y >= 96.0, "below the boss bar")
	check(not tip.rect().intersects(hero_box()), "clear of the hero")
	check(Meta.met.is_empty(), "not told until it had time to be read")
	check(not get_tree().paused, "the game goes on")
	await wait(TipS.READ)
	check(Meta.met == ["volatile"] and saved_met() == ["volatile"], "then it is, and saved")
	# The pause menu holds its clock.
	game._on_pause_pressed()
	var clock: float = tip._t
	await wait(0.5)
	check(tip._t == clock and tip.showing == "volatile", "a pause holds it")
	game._on_resume()
	await wait(TipS.SHOW - clock - 0.1)
	check(tip.showing == "volatile", "it stays about %.1f s" % TipS.SHOW)
	await wait(0.2)
	check(tip.showing == "" and not tip.visible, "then goes")
	await wait(TipS.GAP + 0.1)
	check(tip.showing == "splitter", "and the next one comes")
	await wait(TipS.SHOW + 0.2)
	check(Meta.met == ["volatile", "splitter"], "both told: %s" % [Meta.met])
	arena.threat_met.emit("volatile")
	await settle()
	check(tip.showing == "" and tip.queue.is_empty(), "told once ever")
	# Every tip fits the frame, with its text inside the panel.
	for id: String in ThreatsS.TIPS:
		tip.clear()
		Meta.met = []
		arena.threat_met.emit(id)
		await settle()
		var r: Rect2 = tip.rect()
		check(tip.showing == id and Rect2(8, 96, 464, 742).encloses(r), "%s fits: %s" % [id, r])
		check(r.size.y <= 96.0, "%s: a name and two lines at most" % id)
	tip.clear()


func _test_tip_moves() -> void:
	## It keeps off the hero and both sticks, wherever they are.
	Meta.wipe()
	await begin(3)
	on_screen(Vector2(240, 470))
	arena.threat_met.emit("corrupt")
	await settle()
	check(tip.rect().position.y == TipS.TOP, "its place is under the boss bar")
	check(game.hud.tip.top_end() == tip.rect().end.y, "the HUD's arrows start below it")
	on_screen(Vector2(240, 150))
	await settle()
	check(tip.visible and not tip.rect().intersects(hero_box()), "the hero walks up: it moves")
	check(tip.rect().position.y > 470.0, "well out of the way")
	# A thumb comes down on it: the stick gets the touch and the tip moves.
	var under: Vector2 = tip.rect().get_center()
	touch(0, under, true)
	await settle()
	check(game.joy_move.active and game.joy_move._origin == under, "it takes no touches")
	check(not tip.rect().intersects(stick_box(game.joy_move)), "and leaves the stick alone")
	touch(1, tip.rect().get_center(), true)
	await settle()
	check(game.joy_aim.active, "a second finger aims")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := ""
	for i in 150:
		on_screen(Vector2(rng.randf_range(15, 465), rng.randf_range(100, 840)))
		game.joy_move._origin = Vector2(rng.randf_range(0, 480), rng.randf_range(80, 850))
		game.joy_aim._origin = Vector2(rng.randf_range(0, 480), rng.randf_range(80, 850))
		tip._t = 0.0
		await get_tree().process_frame
		await get_tree().process_frame
		var r: Rect2 = tip.rect()
		if not tip.visible:
			bad = "no place at %s" % hero_box().get_center()
		for box: Rect2 in [hero_box(), stick_box(game.joy_move), stick_box(game.joy_aim)]:
			if r.intersects(box):
				bad = "%s over %s" % [r, box]
		if r.position.y < 96.0 or r.end.y > 840.0:
			bad = "%s leaves its room" % r
	check(bad == "", "clear of hero, sticks and boss bar in 150 places %s" % bad)
	touch(0, under, false)
	touch(1, Vector2(240, 400), false)
	await settle()
	check(not game.joy_move.active and not game.joy_aim.active, "fingers up")
	tip.clear()


func _test_tip_ends() -> void:
	## Gone with the run. One cut short comes back; a bot sees none.
	Meta.wipe()
	await begin(3)
	arena.threat_met.emit("magnet")
	arena.threat_met.emit("mimic")
	await settle()
	check(tip.showing == "magnet", "a tip is up")
	game._on_pause_pressed()
	game._on_abandon()
	await settle()
	check(tip.showing == "" and tip.queue.is_empty() and not tip.visible, "gone with the run")
	check(Meta.met.is_empty(), "cut short: it comes back another time")
	await begin(3)
	arena.threat_met.emit("magnet")
	await settle()
	check(tip.showing == "magnet", "and here it is")
	hero.alive = false
	await settle()
	check(tip.showing == "", "gone when the hero falls")
	hero.alive = true
	run.autoplay = true
	arena.threat_met.emit("hasted")
	await wait(TipS.READ + 0.2)
	check(tip.showing == "" and tip.queue.is_empty(), "a bot sees no tip")
	check(Meta.met.is_empty() and saved_met().is_empty(), "and stores nothing")
	run.autoplay = false
	# A fight's tips stay behind when the balls go to the Sieve.
	arena.threat_met.emit("molten")
	arena.threat_met.emit("vampiric")
	await settle()
	check(tip.showing == "molten", "a tip is up as the block ends")
	run.balls = 400
	game._on_dropper_ready(5)
	await settle()
	check(tip.showing not in ["molten", "vampiric"], "gone once the fight is over")
	check("vampiric" not in tip.queue, "and so are the ones that waited")
	# Kept from ring to ring; a full wipe forgets.
	Meta.mark_met("hasted")
	Meta.record_boss_win(true)
	Meta.load_save()
	check(Meta.met == ["hasted"], "a cleared ring keeps what was told")
	Meta.wipe()
	check(Meta.met.is_empty() and saved_met().is_empty(), "a full wipe forgets it")


func _test_tip_sieve() -> void:
	## On the Sieve: off the aim, DROP and every gate, on many boards.
	await begin(4)
	var bad := ""
	for i in 24:
		game._free_arena()
		game._free_dropper()
		Meta.met = []
		run.balls = 400
		run.banked = 0
		game._on_dropper_ready(5)
		await get_tree().process_frame
		tip.clear()
		game.dropper.threat_met.emit("cursed")
		await settle()
		var r: Rect2 = tip.rect()
		if not tip.visible or r.position.y < Bank.BOARD_TOP + 330.0:
			bad = "%s over the aim" % r
		if r.intersects(game.hud.drop_button_rect()):
			bad = "%s over DROP" % r
		for gate: Dictionary in game.dropper.board["gates"]:
			if r.intersects(BoardGenS.gate_rect(gate)):
				bad = "%s over a gate of %s" % [r, game.dropper.board["id"]]
	check(bad == "", "clear of the aim, DROP and the gates on 24 boards %s" % bad)
	var at: Vector2 = tip.rect().get_center()
	touch(0, at, true)
	touch(0, at, false)
	check(absf(game.dropper.aim_x - at.x) < 1.0, "a touch on it still aims")
	tap("DROP")
	await settle()
	check(game.dropper.phase == "dropping" and tip.visible, "it stays while the balls fall")
	game._free_dropper()
	await settle()
	check(tip.showing == "" and not tip.visible, "gone with the board")
	Meta.wipe()
	game._go_title()
	await settle()
