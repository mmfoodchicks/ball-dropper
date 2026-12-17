extends Control
## The Town (docs/MENU_PLAN.md, The Town) in 3D pixel art: voxel buildings
## rendered to isometric sprites by tools/make_town.py. The rules keep
## square cells (src/town.gd); only the picture is isometric
## (src/ui/menu/town_iso.gd).
##
## One finger drags to pan; a tap selects the Lantern or a building. In
## placement mode a ghost building stands on the grid: dragging the ghost
## moves it (snapped, green where it fits, red where it does not), dragging
## anywhere else pans, and ✓ / ✗ ride beside it.
##
## Layers, back to front: the ground (one baked texture), the Lantern's
## warm halo, the pieces (sorted, the ghost on top), their glow (additive,
## flickering), then an unscaled overlay with level badges and ✓ / ✗. The
## world is scaled so one art pixel is a whole number of screen pixels;
## panning only moves it.

signal tapped(id: String)
signal ghost_confirmed(id: String, cell: Vector2i)
signal ghost_cancelled

const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const IsoS := preload("res://src/ui/menu/town_iso.gd")
const ArtS := preload("res://src/ui/menu/town_art.gd")
const ATLAS := preload("res://assets/town/town_atlas.png")
const BLOOM := preload("res://assets/town/town_bloom.png")
const GROUND := preload("res://assets/town/town_ground.png")

## The night past the town's edge: the ground fades to this (the art's
## background under the night tint), so the edge has no seam.
const BG := Color("0e0c1c")
## A press becomes a pan (or a ghost drag) after this many pixels.
const DRAG_START := 10.0
## Ghost drags near the view edge pan the view this fast.
const AUTO_PAN := 420.0
const AUTO_PAN_ZONE := 40.0
## The ✓ and ✗ sit this far outside the ghost's side corners.
const MARK_OUT := 10.0
## Logical pixels per art pixel, before rounding to whole screen pixels.
const ART_SCALE := 2.0
## How far past the grid's edge cells the view's centre may pan.
const EDGE_CELLS := 1.0
## The Lantern's light on the pieces, as in the baked ground: an ellipse
## (art pixels) from warm at the Lantern to night blue at its edge.
const LIGHT_REACH := Vector2(240, 120)
const NIGHT := Color(0.74, 0.76, 0.92)
const WARM := Color(1.08, 0.98, 0.86)
## The view opens this many art pixels below the Lantern's footprint, so
## the frame fills with town rather than the night past its back corner.
const OPEN_DROP := 10.0
## The ✓ and ✗ stay at least this far inside the view.
const MARK_INSET := 8.0
## Space between the buttons when they share a row above the ghost.
const MARK_GAP := 20.0
## The ground arrow under a ghost, in cells: (along its facing, across).
const ARROW_SHAPE: Array[Vector2] = [
	Vector2(0.0, -0.11),
	Vector2(0.55, -0.11),
	Vector2(0.55, -0.3),
	Vector2(1.1, 0.0),
	Vector2(0.55, 0.3),
	Vector2(0.55, 0.11),
	Vector2(0.0, 0.11),
]
## How long a building glows after it changes look, in seconds.
const FLASH_TIME := 0.7

var town: Dictionary = {}
var levels: Dictionary = {}
var selected := ""
## Standing pieces with something ready (a statue that can rise): a green
## dot beside their level badge.
var ready_ids := {}
## Room taken at the bottom by a card or drawer: the view centres and
## clamps on the part above it.
var bottom_room := 0.0:
	set(v):
		bottom_room = v
		_clamp_cam()

## The world: ground, halo, pieces and glow, scaled to art pixels.
var world: Node2D
## Top-left of the view in world pixels (art pixels times the scale).
var cam := Vector2.ZERO
## Logical pixels per art pixel (ART_SCALE rounded to whole screen pixels).
var art_scale := ART_SCALE

## What the ghost is: a building or monument id, or an ornament kind.
var ghost_id := ""
var ghost_cell := Vector2i.ZERO
var ghost_ok := false
## The ghost's quarter turns (src/town.gd, "turn").
var ghost_turn := 0
## A flag's country code ("" for anything else).
var ghost_variant := ""
## The standing piece being moved ("" for a new ornament): a building or
## monument id, or "decor:<uid>". It does not block the ghost.
var ghost_skip := ""

