extends MarginContainer
## The Town page (CAMP on Play): the TownView grid in a brass frame, a
## BUILD drawer for buildings not yet standing, and a card for whatever is
## tapped (a building: level, effect, UPGRADE, MOVE; the Lantern: its level,
## what the next level needs, RAISE). See docs/MENU_PLAN.md, The Town.

signal back_requested
## Gold, Shards or levels changed (the top bar should refresh).
signal changed

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const TownViewS := preload("res://src/ui/menu/town_view.gd")

## What one level of each building gives, for the card.
const EFFECT := {
	"vital": ["+%d max HP", 1.0],
	"power": ["+%d%% damage", 100.0],
	"rapid": ["+%d%% fire rate", 100.0],
	"swift": ["+%d%% move speed", 100.0],
	"headstart": ["+%d starting balls", 1.0],
	"bounty": ["+%d%% balls from elites", 100.0],
}

## About how much of the view a building card covers.
const CARD_ROOM := 200.0

var view: Control
var card: PanelContainer
var drawer: PanelContainer
var build_btn: Button
var hint: Label
var _lantern_chip: Label
var _moving := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		add_theme_constant_override("margin_" + side, 14)
	add_theme_constant_override("margin_top", 12)
	add_theme_constant_override("margin_bottom", 10)
	var col := UiTheme.vbox(6)
	add_child(col)
	col.add_child(_header())

	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(holder)
	var frame := UiTheme.panel("InsetPanel")
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(frame)
	view = TownViewS.new()
	view.name = "TownView"
	frame.add_child(view)
	view.setup(Meta.town, Meta.upgrade_levels)
	view.tapped.connect(_on_tapped)
	view.ghost_confirmed.connect(_on_place)
	view.ghost_cancelled.connect(cancel_placing)

	hint = UiTheme.label("Drag to look around. Tap a building or the Lantern.", 11, UiTheme.SOFT)
	hint.name = "TownHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 12
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(hint)

	build_btn = UiTheme.button("BUILD", "PrimaryButton", 20)
	build_btn.name = "BuildButton"
	build_btn.custom_minimum_size = Vector2(170, 56)
	build_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	build_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	build_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	build_btn.offset_bottom = -14
	build_btn.pressed.connect(open_drawer)
	holder.add_child(build_btn)

	card = _sheet("TownCard")
	holder.add_child(card)
	drawer = _sheet("BuildDrawer")
	holder.add_child(drawer)
	_refresh()


