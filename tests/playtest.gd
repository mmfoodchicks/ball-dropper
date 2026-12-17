extends "res://tests/playtest_core.gd"
## Main-menu playtest cases (docs/MENU_PLAN.md): the shell and its tabs,
## the gameplay frame, the trail map and the Town. The harness and the
## in-run cases are in tests/playtest_core.gd.

const DecorS := preload("res://src/town_decor.gd")
const TownArtS := preload("res://src/ui/menu/town_art.gd")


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
	## Inside a clipping view (a scroll list, the Town grid): it may extend
	## past the screen by design.
	var p := c.get_parent()
	while p != null and p != game.menu:
		if p is Control and (p as Control).clip_contents:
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

	# CAMP opens the Town; back returns to Play.
	game.menu.open("play")
	await settle()
	tap_node(menu_node("CampButton"))
	await settle()
	check(game.menu.page == "camp", "CAMP opens the Town")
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


func town_point(view: Control, cell: Vector2) -> Vector2:
	## Screen position of a point on the Town's ground, given in cells.
	return view.get_global_rect().position + view.cell_to_screen(cell)


func town_spot_on(view: Control, id: String, cell: Vector2i) -> Vector2:
	## A screen point on a piece, inside the view, that a tap there would
	## pick (pieces in front can cover part of it), or Vector2.INF.
	var origin: Vector2 = view.get_global_rect().position
	var inside := Rect2(Vector2.ZERO, view.size).grow(-30.0)
	for lift in [0.0, 10.0, 20.0, 30.0]:
		for y in [1.0, 0.5, 1.5]:
			for x in [1.0, 0.5, 1.5]:
				var at: Vector2 = view.cell_to_screen(Vector2(cell) + Vector2(x, y))
				at.y -= lift
				if inside.has_point(at) and view.pick_at(at) == id:
					return origin + at
	return Vector2.INF


