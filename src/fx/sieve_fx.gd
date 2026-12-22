extends RefCounted
## Drawing for the Sieve's F4 threats, the treasure ball and the cursed gate
## (docs/THREATS_PLAN.md section 4). Like threat_fx.gd, each piece uses its
## sheet from assets/sprites when the file is there and a plain drawn shape
## until then. The clock is the simulation's, so a pause holds every pose.
##  - treasure_ball.png: 8 frames of 24 px, plain gold on row 0, with a
##    Shard in it on row 1.
##  - gate_cursed.png: 8 frames of 96x32, hungry on row 0, open on row 1,
##    stretched to the gate's width.

const ThreatFx := preload("res://src/fx/threat_fx.gd")
const GOLD := Color("ffd257")
const SHARD := Color("cc8cff")
const CURSE := Color("ff4668")
const MOUTH := Color(0.14, 0.01, 0.07)
const BONE := Color(1.0, 0.93, 0.84)
const PLATE := Color(0.05, 0.06, 0.1)
## How long the cursed gate's opening shines.
const OPENING := 0.8
const GEM := [Vector2(0, -7), Vector2(5, 0), Vector2(0, 7), Vector2(-5, 0)]

# ---------------------------------------------------------------- treasure ball


static func treasure(c: CanvasItem, at: Vector2, shard: bool, clock: float, size := 1.0) -> void:
	## Bigger and brighter than the pour, so the eye can follow one ball. One
	## that holds a Shard shines violet, with the gem set in its gold.
	var shine := SHARD if shard else GOLD
	var beat := 0.5 + 0.5 * sin(clock * 7.0)
	c.draw_circle(at, (16.0 + 3.0 * beat) * size, Color(shine, 0.3 if shard else 0.16))
	for i in 4:
		var ray := Vector2.from_angle(clock * 1.7 + i * PI * 0.5) * size
		c.draw_line(at + ray * 9.0, at + ray * (14.0 + 3.0 * beat), Color(shine, 0.8), 2.0)
	var tex := ThreatFx.sheet("treasure_ball")
	if tex != null:
		var side := 24.0 * size
		c.draw_texture_rect_region(
			tex,
			Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)),
			Rect2(ThreatFx.frame(clock, 8) * 24, 24 if shard else 0, 24, 24)
		)
		return
	c.draw_circle(at, 9.5 * size, Color(1, 1, 1, 0.95))
	c.draw_circle(at, 8.0 * size, GOLD.darkened(0.25))
	c.draw_circle(at, 5.5 * size, GOLD.lightened(0.45))
	if shard:
		_poly(c, at, GEM, size, SHARD.darkened(0.45))
		_poly(c, at, GEM, size * 0.55, SHARD.lightened(0.3))
	else:
		c.draw_circle(at, 2.5 * size, GOLD.darkened(0.25))


static func _poly(c: CanvasItem, at: Vector2, pts: Array, size: float, col: Color) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(at + p * size)
	c.draw_colored_polygon(out, col)


