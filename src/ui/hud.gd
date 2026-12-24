extends Control
## In-game HUD: wave counter, HP bar, ball bank, pause button, boss bar and
## the dropper-phase status row + DROP button. Pure display: reads run/arena/
## dropper references each frame; emits button presses to main.

signal pause_pressed
signal drop_pressed

const BalanceS := preload("res://src/balance.gd")
const ThreatTipS := preload("res://src/ui/threat_tip.gd")

## The arrows at the screen's edge (pointers()).
const BALL_ARROW := Color("ffda61")
const ENEMY_ARROW := Color("ff7c83")
const THIEF_ARROW := Color("d9b8ff")

var run = null
var arena = null
var dropper = null
## The first-time tips (main.gd feeds them).
var tip: Control

var _wave_label: Label
var _bank_label: Label
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _hp_text: Label
var _dawn_label: Label
var _boss_row: Control
var _boss_fill: ColorRect
var _pause_btn: Button
var _leave_btn: Button
var _drop_btn: Button
var _drop_info: Label
## The wave clock: a bar under the wave counter, and a note beside it.
var _clock_bg: ColorRect
var _clock_fill: ColorRect
var _clock_note: Label
var _mode := "hidden"
var _bar: ColorRect
var _base_y := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_bar = ColorRect.new()
	_bar.color = Color(0.02, 0.03, 0.06, 0.88)
	_bar.position = Vector2(0, 0)
	_bar.size = Vector2(480, 78)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)

	_wave_label = _label(Vector2(14, 8), 17, Color(1, 1, 1))
	_bank_label = _label(Vector2(14, 44), 19, Color(1.0, 0.84, 0.3))

	_hp_bg = ColorRect.new()
	_hp_bg.color = Color(0, 0, 0, 0.55)
	_hp_bg.position = Vector2(206, 12)
	_hp_bg.size = Vector2(200, 20)
	_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.36, 0.94, 0.55)
	_hp_fill.position = Vector2(208, 14)
	_hp_fill.size = Vector2(196, 16)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_fill)
	_hp_text = _label(Vector2(210, 13), 12, Color(0, 0, 0, 0.8))
	# Dawnlight, at the bar's far end (src/dawnlight.gd).
	_dawn_label = _label(Vector2(330, 13), 12, Color(1.0, 0.86, 0.45))
	_dawn_label.size = Vector2(72, 18)
	_dawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dawn_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.1))
	_dawn_label.add_theme_constant_override("outline_size", 5)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.position = Vector2(424, 8)
	_pause_btn.size = Vector2(48, 48)
	_pause_btn.add_theme_font_size_override("font_size", 16)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	add_child(_pause_btn)

	_boss_row = Control.new()
	_boss_row.position = Vector2(0, 82)
	_boss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_row)
	var boss_bg := ColorRect.new()
	boss_bg.color = Color(0, 0, 0, 0.6)
	boss_bg.position = Vector2(60, 2)
	boss_bg.size = Vector2(360, 12)
	boss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_row.add_child(boss_bg)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(1.0, 0.35, 0.4)
	_boss_fill.position = Vector2(62, 4)
	_boss_fill.size = Vector2(356, 8)
	_boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_row.add_child(_boss_fill)
	_boss_row.visible = false

	_leave_btn = Button.new()
	_leave_btn.position = Vector2(206, 36)
	_leave_btn.size = Vector2(202, 39)
	_leave_btn.add_theme_font_size_override("font_size", 14)
	_leave_btn.pressed.connect(_leave_loot)
	add_child(_leave_btn)

	_drop_btn = Button.new()
	_drop_btn.text = "DROP"
	_drop_btn.position = Vector2(120, 770)
	_drop_btn.size = Vector2(240, 58)
	_drop_btn.add_theme_font_size_override("font_size", 24)
	_drop_btn.pressed.connect(func() -> void: drop_pressed.emit())
	add_child(_drop_btn)

	_drop_info = _label(Vector2(206, 44), 13, Color(0.8, 0.85, 0.95))

	_clock_bg = ColorRect.new()
	_clock_bg.color = Color(0, 0, 0, 0.55)
	_clock_bg.position = Vector2(14, 33)
	_clock_bg.size = Vector2(110, 7)
	_clock_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clock_bg)
	_clock_fill = ColorRect.new()
	_clock_fill.position = Vector2(15, 34)
	_clock_fill.size = Vector2(108, 5)
	_clock_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clock_fill)
	_clock_note = _label(Vector2(130, 28), 11, Color(1.0, 0.55, 0.45))
	for child in get_children():
		_base_y[child] = (child as Control).position.y
	# Last: it finds its own place, so it has no base to move from.
	tip = ThreatTipS.new()
	tip.name = "ThreatTip"
	add_child(tip)
	set_mode("hidden")