func test_town() -> void:
	## The Town (docs/MENU_PLAN.md phase 2b-i): build, place, move, upgrade,
	## raise the Lantern; drags pan and never tap; back cancels placement.
	Meta.wipe()
	Meta.gold = 50000
	Meta.materials = 10
	game._go_title()
	game.menu.open("camp")
	await settle()
	var page: Control = game.menu._pages.get_child(0)
	var view: Control = page.view
	var heart: Vector2 = Vector2(TownS.LANTERN_AT) + Vector2(TownS.LANTERN_SIZE) * 0.5
	var on_screen: Vector2 = view.cell_to_screen(heart)
	check(Rect2(Vector2.ZERO, view.size).has_point(on_screen), "the Town opens on the Lantern")
	check(view.pick_at(on_screen) == "lantern", "the Lantern is under its own footprint")
	check(page.build_btn.visible and page.build_btn.text == "BUILD  ·  2", "two buildings to build")

	# BUILD lists what can stand; locked ones show their Lantern level.
	tap_node(page.build_btn)
	await settle()
	check(page.drawer.visible, "BUILD opens the drawer")
	check(
		menu_node("Place_vital") != null and menu_node("Place_rapid") == null,
		"locked not placeable"
	)
	tap_node(menu_node("Place_vital"))
	await settle()
	check(view.ghost_id == "vital" and not page.drawer.visible, "PLACE starts a ghost")
	check(
		menu_node("PlaceOk").visible and menu_node("PlaceCancel").visible,
		"check and cross ride along"
	)

	# Dragging the ghost moves it two tiles; dragging elsewhere pans.
	var start_cell: Vector2i = view.ghost_cell
	var grab: Vector2 = town_point(view, Vector2(start_cell) + Vector2(1, 1))
	var drop: Vector2 = town_point(view, Vector2(start_cell) + Vector2(3, 1))
	press_at(grab, true)
	move_to(grab.lerp(drop, 0.3), grab)
	move_to(drop, grab.lerp(drop, 0.3))
	press_at(drop, false)
	await settle()
	check(view.ghost_cell == start_cell + Vector2i(2, 0), "ghost follows the finger, snapped")
	var cam_before: Vector2 = view.cam
	var empty_spot: Vector2 = view.get_global_rect().position + Vector2(40, 60)
	press_at(empty_spot, true)
	move_to(empty_spot + Vector2(0, 30), empty_spot)
	move_to(empty_spot + Vector2(0, 90), empty_spot + Vector2(0, 30))
	press_at(empty_spot + Vector2(0, 90), false)
	await settle()
	check(view.cam.y < cam_before.y, "a drag off the ghost pans the view")
	check(view.ghost_id == "vital", "panning keeps the ghost")
	# Near the view's edge the check and cross stay inside it.
	var keep_cam: Vector2 = view.cam
	var left_corner: Vector2 = view.cell_to_screen(Vector2(view.ghost_cell) + Vector2(0, 2))
	view.cam.x += left_corner.x - 16.0
	view._clamp_cam()
	await settle()
	for mark_name: String in ["PlaceOk", "PlaceCancel"]:
		var mark: Control = menu_node(mark_name)
		check(
			Rect2(Vector2.ZERO, view.size).encloses(Rect2(mark.position, mark.size)),
			"%s stays in view at the edge" % mark_name
		)
	view.cam = keep_cam
	view._clamp_cam()
	var mid_before: Vector2 = view._mid_cell
	view._on_resized()
	await settle()
	check(view._mid_cell.distance_to(mid_before) < 0.05, "a resize keeps the middle in place")
	var cell: Vector2i = view.ghost_cell
	check(view.ghost_ok, "ghost fits where it stands")
	tap_node(menu_node("PlaceOk"))
	await settle()
	check(TownS.cell_of(Meta.town, "vital") == cell, "check builds it there")
	check(page.card.visible and view.selected == "vital", "the new building is selected")

	# Upgrades cost gold and stop at the Lantern's level.
	var gold_before: int = Meta.gold
	tap_node(menu_node("UpgradeButton"))
	await settle()
	check(Meta.upgrade_level("vital") == 1, "UPGRADE raises the level")
	check(view._flash_id == "vital", "the foundation's first level flashes its new look")
	check(Meta.gold == gold_before - meta_cost_of("vital", 0), "upgrade charged")
	check((menu_node("UpgradeButton") as Button).disabled, "Lantern 1 caps level 1")

	# TURN faces the building the next way round, where it stands.
	check(
		(menu_node("CardLevel") as Label).text.ends_with("faces bottom left"), "card shows facing"
	)
	tap_node(menu_node("TurnButton"))
	await settle()
	check(TownS.turn_of(Meta.town, "vital") == 1, "TURN turns the building")
	check(TownS.cell_of(Meta.town, "vital") == cell, "turning does not move it")
	check((menu_node("CardLevel") as Label).text.ends_with("faces top left"), "the card follows")
	check(view._key_for("vital").ends_with("_1"), "the picture turns too")

	# The Lantern names what it needs, then rises once met.
	view.tapped.emit("lantern")
	await settle()
	check((menu_node("RaiseButton") as Button).disabled, "Lantern blocked without the Forge")
	page.start_place("power")
	await settle()
	check(view.ghost_ok, "the Forge starts on a free spot")
	check(menu_node("PlaceTurn").visible, "the ghost has a turn button")
	tap_node(menu_node("PlaceTurn"))
	tap_node(menu_node("PlaceTurn"))
	await settle()
	check(view.ghost_turn == 2, "the turn button turns the ghost")
	tap_node(menu_node("PlaceOk"))
	await settle()
	check(TownS.turn_of(Meta.town, "power") == 2, "the ghost's facing is built")
	tap_node(menu_node("UpgradeButton"))
	await settle()
	view.tapped.emit("lantern")
	await settle()
	tap_node(menu_node("RaiseButton"))
	await settle()
	check(Meta.lantern_level() == 2, "RAISE THE LANTERN")
	check(page._lantern_chip.text.begins_with("LANTERN  2 / 3"), "Lantern level shown")

	# Moving: a blocked spot cannot be confirmed; cancel leaves it in place.
	var forge: Vector2i = TownS.cell_of(Meta.town, "power")
	page.start_move("vital")
	view.start_ghost("vital", forge)
	await settle()
	check(not view.ghost_ok and (menu_node("PlaceOk") as Button).disabled, "overlap is refused")
	tap_node(menu_node("PlaceCancel"))
	await settle()
	check(TownS.cell_of(Meta.town, "vital") == cell and view.ghost_id == "", "cancel keeps it put")

	# A tap on a building selects it; a drag that starts on it does not.
	page._close_sheets()
	view.center_on(cell, TownS.BUILDING_SIZE)
	await settle()
	var hearth: Vector2 = town_spot_on(view, "vital", cell)
	check(hearth != Vector2.INF, "the Hearth can be tapped somewhere")
	press_at(hearth, true)
	move_to(hearth + Vector2(0, 40), hearth)
	press_at(hearth + Vector2(0, 40), false)
	await settle()
	check(not page.card.visible, "a drag from a building does not select it")
	hearth = town_spot_on(view, "vital", cell)
	tap_node_at(hearth)
	await settle()
	check(page.card.visible and view.selected == "vital", "tap selects a building")

	# Back cancels a placement, then closes the card, then leaves.
	page.start_place("headstart")
	await settle()
	game._back()
	await settle()
	check(view.ghost_id == "" and game.menu.page == "camp", "back cancels placement first")
	view.tapped.emit("vital")
	await settle()
	game._back()
	await settle()
	check(not page.card.visible and game.menu.page == "camp", "back closes the card")
	game._back()
	await settle()
	check(game.menu.page == "play", "back leaves the Town")

	# The Town survives a reload, and the Play page flags work to do.
	Meta.save()
	Meta.load_save()
	check(TownS.cell_of(Meta.town, "vital") == cell and Meta.lantern_level() == 2, "Town saved")
	check(TownS.turn_of(Meta.town, "vital") == 1, "facing saved")
	check(menu_node("CampButton").get_node("Badge").visible, "CAMP badge: buildings to place")
	Meta.wipe()
	_finished = true


