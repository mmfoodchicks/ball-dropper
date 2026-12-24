extends "res://tests/playtest_night.gd"
## The first-time tips, the ring twists on the map and the story, what a Long
## Night run pays (docs/THREATS_PLAN.md sections 1 and 5), and Shards that
## stand in for a missing copy at the merge.

const GearS := preload("res://src/gear.gd")
const RunPayS := preload("res://src/run_pay.gd")
const TipS := preload("res://src/ui/threat_tip.gd")

var tip = null


func test_tips() -> void:
	tip = game.hud.tip
	await _test_tip_shows()
	await _test_tip_moves()
	await _test_tip_ends()
	await _test_tip_sieve()
	await _test_pay_clear()
	await _test_pay_win()
	await _test_pay_loss()
	await _test_pay_boss()
	await _test_pay_quit()
	await _test_pay_log()
	await _test_twists()
	await _test_guide()
	await _test_shard_merge()
	_test_shard_bot()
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


# ---------------------------------------------------------------- the pay


func find_things() -> void:
	## One of each find, and a cache more than a run may keep.
	run.night_caches = ThreatsS.CACHES + 1
	run.treasure_gold = 80
	run.bonus_gold = 80
	run.treasure_shards = 1
	run.bonus_shards = 1


func found_shards() -> int:
	return 1 + ThreatsS.CACHES * ThreatsS.CACHE_SHARDS


func stars_after(owned: int) -> Array:
	## The stars of the copies that came after the first `owned`.
	var out: Array = Meta.gear.slice(owned).map(func(g): return int(g["star"]))
	out.sort()
	return out


func says(id: String, text: String) -> bool:
	for l in game.screens._boxes[id].find_children("*", "Label", true, false):
		if text in l.text:
			return true
	return false


func _test_pay_clear() -> void:
	## The Eclipse falls: the Lantern burns what it held, and what this run
	## found comes through the gate with the hero.
	Meta.wipe()
	await begin(6, true)
	Meta.gold = 5000
	Meta.materials = 9
	var owned: int = Meta.gear.size()
	find_things()
	game._on_boss_defeated()
	await screen("victory")
	check(Meta.area == 7 and Meta.gold == 0, "the ring is cleared, its gold burned")
	check(Meta.materials == found_shards(), "only the run's Shards: %d" % Meta.materials)
	check(stars_after(owned) == [ThreatsS.CACHE_STAR], "and the cache's gear")
	for text: String in ["Night Cache", "treasure balls", "NEW GEAR", ThreatsS.twist(7)]:
		check(says("victory", text), "ring cleared names %s" % text)
	# With nothing found, nothing is paid or named.
	await begin(3, true)
	owned = Meta.gear.size()
	Meta.materials = 4
	game._on_boss_defeated()
	await screen("victory")
	check(Meta.materials == 0 and Meta.gear.size() == owned, "nothing found: only the wipe")
	check(not says("victory", "Night Cache"), "and no such line")


func _test_pay_win() -> void:
	## By the ring played, whatever ring's threats were sent.
	for ring: int in [5, 6]:
		Meta.wipe()
		game.bot_threats = 11 - ring
		await begin(ring)
		game.bot_threats = -1
		var night: bool = ring >= ThreatsS.RING_NIGHT
		var owned: int = Meta.gear.size()
		find_things()
		# Every line the list can have, for the longest screen there is.
		run.crit_gold_earned = 12
		run.glow_bonus = 0.12
		run.boss_flawless = true
		game._on_boss_defeated()
		await screen("victory")
		var want: int = Bank.victory_materials(true) + found_shards()
		want += ThreatsS.NIGHT_WIN_SHARDS if night else 0
		check(Meta.materials == want, "ring %d: %d Shards, got %d" % [ring, want, Meta.materials])
		check(says("victory", "+%d SHARDS" % want), "and says so")
		var own: int = ThreatsS.NIGHT_WIN_STAR if night else 1
		var stars: Array = [own, ThreatsS.CACHE_STAR, mini(ring + 1, 5)]
		stars.sort()
		check(stars_after(owned) == stars, "ring %d's gear: %s" % [ring, stars_after(owned)])
		check(says("victory", "The Long Night") == night, "ring %d names The Long Night" % ring)
		check(says("victory", "treasure balls  +80"), "and the treasure's gold")
	Meta.wipe()