func set_insets(top: float, bottom: float) -> void:
	## Parts of the safe-area insets the gameplay frame could not avoid: the
	## top bar grows down past a notch and DROP rises above the gesture bar.
	if _bar == null:
		return
	for child: Control in _base_y:
		if child == _bar:
			continue
		var base: float = _base_y[child]
		child.position.y = base - bottom if child == _drop_btn else base + top
	_bar.size.y = 78.0 + top
	tip.inset_top = top
	tip.inset_bottom = bottom


func _label(pos: Vector2, size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func set_mode(mode: String) -> void:
	_mode = mode
	_leave_btn.visible = false
	queue_redraw()
	visible = mode != "hidden"
	_drop_btn.visible = mode == "dropper"
	_drop_btn.disabled = false
	_drop_info.visible = mode == "dropper"
	_hp_bg.visible = mode == "combat"
	_hp_fill.visible = mode == "combat"
	_hp_text.visible = mode == "combat"
	_dawn_label.visible = false
	_boss_row.visible = false
	_clock_bg.visible = false
	_clock_fill.visible = false
	_clock_note.visible = false


func _process(_delta: float) -> void:
	if run == null or _mode == "hidden":
		return
	_bank_label.text = "BALLS  %s" % BalanceS.fmt(run.sieve_throw())
	if _mode == "combat":
		_wave_label.text = (
			"%sWAVE %d / %d" % ["MEGA  " if run.mega else "", run.wave, run.wave_count]
		)
		var frac: float = run.hp_frac()
		queue_redraw()
		var looting: bool = arena != null and arena.state == "loot"
		_leave_btn.visible = looting and arena.pickups.remaining > 0
		_drop_info.visible = not looting
		if looting:
			_wave_label.text = "COLLECT BALLS"
			_leave_btn.text = "Leave %s behind  >" % BalanceS.fmt(arena.pickups.remaining)
		_drop_info.text = BalanceS.biome_for_wave(run.biomes, run.wave)["name"]
		if run.wave in run.dropper_waves():
			# The last wave of a block: no wave joins it, the Sieve comes next.
			_drop_info.text = "SIEVE NEXT"
		if run.banked > 0:
			# Balls already thrown wait in the bank for the next shop.
			_drop_info.text = "Bank %s   /   %s" % [BalanceS.fmt(run.banked), _drop_info.text]
		if arena != null and arena.pickups.remaining > 0:
			_drop_info.text = "On ground   %s" % BalanceS.fmt(arena.pickups.remaining)
		if run.wave == 1 and arena != null and arena.state == "banner":
			_drop_info.text = "Drag anywhere to move   /   Auto-aim on"
		_hp_fill.size.x = 196.0 * frac
		_hp_fill.color = (Color(0.36, 0.94, 0.55) if frac > 0.35 else Color(1.0, 0.45, 0.35))
		_hp_text.text = "%d / %d" % [int(ceil(run.hp)), int(run.max_hp)]
		_dawn_label.visible = run.dawn > 0
		_dawn_label.text = "DAWN %d" % run.dawn
		_show_clock()
		var boss = arena.boss if arena != null else null
		_boss_row.visible = boss != null
		if boss != null:
			_boss_fill.size.x = 356.0 * clampf(boss.hp / boss.max_hp, 0.0, 1.0)
	elif _mode == "dropper" and dropper != null:
		_wave_label.text = "THE SIEVE"
		var s: Dictionary = dropper.status()
		if s["phase"] != "aim":
			_bank_label.text = "BANK  %s" % BalanceS.fmt(s["collected"])
		match s["phase"]:
			"aim":
				_drop_btn.disabled = false
				_drop_btn.text = "DROP %s" % dropper.drop_label()
				_drop_info.text = "Drag to aim, then tap DROP"
			"dropping":
				_drop_btn.visible = false
				_drop_btn.text = "DROPPING..."
				_drop_info.text = (
					"In play  %s    /    Drag to steer" % BalanceS.fmt(s["in_flight"])
				)
			_:
				_drop_btn.visible = false
				_drop_btn.text = "DONE"
				_drop_info.text = "Banked %s" % BalanceS.fmt(s["collected"])


func _show_clock() -> void:
	## The wave clock under the wave counter. On the last wave before a
	## Sieve no wave joins when it runs out: the enemies go into a frenzy
	## instead, and the bar says so (the line under the HP bar says "SIEVE NEXT").
	var fighting: bool = arena != null and arena.state in ["banner", "fight"]
	var shown: bool = fighting and arena.has_clock()
	_clock_bg.visible = shown
	_clock_fill.visible = shown
	var snoozing: bool = arena != null and arena.snooze_t > 0.0
	_clock_note.visible = (
		fighting and (arena.frantic or snoozing or (shown and not arena.clock_pushes))
	)
	if arena != null and arena.frantic:
		_clock_note.text = "FRENZY!"
	elif snoozing:
		_clock_note.text = "SNOOZE %d" % ceili(arena.snooze_t)
	elif shown and not arena.clock_pushes:
		_clock_note.text = "FRENZY IN"
	if not shown:
		return
	var frac: float = arena.clock_frac()
	_clock_fill.size.x = 108.0 * frac
	var warn: bool = arena.clock_left <= BalanceS.WAVE_CLOCK_WARN
	var col := Color(1.0, 0.78, 0.3) if arena.clock_pushes else Color(0.85, 0.55, 1.0)
	if warn:
		var beat := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 90.0)
		col = Color(1.0, 0.3 * beat, 0.25 * beat)
	_clock_fill.color = col


