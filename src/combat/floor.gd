extends Node2D
## Draw once per five-wave region. Large repeating features make speed
## legible, with a different ground palette and landmarks in each biome.
const BalanceS := preload("res://src/balance.gd")
const RECT := BalanceS.ARENA_RECT
var biome_id := "foundry"
var terrain
var tint: Color


# Separate draw lists let the renderer cull off-camera sectors.
func _ready() -> void:
	tint = BalanceS.BIOMES[biome_id].tint
	for x in int(RECT.size.x / terrain.SECTOR):
		for y in int(RECT.size.y / terrain.SECTOR):
			var tile := Node2D.new()
			tile.draw.connect(_draw_sector.bind(tile, Vector2i(x, y)))
			add_child(tile)


func _draw_sector(tile: Node2D, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = biome_id.hash() + key.x * 31 + key.y
	_ground(tile, Vector2(key) * terrain.SECTOR, rng)
	if terrain.boxes.has(key):
		_cover(tile, terrain.boxes[key], (key.x + key.y * 3) % 5)


func _draw() -> void:
	draw_rect(RECT.grow(100), Color("0b0e1d"))
	draw_rect(RECT, BalanceS.BIOMES[biome_id].bg)
	for i in 3:
		draw_rect(RECT.grow(2 + i * 5), Color(tint, 0.72 - i * 0.21), false, 4)


func _ground(tile: Node2D, p: Vector2, rng: RandomNumberGenerator) -> void:
	match biome_id:
		"foundry":
			for i in 4:
				for j in 4:
					var a := p + Vector2(i, j) * 60
					tile.draw_rect(Rect2(a + Vector2.ONE, Vector2(58, 58)), Color(tint, 0.05))
					tile.draw_rect(Rect2(a + Vector2(3, 3), Vector2(54, 2)), Color(tint, 0.09))
					tile.draw_rect(Rect2(a + Vector2(5, 50), Vector2(3, 3)), Color(tint, 0.14))
			for i in 6:
				tile.draw_line(
					p + Vector2(8 + i * 9, 7), p + Vector2(14 + i * 9, 15), Color(tint, 0.28), 4
				)
		"mire":
			for i in 4:
				var pond := p + Vector2(rng.randi_range(32, 208), rng.randi_range(32, 208))
				var r := rng.randi_range(15, 32)
				tile.draw_circle(pond, r, Color(0.2, 0.67, 0.7, 0.09))
				tile.draw_arc(pond, r - 4, 0.7, 2.9, 12, Color(tint, 0.14), 2)
			for i in 19:
				var a := p + Vector2(rng.randi_range(5, 235), rng.randi_range(14, 235))
				for b in range(-1, 2):
					tile.draw_line(
						a, a + Vector2(b * 5, -rng.randi_range(5, 14)), Color(tint, 0.17), 3
					)
				if i % 5 == 0:
					tile.draw_rect(Rect2(a - Vector2(2, 14), Vector2(4, 4)), Color("649473"))
		"void":
			for i in 3:
				tile.draw_arc(p + Vector2(120, 120), 58 + i * 22, 0, TAU, 48, Color(tint, 0.09), 2)
			for i in 32:
				var a := p + Vector2(rng.randi_range(5, 235), rng.randi_range(5, 235))
				tile.draw_rect(Rect2(a, Vector2(2, 2)), Color(tint, rng.randf_range(0.12, 0.38)))
				if i % 12 == 0:
					tile.draw_line(a - Vector2(4, 0), a + Vector2(5, 0), Color(tint, 0.25), 2)
					tile.draw_line(a - Vector2(0, 4), a + Vector2(0, 5), Color(tint, 0.25), 2)


func _cover(tile: Node2D, box: Rect2, variant: int) -> void:
	var ink := Color("171522")
	var steel := Color("515366").lerp(tint, 0.21)
	tile.draw_rect(Rect2(box.position + Vector2(3, 6), box.size), Color(0, 0, 0, 0.48))
	if variant < 3:
		for x in int(box.size.x / 48):
			for y in int(box.size.y / 48):
				var p := box.position + Vector2(x, y) * 48
				var wood := Color("af6741") if variant == 0 else steel
				tile.draw_rect(Rect2(p, Vector2(48, 48)), ink)
				tile.draw_rect(Rect2(p + Vector2(3, 3), Vector2(42, 42)), wood.darkened(0.42))
				tile.draw_rect(Rect2(p + Vector2(3, 3), Vector2(42, 36)), wood)
				tile.draw_rect(Rect2(p + Vector2(7, 7), Vector2(34, 28)), wood.darkened(0.32))
				for s in [-1, 1]:
					tile.draw_line(
						p + Vector2(10, 21 - 12 * s), p + Vector2(38, 21 + 12 * s), wood, 5
					)
				tile.draw_rect(Rect2(p + Vector2(4, 3), Vector2(40, 3)), wood.lightened(0.36))
				for u in [5, 39]:
					tile.draw_rect(Rect2(p + Vector2(u, 40), Vector2(4, 3)), tint)
	else:
		tile.draw_rect(box, ink)
		tile.draw_rect(box.grow(-3), steel.darkened(0.45))
		var top := box.grow(-4)
		top.size.y -= 9
		tile.draw_rect(top, steel)
		tile.draw_rect(top.grow(-5), steel.darkened(0.36))
		tile.draw_rect(Rect2(top.position, Vector2(top.size.x, 3)), steel.lightened(0.36))
		for i in int(top.size.x / 10):
			var a := Vector2(top.position.x + 3 + 10 * i, top.end.y + 8)
			tile.draw_line(a, a + Vector2(5, -6), tint, 4)
		for i in 3:
			tile.draw_rect(Rect2(top.get_center() + Vector2(-10, i * 6 - 7), Vector2(20, 3)), ink)
