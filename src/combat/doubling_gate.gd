extends Node2D
## The Doubling Gate (docs/ITEM_WEB.md section 6): a ×2 bar that floats
## GATE_AHEAD px ahead of the hero as they move and fades while they stand
## still. Everything that crosses it doubles once: the hero's straight
## shots, enemy shots, and regular enemies (never elites or the boss).
## Copies carry a "doubled" mark, obey the shot and enemy caps, and a
## doubled enemy drops nothing and gives no kill credit.

const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")

const COLOR := Color(0.32, 0.92, 0.52)

var arena = null
## 0 hidden, 1 shown; it only doubles while mostly shown.
var shown := 0.0
## The bar's centre and its facing (the hero's last move direction).
var centre := Vector2.ZERO
var facing := Vector2.RIGHT
var flash := 0.0
## Things near the bar by instance id -> which side they were on.
var _sides := {}
var _pop_t := 0.0
var _tex: Texture2D = null


func _ready() -> void:
	z_index = 2
	if ResourceLoader.exists("res://assets/sprites/gate_frame.png"):
		_tex = load("res://assets/sprites/gate_frame.png")


func step(dt: float) -> void:
	var hero = arena.hero
	var fade := dt / TuneS.GATE_FADE
	shown = clampf(shown + (fade if hero.moving and hero.alive else -fade), 0.0, 1.0)
	if hero.last_move != Vector2.ZERO:
		facing = hero.last_move
	centre = hero.position + facing * TuneS.GATE_AHEAD
	flash = maxf(0.0, flash - dt * 3.0)
	_pop_t = maxf(0.0, _pop_t - dt)
	var sides := {}
	var live := shown >= 0.5
	for b in arena.bullets.duplicate():
		if b.alive and not b.doubled and b.mode == "straight":
			if _crossed(b, b.radius, sides) and live:
				_double_shot(b)
	for b in arena.enemy_bullets.duplicate():
		if b.alive and not b.doubled and b.wait_t <= 0.0:
			if _crossed(b, b.radius, sides) and live:
				_double_enemy_shot(b)
	for e in arena.enemies.duplicate():
		if e.alive and not e.doubled and not e.is_elite and e.spawn_t <= 0.0:
			if _crossed(e, e.radius, sides) and live:
				_double_enemy(e)
	_sides = sides
	queue_redraw()


func _crossed(thing, r: float, sides: Dictionary) -> bool:
	## True when `thing` moved from one side of the bar to the other since
	## the last step, within the bar's width. Only things close to the bar
	## are tracked, so the bar swinging round as the hero turns doesn't
	## count as crossing.
	var rel: Vector2 = thing.position - centre
	var along := rel.dot(facing)
	var across := rel.dot(facing.orthogonal())
	if absf(along) > r + 24.0 or absf(across) > TuneS.GATE_W * 0.5 + r:
		return false
	var id: int = thing.get_instance_id()
	var side := 1 if along >= 0.0 else -1
	sides[id] = side
	return _sides.has(id) and int(_sides[id]) != side


func _double_shot(b) -> void:
	b.doubled = true
	if arena.bullets.size() >= BalanceS.SHOT_CAP:
		return
	var c = b.twin()
	c.vel = b.vel.rotated(TuneS.GATE_TURN)
	b.vel = b.vel.rotated(-TuneS.GATE_TURN)
	arena.add_shot(c)
	flash = 1.0


func _double_enemy_shot(b) -> void:
	b.doubled = true
	if arena.enemy_bullets.size() >= TuneS.GATE_ENEMY_SHOT_CAP:
		return
	var c = b.twin()
	c.vel = b.vel.rotated(TuneS.GATE_TURN)
	b.vel = b.vel.rotated(-TuneS.GATE_TURN)
	arena.add_child(c)
	arena.enemy_bullets.append(c)
	flash = 1.0


func _double_enemy(e) -> void:
	e.doubled = true
	if arena.alive_enemy_count() >= BalanceS.ALIVE_CAP:
		return
	var side: Vector2 = facing.orthogonal() * (e.radius + 4.0)
	var c = arena.spawn_copy(e, e.position + side)
	if c == null:
		return
	e.position = arena.terrain.slide(e.position, -side * 0.5, e.radius)
	flash = 1.0
	if _pop_t <= 0.0:
		_pop_t = 0.25
		arena.fx.floater(c.position + Vector2(0, -c.radius - 8), "×2", COLOR, 15)


func _draw() -> void:
	## The Sieve's gate frame, turned across the hero's path, with "×2" on
	## the hero's side of it.
	if shown <= 0.0:
		return
	var a := shown * (0.6 + 0.4 * flash)
	var at := centre - position
	draw_set_transform(at, facing.orthogonal().angle(), Vector2.ONE)
	var rect := Rect2(-TuneS.GATE_W * 0.5, -5.0, TuneS.GATE_W, 10.0)
	draw_rect(rect, Color(COLOR, 0.25 * a))
	if _tex != null:
		draw_texture_rect(_tex, rect.grow(2.0), false, Color(COLOR, a))
	else:
		draw_rect(rect, Color(COLOR, a), false, 2.0)
	for side in [-1, 1]:
		var x: float = side * (TuneS.GATE_W * 0.5 - 3)
		draw_rect(Rect2(x - 2, -6, 4, 12), Color(1, 0.95, 0.7, a))
		if flash > 0:
			draw_rect(Rect2(x - 1, 7 + 7 * (1 - flash), 3, 3), Color(1, 1, 1, flash))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	var label := at - facing * 16.0 + Vector2(-8, 5)
	draw_string(font, label, "×2", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(COLOR, a))
