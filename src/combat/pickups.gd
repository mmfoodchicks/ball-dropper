extends Node2D
## Keep large rewards cheap by scattering a few weighted balls per elite.
const BALL := preload("res://assets/sprites/ball.png")
const GOLD := Color("ffda61")
const REACH := 44.0
const LAND_TIME := 0.42
var terrain
var drops: Array = []
var remaining := 0
var clock := 0.0


func scatter(origin: Vector2, value: int) -> void:
	var count := mini(value, clampi(3 + int(sqrt(value) * 0.22), 3, 9))
	for i in count:
		var amount := value / (count - i)
		value -= amount
		remaining += amount
		var dir := Vector2.from_angle(i * TAU / count + clock)
		var target: Vector2 = terrain.slide(origin, dir * (19 + i % 3 * 7), 7)
		drops.append({"from": origin, "pos": target, "age": 0.0, "value": amount})
	queue_redraw()


func closest(pos: Vector2) -> Vector2:
	var best := pos
	var dist := INF
	for drop: Dictionary in drops:
		var d := pos.distance_squared_to(drop.pos)
		if d < dist:
			best = drop.pos
			dist = d
	return best


func collect(dt: float, hero, reach_mult := 1.0) -> int:
	## Balls within REACH (times Scoop's share) of the hero, not behind
	## cover.
	if drops.is_empty():
		return 0
	clock += dt
	var total := 0
	for i in range(drops.size() - 1, -1, -1):
		var drop: Dictionary = drops[i]
		drop.age += dt
		if drop.age < LAND_TIME or not hero.alive:
			continue
		var p: Vector2 = drop.pos
		if p.distance_to(hero.position) > REACH * reach_mult:
			continue
		if terrain.blocked(p, hero.position, 2):
			continue
		total += int(drop.value)
		drops.remove_at(i)
	remaining -= total
	queue_redraw()
	return total


func collect_all() -> int:
	## Wave-end vacuum: bank everything still on the ground.
	var total := remaining
	drops.clear()
	remaining = 0
	queue_redraw()
	return total


func _draw() -> void:
	for drop: Dictionary in drops:
		var t := minf(1, drop.age / LAND_TIME)
		var p: Vector2 = drop.from.lerp(drop.pos, t)
		var h := 24.0 * sin(t * PI) if t < 1 else absf(sin(drop.age * 3)) * 2
		draw_circle(p + Vector2(0, 4), 5, Color(0, 0, 0, 0.45))
		p.y -= h
		draw_circle(p, 11, Color(GOLD, 0.16))
		draw_texture_rect(BALL, Rect2(p.round() - Vector2(8, 8), Vector2(16, 16)), false)
		if sin(clock * 4 + p.x) > 0.75:
			draw_line(p - Vector2(8, 9), p - Vector2(2, 9), Color.WHITE, 1.5)
			draw_line(p - Vector2(5, 12), p - Vector2(5, 6), Color.WHITE, 1.5)
