extends Node
## Renders the menu pages and a gameplay frame at several phone shapes, for
## eyeballing the theme. Needs a real renderer (not --headless), e.g.:
##   xvfb-run -a -s "-screen 0 1400x2400x24" godot --path . \
##     --rendering-driver opengl3 tests/menu_shots.tscn -- --out=/tmp/shots
## Writes <out>/<size>_<page>.png at 2x the viewport size.

const Game := preload("res://main.tscn")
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
	Meta.area = 2
	Meta.area_wins = 1
	game.menu.open("play")
	await _frames(3)
	game.start_run("ranger")
	await _frames(90)
	_save(out, Vector2i(480, 1040), "combat")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(out: String, sz: Vector2i, page_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%dx%d_%s.png" % [out, sz.x, sz.y, page_name])