var _ground: Sprite2D
var _halo: Node2D
var _pieces: Node2D
var _bloom: Node2D
var _overlay: Control
var _ok_btn: Button
var _no_btn: Button
var _turn_btn: Button
var _halo_tex: GradientTexture2D
## Building icons, for the signs over foundations.
var _icons := {}

## The pieces as last drawn, back to front: {id, key, cell, size, rect, tint}.
var _drawn: Array = []
## The layout changed since _drawn was built.
var _dirty := true
var _centred := false
## The ground cell under the view's middle, kept across resizes.
var _mid_cell := Vector2.ZERO
var _flash_id := ""
var _flash_t := FLASH_TIME
var _mode := ""  # "", "pending", "pan", "ghost"
var _press := Vector2.ZERO
var _press_cam := Vector2.ZERO
var _grab := Vector2.ZERO
var _last := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	world = Node2D.new()
	world.name = "World"
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(world)
	_ground = Sprite2D.new()
	_ground.texture = GROUND
	_ground.centered = false
	world.add_child(_ground)
	_halo = _layer("Halo", true)
	_halo.draw.connect(_draw_halo)
	_pieces = _layer("Pieces", false)
	_pieces.draw.connect(_draw_pieces)
	_bloom = _layer("Glow", true)
	_bloom.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bloom.draw.connect(_draw_bloom)
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_halo_tex = _make_halo()
	for b: Dictionary in TownS.BUILDINGS:
		_icons[b["id"]] = UiTheme.icon_tex(str(b["icon"]))
	_ok_btn = _mark_button("ok")
	_no_btn = _mark_button("no")
	_turn_btn = _mark_button("turn")
	resized.connect(_on_resized)
	# The window can change scale without this control changing size
	# (split screen, foldables).
	get_viewport().size_changed.connect(_on_resized)


func _layer(layer_name: String, additive: bool) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
	world.add_child(n)
	return n


func _make_halo() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.62, 0.28, 1.0), Color(1.0, 0.5, 0.2, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


func setup(town_data: Dictionary, building_levels: Dictionary) -> void:
	town = town_data
	levels = building_levels
	redraw()


func redraw() -> void:
	## Something changed (levels, selection, the ghost): draw it again.
	if world == null:
		return
	_dirty = true
	_halo.queue_redraw()
	_pieces.queue_redraw()
	_bloom.queue_redraw()
	_overlay.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)


# ---------------------------------------------------------------- mapping


func _origin() -> Vector2:
	return Vector2(ArtS.GROUND_ANCHOR)


func cell_to_screen(cell: Vector2) -> Vector2:
	## Where a point on the ground (in cells) shows, in this view's pixels.
	return world.position + (_origin() + IsoS.cell_to_surface(cell)) * art_scale


func screen_to_cell(at: Vector2) -> Vector2:
	## The ground cell (fractional) under a point in this view's pixels.
	return IsoS.surface_to_cell((at - world.position) / art_scale - _origin())


func _sprite_rect(key: String, cell: Vector2i) -> Rect2:
	## The sprite's rectangle in art pixels.
	var piece: Array = ArtS.PIECES[key]
	var r: Rect2i = piece[0]
	var at := _origin() + IsoS.cell_to_art(Vector2(cell)) - Vector2(piece[4])
	return Rect2(at, Vector2(r.size))


# ---------------------------------------------------------------- camera


func _on_resized() -> void:
	if size.x <= 0.0:
		return
	_update_scale()
	if not _centred:
		_centred = true
		center_on(TownS.LANTERN_AT, TownS.LANTERN_SIZE, -OPEN_DROP)
		return
	# Keep the same ground in the middle through a resize or a new scale.
	cam = (_origin() + IsoS.cell_to_surface(_mid_cell)) * art_scale - _view_middle()
	_clamp_cam()


func _update_scale() -> void:
	## Round the art scale so one art pixel covers a whole number of screen
	## pixels (uneven pixels read as amateur).
	var device := get_viewport().get_final_transform().get_scale().x
	if device <= 0.0:
		device = 1.0
	art_scale = maxf(1.0, roundf(ART_SCALE * device)) / device
	world.scale = Vector2(art_scale, art_scale)


func _view_middle() -> Vector2:
	## The middle of the part of the view not covered by a card or drawer.
	return Vector2(size.x * 0.5, maxf(size.y - bottom_room, size.y * 0.3) * 0.5)


func center_on(cell: Vector2i, cells: Vector2i, lift := 0.0) -> void:
	var p := _origin() + IsoS.cell_to_art(Vector2(cell) + Vector2(cells) * 0.5)
	cam = (p - Vector2(0, lift)) * art_scale - _view_middle()
	_clamp_cam()


