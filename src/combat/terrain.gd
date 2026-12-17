extends RefCounted
## One obstacle per 240 px sector. Clear lanes around each sector connect
## the whole map, even for the boss. Bounds are shared with the renderer.
const BalanceS := preload("res://src/balance.gd")
const WORLD := BalanceS.ARENA_RECT
const STEP := 24
const SECTOR := 240
var boxes: Dictionary = {}
var grid := AStarGrid2D.new()
## Box footprints in grid cells, kept to build wider-clearance grids.
var _solid_cells: Array[Rect2i] = []
## clearance in cells -> AStarGrid2D whose solids are grown by that much.
## `grid` (1 cell = 24 px) suits the hero and regular enemies; bosses are
## wider and need paths that keep their whole body clear of crates.
var _grids := {}


func build(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(WORLD.size / STEP))
	grid.cell_size = Vector2.ONE * STEP
	grid.offset = Vector2.ONE * STEP / 2
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region, false)
	boxes.clear()
	_solid_cells.clear()
	_grids = {1: grid}
	for x in int(WORLD.size.x / SECTOR):
		for y in int(WORLD.size.y / SECTOR):
			if rng.randf() < 0.18 and not (x in [4, 5] and y in [6, 7]):
				continue
			var sector := Vector2i(x, y)
			var dims: Vector2i = [
				Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4), Vector2i(2, 2)
			][rng.randi_range(0, 4)]
			var cell := sector * 10 + Vector2i(5, 5) - dims / 2
			if dims.x == 2:
				cell.x += rng.randi_range(-1, 1)
			if dims.y == 2:
				cell.y += rng.randi_range(-1, 1)
			boxes[sector] = Rect2(Vector2(cell * STEP), Vector2(dims * STEP))
			_solid_cells.append(Rect2i(cell, dims))
			grid.fill_solid_region(Rect2i(cell, dims).grow(1))


func free_point(pos: Vector2, radius: float) -> Vector2:
	# Snap a spawn, displaced pickup or a path endpoint outside solid space.
	var p := pos.clamp(WORLD.position + Vector2.ONE * radius, WORLD.end - Vector2.ONE * radius)
	var key := Vector2i(p / SECTOR)
	if boxes.has(key):
		var rect: Rect2 = boxes[key].grow(radius)
		if rect.has_point(p):
			var delta := p - rect.get_center()
			var depth := rect.size / 2 - delta.abs()
			if depth.x < depth.y:
				p.x = rect.position.x if delta.x < 0 else rect.end.x
			else:
				p.y = rect.position.y if delta.y < 0 else rect.end.y
	return p


func slide(origin: Vector2, delta: Vector2, radius: float) -> Vector2:
	# Small axial steps allow wall sliding and keep blinks from tunneling.
	var n := maxi(1, ceili(delta.length() / 16.0))
	var step := delta / n
	var p := origin
	for i in n:
		p.x = clampf(p.x + step.x, radius, WORLD.end.x - radius)
		var key := Vector2i(p / SECTOR)
		if boxes.has(key):
			var rect: Rect2 = boxes[key].grow(radius)
			if (
				p.y > rect.position.y
				and p.y < rect.end.y
				and p.x > rect.position.x
				and p.x < rect.end.x
			):
				p.x = rect.position.x if step.x > 0 else rect.end.x
		p.y = clampf(p.y + step.y, radius, WORLD.end.y - radius)
		key = Vector2i(p / SECTOR)
		if boxes.has(key):
			var rect: Rect2 = boxes[key].grow(radius)
			if (
				p.y > rect.position.y
				and p.y < rect.end.y
				and p.x > rect.position.x
				and p.x < rect.end.x
			):
				p.y = rect.position.y if step.y > 0 else rect.end.y
	return p


func blocked(a: Vector2, b: Vector2, radius: float) -> bool:
	# Segment vs expanded axis-aligned boxes. Obstacles stay inside their
	# own sector even with the largest collision radius.
	var lo := Vector2i(a.min(b) / SECTOR)
	var hi := Vector2i(a.max(b) / SECTOR)
	var d := b - a
	var inv := Vector2(1.0 / d.x if d.x != 0 else 1e10, 1.0 / d.y if d.y != 0 else 1e10)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var key := Vector2i(x, y)
			if not boxes.has(key):
				continue
			var box: Rect2 = boxes[key].grow(radius - 0.01)
			var t0 := (box.position - a) * inv
			var t1 := (box.end - a) * inv
			var entry := t0.min(t1)
			var leave := t0.max(t1)
			if maxf(0, maxf(entry.x, entry.y)) <= minf(1, minf(leave.x, leave.y)):
				return true
	return false


static func clearance_cells(radius: float) -> int:
	return maxi(1, ceili(radius / STEP))


func grid_for(radius: float) -> AStarGrid2D:
	## Lazily build a grid whose crates are padded by the body's radius, so
	## every path node keeps the whole body clear. Boxes sit at least 3
	## cells inside their 10-cell sector, so lanes stay open for 2 cells.
	var k := clearance_cells(radius)
	if _grids.has(k):
		return _grids[k]
	var g := AStarGrid2D.new()
	g.region = grid.region
	g.cell_size = grid.cell_size
	g.offset = grid.offset
	g.diagonal_mode = grid.diagonal_mode
	g.update()
	for rect: Rect2i in _solid_cells:
		g.fill_solid_region(rect.grow(k))
	_grids[k] = g
	return g


func _walk_cell(p: Vector2, k := 1) -> Vector2i:
	# Snap outside the padded crate (+ half a cell) so the cell is walkable.
	var cell := Vector2i(free_point(p, k * STEP + STEP * 0.5) / STEP)
	return cell.clamp(Vector2i.ONE, grid.region.end - Vector2i(2, 2))


func heading(origin: Vector2, goal: Vector2, radius: float) -> Vector2:
	var dest := free_point(goal, radius + 0.5)
	if not blocked(origin, dest, radius):
		return origin.direction_to(dest)
	var k := clearance_cells(radius)
	var path := grid_for(radius).get_point_path(_walk_cell(origin, k), _walk_cell(dest, k))
	for i in range(mini(path.size() - 1, 8), -1, -1):
		if not blocked(origin, path[i], radius):
			return origin.direction_to(path[i])
	# Nothing in a straight line: head for the next node and let slide()
	# carry the body along the crate edge, rather than stopping dead.
	if path.size() > 1:
		return origin.direction_to(path[1])
	return origin.direction_to(free_point(origin, k * STEP + STEP * 0.5))
