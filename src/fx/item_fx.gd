extends RefCounted
## Shared 16px loops. Use simulation clocks so a pause holds every pose.

enum Cue { MARK, CORK, STARTLE, SHIELD, HEAL, WING, MINE, ECHO, SHARD, THORN, HOURGLASS, GEM }
const CUES := preload("res://assets/sprites/item_cues.png")
const SHEET := preload("res://assets/sprites/item_fx.png")
const FIRE := 0
const BLIGHT := 1
const FROST := 2
const SPARK := 3


static func stamp(canvas: Node2D, row: int, at: Vector2, clock: float, alpha := 1.0) -> void:
	var frame := int(clock * 12) % 8
	canvas.draw_texture_rect_region(
		SHEET,
		Rect2(at.round() - Vector2(8, 8), Vector2(16, 16)),
		Rect2(frame * 16, row * 16, 16, 16),
		Color(1, 1, 1, alpha)
	)


static func ailments(canvas: Node2D, status, r: float, clock: float) -> void:
	if status.mark_t > 0:
		cue(canvas, Cue.MARK, Vector2(0, -r - 7), minf(1, status.mark_t * 5))
	if status.corked():
		cue(canvas, Cue.CORK, Vector2(-r, -5))
	if status.startle_t > 0:
		cue(canvas, Cue.STARTLE, Vector2(r, -r - 5 + sin(clock * 15) * 2))
	if status.burning():
		stamp(canvas, FIRE, Vector2(-0.72, 0.4) * r, clock)
	if status.blight > 0 and not status.blighted():
		for i in status.blight:
			canvas.draw_rect(Rect2(r - 2, -4 * i, 3, 3), Color("b6ff49"))
	if status.blighted():
		stamp(canvas, BLIGHT, Vector2(0.88, -0.38) * r, clock)
	if status.frozen():
		stamp(canvas, FROST, Vector2(-0.55, 0.62) * r, clock)
		stamp(canvas, FROST, Vector2(0.55, 0.62) * r, clock + 0.3)
	elif status.chill_stacks > 0:
		stamp(canvas, FROST, Vector2(-0.68, 0.48) * r, clock, 0.78)


static func cue(canvas: Node2D, glyph: Cue, at: Vector2, alpha := 1.0) -> void:
	canvas.draw_texture_rect_region(
		CUES,
		Rect2(at.round() - Vector2(8, 8), Vector2(16, 16)),
		Rect2(glyph * 16, 0, 16, 16),
		Color(1, 1, 1, alpha)
	)
