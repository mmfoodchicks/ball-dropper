extends MarginContainer
## The Town page (CAMP on Play): the TownView grid in a brass frame, a
## BUILD drawer (buildings not yet standing; statues and ornaments under
## DECOR, with a flag picker), and a card for whatever is tapped (a
## building: level, effect, UPGRADE, MOVE, TURN; a statue: its deed and
## RAISE; an ornament: MOVE, TURN, STORE; the Lantern: what the next level
## needs, RAISE). See docs/MENU_PLAN.md, The Town and Decorations.

signal back_requested
## Gold, Shards or levels changed (the top bar should refresh).
signal changed

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const ArtS := preload("res://src/ui/menu/town_art.gd")
const TownViewS := preload("res://src/ui/menu/town_view.gd")
const ATLAS := preload("res://assets/town/town_atlas.png")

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
## How tall the drawer's decor list and flag grid may grow before scrolling.
const LIST_HEIGHT := 250.0

var view: Control
var card: PanelContainer
var drawer: PanelContainer
var build_btn: Button
var hint: Label
var _lantern_chip: Label
## The standing piece being moved: a building or statue id, or "decor:<uid>".
var _moving := ""
## The drawer's tab: "build" or "decor".
var _tab := "build"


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
		hint.text = _placing_hint()
		hint.visible = true
	else:
		hint.text = "Drag to look around. Tap a building or the Lantern."
	var ready := _unbuilt().size()
	for m: Dictionary in DecorS.MONUMENTS:
		if TownS.can_place_monument(Meta.town, m["id"], Meta.deeds):
			ready += 1
	build_btn.text = "BUILD" if ready == 0 else "BUILD  ·  %d" % ready
	var rising := {}
	for m: Dictionary in DecorS.MONUMENTS:
		if DecorS.raise_blocker(Meta.town, m["id"], Meta.deeds, Meta.gold) == "":
			rising[m["id"]] = true
	view.ready_ids = rising
	view.setup(Meta.town, Meta.upgrade_levels)


func _placing_hint() -> String:
	var id: String = view.ghost_id
	var turn := "The arrow turns it. " if view.ghost_turns() > 1 else ""
	if DecorS.ornament(id).is_empty():
		return (
			"Drag the %s. %sTap ✓ to build here."
			% ["statue" if DecorS.is_monument(id) else "building", turn]
		)
	if _moving != "":
		return "Drag it. %sTap ✓ to move it here." % turn
	if int(Meta.town.get("stock", {}).get(DecorS.stock_key(id, view.ghost_variant), 0)) > 0:
		return "Drag it. %sTap ✓ to place a stored one." % turn
	return (
		"Drag it. %sTap ✓ to buy it for %s gold."
		% [turn, BalanceS.fmt(DecorS.ornament_price(Meta.town, id))]
	)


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
		return
	show_piece(id)
	var r := _piece_rect(id)
	view.reveal(r.position, r.size, CARD_ROOM + (60.0 if DecorS.is_monument(id) else 0.0))


func show_piece(id: String) -> void:
	## The card for a standing building, statue or ornament.
	if id.begins_with("decor:"):
		show_ornament(DecorS.decor_uid(id))
	elif DecorS.is_monument(id):
		show_monument(id)
	else:
		show_building(id)


func _piece_rect(id: String) -> Rect2i:
	if id.begins_with("decor:"):
		var d := TownS.decor_entry(Meta.town, DecorS.decor_uid(id))
		if d.is_empty():
			return Rect2i(TownS.LANTERN_AT, Vector2i.ONE)
		return Rect2i(Vector2i(int(d["x"]), int(d["y"])), TownS.size_of(str(d["id"])))
	return Rect2i(TownS.cell_of(Meta.town, id), TownS.size_of(id))


