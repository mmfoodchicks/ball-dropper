extends RefCounted
## The Town's isometric picture (docs/MENU_PLAN.md, The Town): how square
## cells map to art pixels and back, and the order pieces are drawn in.
## Pure, so the smoke suite can test it without the scene tree.
##
## Art pixels are the sprites' own pixels (tools/make_town.py). A tile is a
## 32 x 16 diamond: moving one cell along x goes (16, 8) on screen, one
## cell along y goes (-16, 8). Positions here are relative to the back
## corner of cell (0, 0); the view adds the ground texture's anchor.

## Half a tile diamond, in art pixels.
const HALF := Vector2(16, 8)
## The ground's top surface sits this many art pixels above the voxel
## origin (the ground is one voxel thick).
const LIFT := 2.0


static func cell_to_art(cell: Vector2) -> Vector2:
	## The voxel origin under a (fractional) cell position: where a sprite's
	## anchor goes for a piece whose back corner is at `cell`.
	return Vector2((cell.x - cell.y) * HALF.x, (cell.x + cell.y) * HALF.y)


static func art_to_cell(p: Vector2) -> Vector2:
	## The inverse of cell_to_art.
	var a := p.x / HALF.x
	var b := p.y / HALF.y
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


static func surface_to_cell(p: Vector2) -> Vector2:
	## The cell under a point on the ground's top surface (where a finger
	## lands on the ground).
	return art_to_cell(p + Vector2(0, LIFT))


static func cell_to_surface(cell: Vector2) -> Vector2:
	return cell_to_art(cell) - Vector2(0, LIFT)


static func diamond(cell: Vector2, cells: Vector2) -> PackedVector2Array:
	## The ground outline of a footprint: back, right, front, left corners.
	return PackedVector2Array(
		[
			cell_to_surface(cell),
			cell_to_surface(cell + Vector2(cells.x, 0)),
			cell_to_surface(cell + cells),
			cell_to_surface(cell + Vector2(0, cells.y)),
		]
	)


static func behind(a: Rect2i, b: Rect2i) -> bool:
	## Footprint a stands behind footprint b: wholly further back along x or
	## along y. (Comparing x + y alone gets a 3 x 3 next to a 2 x 2 wrong.)
	return a.end.x <= b.position.x or a.end.y <= b.position.y


static func draw_order(feet: Array, boxes: Array) -> Array:
	## Indices of the pieces, back to front. `feet` are their footprints
	## (Rect2i, in cells) and `boxes` their sprites' rectangles; only pieces
	## whose sprites overlap are ordered against each other. Among pieces
	## free to go next, the one furthest back (by its centre) goes first.
	var n := feet.size()
	var after := []
	var waiting := PackedInt32Array()
	waiting.resize(n)
	for i in n:
		after.append([])
	for i in n:
		for j in range(i + 1, n):
			if not (boxes[i] as Rect2).intersects(boxes[j] as Rect2):
				continue
			if behind(feet[i], feet[j]):
				after[i].append(j)
				waiting[j] += 1
			elif behind(feet[j], feet[i]):
				after[j].append(i)
				waiting[i] += 1
	var out := []
	var done := PackedByteArray()
	done.resize(n)
	while out.size() < n:
		var pick := -1
		for strict in [true, false]:
			# A cycle (only possible when footprints overlap, as a ghost's
			# can) leaves nothing free: then take the furthest back left.
			for i in n:
				if done[i] or (strict and waiting[i] > 0):
					continue
				if pick < 0 or _depth(feet[i]) < _depth(feet[pick]):
					pick = i
			if pick >= 0:
				break
		done[pick] = 1
		out.append(pick)
		for j: int in after[pick]:
			waiting[j] -= 1
	return out


static func _depth(r: Rect2i) -> float:
	return r.position.x + r.position.y + (r.size.x + r.size.y) * 0.5
