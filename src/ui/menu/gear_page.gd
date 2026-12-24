extends MarginContainer
## The Equipment page: the hero's doll (four slots), its four sets and what
## each gives, the hero's gear, and a card per copy to equip, merge or sell.
## Gear is locked to its hero; see docs/MENU_PLAN.md, Equipment.

signal cycle_requested(step: int)
signal changed

const BalanceS := preload("res://src/balance.gd")
const GearS := preload("res://src/gear.gd")
const GearArtS := preload("res://src/ui/menu/gear_art.gd")
const ShardMergeS := preload("res://src/shard_merge.gd")
const TownS := preload("res://src/town.gd")

const SLOT_NAMES := {"weapon": "WEAPON", "armor": "ARMOR", "acc1": "ACCESSORY", "acc2": "ACCESSORY"}
const KIND_NAMES := {"weapon": "Weapon", "armor": "Armor", "acc": "Accessory"}
const FILTERS := [["", "ALL"], ["weapon", "WEAPON"], ["armor", "ARMOR"], ["acc", "ACCESSORY"]]
const TILE_BG := Color("1c1626")

## Builds a round hero-swap arrow (the menu's own, so both pages match).
var make_arrow: Callable
var hero := ""
## The doll slot tapped last ("" for none): it filters the list and is where
## EQUIP puts the copy.
var slot := ""
## The inventory filter: "", "weapon", "armor" or "acc".
var kind := ""
## The copy whose card is open, or -1.
var uid := -1
## Sets with no pieces on, opened to show their bonuses ({set_id: true}).
var open_sets := {}
var scroll: DragScroll
var card: PanelContainer
var _list: VBoxContainer
## The copy whose SELL was tapped once and now asks "SURE?", or -1; the
## same for merging it with Shards.
var _sell_armed := -1
var _shards_armed := -1


func _ready() -> void:
	hero = Meta.selected_character
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		add_theme_constant_override("margin_" + side, 14)
	add_theme_constant_override("margin_top", 12)
	add_theme_constant_override("margin_bottom", 10)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var col := UiTheme.vbox(8)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(col)
	col.add_child(UiTheme.center_label("EQUIPMENT", 24, UiTheme.CREAM, true))
	scroll = DragScroll.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_list = UiTheme.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	card = UiTheme.panel()
	card.name = "GearCard"
	card.visible = false
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.add_child(card)
	rebuild()


func handle_back() -> bool:
	## Android back: close the card, then clear the slot filter.
	if card.visible:
		close_card()
		return true
	if slot != "" or kind != "":
		slot = ""
		kind = ""
		rebuild()
		return true
	return false


func rebuild() -> void:
	# Keep the list where it was: a tap rebuilds it under the finger.
	_restore_scroll(scroll.scroll_vertical)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.add_child(_hero_row())
	var cap := Meta.gear_cap()
	var forge := Meta.forge_level()
	var cap_text := "Forge level %d  ·  gear works at up to %s" % [forge, GearS.stars_text(cap)]
	if cap < GearS.STAR_MAX:
		cap_text += (
			"  ·  level %d allows %s" % [GearS.forge_for_star(cap + 1), GearS.stars_text(cap + 1)]
		)
	_list.add_child(_center_note(cap_text, 11, UiTheme.MUTED))
	if not Meta.character_available(hero):
		_list.add_child(
			_center_note(
				"Unlock %s in the Store to wear these." % BalanceS.CHARACTERS[hero]["name"],
				13,
				UiTheme.AMBER
			)
		)
	_list.add_child(_doll())
	# The level panel sits under the doll, so it stays put as gear piles up.
	_list.add_child(_level_panel())
	_list.add_child(_inventory())
	_list.add_child(_sets_panel())
	var help := "Drops are for the hero you play. Two copies at the same stars merge at the Forge."
	if ShardMergeS.open(Meta.area):
		help += " Shards can stand in for a missing copy."
	var note := _center_note(help, 11, UiTheme.MUTED)
	note.name = "MergeHelp"
	_list.add_child(note)
	_list.add_child(UiTheme.spacer(8))
	if uid >= 0 and Meta.gear_entry(uid).is_empty():
		uid = -1
	if uid >= 0:
		_fill_card()
	else:
		card.visible = false


