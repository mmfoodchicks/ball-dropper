extends RefCounted
## Drawing for the F4 threats (docs/THREATS_ART.md). Each piece uses its
## sheet from assets/sprites when the file is there and a plain drawn shape
## until then, so the art can land one file at a time. Clocks come from the
## simulation, so a pause holds every pose.

const ThreatsS := preload("res://src/threats.gd")
const BALL := preload("res://assets/sprites/ball.png")

const ICONS := ["volatile", "molten", "armoured", "vampiric", "regenerating", "hasted"]
## The rows of mod_fx.png: how each power looks on the body, and an elite
## with three of them.
const LOOKS := ["armoured", "regenerating", "vampiric", "volatile", "molten", "hasted", "triple"]
const MOLTEN_COL := Color("d61f52")

static var _sheets := {}


static func sheet(file: String) -> Texture2D:
	if not _sheets.has(file):
		var path := "res://assets/sprites/%s.png" % file
		_sheets[file] = load(path) if ResourceLoader.exists(path) else null
	return _sheets[file]


static func frame(clock: float, count: int, fps := 10.0) -> int:
	return int(clock * fps) % count


static func look(e, id: String, column: int, alpha: float) -> bool:
	## A power's look on the body of `e`, from its sheet; false without it.
	return over(e, "mod_fx", 48, Vector2i(column, LOOKS.find(id)), alpha)


static func over(e, file: String, cell: int, at: Vector2i, alpha := 1.0) -> bool:
	## One frame of a sheet painted over the 40 px body frame of `e`: the
	## same centre, pixel size and side. False when the sheet isn't there.
	var tex := sheet(file)
	if tex == null:
		return false
	var side: float = e._side() * cell / 40.0
	e.draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if e._flip else 1, 1))
	e.draw_texture_rect_region(
		tex,
		Rect2(-side * 0.5, -side * 0.5, side, side),
		Rect2(at * cell, Vector2(cell, cell)),
		Color(1, 1, 1, alpha)
	)
	e.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	return true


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
	c: CanvasItem, at: Vector2, r: float, clock: float, warm: float, fade: float
) -> void:
	## A patch of molten ground at its real reach: a ring that fills while
	## it warms up, then the live ground.
	var col := MOLTEN_COL
	var live := warm >= 1.0
	var tex := sheet("ground_hostile")
	if tex != null:
		var a := fade if live else 0.35 + 0.3 * warm
		var side := r * 2.6
		# A trail is many patches in a row: each lies another way round and
		# glows in its own time, or the same cracks repeat along it.
		var turn := posmod(hash(Vector2i(at.round())), 8)
		var flip := Vector2(-side if turn & 1 else side, -side if turn & 2 else side)
		c.draw_texture_rect_region(
			tex,
			Rect2(at - Vector2(side, side) * 0.5, flip),
			Rect2(frame(clock + turn * 0.37, 8) * 48, 0, 48, 48),
			Color(1, 1, 1, a),
			turn & 4 != 0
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
			Rect2(mini(7, int(gone * 8)) * 48, 48, 48, 48)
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


static func false_ball(
	c: CanvasItem, clock: float, eyes: int, wiggle: float, flight: float
) -> void:
	## A Mimic in disguise: a ball like any other (pickups.gd: the same hop
	## out, glow and bob), but for its small shadow, a wiggle and, now and
	## then, a pair of eyes (`eyes`: a frame of mimic_eyes.png, below 0 none).
	var up := 24.0 * sin(flight * PI) if flight < 1.0 else absf(sin(clock * 3.0)) * 2.0
	c.draw_circle(Vector2(0, 4), 3.0, Color(0, 0, 0, 0.45))
	c.draw_circle(Vector2(0, -up), 11.0, Color(1.0, 0.855, 0.38, 0.16))
	var at := Vector2(sin(clock * 34.0) * 1.6 * wiggle, -up)
	c.draw_set_transform(at.round(), 0.12 * wiggle, Vector2.ONE)
	c.draw_texture_rect(BALL, Rect2(-8, -8, 16, 16), false)
	var tex := sheet("mimic_eyes")
	if eyes >= 0 and tex != null:
		c.draw_texture_rect_region(tex, Rect2(-8, -8, 16, 16), Rect2(eyes * 16, 0, 16, 16))
	elif eyes >= 0:
		c.draw_rect(Rect2(-4, -2, 3, 2), Color(0.1, 0.05, 0.02))
		c.draw_rect(Rect2(1, -2, 3, 2), Color(0.1, 0.05, 0.02))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


static func sack(e, size: int, clock: float) -> void:
	## A Ball Thief's sack, five sizes, over its shoulder.
	if over(e, "thief_sack", 64, Vector2i(frame(clock, 8), size)) or size <= 0:
		return
	var at := Vector2(9.0 if e._flip else -9.0, -8.0 - 2.0 * size)
	var r := 4.0 + 3.0 * size
	e.draw_circle(at, r, Color("6d4f35"))
	e.draw_circle(at + Vector2(-r, -r) * 0.25, r * 0.6, Color("93704d"))
	e.draw_circle(at + Vector2(0, -r), 2.5, Color("4b3522"))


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


static func body(c: CanvasItem, kind: String, r: float, clock: float, a: float, flip: bool) -> void:
	## A new enemy without its sheet yet: a simple drawn body, told apart by
	## its outline alone.
	var side := -1.0 if flip else 1.0
	var bob := sin(clock * 5.0) * 1.2
	c.draw_set_transform(Vector2(0, r * 0.9), 0, Vector2(1, 0.28))
	c.draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.4 * a))
	c.draw_set_transform(Vector2(0, bob), 0, Vector2(side, 1))
	match kind:
		"magnet":
			_magnet_body(c, r, a)
		"mimic":
			_mimic_body(c, r, clock, a)
		"thief":
			_thief_body(c, r, a)
		_:
			_jelly_body(c, r, clock, a, kind)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


