extends Control
## The trail map: one path that winds up from the Lantern, a node per story
## step (three Warden wins and the Eclipse per ring). Behind the hero the
## path is lit; the next node is a faint dotted "?"; one step further the
## path fades out and nothing past it is drawn (docs/MENU_PLAN.md, The map).
##
## Lives inside a DragScroll. Ring scenery drifts sideways as the view
## scrolls up, so the climb reads as heading up and to the right.
##
## Drawn in three layers so scrolling stays cheap on long trails: ground
## and the path with its nodes are drawn once (and on resize); only the
## scenery between them redraws while scrolling, and only what is on screen.

signal node_tapped(step: int)
signal ring_tapped(ring: int)
signal next_tapped

const StoryS := preload("res://src/story.gd")

## Vertical distance between two steps of the trail.
const STEP := 168.0
const BOTTOM_PAD := 110.0
## Room above the fade end, so the scroll stops just past it.
const TOP_PAD := 70.0
## Horizontal swing of each node, as a fraction of the width from centre.
const SWING := [0.0, -0.2, 0.18, -0.16, 0.22, -0.2, 0.15, -0.22, 0.19, -0.15]
## Ground tint for each ring; rings past the last reuse it.
const GROUND := [Color("2c2540"), Color("3a201c"), Color("251c36"), Color("3d2716")]
## How far the scenery slides left per pixel scrolled up.
const DRIFT := 0.14
## Height over which two rings' ground tints blend.
const BLEND := 80.0
## How bright the next, unknown node is (1 is fully lit).
const NEXT_FADE := 0.7

var area := 1
var wins := 0
var hero_id := "ranger"
## The steps the hero has reached; the hero stands on this node.
var reached := 0
## How far the parent ScrollContainer has scrolled (drives the drift).
var scroll_offset := 0.0:
	set(v):
		scroll_offset = v
		if _props_layer != null:
			_props_layer.queue_redraw()
## The visible band of the trail, in this control's coordinates.
var view_top := 0.0
var view_height := 2000.0

var _props: Array = []
var _hero: Control
## The layer being drawn; every draw call below goes to it.
var _c: CanvasItem = self
var _ground_layer: Control
var _props_layer: Control
var _path_layer: Control
## The whole path as one polyline (for keeping scenery off it).
var _path_pts := PackedVector2Array()
# Held here: a texture loaded inside _draw is freed before the frame renders.
var _lamp_tex := UiTheme.icon_tex("lantern")
var _dawn_tex := UiTheme.icon_tex("sunrise")


func setup(ring_area: int, ring_wins: int, hero: String) -> void:
	area = ring_area
	wins = ring_wins
	hero_id = hero
	reached = StoryS.memories_found(area, wins)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fill the view when the trail is still short; the extra is night sky.
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = content_height()
	resized.connect(_place)
	_ground_layer = _layer("Ground", _paint_ground)
	_props_layer = _layer("Scenery", _paint_props)
	_path_layer = _layer("Path", _paint_path)
	_build_props()
	_hero = HeroToken.new()
	_hero.hero_id = hero_id
	_hero.name = "Hero"
	add_child(_hero)
	for step in reached + 1:
		var b := Button.new()
		b.name = "Node%d" % step
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(76, 76)
		b.pressed.connect(_tap_node.bind(step))
		add_child(b)
	var nxt := Button.new()
	nxt.name = "NextNode"
	nxt.flat = true
	nxt.focus_mode = Control.FOCUS_NONE
	nxt.size = Vector2(76, 76)
	nxt.pressed.connect(func() -> void: next_tapped.emit())
	add_child(nxt)
	for ring in range(1, ring_of(reached + 1) + 1):
		add_child(_ring_tag(ring))
	_place()


func _layer(layer_name: String, painter: Callable) -> Control:
	var layer := Layer.new()
	layer.name = layer_name
	layer.painter = painter
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


