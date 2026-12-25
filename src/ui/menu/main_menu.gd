extends Control
## The main menu: a top resource bar, the current page, and a bottom tab bar
## (Store, Equipment, Play, Alliance, Settings), themed "the Lantern at
## night". Play is the default page. Map and Camp open from Play as pages
## of their own. See docs/MENU_PLAN.md.
##
## Phase 1 of the plan: Store, Camp and Map keep today's functions (hero and
## feature unlocks, the permanent upgrades, the story) in the new theme
## until their own phases replace them. Equipment and Alliance are stubs.

signal start_requested(character_id: String, mega: bool)

const BalanceS := preload("res://src/balance.gd")
const StoryS := preload("res://src/story.gd")
const DawnS := preload("res://src/dawnlight.gd")
const RunStateS := preload("res://src/run_state.gd")
const DecorS := preload("res://src/town_decor.gd")
const TownArtS := preload("res://src/ui/menu/town_art.gd")
const TOWN_ATLAS := preload("res://assets/town/town_atlas.png")
const HeroDisplayS := preload("res://src/ui/menu/hero_display.gd")
const TabButtonS := preload("res://src/ui/menu/tab_button.gd")
const TextsS := preload("res://src/ui/menu/menu_texts.gd")
const MapPageS := preload("res://src/ui/menu/map_page.gd")
const TownPageS := preload("res://src/ui/menu/town_page.gd")
const GearPageS := preload("res://src/ui/menu/gear_page.gd")
const TownS := preload("res://src/town.gd")

const TABS := [
	["store", "STORE", "tab_store"],
	["gear", "GEAR", "tab_gear"],
	["play", "PLAY", ""],
	["alliance", "ALLIANCE", "tab_alliance"],
	["settings", "SETTINGS", "tab_settings"],
]
const TAB_H := 80.0
const BAR_H := 56.0
## How far the raised PLAY orb pokes above the tab bar; pages stop above it.
const ORB_OVERHANG := 26.0

var page := "play"
var _tab_for_page := {
	"map": "play",
	"camp": "play",
	"guide": "settings",
	"privacy": "settings",
	"terms": "settings",
	"credits": "settings",
}
var _insets := Rect2()

var _backdrop: Backdrop
var _scrim: ColorRect
var _top: PanelContainer
var _gold_label: Label
var _shard_label: Label
var _ring_label: Label
var _pages: Control
var _tabbar: Control
var _tabs := {}
var _modal: Control
var _reset_armed := false


func _ready() -> void:
	theme = UiTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backdrop = Backdrop.new()
	add_child(_backdrop)
	# Text-heavy pages dim the sky so the sun never sits behind words.
	_scrim = ColorRect.new()
	_scrim.color = Color(0.03, 0.025, 0.06, 0.55)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scrim)

	_pages = Control.new()
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pages)

	_build_top_bar()
	_build_tab_bar()

	_modal = Control.new()
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.visible = false
	add_child(_modal)

	resized.connect(_layout)
	_layout()
	open("play")


func set_insets(insets: Rect2) -> void:
	_insets = insets
	_layout()


func _layout() -> void:
	var w := size.x
	var top_h := BAR_H + _insets.position.y
	var bottom_h := TAB_H + _insets.size.y
	_top.position = Vector2(-12, -12)
	_top.size = Vector2(w + 24, top_h + 12)
	_top.get_child(0).add_theme_constant_override("margin_top", int(_insets.position.y) + 12)
	_tabbar.position = Vector2(0, size.y - bottom_h)
	_tabbar.size = Vector2(w, bottom_h)
	_pages.position = Vector2(_insets.position.x, top_h)
	_pages.size = Vector2(
		w - _insets.position.x - _insets.size.x, size.y - top_h - bottom_h - ORB_OVERHANG
	)


# ---------------------------------------------------------------- shell


