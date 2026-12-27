extends RefCounted
## One roll per encounter. Independent of movement, drops and the Nightfall RNG.
## A burst locks its heading before the warning, then finishes without tracking.
enum Pattern { GATES, PINWHEEL, PETALS, SWEEP }

const WARN := 0.52
const PULSES := [2, 6, 1, 4]
const GAPS := [0.33, 0.115, 0.0, 0.18]
const COLORS := [Color("ffcf62"), Color("76e8ff"), Color("ff88ca"), Color("ff8052")]

var kind := 0
var fan := 0
var spin := 1
var _start := 0.0
var _turn := 0
var _pulse := -1
var _wait := 0.0
var _arms := 0


func roll(fixed_seed: int) -> void:
	var dice := RandomNumberGenerator.new()
	if fixed_seed:
		dice.seed = hash("boss attacks %d" % fixed_seed)
	else:
		dice.randomize()
	kind = dice.randi_range(0, Pattern.size() - 1)
	fan = dice.randi_range(0, 2)
	spin = 1 if dice.randi_range(0, 1) else -1


func cancel() -> void:
	_pulse = -1


func begin(heading: float, phase: int, mega: bool) -> void:
	_pulse = 0
	_wait = WARN
	var bonus := (1 if phase >= 3 else 0) + (2 if mega else 0)
	_turn += 1
	match kind:
		Pattern.GATES:
			# A pair of opposite exits. The second ring turns by half a lane.
			_arms = 14 + bonus * 2
			_start = heading + spin * _turn * 0.64
		Pattern.PINWHEEL:
			_arms = 4 + bonus
			_start = heading + spin * 0.42
		Pattern.PETALS:
			_arms = 6 + bonus
			_start = heading + (PI / _arms if _turn % 2 else 0.0)
		Pattern.SWEEP:
			_arms = 5 + bonus
			_start = heading - spin * 0.51


func rays() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in _arms:
		var a := _start + TAU * i / _arms
		match kind:
			Pattern.GATES:
				if i % (_arms >> 1) != 0:
					out.append(Vector2.from_angle(a + spin * _pulse * PI / _arms))
			Pattern.PINWHEEL:
				out.append(Vector2.from_angle(a + spin * _pulse * 0.19))
			Pattern.PETALS:
				for j in [-1, 0, 1]:
					out.append(Vector2.from_angle(a + j * 0.115))
			Pattern.SWEEP:
				var offset := (i - (_arms - 1) * 0.5) * 0.20
				out.append(Vector2.from_angle(_start + spin * _pulse * 0.34 + offset))
	return out


func step(dt: float, boss) -> void:
	if _pulse < 0:
		return
	_wait -= dt
	if _wait > 0.0:
		return
	boss._strike_t = 0.4
	var i := 0
	for dir in rays():
		var speed := 1.0
		if kind == Pattern.PETALS and i % 3 != 1:
			speed = 0.71
		boss._shoot(dir, speed)
		i += 1
	_pulse += 1
	if _pulse >= PULSES[kind]:
		cancel()
	else:
		_wait += GAPS[kind]


func draw(boss, radius: float) -> void:
	# Show the real next bearings, including the open lanes, on both sprites.
	var color: Color = COLORS[kind]
	var warning := _pulse == 0
	color.a = 0.85 if warning else 0.58
	for i in 4:
		var axis := Vector2.from_angle(boss.elapsed * spin + i * PI * 0.5)
		boss.draw_circle(axis * (radius + 6.0), 2.8, color)
	if _pulse < 0:
		return
	var length := 14.0 + (1.0 - clampf(_wait / WARN, 0.0, 1.0)) * 32.0
	for dir in rays():
		boss.draw_line(dir * radius, dir * (radius + length), color, 2.0)
