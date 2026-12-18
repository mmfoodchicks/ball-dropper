extends Node2D
## Lightweight feedback layer: floating numbers, burst particles and screen
## shake. Owned by the arena / dropper; stepped explicitly by its owner so
## turbo mode and pausing stay deterministic.

const ItemFX := preload("res://src/fx/item_fx.gd")
var accents: Array[Dictionary] = []
var floaters: Array = []
var particles: Array = []
var falls: Array = []
## Blast rings and chain zaps (the shot pipeline's payloads).
var rings: Array = []
var zaps: Array = []
var shake_mag := 0.0

var _rng := RandomNumberGenerator.new()


func floater(pos: Vector2, text: String, color: Color, size := 16) -> void:
	floaters.append({"pos": pos, "text": text, "color": color, "size": size, "t": 0.0, "life": 0.9})


func burst(pos: Vector2, color: Color, count := 8, speed := 120.0) -> void:
	for i in count:
		var ang := _rng.randf() * TAU
		var vel := Vector2.from_angle(ang) * _rng.randf_range(speed * 0.4, speed)
		(
			particles
			. append(
				{
					"pos": pos,
					"vel": vel,
					"r": _rng.randf_range(1.5, 3.5),
					"color": color,
					"t": 0.0,
					"life": _rng.randf_range(0.25, 0.5),
				}
			)
		)


func ring(pos: Vector2, radius: float, color: Color) -> void:
	## A blast's reach, drawn as an expanding ring.
	rings.append({"pos": pos, "r": radius, "color": color, "t": 0.0, "life": 0.22})


func zap(from: Vector2, to: Vector2, color: Color) -> void:
	## A chain arc or a lightning strike: a jagged line for a moment.
	var pts := PackedVector2Array([from])
	var n := 5
	var side := (to - from).orthogonal().normalized()
	for i in range(1, n):
		var p := from.lerp(to, float(i) / n)
		pts.append(p + side * _rng.randf_range(-7.0, 7.0))
	pts.append(to)
	zaps.append({"pts": pts, "color": color, "t": 0.0, "life": 0.12})


# Death poses live below active actors and never participate in targeting.
func fall(pos: Vector2, sheet: Texture2D, row: int, side: float, flip: bool, life := 0.64) -> void:
	if sheet == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.hframes = 8
	var cell := sheet.get_width() / 8.0
	sprite.vframes = int(sheet.get_height() / cell)
	sprite.frame = row * 8
	sprite.position = pos
	sprite.scale = Vector2.ONE * side / cell
	sprite.flip_h = flip
	sprite.z_index = 2 - z_index
	add_child(sprite)
	falls.append({"node": sprite, "base": row * 8, "age": 0.0, "life": life})


func _step_falls(dt: float) -> void:
	for i in range(falls.size() - 1, -1, -1):
		var item: Dictionary = falls[i]
		var sprite: Sprite2D = item.node
		item.age += dt
		var progress: float = item.age / item.life
		if progress >= 1:
			sprite.queue_free()
			falls.remove_at(i)
		else:
			sprite.frame = item.base + mini(7, int(progress * 9))
			sprite.modulate.a = minf(1, (1 - progress) * 4)


func shake(mag: float) -> void:
	shake_mag = maxf(shake_mag, mag)


func offset() -> Vector2:
	if shake_mag <= 0.05:
		return Vector2.ZERO
	return Vector2(_rng.randf_range(-shake_mag, shake_mag), _rng.randf_range(-shake_mag, shake_mag))


func accent(pos: Vector2, motion: Vector2, glyph: ItemFX.Cue) -> void:
	if accents.size() < 24:
		accents.append({"pos": pos, "motion": motion, "glyph": glyph, "t": 0.0, "life": 0.22})


func step(dt: float) -> void:
	for i in range(accents.size() - 1, -1, -1):
		if not _age(accents[i], dt):
			accents.remove_at(i)
	_step_falls(dt)
	shake_mag = maxf(0.0, shake_mag - 26.0 * dt)
	var keep_f: Array = []
	for f: Dictionary in floaters:
		f["t"] += dt
		f["pos"] += Vector2(0, -46.0 * dt)
		if f["t"] < f["life"]:
			keep_f.append(f)
	floaters = keep_f
	var keep_p: Array = []
	for p: Dictionary in particles:
		p["t"] += dt
		p["pos"] += p["vel"] * dt
		p["vel"] *= 1.0 - 3.0 * dt
		if p["t"] < p["life"]:
			keep_p.append(p)
	particles = keep_p
	rings = rings.filter(func(r: Dictionary) -> bool: return _age(r, dt))
	zaps = zaps.filter(func(z: Dictionary) -> bool: return _age(z, dt))
	queue_redraw()


func _age(item: Dictionary, dt: float) -> bool:
	item["t"] += dt
	return item["t"] < item["life"]


func clear() -> void:
	for item: Dictionary in falls:
		item.node.queue_free()
	falls.clear()
	accents.clear()
	floaters.clear()
	particles.clear()
	rings.clear()
	zaps.clear()
	shake_mag = 0.0
	queue_redraw()


func _draw() -> void:
	var font := preload("res://assets/font/DMSans_700Bold.ttf")
	for accent_fx: Dictionary in accents:
		var t: float = accent_fx.t / accent_fx.life
		ItemFX.cue(self, accent_fx.glyph, accent_fx.pos + accent_fx.motion * t, 1 - t * t)
	for r: Dictionary in rings:
		var u: float = r["t"] / r["life"]
		var rc: Color = r["color"]
		var rad: float = r["r"] * (0.55 + 0.45 * u)
		draw_arc(r["pos"], r["r"], 0, TAU, 40, Color(rc, 0.5 * (1 - u)), 1.5)
		draw_circle(r["pos"], rad, Color(rc.r, rc.g, rc.b, 0.18 * (1.0 - u)))
		draw_arc(r["pos"], rad, 0.0, TAU, 28, Color(rc.r, rc.g, rc.b, 0.85 * (1.0 - u)), 3.0)
	for z: Dictionary in zaps:
		var za: float = 1.0 - z["t"] / z["life"]
		var zc: Color = z["color"]
		draw_polyline(z["pts"], Color(zc.r, zc.g, zc.b, za * 0.32), 5.0)
		draw_polyline(z["pts"], Color(zc.r, zc.g, zc.b, za), 2.5)
		draw_polyline(z["pts"], Color(1, 1, 0.95, za), 1.0)
	for p: Dictionary in particles:
		var pa: float = 1.0 - p["t"] / p["life"]
		var pc: Color = p["color"]
		var half := maxf(1.0, roundf(p["r"] * pa))
		var center: Vector2 = p["pos"]
		draw_rect(
			Rect2(center.round() - Vector2.ONE * half, Vector2.ONE * 2 * half),
			Color(pc.r, pc.g, pc.b, pa)
		)
	for f: Dictionary in floaters:
		var a := 1.0 - pow(f["t"] / f["life"], 2.0)
		var c: Color = f["color"]
		var text: String = f["text"]
		var size: int = f["size"]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var pos: Vector2 = f["pos"] - Vector2(w * 0.5, 0)
		draw_string(
			font,
			pos + Vector2(1, 1),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			size,
			Color(0, 0, 0, a * 0.6)
		)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(c.r, c.g, c.b, a))
