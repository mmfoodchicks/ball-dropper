extends Node
## Run with godot --headless --fixed-fps 60 tests/playtest.tscn
const Game := preload("res://main.tscn")
const Bank := preload("res://src/balance.gd")
const Pool := preload("res://src/upgrades.gd")
var game
var failed := 0
var checked := 0

var _finished := false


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
	# Headless windows start at 64x64; under the EXPAND aspect that would be
	# a square screen. The legacy cases below drive the old title screen.
	get_window().size = Vector2i(480, 854)
	game = Game.instantiate()
	game.old_title = true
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
	# One finger on the RIGHT half moves (one-handed play), it doesn't aim.
	touch(2, Vector2(380, 600), true)
	drag(2, Vector2(436, 600))
	await settle()
	check(
		game.joy_move.active and game.joy_move.vec.x > 0.8 and not game.joy_aim.active,
		"right-side finger moves"
	)
	for i in 3:
		await get_tree().physics_frame
	check(game.arena.hero.moving, "hero walks from a right-side drag")
	# A second finger while moving aims, wherever it lands.
	touch(3, Vector2(120, 650), true)
	drag(3, Vector2(120, 594))
	await settle()
	check(game.joy_aim.active and game.joy_aim.vec.y < -0.8, "second finger aims")
	check(game.joy_move.vec.x > 0.8, "moving finger keeps moving")
	touch(3, Vector2(120, 594), false)
	touch(2, Vector2(436, 600), false)
	await settle()
	check(not game.joy_move.active and not game.joy_aim.active, "both fingers released")
	game.arena.hero.take_damage(1000)
	for i in 90:
		await get_tree().physics_frame
	await screen("gameover")
	tap("TRY AGAIN")
	await settle()
	check(game.run.character_id == "ember" and game.run.hp == 88, "retry resets hero")
	game.run.wave = 5
	game.arena.wave = 5
	game.run.balls = 5000
	game.arena.pickups.scatter(game.arena.hero.position + Vector2(0, 150), 70)
	game.arena.state = "cleared"
	game.arena._inter_t = 0.01
	await settle()
	check(game.arena.state == "loot", "wave five waits with unbanked drops")
	tap("Leave 70")
	await settle()
	check(game.run.balls == 5000 and game.state == "dropper", "skip forfeits loose balls")
	test_gates(game.dropper)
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
	var reroll_cost := Bank.reroll_cost(5, 0)
	tap("REROLL")
	await settle()
	check(
		game.run.balls == bank - reroll_cost and game.current_offer.size() == 4,
		"reroll and fourth card"
	)
	bank = game.run.balls
	var price: int = game.run.upgrade_price()
	tap(game.current_offer[0]["name"])
	await settle()
	check(
		game.run.balls == bank - price and game.run.balls_spent == reroll_cost + price,
		"upgrade costs balls"
	)
	check(game.state == "upgrade" and game.current_offer.size() == 3, "shop stays open")
	check(game.run.upgrade_price() == price + Bank.UPGRADE_COST_STEP, "next upgrade costs more")
	tap(game.current_offer[0]["name"])
	await settle()
	check(game.run.picked_upgrades.size() == 2, "no purchase limit")
	tap("NEXT")
	await settle()
	check(game.state == "combat" and game.run.wave == 6, "shop continues to wave 6")
	# A regular wave clear opens the shop in place, then resumes the arena.
	var arena = game.arena
	arena.state = "cleared"
	arena._inter_t = 0.01
	game.run.balls = 500
	arena.pickups.scatter(arena.hero.position + Vector2(0, 400), 33)
	await settle()
	check(game.state == "upgrade" and arena.state == "idle", "regular wave opens shop")
	check(game.run.balls == 533 and arena.pickups.remaining == 0, "wave-end balls banked")
	# Four cards that all hint a synergy must still fit the phone screen.
	var saved_picks: Array = game.run.picked_upgrades.duplicate()
	var saved_synergies: Array = game.run.synergies.duplicate()
	game.run.synergies = []
	var hinted: Array = []
	for rule: Dictionary in Pool.SYNERGIES:
		var def: Dictionary = Pool.find(str(rule["b"]))
		if hinted.size() < 4 and not def.is_empty() and not hinted.has(def):
			game.run.picked_upgrades.append(str(rule["a"]))
			hinted.append(def)
	game.screens.show_upgrades(hinted, game.run, 99, 9)
	await screen("upgrade")
	var hints := 0
	for b in game.screens._boxes["upgrade"].find_children("*", "Button", true, false):
		if "SYNERGY?" in b.text:
			hints += 1
	check(hints == 4, "four synergy hints shown (%d)" % hints)
	game.run.picked_upgrades = saved_picks
	game.run.synergies = saved_synergies
	game._show_shop()
	await settle()
	tap("NEXT")
	await settle()
	check(game.arena == arena and game.run.wave == 7, "same arena runs wave 7")
	check(game.state == "combat" and arena.state == "banner", "arena resumes after shop")
	# A clean clear pays more than a messy one.
	game.run.balls = 0
	game.run.wave_damage = 0.0
	arena.enemies.clear()
	arena._spawn_queue.clear()
	arena.state = "fight"
	arena._check_cleared()
	var clean: int = game.run.balls
	game.run.balls = 0
	game.run.wave_damage = game.run.max_hp
	arena.state = "fight"
	arena._check_cleared()
	check(
		clean == Bank.clean_clear_bonus(7, 0.0, game.run.max_hp) and game.run.balls == 0,
		"clean clear bonus"
	)
	# Spending everything before a dropper wave skips the empty board.
	game.run.balls = 0
	game._on_dropper_ready(7)
	await settle()
	check(
		game.dropper == null and game.state == "combat" and game.run.wave == 8,
		"empty bank skips dropper"
	)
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
	await test_campaign()
	# A script error aborts a test silently, so each one must reach its end.
	for t: Callable in [test_menu, test_frame, test_map]:
		_finished = false
		await t.call()
		check(_finished, "%s ran to the end" % t.get_method())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.save_path))
	print("PLAYTEST: %d checks, %d failures" % [checked, failed])
	get_tree().quit(0 if failed == 0 else 1)