static func _eyes(c: CanvasItem, at: Vector2, gap: float, a: float) -> void:
	for x: float in [-gap, gap]:
		c.draw_circle(at + Vector2(x, 0), 2.2, Color(1, 1, 1, a))
		c.draw_circle(at + Vector2(x + 0.7, 0.3), 1.1, Color(0.08, 0.05, 0.12, a))


static func _jelly_body(c: CanvasItem, r: float, clock: float, a: float, kind: String) -> void:
	## Splitter and its pieces: jelly with a core for each piece inside.
	var skin := Color(0.95, 0.52, 0.72, 0.8 * a)
	var wob := 1.0 + 0.06 * sin(clock * 7.0)
	var pts := PackedVector2Array()
	for i in 18:
		pts.append(Vector2.from_angle(TAU * i / 18.0) * Vector2(r * wob, r / wob))
	c.draw_colored_polygon(pts, skin)
	c.draw_circle(Vector2(-r * 0.35, -r * 0.45), r * 0.2, Color(1, 0.9, 0.95, 0.8 * a))
	var core := Color(0.62, 0.16, 0.4, 0.9 * a)
	if kind == "splitter_bit":
		c.draw_circle(Vector2(0, r * 0.2), r * 0.35, core)
	else:
		# A seam down the middle: it will come apart there.
		c.draw_line(Vector2(0, -r * 0.8), Vector2(0, r * 0.8), Color(1, 0.85, 0.92, 0.7 * a), 1.5)
		for x: float in [-0.45, 0.45]:
			c.draw_circle(Vector2(r * x, r * 0.25), r * 0.3, core)
	_eyes(c, Vector2(0, -r * 0.15), r * 0.35, a)


static func _magnet_body(c: CanvasItem, r: float, a: float) -> void:
	## A walking horseshoe, tips up.
	var iron := Color(0.82, 0.24, 0.28, a)
	c.draw_arc(Vector2(0, r * 0.1), r * 0.72, 0, PI, 16, iron, r * 0.55)
	for x: float in [-0.72, 0.72]:
		c.draw_rect(
			Rect2(r * x - r * 0.275, -r * 0.55, r * 0.55, r * 0.67), Color(0.82, 0.24, 0.28, a)
		)
		c.draw_rect(
			Rect2(r * x - r * 0.275, -r * 0.95, r * 0.55, r * 0.42), Color(0.88, 0.9, 0.96, a)
		)
	_eyes(c, Vector2(0, r * 0.7), r * 0.28, a)


static func _mimic_body(c: CanvasItem, r: float, clock: float, a: float) -> void:
	## The ball, open: teeth above and below a dark mouth.
	var gape := 0.32 + 0.12 * sin(clock * 9.0)
	var gold := Color(1.0, 0.78, 0.26, a)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 13:
		var v := Vector2.from_angle(PI * i / 12.0) * r
		low.append(v + Vector2(0, r * gape))
		top.append(Vector2(v.x, -v.y) - Vector2(0, r * gape))
	c.draw_rect(Rect2(-r * 0.85, -r * gape, r * 1.7, r * gape * 2.0), Color(0.3, 0.03, 0.08, a))
	c.draw_colored_polygon(top, gold)
	c.draw_colored_polygon(low, gold.darkened(0.15))
	for i in 4:
		var x := r * (-0.66 + 0.44 * i)
		var w := r * 0.18
		var y := r * gape
		var bone := Color(1, 1, 0.94, a)
		_poly(c, [Vector2(x - w, -y), Vector2(x + w, -y), Vector2(x, -y + w * 2)], bone)
		_poly(c, [Vector2(x - w, y), Vector2(x + w, y), Vector2(x, y - w * 2)], bone)
	_eyes(c, Vector2(0, -r * (gape + 0.45)), r * 0.35, a)


static func _thief_body(c: CanvasItem, r: float, a: float) -> void:
	## A small hooded runner.
	var cloak := Color(0.36, 0.28, 0.5, a)
	_poly(c, [Vector2(0, -r * 1.2), Vector2(r * 0.95, r), Vector2(-r * 0.95, r)], cloak)
	c.draw_circle(Vector2(0, -r * 0.45), r * 0.62, cloak.lightened(0.12))
	c.draw_circle(Vector2(r * 0.12, -r * 0.4), r * 0.42, Color(0.08, 0.05, 0.12, a))
	_eyes(c, Vector2(r * 0.14, -r * 0.42), r * 0.2, a)