func drop_button_rect() -> Rect2:
	## Where DROP sits, with a margin, in the gameplay frame (the board uses
	## the same coordinates). A press there must not move the aim.
	return Rect2(_drop_btn.position, _drop_btn.size).grow(10.0)


func _leave_loot() -> void:
	if arena != null and arena.state == "loot":
		arena.finish_looting()


func _draw() -> void:
	if _mode != "combat" or arena == null or not arena.hero.alive:
		return
	for p: Dictionary in pointers():
		_pointer(p["at"], p["color"], p["ball"])


func pointers() -> Array:
	## What the arrows at the screen's edge point to while it is off screen:
	## the nearest balls, the nearest enemy and the Ball Thief, which has an
	## arrow of its own: with a ball once it carries any, blinking when it
	## leaves with them.
	var pos: Vector2 = arena.hero.position
	var out: Array = []
	if arena.pickups.remaining > 0:
		out.append({"at": arena.pickups.closest(pos), "color": BALL_ARROW, "ball": true})
	var target = arena.nearest_enemy(pos, false)
	var thief = arena.director.thief()
	if target != null and target != thief:
		out.append({"at": target.position, "color": ENEMY_ARROW, "ball": false})
	if thief != null:
		var col := THIEF_ARROW
		if thief.brain.way != Vector2.INF and fmod(thief.brain.clock, 0.3) < 0.15:
			col = Color.WHITE
		out.append({"at": thief.position, "color": col, "ball": thief.brain.sack > 0})
	return out


func _pointer(world: Vector2, color: Color, ball: bool) -> void:
	var screen: Vector2 = world + arena.position
	var inset := Rect2(22, 116, 436, 710)
	# A tip up there hides what is behind it: point from below it.
	inset = inset.grow_side(SIDE_TOP, -maxf(0.0, tip.top_end() + 14.0 - inset.position.y))
	if inset.has_point(screen):
		return
	var from: Vector2 = (arena.hero.position + arena.position).clamp(inset.position, inset.end)
	var d := screen - from
	var edge := inset.get_center() + inset.size * 0.5 * d.sign()
	var tx := (edge.x - from.x) / d.x if d.x != 0 else INF
	var ty := (edge.y - from.y) / d.y if d.y != 0 else INF
	var p := (from + d * minf(tx, ty)).round()
	var dir := d.normalized()
	var across := dir.orthogonal() * 6
	draw_circle(p, 11, Color("101322"))
	draw_colored_polygon(
		PackedVector2Array([p + dir * 9, p - dir * 4 + across, p - dir * 4 - across]), color
	)
	if ball:
		draw_circle(p - dir * 10, 5, Color("332415"))
		draw_circle(p - dir * 10, 3, BALL_ARROW)
