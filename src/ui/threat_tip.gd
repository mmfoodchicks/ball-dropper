extends Control
## The first-time tips (docs/THREATS_PLAN.md section 1): the first time ever
## a threat shows up, a small panel names it and says what to do about it
## (ThreatsS.TIPS). One at a time, in the order they were met; Meta.met
## remembers what was shown.
##
## It never stops the game and takes no touches. It keeps off the hero, the
## sticks, the boss bar, the Sieve's aim and gates, and DROP, and moves away
## when the hero or a thumb comes its way. A child of the HUD, so it shares
## the 480x854 gameplay frame and a pause holds its clock.

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")
const JoystickS := preload("res://src/ui/joystick.gd")
const FONT := preload("res://assets/font/DMSans_700Bold.ttf")

## Seconds a tip stays, and the breath before the next one.
const SHOW := 4.5
const GAP := 0.3
## On show this long, it counts as read. One cut short sooner (the run or
## the block ended) comes back the next time the threat is met.
const READ := 1.5
const FADE := 0.18

## Its first place: right under the boss bar. And how low it may go.
const TOP := 102.0
const BOTTOM := 838.0
## The Sieve's aim line and the preview under it end here.
const AIM_END := BalanceS.BOARD_TOP + 336.0
## Kept clear around the hero's feet: the sprite and what it wears.
const HERO_CLEAR := 42.0

const PAD := Vector2(14, 9)
const TEXT_W := 296.0
const NAME_SIZE := 16
const TEXT_SIZE := 14
const NAME_H := 23.0
const ICON_W := 36.0
const NEW_W := 40.0
const AMBER := Color("ffda75")
const VIOLET := Color("c9a6ff")

## Both sticks (main.gd) and the screen insets the HUD had to take (hud.gd).
var sticks: Array = []
var inset_top := 0.0
var inset_bottom := 0.0
## The tip on show ("" for none) and the ones waiting.
var showing := ""
var queue: Array = []

var _t := 0.0
## Time since it took its place, and until the next one may open.
var _here := 0.0
var _rest := 0.0
var _text := ""
var _text_w := TEXT_W
var _box := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The HUD draws its arrows itself: they stay on top.
	show_behind_parent = true
	visible = false
	_box.bg_color = Color(0.035, 0.045, 0.09, 0.9)
	_box.set_border_width_all(2)
	_box.set_corner_radius_all(9)


func meet(id: String) -> void:
	## A threat showed up. Known ones, and ids without a tip (a Splitter's
	## pieces), say nothing.
	if ThreatsS.TIPS.has(id) and id not in Meta.met and id != showing and id not in queue:
		queue.append(id)


func clear() -> void:
	## The fight, the Sieve or the run is over.
	queue.clear()
	showing = ""
	visible = false
	_rest = 0.0


func rect() -> Rect2:
	## Where the tip is, in the gameplay frame (empty when there is none).
	return Rect2(position, size) if visible else Rect2()


func top_end() -> float:
	## The lower edge of a tip in its first place, else 0: the HUD's arrows
	## point from below it.
	return rect().end.y if visible and position.y == TOP + inset_top else 0.0


func _process(delta: float) -> void:
	var hud = get_parent()
	if not hud.visible:
		return
	if hud.arena != null and not hud.arena.hero.alive:
		clear()
	elif showing == "":
		_rest -= delta
		if _rest <= 0.0 and not queue.is_empty():
			_open(queue.pop_front())
	else:
		_step(delta)


func _open(id: String) -> void:
	showing = id
	_t = 0.0
	# What it does, then what to do: a line each when the tip has both.
	_text = str(ThreatsS.TIPS[id][1]).replace(". ", ".\n")
	var name_w := FONT.get_string_size(
		ThreatsS.TIPS[id][0], HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE
	)
	_text_w = TEXT_W
	var body := _measure(_text_w)
	# As narrow as the same lines allow, so no word is left alone on one.
	while _text_w > 150.0 and _measure(_text_w - 4.0).y <= body.y:
		_text_w -= 4.0
	body = _measure(_text_w)
	var wide := maxf(name_w.x + NEW_W, body.x) + _text_x() + PAD.x
	size = Vector2(wide, body.y + NAME_H + PAD.y * 2.0).ceil()
	position.x = floorf((ScreenFit.DESIGN.x - size.x) * 0.5)
	_move()
	queue_redraw()


func _measure(width: float) -> Vector2:
	return FONT.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, width, TEXT_SIZE)


func _step(delta: float) -> void:
	if not visible or not _clear_at(position.y, 0):
		_move()
	if not visible:
		return
	_t += delta
	_here += delta
	if _t >= READ:
		Meta.mark_met(showing)
	modulate.a = clampf(minf(_here, SHOW - _t) / FADE, 0.0, 1.0)
	if _t >= SHOW:
		showing = ""
		visible = false
		_rest = GAP


