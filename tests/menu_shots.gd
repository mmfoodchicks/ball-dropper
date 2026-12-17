extends Node
## Renders the menu pages and a gameplay frame at several phone shapes, for
## eyeballing the theme. Needs a real renderer (not --headless), e.g.:
##   xvfb-run -a -s "-screen 0 1400x2400x24" godot --path . \
##     --rendering-driver opengl3 tests/menu_shots.tscn -- --out=/tmp/shots
## Writes <out>/<size>_<page>.png at 2x the viewport size.

const Game := preload("res://main.tscn")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const SIZES := [Vector2i(480, 854), Vector2i(480, 1040), Vector2i(600, 854)]
const PAGES := ["play", "store", "gear", "alliance", "settings", "map", "camp", "credits"]


func _ready() -> void:
	var out := "user://shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	Meta.save_path = "user://menu_shots.json"
	Meta.wipe()
	Meta.gold = 4250
	Meta.materials = 12
	Meta.area = 2
	Meta.area_wins = 1
	Meta.upgrade_levels = {"vital": 2, "power": 3}
	Meta.town = TownS.validate(Meta.town, Meta.upgrade_levels)
	var game = Game.instantiate()
	add_child(game)
	for sz: Vector2i in SIZES:
		get_window().size = sz * 2
		await _frames(6)
		for page_name: String in PAGES:
			game.menu.open(page_name)
			await _frames(4)
			_save(out, sz, page_name)
		game.menu.open("play")
		Meta.area_wins = 3
		game.menu.refresh()
		await _frames(3)
		game.menu._confirm_mega(Meta.selected_character)
		await _frames(3)
		_save(out, sz, "mega_confirm")
		Meta.area_wins = 1
	get_window().size = Vector2i(480, 1040) * 2
	await _frames(4)
	# The trail at several points of the campaign.
	for state: Vector2i in [Vector2i(1, 0), Vector2i(1, 2), Vector2i(2, 1), Vector2i(4, 3)]:
		Meta.area = state.x
		Meta.area_wins = state.y
		game.menu.open("map")
		await _frames(6)
		_save(out, Vector2i(480, 1040), "map_r%d_w%d" % [state.x, state.y])
	var map: Node = game.menu._pages.get_child(0)
	map.show_memory(13)
	await _frames(3)
	_save(out, Vector2i(480, 1040), "map_card")
	map.scroll.scroll_vertical = int(map.scroll.get_v_scroll_bar().max_value)
	map.card.visible = false
	await _frames(4)
	_save(out, Vector2i(480, 1040), "map_bottom")
	map.scroll.scroll_vertical = 0
	await _frames(4)
	_save(out, Vector2i(480, 1040), "map_top")
	# The Town: a built-up ring-2 town, its cards, the drawer and a ghost.
	Meta.area = 2
	Meta.area_wins = 1
	Meta.gold = 4250
	Meta.materials = 12
	Meta.upgrade_levels = {"vital": 3, "power": 3, "headstart": 2, "rapid": 1}
	Meta.town = TownS.validate({"lantern": 3}, Meta.upgrade_levels)
	game.menu.open("camp")
	await _frames(6)
	_save(out, Vector2i(480, 1040), "town")
	var town: Node = game.menu._pages.get_child(0)
	town.view.flash("power")
	await _frames(6)
	_save(out, Vector2i(480, 1040), "town_flash")
	for turn in [1, 2, 3, 0]:
		for p: Dictionary in Meta.town["placed"]:
			TownS.set_turn(Meta.town, p["id"], turn)
		town.view.redraw()
		await _frames(2)
		if turn != 0:
			_save(out, Vector2i(480, 1040), "town_turn%d" % turn)
	town.view.tapped.emit("vital")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_card")
	town.view.tapped.emit("lantern")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_lantern")
	town.open_drawer()
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_drawer")
	town.start_place("bounty")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_ghost")
	town.view.start_ghost("bounty", TownS.cell_of(Meta.town, "vital"))
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_ghost_blocked")
	town.cancel_placing()
	town.start_move("power")
	town.view.turn_ghost()
	town.view.turn_ghost()
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_move_turned")
	town.cancel_placing()
	# Decorations: a dressed ring-3 town, the Decor tab, flags and cards.
	Meta.area = 3
	Meta.gold = 9800
	Meta.deeds = {"waves": 450, "crits": 4100, "elites": 520, "wardens": 9}
	Meta.upgrade_levels = {
		"vital": 5, "power": 5, "headstart": 3, "rapid": 4, "bounty": 3, "swift": 2
	}
	Meta.town = _dress(Meta.upgrade_levels)
	game.menu.open("play")
	game.menu.open("camp")
	await _frames(2)
	town = game.menu._pages.get_child(0)
	town.view.center_on(Vector2i(12, 16), TownS.LANTERN_SIZE)
	await _frames(6)
	_save(out, Vector2i(480, 1040), "town_decor")
	town.open_drawer("decor")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_decor_drawer")
	town.open_flags()
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_flags")
	town.view.tapped.emit("lantern")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_decor_lantern")
	town.view.tapped.emit("mage")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_statue_card")
	for d: Dictionary in Meta.town["decor"]:
		if d["id"] == "flag" and d["v"] == "jp":
			town.view.tapped.emit(DecorS.decor_key(int(d["uid"])))
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_flag_card")
	town.start_place_ornament("flag", "br")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "town_flag_ghost")
	town.cancel_placing()
	game.menu.open("play")
	await _frames(3)
	_save(out, Vector2i(480, 1040), "play_statues")
	Meta.deeds = {}
	Meta.upgrade_levels = {}
	Meta.town = TownS.empty()
	game.menu.open("camp")
	await _frames(4)
	_save(out, Vector2i(480, 1040), "town_fresh")
	await _gear_shots(game, out)
	game.menu.open("play")
	await _frames(3)
	game.start_run("ranger")
	await _frames(90)
	_save(out, Vector2i(480, 1040), "combat")
	get_tree().quit()