func test_heroes() -> void:
	for id: String in Bank.CHARACTERS:
		game.start_run(id)
		var arena = game.arena
		var hero = arena.hero
		check(hero._tex != null and hero._tex.get_size() == Vector2(320, 360), id + " atlas")
		arena.external_stepping = true
		arena.state = "fight"
		if id == "ranger":
			test_world(arena)
			test_creatures(arena)
		# No free per-wave growth: a wave-14 shot carries exactly run.dmg.
		game.run.wave = 14
		hero._fire_volley()
		var shot = arena.bullets.back()
		check(is_equal_approx(shot.dmg, game.run.dmg), id + " no per-wave damage growth")
		shot.alive = false
		arena._cleanup()
		game.run.wave = 1
		hero.moving = true
		hero._stride = 6.75
		hero._attack_t = 0.2
		check(hero._pose() == Vector2i(6, 4), id + " firing preserves stride")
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
	var boss = game.arena.boss
	check(boss._tex.get_size() == Vector2(512, 960), "boss atlas")
	for phase in [1, 2, 3]:
		boss.phase = phase
		boss._move_state = "charge"
		boss._charge_t = 0.4
		check(boss._pose() == Vector2i(3, (phase - 1) * 5 + 2), "phase charge")
	# Kill the boss out of pickup reach (the hero stays in the hazard), so
	# the loot wait below doesn't depend on where the boss wandered.
	boss.position = game.arena.hero.position + Vector2(0, 260)
	var kill_pos: Vector2 = boss.position
	boss.take_hit(boss.max_hp + 1.0, false)
	check(game.arena.fx.falls.back().node.frame == 112, "final boss collapse")
	for i in 100:
		if game.arena == null:
			break
		game.arena.step(1.0 / 60.0)
	check(game.arena != null and game.arena.state == "loot", "wait for final pickup")
	if game.arena != null:
		var bank_before: int = game.run.balls
		check(game.arena.pickups.remaining == Bank.BOSS_BALL_DROP, "boss payout on floor")
		game.arena.hero.position = kill_pos
		game.arena.step(1.0 / 60)
		check(game.run.balls == bank_before + Bank.BOSS_BALL_DROP, "boss pickup banked once")
		game.arena.step(1.0 / 60)
	check(game.state == "victory", "boss kill survives active hazard")
	await screen("victory")
	tap("CONTINUE")
	await screen("title")