func _test_pay_loss() -> void:
	Meta.wipe()
	await begin(6)
	Meta.materials = 2
	var owned: int = Meta.gear.size()
	run.wave = 12
	find_things()
	game._on_hero_down()
	await screen("gameover")
	check(Meta.materials == 2 + found_shards(), "a fall keeps the Shards: %d" % Meta.materials)
	check(stars_after(owned) == [1, ThreatsS.CACHE_STAR], "and the gear: %s" % [stars_after(owned)])
	var total := "+%d shard" % found_shards()
	for text: String in [total, "Night Cache", "treasure balls  +80", "treasure balls  +1 shard"]:
		check(says("gameover", text), "the end names %s" % text)
	await begin(6)
	Meta.materials = 2
	owned = Meta.gear.size()
	game._on_hero_down()
	await screen("gameover")
	check(Meta.materials == 2 and Meta.gear.size() == owned, "nothing found, nothing paid")
	check(not says("gameover", "shard"), "and nothing named")


func _test_pay_boss() -> void:
	## Falling at the boss pays for its wounds, and says so.
	var paid: Array = []
	for left: float in [1.0, 0.4]:
		Meta.wipe()
		await begin(1)
		run.wave = 15
		run.balls = 900
		arena._spawn_boss()
		arena.boss.hp = arena.boss.max_hp * left
		game._on_hero_down()
		await screen("gameover")
		check(says("gameover", "+%d gold" % Meta.gold), "it pays %d gold" % Meta.gold)
		check(says("gameover", "balls won (900)") and says("gameover", "wave 15"), "and why")
		check(says("gameover", "boss wounded (60%)") == (left < 1.0), "wounds named if any")
		paid.append(Meta.gold)
	check(paid[1] - paid[0] == 90, "60%% of the boss is worth 90 gold (%s)" % str(paid))
	Meta.wipe()


func quit_offer() -> int:
	## The gold that the pause screen says quitting pays.
	for l in game.screens._boxes["pause"].find_children("*", "Label", true, false):
		if l.text.begins_with("pays "):
			return int(l.text.get_slice(" ", 1))
	return -1


func _test_pay_quit() -> void:
	## From the fight, the Sieve before and after DROP, and the shop.
	for place: String in ["fight", "aim", "pour", "shop"]:
		Meta.wipe()
		await begin(6)
		var owned: int = Meta.gear.size()
		find_things()
		run.balls = 4000
		run.banked = 0
		if place != "fight":
			game._on_dropper_ready(5)
			await settle()
			# Only the pour's Sieve has a treasure ball, one with a Shard.
			var mine: bool = place == "pour"
			game.dropper.threats.shard = mine
			game.dropper.threats.stage = (
				SieveThreatsS.Stage.DUE if mine else SieveThreatsS.Stage.NONE
			)
		if place == "pour":
			tap("DROP")
			await settle()
		if place == "shop":
			game._free_dropper()
			game._open_shop()
			await settle()
		var from: String = {"fight": "combat", "shop": "upgrade"}.get(place, "dropper")
		check(game.state == from, "%s: in %s" % [place, game.state])
		game._on_pause_pressed()
		await settle()
		var offer := quit_offer()
		check(offer > 0 and says("pause", "in full after wave 10"), "%s: %d gold" % [place, offer])
		tap("ABANDON RUN")
		await settle()
		check(game.state == "title", "%s: quit" % place)
		# A treasure ball still in the Sieve counts as landed once DROP is tapped.
		var balls := 1 if place == "pour" else 0
		check(Meta.materials == found_shards() + balls, "%s: %d Shards" % [place, Meta.materials])
		check(run.treasure_gold == 80 + balls * ThreatsS.TREASURE_GOLD, "%s: its gold" % place)
		var more := balls * ThreatsS.TREASURE_GOLD * Bank.area_gold_mult(6)
		check(absf(Meta.gold - offer - more) <= 1.0, "%s: paid as offered: %d" % [place, Meta.gold])
		check(stars_after(owned) == [ThreatsS.CACHE_STAR], "%s: the cache's gear" % place)
	Meta.wipe()


