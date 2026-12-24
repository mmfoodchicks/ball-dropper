extends RefCounted
## One elite's powers while it lives (docs/THREATS_PLAN.md section 2). The
## enemy hands it its hits, its steps and its fall; this holds the plates,
## the healing, the trail and the sprint, and draws their tells.

const ThreatsS := preload("res://src/threats.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")

## How long the last plate's fall and a Vampiric's flush are drawn.
const BREAK := 0.25
const FED := 0.6

var e = null
var arena = null
var list: Array = []
## Armoured: plates left, and the last one's fall.
var plates := 0
var broke_t := 0.0
## Regenerating: healing now.
var healing := false
## Vampiric: a beat of red after it feeds, and the time until it can again.
var fed_t := 0.0
var _sated := 0.0
## Hasted: time into its cycle (walk, flash, sprint).
var haste_t := 0.0
var _unhurt := 0.0
var _walked := 0.0
var _last := Vector2.INF
var _clock := 0.0


func setup(enemy, powers: Array, arena_ref) -> void:
	e = enemy
	arena = arena_ref
	list = powers
	if has("armoured"):
		plates = ThreatsS.PLATES
	if triple():
		e.radius *= ThreatsS.TRIPLE_SIZE


func has(id: String) -> bool:
	return id in list


func triple() -> bool:
	return list.size() > 2


func soaks(amount: float) -> bool:
	## Armoured: a hit breaks one plate, a heavy one two, and does nothing
	## else. Burns and Blight never ask (enemy.take_dot).
	if plates <= 0:
		return false
	plates = maxi(0, plates - (2 if amount >= e.max_hp * ThreatsS.PLATE_HEAVY else 1))
	broke_t = BREAK if plates == 0 else 0.0
	var col := _color("armoured")
	arena.fx.burst(e.position, col, 4 if plates > 0 else 10, 110.0 if plates > 0 else 170.0)
	Sfx.play("bounce", 0.15, -6.0 if plates > 0 else 0.0)
	return true


func hurt() -> void:
	## Any harm, a burn's too, stops the healing.
	_unhurt = 0.0
	healing = false


func landed() -> void:
	## Vampiric: it feeds on a hit that landed (a block or a miss gives it
	## nothing: hero.take_damage says so).
	if not has("vampiric") or not e.alive or _sated > 0.0:
		return
	_sated = ThreatsS.VAMP_EVERY
	e.hp = minf(e.max_hp, e.hp + e.max_hp * ThreatsS.VAMP_HEAL)
	fed_t = FED
	arena.fx.zap(arena.hero.position, e.position, _color("vampiric"))
	arena.fx.floater(e.position + Vector2(0, -e.radius - 14), "FEEDS", Color("ff5d74"), 13)


func sprinting() -> bool:
	return has("hasted") and haste_t >= ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME


func flashing() -> bool:
	return (
		has("hasted")
		and not sprinting()
		and haste_t >= ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME - ThreatsS.HASTE_FLASH
	)


func step(dt: float) -> float:
	## Each step the elite can act (not while frozen). Returns the factor on
	## its walk and its shot clock.
	_clock += dt
	fed_t = maxf(0.0, fed_t - dt)
	broke_t = maxf(0.0, broke_t - dt)
	_sated = maxf(0.0, _sated - dt)
	if has("regenerating"):
		_unhurt += dt
		healing = _unhurt >= ThreatsS.REGEN_AFTER and e.hp < e.max_hp and not arena.frantic
		if healing:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * ThreatsS.REGEN_RATE * dt)
	if has("molten"):
		if _last != Vector2.INF:
			_walked += e.position.distance_to(_last)
		_last = e.position
		if _walked >= ThreatsS.MOLTEN_EVERY:
			_walked = 0.0
			arena.hostile.add_patch(e.position)
	if not has("hasted"):
		return 1.0
	var was := flashing()
	haste_t = fmod(haste_t + dt, ThreatsS.HASTE_EVERY)
	if flashing() and not was:
		Sfx.play("charge_warn", 0.2, -8.0)
	return ThreatsS.HASTE_SPEED if sprinting() else 1.0


func fell() -> void:
	if has("volatile"):
		arena.hostile.add_charge(e.position)


# ---------------------------------------------------------------- drawing


