extends Button
## One tab of the bottom bar: an icon over a label, an amber glow when
## active, an optional red dot and padlock. The PLAY tab is a raised orb.

var key := ""
var text_label := ""
var icon_name := ""
var locked := false
var active := false:
	set(v):
		active = v
		queue_redraw()
var badge := false:
	set(v):
		badge = v
		queue_redraw()

var _icon: Texture2D
var _lock: Texture2D
var _dot: Texture2D
var _orb: Texture2D


func _ready() -> void:
	name = "Tab" + key.capitalize()
	flat = true
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if icon_name != "":
		_icon = UiTheme.icon_tex(icon_name)
	_lock = UiTheme.icon_tex("padlock")
	_dot = UiTheme.tex("badge")
	_orb = UiTheme.tex("orb")
	pressed.connect(func() -> void: Sfx.play("button", 0.05, -8.0))


func _draw() -> void:
	var cx := size.x * 0.5
	var font := UiTheme.BODY_FONT
	var label_col := UiTheme.MUTED if locked else (UiTheme.CREAM if active else UiTheme.AMBER)
	if key == "play":
		var r := 42.0
		var c := Vector2(cx, 20.0)
		for i in 6:
			var k := 1.0 - i / 6.0
			draw_circle(c, r * 1.5 * k, Color(1.0, 0.75, 0.35, 0.05 if active else 0.03))
		draw_texture_rect(_orb, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
		var tri := PackedVector2Array(
			[c + Vector2(-9, -14), c + Vector2(15, 0), c + Vector2(-9, 14)]
		)
		var big := PackedVector2Array()
		for p in tri:
			big.append(c + (p - c) * 1.22 + Vector2(1, 0))
		draw_colored_polygon(big, Color("3a1806"))
		draw_colored_polygon(tri, Color("6e2c0c"))
		_label(font, text_label, size.y - 10.0, label_col if not active else UiTheme.CREAM)
		return
	if active:
		for i in 6:
			var k := 1.0 - i / 6.0
			_ellipse(Vector2(cx, 32), Vector2(40, 28) * k, Color(1.0, 0.75, 0.35, 0.05))
	if _icon != null:
		var s := 32.0
		var tint := Color(1, 1, 1, 0.85) if not active else Color.WHITE
		draw_texture_rect(_icon, Rect2(cx - s * 0.5, 12, s, s), false, tint)
	if locked:
		draw_texture_rect(_lock, Rect2(cx + 6, 30, 18, 18), false)
	_label(font, text_label, size.y - 10.0, label_col)
	if badge:
		draw_texture_rect(_dot, Rect2(cx + 10, 8, 14, 14), false)


func _label(font: Font, caption: String, baseline: float, col: Color) -> void:
	var fs := 12
	var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2((size.x - w) * 0.5, baseline)
	draw_string_outline(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, UiTheme.INK)
	draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