func _piece_icon(key: String, height: float) -> TextureRect:
	## A piece's own sprite from the Town atlas, as a crisp icon.
	var tex := AtlasTexture.new()
	tex.atlas = ATLAS
	tex.region = Rect2(ArtS.PIECES[key][0])
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.custom_minimum_size = Vector2(height, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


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
	_move_turn_buttons(row, id, true)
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
	var glow := UiTheme.label(_glow_text(), 12, UiTheme.SOFT)
	glow.name = "LanternGlow"
	names.add_child(glow)
	var step := TownS.next_step(lantern, Meta.area)
	var raise := UiTheme.button("RAISE THE LANTERN", "PrimaryButton", 15)
	raise.name = "RaiseButton"
	raise.custom_minimum_size.y = 48
	raise.pressed.connect(_raise)
	if step.is_empty():
		box.add_child(UiTheme.label("The Lantern is at its top level.", 13, UiTheme.CREAM))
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
		var text := "%s gold" % BalanceS.fmt(gold)
		if Meta.gold < gold:
			text += "  (%s to go)" % BalanceS.fmt(gold - Meta.gold)
		box.add_child(_need_row(text, Meta.gold >= gold))
		var shards := int(step["shards"])
		if shards > 0:
			text = TownS.shards_text(shards)
			if Meta.materials < shards:
				text += "  (%d to go)" % (shards - Meta.materials)
			box.add_child(_need_row(text, Meta.materials >= shards))
		var hint := TownS.CATCH_UP_HINT if TownS.catch_up_ring(Meta.area) else ""
		if Meta.materials < shards:
			hint = TownS.SHARDS_HINT
		if hint != "":
			var line := UiTheme.label(hint, 11, UiTheme.MUTED)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(line)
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
	## Face the piece the next way round, where it stands.
	var done := (
		Meta.turn_ornament(DecorS.decor_uid(id))
		if id.begins_with("decor:")
		else Meta.turn_building(id)
	)
	if done:
		Sfx.play("button")
		view.redraw()
	show_piece(id)


func _raise() -> void:
	var look := TownViewS.lantern_look(Meta.lantern_level())
	if Meta.raise_lantern():
		Sfx.play("upgrade")
		changed.emit()
		if TownViewS.lantern_look(Meta.lantern_level()) != look:
			view.flash("lantern")
	show_lantern()


func _glow_text() -> String:
	## "Glow 6 / 10  ·  +3% run gold"; past the cap, the Lantern holds it back.
	var points := DecorS.glow_points(Meta.town)
	var cap := DecorS.glow_cap(Meta.town)
	var text := (
		"Glow %d / %d  ·  +%d%% run gold"
		% [mini(points, cap), cap, roundi(DecorS.glow_bonus(Meta.town) * 100.0)]
	)
	if points > cap:
		text += "  ·  %d more wait on the Lantern" % (points - cap)
	return text


# ---------------------------------------------------------------- statues


func show_monument(id: String) -> void:
	var m := DecorS.monument(id)
	var lvl := DecorS.monument_level(Meta.town, id)
	var box := UiTheme.vbox(5)
	var top := UiTheme.hbox(8)
	box.add_child(top)
	top.add_child(_piece_icon(view.key_for(id), 44))
	var names := UiTheme.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	names.add_child(UiTheme.label(str(m["name"]).to_upper(), 17, UiTheme.AMBER, true))
	var facing := TownViewS.facing_name(id, TownS.turn_of(Meta.town, id))
	var sub := UiTheme.label(
		"Level %d / %d  ·  faces %s" % [lvl, DecorS.MONUMENT_MAX, facing], 12, UiTheme.SOFT
	)
	sub.name = "CardLevel"
	names.add_child(sub)
	var now := UiTheme.label("Now: " + DecorS.effect_text(id, lvl), 13, UiTheme.CREAM)
	now.name = "CardEffect"
	box.add_child(now)
	if lvl < DecorS.MONUMENT_MAX:
		box.add_child(UiTheme.label("Next: " + DecorS.effect_text(id, lvl + 1), 12, UiTheme.SOFT))
	box.add_child(_deed_row(id))
	var why := DecorS.raise_blocker(Meta.town, id, Meta.deeds, Meta.gold)
	var row := UiTheme.hbox(8)
	box.add_child(row)
	var up: Button
	if lvl < DecorS.MONUMENT_MAX:
		var cost := DecorS.raise_cost(lvl)
		up = UiTheme.button("RAISE  ·  %s GOLD" % BalanceS.fmt(cost), "PrimaryButton", 15)
		up.disabled = why != ""
	else:
		up = UiTheme.button("FULLY RAISED", "", 14)
		up.disabled = true
	up.name = "RaiseStatue"
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.custom_minimum_size.y = 48
	up.pressed.connect(_raise_monument.bind(id))
	row.add_child(up)
	_move_turn_buttons(row, id, true)
	if why != "" and why != "Fully raised":
		var note := UiTheme.label(why, 11, UiTheme.MUTED)
		note.name = "CardNote"
		box.add_child(note)
	_fill(card, box)
	_refresh()


func _deed_row(id: String) -> Control:
	## The deed that grows a statue, as a bar to its next mark.
	var m := DecorS.monument(id)
	var count := int(Meta.deeds.get(m["deed"], 0))
	var earned := DecorS.deed_level(id, Meta.deeds)
	var mark := DecorS.next_mark(id, earned)
	var box := UiTheme.vbox(2)
	var text := "%s  %s" % [DecorS.DEED_NAMES[m["deed"]], BalanceS.fmt(count)]
	text += "  /  %s" % BalanceS.fmt(mark) if mark > 0 else "  ·  every mark reached"
	var label := UiTheme.label(text, 12, UiTheme.CREAM)
	label.name = "DeedText"
	box.add_child(label)
	var prev := DecorS.next_mark(id, earned - 1) if earned > 0 else 0
	var frac := 1.0 if mark <= 0 else clampf(float(count - prev) / float(mark - prev), 0.0, 1.0)
	var bar := Control.new()
	bar.name = "DeedBar"
	bar.custom_minimum_size = Vector2(0, 8)
	bar.draw.connect(
		func() -> void:
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), UiTheme.INK)
			var fill := Rect2(Vector2(1, 1), Vector2((bar.size.x - 2.0) * frac, bar.size.y - 2.0))
			bar.draw_rect(fill, UiTheme.AMBER)
	)
	box.add_child(bar)
	return box