func draw_under(r: float, a: float) -> void:
	## Under the body: the glow of what it leaves behind, the wind of a
	## sprint, and the outline of an elite with three powers.
	var beat := ThreatFX.frame(_clock, 8)
	if triple() and not ThreatFX.look(e, "triple", beat, a):
		e.draw_circle(Vector2.ZERO, r + 6.0, Color(0.95, 0.9, 1.0, 0.16 * a))
		e.draw_arc(Vector2.ZERO, r + 9.0, 0, TAU, 32, Color(0.95, 0.9, 1.0, 0.95 * a), 2.0)
	if has("molten") and not ThreatFX.look(e, "molten", beat, a):
		var glow := 0.9 + 0.04 * (1.0 + sin(_clock * 6.0))
		e.draw_circle(Vector2(0, r * 0.5), r * glow, Color(_color("molten"), 0.3 * a))
	if has("volatile") and not ThreatFX.look(e, "volatile", beat, a):
		var glow := (0.25 + 0.45 * absf(sin(_clock * 4.0))) * a
		e.draw_arc(Vector2.ZERO, r + 7.0, 0, TAU, 24, Color(_color("volatile"), glow), 2.0)
	if sprinting() and not ThreatFX.look(e, "hasted", 4 + beat % 4, a):
		# After-images trail the way it came.
		var back: Vector2 = -e.vel_estimate.normalized()
		for i in 3:
			var at := back * (9.0 + 9.0 * i)
			e.draw_circle(at, r * (0.8 - 0.15 * i), Color(_color("hasted"), 0.2 * a))


func draw_over(r: float, a: float) -> void:
	## Over the body: plates, the flash, healing marks and the icons.
	if plates > 0 and not ThreatFX.look(e, "armoured", ThreatsS.PLATES - plates, a):
		var part := TAU / ThreatsS.PLATES
		for i in plates:
			var from := _clock * 0.5 + part * i
			var to := from + part - 0.12
			e.draw_arc(Vector2.ZERO, r + 5.0, from + 0.12, to, 6, Color(_color("armoured"), a), 4.0)
	if broke_t > 0.0:
		ThreatFX.look(e, "armoured", clampi(7 - int(broke_t / BREAK * 3.0), 5, 7), a)
	if flashing() and not ThreatFX.look(e, "hasted", _flash_frame(), a):
		e.draw_circle(Vector2.ZERO, r + 4.0, Color(0.85, 1.0, 1.0, 0.6 * a))
	if fed_t > 0.0 and not ThreatFX.look(e, "vampiric", mini(7, int((1.0 - fed_t / FED) * 8)), a):
		e.draw_circle(Vector2.ZERO, r, Color(0.9, 0.1, 0.2, 0.5 * fed_t * a))
	if healing:
		_draw_heal(r, a)
		if not ThreatFX.look(e, "regenerating", ThreatFX.frame(_clock, 8), a):
			_draw_marks(r, a)
	_draw_icons(r, a)


func _color(id: String) -> Color:
	return ThreatsS.POWERS[id]["color"]


func _flash_frame() -> int:
	var into := haste_t - (ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME - ThreatsS.HASTE_FLASH)
	return clampi(int(into / ThreatsS.HASTE_FLASH * 4.0), 0, 3)


func _draw_marks(r: float, a: float) -> void:
	for i in 2:
		var up := fmod(_clock * 1.4 + i * 0.5, 1.0)
		var at := Vector2(r * (0.7 if i == 0 else -0.7), r * 0.4 - up * r * 1.5)
		var col := Color(_color("regenerating"), (1.0 - up) * a)
		e.draw_rect(Rect2(at - Vector2(1, 4), Vector2(2, 8)), col)
		e.draw_rect(Rect2(at - Vector2(4, 1), Vector2(8, 2)), col)


func _draw_heal(r: float, a: float) -> void:
	## The slice of its bar it is winning back.
	var w := r * 2.0
	var from := w * clampf(e.hp / e.max_hp, 0.0, 1.0)
	var beat := 0.5 + 0.5 * sin(_clock * 12.0)
	var slice := minf(w - from, w * ThreatsS.REGEN_RATE * 2.0)
	e.draw_rect(Rect2(-w * 0.5 + from, -r - 10.0, slice, 3.0), Color(0.85, 1.0, 0.7, beat * a))


func _draw_icons(r: float, a: float) -> void:
	var x := -(list.size() - 1) * 7.0
	for id: String in list:
		ThreatFX.icon(e, id, Vector2(x, -r - 20.0), a)
		x += 14.0
