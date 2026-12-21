extends RefCounted
## Drawing for the F4 threats (docs/THREATS_ART.md). Each piece uses its
## sheet from assets/sprites when the file is there and a plain drawn shape
## until then, so the art can land one file at a time. Clocks come from the
## simulation, so a pause holds every pose.

const ThreatsS := preload("res://src/threats.gd")
const BALL := preload("res://assets/sprites/ball.png")

const ICONS := ["volatile", "molten", "armoured", "vampiric", "regenerating", "hasted"]
## Hostile ground: the colours of the molten trail and the dark pools.
const MOLTEN_COL := Color("d61f52")
const DARK_COL := Color("7a3fd0")

static var _sheets := {}


static func sheet(file: String) -> Texture2D:
	if not _sheets.has(file):
		var path := "res://assets/sprites/%s.png" % file
		_sheets[file] = load(path) if ResourceLoader.exists(path) else null
	return _sheets[file]


static func frame(clock: float, count: int, fps := 10.0) -> int:
	return int(clock * fps) % count


static func icon(c: CanvasItem, id: String, at: Vector2, alpha := 1.0) -> void:
	## A power's 12 px mark: over the elite's bar and in its tip.
	var tex := sheet("mod_icons")
	at = at.round()
	if tex != null:
		var from := Rect2(ICONS.find(id) * 12, 0, 12, 12)
		c.draw_texture_rect_region(
			tex, Rect2(at - Vector2(6, 6), Vector2(12, 12)), from, Color(1, 1, 1, alpha)
		)
		return
	var col := Color(ThreatsS.POWERS[id]["color"], alpha)
	c.draw_circle(at, 7.0, Color(0.05, 0.05, 0.1, 0.8 * alpha))
	match id:
		"volatile":
			c.draw_circle(at + Vector2(0, 1), 3.5, col)
			c.draw_line(at + Vector2(1, -3), at + Vector2(4, -6), Color(1, 0.9, 0.5, alpha), 2.0)
		"molten":
			_poly(c, [at + Vector2(0, -5), at + Vector2(4, 2), at + Vector2(-4, 2)], col)
			c.draw_circle(at + Vector2(0, 2), 3.8, col)
		"armoured":
			var shield := [Vector2(-4, -4), Vector2(4, -4), Vector2(4, 1), Vector2(0, 5)]
			_poly(c, (shield + [Vector2(-4, 1)]).map(func(p): return at + p), col)
		"vampiric":
			_poly(c, [at + Vector2(-5, -3), at + Vector2(-1, -3), at + Vector2(-3, 4)], col)
			_poly(c, [at + Vector2(1, -3), at + Vector2(5, -3), at + Vector2(3, 4)], col)
		"regenerating":
			c.draw_rect(Rect2(at - Vector2(1.5, 5), Vector2(3, 10)), col)
			c.draw_rect(Rect2(at - Vector2(5, 1.5), Vector2(10, 3)), col)
		"hasted":
			for x: float in [-4.0, 0.0]:
				var tip := at + Vector2(x + 4, 0)
				c.draw_line(at + Vector2(x, -4), tip, col, 2.0)
				c.draw_line(at + Vector2(x, 4), tip, col, 2.0)


static func _poly(c: CanvasItem, pts: Array, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(pts), col)


static func patch(
	c: CanvasItem, kind: int, at: Vector2, r: float, clock: float, warm: float, fade: float
) -> void:
	## A patch of hostile ground at its real reach: a ring that fills while
	## it warms up, then the live ground.
	var col := MOLTEN_COL if kind == 0 else DARK_COL
	var live := warm >= 1.0
	var tex := sheet("ground_hostile")
	if tex != null:
		var a := fade if live else 0.35 + 0.3 * warm
		var side := r * 2.6
		c.draw_texture_rect_region(
			tex,
			Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)),
			Rect2(frame(clock, 8) * 48, kind * 48, 48, 48),
			Color(1, 1, 1, a)
		)
	elif live:
		var beat := 0.85 + 0.15 * sin(clock * 11.0 + at.x)
		c.draw_circle(at, r, Color(col, 0.42 * fade))
		c.draw_circle(at, r * 0.6 * beat, Color(col.lightened(0.35), 0.5 * fade))
	else:
		c.draw_circle(at, r * warm, Color(col, 0.2))
	c.draw_arc(at, r, 0, TAU, 20, Color(col.lightened(0.2), (0.85 if live else 0.5) * fade), 1.5)


