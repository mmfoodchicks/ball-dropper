extends Node2D
## The Sieve: the dropper phase after every fifth wave and before the boss
## (docs/SIEVE_PLAN.md). The balls earned since the last Sieve fall through
## a fixed board with this visit's random gates:
##  - a multiplier xN turns a ball into N balls (it never runs out); each
##    ball passes each multiplier once, and a jump pad resets that;
##  - an add gives balls and runs out; a subtract takes balls until its
##    counter runs dry, then switches off; a "?" is one of them, hidden
##    until a ball hits it;
##  - jump pads throw a ball back up once; portals link in pairs.
## Each ball dropped carries an equal share of the throw (at most
## DROP_MAX_VISIBLE are dropped), so a big throw still fills the board, and
## a Sieve pays at most JACKPOT_MULT times its throw.

signal finished(result)

const BalanceS := preload("res://src/balance.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")
const FxS := preload("res://src/fx/fx.gd")

const MULT_COLOR := Color(0.32, 0.92, 0.52)
const ADD_COLOR := Color(0.42, 0.72, 1.0)
const SUB_COLOR := Color(1.0, 0.4, 0.4)
const MYST_COLOR := Color(1.0, 0.82, 0.3)
const JUMP_COLOR := Color(0.74, 0.5, 1.0)
const PORTAL_COLORS := [Color(0.35, 0.95, 1.0), Color(1.0, 0.45, 0.85)]

var run = null
var external_stepping := false

var rng := RandomNumberGenerator.new()
var board := {}
var balls: Array = []
var fx = null

var phase := "aim"
var aim_x := 240.0
var started_bank := 0
## Real balls not yet dropped, and how many dropped balls they make.
var queue_left := 0
var drops_left := 0
var drops_total := 0
## Real balls each dropped ball stands for.
var unit := 1.0
var collected := 0
## Landed + in play + not yet dropped: the jackpot cap watches this.
var potential := 0
var cap := 0
var jackpot := false
var sieve_index := 0

var _spawn_acc := 0.0
var _timeout := 0.0
var _settle_t := 0.0
var _auto_t := 0.0
var _bot_aim := -1.0
var _finished_emitted := false
## Per-frame sound aggregation so hundreds of balls make one blip.
var _evt := {}
## Balls made mid-iteration (copies, adds) join the sim next tick.
var _pending: Array = []
var _ball_tex: Texture2D = null
var _gate_tex: Texture2D = null
var _art: Node2D = null


func _ready() -> void:
	rng.randomize()
	if board.is_empty():
		var waves: Array = run.dropper_waves()
		sieve_index = maxi(0, waves.find(run.wave))
		board = (
			BoardGenS
			. setup(
				rng,
				{
					"avoid": run.sieve_boards,
					"sieve": sieve_index,
					"area": run.area,
					"lucky": run.lucky_gates,
					"hacker": run.gate_hacker,
					"mystery": run.mystery_guaranteed,
				}
			)
		)
	run.sieve_boards.append(board["base"])
	# Upgrade-driven physics (Heavy and Rubber Balls).
	board["phys"] = {
		"g": BalanceS.GRAVITY * run.ball_gravity_mult,
		"bounce": run.ball_restitution_mult,
	}
	fx = FxS.new()
	fx.z_index = 10
	add_child(fx)
	_art = Node2D.new()
	_art.z_index = -1
	_art.draw.connect(_draw_static)
	add_child(_art)
	if ResourceLoader.exists("res://assets/sprites/ball.png"):
		_ball_tex = load("res://assets/sprites/ball.png")
	if ResourceLoader.exists("res://assets/sprites/gate_frame.png"):
		_gate_tex = load("res://assets/sprites/gate_frame.png")


func _physics_process(delta: float) -> void:
	if not external_stepping:
		step(delta)


func begin_drop() -> void:
	if phase != "aim":
		return
	phase = "dropping"
	# Only what was earned since the last Sieve is thrown (the owner: no
	# double dipping); the rest of the bank waits untouched.
	started_bank = run.sieve_throw()
	run.balls -= started_bank
	queue_left = started_bank
	drops_total = mini(started_bank, BalanceS.DROP_MAX_VISIBLE)
	drops_left = drops_total
	unit = started_bank / float(maxi(1, drops_total))
	potential = started_bank
	cap = started_bank * BalanceS.JACKPOT_MULT
	_timeout = BalanceS.BOARD_TIMEOUT
	Sfx.play("drop_start")


