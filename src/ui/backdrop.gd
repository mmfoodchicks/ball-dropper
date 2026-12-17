class_name Backdrop
extends Control
## The night sky behind the menus: the generated backdrop scaled to cover
## the screen (sun kept at the top), plus a few drifting embers. With
## `frame_hole` set it becomes the gameplay bands: it draws only outside
## that rect, covering whatever the world draws beyond the 480x854 frame.

const EMBERS := 14

var embers := true
## Gameplay mode: leave this rect (viewport units) uncovered.
var frame_hole := Rect2()

var _tex: Texture2D = UiTheme.tex("backdrop")
var _rng := RandomNumberGenerator.new()
var _parts: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 11
	for i in EMBERS:
		_parts.append(_new_ember(true))


func _new_ember(anywhere: bool) -> Dictionary:
	return {
		"x": _rng.randf(),
		"y": _rng.randf() if anywhere else 1.05,
		"v": _rng.randf_range(0.015, 0.04),
		"r": _rng.randf_range(1.0, 2.2),
		"phase": _rng.randf() * TAU,
	}


func _process(delta: float) -> void:
	if not embers or not is_visible_in_tree() or frame_hole.has_area():
		return
	for i in _parts.size():
		var p: Dictionary = _parts[i]
		p["y"] -= p["v"] * delta
		p["phase"] += delta
		if p["y"] < -0.05:
			_parts[i] = _new_ember(false)
	queue_redraw()


func cover_rect() -> Rect2:
	var ts := _tex.get_size()
	var k := maxf(size.x / ts.x, size.y / ts.y)
	var draw_size := ts * k
	return Rect2(Vector2((size.x - draw_size.x) * 0.5, 0.0), draw_size)


func _draw() -> void:
	var cover := cover_rect()
	if not frame_hole.has_area():
		draw_texture_rect(_tex, cover, false)
		if embers:
			for p: Dictionary in _parts:
				var pos := Vector2(p["x"] * size.x + sin(p["phase"]) * 6.0, p["y"] * size.y)
				var a := 0.35 + 0.25 * sin(p["phase"] * 2.0)
				draw_circle(pos, p["r"] * 2.4, Color(1.0, 0.55, 0.2, a * 0.25))
				draw_circle(pos, p["r"], Color(1.0, 0.85, 0.5, a))
		return
	# Gameplay bands: the four strips around the frame.
	var h := frame_hole
	var strips := [
		Rect2(0, 0, size.x, h.position.y),
		Rect2(0, h.end.y, size.x, size.y - h.end.y),
		Rect2(0, h.position.y, h.position.x, h.size.y),
		Rect2(h.end.x, h.position.y, size.x - h.end.x, h.size.y),
	]
	var ts := _tex.get_size()
	for r: Rect2 in strips:
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		var src := Rect2((r.position - cover.position) / cover.size * ts, r.size / cover.size * ts)
		draw_texture_rect_region(_tex, r, src)
	# A brass hairline where the frame meets the bands.
	draw_rect(h.grow(1.0), Color(0.73, 0.53, 0.23, 0.55), false, 1.0)