func _build_top_bar() -> void:
	_top = UiTheme.panel("BarPanel")
	add_child(_top)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 2)
	_top.add_child(margin)
	var row := UiTheme.hbox(6)
	margin.add_child(row)
	_gold_label = _currency(row, "gold", UiTheme.AMBER)
	row.add_child(UiTheme.spacer(0, 10))
	_shard_label = _currency(row, "shard", UiTheme.SHARD)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(fill)
	_ring_label = UiTheme.label("", 13, UiTheme.CREAM, true)
	_ring_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_ring_label)


func _currency(row: HBoxContainer, icon_name: String, col: Color) -> Label:
	## A currency readout; tapping it opens the Store.
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(92, 40)
	b.pressed.connect(open.bind("store"))
	row.add_child(b)
	var inner := UiTheme.hbox(6)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(inner)
	inner.add_child(UiTheme.icon(icon_name, 26))
	var l := UiTheme.label("0", 17, col)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(l)
	return l


func _build_tab_bar() -> void:
	_tabbar = Control.new()
	_tabbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tabbar)
	var bg := UiTheme.panel("BarPanel")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = -12
	bg.offset_right = 12
	bg.offset_bottom = 14
	_tabbar.add_child(bg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_bottom = TAB_H
	_tabbar.add_child(row)
	for t: Array in TABS:
		var b: Control = TabButtonS.new()
		b.key = t[0]
		b.text_label = t[1]
		b.icon_name = t[2]
		b.locked = t[0] == "alliance"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, TAB_H)
		b.pressed.connect(open.bind(t[0]))
		row.add_child(b)
		_tabs[t[0]] = b


func refresh() -> void:
	## Rebuild the current page and the bars from Meta.
	open(page)


func open(page_name: String) -> void:
	page = page_name
	_close_modal()
	if page_name != "settings":
		_reset_armed = false
	_refresh_bars()
	var tab: String = _tab_for_page.get(page_name, page_name)
	for key: String in _tabs:
		_tabs[key].active = key == tab
	_tabs["store"].badge = _store_affordable()
	_scrim.visible = page_name != "play"
	for child in _pages.get_children():
		_pages.remove_child(child)
		child.queue_free()
	var body: Control
	match page_name:
		"store":
			body = _store_page()
		"gear":
			body = _gear_page()
		"alliance":
			body = _alliance_page()
		"settings":
			body = _settings_page()
		"map":
			body = _map_page()
		"camp":
			body = _camp_page()
		"guide", "privacy", "terms", "credits":
			body = _text_page(page_name)
		_:
			page = "play"
			body = _play_page()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages.add_child(body)


func _refresh_bars() -> void:
	_gold_label.text = BalanceS.fmt(Meta.gold)
	_shard_label.text = str(Meta.materials)
	_ring_label.text = "RING %d  ·  %s" % [Meta.area, StoryS.area_info(Meta.area)["name"]]


func _store_affordable() -> bool:
	for def: Dictionary in BalanceS.META_UNLOCKS:
		if not Meta.has_unlock(str(def["id"])) and Meta.materials >= int(def["cost"]):
			return true
	return false


func _camp_affordable() -> bool:
	## Something to do in the Town: raise the Lantern, upgrade, or build.
	if Meta.lantern_blocker() == "":
		return true
	for b: Dictionary in TownS.BUILDINGS:
		var id: String = b["id"]
		if not TownS.unlocked(id, Meta.lantern_level()):
			continue
		if not TownS.is_placed(Meta.town, id):
			return true
		if TownS.upgrade_blocker(id, Meta.town, Meta.upgrade_levels, Meta.gold) == "":
			return true
	return false


func _margin(child: Control, h := 16, top := 10, bottom := 12) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", h)
	m.add_theme_constant_override("margin_right", h)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(child)
	return m


func _expand() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ---------------------------------------------------------------- play