func test_campaign() -> void:
	# Three boss wins in an area unlock the 20-wave mega run.
	check(Meta.area_wins >= 1, "normal boss win counts toward the area")
	Meta.area = 1
	Meta.area_wins = Bank.MEGA_UNLOCK_WINS
	Meta.gold = 500
	Meta.materials = 4
	Meta.upgrade_levels["vital"] = 2
	Meta.unlocks["fourth"] = true
	game.screens.show_title()
	await screen("title")
	tap("RING 1")
	await screen("story")
	tap("BACK")
	await screen("title")
	tap("MEGA RUN")
	await screen("mega")
	check(game.state == "title", "mega run asks before starting")
	tap("BACK")
	await screen("title")
	tap("MEGA RUN")
	await screen("mega")
	tap("START MEGA RUN")
	await settle()
	check(game.run.mega and game.run.wave_count == Bank.MEGA_WAVE_COUNT, "mega run starts")
	check(game.run.dropper_waves() == [5, 10, 15], "mega run has three droppers")
	check(game.hud._wave_label.text.begins_with("MEGA"), "HUD shows the mega run")
	game._free_arena()
	game._enter_combat(Bank.MEGA_WAVE_COUNT)
	var arena = game.arena
	arena.external_stepping = true
	arena.step(2.5)
	var boss = arena.boss
	check(boss != null and boss.mega, "wave 20 is the mega boss")
	if boss == null:
		return
	check(is_equal_approx(boss.max_hp, Bank.boss_hp(1, true)), "mega boss HP")
	# Summons use early-wave stats, and so do the mites they split into.
	var early: int = Bank.SUMMON_STATS_WAVE
	arena._spawn_enemy("sporeling", arena.hero.position + Vector2(300, 0), early)
	var summoned = arena.enemies.back()
	summoned.spawn_t = 0.0
	check(summoned.stat_wave == early, "summon uses early-wave stats")
	var before: int = arena.enemies.size()
	summoned.take_hit(summoned.max_hp + 1.0, false)
	var mites: Array = arena.enemies.slice(before)
	check(not mites.is_empty(), "summoned sporeling splits")
	var all_early := true
	for m in mites:
		if m.stat_wave != early or m.max_hp > Bank.enemy_hp("mite", early, 1) + 0.01:
			all_early = false
	check(all_early, "split children keep the summon's early-wave stats")
	boss.position = arena.hero.position + Vector2(0, 260)
	var kill_pos: Vector2 = boss.position
	boss.take_hit(boss.max_hp + 1.0, false)
	for i in 100:
		if game.arena == null:
			break
		game.arena.step(1.0 / 60)
	if game.arena != null:
		game.arena.hero.position = kill_pos
		for i in 10:
			if game.arena == null:
				break
			game.arena.step(1.0 / 60)
	await screen("victory")
	check(Meta.area == 2 and Meta.area_wins == 0, "mega win clears the area")
	check(
		Meta.gold == 0 and Meta.materials == 0 and Meta.upgrade_levels.is_empty(),
		"area clear wipes gold, materials and permanent upgrades"
	)
	check(Meta.character_available("blitz"), "unlocked characters survive the wipe")
	check(not Meta.has_unlock("fourth"), "feature unlocks are wiped")
	tap("CONTINUE")
	await screen("title")
	var shows_area := false
	for b in game.screens._boxes["title"].find_children("*", "Button", true, false):
		if b.text.begins_with("RING 2"):
			shows_area = true
	check(shows_area, "title shows the new ring")
	tap("RING 2")
	await screen("story")
	tap("BACK")
	await screen("title")


