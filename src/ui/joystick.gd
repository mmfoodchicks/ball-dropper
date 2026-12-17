extends Control
## Dynamic virtual joystick, used as a pair. The first finger down anywhere
## on screen drives the "move" stick, so one-handed play works with either
## thumb; a second finger, while the move stick is held, drives the "aim"
## stick (auto-aim takes over when it is untouched). The stick appears where
## the finger lands. Mouse works too via Godot's emulate_touch_from_mouse:
## the mouse moves, or aims while WASD/arrows are held (keyboard moving).

const RADIUS := 58.0
const DEADZONE := 0.16
const KNOB_R := 22.0
## Touches above this line belong to the HUD bar (pause button, counters).
const HUD_BOTTOM := 78.0

## "move" or "aim".
@export var role := "move"
## The other stick of the pair; set by main.gd.
var partner = null

var vec := Vector2.ZERO
var active := false

var _touch_index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _wants(touch: InputEventScreenTouch) -> bool:
	## Both sticks see every touch, in either order, so each one checks that
	## its partner has not already claimed this finger.
	if _touch_index != -1 or touch.position.y <= HUD_BOTTOM:
		return false
	if partner != null and partner._touch_index == touch.index:
		return false
	if role == "aim":
		# Aim takes a second finger (the first always moves), or the mouse
		# while the keyboard is already moving the hero.
		return (partner != null and partner.active) or _keyboard_moving()
	return not _keyboard_moving()


static func _keyboard_moving() -> bool:
	for key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		if Input.is_physical_key_pressed(key):
			return true
	return false


func _input(event: InputEvent) -> void:
	# A release over a HUD button may never reach unhandled input.
	if event is InputEventScreenTouch and event.index == _touch_index:
		if not event.pressed or event.canceled:
			_release()


func _unhandled_input(input_event: InputEvent) -> void:
	if not visible:
		return
	# Touches arrive in viewport space. The stick lives in the gameplay
	# frame's CanvasLayer, so work in frame coordinates; a finger in the
	# bands outside the frame still drives the hero.
	var event := make_input_local(input_event)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _wants(touch):
			_touch_index = touch.index
			_origin = touch.position
			_knob = touch.position
			active = true
			vec = Vector2.ZERO
			queue_redraw()
		elif not touch.pressed and touch.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			var delta := (drag.position - _origin).limit_length(RADIUS)
			_knob = _origin + delta
			var raw := delta / RADIUS
			vec = Vector2.ZERO if raw.length() < DEADZONE else raw
			queue_redraw()


func _release() -> void:
	_touch_index = -1
	active = false
	vec = Vector2.ZERO
	queue_redraw()


func reset() -> void:
	_release()


func _draw() -> void:
	if not active:
		return
	draw_circle(_origin, RADIUS, Color(1, 1, 1, 0.06))
	draw_arc(_origin, RADIUS, 0, TAU, 40, Color(1, 1, 1, 0.22), 2.0)
	draw_circle(_knob, KNOB_R, Color(1, 1, 1, 0.16))
	draw_arc(_knob, KNOB_R, 0, TAU, 24, Color(1, 1, 1, 0.4), 2.0)