func _gear_shots(game: Node, out: String) -> void:
	## The Equipment page: Ranger part-way into Longwatch, with spares to
	## merge, the card, a slot filter, the sets, and a result screen.
	var sz := Vector2i(480, 1040)
	Meta.area = 2
	Meta.gold = 4250
	Meta.upgrade_levels = {"power": 4}
	Meta.selected_character = "ranger"
	var on := {}
	for p: Array in [
		["longwatch_1", 2], ["wayfinder_2", 2], ["longwatch_3", 3], ["longwatch_4", 1]
	]:
		on[p[0]] = Meta.add_gear(p[0], p[1], false)
	Meta.loadouts["ranger"] = {
		"weapon": on["longwatch_1"],
		"armor": on["wayfinder_2"],
		"acc1": on["longwatch_3"],
		"acc2": on["longwatch_4"],
	}
	for p: Array in [
		["longwatch_4", 1], ["longwatch_2", 1], ["trailblazer_3", 1], ["lampkeeper_1", 2]
	]:
		Meta.add_gear(p[0], p[1], false)
	game.menu.open("gear")
	await _frames(4)
	_save(out, sz, "gear")
	var page: Node = game.menu._pages.get_child(0)
	page.open_card(on["longwatch_4"])
	await _frames(3)
	_save(out, sz, "gear_card")
	page.close_card()
	page.slot = "acc1"
	page.kind = "acc"
	page.rebuild()
	await _frames(3)
	page.scroll.scroll_vertical = int(page.scroll.get_v_scroll_bar().max_value)
	await _frames(3)
	_save(out, sz, "gear_filtered_bottom")
	page.slot = ""
	page.kind = ""
	Meta.gear_aim["ranger"] = "lampkeeper"
	page.rebuild()
	await _frames(2)
	page.scroll.scroll_vertical = 400
	await _frames(3)
	_save(out, sz, "gear_sets")
	Meta.hero_levels["ranger"] = 7
	page.rebuild()
	await _frames(2)
	page.scroll.ensure_control_visible(page.find_child("HeroLevel", true, false))
	await _frames(3)
	_save(out, sz, "gear_level")
	await _gilded_shots(game, page, out)
	game.menu.visible = false
	game.screens.show_gameover(
		12, 1480, "", [{"id": "longwatch_2", "star": 1}, {"id": "trailblazer_4", "star": 3}]
	)
	await _frames(3)
	_save(out, sz, "result_gear")
	game.screens.hide_all()
	game.menu.visible = true