func test_creatures(arena) -> void:
	for kind in Bank.ENEMY_KINDS:
		arena._spawn_enemy(kind, arena.hero.position + Vector2(140, 0))
		var e = arena.enemies.back()
		check(e._tex != null and e._tex.get_size() == Vector2(320, 200), kind + " atlas")
		e.spawn_t = 0
		e.step(0.016)
		check(e._flip, kind + " faces hero")
		e._strike_t = 0.4
		check(e._pose() == Vector2i(3, 2), kind + " attack")
		e.shielded = false
		e.take_hit(5000, false)
		check(arena.nearest_enemy(arena.hero.position) == null, kind + " cannot target defeat pose")
		arena._cleanup()
		check(not arena.enemies.has(e), "remove defeated " + kind)
		check(arena.fx.falls.back().node.frame == 32, kind + " defeat")
	arena.fx.step(0.4)
	check(arena.fx.falls.back().node.frame == 37, "collapse progresses")
	arena.fx.step(0.3)
	check(arena.fx.falls.is_empty(), "collapse expires")


func test_world(arena) -> void:
	var hero = arena.hero
	var terrain = arena.terrain
	var initial: Vector2 = hero.position
	var camera: Vector2 = arena.camera_origin
	for i in 180:
		hero.step(1.0 / 60, Vector2.RIGHT, Vector2.ZERO)
	arena._follow()
	check(arena.camera_origin.x > camera.x + 480, "scroll beyond one viewport")
	check((hero.position + arena.position).distance_to(arena.VIEW.get_center()) < 1, "track hero")
	var box: Rect2 = terrain.boxes[Vector2i(4, 6)]
	var a := Vector2(box.position.x - 44, box.get_center().y)
	var b := Vector2(box.end.x + 44, a.y)
	var stop: Vector2 = terrain.slide(a, b - a, hero.radius())
	check(is_equal_approx(stop.x, box.position.x - hero.radius()), "cover blocks fast move")
	check(terrain.slide(stop, Vector2(5, 5), hero.radius()).y > stop.y, "slide along wall")
	check(terrain.blocked(a, b, 4), "cover blocks shots")
	hero.position = a
	arena._spawn_enemy("scrapper", b)
	var enemy = arena.enemies.back()
	enemy.spawn_t = 0
	check(arena.nearest_enemy(a) == null, "auto-aim respects cover")
	arena.spawn_bullet(a, Vector2.RIGHT * 545, 100, 4, 1)
	arena.spawn_enemy_bullet(b, Vector2.LEFT * 210, 100)
	for tick in 25:
		arena._step_bullets(1.0 / 60)
		arena._cleanup()
	check(arena.bullets.is_empty() and arena.enemy_bullets.is_empty(), "cover stops both teams")
	check(enemy.hp == enemy.max_hp, "no damage through cover")
	for tick in 360:
		enemy.step(1.0 / 60)
		if enemy.position.distance_to(a) < 36:
			break
	check(enemy.position.distance_to(a) < 36, "enemy goes around box")
	enemy.alive = false
	arena._cleanup()
	arena.pickups.scatter(b, 101)
	check(arena.pickups.collect(0.1, hero) == 0, "no airborne pickup")
	check(arena.pickups.collect(0.6, hero) == 0, "distant balls stay on ground")
	hero.position = b
	check(arena.pickups.collect(0.1, hero) == 101, "all scattered value preserved")
	check(arena.pickups.collect(0.1, hero) == 0, "no duplicate pickup")
	hero.position = initial
	arena._follow()


func test_gates(dropper) -> void:
	var gen := preload("res://src/dropper/board_gen.gd")
	var ball := gen.make_ball(Vector2.ZERO, Vector2.ZERO, 10)
	var gate := {"value": 3, "active": true, "charges": 2}
	dropper._apply_mult(ball, gate)
	dropper._apply_bounce(ball)
	dropper._apply_mult(ball, gate)
	check(ball.val == 30 and gate.charges == 1, "bounces cannot farm the same gate")
	gate.value = 4
	dropper._apply_mult(ball, gate)
	check(ball.val == 40 and not gate.active, "best gate only and depleted")