func set_aim(x: float) -> void:
	aim_x = clampf(x, 40.0, 440.0)


# ---------------------------------------------------------------- stepping


func step(dt: float) -> void:
	fx.step(dt)
	_evt = {}
	for gate: Dictionary in board["gates"]:
		gate["flash"] = maxf(0.0, gate["flash"] - dt * 4.0)
		if not gate["active"]:
			gate["fade"] = maxf(0.0, gate["fade"] - dt * 2.0)
	for jump: Dictionary in board["jumps"]:
		jump["flash"] = maxf(0.0, jump["flash"] - dt * 4.0)
	for pair: Dictionary in board["portals"]:
		pair["flash"] = maxf(0.0, pair["flash"] - dt * 3.0)
	if run.autoplay and phase == "aim":
		_auto_t += dt
		set_aim(auto_aim_x())
		if _auto_t > 0.4:
			begin_drop()
	if phase == "dropping":
		_spawn_tick(dt)
		_physics_tick(dt)
		_timeout -= dt
		if _timeout <= 0.0:
			# Safety net: whatever is still on the board counts as landed.
			for ball: BoardGenS.Ball in balls:
				collected += ball.val
			balls.clear()
			collected += queue_left
			queue_left = 0
			drops_left = 0
		if drops_left <= 0 and balls.is_empty() and _pending.is_empty():
			phase = "settled"
			_settle_t = 0.9
	elif phase == "settled":
		_settle_t -= dt
		if _settle_t <= 0.0 and not _finished_emitted:
			_finished_emitted = true
			finished.emit(result())
	_play_events()
	queue_redraw()


func result() -> Dictionary:
	var mult := 0.0
	if started_bank > 0:
		mult = collected / float(started_bank)
	return {
		"start": started_bank,
		"final": collected,
		"mult": mult,
		"board": board.get("id", ""),
		"jackpot": jackpot,
	}


func status() -> Dictionary:
	var in_flight := queue_left
	for ball: BoardGenS.Ball in balls + _pending:
		in_flight += ball.val
	return {
		"phase": phase,
		"start": started_bank,
		"in_flight": in_flight,
		"collected": collected,
		"on_screen": balls.size(),
	}


func _spawn_tick(dt: float) -> void:
	if drops_left <= 0:
		return
	_spawn_acc += BalanceS.DROP_RATE * dt
	while _spawn_acc >= 1.0 and drops_left > 0:
		_spawn_acc -= 1.0
		if balls.size() >= BalanceS.MAX_SIM_BALLS:
			return
		# Shares that add up to the throw exactly.
		var k := drops_total - drops_left
		var value := (
			int(floor(started_bank * (k + 1) / float(drops_total)))
			- int(floor(started_bank * k / float(drops_total)))
		)
		drops_left -= 1
		queue_left -= value
		var pos := Vector2(aim_x + rng.randf_range(-26.0, 26.0), BalanceS.DROP_Y)
		var vel := Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(20.0, 60.0))
		balls.append(BoardGenS.make_ball(pos, vel, value))


func _physics_tick(dt: float) -> void:
	var keep: Array = []
	var sub_dt := dt / 3.0
	var exit_y := BalanceS.BOARD_EXIT_Y
	for ball: BoardGenS.Ball in balls:
		if run.magnet_strength > 0.0:
			_apply_magnet(ball, dt)
		for s in 3:
			BoardGenS.step_ball(ball, board, sub_dt)
		BoardGenS.anti_stuck(ball, dt)
		_sensors(ball)
		if ball.dead:
			continue
		if ball.pos.y > exit_y:
			collected += ball.val
			_evt["tick"] = int(_evt.get("tick", 0)) + 1
			continue
		keep.append(ball)
	if not _pending.is_empty():
		keep.append_array(_pending)
		_pending.clear()
	balls = keep


