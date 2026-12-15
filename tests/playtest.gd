extends Node
## Run with godot --headless --fixed-fps 60 tests/playtest.tscn
const Game := preload("res://main.tscn")
const Bank := preload("res://src/balance.gd")
const Pool := preload("res://src/upgrades.gd")
var game
var failed := 0
var checked := 0


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		push_error(label)


func settle() -> void:
	for n in 5:
		await get_tree().process_frame


func screen(id: String) -> void:
	await settle()
	var box: Control = game.screens._boxes[id]
	var panel: Control = box.get_parent()
	print(id, " ", panel.get_global_rect())
	check(
		panel.get_global_rect().get_center().distance_to(Vector2(240, 427)) < 1.0, id + " centered"
	)
	check(panel.is_visible_in_tree(), id + " is open")
	check(Rect2(0, 0, 480, 854).encloses(panel.get_global_rect()), id + " fits phone")


func tap(text: String) -> void:
	for b in game.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text) and not b.disabled:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = b.get_global_rect().get_center()
			mouse.pressed = true
			get_viewport().push_input(mouse, true)
			mouse.pressed = false
			get_viewport().push_input(mouse, true)
			return
	check(false, "Missing button " + text)


func touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	get_viewport().push_input(event, true)


func drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	get_viewport().push_input(event, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.save_path = "user://playtest_only.json"
	Meta.wipe()
	Meta.set_muted(true)
	game = Game.instantiate()
	add_child(game)
	await screen("title")
	tap("HOW TO PLAY")
	await screen("guide")
	tap("BACK")
	await screen("title")
	tap("UPGRADE SHOP")
	await screen("shop")
	tap("BACK")
	await screen("title")
	game.screens._on_char_pressed("blitz")
	check(Meta.selected_character == "ranger", "locked preview cannot equip")
	await screen("title")
	game.screens._on_char_pressed("ember")
	await screen("title")
	tap("START RUN")
	await settle()
	check(game.state == "combat", "title starts combat")
	if game.arena == null:
		get_tree().quit(1)
		return
	touch(0, Vector2(100, 580), true)
	touch(1, Vector2(355, 580), true)
	drag(0, Vector2(153, 580))
	drag(1, Vector2(355, 520))
	await settle()
	check(game.joy_move.vec.x > 0.8 and game.joy_aim.vec.y < -0.8, "twin sticks")
	check(game.arena.hero.moving and game.arena.hero._aim.y < -0.8, "hero moves and aims")
	tap("II")
	await screen("pause")
	check(get_tree().paused and not game.joy_move.active, "pause clears input")
	var frozen: Vector2 = game.arena.hero.position
	await settle()
	check(game.arena.hero.position == frozen, "pause freezes play")
	touch(0, Vector2(153, 580), false)
	touch(1, Vector2(355, 520), false)
	tap("RESUME")
	await settle()
	check(not get_tree().paused and not game.joy_aim.active, "resume without stale input")
	game.arena.hero.take_damage(1000)
	for i in 90:
		await get_tree().physics_frame
	await screen("gameover")
	tap("TRY AGAIN")
	await settle()
	check(game.run.character_id == "ember" and game.run.hp == 88, "retry resets hero")
	game.run.wave = 5
	game.run.balls = 5000
	game._on_dropper_ready(5)
	await settle()
	touch(0, Vector2(100, 320), true)
	drag(0, Vector2(155, 350))
	touch(0, Vector2(155, 350), false)
	check(game.dropper.aim_x == 155, "dropper drag")
	tap("DROP")
	await settle()
	check(game.dropper.phase == "dropping" and game.dropper.aim_x == 155, "launch retains aim")
	game._notification(NOTIFICATION_APPLICATION_PAUSED)
	await screen("pause")
	game._back()
	for i in 2650:
		if game.state == "result":
			break
		await get_tree().physics_frame
	await screen("result")
	Meta.unlocks["fourth"] = true
	tap("CONTINUE")
	await screen("upgrade")
	var bank: int = game.run.balls
	tap("REROLL")
	await settle()
	check(game.run.balls == bank - 30 and game.current_offer.size() == 4, "reroll and fourth card")
	tap(game.current_offer[0]["name"])
	await settle()
	check(game.state == "combat" and game.run.wave == 6, "upgrade continues")
	game._on_pause_pressed()
	await settle()
	tap("ABANDON RUN")
	await screen("title")
	Meta.add_rewards(250, 10)
	check(Meta.buy_unlock("char_blitz"), "material purchase")
	Meta.set_character("blitz")
	Meta.load_save()
	check(Meta.selected_character == "blitz", "unlocked selection persists")
	await test_heroes()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.save_path))
	print("PLAYTEST: %d checks, %d failures" % [checked, failed])
	get_tree().quit(0 if failed == 0 else 1)


func test_heroes() -> void:
	for id: String in Bank.CHARACTERS:
		game.start_run(id)
		var arena = game.arena
		var hero = arena.hero
		check(hero._tex != null and hero._tex.get_size() == Vector2(320, 240), id + " atlas")
		arena.external_stepping = true
		arena.state = "fight"
		arena._spawn_enemy("crusher", hero.position + Vector2(10, 0))
		var target = arena.enemies.back()
		target.spawn_t = 0.0
		if id == "ember":
			game.run.volleys = 3
			hero._fire_volley()
			check(target.hp <= target.max_hp - 14, "charged impact")
		if id == "fern":
			game.run.hp = 50
			target.take_hit(500, false)
			check(game.run.hp == 54, "heal on elite")
		game.run.wave = 10
		for item in Pool.POOL:
			if (
				item.id
				in [
					"lucky", "hacker", "mystery_plus", "rubber_balls", "heavy_balls", "magnet_gates"
				]
			):
				check(not Pool.eligible(game.run, item), "no wasted perk " + item.id)
		game._free_arena()
		await settle()
	game._enter_combat(15)
	game.arena.external_stepping = true
	game.arena.step(2.5)
	game.arena.spawn_hazard(game.arena.hero.position)
	game.arena.hazards[0].warn_left = 0
	game.run.hp = 0.01
	game.arena.boss.take_hit(5000, false)
	for i in 100:
		if game.arena == null:
			break
		game.arena.step(1.0 / 60.0)
	check(game.state == "victory", "boss kill survives active hazard")
	await screen("victory")
	tap("CONTINUE")
	await screen("title")