func _gilded_shots(game: Node, page: Node, out: String) -> void:
	## Gilding by stars at Forge 8: a 5-star doll, a pair that can merge now
	## (green), a 4-star pair the gold cannot cover yet (grey), the card's
	## merge line, and SELL asking twice.
	var sz := Vector2i(480, 1040)
	Meta.gear = []
	Meta.loadouts = {}
	Meta.gear_aim = {}
	Meta.upgrade_levels = {"power": 8}
	Meta.gold = 4250
	var on := {}
	for p: Array in [
		["longwatch_1", 5], ["longwatch_2", 4], ["longwatch_3", 3], ["longwatch_4", 5]
	]:
		on[p[0]] = Meta.add_gear(p[0], p[1], false)
	Meta.loadouts["ranger"] = {
		"weapon": on["longwatch_1"],
		"armor": on["longwatch_2"],
		"acc1": on["longwatch_3"],
		"acc2": on["longwatch_4"],
	}
	var spare := 0
	for p: Array in [
		["longwatch_2", 4],
		["wayfinder_2", 3],
		["wayfinder_2", 3],
		["lampkeeper_2", 5],
		["trailblazer_2", 2],
		["wayfinder_1", 4],
		["lampkeeper_1", 1],
	]:
		var u: int = Meta.add_gear(p[0], p[1], false)
		if p[0] == "longwatch_2":
			spare = u
	game.menu.open("play")
	await _frames(2)
	game.menu.open("gear")
	await _frames(4)
	page = game.menu._pages.get_child(0)
	_save(out, sz, "gear_gilded")
	page.open_card(spare)
	await _frames(3)
	_save(out, sz, "gear_card_gilded")
	page._on_sell()
	await _frames(3)
	_save(out, sz, "gear_sell_confirm")
	page.close_card()
	await _frames(2)


func _dress(levels: Dictionary) -> Dictionary:
	## A ring-3 plaza for the decor shots: statues around the Lantern,
	## buildings beyond them, then ornaments. Cells are top-left corners.
	var placed := [
		["huntress", 10, 11],
		["mage", 7, 14],
		["bulwark", 10, 18],
		["sun", 14, 14],
		["vital", 4, 12],
		["power", 8, 8],
		["bounty", 3, 7],
		["headstart", 17, 25],
		["rapid", 21, 21],
		["swift", 21, 25],
	]
	var raw := {
		"lantern": 5,
		"monuments": {"bulwark": 5, "mage": 3, "huntress": 2, "sun": 1},
		"placed": [],
	}
	for p: Array in placed:
		raw["placed"].append({"id": p[0], "x": p[1], "y": p[2], "turn": 0})
	var town := TownS.validate(raw, levels)
	for p: Array in [
		["lamp", "", Vector2i(9, 13), 0],
		["lamp", "", Vector2i(13, 17), 0],
		["brazier", "", Vector2i(9, 17), 0],
		["brazier", "", Vector2i(13, 13), 0],
		["fountain", "", Vector2i(13, 18), 0],
		["bench", "", Vector2i(12, 20), 0],
		["bench", "", Vector2i(15, 18), 1],
		["flag", "town", Vector2i(14, 22), 0],
		["flag", "jp", Vector2i(15, 21), 0],
		["flag", "fox", Vector2i(16, 20), 0],
		["flag", "ca", Vector2i(17, 19), 3],
		["flag", "duck", Vector2i(18, 18), 3],
		["banner", "", Vector2i(7, 12), 0],
		["flower", "", Vector2i(16, 16), 0],
		["flower", "", Vector2i(11, 21), 0],
		["shrub", "", Vector2i(8, 17), 0],
		["shrub", "", Vector2i(14, 12), 0],
	]:
		if TownS.add_decor(town, p[0], p[1], p[2], p[3]) < 0:
			push_warning("decor shot: %s does not fit at %s" % [p[0], p[2]])
	return town


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(out: String, sz: Vector2i, page_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%dx%d_%s.png" % [out, sz.x, sz.y, page_name])