func reveal(cell: Vector2i, cells: Vector2i, room: float) -> void:
	## Pan just enough that a piece's footprint shows above `room` pixels
	## at the bottom (a card) and below the top edge.
	var at := cell_to_screen(Vector2(cell) + Vector2(cells) * 0.5)
	var low := size.y - room - 24.0
	var high := 96.0
	if at.y > low:
		cam.y += at.y - low
	elif at.y < high:
		cam.y -= high - at.y
	if at.x < 40.0 or at.x > size.x - 40.0:
		cam.x += at.x - size.x * 0.5
	_clamp_cam()


func view_center_cell(cells := TownS.BUILDING_SIZE) -> Vector2i:
	## The top-left cell of a piece this big standing in the middle of the view.
	var c := screen_to_cell(_view_middle()) - Vector2(cells) * 0.5
	return Vector2i(roundi(c.x), roundi(c.y))


func _clamp_cam() -> void:
	## Keep the view's middle over the grid, measured in cells, so the
	## diamond's empty corners never fill the view.
	if world == null:
		return
	var mid := _view_middle()
	var art := (cam + mid) / art_scale - _origin()
	var cell := IsoS.art_to_cell(art)
	var lo := Vector2(-EDGE_CELLS, -EDGE_CELLS)
	var hi := Vector2(TownS.GRID) + Vector2(EDGE_CELLS, EDGE_CELLS)
	var held := cell.clamp(lo, hi)
	if held != cell:
		cam = (_origin() + IsoS.cell_to_art(held)) * art_scale - mid
	# Snap the world to whole screen pixels so the art stays crisp.
	var device := get_viewport().get_final_transform().get_scale().x if is_inside_tree() else 1.0
	device = maxf(device, 0.001)
	var g := get_global_rect().position if is_inside_tree() else Vector2.ZERO
	world.position = ((g - cam) * device).round() / device - g
	_mid_cell = screen_to_cell(mid)
	_place_marks()
	_overlay.queue_redraw()


# ---------------------------------------------------------------- input


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press = mb.position
			_last = mb.position
			_press_cam = cam
			_mode = "pending"
			if ghost_id != "" and _hits_ghost(mb.position):
				_mode = "ghost"
				_grab = screen_to_cell(mb.position) - Vector2(ghost_cell)
		else:
			if _mode == "pending":
				tapped.emit(pick_at(mb.position))
			_mode = ""
		accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm == null or _mode == "":
		return
	_last = mm.position
	if _mode == "pending" and mm.position.distance_to(_press) > DRAG_START:
		_mode = "pan"
	if _mode == "pan":
		cam = _press_cam - (mm.position - _press)
		_clamp_cam()
	elif _mode == "ghost":
		_move_ghost_to(mm.position)
	accept_event()


func _notification(what: int) -> void:
	# A release lost to an app switch must not leave a drag (and the edge
	# auto-pan) running. The ghost itself stays where it was.
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_OUT
		or what == NOTIFICATION_APPLICATION_PAUSED
		or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree())
	):
		_mode = ""


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# The lights flicker.
	_t += delta
	_flash_t += delta
	_bloom.queue_redraw()
	# A ghost held near an edge pans the view, so far spots are reachable.
	if _mode != "ghost":
		return
	var push := Vector2.ZERO
	if _last.x < AUTO_PAN_ZONE:
		push.x = -1.0
	elif _last.x > size.x - AUTO_PAN_ZONE:
		push.x = 1.0
	if _last.y < AUTO_PAN_ZONE:
		push.y = -1.0
	elif _last.y > size.y - AUTO_PAN_ZONE:
		push.y = 1.0
	if push != Vector2.ZERO:
		cam += push * AUTO_PAN * delta
		_clamp_cam()
		_move_ghost_to(_last)


func pick_at(at: Vector2) -> String:
	## What a tap at this view point lands on: the frontmost piece whose
	## shape holds it, else whatever stands on the cell, else "".
	var art := (at - world.position) / art_scale
	if _dirty:
		_drawn = _layout()
		_dirty = false
	for i in range(_drawn.size() - 1, -1, -1):
		var p: Dictionary = _drawn[i]
		if p["id"] != ghost_skip and _hits(p["key"], p["cell"], p["size"], p["rect"], art):
			return p["id"]
	var c := screen_to_cell(at)
	var cell := Vector2i(floori(c.x), floori(c.y))
	for p: Dictionary in _drawn:
		if Rect2i(p["cell"], p["size"]).has_point(cell):
			return p["id"]
	return ""