func _play_page() -> Control:
	var hero := Meta.selected_character
	var cfg: Dictionary = BalanceS.CHARACTERS[hero]
	var available := Meta.character_available(hero)
	var col := UiTheme.vbox(0)

	# The title stands over the backdrop's cracked sun: nothing covers it.
	var game_name := str(ProjectSettings.get_setting("application/config/name"))
	var title := UiTheme.center_label(game_name.to_upper(), 34, UiTheme.AMBER, true)
	title.name = "GameTitle"
	col.add_child(title)
	col.add_child(_expand())

	col.add_child(_stage(hero, available))
	col.add_child(UiTheme.spacer(6))

	var card := UiTheme.panel()
	card.name = "HeroCard"
	var info := UiTheme.vbox(4)
	card.add_child(info)
	info.add_child(UiTheme.center_label(cfg["name"], 28, BalanceS.HERO_COLORS[hero], true))
	info.add_child(UiTheme.center_label(cfg["blurb"], 13, UiTheme.SOFT))
	info.add_child(_stats_row(hero))
	var motive := UiTheme.center_label(StoryS.motive(hero).replace("\n", " "), 12, UiTheme.SOFT)
	motive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(motive)
	col.add_child(card)
	col.add_child(_expand())

	var chip_row := CenterContainer.new()
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_row.add_child(_ring_chip())
	col.add_child(chip_row)
	col.add_child(UiTheme.spacer(6))

	var goal := StoryS.objective(Meta.area, Meta.area_wins).split("\n")[0]
	if Meta.mega_unlocked():
		goal = "%s waits: take the MEGA RUN" % StoryS.MEGA_BOSS
	var objective := UiTheme.center_label(goal, 15, UiTheme.AMBER, true)
	objective.name = "Objective"
	col.add_child(objective)
	col.add_child(UiTheme.spacer(8))

	var row := UiTheme.hbox(10)
	col.add_child(row)
	if available:
		var play := UiTheme.button("PLAY", "PrimaryButton", 36)
		play.name = "PlayButton"
		play.custom_minimum_size = Vector2(0, 84)
		play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play.pressed.connect(func() -> void: start_requested.emit(hero, false))
		row.add_child(play)
		if Meta.mega_unlocked():
			var mega := UiTheme.button("MEGA", "MegaButton", 22)
			mega.name = "MegaButton"
			mega.custom_minimum_size = Vector2(124, 84)
			mega.pressed.connect(_confirm_mega.bind(hero))
			row.add_child(mega)
	else:
		var cost := 0
		for item: Dictionary in BalanceS.META_UNLOCKS:
			if item["id"] == cfg["unlock"]:
				cost = int(item["cost"])
		var get_btn := UiTheme.button("UNLOCK  ·  %d SHARDS" % cost, "PrimaryButton", 20)
		get_btn.custom_minimum_size = Vector2(0, 84)
		get_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		get_btn.pressed.connect(open.bind("store"))
		row.add_child(get_btn)
	return _margin(col, 16, 6, 14)


func _ring_chip() -> Button:
	var b := Button.new()
	b.name = "RingChip"
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, UiTheme.frame("panel_chip", 14, 8))
	b.custom_minimum_size = Vector2(260, 50)
	b.pressed.connect(open.bind("map"))
	var row := UiTheme.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	b.add_child(row)
	row.add_child(UiTheme.icon("map", 26))
	var text := UiTheme.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiTheme.center_label("THE TRAIL", 15, UiTheme.CREAM, true))
	var found := StoryS.memories_found(Meta.area, Meta.area_wins)
	var wins := mini(Meta.area_wins, BalanceS.MEGA_UNLOCK_WINS)
	var sub := "Warden %d / %d   ·   %s" % [wins, BalanceS.MEGA_UNLOCK_WINS, _memories_text(found)]
	if Meta.mega_unlocked():
		sub = "The Eclipse waits   ·   %s" % _memories_text(found)
	text.add_child(UiTheme.center_label(sub, 11, UiTheme.SOFT))
	return b