func _move_turn_buttons(row: HBoxContainer, id: String, turns: bool) -> void:
	var move := UiTheme.button("MOVE", "", 14)
	move.name = "MoveButton"
	move.custom_minimum_size = Vector2(76, 48)
	move.pressed.connect(start_move.bind(id))
	row.add_child(move)
	if turns:
		var turn := UiTheme.button("TURN", "", 14)
		turn.name = "TurnButton"
		turn.custom_minimum_size = Vector2(76, 48)
		turn.pressed.connect(_turn.bind(id))
		row.add_child(turn)


func _raise_monument(id: String) -> void:
	var look := DecorS.monument_look(DecorS.monument_level(Meta.town, id))
	if Meta.raise_monument(id):
		Sfx.play("upgrade")
		changed.emit()
		if DecorS.monument_look(DecorS.monument_level(Meta.town, id)) != look:
			view.flash(id)
	show_monument(id)


# ---------------------------------------------------------------- ornaments


static func ornament_title(kind: String, variant: String) -> String:
	## "Japan", "Town Banner", "Shrub".
	if kind == "flag":
		if variant == DecorS.TOWN_FLAG:
			return "Town Banner"
		return str(ArtS.FLAG_NAMES.get(variant, "Flag"))
	return str(DecorS.ornament(kind).get("name", kind))


func show_ornament(uid: int) -> void:
	var d := TownS.decor_entry(Meta.town, uid)
	if d.is_empty():
		_close_sheets()
		return
	var kind := str(d["id"])
	var key := DecorS.decor_key(uid)
	var box := UiTheme.vbox(6)
	var top := UiTheme.hbox(8)
	box.add_child(top)
	top.add_child(_piece_icon(view.key_for(key), 40))
	var names := UiTheme.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	var title := UiTheme.label(
		ornament_title(kind, str(d["v"])).to_upper(), 17, UiTheme.AMBER, true
	)
	title.name = "CardTitle"
	names.add_child(title)
	var parts := ["Flag"] if kind == "flag" and d["v"] != DecorS.TOWN_FLAG else []
	parts.append(_glow_of(uid))
	var turns := DecorS.turns_of(kind).size() > 1
	if turns:
		parts.append("faces " + TownViewS.facing_name(kind, int(d["turn"])))
	var sub := UiTheme.label("  ·  ".join(parts), 12, UiTheme.SOFT)
	sub.name = "CardLevel"
	names.add_child(sub)
	var row := UiTheme.hbox(8)
	box.add_child(row)
	_move_turn_buttons(row, key, turns)
	var store := UiTheme.button("STORE", "", 14)
	store.name = "StoreButton"
	store.custom_minimum_size = Vector2(76, 48)
	store.pressed.connect(_store.bind(uid))
	row.add_child(store)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_fill(card, box)
	_refresh()