# ---------------------------------------------------------------- new menu


func press_at(point: Vector2, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = point
	mouse.global_position = point
	mouse.pressed = down
	mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(mouse, true)


func move_to(point: Vector2, from: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = point - from
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(motion, true)


func tap_node(node: Control) -> void:
	var at := node.get_global_rect().get_center()
	press_at(at, true)
	press_at(at, false)


func menu_node(node_name: String) -> Control:
	return game.menu.find_child(node_name, true, false) as Control


func visible_button(text: String) -> Button:
	for b in game.menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == text:
			return b
	return null


func fits(label: String) -> void:
	## Every visible control of the current page and both bars lies on
	## screen, and nothing sits under the tab bar except the bar itself.
	await settle()
	var view := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var bar_top: float = game.menu._tabbar.get_global_rect().position.y
	var bad := ""
	for c in game.menu._pages.find_children("*", "Control", true, false):
		var ctrl := c as Control
		if not ctrl.is_visible_in_tree() or ctrl.get_parent() is ScrollContainer:
			continue
		if _inside_scroll(ctrl):
			continue
		var r := ctrl.get_global_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		if not view.grow(0.5).encloses(r) or r.end.y > bar_top - game.menu.ORB_OVERHANG + 0.5:
			bad = "%s %s" % [ctrl.name, r]
			break
	check(bad == "", "%s fits %s %s" % [label, view.size, bad])
	check(view.encloses(game.menu._tabbar.get_global_rect()), label + " tab bar on screen")


func _inside_scroll(c: Node) -> bool:
	var p := c.get_parent()
	while p != null and p != game.menu:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func test_menu() -> void:
	## The redesigned menu (docs/MENU_PLAN.md phase 1).
	Meta.wipe()
	Meta.gold = 5000
	Meta.materials = 20
	game.old_title = false
	game._go_title()
	await settle()
	check(game.menu.visible and game.menu.page == "play", "menu opens on Play")
	check(not game.screens.get_node("title").visible, "old title hidden")

	# Every page fits three phone shapes.
	for sz in [Vector2i(480, 854), Vector2i(480, 1040), Vector2i(600, 854)]:
		get_window().size = sz
		await settle()
		for page_name in ["play", "store", "gear", "alliance", "settings", "map", "camp", "guide"]:
			game.menu.open(page_name)
			await fits("%s at %s" % [page_name, sz])
	get_window().size = Vector2i(480, 854)
	await settle()

	# Tabs switch pages; the currency readout opens the Store.
	for key in ["store", "gear", "alliance", "settings", "play"]:
		tap_node(game.menu._tabs[key])
		await settle()
		check(game.menu.page == key, "tab opens " + key)
	tap_node(game.menu._gold_label)
	await settle()
	check(game.menu.page == "store", "gold readout opens the Store")
	tap_node(game.menu._tabs["play"])
	await settle()

	# Hero swap: arrows cycle heroes, locked ones preview but cannot play.
	tap_node(menu_node("NextHero"))
	await settle()
	check(Meta.selected_character == "ember", "next arrow swaps hero")
	check(menu_node("PlayButton") != null, "unlocked hero can play")
	tap_node(game.menu._tabs["gear"])
	await settle()
	var shown: Label = null
	for l in game.menu.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text == "EMBER":
			shown = l
	check(shown != null, "equipment swap shows the same hero")
	tap_node(menu_node("PrevHero"))
	await settle()
	check(Meta.selected_character == "ranger", "equipment swap writes the shared hero")
	tap_node(game.menu._tabs["play"])
	await settle()
	for i in 3:
		tap_node(menu_node("NextHero"))
		await settle()
	check(Meta.selected_character == "blitz", "locked hero previews")
	check(menu_node("PlayButton") == null, "locked hero has no PLAY")
	tap_node(menu_node("PrevHero"))
	await settle()
	tap_node(menu_node("PrevHero"))
	await settle()

	# Store: buying a hero unlocks and selects it.
	game.menu.open("store")
	await settle()
	var buy := visible_button("8 SHARDS")
	check(buy != null and not buy.disabled, "affordable hero in Store")
	if buy != null:
		tap_node(buy)
		await settle()
	check(
		Meta.has_unlock("char_blitz") and Meta.selected_character == "blitz", "Store unlocks hero"
	)
	check(Meta.materials == 12, "Store charges shards")

	# Camp keeps the permanent upgrades working.
	game.menu.open("play")
	await settle()
	tap_node(menu_node("CampButton"))
	await settle()
	check(game.menu.page == "camp", "CAMP opens the camp")
	var gold_before: int = Meta.gold
	var cost := meta_cost_of("vital", 0)
	var up := visible_button("%s GOLD" % Bank.fmt(cost))
	if up != null:
		tap_node(up)
		await settle()
	check(
		Meta.upgrade_level("vital") == 1 and Meta.gold == gold_before - cost, "Camp buys an upgrade"
	)
	game._back()
	await settle()
	check(game.menu.page == "play", "back returns to Play")

	# Scroll-drag: a drag that starts on a button scrolls and never fires it.
	game.menu.open("settings")
	await settle()
	var scroll: ScrollContainer = menu_node("Scroll") as ScrollContainer
	var open_btn := visible_button("OPEN")
	check(open_btn != null, "settings has OPEN buttons")
	if open_btn != null and scroll != null:
		var start := open_btn.get_global_rect().get_center()
		var before := scroll.scroll_vertical
		press_at(start, true)
		var at := start
		for i in 8:
			var nxt := at + Vector2(0, -12)
			move_to(nxt, at)
			at = nxt
			await get_tree().process_frame
		press_at(at, false)
		await settle()
		check(scroll.scroll_vertical > before, "dragging scrolls the list")
		check(game.menu.page == "settings", "drag from a button does not press it")
		scroll.scroll_vertical = 0
		await settle()
		tap_node(visible_button("OPEN"))
		await settle()
		check(game.menu.page == "guide", "a plain tap still presses")
	game.menu.open("settings")
	await settle()

	# Settings: sliders and toggle write Meta.settings and persist.
	var slider := menu_node("MusicSlider") as Control
	if slider != null:
		var r := slider.get_global_rect()
		press_at(Vector2(r.position.x + 13, r.get_center().y), true)
		press_at(Vector2(r.position.x + 13, r.get_center().y), false)
		await settle()
	check(float(Meta.settings["music"]) < 0.05, "music slider to zero")
	var toggle := menu_node("HapticsToggle") as Control
	if toggle != null:
		tap_node(toggle)
		await settle()
	check(Meta.settings["haptics"] == false, "haptics toggle")
	Meta.load_save()
	check(
		Meta.settings["haptics"] == false and float(Meta.settings["music"]) < 0.05, "settings saved"
	)
	Meta.set_setting("haptics", true)
	Meta.set_setting("music", 0.35)

	# A slider held while its page is rebuilt must not freeze scrolling.
	slider = menu_node("MusicSlider") as Control
	if slider != null:
		var r := slider.get_global_rect()
		press_at(r.get_center(), true)
		await settle()
		check(UiSlider.any_held, "slider holds while pressed")
		game.menu.open("settings")
		await settle()
		check(not UiSlider.any_held, "page rebuild releases a held slider")
		press_at(r.get_center(), false)
		await settle()
		Meta.set_setting("music", 0.35)

	# Reset save needs two taps.
	game.menu.open("settings")
	await settle()
	Meta.gold = 999
	game.menu._on_reset()
	check(Meta.gold == 999, "first reset tap only arms")
	game.menu._on_reset()
	check(Meta.gold == 0 and game.menu.page == "play", "second reset tap wipes")

	# PLAY starts a run; abandoning returns to the menu.
	game.menu.open("play")
	await settle()
	tap_node(menu_node("PlayButton"))
	await settle()
	check(game.state == "combat" and not game.menu.visible, "PLAY starts a run")
	check(game._bands.visible, "gameplay bands shown")
	game._on_pause_pressed()
	await settle()
	tap("ABANDON RUN")
	await settle()
	check(game.state == "title" and game.menu.visible, "abandon returns to the menu")

	# A modal blocks drag-scrolling of the page underneath.
	game.menu._show_modal(UiTheme.label("test"))
	check(DragScroll.blocked, "modal blocks page scrolling")
	game.menu.open("play")
	check(not DragScroll.blocked, "closing the modal unblocks scrolling")
	_finished = true


func meta_cost_of(id: String, level: int) -> int:
	for def in Bank.META_UPGRADES:
		if def["id"] == id:
			return Bank.meta_cost(def, level)
	return -1


func test_frame() -> void:
	## On a tall phone, gameplay sits in a centred 480x854 frame and a
	## finger in the bands outside it still moves the hero.
	get_window().size = Vector2i(480, 1040)
	await settle()
	check(game.frame == Rect2(0, 93, 480, 854), "gameplay frame centred: %s" % game.frame)
	game.start_run("ranger")
	await settle()
	check(game._world.position == Vector2(0, 93), "world follows the frame")
	touch(5, Vector2(240, 1010), true)
	drag(5, Vector2(300, 1010))
	await settle()
	check(game.joy_move.active and game.joy_move.vec.x > 0.8, "finger in the bottom band moves")
	check(game.joy_move._origin.y > 854.0, "stick drawn where the finger is")
	touch(5, Vector2(300, 1010), false)
	await settle()
	touch(6, Vector2(240, 60), true)
	await settle()
	check(not game.joy_move.active, "top band (above the HUD) does not move")
	touch(6, Vector2(240, 60), false)
	# A notch the frame cannot dodge: the HUD's bars move clear of it.
	var pause_y: float = game.hud._pause_btn.position.y
	var drop_y: float = game.hud._drop_btn.position.y
	game.hud.set_insets(30.0, 20.0)
	check(game.hud._pause_btn.position.y == pause_y + 30.0, "HUD top moves below a notch")
	check(game.hud._drop_btn.position.y == drop_y - 20.0, "DROP rises above the gesture bar")
	check(game.hud._bar.size.y == 108.0, "HUD bar covers the notch")
	game.hud.set_insets(0.0, 0.0)
	check(game.hud._pause_btn.position.y == pause_y, "HUD insets reset")
	game._on_pause_pressed()
	await settle()
	tap("ABANDON RUN")
	await settle()
	get_window().size = Vector2i(480, 854)
	await settle()
	_finished = true


func test_map() -> void:
	## The trail map (docs/MENU_PLAN.md phase 2a): lit behind the hero, one
	## "?" ahead, nothing past the fade, and memories replay on tap.
	Meta.wipe()
	Meta.area = 2
	Meta.area_wins = 1
	game._go_title()
	await settle()
	tap_node(menu_node("RingChip"))
	await settle()
	check(game.menu.page == "map", "ring chip opens the map")
	var map: Control = game.menu._pages.get_child(0)
	var trail: Control = map.trail
	var scroll: ScrollContainer = map.scroll
	check(trail.reached == 5, "ring 2, one win: 5 steps reached (%d)" % trail.reached)
	check((menu_node("MemoryCount") as Label).text == "5 memories recovered", "count, no total")
	check(trail.has_node("Node5") and not trail.has_node("Node6"), "only reached nodes tap")
	check(trail.has_node("Ring2") and not trail.has_node("Ring3"), "no future ring is named")
	var hero_y: float = trail.hero_pos().y - scroll.scroll_vertical
	check(hero_y > 0.0 and hero_y < scroll.size.y, "map opens on the hero (%s)" % hero_y)
	check(not menu_node("ReturnButton").visible, "no return button while the hero shows")
	check(trail.fade(trail.hero_pos().y) == 1.0, "lit behind the hero")
	check(trail.fade(trail.node_pos(7).y) == 0.0, "faded out one step past the next node")
	var most: float = scroll.get_v_scroll_bar().max_value - scroll.size.y
	check(
		absf(most - (trail.content_height() - scroll.size.y)) < 2.0,
		"scroll stops just past the fade (%s)" % most
	)

	# Taps replay memories, the premise and the ring intro.
	tap_node(trail.get_node("Node4"))
	await settle()
	var card: Control = map.card
	var text: Label = map._card_text
	check(card.visible and text.text == Story.memory(4).replace("\n", " "), "lamp replays memory")
	tap_node(card)
	await settle()
	check(not card.visible, "tapping the card closes it")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await settle()
	tap_node(trail.get_node("Node0"))
	await settle()
	check(text.text == Story.PREMISE.replace("\n", " "), "the Lantern tells the premise")
	card.visible = false
	map.center_on_hero(false)
	await settle()
	tap_node(trail.get_node("Ring2"))
	await settle()
	check(map._card_title.text.contains("THE ASHFALL"), "ring banner names the ring")
	check(text.text.contains("Defeat"), "current ring shows the objective")
	card.visible = false

	# The "?" tells what opens the way on, nothing about what is there.
	tap_node(trail.get_node("NextNode"))
	await settle()
	check(map._card_title.text == "THE WAY ON" and text.text.contains("Defeat"), "? shows the goal")
	check(trail.get_node("Ring2").size.y >= 56.0, "ring banner tap target is 56 tall")

	# Scrolling repaints only the scenery; ground and path are cached.
	var path_paints: int = trail.get_node("Path").paints
	var prop_paints: int = trail.get_node("Scenery").paints
	scroll.scroll_vertical -= 40
	await settle()
	scroll.scroll_vertical += 40
	await settle()
	check(trail.get_node("Path").paints == path_paints, "path layer not repainted on scroll")
	check(trail.get_node("Scenery").paints > prop_paints, "scenery repaints on scroll")

	# Dragging from a lamp scrolls instead of opening it, and closes the card.
	map.center_on_hero(false)
	await settle()
	check(card.visible, "card still open before the drag")
	var lamp: Control = trail.get_node("Node4")
	var start: Vector2 = lamp.get_global_rect().get_center()
	var before: int = scroll.scroll_vertical
	press_at(start, true)
	move_to(start + Vector2(0, 30), start)
	move_to(start + Vector2(0, 80), start + Vector2(0, 30))
	press_at(start + Vector2(0, 80), false)
	await settle()
	check(scroll.scroll_vertical < before, "drag scrolls the trail")
	check(not card.visible, "a drag closes the card and does not open the lamp")

	# Far from the hero, YOUR WICK brings the view back.
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await settle()
	var home: Control = menu_node("ReturnButton")
	check(home.visible, "return button when the hero is off screen")
	tap_node(home)
	for i in 40:
		await get_tree().process_frame
	hero_y = trail.hero_pos().y - scroll.scroll_vertical
	check(hero_y > 0.0 and hero_y < scroll.size.y and not home.visible, "returned to the hero")

	# A fresh profile: only the Lantern and a "?".
	Meta.area = 1
	Meta.area_wins = 0
	game.menu.open("map")
	await settle()
	map = game.menu._pages.get_child(0)
	check(map.trail.reached == 0 and not map.trail.has_node("Node1"), "fresh trail: the Lantern")
	check((menu_node("MemoryCount") as Label).text == "No memories yet", "no memories yet")
	# Extra Warden wins past the third add no steps, and nothing of the next
	# ring (ground tint, scenery) shows before the Eclipse falls.
	Meta.area_wins = 7
	game.menu.open("map")
	await settle()
	trail = game.menu._pages.get_child(0).trail
	check(trail.reached == 3, "wins past 3 add no steps")
	var far: Color = trail._ground_at(trail.node_pos(5).y)
	var rim: Color = trail.GROUND[0]
	check(far.r == rim.r and far.g == rim.g and far.b == rim.b, "no ring 2 tint before the Eclipse")
	var kinds := {}
	for prop: Dictionary in trail._props:
		kinds[prop["kind"]] = true
	check(
		kinds.keys().all(func(k: String) -> bool: return k in ["lamp", "rock"]), "only Rim scenery"
	)
	tap_node(menu_node("BackButton"))
	await settle()
	check(game.menu.page == "play", "back returns to Play")
	Meta.wipe()
	_finished = true