# ---------------------------------------------------------------- its place


func _move() -> void:
	## Take the best free place; with none, it hides and its clock waits.
	var y := _find_place()
	visible = y >= 0.0
	position.y = y
	_here = 0.0
	modulate.a = 0.0


func _find_place() -> float:
	## In a fight: under the boss bar, else as far from the hero as it can.
	## On the Sieve: the lowest gap in the board that hides no part of it,
	## or at least no gate. -1 when nothing is free.
	var hud = get_parent()
	var top := TOP + inset_top
	var fight: bool = hud.dropper == null
	if fight and _clear_at(top, 0):
		return top
	# Measured from its middle.
	var hero_y := _hero().y - size.y * 0.5 if hud.arena != null else 0.0
	for care: int in [0] if fight else [2, 1, 0]:
		var best := -1.0
		var y := top
		while y <= BOTTOM - inset_bottom - size.y:
			if _clear_at(y, care):
				var far := absf(y - hero_y) > absf(best - hero_y)
				if best < 0.0 or not fight or far:
					best = y
			y += 6.0
		if best >= 0.0:
			return best
	return -1.0


func _clear_at(y: float, care: int) -> bool:
	var here := Rect2(position.x, y, size.x, size.y)
	for r: Rect2 in _keep_off(care):
		if here.intersects(r):
			return false
	return true


func _keep_off(care: int) -> Array:
	## What it must not cover now, in the gameplay frame. With more care,
	## the Sieve's gates too (1), and its pads and portals (2).
	var hud = get_parent()
	var out: Array = []
	if hud.arena != null:
		out.append(Rect2(_hero(), Vector2.ZERO).grow(HERO_CLEAR * maxf(1.0, hud.run.hero_scale)))
	if hud.dropper != null:
		out.append(Rect2(0, 0, ScreenFit.DESIGN.x, AIM_END))
		out.append(hud.drop_button_rect())
		var board: Dictionary = hud.dropper.board
		if care >= 1:
			for gate: Dictionary in board["gates"]:
				out.append(BoardGenS.gate_rect(gate).grow(9.0))
		if care >= 2:
			for jump: Dictionary in board["jumps"]:
				out.append(BoardGenS.jump_rect(jump).grow(9.0))
			for pair: Dictionary in board["portals"]:
				for at: Vector2 in [pair["a"], pair["b"]]:
					out.append(Rect2(at, Vector2.ZERO).grow(BoardGenS.PORTAL_R + 9.0))
	for stick in sticks:
		if stick.active:
			var reach := JoystickS.RADIUS + JoystickS.KNOB_R + 2.0
			out.append(Rect2(stick._origin, Vector2.ZERO).grow(reach))
	return out


func _hero() -> Vector2:
	## Where the hero stands on the screen.
	var arena = get_parent().arena
	return arena.hero.position + arena.position


# ---------------------------------------------------------------- drawing


static func colour(id: String) -> Color:
	## The power's own colour or the enemy's (violet for the night), bright
	## enough to read on the dark panel.
	var col := AMBER if id == "treasure" else VIOLET
	if ThreatsS.POWERS.has(id):
		col = ThreatsS.POWERS[id]["color"]
	elif id in ThreatsS.KINDS:
		col = BalanceS.enemy_def(id)["color"]
	col.v = maxf(col.v, 0.9)
	return col.lightened(0.2)


func _text_x() -> float:
	return PAD.x + (ICON_W if showing in ThreatFX.ICONS else 0.0)


func _draw() -> void:
	if showing == "":
		return
	var col := colour(showing)
	_box.border_color = Color(col, 0.85)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	var x := _text_x()
	if showing in ThreatFX.ICONS:
		# The mark the elite wears, twice its size.
		draw_set_transform(Vector2(PAD.x + 12.0, size.y * 0.5).round(), 0.0, Vector2(2, 2))
		ThreatFX.icon(self, showing, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
	var up := PAD.y + FONT.get_ascent(NAME_SIZE)
	draw_string(FONT, Vector2(x, up), ThreatsS.TIPS[showing][0], 0, -1, NAME_SIZE, col)
	draw_string(
		FONT,
		Vector2(0, up),
		"NEW",
		HORIZONTAL_ALIGNMENT_RIGHT,
		size.x - PAD.x,
		11,
		Color(0.72, 0.78, 0.92)
	)
	draw_multiline_string(
		FONT,
		Vector2(x, PAD.y + NAME_H + FONT.get_ascent(TEXT_SIZE)),
		_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		_text_w,
		TEXT_SIZE,
		-1,
		Color(0.93, 0.95, 1.0)
	)