func _glow_of(uid: int) -> String:
	## "+1 Glow", or why this copy gives none (only the first few glow).
	var d := TownS.decor_entry(Meta.town, uid)
	var kind := str(d["id"])
	var before := 0
	for other: Dictionary in Meta.town["decor"]:
		if other == d:
			break
		if str(other["id"]) == kind:
			before += 1
	if before >= DecorS.GLOW_COPIES:
		return "no Glow (only %d of a kind glow)" % DecorS.GLOW_COPIES
	return "+%d Glow" % int(DecorS.ornament(kind)["glow"])


func _store(uid: int) -> void:
	if Meta.store_ornament(uid):
		Sfx.play("button")
		changed.emit()
	_close_sheets()


# ---------------------------------------------------------------- building


func open_drawer(tab := "") -> void:
	if tab != "":
		_tab = tab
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
	for tab_def: Array in [["BUILDINGS", "build"], ["DECOR", "decor"], ["ROADS", ""]]:
		var on: bool = tab_def[1] == _tab
		var b := UiTheme.button(tab_def[0], "PrimaryButton" if on else "", 12)
		b.name = "Tab_" + (tab_def[1] if tab_def[1] != "" else "roads")
		b.disabled = tab_def[1] == ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 34
		if tab_def[1] == "":
			b.tooltip_text = "Coming in the next update"
		else:
			b.pressed.connect(open_drawer.bind(tab_def[1]))
		tabs.add_child(b)
	if _tab == "decor":
		_decor_list(box)
	else:
		_building_list(box)
	_fill(drawer, box)
	view.bottom_room = 300.0
	_refresh()


func _building_list(box: VBoxContainer) -> void:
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


func _scroll_list(box: VBoxContainer) -> VBoxContainer:
	## A scrolling list inside the drawer, so it never covers the town.
	var scroll := DragScroll.new()
	scroll.custom_minimum_size.y = LIST_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := UiTheme.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _decor_list(box: VBoxContainer) -> void:
	var glow := UiTheme.label(_glow_text(), 12, UiTheme.SOFT)
	glow.name = "GlowLine"
	box.add_child(glow)
	var list := _scroll_list(box)
	var lantern := Meta.lantern_level()
	list.add_child(
		UiTheme.label("STATUES  ·  earned by deeds, raised with gold", 11, UiTheme.AMBER)
	)
	var standing := 0
	for m: Dictionary in DecorS.MONUMENTS:
		var id: String = m["id"]
		if TownS.is_placed(Meta.town, id):
			standing += 1
			continue
		var row := UiTheme.hbox(8)
		row.add_child(_piece_icon("%s_1_0" % id, 36))
		var text := UiTheme.vbox(0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UiTheme.label(str(m["name"]), 14, UiTheme.CREAM))
		var count := int(Meta.deeds.get(m["deed"], 0))
		var first := DecorS.next_mark(id, 0)
		var line := DecorS.effect_text(id, 1) + " per level"
		if count < first:
			line = (
				"%s  %s / %s"
				% [DecorS.DEED_NAMES[m["deed"]], BalanceS.fmt(count), BalanceS.fmt(first)]
			)
		text.add_child(UiTheme.label(line, 11, UiTheme.SOFT))
		if TownS.can_place_monument(Meta.town, id, Meta.deeds):
			var place := UiTheme.button("PLACE", "PrimaryButton", 13)
			place.name = "Place_" + id
			place.custom_minimum_size = Vector2(88, 40)
			place.pressed.connect(start_place.bind(id))
			row.add_child(place)
		else:
			var why := (
				"Lantern %d" % int(m["lantern"]) if lantern < int(m["lantern"]) else "Earn it"
			)
			var lock := UiTheme.label(why, 12, UiTheme.MUTED)
			lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(lock)
		list.add_child(row)
	if standing == DecorS.MONUMENTS.size():
		list.add_child(
			UiTheme.label("All four statues stand. Tap one to raise it.", 12, UiTheme.SOFT)
		)
	list.add_child(UiTheme.label("ORNAMENTS  ·  bought with gold, add Glow", 11, UiTheme.AMBER))
	for o: Dictionary in DecorS.ORNAMENTS:
		list.add_child(_ornament_row(o, lantern))