static func _memories_text(found: int) -> String:
	## No total: it would reveal how far the trail goes.
	if found <= 0:
		return "no memories yet"
	return "1 memory" if found == 1 else "%d memories" % found


func _stage(hero: String, available: bool) -> Control:
	var stage := Control.new()
	stage.name = "Stage"
	stage.custom_minimum_size = Vector2(0, 250)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var display: Control = HeroDisplayS.new()
	display.hero_id = hero
	display.locked = not available
	stage.add_child(display)
	var map_btn := _side_button("map", "MAP", "map")
	var camp_btn := _side_button("camp", "CAMP", "camp")
	camp_btn.get_node("Badge").visible = _camp_affordable()
	stage.add_child(map_btn)
	stage.add_child(camp_btn)
	var prev := _round_arrow(true)
	var next := _round_arrow(false)
	prev.pressed.connect(_cycle_hero.bind(-1))
	next.pressed.connect(_cycle_hero.bind(1))
	stage.add_child(prev)
	stage.add_child(next)
	if not available:
		var lock := UiTheme.icon("padlock", 44)
		lock.name = "Lock"
		stage.add_child(lock)
	var place := func() -> void:
		var w := stage.size.x
		display.size = Vector2(240, 236)
		display.position = Vector2((w - 240) * 0.5, stage.size.y - 240)
		map_btn.position = Vector2(4, 6)
		camp_btn.position = Vector2(w - 76, 6)
		prev.position = Vector2(8, 150)
		next.position = Vector2(w - 52, 150)
		if stage.has_node("Lock"):
			stage.get_node("Lock").position = Vector2(w * 0.5 - 22, 110)
	stage.resized.connect(place)
	place.call()
	return stage


func _side_button(key: String, text: String, icon_name: String) -> Button:
	var b := Button.new()
	b.name = key.capitalize() + "Button"
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(72, 82)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, UiTheme.frame("panel_chip", 14, 6))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, UiTheme.frame("panel_inset", 10, 6))
	b.pressed.connect(open.bind(key))
	var col := UiTheme.vbox(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(col)
	var ic := UiTheme.icon(icon_name, 38)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ic)
	col.add_child(UiTheme.center_label(text, 13, UiTheme.CREAM, true))
	var dot := UiTheme.badge()
	dot.name = "Badge"
	dot.position = Vector2(60, -4)
	dot.visible = false
	b.add_child(dot)
	return b


func _round_arrow(left: bool) -> Button:
	var b := Button.new()
	b.name = "PrevHero" if left else "NextHero"
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(44, 44)
	var round_box := FrameBox.make(UiTheme.tex("round"), 22, 0)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, round_box)
	var arrow := Arrow.new()
	arrow.left = left
	arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(arrow)
	b.pressed.connect(func() -> void: Sfx.play("button", 0.05, -8.0))
	return b