func _apply_magnet(ball: BoardGenS.Ball, dt: float) -> void:
	## Magnet Gates: working gates pull nearby balls toward themselves,
	## multipliers and subtracts alike. Double-edged by design.
	var best_d := 80.0
	var pull := Vector2.ZERO
	for gate: Dictionary in board["gates"]:
		if not gate["active"]:
			continue
		var gp := Vector2(gate["x"], gate["y"])
		var d := ball.pos.distance_to(gp)
		if d < best_d and d > 4.0:
			best_d = d
			pull = (gp - ball.pos).normalized() * run.magnet_strength
	if pull != Vector2.ZERO:
		ball.vel += pull * dt


# ---------------------------------------------------------------- sensors


func _sensors(ball: BoardGenS.Ball) -> void:
	var cell = board["cells"].get(BoardGenS.cell_key(ball.pos))
	if cell == null:
		return
	for s: Array in cell["sensors"]:
		match int(s[0]):
			BoardGenS.S_GATE:
				var gate: Dictionary = s[1]
				if gate["active"] and BoardGenS.gate_rect(gate).grow(4.0).has_point(ball.pos):
					hit_gate(ball, gate)
			BoardGenS.S_JUMP:
				var j := int(s[1])
				if BoardGenS.jump_rect(board["jumps"][j]).grow(2.0).has_point(ball.pos):
					hit_jump(ball, j)
			BoardGenS.S_PORTAL:
				var pair: Dictionary = board["portals"][int(s[1])]
				var c: Vector2 = pair["a"] if int(s[2]) == 0 else pair["b"]
				if ball.pos.distance_squared_to(c) < BoardGenS.PORTAL_R * BoardGenS.PORTAL_R:
					hit_portal(ball, int(s[1]), int(s[2]))
		if ball.dead:
			return


func hit_gate(ball: BoardGenS.Ball, gate: Dictionary) -> void:
	var bit := 1 << int(gate["id"])
	match str(gate["type"]):
		"mult":
			if ball.used_mult & bit:
				return
			ball.used_mult |= bit
			_reveal(gate)
			_multiply(ball, gate)
		"add":
			if ball.used_add & bit:
				return
			ball.used_add |= bit
			_reveal(gate)
			_add(ball, gate)
		"sub":
			# Adds and subtracts share the bits (gate ids are unique), so a
			# subtract hits each ball once.
			if ball.used_add & bit:
				return
			ball.used_add |= bit
			_reveal(gate)
			_subtract(ball, gate)


func hit_jump(ball: BoardGenS.Ball, index: int) -> void:
	## Each ball uses each pad once; a used pad lets it fall through. The
	## throw lets the ball use every multiplier again (the owner's rule).
	if index < 0:
		return
	var bit := 1 << index
	if ball.used_jump & bit:
		return
	ball.used_jump |= bit
	ball.used_mult = 0
	ball.vel = BoardGenS.jump_velocity(rng)
	board["jumps"][index]["flash"] = 1.0
	_evt["jump"] = true


func hit_portal(ball: BoardGenS.Ball, index: int, side: int) -> void:
	var bit := 1 << index
	if ball.used_port & bit:
		return
	ball.used_port |= bit
	var pair: Dictionary = board["portals"][index]
	var out := BoardGenS.portal_exit(pair, side, ball.vel)
	ball.pos = out[0]
	ball.vel = out[1]
	ball.stuck_at = ball.pos
	pair["flash"] = 1.0
	_evt["portal"] = true


func _reveal(gate: Dictionary) -> void:
	## A "?" shows what it rolled the first time a ball hits it, then stays.
	if not gate["hidden"]:
		return
	gate["hidden"] = false
	fx.floater(Vector2(gate["x"], gate["y"] - 24.0), "? " + _gate_label(gate), MYST_COLOR, 16)
	_evt["myst"] = true


func _room() -> int:
	return BalanceS.MAX_SIM_BALLS - balls.size() - _pending.size()