func _ring_tag(ring: int) -> Button:
	## A ring's name on a brass chip. The button is taller than the chip so
	## the tap target is a comfortable 56 px.
	var tag := Button.new()
	tag.name = "Ring%d" % ring
	tag.flat = true
	tag.focus_mode = Control.FOCUS_NONE
	tag.pressed.connect(func() -> void: ring_tapped.emit(ring))
	var chip := UiTheme.panel("ChipPanel")
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	chip.grow_vertical = Control.GROW_DIRECTION_BOTH
	var label := UiTheme.label(str(StoryS.area_info(ring)["name"]), 13, UiTheme.AMBER, true)
	chip.add_child(label)
	tag.add_child(chip)
	return tag


func content_height() -> float:
	return BOTTOM_PAD + (reached + 2) * STEP + TOP_PAD


static func ring_of(step: int) -> int:
	## The ring a step belongs to; the Lantern (step 0) is ring 1.
	return maxi(1, ceili(step / float(StoryS.steps_per_ring())))


static func is_eclipse(step: int) -> bool:
	return step > 0 and step % StoryS.steps_per_ring() == 0


func node_pos(step: int) -> Vector2:
	var x: float = size.x * (0.5 + SWING[step % SWING.size()])
	return Vector2(x, size.y - BOTTOM_PAD - step * STEP)


func hero_pos() -> Vector2:
	return node_pos(reached)


func boundary_y(ring: int) -> float:
	## Where ring `ring` begins: halfway between its first step and the one
	## before it.
	var first := (ring - 1) * StoryS.steps_per_ring() + 1
	return (node_pos(first - 1).y + node_pos(first).y) * 0.5


func fade(y: float) -> float:
	## 1 behind the hero, dimmer at the next node, 0 one step past it.
	var y_hero := node_pos(reached).y
	var y_next := node_pos(reached + 1).y
	var y_end := node_pos(reached + 2).y
	if y >= y_hero:
		return 1.0
	if y >= y_next:
		return lerpf(NEXT_FADE, 1.0, (y - y_next) / (y_hero - y_next))
	return clampf(NEXT_FADE * (y - y_end) / (y_next - y_end), 0.0, NEXT_FADE)


func _place() -> void:
	if _hero == null:
		return
	# At the very start the hero waits beside the Lantern, not on it.
	var beside := Vector2(46, 4) if reached == 0 else Vector2(6, 0)
	_hero.position = hero_pos() + beside - Vector2(40, 74)
	for step in reached + 1:
		var b: Button = get_node("Node%d" % step)
		b.position = node_pos(step) - b.size * 0.5
	var nxt: Button = get_node("NextNode")
	nxt.position = node_pos(reached + 1) - nxt.size * 0.5
	_path_pts = PackedVector2Array()
	for step in reached + 2:
		_path_pts.append_array(_bezier(step))
	for ring in range(1, ring_of(reached + 1) + 1):
		var tag: Button = get_node("Ring%d" % ring)
		# Measured here, in the tree, where the theme sizes the chip.
		var chip_w := (tag.get_child(0) as Control).get_combined_minimum_size().x
		tag.size = Vector2(chip_w + 8.0, 56.0)
		var y := boundary_y(ring)
		# Sit on the side of the width the path is not crossing.
		var left := _path_x(y) > size.x * 0.5
		tag.position = Vector2(12.0 if left else size.x - tag.size.x - 12.0, y - tag.size.y * 0.5)
	for layer: Control in [_ground_layer, _props_layer, _path_layer]:
		layer.queue_redraw()


func _tap_node(step: int) -> void:
	node_tapped.emit(step)


# ---------------------------------------------------------------- drawing


func _paint_ground(layer: CanvasItem) -> void:
	_c = layer
	_draw_ground()
	_draw_boundaries()


func _paint_props(layer: CanvasItem) -> void:
	_c = layer
	_draw_props()


func _paint_path(layer: CanvasItem) -> void:
	_c = layer
	_draw_trail()
	_draw_nodes()


