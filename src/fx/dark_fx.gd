extends RefCounted
## Drawing for the dark (src/combat/night.gd): the veil beyond the hero's
## light and what still shows through it. `c` is the night's node, whose
## origin is the hero. No shader: the veil is one mesh that never changes.

const ThreatsS := preload("res://src/threats.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")

## Night blue, never black: phones are used outdoors.
const NIGHT := Color(0.025, 0.03, 0.09)
## The light's edge softens over this many px.
const SOFT := 40.0
## Past any corner of the screen, wherever the hero stands.
const REACH := 1500.0
const SPOKES := 72
const BANDS := 6

## The light's own warmth (twice this at the hero), enough to tell it from
## the darkest floor.
const LAMP := Color(1.0, 0.82, 0.55, 0.06)
const GOLD := Color("ffd45e")
const EMBER := Color("ff7a5c")
const SHOT := Color(1.0, 0.36, 0.48, 0.42)
const MOLTEN := Color("ea3c6b")
const VOLATILE := Color("ff9d3c")
const HAZARD := Color(1.0, 0.45, 0.2)

static var _veil: ArrayMesh = null
static var _spot: GradientTexture2D = null


static func falloff(d: float) -> float:
	## How much of the dark lies d px from the hero, 0 to 1.
	return smoothstep(ThreatsS.DARK_LIGHT - SOFT, ThreatsS.DARK_LIGHT, d)


static func veil(c: CanvasItem, shade: float) -> void:
	## The dark falls inward: the light is a little wider until it is all
	## there.
	if _veil == null:
		_veil = _make_veil()
	var wide := lerpf(1.5, 1.0, shade)
	var at := Transform2D(0.0, Vector2.ONE * wide, 0.0, Vector2.ZERO)
	c.draw_mesh(_veil, null, at, Color(1, 1, 1, shade))


static func _make_veil() -> ArrayMesh:
	## Rings of triangles: the lamp's warmth in the middle, then darker from
	## band to band, then the night out to REACH.
	var radii: Array[float] = [1.0]
	for i in BANDS + 1:
		radii.append(ThreatsS.DARK_LIGHT - SOFT + SOFT * i / BANDS)
	radii.append(REACH)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	for r in radii:
		var lamp := Color(LAMP, LAMP.a * (1.0 if r > 1.0 else 2.0))
		var col := lamp.blend(Color(NIGHT, ThreatsS.DARK_SHADE * falloff(r)))
		for i in SPOKES:
			points.append(Vector2.from_angle(TAU * i / SPOKES) * r)
			colors.append(col)
	for band in radii.size() - 1:
		for i in SPOKES:
			var a := band * SPOKES + i
			var b := band * SPOKES + (i + 1) % SPOKES
			faces.append_array([a, b, a + SPOKES, b, b + SPOKES, a + SPOKES])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_COLOR] = colors
	parts[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


static func glow(c: CanvasItem, at: Vector2, r: float, col: Color, a: float) -> void:
	## A soft round light.
	if a <= 0.0:
		return
	if _spot == null:
		_spot = _make_spot()
	var box := Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0)
	c.draw_texture_rect(_spot, box, false, Color(col, col.a * a))


static func _make_spot() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex


static func eye_frame(at: Vector2, blink: bool) -> int:
	## The sheet's frames: 0 open, 1 looking left, 2 looking right, 3
	## blinking. `at` is seen from the hero, whom the eyes follow.
	if blink:
		return 3
	if absf(at.x) < absf(at.y) * 0.5:
		return 0
	return 1 if at.x > 0.0 else 2


static func eyes(
	c: CanvasItem, at: Vector2, side: float, elite: bool, blink: bool, a: float
) -> void:
	## All that shows of an enemy whose body is `side` px wide: gold for an
	## elite, the ones whose fall brings the light back. The colour comes
	## from here, so dark_eyes.png is painted in white.
	var col := GOLD if elite else EMBER
	glow(c, at, side * 0.4, Color(col, 0.4), a)
	var tex := ThreatFX.sheet("dark_eyes")
	if tex != null:
		# The same pixel size as the body's 40 px frame.
		var cell := Vector2.ONE * side * 16.0 / 40.0
		var from := Rect2(eye_frame(at, blink) * 16, 0, 16, 16)
		c.draw_texture_rect_region(tex, Rect2(at - cell * 0.5, cell), from, Color(col, a))
		return
	var size := 2.7 if elite else 1.9
	var middle := at - at.normalized() * 2.0
	for x: float in [-side * 0.09, side * 0.09]:
		var eye := middle + Vector2(x, 0)
		if blink:
			c.draw_line(eye - Vector2(size, 0), eye + Vector2(size, 0), Color(col, 0.6 * a), 1.0)
			continue
		c.draw_circle(eye, size, Color(col, a))
		c.draw_circle(eye, size * 0.5, Color(1.0, 1.0, 0.9, a))


static func glint(c: CanvasItem, at: Vector2, clock: float, a: float) -> void:
	## A ball on the ground: a faint gold star that twinkles.
	if a <= 0.0:
		return
	var beat := 0.5 + 0.5 * sin(clock * 3.0 + at.x * 0.13)
	var ink := Color(GOLD, (0.3 + 0.35 * beat) * a)
	var arm := 3.0 + 2.5 * beat
	c.draw_line(at - Vector2(arm, 0), at + Vector2(arm, 0), ink, 1.5)
	c.draw_line(at - Vector2(0, arm), at + Vector2(0, arm), ink, 1.5)
	glow(c, at, 9.0, Color(GOLD, 0.25), a)


static func mark(
	c: CanvasItem, at: Vector2, r: float, col: Color, a: float, closing := 0.0
) -> void:
	## Ground to keep off: its real reach, and a ring that closes as a
	## charge counts down.
	c.draw_circle(at, r, Color(col, 0.14 * a))
	c.draw_arc(at, r, 0, TAU, 36, Color(col, 0.85 * a), 2.0)
	if closing > 0.0:
		c.draw_arc(at, r * closing, 0, TAU, 32, Color(col.lightened(0.4), 0.7 * a), 1.5)