static func charge(c: CanvasItem, at: Vector2, r: float, left: float, fuse: float) -> void:
	## What a Volatile elite leaves: its blast ring, closing as it counts.
	var gone := clampf(1.0 - left / fuse, 0.0, 1.0)
	var beat := 0.5 + 0.5 * sin(gone * gone * 60.0)
	var col: Color = ThreatsS.POWERS["volatile"]["color"]
	c.draw_circle(at, r, Color(col, 0.08 + 0.08 * beat))
	c.draw_arc(at, r, 0, TAU, 48, Color(col, 0.85), 2.0)
	c.draw_arc(at, r * (1.0 - gone), 0, TAU, 40, Color(col.lightened(0.4), 0.7), 1.5)
	var tex := sheet("ground_hostile")
	if tex != null:
		c.draw_texture_rect_region(
			tex,
			Rect2(at - Vector2(24, 24), Vector2(48, 48)),
			Rect2(mini(7, int(gone * 8)) * 48, 96, 48, 48)
		)
		return
	c.draw_circle(at, 6.0 + 3.0 * beat, col)
	c.draw_circle(at, 3.0, Color(1.0, 0.92, 0.6))


static func field(c: CanvasItem, r: float, clock: float, strength: float) -> void:
	## A Magnet's field: rings that close in on it, at the real reach.
	var col := Color(0.5, 0.72, 1.0)
	c.draw_circle(Vector2.ZERO, r, Color(col, 0.05 * strength))
	c.draw_arc(Vector2.ZERO, r, 0, TAU, 56, Color(col, 0.55 * strength), 1.5)
	for i in 3:
		var at := 1.0 - fmod(clock * 0.7 + i / 3.0, 1.0)
		c.draw_arc(Vector2.ZERO, r * at, 0, TAU, 40, Color(col, 0.3 * at * strength), 1.5)


static func false_ball(c: CanvasItem, clock: float, blink: bool, wiggle: float) -> void:
	## A Mimic in disguise: a ball like any other, but for its small shadow,
	## a wiggle and, now and then, a pair of eyes.
	c.draw_circle(Vector2(0, 4), 3.0, Color(0, 0, 0, 0.45))
	c.draw_circle(Vector2.ZERO, 11.0, Color(1.0, 0.86, 0.38, 0.16))
	c.draw_set_transform(Vector2(sin(clock * 34.0) * 1.6 * wiggle, 0), 0.12 * wiggle, Vector2.ONE)
	c.draw_texture_rect(BALL, Rect2(-8, -8, 16, 16), false)
	if blink:
		c.draw_rect(Rect2(-4, -2, 3, 2), Color(0.1, 0.05, 0.02))
		c.draw_rect(Rect2(1, -2, 3, 2), Color(0.1, 0.05, 0.02))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


static func sack(c: CanvasItem, size: int, at: Vector2) -> void:
	## A Ball Thief's sack, five sizes, over its shoulder.
	var tex := sheet("thief_sack")
	if tex != null:
		c.draw_texture_rect_region(
			tex, Rect2(at - Vector2(16, 16), Vector2(32, 32)), Rect2(size * 32, 0, 32, 32)
		)
		return
	if size <= 0:
		return
	var r := 4.0 + 3.0 * size
	c.draw_circle(at, r, Color("6d4f35"))
	c.draw_circle(at + Vector2(-r, -r) * 0.25, r * 0.6, Color("93704d"))
	c.draw_circle(at + Vector2(0, -r), 2.5, Color("4b3522"))


static func way_out(c: CanvasItem, at: Vector2, clock: float) -> void:
	## The hole a Ball Thief leaves by.
	var tex := sheet("thief_exit")
	if tex != null:
		c.draw_texture_rect_region(
			tex,
			Rect2(at - Vector2(24, 24), Vector2(48, 48)),
			Rect2(frame(clock, 8) * 48, 0, 48, 48)
		)
		return
	for i in 3:
		var from := clock * (2.0 + i) + i * 2.0
		c.draw_arc(at, 20.0 - 5.0 * i, from, from + PI * 1.4, 18, Color(0.7, 0.5, 1.0, 0.8), 2.5)
	c.draw_circle(at, 8.0, Color(0.08, 0.03, 0.14, 0.9))
