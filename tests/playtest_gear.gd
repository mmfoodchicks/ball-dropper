extends "res://tests/playtest.gd"
## Equipment page playtest cases (docs/MENU_PLAN.md, Equipment): gear,
## merging, selling, aimed drops and hero levels. Split from
## tests/playtest.gd to keep files short; tests/playtest.tscn runs this
## script, which inherits every other case.


func gear_tap(node_name: String) -> void:
	## Scroll a gear-page control into view, then tap it.
	var node := menu_node(node_name)
	var page: Node = game.menu._pages.get_child(0)
	if node != null and page.scroll.is_ancestor_of(node):
		page.scroll.ensure_control_visible(node)
		await settle()
	if node != null:
		tap_node(node)
		await settle()


func test_gear() -> void:
	## The Equipment page (phase 3a/3b): the doll, the hero's own sets, the
	## card's equip, merge and sell, slot filters, and a locked hero.
	const GearS := preload("res://src/gear.gd")
	Meta.wipe()
	Meta.gold = 5000
	Meta.set_character("ranger")
	game._go_title()
	await settle()
	tap_node(game.menu._tabs["gear"])
	await settle()
	var page: Node = game.menu._pages.get_child(0)
	check(game.menu.page == "gear" and page.has_method("rebuild"), "Equipment opens the gear page")
	var slots := 0
	for s: String in GearS.SLOTS:
		slots += 1 if menu_node("Doll").find_child("Slot_" + s, true, false) != null else 0
	check(slots == 4, "a doll of four slots")
	check(menu_node("HeroPortrait") != null, "with the hero in the middle")
	check(menu_node("Set_wayfinder") != null and menu_node("Set_arc") == null, "Ranger's own sets")
	check(Meta.equipped("ranger").size() == 2, "Ranger starts with two pieces on")

	# AIM sends half the drops to one set; tapped again, drops follow the
	# set worn most.
	await gear_tap("Aim_longwatch")
	check(Meta.gear_aim.get("ranger", "") == "longwatch", "AIM aims drops at the set")
	check((menu_node("Aim_longwatch") as Button).text == "AIMED", "and says so")
	check((menu_node("AimNote") as Label).text.contains("Longwatch"), "the note names it")
	await gear_tap("Aim_longwatch")
	check(not Meta.gear_aim.has("ranger"), "tapped again, the aim is cleared")

	# Two spare copies: merge them, wear the result, take it off, sell it.
	var a := Meta.add_gear("longwatch_3", 1)
	var b := Meta.add_gear("longwatch_3", 1)
	Meta.upgrade_levels["power"] = 2
	page.rebuild()
	await settle()
	var arrow: Node = menu_node("Gear_%d" % a).find_child("MergeArrow", true, false)
	check(arrow != null and arrow.can_merge, "a green up arrow: it can merge now")
	await gear_tap("Gear_%d" % a)
	check(page.card.visible and page.uid == a, "a tile opens its card")
	check(
		(menu_node("CardTitle") as Label).text == GearS.item("longwatch_3")["name"], "card names it"
	)
	await fits("gear card")
	check(
		(
			(menu_node("CardMergeGain") as Label).text
			== "Merged to 2-star: " + GearS.item_text("longwatch_3", 2)
		),
		"the card says what a merge gives"
	)
	tap_node(menu_node("EquipButton"))
	await settle()
	check(Meta.gear_slot(a) == "acc1", "EQUIP puts it on")
	check(menu_node("Gear_%d" % a) == null, "what is on leaves the list")
	check(menu_node("Gear_%d" % b) != null, "its spare stays")
	check(menu_node("Slot_acc1").find_child("MergeArrow", true, false) != null, "the doll shows it")
	var gold := Meta.gold
	tap_node(menu_node("MergeButton"))
	await settle()
	check(int(Meta.gear_entry(a)["star"]) == 2 and Meta.gear_entry(b).is_empty(), "MERGE")
	check(Meta.gold == gold - GearS.merge_cost(1), "the merge fee is paid")
	check(Meta.gear_slot(a) == "acc1" and page.uid == a, "the worn copy is kept, card stays")
	check(menu_node("Gear_%d" % b) == null, "the spare is used up")
	check((menu_node("MergeBlocker") as Label).text.contains("Forge level 4"), "next merge waits")
	check(menu_node("SellButton").disabled, "what is on cannot be sold")
	tap_node(menu_node("EquipButton"))
	await settle()
	check(
		Meta.gear_slot(a) == "" and menu_node("Gear_%d" % a) != null, "TAKE OFF: back in the list"
	)
	var c2 := Meta.add_gear("longwatch_3", 2)
	page.rebuild()
	await settle()
	arrow = menu_node("Gear_%d" % a).find_child("MergeArrow", true, false)
	check(arrow != null and not arrow.can_merge, "a grey arrow while the Forge holds it")
	Meta.sell_gear(c2)
	page.rebuild()
	await settle()
	check(
		menu_node("Gear_%d" % a).find_child("MergeArrow", true, false) == null, "no pair, no arrow"
	)
	gold = Meta.gold
	tap_node(menu_node("SellButton"))
	await settle()
	check(not Meta.gear_entry(a).is_empty() and Meta.gold == gold, "a 2-star copy asks first")
	check((menu_node("SellButton") as Button).text.begins_with("SURE?"), "SELL turns to SURE?")
	tap_node(menu_node("SellButton"))
	await settle()
	check(Meta.gear_entry(a).is_empty() and Meta.gold == gold + GearS.sell_price(2), "SELL")
	check(not page.card.visible, "the card closes on a sale")
	var spare := Meta.add_gear("longwatch_4", 1)
	var other := Meta.add_gear("longwatch_4", 1)
	page.open_card(spare)
	await settle()
	gold = Meta.gold
	tap_node(menu_node("SellButton"))
	await settle()
	check(Meta.gear_entry(spare).is_empty(), "a 1-star spare with a twin sells at once")
	page.open_card(other)
	await settle()
	tap_node(menu_node("SellButton"))
	await settle()
	check(not Meta.gear_entry(other).is_empty(), "the last copy asks first")
	tap_node(menu_node("CloseCard"))
	await settle()
	page.open_card(other)
	await settle()
	check((menu_node("SellButton") as Button).text.begins_with("SELL"), "a closed card forgets it")
	Meta.sell_gear(other)
	page.close_card()
	await settle()

	# Hero level: LEVEL UP spends gold, shows the bonus and reaches the Play
	# page's stats.
	gold = Meta.gold
	await gear_tap("LevelUp")
	check(Meta.hero_level("ranger") == 1, "LEVEL UP raises the hero's level")
	check(Meta.gold == gold - Bank.hero_level_cost(0), "for the first level's gold")
	check((menu_node("LevelNumber") as Label).text == "1 / 15", "the page shows level 1")
	check((menu_node("LevelBonus") as Label).text.begins_with("+2% max HP"), "and its bonus")
	check(
		(menu_node("LevelUp") as Button).text == "LEVEL UP  %s" % Bank.fmt(Bank.hero_level_cost(1)),
		"the next level costs more"
	)
	var leveled = RunState.build(
		"ranger",
		Meta.snapshot_levels(),
		Meta.snapshot_unlocks(),
		Meta.snapshot_monuments(),
		Meta.snapshot_gear("ranger"),
		1
	)
	var row: Control = game.menu._stats_row("ranger")
	var shows_hp := false
	for l in row.find_children("*", "Label", true, false):
		shows_hp = shows_hp or (l as Label).text == str(roundi(leveled.max_hp))
	row.free()
	check(shows_hp, "the Play page's stats include the level")
	Meta.hero_levels["ranger"] = 4
	page.rebuild()
	await settle()
	await gear_tap("LevelUp")
	check(Meta.hero_level("ranger") == 5, "level 5")
	check(
		(menu_node("LevelBonus") as Label).text.ends_with("+5 starting balls"),
		"a milestone adds starting balls"
	)
	var purse := Meta.gold
	Meta.gold = 10
	page.rebuild()
	await settle()
	check((menu_node("LevelUp") as Button).disabled, "LEVEL UP waits for gold")
	check((menu_node("LevelBlocker") as Label).text == "Not enough gold", "and says why")
	Meta.gold = purse
	Meta.hero_levels["ranger"] = 15
	page.rebuild()
	await settle()
	check((menu_node("LevelUp") as Button).text == "TOP LEVEL", "level 15 is the top")
	Meta.hero_levels.erase("ranger")
	page.rebuild()
	await settle()

	# A slot filters the list to what fits it and opens what is on it.
	Meta.add_gear("longwatch_1", 1)
	Meta.add_gear("longwatch_2", 1)
	await gear_tap("Slot_weapon")
	check(page.kind == "weapon" and page.card.visible, "a slot filters and opens its item")
	check(menu_node("GearGrid").get_child_count() == 1, "the spare weapon is listed")
	var all_weapons := true
	for tile in menu_node("GearGrid").get_children():
		var uid := int(str(tile.name).trim_prefix("Gear_"))
		all_weapons = all_weapons and GearS.item(Meta.gear_entry(uid)["id"])["kind"] == "weapon"
	check(all_weapons, "only weapons listed")
	tap_node(menu_node("CloseCard"))
	await settle()
	check(not page.card.visible, "X closes the card")
	check(page.handle_back() and page.kind == "", "back clears the filter")
	check(not page.handle_back(), "then leaves the page")

	# Each hero has its own doll; a locked one is shown but cannot wear.
	game.menu._cycle_hero(3)
	await settle()
	page = game.menu._pages.get_child(0)
	check(Meta.selected_character == "blitz", "swap to Blitz")
	check(menu_node("Set_overcharge") != null, "Blitz's sets")
	check(Meta.equipped("blitz").is_empty(), "locked Blitz has no gear")
	var c := Meta.add_gear("spray_1", 1)
	page.rebuild()
	await settle()
	page.open_card(c)
	await settle()
	check(menu_node("EquipButton").disabled, "a locked hero cannot wear gear")
	game.menu._cycle_hero(-3)
	await settle()

	# Results list the gear found.
	game.screens.show_gameover(10, 100, "", [{"id": "wayfinder_3", "star": 1}])
	await settle()
	var found := false
	for l in game.screens.find_children("*", "Label", true, false):
		found = found or (l.is_visible_in_tree() and l.text == "NEW GEAR")
	check(found, "the result screen lists new gear")
	game.screens.hide_all()
	Meta.wipe()
	_finished = true