func tap_node_at(point: Vector2) -> void:
	press_at(point, true)
	press_at(point, false)


func tap_listed(node_name: String) -> void:
	## Tap a button in a scrolling list, scrolled into view first.
	var node := menu_node(node_name)
	check(node != null, node_name + " is listed")
	if node == null:
		return
	var p := node.get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	if p != null:
		(p as ScrollContainer).ensure_control_visible(node)
		await settle()
	tap_node(node)
	await settle()


func decor_of(kind: String) -> Array:
	var out := []
	for d: Dictionary in Meta.town["decor"]:
		if d["id"] == kind:
			out.append(d)
	return out


func drag_ghost(view: Control) -> Vector2i:
	## Drag the ghost a couple of cells to a free spot; returns where it went.
	var size: Vector2i = view.ghost_size()
	var from: Vector2i = view.ghost_cell
	var to := from
	for step: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]:
		if TownS.fits_rect(Meta.town, Rect2i(from + step, size), view.ghost_skip):
			to = from + step
			break
	var half := Vector2(size) * 0.5
	var grab: Vector2 = town_point(view, Vector2(from) + half)
	var drop: Vector2 = town_point(view, Vector2(to) + half)
	press_at(grab, true)
	move_to(grab.lerp(drop, 0.3), grab)
	move_to(drop, grab.lerp(drop, 0.3))
	press_at(drop, false)
	await settle()
	return to