func _draw_ground() -> void:
	## Ring-tinted ground, blended at ring edges, fading into the night sky
	## ahead of the hero.
	var y_end := node_pos(reached + 2).y
	var band := 24.0
	var y := size.y
	while y > y_end:
		var y2 := maxf(y - band, y_end)
		var c1 := _ground_at(y)
		var c2 := _ground_at(y2)
		c1.a *= fade(y)
		c2.a *= fade(y2)
		var pts := PackedVector2Array(
			[Vector2(0, y), Vector2(size.x, y), Vector2(size.x, y2), Vector2(0, y2)]
		)
		_c.draw_polygon(pts, PackedColorArray([c1, c1, c2, c2]))
		y = y2


func _ring_at(y: float) -> int:
	var ring := 1
	while ring < 64 and boundary_y(ring + 1) > y:
		ring += 1
	return ring


static func _ground(ring: int) -> Color:
	return GROUND[clampi(ring, 1, GROUND.size()) - 1]


func _ground_at(y: float) -> Color:
	## The ring's tint, meeting its neighbours halfway at each boundary.
	# Never tint ahead with a ring not reached yet (it would leak its look
	# before the Eclipse falls).
	var ring := mini(_ring_at(y), area)
	var col := _ground(ring)
	var to_top := y - boundary_y(ring + 1)
	if to_top < BLEND and ring < area:
		col = col.lerp(_ground(ring + 1), 0.5 * (1.0 - to_top / BLEND))
	if ring > 1:
		var to_bottom := boundary_y(ring) - y
		if to_bottom < BLEND:
			col = col.lerp(_ground(ring - 1), 0.5 * (1.0 - to_bottom / BLEND))
	col.a = 0.82
	return col


func _draw_boundaries() -> void:
	## A row of brass studs across the width where each ring begins.
	for ring in range(1, ring_of(reached + 1) + 1):
		var y := boundary_y(ring)
		var a := fade(y)
		var x := 10.0
		while x < size.x:
			_c.draw_circle(Vector2(x, y), 1.6, Color(UiTheme.BRASS, 0.55 * a))
			x += 14.0


func _bezier(from: int) -> PackedVector2Array:
	var p0 := node_pos(from)
	var p1 := node_pos(from + 1)
	var c0 := p0 + Vector2(0, -STEP * 0.55)
	var c1 := p1 + Vector2(0, STEP * 0.55)
	var pts := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		var u := 1.0 - t
		pts.append(u * u * u * p0 + 3 * u * u * t * c0 + 3 * u * t * t * c1 + t * t * t * p1)
	return pts


func _draw_trail() -> void:
	for step in reached:
		var pts := _bezier(step)
		_c.draw_polyline(pts, Color(1.0, 0.7, 0.3, 0.12), 18.0, true)
		_c.draw_polyline(pts, UiTheme.INK, 9.0, true)
		_c.draw_polyline(pts, Color("d99a48"), 6.0, true)
		_c.draw_polyline(pts, Color(1.0, 0.95, 0.8, 0.55), 2.0, true)
	# Ahead: dots to the next node, then dots that fade out one step on.
	var next_at := node_pos(reached + 1)
	for step in [reached, reached + 1]:
		var pts := _bezier(step)
		var carry := 0.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			var d := carry
			while d < seg:
				var p := a.lerp(b, d / seg)
				d += 17.0
				if p.distance_to(next_at) < 26.0:
					continue  # keep the "?" ring clear
				var alpha := fade(p.y) * 0.9
				_c.draw_circle(p, 3.4, Color(UiTheme.INK, alpha))
				_c.draw_circle(p, 2.4, Color(UiTheme.SOFT, alpha))
			carry = d - seg


