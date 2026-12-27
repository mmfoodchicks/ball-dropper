extends Node
## Playtest core: the harness (checks, input helpers) and the in-run cases.
## tests/playtest.gd extends it with the main-menu cases,
## tests/playtest_gear.gd extends that with the Equipment cases and
## tests/playtest_shots.gd with the shot pipeline's; playtest.tscn runs
## playtest_shots.gd.
## Run with godot --headless --fixed-fps 60 tests/playtest.tscn
const Game := preload("res://main.tscn")
const Bank := preload("res://src/balance.gd")
const Pool := preload("res://src/upgrades.gd")
const TownS := preload("res://src/town.gd")
const ThreatsS := preload("res://src/threats.gd")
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
	# --only=test_threats,test_shots runs just those cases (after "--"), so
	# parts of the suite can run side by side; "core" is the first one here.
	var only: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = Array(arg.trim_prefix("--only=").split(",", false))
	var since := Time.get_ticks_msec()
	if only.is_empty() or "core" in only:
		await _core_cases()
	else:
		# Only the first case drives the old title screen.
		game.old_title = false
		game._go_title()
		await settle()
	_case_done("core", since, 0)
	# A script error aborts a test silently, so each one must reach its end.
	# The menu cases live in tests/playtest.gd and playtest_gear.gd, the
	# shot pipeline's in playtest_shots.gd, the items' in playtest_items.gd
	# the companions' in playtest_pals.gd and batch 2's in playtest_batch2.gd,
	# playtest_body2.gd, playtest_d4b.gd, playtest_d4b2.gd and
	# playtest_d4b3.gd, and the F4 threats' in playtest_threats.gd,
	# playtest_sieve2.gd, playtest_night.gd, playtest_tips.gd, Dawnlight's
	# in playtest_dawn.gd and
	# playtest_bots.gd (the autoplay bot's), which
	# extend this file.
	for t_name: String in [
		"test_menu",
		"test_frame",
		"test_map",
		"test_town",
		"test_decor",
		"test_gear",
		"test_shots",
		"test_items",
		"test_pals",
		"test_batch2",
		"test_body2",
		"test_systems",
		"test_balls",
		"test_pacts",
		"test_threats",
		"test_sieve2",
		"test_dark",
		"test_night",
		"test_tips",
		"test_dawn",
		"test_bots"
	]:
		if not only.is_empty() and t_name not in only:
			continue
		var t := Callable(self, t_name)
		_finished = false
		since = Time.get_ticks_msec()
		var before := checked
		await t.call()
		check(_finished, "%s ran to the end" % t_name)
		_case_done(t_name, since, before)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.save_path))
	print("PLAYTEST: %d checks, %d failures" % [checked, failed])
	get_tree().quit(0 if failed == 0 else 1)


func _case_done(t_name: String, since: int, before: int) -> void:
	var took := (Time.get_ticks_msec() - since) / 1000.0
	print("CASE %s %.1f s, %d checks" % [t_name, took, checked - before])