func test_decor() -> void:
	## Decorations (docs/MENU_PLAN.md, revision 4): the Decor tab, ornaments
	## bought and placed (and another), flags, the ornament card, statues.
	Meta.wipe()
	Meta.gold = 5000
	Meta.town["lantern"] = 2
	Meta.deeds = {"waves": 40}
	game._go_title()
	game.menu.open("camp")
	await settle()
	var page: Control = game.menu._pages.get_child(0)
	var view: Control = page.view
	var hint: Label = menu_node("TownHint")
	var ready: int = page._unbuilt().size() + 1
	check(page.build_btn.text == "BUILD  ·  %d" % ready, "an earned statue counts on BUILD")
	tap_node(page.build_btn)
	await settle()
	tap_node(menu_node("Tab_decor"))
	await settle()
	check((menu_node("GlowLine") as Label).text.begins_with("Glow 0 / 4"), "the drawer shows Glow")
	check(menu_node("Place_bulwark") != null, "the earned Bulwark Statue can be placed")
	check(menu_node("Place_mage") == null, "the Mage Statue waits for Lantern 3")
	check(menu_node("Place_fountain") == null, "the fountain waits for Lantern 5")
	check((menu_node("Tab_roads") as Button).disabled, "roads come later")

	# Buy a shrub; the ghost stays for another, priced afresh, until the cross.
	await tap_listed("Place_shrub")
	check(view.ghost_id == "shrub" and view.ghost_ok, "a shrub ghost on a free cell")
	check(not menu_node("PlaceTurn").visible, "a shrub has no turn button")
	check(hint.text.contains("80 gold"), "the hint names the price: " + hint.text)
	var first: Vector2i = view.ghost_cell
	tap_node(menu_node("PlaceOk"))
	await settle()
	check(Meta.gold == 4920 and decor_of("shrub").size() == 1, "check buys and places it")
	check(view.ghost_id == "shrub" and view.ghost_cell != first, "place another: the ghost stays")
	check(view.ghost_ok and hint.text.contains("92 gold"), "on a free cell, priced afresh")
	tap_node(menu_node("PlaceOk"))
	await settle()
	check(Meta.gold == 4828 and decor_of("shrub").size() == 2, "a second shrub")
	tap_node(menu_node("PlaceCancel"))
	await settle()
	check(view.ghost_id == "" and Meta.gold == 4828, "the cross ends it, nothing charged")

	# Flags: the picker lists every banner, then every country; a flag turns
	# only between its two front-facing ways.
	tap_node(page.build_btn)
	await settle()
	check(menu_node("GlowLine") != null, "the drawer reopens on the Decor tab")
	await tap_listed("Place_flag")
	var grid: Control = menu_node("FlagGrid")
	var banners: Control = menu_node("BannerGrid")
	check(
		(
			grid != null
			and banners != null
			and grid.get_child_count() + banners.get_child_count() == TownArtS.FLAG_NAMES.size()
		),
		"every flag listed"
	)
	check(
		(
			banners != null
			and banners.get_child(0).name == "Flag_town"
			and banners.has_node("Flag_wolf")
		),
		"banners first: the Town's, then animals"
	)
	check(grid != null and not grid.has_node("Flag_pizza"), "no silly banner among the countries")
	await tap_listed("Flag_ca")
	check(view.ghost_id == "flag" and view.ghost_variant == "ca", "a Canadian flag ghost")
	check(menu_node("PlaceTurn").visible, "a flag turns")
	tap_node(menu_node("PlaceTurn"))
	await settle()
	check(view.ghost_turn == 3, "to its other front-facing way")
	tap_node(menu_node("PlaceOk"))
	await settle()
	tap_node(menu_node("PlaceCancel"))
	await settle()
	var flags := decor_of("flag")
	check(flags.size() == 1 and flags[0]["v"] == "ca", "the flag stands")
	check(flags.size() == 1 and int(flags[0]["turn"]) == 3, "facing as set")
	check(Meta.gold == 4828 - 120, "a flag costs 120")

	# The ornament card: TURN, then STORE; a stored flag is placed for free.
	var flag_uid: int = int(flags[0]["uid"]) if flags.size() == 1 else -1
	view.tapped.emit(DecorS.decor_key(flag_uid))
	await settle()
	var sub: Label = menu_node("CardLevel")
	check(page.card.visible and sub.text.begins_with("Flag  ·  +1 Glow"), "the flag's card")
	check((menu_node("CardTitle") as Label).text == "CANADA", "the card names the country")
	tap_node(menu_node("TurnButton"))
	await settle()
	check(int(TownS.decor_entry(Meta.town, flag_uid)["turn"]) == 0, "TURN turns the flag")
	tap_node(menu_node("StoreButton"))
	await settle()
	check(decor_of("flag").is_empty() and not page.card.visible, "STORE takes it off the grid")
	check(int(Meta.town["stock"].get("flag:ca", 0)) == 1, "and keeps it")
	page.open_drawer("decor")
	await settle()
	await tap_listed("Place_flag")
	await tap_listed("Flag_ca")
	check(hint.text.contains("stored"), "the hint says a stored one is free")
	var gold_before: int = Meta.gold
	tap_node(menu_node("PlaceOk"))
	await settle()
	check(Meta.gold == gold_before and Meta.town["stock"].is_empty(), "a stored flag is free")
	tap_node(menu_node("PlaceCancel"))
	await settle()

	# MOVE carries an ornament to a new cell; a shrub's card has no TURN.
	var shrub: Dictionary = decor_of("shrub")[0]
	var skey := DecorS.decor_key(int(shrub["uid"]))
	view.tapped.emit(skey)
	await settle()
	check(menu_node("TurnButton") == null, "a shrub's card has no TURN")
	tap_node(menu_node("MoveButton"))
	await settle()
	check(view.ghost_id == "shrub" and view.ghost_ok, "MOVE lifts the shrub where it stands")
	var to: Vector2i = await drag_ghost(view)
	check(view.ghost_cell == to and view.ghost_ok, "the ghost follows the drag")
	tap_node(menu_node("PlaceOk"))
	await settle()
	var moved := TownS.decor_entry(Meta.town, int(shrub["uid"]))
	check(Vector2i(int(moved["x"]), int(moved["y"])) == to, "the shrub moved")
	check(decor_of("shrub").size() == 2 and Meta.gold == gold_before, "a move is free")

	# Statues: the earned Bulwark stands at level 1, then RAISE spends gold.
	page.open_drawer("decor")
	await settle()
	await tap_listed("Place_bulwark")
	check(view.ghost_id == "bulwark" and view.ghost_ok, "an earned statue's ghost")
	tap_node(menu_node("PlaceOk"))
	await settle()
	check(DecorS.monument_level(Meta.town, "bulwark") == 1, "the statue stands at level 1")
	check(page.card.visible and view.selected == "bulwark", "and shows its card")
	check((menu_node("DeedText") as Label).text == "Waves cleared  40  /  90", "the deed and mark")
	check(view.ready_ids.has("bulwark"), "a ready dot: deeds and gold are there")
	var purse: int = Meta.gold
	Meta.gold = 100
	page.show_monument("bulwark")
	await settle()
	check(not view.ready_ids.has("bulwark"), "no dot while the gold is short")
	check((menu_node("RaiseStatue") as Button).disabled, "and RAISE waits for it")
	Meta.gold = purse
	page.show_monument("bulwark")
	await settle()
	gold_before = Meta.gold
	tap_node(menu_node("RaiseStatue"))
	await settle()
	check(DecorS.monument_level(Meta.town, "bulwark") == 2, "RAISE lifts it to level 2")
	check(Meta.gold == gold_before - 400, "for 400 gold")
	check((menu_node("CardEffect") as Label).text == "Now: 6% less damage taken", "its effect")
	check((menu_node("RaiseStatue") as Button).disabled, "level 3 waits for more waves")
	check((menu_node("CardNote") as Label).text.begins_with("Next level at 90"), "and says so")
	check(not view.ready_ids.has("bulwark"), "no dot while it waits")
	check(page.build_btn.text == "BUILD  ·  %d" % (ready - 1), "the statue left the count")

	# The Play page shows the statue in the hero's stats; it all survives a
	# reload.
	page._close_sheets()
	game._back()
	await settle()
	var statues: Label = menu_node("Statue_bulwark")
	check(statues != null and statues.text == "−6% damage taken", "Play shows the statue")
	check(menu_node("Statue_mage") == null, "and only standing ones")
	Meta.save()
	Meta.load_save()
	check(decor_of("shrub").size() == 2 and decor_of("flag").size() == 1, "decor saved")
	check(DecorS.monument_level(Meta.town, "bulwark") == 2, "statue level saved")
	check(int(Meta.deeds.get("waves", 0)) == 40, "deeds saved")
	check(int(Meta.town["bought"].get("shrub", 0)) == 2, "copies bought saved")
	Meta.wipe()
	_finished = true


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
