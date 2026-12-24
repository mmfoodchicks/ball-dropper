extends "res://tests/playtest_tips.gd"
## Dawnlight (src/dawnlight.gd): what a lost Eclipse leaves behind, where it
## shows, and the easier blows of the Eclipse's middle waves.

const DawnS := preload("res://src/dawnlight.gd")


func test_dawn() -> void:
	_test_dawn_numbers()
	await _test_dawn_earned()
	await _test_dawn_run()
	await _test_dawn_reset()
	await _test_dawn_shown()
	await _test_mega_ease()
	Meta.wipe()
	_finished = true


func _fall(ring: int, mega: bool, wave: int) -> void:
	await begin(ring, mega)
	run.wave = wave
	game._on_hero_down()
	await screen("gameover")


func _test_dawn_numbers() -> void:
	check(DawnS.dealt(0) == 1.0 and DawnS.taken(0) == 1.0, "no light, no change")
	check(is_equal_approx(DawnS.dealt(3), 1.15), "three lights: 15% more")
	check(is_equal_approx(DawnS.taken(3), 0.85), "and 15% less")
	check(DawnS.dealt(99) == DawnS.dealt(DawnS.MOST), "never past the most, dealt")
	check(is_equal_approx(DawnS.taken(99), 0.6), "nor taken")


func _test_dawn_earned() -> void:
	## Only a fall in an Eclipse, and only from wave 10 on.
	Meta.wipe()
	await _fall(2, false, 14)
	check(Meta.dawnlight == 0, "a normal run leaves no light")
	await _fall(2, true, DawnS.FROM_WAVE - 1)
	check(Meta.dawnlight == 0, "nor an Eclipse lost early")
	await begin(2, true)
	run.wave = 15
	game._on_abandon()
	await settle()
	check(Meta.dawnlight == 0, "nor one given up")
	for i in DawnS.MOST + 2:
		await _fall(2, true, DawnS.FROM_WAVE)
		check(Meta.dawnlight == mini(i + 1, DawnS.MOST), "fall %d: %d" % [i + 1, Meta.dawnlight])
	check(Meta.run_log.back().get("dawn", -1) == DawnS.MOST, "the log says what the run had")
	check("dawn" in Meta.RUN_LOG_COLUMNS, "and copies it out")


func _test_dawn_run() -> void:
	## The next Eclipse of the ring starts with it; other runs don't.
	Meta.wipe()
	await begin(3, true)
	var dmg: float = run.dmg
	var hurt: float = run.area_dmg_mult
	check(run.dawn == 0, "the first try is as it was")
	Meta.dawnlight = 4
	await begin(3, true)
	check(run.dawn == 4, "the Eclipse sees the lights")
	check(is_equal_approx(run.dmg, dmg * 1.2), "four lights deal 20% more")
	check(is_equal_approx(run.start_dmg, run.dmg), "as the damage the run started with")
	check(is_equal_approx(run.area_dmg_mult, hurt * 0.8), "and take 20% less")
	# A purchase rebuilds every stat from the run's base: the light stays.
	UpgradesS.recompute(run)
	check(is_equal_approx(run.dmg, dmg * 1.2), "still 20%% more later (%.2f)" % run.dmg)
	UpgradesS.grant(run, "whetstone")
	check(is_equal_approx(run.dmg, dmg * 1.2 * 1.2), "and an upgrade comes on top")
	check(is_equal_approx(run.area_dmg_mult, hurt * 0.8), "while they still take 20% less")
	run.thorns = 10.0
	var flat: float = 10.0 * run.area_hp_mult
	check(is_equal_approx(run.thorns_damage(), flat * 1.2), "thorns get the light too")
	await begin(3, false)
	check(run.dawn == 0 and is_equal_approx(run.dmg, dmg), "a normal run is as it was")
	check(is_equal_approx(run.area_dmg_mult, hurt), "and hurts as before")


