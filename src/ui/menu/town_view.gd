extends Control
## The Town grid (docs/MENU_PLAN.md, The Town): a top-down field of 32 px
## tiles around the Lantern. One finger drags to pan; a tap selects the
## Lantern or a building. In placement mode a ghost building sits on the
## grid: dragging the ghost moves it (snapped, green where it fits, red
## where it does not), dragging anywhere else pans, and ✓ / ✗ ride with it.
##
## The whole town is drawn once into a child "World" control; panning only
## moves that control, so nothing is redrawn while the finger moves.

signal tapped(id: String)
signal ghost_confirmed(id: String, cell: Vector2i)
signal ghost_cancelled

const TownS := preload("res://src/town.gd")

const TILE := float(TownS.TILE)
## A press becomes a pan (or a ghost drag) after this many pixels.
const DRAG_START := 10.0
## How far past the grid edge the view may pan.
const EDGE := 72.0
## Ghost drags near the view edge pan the view this fast.
const AUTO_PAN := 420.0
const AUTO_PAN_ZONE := 40.0
## The ✓ and ✗ sit this far outside the ghost's corners.
const MARK_OUT := 12.0

## Building looks: wall, roof (placeholder art until phase 2b-ii).
const LOOKS := {
	"vital": [Color("8a5a3c"), Color("b8442c")],
	"power": [Color("6c6470"), Color("3e3a48")],
	"headstart": [Color("7a6a4a"), Color("4c6a3a")],
	"rapid": [Color("6a5040"), Color("8a6a2a")],
	"bounty": [Color("5a6a4a"), Color("6a3a2a")],
	"swift": [Color("6a7280"), Color("2e5a6a")],
}

var town: Dictionary = {}
var levels: Dictionary = {}
var selected := ""
## Extra room to pan past the bottom edge (the drawer covers it).
var bottom_room := 0.0:
	set(v):
		bottom_room = v
		_clamp_cam()

var world: Control
var cam := Vector2.ZERO

var ghost_id := ""
var ghost_cell := Vector2i.ZERO
var ghost_ok := false
var _ok_btn: Button
var _no_btn: Button

var _mode := ""  # "", "pending", "pan", "ghost"
var _press := Vector2.ZERO
var _press_cam := Vector2.ZERO
var _grab := Vector2.ZERO
var _last := Vector2.ZERO
var _textures := {}
var _lantern_tex: Texture2D


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	world = Control.new()
	world.name = "World"
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.size = Vector2(TownS.GRID) * TILE
	world.draw.connect(_draw_world)
	add_child(world)
	_lantern_tex = UiTheme.icon_tex("lantern")
	for b: Dictionary in TownS.BUILDINGS:
		_textures[b["id"]] = UiTheme.icon_tex(str(b["icon"]))
	_ok_btn = _mark_button(true)
	_no_btn = _mark_button(false)
	resized.connect(_on_resized)


func setup(town_data: Dictionary, building_levels: Dictionary) -> void:
	town = town_data
	levels = building_levels
	if world != null:
		world.queue_redraw()


func _on_resized() -> void:
	if cam == Vector2.ZERO:
		center_on(TownS.LANTERN_AT, TownS.LANTERN_SIZE)
	_clamp_cam()


func center_on(cell: Vector2i, cells: Vector2i) -> void:
	var c := (Vector2(cell) + Vector2(cells) * 0.5) * TILE
	cam = c - size * 0.5
	_clamp_cam()


func view_center_cell() -> Vector2i:
	var c := (cam + size * 0.5) / TILE - Vector2(TownS.BUILDING_SIZE) * 0.5
	return Vector2i(roundi(c.x), roundi(c.y))


func _clamp_cam() -> void:
	if world == null:
		return
	var span := world.size
	var lo := Vector2(-EDGE, -EDGE)
	var hi := span - size + Vector2(EDGE, EDGE + bottom_room)
	for axis in 2:
		if hi[axis] < lo[axis]:
			var mid := (span[axis] - size[axis]) * 0.5
			lo[axis] = mid
			hi[axis] = mid
	cam = cam.clamp(lo, hi)
	world.position = -cam
	_place_marks()


# ---------------------------------------------------------------- input


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press = mb.position
			_last = mb.position
			_press_cam = cam
			_mode = "pending"
			if ghost_id != "" and _ghost_rect().grow(8.0).has_point(mb.position + cam):
				_mode = "ghost"
				_grab = mb.position + cam - Vector2(ghost_cell) * TILE
		else:
			if _mode == "pending":
				_tap(mb.position + cam)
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


func _tap(at: Vector2) -> void:
	var cell := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
	if TownS.lantern_rect().has_point(cell):
		tapped.emit("lantern")
		return
	for p: Dictionary in town.get("placed", []):
		if p["id"] == ghost_id:
			continue
		if TownS.footprint(Vector2i(int(p["x"]), int(p["y"]))).has_point(cell):
			tapped.emit(str(p["id"]))
			return
	tapped.emit("")