func _test_pay_log() -> void:
	## Every end writes the threats down.
	await begin(6)
	var counts := {
		"thieves": 3,
		"thieves_caught": 2,
		"thief_lost": 41,
		"mimic_bites": 4,
		"corrupt_waves": 2,
		"corrupt_clean": 1,
		"night_caches": 1,
		"treasure_gold": 120,
		"treasure_shards": 1,
	}
	for key: String in counts:
		run.set(key, counts[key])
	hero.iframes = 0.0
	hero.take_damage(12.0, true, false, "molten ground")
	game._on_hero_down()
	var row: Dictionary = Meta.run_log.back()
	for key: String in counts:
		check(int(row.get(key, -1)) == counts[key], "logged %s: %s" % [key, row.get(key)])
	var hurt := str(row.get("hurt_by", ""))
	check(hurt.begins_with("molten ground:"), "and what hurt: %s" % hurt)
	Meta.wipe()


# ---------------------------------------------------------------- the rings


func _test_twists() -> void:
	## What a ring adds: on its map card and on the screen that opens it.
	Meta.wipe()
	Meta.area = 6
	Meta.area_wins = 1
	game._go_title()
	game.menu.open("map")
	await settle()
	var map: Control = game.menu._pages.get_child(0)
	for ring: int in [6, 4, 1]:
		map.show_ring(ring)
		await settle()
		var twist: Label = menu_node("CardTwist")
		check(twist.visible and twist.text == ThreatsS.twist(ring), "ring %d's twist" % ring)
		check(map._card_title.text.contains(Story.area_info(ring)["name"]), "on its own card")
		await fits("ring %d's card" % ring)
	map.center_on_hero(false)
	await settle()
	tap_node(map.trail.get_node("NextNode"))
	await settle()
	check(map.card.visible and not menu_node("CardTwist").visible, "the way on tells nothing")
	game.menu.visible = false
	game.screens.show_story()
	await screen("story")
	check(says("story", ThreatsS.twist(6)), "the story screen tells it too")
	game._go_title()
	await settle()


func _test_guide() -> void:
	## It repeats the tips of the threats that were met, and only those.
	Meta.wipe()
	for met: Array in [[], ["nightfall", "mimic"]]:
		Meta.met = met
		game.menu.open("guide")
		await settle()
		var told: Array = game.menu._pages.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
		)
		check("THE RINGS" in told, "the guide is open")
		for id: String in ThreatsS.TIPS:
			var tells: bool = ThreatsS.TIPS[id][1] in told
			check(tells == (id in met), "the guide on %s, met: %s" % [id, id in met])
		await fits("the guide")
	Meta.wipe()
	game._go_title()
	await settle()


# ------------------------------------------------- Shards at the merge


func _open_gear(ring: int, uid: int) -> void:
	Meta.area = ring
	game.menu.open("gear")
	await settle()
	game.menu._pages.get_child(0).open_card(uid)
	await settle()