func _draw_nodes() -> void:
	# The Lantern, home.
	var home := node_pos(0)
	for i in 6:
		_c.draw_circle(home, 54.0 - i * 7.0, Color(1.0, 0.7, 0.3, 0.05))
	_disc(home, 30.0)
	_c.draw_texture_rect(_lamp_tex, Rect2(home - Vector2(28, 44), Vector2(56, 56)), false)
	_caption(home + Vector2(0, 34), "THE LANTERN", UiTheme.SOFT)
	# Steps already reached: a lit lamp each, a dawn for an Eclipse.
	for step in range(1, reached + 1):
		var p := node_pos(step)
		for i in 4:
			_c.draw_circle(p, 34.0 - i * 6.0, Color(1.0, 0.7, 0.3, 0.05))
		_disc(p, 24.0)
		var off := Vector2(-30, -34) if step == reached else Vector2(0, -12)
		var sz := 30.0 if step == reached else 40.0
		_c.draw_texture_rect(
			_dawn_tex if is_eclipse(step) else _lamp_tex,
			Rect2(p + off - Vector2(sz, sz) * 0.5, Vector2(sz, sz)),
			false
		)
		_side_caption(p, "MEMORY %d" % step, UiTheme.MUTED)
	# The next step: unknown.
	var nxt := node_pos(reached + 1)
	var a := fade(nxt.y)
	_c.draw_arc(nxt, 22.0, 0.0, TAU, 40, Color(UiTheme.INK, a), 5.0, true)
	_c.draw_arc(nxt, 22.0, 0.0, TAU, 40, Color(UiTheme.SOFT, a * 0.8), 2.0, true)
	var font := UiTheme.HEADING_FONT
	var q_size := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	_c.draw_string_outline(
		font,
		nxt + Vector2(-q_size.x * 0.5, 9),
		"?",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		26,
		4,
		Color(UiTheme.INK, a)
	)
	_c.draw_string(
		font,
		nxt + Vector2(-q_size.x * 0.5, 9),
		"?",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		26,
		Color(UiTheme.CREAM, a)
	)


func _disc(c: Vector2, r: float) -> void:
	_ellipse(c + Vector2(0, 5), Vector2(r + 3, r * 0.42 + 3), UiTheme.INK)
	_ellipse(c + Vector2(0, 3), Vector2(r, r * 0.42), Color("6a4520"))
	_ellipse(c, Vector2(r, r * 0.4), Color("8a6c62"))
	_ellipse(c + Vector2(0, -1), Vector2(r * 0.8, r * 0.28), Color("a88a7a"))


func _caption(at: Vector2, text: String, col: Color) -> void:
	var font := UiTheme.BODY_FONT
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var pos := at + Vector2(-w * 0.5, 12)
	_c.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, UiTheme.INK)
	_c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


