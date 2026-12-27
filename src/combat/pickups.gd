extends Node2D
## Keep large rewards cheap by scattering a few weighted balls per elite.
const ItemFX := preload("res://src/fx/item_fx.gd")
const BALL := preload("res://assets/sprites/ball.png")
const TuneS := preload("res://src/item_tuning.gd")
const GOLD := Color("ffda61")
const RIPE := Color("ff9a3c")
const REACH := 44.0
const LAND_TIME := 0.42
const BLINK_AGE := LAND_TIME + 7.0
const EXPIRE_AGE := BLINK_AGE + 2.0
var show_mines := false
var terrain
var drops: Array = []
var remaining := 0
var clock := 0.0
## Ripe Balls (the run's flag, set by collect): piles grow while they lie.
var ripe := false
## The last collect(): piles taken (Ball Rush) and the part of the pay that
## was Ripe's growth (Deep Pockets counts the rest), with the fraction
## carried so small piles still grow.
var last_piles := 0
var last_ripe := 0
var _ripe_carry := 0.0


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


func landed(drop: Dictionary) -> bool:
	return float(drop["age"]) >= LAND_TIME


func take(drop: Dictionary) -> int:
	## A Ball Thief stuffs a pile in its sack: off the ground, not paid.
	var i := drops.find(drop)
	if i < 0:
		return 0
	drops.remove_at(i)
	remaining -= int(drop["value"])
	queue_redraw()
	return int(drop["value"])


func closest(pos: Vector2) -> Vector2:
	var best := pos
	var dist := INF
	for drop: Dictionary in drops:
		var d := pos.distance_squared_to(drop.pos)
		if d < dist:
			best = drop.pos
			dist = d
	return best


func collect(dt: float, hero, reach_mult := 1.0, ripe_on := false) -> int:
	## Balls within REACH (times Scoop's share) of the hero, not behind
	## cover, with Ripe Balls' growth (last_ripe says how much of it).
	ripe = ripe_on
	last_piles = 0
	last_ripe = 0
	if drops.is_empty():
		return 0
	clock += dt
	var total := 0
	var grown := 0.0
	for i in range(drops.size() - 1, -1, -1):
		var drop: Dictionary = drops[i]
		drop.age += dt
		# Fetch keeps growth ticking and guarantees time to collect on release.
		if drop.get("carried", false):
			drop["expires"] = maxf(EXPIRE_AGE, drop.age + 1.0)
		elif drop.age >= float(drop.get("expires", EXPIRE_AGE)):
			remaining -= int(drop.value)
			drops.remove_at(i)
			continue
		if drop.age < LAND_TIME or not hero.alive:
			continue
		var p: Vector2 = drop.pos
		if p.distance_to(hero.position) > REACH * reach_mult:
			continue
		if terrain.blocked(p, hero.position, 2):
			continue
		total += int(drop.value)
		last_piles += 1
		if ripe:
			grown += drop.value * TuneS.ripe_share(drop.age - LAND_TIME)
		drops.remove_at(i)
	remaining -= total
	if grown > 0.0:
		_ripe_carry += grown
		last_ripe = int(_ripe_carry)
		_ripe_carry -= last_ripe
	queue_redraw()
	return total + last_ripe


func collect_all() -> int:
	## Clear a fixture and return its remaining value. Live waves leave drops alone.
	var total := remaining
	drops.clear()
	remaining = 0
	queue_redraw()
	return total


func _draw() -> void:
	for drop: Dictionary in drops:
		if drop.age >= BLINK_AGE and not drop.get("carried", false):
			if fmod(drop.age - BLINK_AGE, 0.4) >= 0.24:
				continue
		var t := minf(1, drop.age / LAND_TIME)
		var p: Vector2 = drop.from.lerp(drop.pos, t)
		var h := 24.0 * sin(t * PI) if t < 1 else absf(sin(drop.age * 3)) * 2
		draw_circle(p + Vector2(0, 4), 5, Color(0, 0, 0, 0.45))
		p.y -= h
		# Ripe Balls: each step of growth swells the pile and warms its glow.
		var grown: float = TuneS.ripe_share(drop.age - LAND_TIME) if ripe else 0.0
		var half := 8.0 + grown * 10.0
		draw_circle(p, 11 + grown * 14.0, Color(GOLD.lerp(RIPE, grown / TuneS.RIPE_MAX), 0.16))
		draw_texture_rect(
			BALL, Rect2(p.round() - Vector2(half, half), Vector2(half, half) * 2), false
		)
		if grown > 0:
			var n := roundi(3 * grown / TuneS.RIPE_MAX)
			for i in n:
				draw_rect(Rect2(p.round() + Vector2(i * 4 - 5, half + 1), Vector2(3, 2)), RIPE)
		if show_mines and t >= 1 and not drop.get("carried", false):
			ItemFX.cue(self, ItemFX.Cue.MINE, p + Vector2(8, -7), 0.85 + 0.15 * sin(clock * 9))
		if sin(clock * 4 + p.x) > 0.75:
			draw_line(p - Vector2(8, 9), p - Vector2(2, 9), Color.WHITE, 1.5)
			draw_line(p - Vector2(5, 12), p - Vector2(5, 6), Color.WHITE, 1.5)
