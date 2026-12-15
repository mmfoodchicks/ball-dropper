extends Node2D
## Draw once per five-wave segment. Cosmetic randomness never advances combat RNG.
const BalanceS := preload("res://src/balance.gd")
const RECT := BalanceS.ARENA_RECT
var biome_id := "foundry"


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = biome_id.hash()
	var biome: Dictionary = BalanceS.BIOMES[biome_id]
	var tint: Color = biome.tint
	draw_rect(RECT, biome.bg)
	match biome_id:
		"foundry":
			_foundry(tint)
		"mire":
			_mire(tint, rng)
		"void":
			_void(tint, rng)
	draw_rect(RECT, Color(tint, 0.4), false, 2)
	for x in [RECT.position.x, RECT.end.x]:
		for y in [RECT.position.y, RECT.end.y]:
			var corner := Vector2(x, y)
			var dir := (RECT.get_center() - corner).sign()
			draw_line(corner, corner + Vector2(dir.x * 28, 0), Color(tint, 0.8), 4)
			draw_line(corner, corner + Vector2(0, dir.y * 28), Color(tint, 0.8), 4)


func _foundry(tint: Color) -> void:
	for row in 12:
		for col in 8:
			var p := RECT.position + Vector2(col * 56 + 2, row * 63)
			draw_rect(Rect2(p + Vector2(1, 1), Vector2(54, 61)), Color(tint, 0.04))
			draw_rect(Rect2(p + Vector2(2, 2), Vector2(52, 2)), Color(tint, 0.08))
			if (row + 2 * col) % 5 == 0:
				for j in 4:
					draw_rect(Rect2(p + Vector2(10, 18 + j * 8), Vector2(36, 4)), Color("110e10"))
					draw_rect(Rect2(p + Vector2(10, 18 + j * 8), Vector2(36, 1)), Color(tint, 0.18))
			else:
				draw_rect(Rect2(p + Vector2(5, 6), Vector2(3, 3)), Color(tint, 0.11))
				draw_rect(Rect2(p + Vector2(48, 54), Vector2(3, 3)), Color(tint, 0.11))
	for y in [94, 822]:
		for i in 32:
			var p := Vector2(48 + i * 12, y)
			draw_line(p, p + Vector2(6, 7), Color(tint, 0.3), 5)


func _mire(tint: Color, rng: RandomNumberGenerator) -> void:
	for i in 30:
		var pond := Vector2(rng.randi_range(55, 425), rng.randi_range(130, 794))
		var r := rng.randi_range(13, 39)
		draw_circle(pond, r, Color(0.2, 0.67, 0.7, 0.07))
		draw_arc(pond, r - 4, 0.7, 2.9, 12, Color(tint, 0.12), 2)
		draw_arc(pond + Vector2(4, -4), r * 0.6, 3.4, 4.9, 10, Color(tint, 0.12), 2)
	for i in 130:
		var p := Vector2(rng.randi_range(25, 454), rng.randi_range(104, 831))
		var edge := absf(p.x - 240) > 170.0
		for blade in range(-1, 2):
			var top := p + Vector2(blade * 5, -rng.randi_range(5, 14))
			draw_line(p, top, Color(tint, 0.22 if edge else 0.09), 3)
			if blade == 0 and edge:
				draw_rect(Rect2(top, Vector2(3, 4)), Color("608c70"))


func _void(tint: Color, rng: RandomNumberGenerator) -> void:
	var c := RECT.get_center()
	for i in 4:
		draw_arc(c, 54 + 50 * i, 0, TAU, 72, Color(tint, 0.11), 2)
		for j in 8:
			var p := c + Vector2.from_angle(j * TAU / 8 + i * 0.58) * (54 + 50 * i)
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(tint, 0.18))
	for i in 250:
		var p := Vector2(rng.randi_range(22, 457), rng.randi_range(94, 830))
		draw_rect(Rect2(p, Vector2(2, 2)), Color(tint, rng.randf_range(0.1, 0.36)))
		if i % 14 == 0:
			draw_rect(Rect2(p - Vector2(0, 4), Vector2(2, 10)), Color(tint, 0.2))
			draw_rect(Rect2(p - Vector2(3, 0), Vector2(8, 2)), Color(tint, 0.2))