func _test_dawn_reset() -> void:
	## Kept in the save, gone with the ring and with a wipe.
	Meta.wipe()
	Meta.dawnlight = 5
	Meta.save()
	Meta.dawnlight = 0
	Meta.load_save()
	check(Meta.dawnlight == 5, "saved")
	for raw in [null, -3, 99, "x"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Meta.save_path))
		data.erase("dawnlight")
		if raw != null:
			data["dawnlight"] = raw
		var f := FileAccess.open(Meta.save_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		Meta.load_save()
		var want: int = DawnS.MOST if str(raw) == "99" else 0
		check(Meta.dawnlight == want, "a save with %s: %d" % [raw, Meta.dawnlight])
	Meta.dawnlight = 5
	Meta.record_boss_win(false)
	check(Meta.dawnlight == 5, "a Warden's win keeps them")
	await begin(2, true)
	game._on_boss_defeated()
	await screen("victory")
	check(Meta.area == 3 and Meta.dawnlight == 0, "the next ring starts without")
	Meta.dawnlight = 5
	Meta.wipe()
	check(Meta.dawnlight == 0, "and so does a new save")


func _modal_says(text: String) -> bool:
	for l in game.menu._modal.find_children("*", "Label", true, false):
		if text in l.text:
			return true
	return false


func _test_dawn_shown() -> void:
	Meta.wipe()
	await _fall(2, true, 9)
	check(not says("gameover", "DAWNLIGHT"), "no light, no word of it")
	await _fall(2, true, 12)
	check(says("gameover", "DAWNLIGHT  1 of %d" % DawnS.MOST), "the end shows the light")
	check(says("gameover", "+5% damage"), "and what it does")
	await screen("gameover")
	Meta.dawnlight = 0
	game.menu._confirm_mega("ranger")
	check(not _modal_says("DAWNLIGHT"), "the Eclipse's panel says nothing at first")
	check(_modal_says("wave %d" % DawnS.FROM_WAVE), "but tells how a light is won")
	Meta.dawnlight = 3
	game.menu._confirm_mega("ranger")
	check(_modal_says("DAWNLIGHT  3 of %d" % DawnS.MOST), "then it shows them")
	check(_modal_says("+15% damage"), "and what they do")
	game.menu._close_modal()
	for row: Array in [[true, 3, true], [true, 0, false], [false, 3, false]]:
		Meta.dawnlight = row[1]
		await begin(2, row[0])
		game.hud._process(0.0)
		check(game.hud._dawn_label.visible == row[2], "in the fight: %s" % [row])
		if row[2]:
			check("3" in game.hud._dawn_label.text, "with their number")
			var at: Rect2 = game.hud._dawn_label.get_global_rect()
			check(game.hud._hp_bg.get_global_rect().encloses(at), "inside the health bar %s" % at)
			check(not at.intersects(game.hud._hp_text.get_global_rect()), "clear of the health")
	Meta.dawnlight = 0


func _blow(wave: int) -> float:
	run.wave = wave
	run.dodge = 0.0
	hero.blocks = 0
	return _hurt(10.0)


func _test_mega_ease() -> void:
	## Rings 3 and on: the Eclipse's middle waves hit softer, so more tries
	## reach the boss. The first waves, the boss and normal runs do not.
	Meta.wipe()
	for ring: int in [1, 2, 3, 5, 6]:
		await begin(ring, true)
		var first := _blow(9)
		var ease: float = Bank.mega_ease(ring)
		check((ease < 1.0) == (ring >= 3), "ring %d eases: %.2f" % [ring, ease])
		for wave: int in [10, 15, 19]:
			check(is_equal_approx(_blow(wave), first * ease), "ring %d wave %d" % [ring, wave])
		check(is_equal_approx(_blow(20), first), "ring %d's Eclipse itself hits in full" % ring)
	await begin(4, false)
	check(is_equal_approx(_blow(9), _blow(12)), "a normal run's waves stay the same")