func _grant(ball: BoardGenS.Ball, count: int, value: int) -> int:
	## Make `count` new balls worth `value` each beside `ball`, up to the
	## jackpot cap (the last one may be smaller, to fill it exactly). Past
	## the on-screen cap the extra ride inside `ball`. Returns how many real
	## balls were added.
	if count <= 0 or value <= 0:
		return 0
	var gained := mini(count * value, cap - potential)
	if gained <= 0:
		_hit_jackpot(ball.pos)
		return 0
	var shares: Array = []
	var left := gained
	while left > 0:
		shares.append(mini(value, left))
		left -= value
	var shown := mini(shares.size(), maxi(0, _room()))
	for i in shown:
		var c := ball.copy()
		c.val = shares[i]
		c.pos = ball.pos + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-2.0, 4.0))
		var spread := rng.randf_range(-0.55, 0.55)
		c.vel = (
			ball.vel.rotated(spread) * rng.randf_range(0.75, 1.05)
			+ Vector2(rng.randf_range(-70.0, 70.0), 0.0)
		)
		c.stuck_at = c.pos
		_pending.append(c)
	for i in range(shown, shares.size()):
		ball.val += int(shares[i])
	potential += gained
	if potential >= cap:
		_hit_jackpot(ball.pos)
	return gained


func _multiply(ball: BoardGenS.Ball, gate: Dictionary) -> void:
	var v := int(gate["value"])
	_grant(ball, v - 1, ball.val)
	gate["flash"] = 1.0
	_evt["mult"] = maxi(int(_evt.get("mult", 0)), v)
	if v >= 4:
		fx.floater(ball.pos + Vector2(0, -12), "x%d!" % v, MULT_COLOR, 15)


func _add(ball: BoardGenS.Ball, gate: Dictionary) -> void:
	if int(gate["uses"]) <= 0:
		return
	_grant(ball, int(gate["value"]), maxi(1, int(round(unit))))
	gate["uses"] = int(gate["uses"]) - 1
	gate["flash"] = 1.0
	_evt["add"] = true
	if int(gate["uses"]) <= 0:
		gate["active"] = false


func _subtract(ball: BoardGenS.Ball, gate: Dictionary) -> void:
	## The counter counts balls of the drop's size; a bigger ball loses that
	## many balls' worth instead of all of itself.
	var counter := int(gate["counter"])
	if counter <= 0:
		return
	var size := maxi(1, int(round(ball.val / maxf(unit, 0.0001))))
	var take := mini(counter, size)
	gate["counter"] = counter - take
	gate["flash"] = 1.0
	_evt["sub"] = true
	if take >= size:
		potential -= ball.val
		ball.dead = true
		fx.burst(ball.pos, SUB_COLOR, 5, 80.0)
	else:
		var lost := mini(ball.val - 1, int(round(take * unit)))
		ball.val -= lost
		potential -= lost
	if int(gate["counter"]) <= 0:
		gate["active"] = false


func _hit_jackpot(pos: Vector2) -> void:
	if jackpot:
		return
	jackpot = true
	fx.floater(pos + Vector2(0, -30), "JACKPOT  x%d!" % BalanceS.JACKPOT_MULT, MYST_COLOR, 24)
	_evt["myst"] = true


# ---------------------------------------------------------------- the bot


func auto_aim_x() -> float:
	## The bot's aim: the drop point with the best expected multiplier from
	## a few phantom balls against this visit's gates, worked out once.
	if _bot_aim >= 0.0:
		return _bot_aim
	var probe := RandomNumberGenerator.new()
	probe.seed = rng.randi()
	var best := -1.0
	_bot_aim = 240.0
	for i in 11:
		var x := 40.0 + 40.0 * i
		var score := BoardGenS.aim_score(board, x, probe, 6)
		if score > best:
			best = score
			_bot_aim = x
	return _bot_aim


# ---------------------------------------------------------------- feedback


func _play_events() -> void:
	if _evt.has("mult"):
		Sfx.play("gate_mult", 0.05, -4.0 + mini(int(_evt["mult"]), 10) * 0.5)
		Sfx.buzz(15, 250)
	if _evt.has("add"):
		Sfx.play("gate_mult", 0.05, -8.0)
	if _evt.has("sub"):
		Sfx.play("gate_sub", 0.05, -6.0)
	if _evt.has("jump"):
		Sfx.play("bounce", 0.1, -6.0)
	if _evt.has("portal") or _evt.has("myst"):
		Sfx.play("mystery")
	if _evt.has("tick"):
		var n := int(_evt["tick"])
		Sfx.play("ball_tick", 0.04, -12.0 + minf(n, 12.0))