func _ornament_row(o: Dictionary, lantern: int) -> HBoxContainer:
	var kind: String = o["id"]
	var row := UiTheme.hbox(8)
	var icon_variant := DecorS.TOWN_FLAG if kind == "flag" else ""
	row.add_child(_piece_icon(DecorS.ornament_key(kind, icon_variant, o["turns"][0]), 36))
	var text := UiTheme.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(UiTheme.label(str(o["name"]), 14, UiTheme.CREAM))
	var stored := _stored(kind)
	var line := "+%d Glow" % int(o["glow"])
	if stored > 0:
		line += "  ·  %d stored" % stored
	text.add_child(UiTheme.label(line, 11, UiTheme.SOFT))
	var b: Button
	if lantern < int(o["lantern"]):
		var lock := UiTheme.label("Lantern %d" % int(o["lantern"]), 12, UiTheme.MUTED)
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lock)
		return row
	if kind == "flag":
		b = UiTheme.button("CHOOSE", "PrimaryButton", 13)
		b.pressed.connect(open_flags)
	elif stored > 0:
		b = UiTheme.button("PLACE", "PrimaryButton", 13)
		b.pressed.connect(start_place_ornament.bind(kind, ""))
	else:
		var price := DecorS.ornament_price(Meta.town, kind)
		b = UiTheme.button(BalanceS.fmt(price), "PrimaryButton", 13)
		b.icon = UiTheme.icon_tex("gold")
		b.add_theme_constant_override("icon_max_width", 18)
		b.disabled = Meta.ornament_blocker(kind) != ""
		b.pressed.connect(start_place_ornament.bind(kind, ""))
	b.name = "Place_" + kind
	b.custom_minimum_size = Vector2(88, 40)
	row.add_child(b)
	return row


func _stored(kind: String) -> int:
	var n := 0
	for key: String in Meta.town.get("stock", {}):
		if key.get_slice(":", 0) == kind:
			n += int(Meta.town["stock"][key])
	return n


func open_flags() -> void:
	## The flag picker: every banner and country flag as it stands in the Town.
	var box := UiTheme.vbox(6)
	var top := UiTheme.hbox(8)
	box.add_child(top)
	var t := UiTheme.label("CHOOSE A FLAG", 17, UiTheme.AMBER, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var back := UiTheme.button("BACK", "", 13)
	back.name = "FlagsBack"
	back.custom_minimum_size = Vector2(80, 36)
	back.pressed.connect(open_drawer.bind("decor"))
	top.add_child(back)
	var price := DecorS.ornament_price(Meta.town, "flag")
	box.add_child(
		UiTheme.label(
			"Each new flag: %s gold. Stored flags are free." % BalanceS.fmt(price), 12, UiTheme.SOFT
		)
	)
	var list := _scroll_list(box)
	# Banners (the Town's, animals, silly ones) first, for players who would
	# rather not fly a country; then the countries.
	for country: bool in [false, true]:
		list.add_child(
			UiTheme.label("COUNTRIES" if country else "BANNERS", 13, UiTheme.AMBER, true)
		)
		var grid := GridContainer.new()
		grid.name = "FlagGrid" if country else "BannerGrid"
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(grid)
		for code: String in ArtS.FLAG_NAMES:
			if DecorS.flag_is_country(code) == country:
				grid.add_child(_flag_button(code))
	_fill(drawer, box)
	view.bottom_room = 300.0
	_refresh()


func _flag_button(code: String) -> Button:
	var b := Button.new()
	b.name = "Flag_" + code
	b.custom_minimum_size = Vector2(0, 74)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	var col := UiTheme.vbox(0)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var icon := _piece_icon("flag_%s_0" % code, 48)
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(icon)
	var label := ornament_title("flag", code)
	var stored := int(Meta.town.get("stock", {}).get(DecorS.stock_key("flag", code), 0))
	if stored > 0:
		label += " ×%d" % stored
	var name_label := UiTheme.center_label(label, 9, UiTheme.CREAM)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name_label)
	b.disabled = Meta.ornament_blocker("flag", code) != ""
	b.pressed.connect(start_place_ornament.bind("flag", code))
	return b