# ---------------------------------------------------------------- ghost


func start_ghost(id: String, cell: Vector2i) -> void:
	ghost_id = id
	ghost_cell = cell.clamp(Vector2i.ZERO, TownS.GRID - TownS.BUILDING_SIZE)
	ghost_ok = TownS.fits(town, id, ghost_cell)
	selected = ""
	world.queue_redraw()
	_place_marks()


func end_ghost() -> void:
	ghost_id = ""
	_mode = ""
	world.queue_redraw()
	_place_marks()


func _move_ghost_to(pointer: Vector2) -> void:
	var at := (pointer + cam - _grab) / TILE
	var cell := Vector2i(roundi(at.x), roundi(at.y)).clamp(
		Vector2i.ZERO, TownS.GRID - TownS.BUILDING_SIZE
	)
	if cell == ghost_cell:
		return
	ghost_cell = cell
	ghost_ok = TownS.fits(town, ghost_id, cell)
	world.queue_redraw()
	_place_marks()


func _ghost_rect() -> Rect2:
	return Rect2(Vector2(ghost_cell) * TILE, Vector2(TownS.BUILDING_SIZE) * TILE)


func _place_marks() -> void:
	if _ok_btn == null:
		return
	var on := ghost_id != ""
	_ok_btn.visible = on
	_no_btn.visible = on
	if not on:
		return
	var r := _ghost_rect()
	# Centred a little outside the ghost's corners: 56-unit targets with a
	# clear gap, so a mis-tap on ✓ does not cancel.
	var lift := Vector2(0, -_ok_btn.size.y - 6.0)
	_no_btn.position = r.position + lift + Vector2(-MARK_OUT - _no_btn.size.x * 0.5, 0)
	_ok_btn.position = r.position + lift + Vector2(r.size.x + MARK_OUT - _ok_btn.size.x * 0.5, 0)
	_ok_btn.disabled = not ghost_ok


func _mark_button(ok: bool) -> Button:
	var b := MarkButton.new()
	b.name = "PlaceOk" if ok else "PlaceCancel"
	b.ok = ok
	b.visible = false
	b.pressed.connect(_on_mark.bind(ok))
	world.add_child(b)
	return b


func _on_mark(ok: bool) -> void:
	if ok and ghost_ok:
		ghost_confirmed.emit(ghost_id, ghost_cell)
	elif not ok:
		ghost_cancelled.emit()


# ---------------------------------------------------------------- drawing


func _draw_world() -> void:
	var w := world
	var grid := Vector2(TownS.GRID)
	# Night earth with a soft tile pattern, warmer near the Lantern.
	w.draw_rect(Rect2(Vector2.ZERO, grid * TILE), Color("1d1820"))
	for y in TownS.GRID.y:
		for x in TownS.GRID.x:
			if (x + y) % 2 == 0:
				w.draw_rect(Rect2(Vector2(x, y) * TILE, Vector2(TILE, TILE)), Color(1, 1, 1, 0.018))
	var lantern := int(town.get("lantern", 1))
	var heart := (Vector2(TownS.LANTERN_AT) + Vector2(TownS.LANTERN_SIZE) * 0.5) * TILE
	var reach := 150.0 + 26.0 * lantern
	for i in 8:
		w.draw_circle(heart, reach * (1.0 - i / 8.0), Color(1.0, 0.66, 0.3, 0.035))
	if ghost_id != "":
		_draw_grid_lines(w)
	_draw_lantern(w, lantern)
	for p: Dictionary in town.get("placed", []):
		var id := str(p["id"])
		if id == ghost_id:
			continue
		_draw_building(w, id, Vector2i(int(p["x"]), int(p["y"])), 1.0)
	if ghost_id != "":
		var r := _ghost_rect()
		var tint := Color(UiTheme.GOOD, 0.28) if ghost_ok else Color(UiTheme.BAD, 0.32)
		w.draw_rect(r, tint)
		_draw_building(w, ghost_id, ghost_cell, 0.7)
		w.draw_rect(r, Color(UiTheme.GOOD if ghost_ok else UiTheme.BAD, 0.9), false, 2.0)
	# Grid border.
	w.draw_rect(Rect2(Vector2.ZERO, grid * TILE), Color(UiTheme.BRASS, 0.35), false, 2.0)


func _draw_grid_lines(w: CanvasItem) -> void:
	var col := Color(1, 1, 1, 0.06)
	for x in TownS.GRID.x + 1:
		w.draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, TownS.GRID.y * TILE), col, 1.0)
	for y in TownS.GRID.y + 1:
		w.draw_line(Vector2(0, y * TILE), Vector2(TownS.GRID.x * TILE, y * TILE), col, 1.0)