func _hits(key: String, cell: Vector2i, cells: Vector2i, rect: Rect2, art: Vector2) -> bool:
	## A piece's tap shape: its footprint diamond raised to the top of its
	## main mass (so the air by a flag or a chimney's smoke is not it). The
	## same on every device, and in headless tests, unlike texture pixels.
	if not rect.has_point(art):
		return false
	var d := IsoS.diamond(Vector2(cell), Vector2(cells))
	var top := rect.position.y + float(ArtS.PIECES[key][5])
	var rise := Vector2(0, minf(0.0, top - (_origin().y + d[0].y)))
	var shape := PackedVector2Array([d[3], d[2], d[1], d[1] + rise, d[0] + rise, d[3] + rise])
	return Geometry2D.is_point_in_polygon(art - _origin(), shape)


func _hits_ghost(at: Vector2) -> bool:
	var key := _ghost_key()
	var art := (at - world.position) / art_scale
	var rect := _sprite_rect(key, ghost_cell).grow(4.0)
	return _hits(key, ghost_cell, ghost_size(), rect, art)


func ghost_size() -> Vector2i:
	return TownS.size_of(ghost_id)


func ghost_turns() -> int:
	## How many ways the ghost can face (1: no turn button, no arrow).
	return DecorS.turns_of(ghost_id).size()


# ---------------------------------------------------------------- ghost


func start_ghost(id: String, cell: Vector2i, turn := 0, variant := "", skip := "-") -> void:
	## `skip` names the standing piece being moved; by default a building or
	## monument skips itself and a new ornament skips nothing.
	ghost_id = id
	ghost_variant = variant
	ghost_skip = (id if DecorS.ornament(id).is_empty() else "") if skip == "-" else skip
	ghost_turn = DecorS.snap_turn(id, turn)
	ghost_cell = cell.clamp(Vector2i.ZERO, TownS.GRID - ghost_size())
	_check_ghost()
	selected = ""
	redraw()
	_place_marks()


func _check_ghost() -> void:
	ghost_ok = TownS.fits_rect(town, Rect2i(ghost_cell, ghost_size()), ghost_skip)


func turn_ghost() -> void:
	## Face the ghost the next allowed way round (clockwise on screen).
	ghost_turn = DecorS.next_turn(ghost_id, ghost_turn)
	redraw()
	_place_marks()


func end_ghost() -> void:
	ghost_id = ""
	ghost_skip = ""
	ghost_variant = ""
	_mode = ""
	redraw()
	_place_marks()


func _move_ghost_to(pointer: Vector2) -> void:
	var at := screen_to_cell(pointer) - _grab
	var cell := Vector2i(roundi(at.x), roundi(at.y)).clamp(Vector2i.ZERO, TownS.GRID - ghost_size())
	if cell == ghost_cell:
		return
	ghost_cell = cell
	_check_ghost()
	redraw()
	_place_marks()


func _place_marks() -> void:
	if _ok_btn == null:
		return
	var on := ghost_id != ""
	for btn: Button in [_ok_btn, _no_btn, _turn_btn]:
		btn.visible = on
	if not on:
		return
	var turns := ghost_turns() > 1
	_turn_btn.visible = turns
	# ✗ by the footprint's left corner, ✓ by its right, turn under its front
	# corner: big targets with clear gaps, so a mis-tap on ✓ does not cancel.
	var cells := Vector2(ghost_size())
	var left := cell_to_screen(Vector2(ghost_cell) + Vector2(0, cells.y))
	var right := cell_to_screen(Vector2(ghost_cell) + Vector2(cells.x, 0))
	var front := cell_to_screen(Vector2(ghost_cell) + cells)
	var b := _ok_btn.size
	var no_at := Vector2(left.x - MARK_OUT - b.x, left.y - b.y - 4.0)
	var ok_at := Vector2(right.x + MARK_OUT, right.y - b.y - 4.0)
	var turn_at := Vector2(front.x - b.x * 0.5, front.y + 6.0)
	if cells.x < 2.0:
		# A small piece: keep ✗ and ✓ a button's width apart all the same.
		var mid := (left.x + right.x) * 0.5
		no_at.x = minf(no_at.x, mid - b.x - MARK_GAP * 0.5 - b.x * 0.5)
		ok_at.x = maxf(ok_at.x, mid + MARK_GAP * 0.5 + b.x * 0.5)
	var room := Rect2(Vector2.ZERO, size).grow(-MARK_INSET)
	var fits := true
	for at: Vector2 in [no_at, ok_at, turn_at] if turns else [no_at, ok_at]:
		fits = fits and room.encloses(Rect2(at, b))
	if not fits:
		# Too near an edge: one row above the ghost, ✗ turn ✓, kept inside
		# the view as a whole so the buttons never overlap.
		var n := 3.0 if turns else 2.0
		var top := world.position.y + _sprite_rect(_ghost_key(), ghost_cell).position.y * art_scale
		var row := Vector2(b.x * n + MARK_GAP * (n - 1.0), b.y)
		var at := Vector2((left.x + right.x - row.x) * 0.5, top - b.y - 4.0)
		at = _inside(at, row)
		no_at = at
		turn_at = at + Vector2(b.x + MARK_GAP, 0)
		ok_at = at + Vector2((b.x + MARK_GAP) * (n - 1.0), 0)
	_no_btn.position = _inside(no_at, b)
	_ok_btn.position = _inside(ok_at, b)
	_turn_btn.position = _inside(turn_at, b)
	_ok_btn.disabled = not ghost_ok