func _restore_scroll(v: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = v


# ---------------------------------------------------------------- header


func _hero_row() -> Control:
	var swap := UiTheme.hbox(10)
	swap.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := UiTheme.center_label(
		BalanceS.CHARACTERS[hero]["name"], 22, BalanceS.HERO_COLORS[hero], true
	)
	name_label.name = "HeroName"
	name_label.custom_minimum_size.x = 200
	for step: int in [-1, 1]:
		var b: Button
		if make_arrow.is_valid():
			b = make_arrow.call(step < 0)
		else:
			b = UiTheme.button("<" if step < 0 else ">", "", 16)
		b.custom_minimum_size = Vector2(44, 44)
		b.pressed.connect(func() -> void: cycle_requested.emit(step))
		swap.add_child(b)
	swap.add_child(name_label)
	swap.move_child(name_label, 1)
	return swap


func _center_note(text: String, size_px: int, color: Color) -> Label:
	var l := UiTheme.center_label(text, size_px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


# ---------------------------------------------------------------- doll


func _doll() -> Control:
	## Weapon and an accessory on the left, the hero in the middle, armor
	## and the other accessory on the right.
	var doll := UiTheme.hbox(10)
	doll.name = "Doll"
	var lo := Meta.loadout(hero)
	var sides: Array[VBoxContainer] = [UiTheme.vbox(10), UiTheme.vbox(10)]
	for side in sides:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.size_flags_stretch_ratio = 1.0
	for s: String in GearS.SLOTS:
		var g := Meta.gear_entry(int(lo.get(s, 0)))
		sides[0 if s in ["weapon", "acc1"] else 1].add_child(_slot_tile(s, g))
	var figure := GearArtS.DollHero.new(
		hero, BalanceS.HERO_COLORS[hero], not Meta.character_available(hero)
	)
	figure.name = "HeroPortrait"
	figure.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	doll.add_child(sides[0])
	doll.add_child(figure)
	doll.add_child(sides[1])
	return doll


func _slot_tile(s: String, g: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Slot_" + s
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var it := GearS.item(str(g.get("id", "")))
	var border: Color = UiTheme.AMBER if slot == s else UiTheme.BRASS.darkened(0.3)
	if not it.is_empty() and slot != s:
		border = GearArtS.set_color(it["set"])
	_style(b, border, 3 if slot == s else 2)
	var row := UiTheme.hbox(6)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var text := UiTheme.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(UiTheme.label(SLOT_NAMES[s], 9, UiTheme.MUTED))
	if it.is_empty():
		var empty := TextureRect.new()
		empty.custom_minimum_size = Vector2(44, 44)
		row.add_child(empty)
		text.add_child(UiTheme.label("empty", 12, UiTheme.MUTED))
	else:
		var ic := _icon(it["id"], 44, int(g["star"]))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var n := UiTheme.label(it["name"], 12, UiTheme.CREAM)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size.x = 60
		text.add_child(n)
		var shown := mini(int(g["star"]), Meta.gear_cap())
		var pips := GearArtS.Pips.new(shown, int(g["star"]) if shown < int(g["star"]) else 0, 11.0)
		pips.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		text.add_child(pips)
	row.add_child(text)
	_merge_mark(b, int(g.get("uid", -1)))
	b.pressed.connect(_on_slot.bind(s, int(g.get("uid", -1))))
	return b


func _on_slot(s: String, equipped_uid: int) -> void:
	Sfx.play("button", 0.05, -8.0)
	if slot == s and not card.visible:
		slot = ""
		kind = ""
	else:
		slot = s
		kind = GearS.slot_kind(s)
	uid = equipped_uid
	_disarm()
	rebuild()


# ---------------------------------------------------------------- hero level


class LevelBar:
	## The hero level track: one segment per level, milestones taller.
	extends Control
	const LIT := Color("ffb347")
	const MILE := Color("ffd98a")
	const DIM := Color("3a3048")
	var level := 0
	var dim := false

	func _init(lvl: int, locked: bool) -> void:
		level = lvl
		dim = locked
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 20)

	func _draw() -> void:
		var n := BalanceS.hero_level_max(Meta.area)
		var gap := 3.0 if n <= BalanceS.HERO_LEVEL_MAX else 1.0
		var w := (size.x - gap * (n - 1)) / n
		for i in n:
			var mile: bool = (i + 1) in BalanceS.HERO_LEVEL_MILESTONES
			var h := size.y if mile else size.y * 0.6
			var r := Rect2(i * (w + gap), size.y - h, w, h)
			var col := DIM
			if i < level:
				col = MILE if mile else LIT
			if dim:
				col = col.darkened(0.5)
			draw_rect(r, col)
			draw_rect(r, Color("1a1220"), false, 1.0)


func _level_panel() -> Control:
	## LEVEL UP for the shown hero, paid in gold and wiped at a ring clear.
	var p := UiTheme.panel("PlainPanel")
	p.name = "HeroLevel"
	var v := UiTheme.vbox(6)
	p.add_child(v)
	var lvl := Meta.hero_level(hero)
	var top := BalanceS.hero_level_max(Meta.area)
	var locked := not Meta.character_available(hero)
	var head := UiTheme.hbox(6)
	var t := UiTheme.label("HERO LEVEL", 15, UiTheme.AMBER, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var n := UiTheme.label("%d / %d" % [lvl, top], 15, UiTheme.CREAM)
	n.name = "LevelNumber"
	head.add_child(n)
	v.add_child(head)
	v.add_child(LevelBar.new(lvl, locked))
	var now := _note_left(BalanceS.hero_level_text(lvl), UiTheme.GOOD if lvl > 0 else UiTheme.MUTED)
	now.name = "LevelBonus"
	v.add_child(now)
	if lvl < top:
		var step := BalanceS.hero_level_steps(lvl + 1) - BalanceS.hero_level_steps(lvl)
		var next_text := (
			"Next: +%d%% max HP and damage" % roundi(BalanceS.HERO_LEVEL_HP * step * 100.0)
		)
		for m: int in BalanceS.HERO_LEVEL_MILESTONES:
			if m > lvl:
				next_text += (
					"  ·  level %d: +%d starting balls" % [m, BalanceS.HERO_LEVEL_MILESTONE_BALLS]
				)
				break
		v.add_child(_note_left(next_text, UiTheme.SOFT))
	var blocker := Meta.hero_level_blocker(hero)
	var up := UiTheme.button("LEVEL UP", "PrimaryButton", 15)
	up.name = "LevelUp"
	if lvl >= top:
		up.text = "TOP LEVEL"
	else:
		up.text = "LEVEL UP  %s" % BalanceS.fmt(BalanceS.hero_level_cost(lvl))
	up.disabled = blocker != ""
	up.custom_minimum_size = Vector2(0, 46)
	up.pressed.connect(_on_level_up)
	v.add_child(up)
	if blocker != "" and lvl < top:
		var why := _note_left(blocker, UiTheme.MUTED)
		why.name = "LevelBlocker"
		v.add_child(why)
	v.add_child(_note_left("Levels last until the ring is cleared.", UiTheme.MUTED))
	if locked:
		p.modulate = Color(1, 1, 1, 0.6)
	return p


func _on_level_up() -> void:
	if Meta.level_up_hero(hero):
		Sfx.play("upgrade")
	rebuild()
	changed.emit()


# ---------------------------------------------------------------- sets


func _sets_panel() -> Control:
	var box := UiTheme.vbox(6)
	box.name = "Sets"
	box.add_child(UiTheme.label("SETS", 15, UiTheme.AMBER, true))
	var aimed := str(Meta.gear_aim.get(hero, ""))
	var built := GearS.set_being_built(hero, Meta.snapshot_gear(hero))
	# "Half": GearS.DROP_SET_BIAS (the rest come from any of the hero's sets).
	var aim_note := (
		"Half of %s's drops come from %s. AIM picks the set."
		% [
			str(BalanceS.CHARACTERS[hero]["name"]).capitalize(),
			GearS.set_def(aimed if aimed != "" else built)["name"],
		]
	)
	var how := _note_left(aim_note, UiTheme.MUTED)
	how.name = "AimNote"
	box.add_child(how)
	var counts := GearS.set_counts(Meta.snapshot_gear(hero))
	var sig := GearS.signature(hero)
	for s: Dictionary in GearS.sets_of(hero):
		var p := UiTheme.panel("PlainPanel")
		p.name = "Set_" + str(s["id"])
		box.add_child(p)
		var v := UiTheme.vbox(2)
		p.add_child(v)
		var entry: Dictionary = counts.get(s["id"], {})
		var n := int(entry.get("count", 0))
		var set_star := int(entry.get("star", 0))
		var col := GearArtS.set_color(s["id"])
		var head := UiTheme.hbox(6)
		var title := str(s["name"])
		if s["id"] == sig:
			title += "  ·  SIGNATURE"
		var t := UiTheme.label(title, 14, col.lerp(Color.WHITE, 0.3))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		head.add_child(UiTheme.label("%d/4" % n, 13, UiTheme.CREAM if n > 0 else UiTheme.MUTED))
		if set_star > 0:
			head.add_child(GearArtS.Pips.new(set_star, 0, 11.0))
		v.add_child(head)
		var sub := UiTheme.hbox(6)
		v.add_child(sub)
		var style := UiTheme.label(str(s["style"]).capitalize(), 11, UiTheme.MUTED)
		style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub.add_child(style)
		var is_aimed: bool = s["id"] == aimed
		var aim := UiTheme.button(
			"AIMED" if is_aimed else "AIM", "PrimaryButton" if is_aimed else "", 11
		)
		aim.name = "Aim_" + str(s["id"])
		aim.custom_minimum_size = Vector2(76, 28)
		aim.pressed.connect(_on_aim.bind(str(s["id"])))
		sub.add_child(aim)
		# A set with nothing on folds to its name; tap to read its bonuses.
		if n == 0:
			var shown: bool = open_sets.has(s["id"])
			var more := UiTheme.button("HIDE" if shown else "BONUSES", "", 11)
			more.name = "More_" + str(s["id"])
			more.custom_minimum_size = Vector2(92, 30)
			more.pressed.connect(_toggle_set.bind(str(s["id"])))
			head.add_child(more)
			if not shown:
				continue
		var lines := GearS.bonus_lines(s["id"])
		for i in lines.size():
			var line: Array = lines[i]
			var need: int = [2, 3, 4, 4][i]
			var on: bool = n >= need and (i < 3 or set_star > 0)
			var text := "%s:  %s" % [line[0], line[1]]
			if i == 3 and set_star > 0:
				text += "  (x%d)" % set_star
			var l := UiTheme.label(
				("+ " if on else "- ") + text, 11, UiTheme.GOOD if on else UiTheme.SOFT
			)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 200
			v.add_child(l)
		if n >= 4 and set_star < GearS.STAR_MAX:
			v.add_child(
				UiTheme.label(
					"Next set star: all four pieces at %s" % GearS.stars_text(set_star + 1),
					11,
					UiTheme.AMBER
				)
			)
	return box


func _on_aim(set_id: String) -> void:
	## Aim the hero's drops at a set; tapping the aimed set again lets drops
	## follow the set worn most.
	Sfx.play("button", 0.05, -8.0)
	Meta.aim_gear(hero, set_id)
	rebuild()


func _toggle_set(set_id: String) -> void:
	if open_sets.has(set_id):
		open_sets.erase(set_id)
	else:
		open_sets[set_id] = true
	rebuild()


# ---------------------------------------------------------------- inventory


func _inventory() -> Control:
	var box := UiTheme.vbox(6)
	box.name = "Inventory"
	var head := UiTheme.hbox(6)
	# What is worn shows on the doll only; taken off, it comes back here.
	var owned := Meta.gear_of(hero)
	var spares: Array = owned.filter(
		func(g: Dictionary) -> bool: return Meta.gear_slot(int(g["uid"])) == ""
	)
	var t := UiTheme.label("GEAR  (%d)" % spares.size(), 15, UiTheme.AMBER, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	box.add_child(head)
	var chips := UiTheme.hbox(4)
	for f: Array in FILTERS:
		var b := UiTheme.button(f[1], "PrimaryButton" if kind == f[0] else "", 11)
		b.name = "Filter_" + (f[0] if f[0] != "" else "all")
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_filter.bind(f[0]))
		chips.add_child(b)
	box.add_child(chips)
	var grid := GridContainer.new()
	grid.name = "GearGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	var shown := 0
	for g: Dictionary in spares:
		var it := GearS.item(str(g["id"]))
		if kind != "" and it["kind"] != kind:
			continue
		grid.add_child(_gear_tile(g, it))
		shown += 1
	if shown == 0:
		var why := "Nothing spare here."
		if owned.is_empty() or spares.is_empty():
			why = "Win a run, or reach wave 10, to find more gear."
		var note := _center_note(why, 12, UiTheme.MUTED)
		note.name = "GearEmpty"
		box.add_child(note)
	return box


func _on_filter(k: String) -> void:
	kind = k
	if slot != "" and GearS.slot_kind(slot) != k:
		slot = ""
	rebuild()


func _gear_tile(g: Dictionary, it: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Gear_%d" % int(g["uid"])
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 80)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var selected := int(g["uid"]) == uid
	_style(b, UiTheme.AMBER if selected else GearArtS.set_color(it["set"]), 3 if selected else 2)
	var v := UiTheme.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic := _icon(it["id"], 48, int(g["star"]))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(GearArtS.Pips.new(int(g["star"]), 0, 10.0))
	_merge_mark(b, int(g["uid"]))
	b.pressed.connect(open_card.bind(int(g["uid"])))
	return b


func _merge_mark(b: Control, copy_uid: int) -> void:
	## An up arrow on a copy that has its pair: green when it can merge now,
	## grey while the Forge or gold holds it back.
	var g := Meta.gear_entry(copy_uid)
	if g.is_empty() or int(g["star"]) >= GearS.STAR_MAX or Meta.merge_partner(copy_uid) < 0:
		return
	var arrow := GearArtS.UpArrow.new(Meta.merge_blocker(copy_uid) == "", 16.0)
	arrow.name = "MergeArrow"
	arrow.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	arrow.offset_left = -22
	arrow.offset_right = -6
	arrow.offset_top = 6
	arrow.offset_bottom = 22
	b.add_child(arrow)


# ---------------------------------------------------------------- card


func open_card(copy_uid: int) -> void:
	Sfx.play("button", 0.05, -8.0)
	uid = copy_uid
	_disarm()
	rebuild()


func close_card() -> void:
	uid = -1
	_disarm()
	rebuild()


func _disarm() -> void:
	_sell_armed = -1
	_shards_armed = -1


func _fill_card() -> void:
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	var g := Meta.gear_entry(uid)
	var it := GearS.item(str(g["id"]))
	var star := int(g["star"])
	var cap := Meta.gear_cap()
	var v := UiTheme.vbox(6)
	card.add_child(v)
	var top := UiTheme.hbox(10)
	v.add_child(top)
	top.add_child(_icon(it["id"], 64, star))
	var text := UiTheme.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(text)
	var s := GearS.set_def(it["set"])
	var title := UiTheme.label(it["name"], 17, GearArtS.set_color(it["set"]).lerp(Color.WHITE, 0.3))
	title.name = "CardTitle"
	text.add_child(title)
	text.add_child(
		UiTheme.label("%s set  ·  %s" % [s["name"], KIND_NAMES[it["kind"]]], 11, UiTheme.MUTED)
	)
	var pips := GearArtS.Pips.new(star, GearS.STAR_MAX, 13.0)
	pips.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text.add_child(pips)
	var close := UiTheme.button("X", "", 14)
	close.name = "CloseCard"
	close.custom_minimum_size = Vector2(40, 40)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(close_card)
	top.add_child(close)
	var effect := UiTheme.label(GearS.item_text(it["id"], mini(star, cap)), 15, UiTheme.CREAM)
	effect.name = "CardEffect"
	v.add_child(effect)
	if star < GearS.STAR_MAX:
		var gain := _note_left(
			"Merged to %s: %s" % [GearS.stars_text(star + 1), GearS.item_text(it["id"], star + 1)],
			UiTheme.SOFT
		)
		gain.name = "CardMergeGain"
		v.add_child(gain)
	if star > cap:
		v.add_child(
			_note_left(
				(
					"Works at %s until the Forge is level %d."
					% [GearS.stars_text(cap), GearS.forge_for_star(star)]
				),
				UiTheme.AMBER
			)
		)
	var counts := GearS.set_counts(Meta.snapshot_gear(hero))
	var n := int(counts.get(it["set"], {}).get("count", 0))
	v.add_child(_note_left("%s: %d of 4 pieces on" % [s["name"], n], UiTheme.SOFT))
	var row := UiTheme.hbox(6)
	v.add_child(row)
	var on := Meta.gear_slot(uid) != ""
	var equip := UiTheme.button("TAKE OFF" if on else "EQUIP", "PrimaryButton", 14)
	equip.name = "EquipButton"
	equip.disabled = not on and not Meta.character_available(hero)
	equip.pressed.connect(_on_equip)
	var merge := UiTheme.button("MERGE  %s" % BalanceS.fmt(GearS.merge_cost(star)), "", 14)
	merge.name = "MergeButton"
	var blocker := Meta.merge_blocker(uid)
	merge.disabled = blocker != ""
	merge.pressed.connect(_on_merge)
	var armed := _sell_armed == uid
	var sell := UiTheme.button(
		("SURE?  +%d" if armed else "SELL  %d") % GearS.sell_price(star), "DangerButton", 14
	)
	sell.name = "SellButton"
	sell.disabled = Meta.sell_blocker(uid) != ""
	sell.pressed.connect(_on_sell)
	for b: Button in [equip, merge, sell]:
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	if star >= GearS.STAR_MAX:
		merge.text = "MAX"
	if blocker != "" and star < GearS.STAR_MAX:
		var price := Meta.shard_price(uid)
		if price > 0:
			# The count held is told either way, the button only if it is enough.
			blocker += ", or %s (you have %d)" % [TownS.shards_text(price), Meta.materials]
		var why := _note_left("Merge: " + blocker, UiTheme.MUTED)
		why.name = "MergeBlocker"
		v.add_child(why)
		if price > 0 and Meta.materials >= price:
			_shard_row(v, price, GearS.merge_cost(star))
	if armed:
		var sure := _note_left("Tap SURE? to sell it for good.", UiTheme.AMBER)
		sure.name = "SellConfirm"
		v.add_child(sure)
	card.visible = true


func _shard_row(v: VBoxContainer, price: int, cost: int) -> void:
	## Shards in place of the missing copy, on a second tap like SELL.
	var armed := _shards_armed == uid
	var words := TownS.shards_text(price).to_upper()
	var use := UiTheme.button("USE " + words, "", 14)
	if armed:
		use.text = "SURE?  -%s, -%s GOLD" % [words, BalanceS.fmt(cost)]
	use.name = "ShardMergeButton"
	use.custom_minimum_size = Vector2(0, 46)
	use.disabled = Meta.gold < cost
	use.pressed.connect(_on_shard_merge)
	v.add_child(use)
	if use.disabled:
		v.add_child(_note_left("Needs %s gold as well." % BalanceS.fmt(cost), UiTheme.MUTED))
	elif armed:
		var sure := _note_left("Tap SURE? to merge without a second copy.", UiTheme.AMBER)
		sure.name = "ShardConfirm"
		v.add_child(sure)


func _note_left(text: String, color: Color) -> Label:
	var l := UiTheme.label(text, 12, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


func _on_equip() -> void:
	if Meta.gear_slot(uid) != "":
		Meta.unequip_gear(uid)
	else:
		var target := slot if slot != "" and GearS.fits(Meta.gear_entry(uid)["id"], slot) else ""
		Meta.equip_gear(uid, target)
	_disarm()
	rebuild()
	changed.emit()


func _on_merge() -> void:
	var kept := Meta.merge_gear(uid)
	if kept >= 0:
		Sfx.play("upgrade")
		uid = kept
	_disarm()
	rebuild()
	changed.emit()


func _on_shard_merge() -> void:
	if _shards_armed != uid:
		Sfx.play("button", 0.05, -8.0)
		_disarm()
		_shards_armed = uid
		rebuild()
		return
	if Meta.merge_with_shards(uid):
		Sfx.play("upgrade")
	_disarm()
	rebuild()
	changed.emit()


func _on_sell() -> void:
	## A copy at 2 stars or more, or the last copy of its item, asks for a
	## second tap.
	if _sell_armed != uid and _sell_needs_confirm(uid):
		Sfx.play("button", 0.05, -8.0)
		_disarm()
		_sell_armed = uid
		rebuild()
		return
	_disarm()
	if Meta.sell_gear(uid):
		uid = -1
	rebuild()
	changed.emit()


func _sell_needs_confirm(copy_uid: int) -> bool:
	var g := Meta.gear_entry(copy_uid)
	if g.is_empty():
		return false
	if int(g["star"]) >= 2:
		return true
	for other: Dictionary in Meta.gear:
		if other["id"] == g["id"] and int(other["uid"]) != copy_uid:
			return false
	return true


# ---------------------------------------------------------------- helpers


func _icon(item_id: String, px: float, star := 1) -> TextureRect:
	var r := TextureRect.new()
	r.texture = GearArtS.item_icon(item_id, star)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _style(b: Button, border: Color, width: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = TILE_BG
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(6)
	var down := box.duplicate()
	down.bg_color = TILE_BG.lightened(0.08)
	for state in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(state, box)
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, down)