func _core_cases() -> void:
	## The title screen, a run by hand and the campaign.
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
	# Ember's 88 HP, plus what her starter pieces give.
	check(
		game.run.character_id == "ember" and game.run.hp == game.run.max_hp and game.run.hp >= 88,
		"retry resets hero"
	)
	# A later ring's damage scale reaches every hit.
	var hero_node = game.arena.hero
	var hp_full: float = game.run.hp
	game.run.area_dmg_mult = 2.0
	hero_node.iframes = 0.0
	hero_node.take_damage(10.0)
	var expect: float = 20.0 * maxf(game.run.dmg_taken_mult, Bank.DMG_TAKEN_FLOOR)
	check(is_equal_approx(hp_full - game.run.hp, expect), "a ring's damage scale applies")
	game.run.area_dmg_mult = 1.0
	game.run.hp = hp_full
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
	test_gates()
	await settle()
	touch(0, Vector2(100, 320), true)
	drag(0, Vector2(155, 350))
	touch(0, Vector2(155, 350), false)
	check(game.dropper.aim_x == 155, "dropper drag")
	# The real path: a finger on DROP reaches the board as a touch too.
	var on_drop: Vector2 = game.hud.drop_button_rect().get_center() + game.frame.position
	touch(1, on_drop, true)
	touch(1, on_drop, false)
	check(game.dropper.aim_x == 155, "a press on DROP does not move the aim")
	tap("DROP")
	await settle()
	check(game.dropper.phase == "dropping" and game.dropper.aim_x == 155, "launch retains aim")
	touch(1, on_drop, true)
	touch(1, on_drop, false)
	check(
		absf(game.dropper.aim_x - (on_drop.x - game.frame.position.x)) < 1.0,
		"once the pour starts, a press where DROP was steers"
	)
	game.dropper.set_aim(155)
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
	# The shop opens after the arena is freed, yet its stats line still
	# shows the live fire rate: Recoil Spring with Whetstone reads lower
	# than the rebuilt rate.
	for id: String in ["recoil_spring", "whetstone"]:
		Pool.apply(game.run, id)
	game._show_shop()
	await settle()
	var shown := -1.0
	for l in game.screens._boxes["upgrade"].find_children("*", "Label", true, false):
		var at: int = l.text.find("RATE ")
		if l.text.begins_with("DMG ") and at >= 0:
			shown = float(l.text.substr(at + 5).get_slice("/", 0))
	check(
		game.arena == null and shown > 0.0 and shown < game.run.fire_rate - 0.05,
		"shop shows the live rate (%.2f, rebuilt %.2f)" % [shown, game.run.fire_rate]
	)
	for id: String in ["recoil_spring", "whetstone"]:
		game.run.picked_upgrades.erase(id)
	Pool.recompute(game.run)
	game._show_shop()
	await settle()
	var bank: int = game.run.balls
	var reroll_cost := Bank.reroll_cost(game.run.upgrade_price(), 0)
	tap("REROLL")
	await settle()
	check(
		game.run.balls == bank - reroll_cost and game.current_offer.size() == 5,
		"reroll: four items and the staple"
	)
	bank = game.run.balls
	var price: int = game.run.upgrade_price()
	# The first card with a price (a pact on show is free).
	var k := 0
	# Not a pact, nor a shop item: those don't raise the next price.
	while str(game.current_offer[k].get("stage", "")) in ["pact", "shop"]:
		k += 1
	var bought_id := str(game.current_offer[k]["id"])
	var others: Array = []
	for i in 5:
		if i != k:
			others.append(str(game.current_offer[i]["id"]))
	tap(game.current_offer[k]["name"])
	await settle()
	check(
		game.run.balls == bank - price and game.run.balls_spent == reroll_cost + price,
		"upgrade costs balls"
	)
	check(game.state == "upgrade" and game.current_offer.size() == 5, "shop stays open")
	var refill := str(game.current_offer[k]["id"])
	var kept: Array = []
	for i in 5:
		if i != k:
			kept.append(str(game.current_offer[i]["id"]))
	check(
		kept == others and refill not in others and refill != bought_id,
		"a bought card is replaced in place by a different card"
	)
	check(
		game.run.upgrade_price() == Bank.upgrade_cost(game.run.picked_upgrades.size()),
		"next upgrade costs more"
	)
	check(game.run.upgrade_price() > price, "and it is dearer")
	k = 0
	while Pool.is_pact(game.current_offer[k]):
		k += 1
	tap(game.current_offer[k]["name"])
	await settle()
	check(game.run.picked_upgrades.size() == 2, "no purchase limit")
	tap("NEXT")
	await settle()
	check(game.state == "combat" and game.run.wave == 6, "shop continues to wave 6")
	# A regular wave leaves loose balls where they landed. The
	# shop only opens after the Sieve.
	var arena = game.arena
	arena.state = "cleared"
	arena._inter_t = 0.01
	game.run.balls = 500
	var picks_before: int = game.run.picked_upgrades.size()
	arena.pickups.scatter(arena.hero.position + Vector2(0, 400), 33)
	var pile: Dictionary = arena.pickups.drops[0]
	pile.age = arena.pickups.EXPIRE_AGE - 0.5
	var old_age: float = pile.age
	await settle()
	check(
		game.state == "combat" and arena.state == "banner" and game.run.wave == 7,
		"regular wave goes straight on, no shop"
	)
	check(game.run.balls == 500 and arena.pickups.remaining == 33, "loose balls stay put")
	check(pile.age > old_age, "the pickup clock runs through the next banner")
	arena._pick_up(0.5)
	check(arena.pickups.remaining == 33 - pile.value, "the old pile expires on schedule")
	check(game.run.balls == 500, "no payout for expired drops")
	check(game.run.picked_upgrades.size() == picks_before, "no upgrade bought between waves")
	# Five cards (four items with the unlock, plus the staple) with the
	# longest text and stat lines must still fit the phone screen.
	var longest: Array = Pool.POOL.duplicate()
	var card_len := func(d: Dictionary) -> int:
		return str(d["text"]).length() + game.screens._change_line(game.run, str(d["id"])).length()
	longest.sort_custom(func(x, y): return card_len.call(x) > card_len.call(y))
	await full_shop(longest.slice(0, 5), 854, 0)
	await full_shop(longest.slice(0, 5), int(game.screens.QUOTE_SCREEN), 5)
	get_window().size = Vector2i(480, 854)
	game.screens.hide_all()
	await settle()
	check(game.arena == arena and game.run.wave == 7, "same arena runs wave 7")
	check(game.state == "combat" and arena.state in ["banner", "fight"], "arena carries on")
	# A clean clear pays more than a messy one (Fool's Gold, if the random
	# picks took it, would raise the bonus: this checks the plain rule).
	game.run.fools_gold = false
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
	if game.state == "upgrade":
		# The shop may still open: a free pact on show (the offer is random),
		# or balls paid in after the bank was emptied (Ball Bank interest,
		# Bruise Jar) that buy a card. Nothing else opens it.
		check(
			(
				game.current_offer.any(func(d: Dictionary) -> bool: return Pool.is_pact(d))
				or game.run.balls >= game.run.upgrade_price()
			),
			"an empty bank opens the shop only for a free pact or paid-in balls"
		)
		game._on_shop_continue()
		await settle()
	check(
		game.dropper == null and game.state == "combat" and game.run.wave == 8,
		"empty bank skips dropper"
	)
	await test_wave_clock()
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