func _inside(at: Vector2, b: Vector2) -> Vector2:
	var hi := (size - b - Vector2(MARK_INSET, MARK_INSET)).max(Vector2(MARK_INSET, MARK_INSET))
	return at.clamp(Vector2(MARK_INSET, MARK_INSET), hi)


func _mark_button(kind: String) -> Button:
	var b := MarkButton.new()
	b.name = {"ok": "PlaceOk", "no": "PlaceCancel", "turn": "PlaceTurn"}[kind]
	b.kind = kind
	b.visible = false
	b.pressed.connect(_on_mark.bind(kind))
	_overlay.add_child(b)
	return b


func _on_mark(kind: String) -> void:
	if kind == "ok" and ghost_ok:
		ghost_confirmed.emit(ghost_id, ghost_cell)
	elif kind == "no":
		ghost_cancelled.emit()
	elif kind == "turn":
		turn_ghost()


# ---------------------------------------------------------------- drawing


func _key_for(id: String, turn := -1) -> String:
	## Which sprite a piece shows at its level and facing: buildings have
	## three looks (levels 1-2, 3-5, 6+), each turned four ways, and a
	## foundation at 0; the Lantern has five looks; a statue three (stone,
	## bronze, gold); an ornament ("decor:<uid>") its kind, country and
	## facing. `turn` -1 means as saved.
	if id == "lantern":
		return "lantern_%d" % lantern_look(int(town.get("lantern", 1)))
	if id.begins_with("decor:"):
		var d := TownS.decor_entry(town, DecorS.decor_uid(id))
		return DecorS.ornament_key(
			str(d.get("id", "shrub")), str(d.get("v", "")), int(d.get("turn", 0))
		)
	if DecorS.is_monument(id):
		if turn < 0:
			turn = TownS.turn_of(town, id)
		var look := DecorS.monument_look(maxi(1, DecorS.monument_level(town, id)))
		return "%s_%d_%d" % [id, look, turn]
	var tier := building_look(int(levels.get(id, 0)))
	if tier == 0:
		return "foundation"
	if turn < 0:
		turn = TownS.turn_of(town, id)
	return "%s_%d_%d" % [id, tier, turn]


func key_for(id: String) -> String:
	## The sprite a standing piece shows now (for cards and icons).
	return _key_for(id)


func _ghost_key() -> String:
	if not DecorS.ornament(ghost_id).is_empty():
		return DecorS.ornament_key(ghost_id, ghost_variant, ghost_turn)
	return _key_for(ghost_id, ghost_turn)


static func facing_name(id: String, turn: int) -> String:
	## Which way a building faces after `turn` quarter turns, in words.
	var face := posmod(int(ArtS.FACES.get(id, 0)) + turn, TownS.TURNS)
	return ["bottom right", "bottom left", "top left", "top right"][face]


static func building_look(lvl: int) -> int:
	## 0 for a foundation, then 1 (levels 1-2), 2 (3-5) or 3 (6 and up).
	if lvl <= 0:
		return 0
	return 1 if lvl <= 2 else (2 if lvl <= 5 else 3)


static func lantern_look(lvl: int) -> int:
	## 1 (levels 1-2) up to 5 (levels 9-10).
	return clampi((lvl + 1) / 2, 1, 5)