func start_place(id: String) -> void:
	_moving = ""
	drawer.visible = false
	card.visible = false
	view.bottom_room = 0.0
	var center: Vector2i = view.view_center_cell()
	# Prefer the middle of the screen; fall back to the nearest free spot,
	# and bring that spot into view so the ghost never starts off-screen.
	if not TownS.fits(Meta.town, id, center):
		center = TownS.free_spot(Meta.town, id)
		view.center_on(center, TownS.BUILDING_SIZE)
	view.start_ghost(id, center)
	_refresh()


func start_place_ornament(kind: String, variant: String) -> void:
	## A ghost for a new ornament (a stored copy or a bought one).
	_moving = ""
	drawer.visible = false
	card.visible = false
	view.bottom_room = 0.0
	var cells := TownS.size_of(kind)
	var center: Vector2i = view.view_center_cell(cells)
	if not TownS.fits(Meta.town, kind, center):
		center = TownS.free_spot(Meta.town, kind, Vector2(center), false)
		view.center_on(center, cells)
	view.start_ghost(kind, center, int(DecorS.turns_of(kind)[0]), variant, "")
	_refresh()


func start_move(id: String) -> void:
	## Move a standing building, statue or ornament ("decor:<uid>").
	_moving = id
	card.visible = false
	var r := _piece_rect(id)
	view.reveal(r.position, r.size, 0.0)
	if id.begins_with("decor:"):
		var d := TownS.decor_entry(Meta.town, DecorS.decor_uid(id))
		view.start_ghost(str(d["id"]), r.position, int(d["turn"]), str(d["v"]), id)
	else:
		view.start_ghost(id, r.position, TownS.turn_of(Meta.town, id))
	_refresh()


func cancel_placing() -> void:
	_moving = ""
	view.end_ghost()
	_refresh()


func _on_place(id: String, cell: Vector2i) -> void:
	if _moving.begins_with("decor:"):
		var uid := DecorS.decor_uid(_moving)
		if Meta.move_ornament(uid, cell, view.ghost_turn):
			Sfx.play("button")
			view.end_ghost()
			_moving = ""
			view.selected = DecorS.decor_key(uid)
			show_ornament(uid)
		return
	if not DecorS.ornament(id).is_empty():
		_place_ornament(id, cell)
		return
	if Meta.place_building(id, cell, view.ghost_turn):
		Sfx.play("upgrade" if _moving == "" else "button")
		view.end_ghost()
		_moving = ""
		view.selected = id
		show_piece(id)
		changed.emit()


func _place_ornament(kind: String, cell: Vector2i) -> void:
	var variant: String = view.ghost_variant
	var uid := Meta.place_ornament(kind, variant, cell, view.ghost_turn)
	if uid < 0:
		return
	Sfx.play("upgrade")
	changed.emit()
	# Place another: the ghost stays for the next copy, on the nearest free
	# cell, until ✗ or the gold runs out.
	if Meta.ornament_blocker(kind, variant) == "":
		var next := TownS.free_spot(Meta.town, kind, Vector2(cell), false)
		if next.x >= 0:
			view.start_ghost(kind, next, view.ghost_turn, variant, "")
			_refresh()
			return
	view.end_ghost()
	view.selected = DecorS.decor_key(uid)
	show_ornament(uid)