func _test_shard_merge() -> void:
	## The merge panel offers them from ring 6 on, and asks before it takes.
	Meta.wipe()
	Meta.set_character("ranger")
	Meta.gold = 5000
	Meta.materials = 5
	Meta.upgrade_levels["power"] = 8
	var bow: int = Meta.add_gear("longwatch_1", 2)
	await _open_gear(5, bow)
	var why: Label = menu_node("MergeBlocker")
	check(menu_node("ShardMergeButton") == null, "ring 5: no Shards at the merge")
	check(not ("shard" in why.text) and not ("Shard" in menu_node("MergeHelp").text), "nor a word")
	await _open_gear(6, bow)
	why = menu_node("MergeBlocker")
	check(why.text.ends_with("or 2 shards (you have 5)"), "ring 6 says: %s" % why.text)
	check("Shards can stand in" in menu_node("MergeHelp").text, "and the help explains it")
	check(menu_node("ShardMergeButton").text == "USE 2 SHARDS", "with a button")
	await fits("the card with Shards")
	tap_node(menu_node("ShardMergeButton"))
	await settle()
	check(menu_node("ShardMergeButton").text.begins_with("SURE?"), "it asks first")
	check(Meta.materials == 5 and int(Meta.gear_entry(bow)["star"]) == 2, "nothing taken yet")
	await fits("the card asking")
	tap_node(menu_node("CloseCard"))
	await settle()
	await _open_gear(6, bow)
	check(menu_node("ShardMergeButton").text == "USE 2 SHARDS", "closing it is a no")
	for i in 2:
		tap_node(menu_node("ShardMergeButton"))
		await settle()
	check(int(Meta.gear_entry(bow)["star"]) == 3, "the second tap merges")
	check(Meta.materials == 3 and Meta.gold == 5000 - GearS.merge_cost(2), "2 Shards and the gold")
	check(game.menu._shard_label.text == "3", "the top bar counts them")
	# Now it takes 4 and there are 3: the price is told, the button is not there.
	why = menu_node("MergeBlocker")
	check(why.text.ends_with("or 4 shards (you have 3)"), "too few: %s" % why.text)
	check(menu_node("ShardMergeButton") == null, "and no button")
	Meta.materials = 9
	Meta.gold = 100
	await _open_gear(6, bow)
	check(menu_node("ShardMergeButton").disabled, "short of gold: it waits")
	Meta.gold = 5000
	Meta.add_gear("longwatch_1", 3)
	await _open_gear(6, bow)
	check(menu_node("ShardMergeButton") == null, "with a pair, not offered")
	check(not menu_node("MergeButton").disabled, "MERGE does it")
	Meta.wipe()
	game._go_title()
	await settle()


func _test_shard_bot() -> void:
	## The career bot: unlocks first, then the worn piece closest to its next
	## star, spare copies before Shards.
	Meta.wipe()
	Meta.set_character("ranger")
	Meta.upgrade_levels["power"] = 8
	Meta.gold = 50000
	Meta.materials = 9
	Meta.gear = []
	var bow: int = Meta.add_gear("trailblazer_1", 4)
	var vest: int = Meta.add_gear("trailblazer_2", 3)
	for uid: int in [bow, vest]:
		Meta.equip_gear(uid)
	var bot = load("res://tools/career_bot.gd").new()
	bot.hero = "ranger"
	for id: String in bot.SHARD_UNLOCKS:
		check(bot._next_merge() < 0, "nothing merged while %s is to buy" % id)
		Meta.unlocks[id] = true
	Meta.area = 5
	check(bot._next_merge() < 0, "nor in ring 5")
	Meta.area = 6
	check(bot._next_merge() == vest, "the vest is 4 Shards short, the bow 8")
	Meta.add_gear("trailblazer_1", 3)
	var low: int = Meta.add_gear("trailblazer_1", 2)
	check(bot._next_merge() == low, "two spare bows: 2 short, from the lowest up")
	Meta.materials = 1
	check(bot._next_merge() < 0, "not without the Shards for all of it")
	Meta.materials = 9
	var steps := 0
	while bot._buy_merge() and steps < 20:
		steps += 1
	var stars: Array = Meta.equipped("ranger").map(func(g): return int(g["star"]))
	check(stars == [5, 4], "the bow, then the vest: %s" % [stars])
	check(Meta.materials == 9 - 2 - 4, "with 6 Shards, 3 left: %d" % Meta.materials)
	check(bot._next_merge() < 0, "3 are not enough for the vest's last star")
	Meta.wipe()