func full_shop(cards: Array, height: int, quotes: int) -> void:
	## A full shop fits a screen this tall; the items' own lines are on the
	## cards only where there is room (screens.gd, QUOTE_SCREEN).
	get_window().size = Vector2i(480, height)
	await get_tree().process_frame
	game.screens.show_upgrades(cards, game.run, 99, 9)
	await get_tree().process_frame
	await get_tree().process_frame
	var panel: Rect2 = game.screens._boxes["upgrade"].get_parent().get_global_rect()
	var tall: float = game.get_viewport().get_visible_rect().size.y
	var fits := panel.position.y >= 0.0 and panel.end.y <= tall
	check(fits, "five cards fit %d px (%d to %d)" % [tall, panel.position.y, panel.end.y])
	var shown := 0
	for card in game.screens._boxes["upgrade"].find_children("*", "Button", true, false):
		for line in card.find_children("*", "Label", true, false):
			var inside: bool = card.get_global_rect().encloses(line.get_global_rect())
			check(inside, "the line stays on its card: %s" % line.text)
			shown += 1
	check(shown == quotes, "%d item lines on a %d px screen (%d)" % [quotes, height, shown])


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
			# Fern's 4 HP per elite, plus her starter Bloom pieces.
			check(
				game.run.hp == 50 + game.run.elite_heal and game.run.elite_heal >= 4.0,
				"heal on elite"
			)
		# The last Sieve is after wave 14: from there, board upgrades are
		# never offered (they would have no board left to act on).
		game.run.wave = 14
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
	game.arena.boss_style = 0
	game.arena.external_stepping = true
	game.arena.step(2.5)
	game.arena.spawn_hazard(game.arena.hero.position)
	game.arena.hazards[0].warn_left = 0
	game.run.hp = 0.01
	var boss = game.arena.boss
	# Three phases of five rows, and five more once Nightfall's are painted.
	check(boss._tex.get_size() in [Vector2(512, 960), Vector2(512, 1280)], "boss atlas")
	for phase in [1, 2, 3]:
		boss.phase = phase
		boss._move_state = "charge"
		boss._charge_t = 0.4
		check(boss._pose() == Vector2i(3, (phase - 1) * 5 + 2), "phase charge")
	# The boss enrages after 180 s: faster attacks, harder hits, in steps.
	var calm_rate: float = boss._rate()
	check(boss.enrage == 0 and boss._harder(10.0) == 10.0, "boss calm before 180 s")
	var saved_elapsed: float = boss.elapsed
	boss.elapsed = Bank.BOSS_ENRAGE_AFTER + 0.5
	boss._update_enrage()
	check(boss.enrage == 1, "boss enrages at 180 s")
	check(
		boss._rate() < calm_rate and boss._harder(10.0) > 10.0, "enraged boss is faster and harder"
	)
	boss.elapsed = Bank.BOSS_ENRAGE_AFTER + 10000.0
	boss._update_enrage()
	check(boss.enrage == Bank.BOSS_ENRAGE_MAX, "enrage stops ramping at its cap")
	boss.enrage = 0
	boss.elapsed = saved_elapsed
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
	Meta.town = TownS.validate(Meta.town, Meta.upgrade_levels)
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
	check(game.run.dropper_waves() == [5, 10, 15, 19], "mega run has four Sieves")
	check(game.hud._wave_label.text.begins_with("MEGA"), "HUD shows the mega run")
	game._free_arena()
	game._enter_combat(Bank.MEGA_WAVE_COUNT)
	game.arena.boss_style = 0
	var arena = game.arena
	arena.external_stepping = true
	arena.step(2.5)
	var boss = arena.boss
	check(boss != null and boss.mega, "wave 20 is the mega boss")
	if boss == null:
		return
	check(is_equal_approx(boss.max_hp, Bank.boss_hp(1, true)), "mega boss HP")
	# The mega boss enrages after twice as long (360 s).
	var mega_t: float = boss.elapsed
	boss.elapsed = Bank.BOSS_ENRAGE_AFTER + 30.0
	boss._update_enrage()
	check(boss.enrage == 0, "mega boss still calm at 210 s")
	boss.elapsed = Bank.BOSS_ENRAGE_AFTER * 2.0 + 1.0
	boss._update_enrage()
	check(boss.enrage == 1, "mega boss enrages at 360 s")
	boss.enrage = 0
	boss.elapsed = mega_t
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
	check(Meta.gold == 0 and Meta.materials == 0, "area clear wipes gold and shards")
	check(
		Meta.upgrade_level("vital") == 2 and TownS.is_placed(Meta.town, "vital"),
		"the Town and its building levels survive the ring clear"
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
		# A Ball Thief has a sixth row, its bow at the hole, and looks where it
		# runs. Everyone else faces the hero.
		var thief: bool = kind == "thief"
		var sheet := Vector2(320, 240 if thief else 200)
		arena._spawn_enemy(kind, arena.hero.position + Vector2(140, 0))
		var e = arena.enemies.back()
		check(e._tex != null and e._tex.get_size() == sheet, kind + " atlas")
		e.spawn_t = 0
		var from: float = e.position.x
		e.step(0.016)
		check(e._flip == (not thief or e.position.x < from), kind + " faces the right way")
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


func test_wave_clock() -> void:
	## The owner: a wave not beaten in time lets the next one in, never past
	## the last wave before a Sieve (docs/PLAYTEST2_PLAN.md section 2).
	var arena = game.arena
	await settle()
	check(
		(
			arena.has_clock()
			and arena.clock_pushes
			and arena.clock_total == Bank.wave_clock(8, game.run.wave_count)
		),
		"wave 8 has a clock that lets wave 9 in"
	)
	arena.state = "fight"
	var before: int = arena._spawn_queue.size() + arena.enemies.size()
	arena.clock_left = 0.001
	arena.step(0.016)
	check(
		game.run.wave == 9 and arena.wave == 9 and game.run.overruns == 1,
		"an overrun brings wave 9 in on top"
	)
	check(arena._spawn_queue.size() + arena.enemies.size() > before, "wave 9 joins the field")
	check(arena.state == "fight" and arena.clock_pushes, "the field fights on, on wave 9's clock")
	arena.clock_left = 0.001
	arena.step(0.016)
	check(game.run.wave == 10 and not arena.clock_pushes, "wave 10 ends the block: no push past it")
	await settle()
	var hud_note: Label = game.hud._clock_note
	check(hud_note.visible and hud_note.text == "FRENZY IN", "the clock says frenzy is next")
	check(game.hud._drop_info.text.ends_with("SIEVE NEXT"), "the HUD says the Sieve is next")
	arena.state = "fight"
	arena.clock_left = 0.001
	arena.step(0.016)
	check(
		game.run.wave == 10 and arena.frantic and game.run.frantic_waves == 1,
		"the block's last wave turns frantic instead"
	)
	check(arena.enemy_dmg_mult() > 1.0 and not arena.has_clock(), "frantic enemies hit harder")
	arena._start_clock(game.run.wave_count)
	check(not arena.has_clock() and arena.clock_frac() == 1.0, "the boss has no clock")


func test_gates() -> void:
	## The owner's gate rules, on a standalone Sieve (docs/SIEVE_PLAN.md).
	var gen := preload("res://src/dropper/board_gen.gd")
	var d = preload("res://src/dropper/dropper.gd").new()
	d.external_stepping = true
	d.run = preload("res://src/run_state.gd").build("ranger", {}, {})
	d.run.balls = 100
	d.board = gen.build({"id": "test", "jumps": [[240, 600]]})
	add_child(d)
	d.aim_x = 100.0
	d.aim_block = Rect2(120, 770, 240, 58)
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = Vector2(240, 790)
	d._unhandled_input(press)
	check(d.aim_x == 100.0, "a press on DROP leaves the aim where it was")
	d.begin_drop()
	check(d.drops_left > 0 and d.phase == "dropping", "one DROP pours, no finger needed")
	check(d.started_bank == 100 and d.cap == 100 * Bank.JACKPOT_MULT, "the throw and its cap")

	# Multipliers never run out; each ball passes each one once, and a jump
	# pad lets it use them again. Copies keep the used marks.
	var mult := gen.make_gate(0, "mult", Vector2(240, 300))
	mult["value"] = 3
	var ball = gen.make_ball(Vector2(240, 300), Vector2.ZERO, 1)
	d.hit_gate(ball, mult)
	check(d._pending.size() == 2 and d.potential == 102, "x3 makes three balls")
	d.hit_gate(ball, mult)
	check(d._pending.size() == 2, "a ball passes a multiplier once")
	d.hit_gate(d._pending[0], mult)
	check(d._pending.size() == 2, "copies cannot reuse their multiplier")
	d.hit_jump(ball, 0)
	d.hit_gate(ball, mult)
	check(d._pending.size() == 4 and mult["active"], "a jump pad resets the multiplier")
	d.hit_jump(ball, 0)
	d.hit_gate(ball, mult)
	check(d._pending.size() == 4, "each jump pad throws a ball once")

	# Adds give balls and run out.
	var add := gen.make_gate(1, "add", Vector2(240, 400))
	add["value"] = 3
	add["uses"] = 2
	add["max_uses"] = 2
	var before: int = d.potential
	for i in 3:
		d.hit_gate(gen.make_ball(Vector2(240, 400), Vector2.ZERO, 1), add)
	check(d.potential == before + 6 and not add["active"], "an add gives +3 twice, then stops")

	# Subtracts take balls until their counter is empty, then switch off.
	var sub := gen.make_gate(2, "sub", Vector2(240, 500))
	sub["counter"] = 5
	before = d.potential
	var killed := 0
	for i in 7:
		var victim = gen.make_ball(Vector2(240, 500), Vector2.ZERO, 1)
		d.hit_gate(victim, sub)
		d.hit_gate(victim, sub)
		killed += int(victim.dead)
	check(killed == 5 and d.potential == before - 5, "a subtract takes five balls, once each")
	check(not sub["active"] and int(sub["counter"]) == 0, "an empty subtract switches off")

	# A "?" keeps the gate it rolled; the first hit only reveals it.
	var myst := gen.make_gate(3, "mult", Vector2(240, 650))
	myst["value"] = 2
	myst["hidden"] = true
	d.hit_gate(gen.make_ball(Vector2(240, 650), Vector2.ZERO, 1), myst)
	d.hit_gate(gen.make_ball(Vector2(240, 650), Vector2.ZERO, 1), myst)
	check(not myst["hidden"] and myst["type"] == "mult" and myst["value"] == 2, "? stays rolled")

	# Past the on-screen cap, the extra balls ride inside the ball.
	var room: int = Bank.MAX_SIM_BALLS - d.balls.size() - d._pending.size()
	for i in room:
		d.balls.append(gen.make_ball(Vector2(240, 700), Vector2.ZERO, 1))
	var big = gen.make_ball(Vector2(240, 300), Vector2.ZERO, 2)
	before = d.potential
	d.hit_gate(big, mult)
	check(big.val == 6 and d.potential == before + 4, "a full board grows the ball instead")

	# The jackpot: a Sieve pays at most 12 times its throw.
	var huge = gen.make_ball(Vector2(240, 300), Vector2.ZERO, 900)
	var top := gen.make_gate(4, "mult", Vector2(240, 300))
	top["value"] = 5
	d.hit_gate(huge, top)
	check(d.potential <= d.cap and d.jackpot, "the jackpot caps the payout")

	# A teleport moves a ball out below its partner, once per ball, and
	# only from its entry (one-way, Fable).
	d.board["portals"] = [{"a": Vector2(100, 300), "b": Vector2(380, 500), "flash": 0.0}]
	gen.index(d.board)
	var sides := {}
	for cell: Dictionary in d.board["cells"].values():
		for sensor: Array in cell["sensors"]:
			if int(sensor[0]) == gen.S_PORTAL:
				sides[int(sensor[2])] = true
	check(sides.keys() == [0], "only a teleport's entry takes balls in")
	var hop = gen.make_ball(Vector2(100, 300), Vector2(0, 200), 1)
	d.hit_portal(hop, 0, 0)
	check(hop.pos.y > 500.0 and absf(hop.pos.x - 380.0) < 1.0, "a teleport moves the ball")
	hop.pos = Vector2(100, 300)
	d.hit_portal(hop, 0, 0)
	check(hop.pos == Vector2(100, 300), "each teleport works once per ball")
	d.queue_free()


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