# ---------------------------------------------------------------- input


func _unhandled_input(raw: InputEvent) -> void:
	if phase != "aim" and phase != "dropping":
		return
	# The board sits inside the centred gameplay frame.
	var event := make_input_local(raw)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch.position.y > 92.0:
			set_aim(touch.position.x)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.position.y > 92.0:
			set_aim(drag.position.x)


# ---------------------------------------------------------------- drawing


func _draw_static() -> void:
	## The board's fixed parts, drawn once.
	var left := BalanceS.BOARD_LEFT
	var right := BalanceS.BOARD_RIGHT
	var top := BalanceS.BOARD_TOP
	var exit_y := BalanceS.BOARD_EXIT_Y
	_art.draw_rect(
		Rect2(left, top - 20.0, right - left, exit_y - top + 40.0), Color(1, 1, 1, 0.025)
	)
	var wall := Color(0.4, 0.7, 1.0, 0.5)
	_art.draw_line(Vector2(left, top - 20.0), Vector2(left, exit_y + 20.0), wall, 3.0)
	_art.draw_line(Vector2(right, top - 20.0), Vector2(right, exit_y + 20.0), wall, 3.0)
	_art.draw_rect(Rect2(left, exit_y, right - left, 16.0), Color(1.0, 0.82, 0.24, 0.12))
	_art.draw_line(Vector2(left, exit_y), Vector2(right, exit_y), Color(1.0, 0.82, 0.24, 0.5), 2.0)
	for seg: Dictionary in board["rails"]:
		_art.draw_line(seg["a"], seg["b"], Color(0.35, 0.6, 0.95, 0.25), 10.0)
		_art.draw_line(seg["a"], seg["b"], Color(0.6, 0.82, 1.0, 0.95), 5.0)
		_art.draw_circle(seg["a"], 2.6, Color(0.7, 0.88, 1.0))
		_art.draw_circle(seg["b"], 2.6, Color(0.7, 0.88, 1.0))
	var pegs: PackedVector2Array = board["pegs"]
	var radii: PackedFloat32Array = board["radii"]
	for i in pegs.size():
		var r := radii[i]
		if r > BoardGenS.PEG_RADIUS + 1.0:
			# Bumpers: brass rings that kick harder.
			_art.draw_circle(pegs[i], r + 2.0, Color(1.0, 0.75, 0.3, 0.18))
			_art.draw_circle(pegs[i], r, Color(0.85, 0.6, 0.25))
			_art.draw_circle(pegs[i], r * 0.55, Color(1.0, 0.86, 0.5))
		else:
			_art.draw_circle(pegs[i], r + 1.5, Color(0.5, 0.65, 0.95, 0.2))
			_art.draw_circle(pegs[i], r, Color(0.72, 0.82, 1.0))
			_art.draw_circle(pegs[i] + Vector2(-1.2, -1.2), r * 0.4, Color(1, 1, 1, 0.8))


func _draw() -> void:
	var font := preload("res://assets/font/DMSans_700Bold.ttf")
	var top := BalanceS.BOARD_TOP
	for i in board["portals"].size():
		_draw_portals(font, board["portals"][i], i)
	for jump: Dictionary in board["jumps"]:
		_draw_jump(jump)
	for gate: Dictionary in board["gates"]:
		if gate["fade"] > 0.0:
			_draw_gate(font, gate)

	if phase == "aim" or phase == "dropping":
		var ax := aim_x
		var tri := PackedVector2Array(
			[Vector2(ax - 9, top - 24.0), Vector2(ax + 9, top - 24.0), Vector2(ax, top - 8.0)]
		)
		var gold := Color(1.0, 0.82, 0.24)
		draw_polygon(tri, PackedColorArray([gold, gold, gold]))
		var y := top
		while y < top + 70.0:
			draw_line(Vector2(ax, y), Vector2(ax, y + 6.0), Color(1.0, 0.82, 0.24, 0.35), 2.0)
			y += 12.0

	var big := maxf(1.5, unit * 1.5)
	for ball: BoardGenS.Ball in balls:
		var r := BalanceS.BALL_RADIUS
		if ball.val > big:
			r += minf(4.0, log(ball.val / maxf(1.0, unit)) * 0.9)
		if _ball_tex != null:
			var side := (r + 2.0) * 2.0
			draw_texture_rect(
				_ball_tex,
				Rect2(ball.pos.x - side * 0.5, ball.pos.y - side * 0.5, side, side),
				false
			)
		else:
			draw_circle(ball.pos, r, Color(1.0, 0.84, 0.3))