func _side_caption(node: Vector2, text: String, col: Color) -> void:
	## Beside the node, on the outer side, clear of the path (which leaves
	## each node straight up and down).
	var font := UiTheme.BODY_FONT
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var x := node.x + 34.0 if node.x >= size.x * 0.5 else node.x - 34.0 - w
	var pos := Vector2(clampf(x, 6.0, size.x - w - 6.0), node.y + 8.0)
	_c.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, UiTheme.INK)
	_c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var ang := TAU * i / 32.0
		pts.append(c + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	_c.draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- scenery


func _build_props() -> void:
	## Deterministic scenery for every ring the trail has reached.
	_props.clear()
	var rng := RandomNumberGenerator.new()
	var last_step := reached + 2
	for step in last_step:
		rng.seed = 7919 * (step + 1)
		for i in 4:
			var ring := mini(ring_of(step + 1), area)
			(
				_props
				. append(
					{
						"kind": _kind_for(ring, rng.randi() % 2),
						"step": step + rng.randf(),
						"x": rng.randf(),
						"scale": rng.randf_range(0.7, 1.25),
						"flip": rng.randf() < 0.5,
					}
				)
			)


static func _kind_for(ring: int, pick: int) -> String:
	match mini(ring, 4):
		1:
			return ["lamp", "rock"][pick]
		2:
			return ["cinders", "tree"][pick]
		3:
			return ["crystal", "spire"][pick]
	return ["vent", "pillar"][pick]


func _draw_props() -> void:
	# scroll_offset is 0 at the bottom and negative further up the trail.
	var drift := scroll_offset * DRIFT
	var span := size.x + 120.0
	for prop: Dictionary in _props:
		var y: float = size.y - BOTTOM_PAD - float(prop["step"]) * STEP
		if y < view_top - 80.0 or y > view_top + view_height + 80.0:
			continue
		var x: float = fposmod(float(prop["x"]) * span + drift, span) - 60.0
		# Keep the trail clear: props fade out as they drift onto the path.
		var a := fade(y) * clampf((absf(x - _path_x(y)) - 40.0) / 30.0, 0.0, 1.0)
		if a <= 0.01:
			continue
		var s: float = prop["scale"]
		var dir := -1.0 if prop["flip"] else 1.0
		_prop(str(prop["kind"]), Vector2(x, y), s, dir, a)


func _path_x(y: float) -> float:
	## Where the drawn path crosses height y (sampled from the beziers).
	var n := _path_pts.size()
	if n < 2:
		return size.x * 0.5
	var t := (size.y - BOTTOM_PAD - y) / STEP
	var seg := clampi(floori(t), 0, reached + 1)
	var first := seg * 25
	for i in range(first, mini(first + 25, n) - 1):
		var a := _path_pts[i]
		var b := _path_pts[i + 1]
		if (a.y - y) * (b.y - y) <= 0.0:
			return lerpf(a.x, b.x, (a.y - y) / maxf(a.y - b.y, 0.001))
	return _path_pts[clampi(first, 0, n - 1)].x


func _prop(kind: String, p: Vector2, s: float, dir: float, a: float) -> void:
	var ink := Color(UiTheme.INK, 0.9 * a)
	_ellipse(p + Vector2(0, 2), Vector2(18, 5) * s, Color(0, 0, 0, 0.35 * a))
	match kind:
		"lamp":
			# A dead lamp post: nobody has lit it since the Orbfall.
			_c.draw_line(p, p + Vector2(0, -46) * s, ink, 5.0 * s)
			_c.draw_line(p, p + Vector2(0, -46) * s, Color(0.29, 0.25, 0.33, a), 3.0 * s)
			_c.draw_line(
				p + Vector2(0, -44) * s,
				p + Vector2(9 * dir, -44) * s,
				Color(0.29, 0.25, 0.33, a),
				2.5 * s
			)
			var head := p + Vector2(9 * dir, -40) * s
			_c.draw_rect(Rect2(head - Vector2(5, 6) * s, Vector2(10, 11) * s), ink)
			_c.draw_rect(
				Rect2(head - Vector2(3, 4) * s, Vector2(6, 7) * s), Color(0.2, 0.18, 0.26, a)
			)
		"rock":
			_poly(p, s, dir, [[-16, 0], [-12, -10], [-3, -15], [8, -12], [15, -4], [14, 0]], ink)
			_poly(
				p + Vector2(0, -1),
				s,
				dir,
				[[-13, 0], [-10, -9], [-3, -13], [7, -10], [12, -3], [11, 0]],
				Color(0.27, 0.24, 0.32, a)
			)
			_poly(
				p + Vector2(0, -1),
				s,
				dir,
				[[-8, -9], [-3, -12], [6, -9], [-2, -8]],
				Color(0.4, 0.36, 0.45, a)
			)
		"cinders":
			_poly(p, s, dir, [[-20, 0], [-12, -9], [-2, -13], [10, -10], [20, 0]], ink)
			_poly(
				p + Vector2(0, -1),
				s,
				dir,
				[[-17, 0], [-10, -8], [-2, -11], [8, -8], [17, 0]],
				Color(0.25, 0.14, 0.12, a)
			)
			for d: Vector2 in [Vector2(-7, -5), Vector2(3, -8), Vector2(9, -3), Vector2(-1, -2)]:
				var q := p + Vector2(d.x * dir, d.y) * s
				_c.draw_circle(q, 3.5 * s, Color(1.0, 0.45, 0.15, 0.18 * a))
				_c.draw_circle(q, 1.4 * s, Color(1.0, 0.62, 0.25, 0.95 * a))
		"tree":
			var trunk := Color(0.23, 0.14, 0.12, a)
			_c.draw_line(p, p + Vector2(2 * dir, -40) * s, ink, 6.0 * s)
			_c.draw_line(p, p + Vector2(2 * dir, -40) * s, trunk, 4.0 * s)
			for br: Array in [[-26, -10, -18], [-33, 11, -28], [-20, 9, -30]]:
				var from: Vector2 = p + Vector2(1 * dir, br[0]) * s
				var to: Vector2 = p + Vector2(br[1] * dir, br[2]) * s
				_c.draw_line(from, to, ink, 4.0 * s)
				_c.draw_line(from, to, trunk, 2.2 * s)
		"crystal":
			for c: Array in [[-7, 30, -0.25], [4, 42, 0.12], [12, 22, 0.4]]:
				var base: Vector2 = p + Vector2(c[0] * dir, 0) * s
				var tip: Vector2 = base + Vector2(sin(c[2]) * dir, -1).normalized() * c[1] * s
				var side := Vector2(5, 0) * s
				var pts := PackedVector2Array([base - side * 1.3, tip, base + side * 1.3])
				_c.draw_colored_polygon(pts, ink)
				_c.draw_colored_polygon(
					PackedVector2Array([base - side, tip, base + side]),
					Color(0.55, 0.42, 0.85, 0.85 * a)
				)
				_c.draw_colored_polygon(
					PackedVector2Array([base, tip, base + side]), Color(0.78, 0.68, 1.0, 0.7 * a)
				)
		"spire":
			_poly(p, s, dir, [[-10, 0], [-2, -52], [3, -50], [11, 0]], ink)
			_poly(
				p + Vector2(0, -1),
				s,
				dir,
				[[-8, 0], [-1, -48], [2, -47], [9, 0]],
				Color(0.2, 0.16, 0.28, a)
			)
			_poly(
				p + Vector2(0, -1),
				s,
				dir,
				[[-1, -48], [2, -47], [4, -10], [1, -10]],
				Color(0.32, 0.27, 0.42, a)
			)
		"vent":
			for i in 4:
				_c.draw_circle(
					p + Vector2(0, -22 - i * 4) * s,
					(14 - i * 3) * s,
					Color(1.0, 0.6, 0.25, 0.06 * a)
				)
			_poly(p, s, dir, [[-18, 0], [-9, -12], [9, -12], [18, 0]], ink)
			_poly(
				p + Vector2(0, -1),
				s,
				dir,
				[[-15, 0], [-8, -10], [8, -10], [15, 0]],
				Color(0.3, 0.18, 0.12, a)
			)
			_c.draw_line(
				p + Vector2(-6, -10) * s,
				p + Vector2(6, -10) * s,
				Color(1.0, 0.7, 0.3, 0.9 * a),
				2.0 * s
			)
		_:
			# A broken pillar of the old city.
			_c.draw_rect(Rect2(p + Vector2(-9, -44) * s, Vector2(18, 44) * s), ink)
			_c.draw_rect(
				Rect2(p + Vector2(-7, -42) * s, Vector2(14, 42) * s), Color(0.42, 0.3, 0.22, a)
			)
			_c.draw_rect(
				Rect2(p + Vector2(-7, -42) * s, Vector2(4, 42) * s), Color(0.55, 0.42, 0.3, a)
			)
			_poly(p, s, dir, [[-12, -44], [12, -44], [8, -52], [-4, -48]], ink)


func _poly(p: Vector2, s: float, dir: float, pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for v: Array in pts:
		out.append(p + Vector2(v[0] * dir, v[1]) * s)
	_c.draw_colored_polygon(out, col)


class Layer:
	extends Control
	## One drawing layer of the trail; the map paints it through `painter`.
	var painter: Callable
	## How many times this layer has been painted (tests check that
	## scrolling repaints only the scenery).
	var paints := 0

	func _draw() -> void:
		paints += 1
		painter.call(self)


class HeroToken:
	extends Control
	## The hero standing on their node: the idle row of the sprite sheet at
	## 2x, nearest filtered.

	var hero_id := "ranger"
	var _sheet: Texture2D
	var _t := 0.0

	func _ready() -> void:
		size = Vector2(80, 80)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sheet = load("res://assets/sprites/anim_%s.png" % hero_id)

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var frame := int(_t * 8.0) % 8
		draw_texture_rect_region(_sheet, Rect2(0, 0, 80, 80), Rect2(frame * 40, 0, 40, 40))
