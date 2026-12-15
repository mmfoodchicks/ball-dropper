extends Control
## Pixel skyline, orbiting bank and live character preview in the hangar.
const BalanceS := preload("res://src/balance.gd")
const GLYPHS := {
	"O": [14, 17, 17, 17, 17, 17, 14],
	"R": [30, 17, 17, 30, 20, 18, 17],
	"B": [30, 17, 17, 30, 17, 17, 30],
	"F": [31, 16, 16, 30, 16, 16, 16],
	"A": [14, 17, 17, 31, 17, 17, 17],
	"L": [16, 16, 16, 16, 16, 16, 31],
}
const COIN := preload("res://assets/sprites/ball.png")
var hero_id := "ranger"
var elapsed := 0.0
var sheet: Texture2D


func _ready() -> void:
	custom_minimum_size = Vector2(380, 244)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet = load("res://assets/sprites/anim_%s.png" % hero_id)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	var accent: Color = BalanceS.HERO_COLORS[hero_id]
	var center := Vector2(roundf(size.x / 2), 156)
	for i in 31:
		var sky := Color("101331").lerp(Color("262254"), i / 30.0)
		draw_rect(Rect2(0, i * 8, size.x, 8), sky.lerp(accent, 0.045 * i / 30.0))
	for i in 64:
		var p := Vector2(fmod(i * 157, size.x), fmod(73 * i, 217))
		draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, 0.35 + sin(elapsed * 2 + i) * 0.25))
	for i in 2:
		var base := 213 + 22 * i
		for k in 19:
			var h := 12 + (k * 19 + i * 43) % 58
			var x := k * size.x / 19
			var col := Color("191e44") if i == 0 else Color("101331")
			draw_rect(Rect2(x, base - h, ceilf(size.x / 19), 248 - base + h), col)
			for j in range(5, h - 3, 9):
				if (k + j + i) % 4 == 0:
					draw_rect(Rect2(x + 4, base - h + j, 6, 3), Color(accent, 0.35))
	for i in 4:
		draw_circle(center, 88 - i * 14, Color(accent, 0.045))
	draw_arc(center, 75, 0, TAU, 64, Color(accent, 0.25), 2)
	for i in 4:
		var a := elapsed * 0.42 + i * PI / 2
		draw_arc(center, 75, a, a + 0.44, 12, accent, 2)
		var p := center + Vector2.from_angle(a) * 75
		draw_texture_rect(COIN, Rect2(p.round() - Vector2(9, 9), Vector2(18, 18)), false)
	draw_rect(Rect2(center.x - 80, 216, 160, 11), Color("080c22"))
	draw_rect(Rect2(center.x - 78, 215, 156, 3), accent)
	draw_rect(Rect2(center.x - 54, 230, 108, 2), Color(accent, 0.65))
	var loop := fmod(elapsed, 5.0)
	var row := 0 if loop < 2.5 else 1
	var frame := int(elapsed * 5) % 8 if row == 0 else int((loop - 2.5) * 13) % 8
	if loop > 3.0 and fmod(loop, 0.5) < 0.12:
		row += 2
	draw_texture_rect_region(
		sheet, Rect2(center.x - 80, 83, 160, 160), Rect2(frame * 40, row * 40, 40, 40)
	)
	_logo(center.x)


func _logo(cx: float) -> void:
	var word := "ORBFALL"
	for i in word.length():
		var glyph: Array = GLYPHS[word[i]]
		for y in 7:
			for x in 5:
				if int(glyph[y]) & (16 >> x):
					var xy := Vector2(
						cx - 123 + i * 36 + x * 6 + int((6 - y) / 3.0) * 2, 10 + y * 6
					)
					draw_rect(Rect2(xy + Vector2(0, 4), Vector2(6, 6)), Color("aa492a"))
					var fill := Color("fff9c6").lerp(Color("ffb12e"), y / 6.0)
					draw_rect(Rect2(xy, Vector2(6, 6)), fill)
	var font := get_theme_font("font", "Label")
	draw_string(
		font, Vector2(0, 77), "A  R  E  N  A", HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color.WHITE
	)