func flash(id: String) -> void:
	## A burst of light on a piece that just changed its look.
	_flash_id = id
	_flash_t = 0.0


func _light_at(cell: Vector2) -> Color:
	## The tint of the Lantern's light (or the night) on a piece.
	var heart := Vector2(TownS.LANTERN_AT) + Vector2(TownS.LANTERN_SIZE) * 0.5
	var d := (IsoS.cell_to_art(cell) - IsoS.cell_to_art(heart)) / LIGHT_REACH
	var lit := pow(clampf(1.0 - d.length(), 0.0, 1.0), 1.5)
	return NIGHT.lerp(WARM, lit)


func _layout() -> Array:
	## The standing pieces (not the ghost), back to front.
	var list := [
		{"id": "lantern", "cell": TownS.LANTERN_AT, "size": TownS.LANTERN_SIZE},
	]
	for p: Dictionary in town.get("placed", []):
		var id := str(p["id"])
		if id != ghost_skip:
			list.append(
				{"id": id, "cell": Vector2i(int(p["x"]), int(p["y"])), "size": TownS.size_of(id)}
			)
	for d: Dictionary in town.get("decor", []):
		var id := DecorS.decor_key(int(d["uid"]))
		if id != ghost_skip:
			list.append(
				{
					"id": id,
					"cell": Vector2i(int(d["x"]), int(d["y"])),
					"size": TownS.size_of(str(d["id"]))
				}
			)
	var feet := []
	var boxes := []
	for p: Dictionary in list:
		p["key"] = _key_for(p["id"])
		p["rect"] = _sprite_rect(p["key"], p["cell"])
		p["tint"] = _light_at(Vector2(p["cell"]) + Vector2(p["size"]) * 0.5)
		feet.append(Rect2i(p["cell"], p["size"]))
		boxes.append(p["rect"])
	var out := []
	for i: int in IsoS.draw_order(feet, boxes):
		out.append(list[i])
	return out


func _draw_halo() -> void:
	# The Lantern's warm pool on the ground grows as it rises.
	var lantern := int(town.get("lantern", 1))
	var heart := Vector2(TownS.LANTERN_AT) + Vector2(TownS.LANTERN_SIZE) * 0.5
	var c := _origin() + IsoS.cell_to_surface(heart)
	var r := 70.0 + 9.0 * lantern
	var rect := Rect2(c - Vector2(r, r * 0.5), Vector2(r * 2.0, r))
	_halo.draw_texture_rect(_halo_tex, rect, false, Color(1, 1, 1, 0.1 + 0.02 * lantern))


func _draw_pieces() -> void:
	var w := _pieces
	_drawn = _layout()
	_dirty = false
	if ghost_id != "":
		# The grid, faintly, while placing.
		var col := Color(1, 1, 1, 0.07)
		for x in TownS.GRID.x + 1:
			w.draw_line(
				_origin() + IsoS.cell_to_surface(Vector2(x, 0)),
				_origin() + IsoS.cell_to_surface(Vector2(x, TownS.GRID.y)),
				col,
				-1.0
			)
		for y in TownS.GRID.y + 1:
			w.draw_line(
				_origin() + IsoS.cell_to_surface(Vector2(0, y)),
				_origin() + IsoS.cell_to_surface(Vector2(TownS.GRID.x, y)),
				col,
				-1.0
			)
	for p: Dictionary in _drawn:
		if p["id"] == selected:
			_foot(w, p["cell"], p["size"], UiTheme.AMBER, 0.22)
	for p: Dictionary in _drawn:
		var glow := 1.2 if p["id"] == selected else 1.0
		_sprite(w, p["key"], p["rect"], (p["tint"] as Color) * glow, 1.0)
	for p: Dictionary in _drawn:
		if p["id"] == selected:
			# The footprint's front edges again, over the pieces, so the
			# selection shows even where the building covers the ground.
			var d := IsoS.diamond(Vector2(p["cell"]), Vector2(p["size"]))
			var o := _origin()
			w.draw_polyline(
				PackedVector2Array([o + d[3], o + d[2], o + d[1]]), Color(UiTheme.AMBER, 0.95), 1.0
			)
	if ghost_id != "":
		var good := UiTheme.GOOD if ghost_ok else UiTheme.BAD
		_foot(w, ghost_cell, ghost_size(), good, 0.35)
		# Which way the ghost will face, as an arrow on the ground at its
		# front edge (a foundation looks the same every way round). An arrow
		# pointing up the screen sits behind the building, so it goes first.
		# Pieces that face only one way get no arrow.
		var face := posmod(int(ArtS.FACES.get(ghost_id, 0)) + ghost_turn, TownS.TURNS)
		var arrow := ghost_turns() > 1
		if arrow and face >= 2:
			_facing_arrow(w, face)
		var key := _ghost_key()
		_sprite(w, key, _sprite_rect(key, ghost_cell), Color(1, 1, 1), 0.72)
		if arrow and face < 2:
			_facing_arrow(w, face)


