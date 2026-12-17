class_name UiToggle
extends Control
## Themed on/off switch (the art is authored at 3x, drawn scaled down).

signal toggled(on: bool)

var on := true:
	set(v):
		if v == on:
			return
		on = v
		queue_redraw()
		toggled.emit(on)

var _on_tex := UiTheme.tex("toggle_on")
var _off_tex := UiTheme.tex("toggle_off")
var _press_at := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(52, 28)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.global_position
		elif event.global_position.distance_to(_press_at) < DragScroll.DRAG_START:
			# A drag that scrolled the list is not a tap.
			on = not on
			Sfx.play("button", 0.05, -8.0)
		accept_event()


func _draw() -> void:
	var r := Rect2((size - Vector2(52, 28)) * 0.5, Vector2(52, 28))
	draw_texture_rect(_on_tex if on else _off_tex, r, false)