func _draw_lantern(w: CanvasItem, lantern: int) -> void:
	var r := Rect2(Vector2(TownS.LANTERN_AT) * TILE, Vector2(TownS.LANTERN_SIZE) * TILE)
	var c := r.get_center()
	_ellipse(w, c + Vector2(0, 30), Vector2(44, 14), Color(0, 0, 0, 0.45))
	# Stone plinth, brass band, then the Lantern itself.
	w.draw_rect(Rect2(c + Vector2(-30, 8), Vector2(60, 22)), UiTheme.INK)
	w.draw_rect(Rect2(c + Vector2(-28, 10), Vector2(56, 18)), Color("7a6a62"))
	w.draw_rect(Rect2(c + Vector2(-28, 10), Vector2(56, 4)), Color("b9873a"))
	w.draw_texture_rect(_lantern_tex, Rect2(c + Vector2(-34, -52), Vector2(68, 68)), false)
	if selected == "lantern":
		w.draw_rect(r.grow(-2.0), UiTheme.AMBER, false, 2.0)
	_badge(w, r.end - Vector2(14, 14), str(lantern))


func _draw_building(w: CanvasItem, id: String, cell: Vector2i, alpha: float) -> void:
	var r := Rect2(Vector2(cell) * TILE, Vector2(TownS.BUILDING_SIZE) * TILE)
	var look: Array = LOOKS.get(id, [Color.GRAY, Color.DIM_GRAY])
	var lvl := int(levels.get(id, 0))
	var a := alpha
	_ellipse(w, r.get_center() + Vector2(0, 24), Vector2(30, 8), Color(0, 0, 0, 0.4 * a))
	if lvl <= 0:
		# Foundations: a stone outline and beams, waiting for level 1.
		w.draw_rect(r.grow(-8.0), Color(0.45, 0.4, 0.42, 0.55 * a), false, 3.0)
		w.draw_line(
			r.position + Vector2(10, 52),
			r.position + Vector2(30, 18),
			Color(0.55, 0.4, 0.3, a),
			4.0
		)
		w.draw_line(
			r.position + Vector2(54, 52),
			r.position + Vector2(34, 18),
			Color(0.55, 0.4, 0.3, a),
			4.0
		)
	else:
		var wall := Rect2(r.position + Vector2(9, 26), Vector2(46, 30))
		w.draw_rect(wall.grow(2.0), Color(UiTheme.INK, a))
		w.draw_rect(wall, Color(look[0], a))
		w.draw_rect(Rect2(wall.position, Vector2(wall.size.x, 4)), Color(1, 1, 1, 0.08 * a))
		var roof := PackedVector2Array(
			[
				r.position + Vector2(4, 28),
				r.position + Vector2(32, 6),
				r.position + Vector2(60, 28),
			]
		)
		var rim := PackedVector2Array(
			[
				r.position + Vector2(1, 30),
				r.position + Vector2(32, 3),
				r.position + Vector2(63, 30),
			]
		)
		w.draw_colored_polygon(rim, Color(UiTheme.INK, a))
		w.draw_colored_polygon(roof, Color(look[1], a))
		# A lit door: the building is in use.
		w.draw_rect(Rect2(r.position + Vector2(27, 40), Vector2(10, 16)), Color(UiTheme.INK, a))
		w.draw_rect(Rect2(r.position + Vector2(29, 42), Vector2(6, 14)), Color(1.0, 0.72, 0.35, a))
	var tex: Texture2D = _textures.get(id)
	if tex != null:
		w.draw_texture_rect(
			tex, Rect2(r.position + Vector2(20, 8), Vector2(24, 24)), false, Color(1, 1, 1, a)
		)
	if id == selected:
		w.draw_rect(r.grow(1.0), UiTheme.AMBER, false, 2.0)
	if lvl > 0 and alpha >= 1.0:
		_badge(w, r.end - Vector2(9, 9), str(lvl))


func _badge(w: CanvasItem, at: Vector2, text: String) -> void:
	w.draw_circle(at, 11.0, UiTheme.INK)
	w.draw_circle(at, 9.0, Color("6a4520"))
	w.draw_circle(at, 7.5, UiTheme.AMBER.darkened(0.15))
	var font := UiTheme.BODY_FONT
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	w.draw_string(
		font, at + Vector2(-sz.x * 0.5, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.INK
	)


func _ellipse(w: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var ang := TAU * i / 24.0
		pts.append(c + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	w.draw_colored_polygon(pts, col)


class MarkButton:
	extends Button
	## The round ✓ / ✗ that ride with the ghost. Drawn, so no font needs
	## the glyphs.
	var ok := true

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		size = Vector2(56, 56)

	func _draw() -> void:
		var c := size * 0.5
		var col := UiTheme.GOOD if ok else UiTheme.BAD
		if disabled:
			col = UiTheme.MUTED
		draw_circle(c, 24.0, UiTheme.INK)
		draw_circle(c, 21.0, col.darkened(0.35))
		draw_circle(c, 19.0, col.darkened(0.1))
		var ink := UiTheme.INK
		if ok:
			draw_polyline(
				PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(9, -7)]),
				ink,
				4.0,
				true
			)
		else:
			draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), ink, 4.0, true)
			draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), ink, 4.0, true)