func _header() -> HBoxContainer:
	var head := UiTheme.hbox(8)
	var back := UiTheme.button("◂  BACK", "", 14)
	back.name = "BackButton"
	back.custom_minimum_size = Vector2(96, 40)
	back.pressed.connect(func() -> void: back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("THE TOWN", 24, UiTheme.CREAM, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_lantern_chip = UiTheme.label("", 13, UiTheme.AMBER, true)
	_lantern_chip.name = "LanternLevel"
	_lantern_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_lantern_chip)
	return head


func _sheet(node_name: String) -> PanelContainer:
	## A card that sits at the bottom of the frame and grows upward.
	var p := UiTheme.panel("WarmPanel")
	p.name = node_name
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 8
	p.offset_right = -8
	p.offset_bottom = -8
	p.visible = false
	return p


func _fill(sheet: PanelContainer, body: Control) -> void:
	for child in sheet.get_children():
		sheet.remove_child(child)
		child.queue_free()
	sheet.add_child(body)
	sheet.visible = true
	sheet.offset_top = sheet.offset_bottom


func handle_back() -> bool:
	## Android back: cancel a placement or close a sheet before leaving.
	if view.ghost_id != "":
		cancel_placing()
		return true
	if card.visible or drawer.visible:
		_close_sheets()
		return true
	return false


func _close_sheets() -> void:
	card.visible = false
	drawer.visible = false
	view.selected = ""
	view.bottom_room = 0.0
	view.redraw()
	_refresh()


func _refresh() -> void:
	var lantern := Meta.lantern_level()
	_lantern_chip.text = "LANTERN  %d / %d" % [lantern, TownS.lantern_cap(Meta.area)]
	var placing: bool = view.ghost_id != ""
	build_btn.visible = not placing and not card.visible and not drawer.visible
	hint.visible = not card.visible and not drawer.visible
	if placing:
		hint.text = "Drag the building. The arrow turns it. Tap ✓ to build here."
		hint.visible = true
	else:
		hint.text = "Drag to look around. Tap a building or the Lantern."
	build_btn.text = "BUILD" if _unbuilt().is_empty() else "BUILD  ·  %d" % _unbuilt().size()
	view.setup(Meta.town, Meta.upgrade_levels)


func _unbuilt() -> Array:
	## Unlocked buildings not yet standing.
	var out := []
	for b: Dictionary in TownS.BUILDINGS:
		if (
			TownS.unlocked(b["id"], Meta.lantern_level())
			and not TownS.is_placed(Meta.town, b["id"])
		):
			out.append(b["id"])
	return out


# ---------------------------------------------------------------- taps


func _on_tapped(id: String) -> void:
	if view.ghost_id != "":
		return
	drawer.visible = false
	if id == "":
		_close_sheets()
		return
	view.selected = id
	view.redraw()
	# The card covers the bottom of the view: keep what was tapped in sight.
	if id == "lantern":
		show_lantern()
		view.reveal(TownS.LANTERN_AT, TownS.LANTERN_SIZE, CARD_ROOM + 50.0)
	else:
		show_building(id)
		view.reveal(TownS.cell_of(Meta.town, id), TownS.BUILDING_SIZE, CARD_ROOM)


func show_building(id: String) -> void:
	var b := TownS.building(id)
	var def := TownS.upgrade_def(id)
	var lvl := Meta.upgrade_level(id)
	var cap := TownS.building_cap(id, Meta.lantern_level())
	var box := UiTheme.vbox(6)
	var top := UiTheme.hbox(8)
	box.add_child(top)
	top.add_child(UiTheme.icon(str(b["icon"]), 34))
	var names := UiTheme.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(UiTheme.label(str(b["name"]).to_upper(), 17, UiTheme.AMBER, true))
	var facing := TownViewS.facing_name(id, TownS.turn_of(Meta.town, id))
	var sub := UiTheme.label("Level %d / %d  ·  faces %s" % [lvl, cap, facing], 12, UiTheme.SOFT)
	sub.name = "CardLevel"
	names.add_child(sub)
	var now := "Nothing yet" if lvl <= 0 else effect_text(id, lvl)
	var effect := "Now: %s" % now
	if lvl < int(def["max"]):
		effect += "    Next: %s" % effect_text(id, lvl + 1)
	var effect_label := UiTheme.label(effect, 13, UiTheme.CREAM)
	effect_label.name = "CardEffect"
	box.add_child(effect_label)
	var why := TownS.upgrade_blocker(id, Meta.town, Meta.upgrade_levels, Meta.gold)
	var row := UiTheme.hbox(8)
	box.add_child(row)
	var up: Button
	if lvl < cap:
		var cost := BalanceS.meta_cost(def, lvl)
		up = UiTheme.button("UPGRADE  ·  %s GOLD" % BalanceS.fmt(cost), "PrimaryButton", 15)
		up.disabled = why != ""
	else:
		up = UiTheme.button("MAXED" if lvl >= int(def["max"]) else "LANTERN CAP", "", 14)
		up.disabled = true
	up.name = "UpgradeButton"
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.custom_minimum_size.y = 48
	up.pressed.connect(_upgrade.bind(id))
	row.add_child(up)
	var move := UiTheme.button("MOVE", "", 14)
	move.name = "MoveButton"
	move.custom_minimum_size = Vector2(76, 48)
	move.pressed.connect(start_move.bind(id))
	row.add_child(move)
	var turn := UiTheme.button("TURN", "", 14)
	turn.name = "TurnButton"
	turn.custom_minimum_size = Vector2(76, 48)
	turn.pressed.connect(_turn.bind(id))
	row.add_child(turn)
	if why != "" and why != "Fully upgraded":
		var note := UiTheme.label(why, 11, UiTheme.MUTED)
		note.name = "CardNote"
		box.add_child(note)
	_fill(card, box)
	_refresh()


static func effect_text(id: String, lvl: int) -> String:
	var def := TownS.upgrade_def(id)
	var fx: Array = EFFECT.get(id, ["+%d", 1.0])
	return str(fx[0]) % roundi(float(def["per"]) * float(fx[1]) * lvl)


func show_lantern() -> void:
	var lantern := Meta.lantern_level()
	var box := UiTheme.vbox(6)
	var top := UiTheme.hbox(8)
	box.add_child(top)
	top.add_child(UiTheme.icon("lantern", 34))
	var names := UiTheme.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(UiTheme.label("THE LANTERN", 17, UiTheme.AMBER, true))
	var cap := TownS.lantern_cap(Meta.area)
	names.add_child(
		UiTheme.label(
			"Level %d  ·  buildings can reach level %d" % [lantern, lantern], 12, UiTheme.SOFT
		)
	)
	var step := TownS.next_step(lantern)
	var raise := UiTheme.button("RAISE THE LANTERN", "PrimaryButton", 15)
	raise.name = "RaiseButton"
	raise.custom_minimum_size.y = 48
	raise.pressed.connect(_raise)
	if step.is_empty():
		box.add_child(UiTheme.label("It burns at its brightest.", 13, UiTheme.CREAM))
		raise.disabled = true
	elif lantern >= cap:
		box.add_child(
			UiTheme.label(
				"Ring %d allows level %d. Clear this ring to go higher." % [Meta.area, cap],
				13,
				UiTheme.CREAM
			)
		)
		raise.disabled = true
	else:
		box.add_child(UiTheme.label("To reach level %d:" % (lantern + 1), 13, UiTheme.CREAM))
		for need: Array in step["needs"]:
			var met := TownS.need_met(need, Meta.upgrade_levels, Meta.area_wins)
			box.add_child(_need_row(TownS.need_text(need), met))
		var gold := int(step["gold"])
		box.add_child(_need_row("%s gold" % BalanceS.fmt(gold), Meta.gold >= gold))
		var shards := int(step["shards"])
		if shards > 0:
			box.add_child(_need_row("%d shards" % shards, Meta.materials >= shards))
		raise.disabled = Meta.lantern_blocker() != ""
	box.add_child(raise)
	_fill(card, box)
	_refresh()


func _need_row(text: String, met: bool) -> HBoxContainer:
	var row := UiTheme.hbox(6)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UiTheme.GOOD if met else UiTheme.BAD
	row.add_child(dot)
	row.add_child(UiTheme.label(text, 13, UiTheme.CREAM if met else UiTheme.SOFT))
	if met:
		row.add_child(UiTheme.label("done", 11, UiTheme.GOOD))
	return row


func _upgrade(id: String) -> void:
	var look := TownViewS.building_look(Meta.upgrade_level(id))
	if Meta.buy_upgrade(id):
		Sfx.play("upgrade")
		changed.emit()
		# A new look is the upgrade's reward on screen: make it show.
		if TownViewS.building_look(Meta.upgrade_level(id)) != look:
			view.flash(id)
	show_building(id)


func _turn(id: String) -> void:
	## Face the building the next way round, where it stands.
	if Meta.turn_building(id):
		Sfx.play("button")
		view.redraw()
	show_building(id)


func _raise() -> void:
	var look := TownViewS.lantern_look(Meta.lantern_level())
	if Meta.raise_lantern():
		Sfx.play("upgrade")
		changed.emit()
		if TownViewS.lantern_look(Meta.lantern_level()) != look:
			view.flash("lantern")
	show_lantern()


# ---------------------------------------------------------------- building


func open_drawer() -> void:
	card.visible = false
	view.selected = ""
	var box := UiTheme.vbox(6)
	var top := UiTheme.hbox(8)
	box.add_child(top)
	var t := UiTheme.label("BUILD", 17, UiTheme.AMBER, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var close := UiTheme.button("CLOSE", "", 13)
	close.custom_minimum_size = Vector2(80, 36)
	close.pressed.connect(_close_sheets)
	top.add_child(close)
	var tabs := UiTheme.hbox(6)
	box.add_child(tabs)
	for tab: Array in [["BUILDINGS", true], ["DECOR", false], ["ROADS", false]]:
		var b := UiTheme.button(tab[0], "PrimaryButton" if tab[1] else "", 12)
		b.disabled = not tab[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 34
		if not tab[1]:
			b.tooltip_text = "Coming in the next update"
		tabs.add_child(b)
	var lantern := Meta.lantern_level()
	var any := false
	for b: Dictionary in TownS.BUILDINGS:
		var id: String = b["id"]
		if TownS.is_placed(Meta.town, id):
			continue
		any = true
		var row := UiTheme.hbox(8)
		row.add_child(UiTheme.icon(str(b["icon"]), 30))
		var text := UiTheme.vbox(0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UiTheme.label(str(b["name"]), 14, UiTheme.CREAM))
		text.add_child(UiTheme.label(effect_text(id, 1) + " per level", 11, UiTheme.SOFT))
		if TownS.unlocked(id, lantern):
			var place := UiTheme.button("PLACE", "PrimaryButton", 13)
			place.name = "Place_" + id
			place.custom_minimum_size = Vector2(88, 40)
			place.pressed.connect(start_place.bind(id))
			row.add_child(place)
		else:
			var lock := UiTheme.label("Lantern %d" % int(b["lantern"]), 12, UiTheme.MUTED)
			lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(lock)
		box.add_child(row)
	if not any:
		box.add_child(UiTheme.label("Every building is standing.", 13, UiTheme.SOFT))
	_fill(drawer, box)
	view.bottom_room = 260.0
	_refresh()


func start_place(id: String) -> void:
	_moving = ""
	drawer.visible = false
	view.bottom_room = 0.0
	var center: Vector2i = view.view_center_cell()
	# Prefer the middle of the screen; fall back to the nearest free spot,
	# and bring that spot into view so the ghost never starts off-screen.
	if not TownS.fits(Meta.town, id, center):
		center = TownS.free_spot(Meta.town, id)
		view.center_on(center, TownS.BUILDING_SIZE)
	view.start_ghost(id, center)
	_refresh()


func start_move(id: String) -> void:
	_moving = id
	card.visible = false
	var cell := TownS.cell_of(Meta.town, id)
	view.reveal(cell, TownS.BUILDING_SIZE, 0.0)
	view.start_ghost(id, cell, TownS.turn_of(Meta.town, id))
	_refresh()


func cancel_placing() -> void:
	_moving = ""
	view.end_ghost()
	_refresh()


func _on_place(id: String, cell: Vector2i) -> void:
	if Meta.place_building(id, cell, view.ghost_turn):
		Sfx.play("upgrade" if _moving == "" else "button")
		view.end_ghost()
		_moving = ""
		view.selected = id
		show_building(id)
		changed.emit()