func _facing_arrow(w: CanvasItem, face: int) -> void:
	var dir: Vector2 = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)][face]
	var side := Vector2(-dir.y, dir.x)
	var mid := Vector2(ghost_cell) + Vector2(ghost_size()) * 0.5
	var o := _origin()
	var pts := PackedVector2Array()
	# A long arrow with a shaft, so the isometric squash cannot make it read
	# sideways. A back arrow stands further out so it shows past the building.
	# Smaller for a one-cell piece.
	var k := clampf(float(ghost_size().x) * 0.5, 0.6, 1.0)
	var base := (0.6 if face < 2 else 1.1) * k
	for at: Vector2 in ARROW_SHAPE:
		pts.append(o + IsoS.cell_to_surface(mid + (dir * (base + at.x * k) + side * at.y * k)))
	w.draw_colored_polygon(pts, Color(UiTheme.AMBER, 0.95))
	var ring := pts.duplicate()
	ring.append(pts[0])
	w.draw_polyline(ring, UiTheme.INK, 1.0)


func _foot(w: CanvasItem, cell: Vector2i, cells: Vector2i, col: Color, fill: float) -> void:
	var pts := IsoS.diamond(Vector2(cell), Vector2(cells))
	for i in pts.size():
		pts[i] += _origin()
	w.draw_colored_polygon(pts, Color(col, fill))
	var ring := pts.duplicate()
	ring.append(pts[0])
	w.draw_polyline(ring, Color(col, 0.9), 1.0)


func _sprite(w: CanvasItem, key: String, rect: Rect2, tint: Color, alpha: float) -> void:
	var piece: Array = ArtS.PIECES[key]
	w.draw_texture_rect_region(ATLAS, rect, Rect2(piece[0]), Color(tint, alpha))
	var light: Rect2i = piece[1]
	if light.size.x > 0:
		# Lit windows and fires are not tinted by the night.
		w.draw_texture_rect_region(ATLAS, rect, Rect2(light), Color(1, 1, 1, alpha))


func _draw_bloom() -> void:
	var list := _drawn.duplicate()
	if ghost_id != "":
		var key := _ghost_key()
		list.append({"id": ghost_id, "key": key, "rect": _sprite_rect(key, ghost_cell), "ghost": 1})
	for p: Dictionary in list:
		var piece: Array = ArtS.PIECES[p["key"]]
		var src: Rect2i = piece[2]
		if src.size.x <= 0:
			continue
		var phase := float(hash(p["id"]) % 628) * 0.01
		var flick := 0.86 + 0.09 * sin(_t * 2.3 + phase) + 0.05 * sin(_t * 5.9 + phase * 1.7)
		var alpha := flick * (0.6 if p.has("ghost") else 1.0)
		var at: Vector2 = (p["rect"] as Rect2).position + Vector2(piece[3])
		_bloom.draw_texture_rect_region(
			BLOOM, Rect2(at, Vector2(src.size) * 2.0), Rect2(src), Color(1, 1, 1, alpha)
		)
	if _flash_t < FLASH_TIME:
		for p: Dictionary in _drawn:
			if p["id"] == _flash_id:
				_draw_flash(p)


func _draw_flash(p: Dictionary) -> void:
	# The new look washes gold, then sparks rise off its footprint.
	var k := _flash_t / FLASH_TIME
	var rect: Rect2 = p["rect"]
	var src := Rect2(ArtS.PIECES[p["key"]][0])
	var wash := Color(1.0, 0.85, 0.5, 0.85 * (1.0 - k) * (1.0 - k))
	_bloom.draw_texture_rect_region(ATLAS, rect, src, wash)
	var base := _origin() + IsoS.cell_to_surface(Vector2(p["cell"]) + Vector2(p["size"]) * 0.5)
	for i in 12:
		var spread := float((i * 37) % 13 - 6) * 4.0
		var rise := k * (40.0 + float((i * 53) % 7) * 8.0)
		var at := base + Vector2(spread, -rise - float(i % 3) * 6.0)
		_bloom.draw_rect(Rect2(at, Vector2(2, 2)), Color(1.0, 0.8, 0.4, 1.0 - k))


