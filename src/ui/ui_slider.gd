class_name UiSlider
extends Control
## Themed 0..1 slider. Drawn here (not HSlider) so the grabber texture,
## authored at 3x, is scaled down instead of drawn at texture size.

signal value_changed(value: float)
signal released

const TRACK_H := 12.0
const GRAB := 26.0

## True while any slider is being dragged, so a DragScroll around it does
## not scroll at the same time.
static var any_held := false

var value := 0.5:
	set(v):
		var nv := clampf(v, 0.0, 1.0)
		if is_equal_approx(nv, value):
			return
		value = nv
		queue_redraw()
		value_changed.emit(value)

var _track := FrameBox.make(UiTheme.tex("slider_track"), 6, 0)
var _fill := FrameBox.make(UiTheme.tex("slider_fill"), 6, 0)
var _grab := UiTheme.tex("slider_grabber")
var _held := false


func _ready() -> void:
	custom_minimum_size = Vector2(160, 36)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(_on_visibility)


func _on_visibility() -> void:
	if not is_visible_in_tree():
		_let_go()


func _exit_tree() -> void:
	_let_go()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_let_go()


func _let_go() -> void:
	## The finger's release may never arrive (page rebuilt, app sent to the
	## background); drop the hold so scrolling keeps working.
	if not _held:
		return
	_held = false
	any_held = false
	released.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var was_held := _held
		_held = event.pressed
		any_held = _held
		if _held:
			_set_from(event.position.x)
		elif was_held:
			released.emit()
		accept_event()
	elif event is InputEventMouseMotion and _held:
		_set_from(event.position.x)
		accept_event()


func _set_from(x: float) -> void:
	var left := GRAB * 0.5
	value = (x - left) / maxf(1.0, size.x - GRAB)


func _draw() -> void:
	var y := (size.y - TRACK_H) * 0.5
	var left := GRAB * 0.5
	var width := size.x - GRAB
	draw_style_box(_track, Rect2(left - 6, y, width + 12, TRACK_H))
	var fx := left + width * value
	if value > 0.0:
		draw_style_box(_fill, Rect2(left - 6, y, fx - left + 12, TRACK_H))
	draw_texture_rect(_grab, Rect2(fx - GRAB * 0.5, (size.y - GRAB) * 0.5, GRAB, GRAB), false)