static func tag(
	c: CanvasItem, font: Font, at: Vector2, text: String, size: int, col: Color
) -> void:
	## Text centred on `at`, on a dark plate.
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var h := size + 4.0
	c.draw_rect(Rect2(at.x - w * 0.5 - 5.0, at.y - h * 0.5, w + 10.0, h), Color(PLATE, 0.8 * col.a))
	var pos := at + Vector2(-w * 0.5, size * 0.36)
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func promise(c: CanvasItem, font: Font, at: Vector2, shard: bool, clock: float) -> void:
	## Until the pour ends: this board has one, and it comes last.
	treasure(c, at + Vector2(9, -5), shard, clock, 0.75)
	var text := "TREASURE BALL DROPS LAST"
	var col := (SHARD if shard else GOLD).lightened(0.2)
	c.draw_string(font, at + Vector2(24, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)


static func ready(
	c: CanvasItem, font: Font, at: Vector2, shard: bool, clock: float, left: float
) -> void:
	## It hangs at the aim; the ring runs out as the moment to steer does.
	treasure(c, at, shard, clock)
	var col := SHARD if shard else GOLD
	c.draw_arc(at, 23.0, 0.0, TAU, 32, Color(col, 0.25), 3.0)
	c.draw_arc(at, 23.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(left, 0.0, 1.0), 32, col, 3.0)
	# Beside it, on the side with room.
	tag(c, font, at + Vector2(74.0 if at.x < 330.0 else -74.0, 0.0), "AIM IT!", 20, col)


# ---------------------------------------------------------------- cursed gate


static func cursed_gate(c: CanvasItem, rect: Rect2, gate: Dictionary, clock: float) -> void:
	## Hungry: a dark mouth whose teeth snap while it eats, filling with gold
	## as its toll is paid. Open: a gold gate, its teeth folded away.
	var a: float = gate["fade"]
	var hungry: bool = gate["type"] == "sub"
	var tex := ThreatFx.sheet("gate_cursed")
	if tex != null:
		var from := Rect2(ThreatFx.frame(clock, 8) * 96, 0 if hungry else 32, 96, 32)
		c.draw_texture_rect_region(tex, rect.grow(5.0), from, Color(1, 1, 1, a))
	else:
		var beat := 0.5 + 0.5 * sin(clock * (3.0 if hungry else 6.0))
		var bite := (0.5 + 0.5 * sin(clock * 30.0)) * minf(1.0, float(gate["flash"]) * 2.0)
		var col := CURSE if hungry else GOLD
		c.draw_rect(rect.grow(4.0), Color(col, (0.12 + 0.12 * beat) * a))
		c.draw_rect(rect, Color(MOUTH if hungry else GOLD.darkened(0.55), 0.9 * a))
		_teeth(c, rect, 8.0 - 12.0 * bite if hungry else 3.0, Color(BONE if hungry else GOLD, a))
		c.draw_rect(rect, Color(col, a), false, 2.0 if hungry else 3.0)
	if hungry:
		var fed := 1.0 - int(gate["counter"]) / float(maxi(1, int(gate["toll"])))
		var bar := rect.grow(-2.0)
		bar.size.x *= clampf(fed, 0.0, 1.0)
		c.draw_rect(bar, Color(GOLD, 0.55 * a))
		return
	var since := (clock - float(gate.get("opened", -OPENING))) / OPENING
	if since < 1.0:
		_shine(c, rect, since)


static func _teeth(c: CanvasItem, rect: Rect2, reach: float, col: Color) -> void:
	## A row on each long side, pointing out by `reach` px (below 0: shut).
	var n := maxi(4, int(rect.size.x / 10.0))
	var w := rect.size.x / n
	for i in n:
		var x := rect.position.x + w * i
		for side: float in [-1.0, 1.0]:
			var y := rect.position.y if side < 0.0 else rect.end.y
			var tip := Vector2(x + w * 0.5, y + side * reach)
			c.draw_line(Vector2(x + 1.0, y), tip, col, 2.0)
			c.draw_line(tip, Vector2(x + w - 1.0, y), col, 2.0)


static func _shine(c: CanvasItem, rect: Rect2, t: float) -> void:
	## The moment it opens: light up the lane and rings that fly out.
	var up := Rect2(rect.position - Vector2(0, 150.0 * t), Vector2(rect.size.x, 150.0 * t))
	c.draw_rect(up, Color(GOLD, 0.35 * (1.0 - t)))
	for i in 3:
		var u := t * 1.4 - 0.2 * i
		if u > 0.0 and u < 1.0:
			c.draw_rect(rect.grow(46.0 * u), Color(GOLD.lightened(0.3), 1.0 - u), false, 3.0)


static func cursed_label(c: CanvasItem, font: Font, at: Vector2, gate: Dictionary) -> void:
	## Both halves while it is hungry: the toll left, and the × it becomes.
	var a: float = gate["fade"]
	tag(c, font, at, "-%d" % int(gate["counter"]), 18, Color(CURSE.lightened(0.45), a))
	tag(c, font, at + Vector2(0, 25), "x%d" % int(gate["cursed"]), 18, Color(GOLD, a))