func _gate_label(gate: Dictionary) -> String:
	match str(gate["type"]):
		"mult":
			return "x%d" % int(gate["value"])
		"add":
			return "+%d" % int(gate["value"])
		"sub":
			return "-%d" % int(gate["counter"])
	return ""


func _gate_color(gate: Dictionary) -> Color:
	if gate["hidden"]:
		return MYST_COLOR
	match str(gate["type"]):
		"mult":
			var heat := clampf((int(gate["value"]) - 2) / 3.0, 0.0, 1.0)
			return MULT_COLOR.lerp(Color(1.0, 0.82, 0.24), heat)
		"add":
			return ADD_COLOR
	return SUB_COLOR


func _draw_gate(font: Font, gate: Dictionary) -> void:
	var rect := BoardGenS.gate_rect(gate)
	var flash: float = gate["flash"]
	var col := _gate_color(gate)
	col.a *= gate["fade"]
	var label := "?" if gate["hidden"] else _gate_label(gate)
	if _gate_tex != null:
		draw_texture_rect(_gate_tex, rect.grow(5.0), false, col)
	else:
		draw_rect(rect, Color(col.r, col.g, col.b, 0.14 * col.a))
		draw_rect(rect, col, false, 2.0)
	if flash > 0.0:
		draw_rect(rect, Color(1, 1, 1, 0.3 * flash * col.a))
	if gate["type"] == "add" and not gate["hidden"] and int(gate["max_uses"]) > 0:
		# One pip per use left.
		var n := int(gate["max_uses"])
		var w := 6.0
		var x0 := rect.get_center().x - (n * (w + 2.0)) * 0.5
		for i in n:
			var on := i < int(gate["uses"])
			var pip := Rect2(x0 + i * (w + 2.0), rect.end.y + 5.0, w, 4.0)
			draw_rect(pip, col if on else Color(0.2, 0.22, 0.3, col.a))
	var size := 15
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := rect.get_center() + Vector2(-tw * 0.5, size * 0.36)
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col.lightened(0.3))
	if flash > 0.0:
		draw_rect(rect.grow(3.0), Color(1, 1, 1, 0.5 * flash * col.a), false, 2.0)


func _draw_jump(jump: Dictionary) -> void:
	var rect := BoardGenS.jump_rect(jump)
	var flash: float = jump["flash"]
	var col := JUMP_COLOR.lerp(Color.WHITE, flash * 0.5)
	draw_rect(rect.grow(2.0), Color(col.r, col.g, col.b, 0.18))
	draw_rect(rect, col)
	var cx := rect.get_center().x
	for off: float in [-14.0, 0.0, 14.0]:
		var tip := Vector2(cx + off, rect.position.y - 9.0)
		var tri := PackedVector2Array([tip, tip + Vector2(-5.0, 7.0), tip + Vector2(5.0, 7.0)])
		draw_polygon(tri, PackedColorArray([col, col, col]))


func _draw_portals(font: Font, pair: Dictionary, index: int) -> void:
	var col: Color = PORTAL_COLORS[index % PORTAL_COLORS.size()]
	var flash: float = pair["flash"]
	var glyph := "AB"[index % 2]
	for c: Vector2 in [pair["a"], pair["b"]]:
		draw_circle(c, BoardGenS.PORTAL_R + 3.0, Color(col.r, col.g, col.b, 0.15 + 0.3 * flash))
		draw_arc(c, BoardGenS.PORTAL_R, 0.0, TAU, 24, col, 3.0)
		draw_arc(c, BoardGenS.PORTAL_R * 0.55, 0.0, TAU, 16, Color(col.r, col.g, col.b, 0.6), 2.0)
		var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(
			font, c + Vector2(-tw * 0.5, 4.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col
		)
