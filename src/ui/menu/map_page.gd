extends MarginContainer
## The Map page (opened from Play): the scrolling trail (TrailMap) in a
## brass frame, a memory count with no total, a card that opens when a
## lamp, the Lantern or a ring banner is tapped, and a "YOUR WICK" button
## that scrolls back to the hero. See docs/MENU_PLAN.md, The map.

signal back_requested

const BalanceS := preload("res://src/balance.gd")
const StoryS := preload("res://src/story.gd")
const ThreatsS := preload("res://src/threats.gd")
const TrailMapS := preload("res://src/ui/menu/trail_map.gd")

var scroll: DragScroll
var trail: Control
var card: PanelContainer
var home: Button
var hint: Label
var _tween: Tween
var _card_title: Label
var _card_text: Label
## What the ring adds to the fights (ring cards only).
var _card_twist: Label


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
	scroll = DragScroll.new()
	scroll.name = "TrailScroll"
	scroll.show_bar = false
	frame.add_child(scroll)
	trail = TrailMapS.new()
	trail.name = "Trail"
	trail.setup(Meta.area, Meta.area_wins, Meta.selected_character)
	scroll.add_child(trail)

	# Over the night sky at the top of the frame; gone after the first tap.
	hint = UiTheme.label("Tap the Lantern, a lamp or a ring's name to remember.", 11, UiTheme.SOFT)
	hint.name = "MapHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 14
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(hint)
	card = _memory_card()
	holder.add_child(card)
	home = UiTheme.button("YOUR WICK", "", 13)
	home.name = "ReturnButton"
	home.custom_minimum_size = Vector2(118, 38)
	home.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	home.grow_horizontal = Control.GROW_DIRECTION_BOTH
	home.grow_vertical = Control.GROW_DIRECTION_BEGIN
	home.offset_bottom = -14
	home.visible = false
	home.pressed.connect(center_on_hero.bind(true))
	holder.add_child(home)

	var bar := scroll.get_v_scroll_bar()
	bar.changed.connect(_on_range_changed)
	bar.value_changed.connect(_on_scrolled)
	scroll.drag_started.connect(_on_drag_started)
	scroll.resized.connect(func() -> void: _on_scrolled(scroll.scroll_vertical))
	trail.node_tapped.connect(show_memory)
	trail.ring_tapped.connect(show_ring)
	trail.next_tapped.connect(show_next)


func _header() -> HBoxContainer:
	var head := UiTheme.hbox(8)
	var back := UiTheme.button("◂  BACK", "", 14)
	back.name = "BackButton"
	back.custom_minimum_size = Vector2(96, 40)
	back.pressed.connect(func() -> void: back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("THE TRAIL", 24, UiTheme.CREAM, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var count := UiTheme.label(
		memories_line(StoryS.memories_found(Meta.area, Meta.area_wins)), 12, UiTheme.SHARD
	)
	count.name = "MemoryCount"
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(count)
	return head


static func memories_line(found: int) -> String:
	## No total: a total would reveal how far the trail goes.
	if found <= 0:
		return "No memories yet"
	if found == 1:
		return "1 memory recovered"
	return "%d memories recovered" % found


func _on_range_changed() -> void:
	# Keep the view on the hero until the player scrolls it themselves.
	if not trail.has_meta("moved"):
		center_on_hero(false)


func _on_drag_started() -> void:
	## The finger wins: stop following the hero, stop a return in flight,
	## and put the card away so it does not ride over a moving map.
	trail.set_meta("moved", true)
	if _tween != null:
		_tween.kill()
	card.visible = false


func _on_scrolled(v: float) -> void:
	var bar := scroll.get_v_scroll_bar()
	trail.view_top = v
	trail.view_height = scroll.size.y
	trail.scroll_offset = v - maxf(0.0, bar.max_value - bar.page)
	var hero_y: float = trail.hero_pos().y - v
	home.visible = hero_y < 20.0 or hero_y > scroll.size.y - 20.0


func center_on_hero(smooth: bool) -> void:
	var most := maxf(0.0, trail.size.y - scroll.size.y)
	var target := clampf(trail.hero_pos().y - scroll.size.y * 0.55, 0.0, most)
	if smooth:
		if _tween != null:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(scroll, "scroll_vertical", int(target), 0.35).set_trans(
			Tween.TRANS_SINE
		)
	else:
		scroll.scroll_vertical = int(target)


func _memory_card() -> PanelContainer:
	var c := UiTheme.panel("WarmPanel")
	c.name = "MemoryCard"
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN
	c.offset_left = 10
	c.offset_right = -10
	c.offset_bottom = -10
	c.visible = false
	var box := UiTheme.vbox(4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(box)
	_card_title = UiTheme.label("", 15, UiTheme.AMBER, true)
	_card_title.name = "CardTitle"
	box.add_child(_card_title)
	_card_text = UiTheme.label("", 13, UiTheme.CREAM)
	_card_text.name = "CardText"
	_card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_card_text)
	_card_twist = UiTheme.label("", 13, UiTheme.EMBER)
	_card_twist.name = "CardTwist"
	_card_twist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_card_twist)
	var close_hint := UiTheme.label("Tap to close", 11, UiTheme.MUTED)
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(close_hint)
	c.gui_input.connect(_on_card_input)
	return c


func _on_card_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		card.visible = false


func _show_card(title: String, text: String, twist := "") -> void:
	_card_title.text = title
	_card_text.text = text.replace("\n", " ")
	_card_twist.text = twist
	_card_twist.visible = twist != ""
	card.visible = true
	hint.visible = false
	# Zero height; the card grows upward to fit its text (grow BEGIN).
	card.offset_top = card.offset_bottom
	Sfx.play("button", 0.05, -8.0)


func show_memory(step: int) -> void:
	if step == 0:
		_show_card("THE ORBFALL", StoryS.PREMISE)
		return
	var ring: int = TrailMapS.ring_of(step)
	_show_card("MEMORY %d  ·  %s" % [step, StoryS.area_info(ring)["name"]], StoryS.memory(step))


func show_next() -> void:
	## The "?": nothing about what is there, only what opens it.
	_show_card("THE WAY ON", StoryS.objective(Meta.area, Meta.area_wins))


func show_ring(ring: int) -> void:
	var info := StoryS.area_info(ring)
	var text := str(info["intro"])
	if ring == Meta.area:
		text += "\n" + StoryS.objective(Meta.area, Meta.area_wins)
		var pay := roundi(100.0 * (BalanceS.area_gold_mult(ring) - 1.0))
		if pay > 0:
			text += "\nThe Lantern pays +%d%% gold in this ring." % pay
	_show_card("RING %d  ·  %s" % [ring, info["name"]], text, ThreatsS.twist(ring))
