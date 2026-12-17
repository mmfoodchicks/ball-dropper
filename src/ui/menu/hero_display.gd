extends Control
## The chosen hero standing on a lantern-lit pedestal: the pixel-art sprite
## sheet animated at an integer scale (nearest filtering), over a smooth
## glow and stone-and-brass pedestal.

const FRAME := 40
const PIXEL_SCALE := 5

var hero_id := "ranger":
	set(v):
		hero_id = v
		_sheet = load("res://assets/sprites/anim_%s.png" % hero_id)
		queue_redraw()
var locked := false:
	set(v):
		locked = v
		queue_redraw()

var _sheet: Texture2D
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(240, 236)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _sheet == null:
		_sheet = load("res://assets/sprites/anim_%s.png" % hero_id)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var cx := roundf(size.x * 0.5)
	var ped_y := size.y - 26.0
	# Warm light pooling on the pedestal.
	for i in 6:
		var k := 1.0 - i / 6.0
		_ellipse(Vector2(cx, ped_y), Vector2(150, 46) * k, Color(1.0, 0.72, 0.3, 0.05 + 0.03 * i))
	for i in 5:
		var k := 1.0 - i / 5.0
		_ellipse(Vector2(cx, ped_y - 92), Vector2(110, 120) * k, Color(1.0, 0.5, 0.2, 0.025))
	# Pedestal: ink rim, brass band, lit stone top.
	_ellipse(Vector2(cx, ped_y + 6), Vector2(92, 26), Color("08060c"))
	_ellipse(Vector2(cx, ped_y + 4), Vector2(89, 23), Color("6a4520"))
	_ellipse(Vector2(cx, ped_y), Vector2(89, 22), Color("08060c"))
	_ellipse(Vector2(cx, ped_y - 1), Vector2(86, 19), Color("8a6c62"))
	_ellipse(Vector2(cx, ped_y - 3), Vector2(78, 14), Color("a88a7a"))
	_ellipse(Vector2(cx, ped_y - 3), Vector2(40, 7), Color(1.0, 0.85, 0.55, 0.35))
	# The hero: idle, a few steps, idle again.
	var tick := int(_t * 10.0) % 32
	var row := 0 if tick < 8 else (1 if tick < 24 else 0)
	var frame := tick % 8
	var px := FRAME * PIXEL_SCALE
	var dst := Rect2(cx - px * 0.5, ped_y - px + 18.0, px, px)
	var tint := Color(0.25, 0.22, 0.32) if locked else Color.WHITE
	draw_texture_rect_region(_sheet, dst, Rect2(frame * FRAME, row * FRAME, FRAME, FRAME), tint)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