func _stats_row(hero: String) -> Control:
	## The hero's real starting stats: buildings, statues, its level and
	## gear included.
	var run = RunStateS.build(
		hero,
		Meta.snapshot_levels(),
		Meta.snapshot_unlocks(),
		Meta.snapshot_monuments(),
		Meta.snapshot_gear(hero),
		Meta.hero_level(hero)
	)
	var row := UiTheme.hbox(4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var stats := [
		["stat_hp", str(roundi(run.max_hp)), "HP"],
		["stat_dmg", str(snappedf(run.dmg, 0.1)), "DMG"],
		["stat_rate", "%.1f/s" % run.fire_rate, "RATE"],
		["stat_speed", str(roundi(run.move_speed)), "SPEED"],
	]
	for s: Array in stats:
		var cell := UiTheme.vbox(0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := UiTheme.hbox(4)
		top.alignment = BoxContainer.ALIGNMENT_CENTER
		top.add_child(UiTheme.icon(s[0], 18))
		top.add_child(UiTheme.label(s[1], 15))
		cell.add_child(top)
		cell.add_child(UiTheme.center_label(s[2], 10, UiTheme.MUTED))
		row.add_child(cell)
	# The Town's statues, so their reward shows where the hero is chosen:
	# a chip each, with the statue's own sprite and its effect in short.
	var levels := Meta.snapshot_monuments()
	if DecorS.statues_text(levels) == "":
		return row
	var box := UiTheme.vbox(4)
	box.add_child(row)
	var grid := GridContainer.new()
	grid.name = "StatueBonuses"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for m: Dictionary in DecorS.MONUMENTS:
		var lvl := int(levels.get(m["id"], 0))
		if lvl > 0:
			grid.add_child(_statue_chip(m["id"], lvl))
	return box


func _statue_chip(id: String, lvl: int) -> Control:
	var chip := UiTheme.hbox(4)
	var tex := AtlasTexture.new()
	tex.atlas = TOWN_ATLAS
	tex.region = Rect2(TownArtS.PIECES["%s_%d_0" % [id, DecorS.monument_look(lvl)]][0])
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(18, 20)
	chip.add_child(icon)
	var label := UiTheme.label(DecorS.short_text(id, lvl), 11, UiTheme.CREAM)
	label.name = "Statue_" + id
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(label)
	return chip


func _cycle_hero(step: int) -> void:
	var ids: Array = BalanceS.CHARACTERS.keys()
	var i := ids.find(Meta.selected_character)
	var next: String = ids[posmod(i + step, ids.size())]
	_select_hero(next)
	refresh()


func _select_hero(hero: String) -> void:
	## Locked heroes can be previewed; Meta only stores playable ones.
	if Meta.character_available(hero):
		Meta.set_character(hero)
	else:
		Meta.selected_character = hero


func _confirm_mega(hero: String) -> void:
	var body := UiTheme.vbox(8)
	body.add_child(UiTheme.center_label("MEGA RUN", 28, Color("cdb9ff"), true))
	body.add_child(
		UiTheme.center_label(
			"%d waves, then %s" % [BalanceS.MEGA_WAVE_COUNT, StoryS.MEGA_BOSS], 14, UiTheme.SOFT
		)
	)
	body.add_child(UiTheme.center_label(StoryS.toll(Meta.area), 13, UiTheme.AMBER))
	body.add_child(
		UiTheme.center_label(
			"GOLD  %s       SHARDS  %d" % [BalanceS.fmt(Meta.gold), Meta.materials],
			14,
			UiTheme.CREAM
		)
	)
	# The Lantern can still rise in this ring: say what it needs.
	var nudge := TownS.lantern_nudge(
		Meta.lantern_level(),
		Meta.area,
		Meta.upgrade_levels,
		Meta.area_wins,
		Meta.gold,
		Meta.materials
	)
	for i in nudge.size():
		var line := UiTheme.center_label(nudge[i], 12, UiTheme.AMBER if i == 0 else UiTheme.SOFT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(line)
	var dawn: Array = DawnS.panel_lines(Meta.dawnlight)
	for i in dawn.size():
		var lit := dawn.size() > 1 and i == 0
		var col: Color = UiTheme.CREAM if lit else UiTheme.SOFT
		body.add_child(UiTheme.center_label(dawn[i], 16 if lit else 12, col))
	var go := UiTheme.button("START MEGA RUN", "MegaButton", 19)
	go.custom_minimum_size.y = 56
	go.pressed.connect(func() -> void: start_requested.emit(hero, true))
	body.add_child(go)
	var back := UiTheme.button("BACK", "", 16)
	back.pressed.connect(_close_modal)
	body.add_child(back)
	_show_modal(body)


# ---------------------------------------------------------------- pages


func _page(title: String, back_to := "") -> Array:
	## A titled scrolling page. Returns [root, list].
	var col := UiTheme.vbox(8)
	var head := UiTheme.hbox(8)
	col.add_child(head)
	if back_to != "":
		var back := UiTheme.button("◂  BACK", "", 14)
		back.name = "BackButton"
		back.custom_minimum_size = Vector2(96, 40)
		back.pressed.connect(open.bind(back_to))
		head.add_child(back)
	var t := UiTheme.label(title, 24, UiTheme.CREAM, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER if back_to == "" else HORIZONTAL_ALIGNMENT_LEFT
	)
	head.add_child(t)
	if back_to != "":
		head.add_child(UiTheme.spacer(0, 24))
	var scroll := DragScroll.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var list := UiTheme.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return [_margin(col, 14, 12, 10), list]


func _section(list: VBoxContainer, title: String) -> VBoxContainer:
	list.add_child(UiTheme.spacer(2))
	list.add_child(UiTheme.label(title, 15, UiTheme.AMBER, true))
	var p := UiTheme.panel("PlainPanel")
	list.add_child(p)
	var box := UiTheme.vbox(10)
	p.add_child(box)
	return box


func _note(text: String, size := 13, col := UiTheme.SOFT) -> Label:
	var l := UiTheme.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


func _row(icon_name: String, title: String, sub: String, right: Control) -> HBoxContainer:
	var row := UiTheme.hbox(10)
	if icon_name != "":
		var ic := UiTheme.icon(icon_name, 34)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
	var text := UiTheme.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(UiTheme.label(title, 15, UiTheme.CREAM))
	if sub != "":
		text.add_child(_note(sub, 12))
	row.add_child(text)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(right)
	return row


# Store ---------------------------------------------------------------


func _store_page() -> Control:
	var parts := _page("STORE")
	var list: VBoxContainer = parts[1]
	var heroes := _section(list, "HEROES")
	var features := _section(list, "FEATURES")
	for def: Dictionary in BalanceS.META_UNLOCKS:
		var id := str(def["id"])
		var owned := Meta.has_unlock(id)
		var cost := int(def["cost"])
		var buy: Button
		if owned:
			buy = UiTheme.button("OWNED", "", 14)
			buy.disabled = true
		else:
			buy = UiTheme.button("%d SHARDS" % cost, "PrimaryButton", 14)
			buy.disabled = Meta.materials < cost
			buy.pressed.connect(_buy_unlock.bind(id))
		buy.custom_minimum_size = Vector2(118, 46)
		if id.begins_with("char_"):
			var hero := id.trim_prefix("char_")
			var row := _row("", str(def["name"]).trim_prefix("Unlock "), str(def["desc"]), buy)
			row.add_child(_portrait(hero), false)
			row.move_child(row.get_child(row.get_child_count() - 1), 0)
			heroes.add_child(row)
		else:
			features.add_child(_row("info", str(def["name"]), str(def["desc"]), buy))
	var gear := _section(list, "GEAR")
	gear.add_child(_note("Daily gear arrives in a later update. Gear drops from runs now."))
	list.add_child(
		_note("Shards come from Warden kills. No real-money purchases.", 11, UiTheme.MUTED)
	)
	return parts[0]


func _portrait(hero: String) -> Control:
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/sprites/anim_%s.png" % hero)
	atlas.region = Rect2(0, 0, 40, 40)
	var r := TextureRect.new()
	r.texture = atlas
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(56, 56)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _buy_unlock(id: String) -> void:
	if Meta.buy_unlock(id):
		Sfx.play("upgrade")
		if id.begins_with("char_"):
			Meta.set_character(id.trim_prefix("char_"))
	refresh()


# Camp: the Town (src/ui/menu/town_page.gd) ------------------------------


func _camp_page() -> Control:
	var town: Control = TownPageS.new()
	town.back_requested.connect(open.bind("play"))
	town.changed.connect(_refresh_bars)
	return town


func page_back() -> bool:
	## Lets the current page handle Android back first (the Town cancels a
	## placement or closes its card before leaving).
	var body: Node = _pages.get_child(0) if _pages.get_child_count() > 0 else null
	return body != null and body.has_method("handle_back") and body.handle_back()


# Map: the trail (src/ui/menu/map_page.gd) -------------------------------


func _map_page() -> Control:
	var map: Control = MapPageS.new()
	map.back_requested.connect(open.bind("play"))
	return map


# Equipment: the doll, sets and gear (src/ui/menu/gear_page.gd) ----------


func _gear_page() -> Control:
	var gear: Control = GearPageS.new()
	gear.make_arrow = _round_arrow
	gear.cycle_requested.connect(_cycle_hero)
	gear.changed.connect(_refresh_bars)
	return gear


# Alliance (locked) -------------------------------------------------------


func _alliance_page() -> Control:
	var col := UiTheme.vbox(12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var p := UiTheme.panel()
	var box := UiTheme.vbox(10)
	p.add_child(box)
	var ic := UiTheme.icon("tab_alliance", 72)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ic)
	box.add_child(UiTheme.center_label("ALLIANCE", 26, UiTheme.CREAM, true))
	var lock := UiTheme.hbox(6)
	lock.alignment = BoxContainer.ALIGNMENT_CENTER
	lock.add_child(UiTheme.icon("padlock", 20))
	lock.add_child(UiTheme.label("Not built yet", 15, UiTheme.AMBER))
	box.add_child(lock)
	var n := _note("Banding together with other Wicks comes in a later update.", 13)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(n)
	col.add_child(p)
	return _margin(col, 24, 12, 12)


# Settings ----------------------------------------------------------------


func _settings_page() -> Control:
	var parts := _page("SETTINGS")
	var list: VBoxContainer = parts[1]

	var acct := _section(list, "ACCOUNT")
	for provider in ["Google Play Games", "Facebook"]:
		var b := UiTheme.button("SIGN IN", "", 13)
		b.disabled = true
		b.custom_minimum_size = Vector2(96, 40)
		acct.add_child(_row("account", provider, "Not available in this build", b))
	acct.add_child(_note("Your progress is saved on this device.", 12, UiTheme.MUTED))

	var audio := _section(list, "AUDIO")
	audio.add_child(_slider_row("music", "Music", "music"))
	audio.add_child(_slider_row("sfx", "Sound effects", "sfx"))

	var feel := _section(list, "HAPTICS")
	var toggle := UiToggle.new()
	toggle.name = "HapticsToggle"
	toggle.on = bool(Meta.settings.get("haptics", true))
	toggle.toggled.connect(func(on: bool) -> void: Meta.set_setting("haptics", on))
	feel.add_child(
		_row("haptics", "Vibration", "On hits taken, elite kills and Sieve gates", toggle)
	)

	var help := _section(list, "HELP")
	for item: Array in [["help", "How to play", "guide"], ["story", "The story so far", "map"]]:
		var b := UiTheme.button("OPEN", "", 13)
		b.custom_minimum_size = Vector2(84, 40)
		b.pressed.connect(open.bind(item[2]))
		help.add_child(_row(item[0], item[1], "", b))

	var records := _section(list, "RECORDS")
	records.add_child(
		_note(
			(
				"Best wave %d   ·   Runs %d   ·   Wins %d"
				% [Meta.best_wave, Meta.runs_played, Meta.runs_won]
			),
			13,
			UiTheme.CREAM
		)
	)
	var copy := UiTheme.button("COPY", "", 13)
	copy.name = "CopyRunLog"
	copy.custom_minimum_size = Vector2(84, 40)
	copy.disabled = Meta.run_log.is_empty()
	copy.pressed.connect(
		func() -> void:
			DisplayServer.clipboard_set(Meta.run_log_text())
			copy.text = "COPIED"
	)
	records.add_child(
		_row(
			"",
			"Run log",
			"%d runs on this device · copy to send to the developer" % Meta.run_log.size(),
			copy
		)
	)

	var legal := _section(list, "LEGAL")
	for item: Array in [["privacy", "Privacy"], ["terms", "Terms"], ["credits", "Credits"]]:
		var b := UiTheme.button("READ", "", 13)
		b.custom_minimum_size = Vector2(84, 40)
		b.pressed.connect(open.bind(item[0]))
		legal.add_child(_row(item[0], item[1], "", b))

	var danger := _section(list, "SAVE")
	var reset := UiTheme.button(
		"TAP TWICE TO WIPE" if _reset_armed else "RESET SAVE", "DangerButton", 14
	)
	reset.name = "ResetButton"
	reset.custom_minimum_size = Vector2(150, 44)
	reset.pressed.connect(_on_reset)
	danger.add_child(_row("reset", "Reset save", "Deletes all progress on this device", reset))
	list.add_child(
		_note(
			(
				"%s  ·  build %s"
				% [
					ProjectSettings.get_setting("application/config/name"),
					ProjectSettings.get_setting("application/config/version", "dev")
				]
			),
			11,
			UiTheme.MUTED
		)
	)
	return parts[0]


func _slider_row(icon_name: String, title: String, key: String) -> HBoxContainer:
	var slider := UiSlider.new()
	slider.name = key.capitalize() + "Slider"
	slider.value = float(Meta.settings.get(key, 0.5))
	slider.custom_minimum_size = Vector2(150, 36)
	var pct := UiTheme.label("%d%%" % roundi(slider.value * 100.0), 13, UiTheme.SOFT)
	pct.custom_minimum_size.x = 44
	slider.value_changed.connect(
		func(v: float) -> void:
			pct.text = "%d%%" % roundi(v * 100.0)
			Meta.set_setting(key, v, false)
	)
	slider.released.connect(func() -> void: Meta.save())
	var row := _row(icon_name, title, "", slider)
	row.add_child(pct)
	return row


func _on_reset() -> void:
	if _reset_armed:
		_reset_armed = false
		Meta.wipe()
		open("play")
		return
	_reset_armed = true
	open("settings")


func _text_page(key: String) -> Control:
	var back := "settings"
	var parts := _page(TextsS.title(key), back)
	var list: VBoxContainer = parts[1]
	for block: Array in TextsS.blocks(key, Meta.met):
		if str(block[0]) != "":
			list.add_child(UiTheme.label(str(block[0]), 15, UiTheme.AMBER, true))
		list.add_child(_note(str(block[1]), 13, UiTheme.CREAM))
	return parts[0]


# ---------------------------------------------------------------- modal


func _show_modal(body: Control) -> void:
	for child in _modal.get_children():
		_modal.remove_child(child)
		child.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.04, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.add_child(center)
	var p := UiTheme.panel()
	p.custom_minimum_size = Vector2(minf(420, size.x - 32), 0)
	p.add_child(body)
	center.add_child(p)
	_modal.visible = true
	DragScroll.blocked = true


func _close_modal() -> void:
	if _modal == null:
		return
	_modal.visible = false
	DragScroll.blocked = false
	for child in _modal.get_children():
		_modal.remove_child(child)
		child.queue_free()


func modal_open() -> bool:
	return _modal.visible


class Arrow:
	extends Control
	var left := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var h := 8.0
		var pts: PackedVector2Array
		if left:
			pts = [c + Vector2(4, -h), c + Vector2(-7, 0), c + Vector2(4, h)]
		else:
			pts = [c + Vector2(-4, -h), c + Vector2(7, 0), c + Vector2(-4, h)]
		var outline := PackedVector2Array()
		for p in pts:
			outline.append(c + (p - c) * 1.35)
		draw_colored_polygon(outline, UiTheme.INK)
		draw_colored_polygon(pts, UiTheme.AMBER)
