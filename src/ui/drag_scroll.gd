class_name DragScroll
extends ScrollContainer
## Vertical list that scrolls by dragging anywhere on it, buttons included,
## with a fling. Godot's own touch scrolling only works on touchscreens and
## stops at buttons, so it is turned off and this handles mouse events
## (which Android also emulates from touch). A press only becomes a drag
## after DRAG_START px; when it does, any button under the finger is
## cancelled so lifting the finger never fires it.
##
## Depends on input_devices/pointing/emulate_mouse_from_touch (on by
## default, project.godot) and on scroll_deadzone switching off Godot's own
## touch scrolling. Keep both if this is ever reworked.

signal drag_started

const DRAG_START := 10.0
const FRICTION := 5.0
## A drag that pauses this long before the finger lifts does not fling.
const FLING_STALE_MS := 80

## Set while a modal covers the pages, so a drag on the modal does not
## scroll the page underneath (this runs in _input, before the GUI).
static var blocked := false

## Show the scroll bar (lists) or hide it (the trail map).
var show_bar := true

var _tracking := false
var _dragging := false
var _start := Vector2.ZERO
var _start_scroll := 0.0
var _last_y := 0.0
var _velocity := 0.0
var _fling := 0.0
var _last_motion_ms := 0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = (
		ScrollContainer.SCROLL_MODE_AUTO if show_bar else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	)
	scroll_deadzone = 1000000
	set_process(true)


func is_dragging() -> bool:
	return _dragging


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_tracking = false
		_dragging = false
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_tracking = _contains(mb.position) and not blocked
			_dragging = false
			_start = mb.position
			_start_scroll = scroll_vertical
			_last_y = mb.position.y
			_velocity = 0.0
			_fling = 0.0
		else:
			if _dragging and Time.get_ticks_msec() - _last_motion_ms < FLING_STALE_MS:
				_fling = _velocity
			_tracking = false
			_dragging = false
	elif event is InputEventMouseMotion and _tracking:
		var mm := event as InputEventMouseMotion
		if UiSlider.any_held:
			_tracking = false
			return
		if not _dragging and mm.position.distance_to(_start) > DRAG_START:
			_dragging = true
			_cancel_buttons(self)
			drag_started.emit()
		if _dragging:
			var dy := mm.position.y - _last_y
			_velocity = lerpf(_velocity, -dy / maxf(get_process_delta_time(), 1.0 / 120.0), 0.4)
			scroll_vertical = int(_start_scroll - (mm.position.y - _start.y))
		_last_y = mm.position.y
		_last_motion_ms = Time.get_ticks_msec()


func _process(delta: float) -> void:
	if _dragging or absf(_fling) < 20.0:
		_fling = 0.0
		return
	scroll_vertical += int(_fling * delta)
	_fling *= exp(-FRICTION * delta)


func _contains(viewport_pos: Vector2) -> bool:
	# Mouse events arrive in viewport space; this control may sit in a
	# CanvasLayer, so go through its full canvas transform.
	var local := get_global_transform_with_canvas().affine_inverse() * viewport_pos
	return Rect2(Vector2.ZERO, size).has_point(local)


static func _cancel_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			var b := child as BaseButton
			if not b.disabled:
				# set_disabled resets the press in progress.
				b.disabled = true
				b.disabled = false
		_cancel_buttons(child)