func _draw_overlay() -> void:
	# Level badges at each footprint's front corner, in screen pixels so
	# the numbers stay sharp.
	if world == null:
		return
	var lantern := int(town.get("lantern", 1))
	var front := Vector2(TownS.LANTERN_AT + TownS.LANTERN_SIZE)
	_badge(cell_to_screen(front) + Vector2(0, 4), str(lantern))
	var half := Vector2(TownS.BUILDING_SIZE) * 0.5
	for p: Dictionary in town.get("placed", []):
		var id := str(p["id"])
		if id == ghost_skip:
			continue
		var cell := Vector2(int(p["x"]), int(p["y"]))
		var monument := DecorS.is_monument(id)
		var lvl := DecorS.monument_level(town, id) if monument else int(levels.get(id, 0))
		if lvl <= 0:
			_sign(cell_to_screen(cell + half), id, 1.0)
		else:
			var at := cell_to_screen(cell + Vector2(TownS.BUILDING_SIZE)) + Vector2(0, 4)
			_badge(at, str(lvl))
			if ready_ids.has(id):
				_overlay.draw_circle(at + Vector2(10, -9), 6.0, UiTheme.INK)
				_overlay.draw_circle(at + Vector2(10, -9), 4.5, UiTheme.GOOD)
	if ghost_id != "" and not TownS.building(ghost_id).is_empty():
		if int(levels.get(ghost_id, 0)) <= 0:
			_sign(cell_to_screen(Vector2(ghost_cell) + half), ghost_id, 0.85)


func _sign(at: Vector2, id: String, alpha: float) -> void:
	## A foundation's sign: the building it will be, floating above it.
	var tex: Texture2D = _icons.get(id)
	if tex == null:
		return
	var c := at + Vector2(0, -30)
	_overlay.draw_circle(c, 16.0, Color(UiTheme.INK, alpha))
	_overlay.draw_circle(c, 14.0, Color(Color("6a4520"), alpha))
	_overlay.draw_texture_rect(
		tex, Rect2(c - Vector2(11, 11), Vector2(22, 22)), false, Color(1, 1, 1, alpha)
	)


func _badge(at: Vector2, text: String) -> void:
	var o := _overlay
	if not Rect2(Vector2.ZERO, size).grow(16.0).has_point(at):
		return
	o.draw_circle(at, 11.0, UiTheme.INK)
	o.draw_circle(at, 9.0, Color("6a4520"))
	o.draw_circle(at, 7.5, UiTheme.AMBER.darkened(0.15))
	var font := UiTheme.BODY_FONT
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	o.draw_string(
		font, at + Vector2(-sz.x * 0.5, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.INK
	)


class MarkButton:
	extends Button
	## The round ✓ / ✗ / turn buttons that ride with the ghost. Drawn, so
	## no font needs the glyphs.
	var kind := "ok"

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		size = Vector2(56, 56)

	func _draw() -> void:
		var c := size * 0.5
		var col: Color = {"ok": UiTheme.GOOD, "no": UiTheme.BAD}.get(kind, UiTheme.AMBER)
		if disabled:
			col = UiTheme.MUTED
		draw_circle(c, 24.0, UiTheme.INK)
		draw_circle(c, 21.0, col.darkened(0.35))
		draw_circle(c, 19.0, col.darkened(0.1))
		var ink := UiTheme.INK
		if kind == "ok":
			draw_polyline(
				PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(9, -7)]),
				ink,
				4.0,
				true
			)
		elif kind == "no":
			draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), ink, 4.0, true)
			draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), ink, 4.0, true)
		else:
			# A clockwise turning arrow.
			var r := 9.0
			var end := deg_to_rad(200.0)
			draw_arc(c, r, deg_to_rad(-70.0), end, 20, ink, 3.5, true)
			var tip_at := c + Vector2(cos(end), sin(end)) * r
			var along := Vector2(-sin(end), cos(end))
			var out := Vector2(cos(end), sin(end))
			draw_colored_polygon(
				PackedVector2Array(
					[tip_at + along * 6.0, tip_at + out * 5.0 - along, tip_at - out * 5.0 - along]
				),
				ink
			)
