extends Node2D
## The dark of a corrupted wave and of the boss's fourth phase
## (docs/THREATS_PLAN.md section 5): the light around the hero shrinks to
## DARK_LIGHT px. What aims by itself finds no enemy beyond it; shots still
## hit whatever they touch, and a hand can aim into the dark.
##
## An enemy that attacks, or warns that it will, gives itself away: it can
## be seen, and so aimed at, until DARK_LIT s later. An elite of the wave
## that falls lights the whole field for DARK_FLASH s. The boss never hides.
##
## This node is the rules and what is drawn where; src/fx/dark_fx.gd has
## the shapes. It lies over the enemies and under the shots.

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")
const DarkFX := preload("res://src/fx/dark_fx.gd")

## Seconds the dark takes to fall and to lift, and to give way to a flash.
const FADE := 0.6
const FLARE := 0.12
## An enemy's height (z_index) in the dark, and over it once it shows.
const UNDER := 3
const OVER := 4
## A shooter shows from the moment its loading ring does (enemy.gd).
const LOADED := 0.38
const SHOOTERS := ["turret", "orbit_ranged", "burst_ranged"]

var arena = null
## How dark it is now, 0 to 1.
var shade := 0.0
## Seconds the whole field is still lit.
var flash_t := 0.0
## Does the dark rule here, whether it is all there yet or not?
var on := false

## Enemies that gave themselves away: instance id to seconds left.
var _shown := {}
var _clock := 0.0


static func over(in_arena) -> Node2D:
	## One for each arena. Shots and the boss come later in the tree, so at
	## the same height they are drawn over it.
	var n := new()
	n.arena = in_arena
	n.z_index = OVER
	n.visible = false
	in_arena.add_child(n)
	return n


# ---------------------------------------------------------------- the rules


func hides(e) -> bool:
	## Is e where nothing can aim at it by itself? Not while the dark is
	## still falling: what can be seen can be aimed at.
	if not on or flash_t > 0.0 or shade < 0.5 or e.is_boss:
		return false
	if _shown.has(e.get_instance_id()):
		return false
	return e.position.distance_to(arena.hero.position) > ThreatsS.DARK_LIGHT


func nearest(from: Vector2):
	## For shots that seek: the nearest enemy, however far and behind any
	## cover, but never one that the dark hides.
	var best = null
	var best_d := INF
	for e in arena._live_targets():
		var d: float = from.distance_squared_to(e.position)
		if d < best_d and not hides(e):
			best_d = d
			best = e
	return best


func fallen(e) -> void:
	## An elite of the wave fell: light everywhere, for a while. A Splitter's
	## pieces are no elites; a Mimic and a Ball Thief don't belong to it.
	if not on or not e.is_elite or e.kind in ThreatsS.EXTRAS:
		return
	flash_t = ThreatsS.DARK_FLASH
	arena.fx.ring(e.position, ThreatsS.DARK_LIGHT, DarkFX.GOLD)
	arena.fx.burst(e.position, DarkFX.GOLD, 18, 260.0)


func gives_away(e) -> bool:
	## Does e attack now, or warn that it is about to?
	if e._strike_t > 0.0 or e.fuse_t >= 0.0 or e.charge_state != "approach":
		return true
	if e.def["behavior"] in SHOOTERS and e.shot_cd < LOADED:
		return true
	if e.powers != null and (e.powers.flashing() or e.powers.sprinting()):
		return true
	match e.kind:
		"magnet":
			return e.brain.on() or e.brain.warning() > 0.0
		"mimic":
			return e.brain.wind_up() < 1.0
		"thief":
			# Leaving with the balls: it, and its way out, can be seen.
			return e.brain.way != Vector2.INF
	return false


func step(dt: float) -> void:
	## After the fight's own step: what shows during the next one.
	on = _wanted()
	flash_t = maxf(0.0, flash_t - dt) if on else 0.0
	if on and flash_t <= 0.0:
		shade = minf(1.0, shade + dt / FADE)
	else:
		shade = maxf(0.0, shade - dt / (FLARE if flash_t > 0.0 else FADE))
	if not on and shade <= 0.0:
		if visible:
			_lift()
		return
	visible = true
	position = arena.hero.position
	_clock += dt
	_watch(dt)
	queue_redraw()


func _wanted() -> bool:
	## The boss's fourth phase, or a corrupted wave: not before its banner
	## has been read.
	var b = arena.boss
	if b != null and b.alive and b.night != null:
		return true
	return arena.director.corrupt and arena.state != "banner"


func _watch(dt: float) -> void:
	## Who gives itself away. Each stands over the dark for as long.
	var shown := {}
	for e in arena.enemies:
		var id: int = e.get_instance_id()
		var left: float = ThreatsS.DARK_LIT
		if not gives_away(e):
			left = float(_shown.get(id, 0.0)) - dt
		if left > 0.0:
			shown[id] = left
		e.z_index = OVER if left > 0.0 else UNDER
	_shown = shown


func _lift() -> void:
	visible = false
	_shown.clear()
	for e in arena.enemies:
		e.z_index = UNDER


# ---------------------------------------------------------------- drawing


func gloom(at: Vector2) -> float:
	## How dark it is at a point of the arena, 0 to 1.
	return shade * DarkFX.falloff(at.distance_to(arena.hero.position))


func _draw() -> void:
	if shade <= 0.0:
		return
	DarkFX.veil(self, shade)
	_draw_ground()
	for d: Dictionary in arena.pickups.drops:
		if arena.pickups.landed(d):
			DarkFX.glint(self, d["pos"] - position, _clock, gloom(d["pos"]))
	for e in arena.enemies:
		if e.alive and not _shown.has(e.get_instance_id()):
			_draw_hidden(e)
	for b in arena.enemy_bullets:
		if b.alive and not b.asleep():
			DarkFX.glow(self, b.position - position, 15.0, DarkFX.SHOT, gloom(b.position))


func _draw_hidden(e) -> void:
	## All the dark shows of an enemy: its eyes. A Mimic in disguise must
	## glint like any ball, or the dark would give it away.
	var a := gloom(e.position)
	if a <= 0.0:
		return
	var at: Vector2 = e.position - position
	if e.disguised:
		DarkFX.glint(self, at, _clock, a)
		return
	a *= clampf(1.0 - e.spawn_t / 0.45, 0.0, 1.0)
	# Where its own eyes are: a Splitter's sit low in its dome.
	at.y += e.radius * (0.3 if e.kind.begins_with("splitter") else -0.25)
	var blink := fmod(_clock + e.weave_seed, 3.6) < 0.12
	DarkFX.eyes(self, at, e._side(), e.is_elite, blink, a)


func _draw_ground() -> void:
	## Ground that hurts, or is about to, is outlined over the dark.
	for p: Dictionary in arena.hostile.patches:
		var live: bool = arena.hostile.live(p)
		_draw_mark(p["pos"], ThreatsS.MOLTEN_R, DarkFX.MOLTEN, 1.0 if live else 0.55)
	var hurry := 0.5 + 0.5 * sin(_clock * 18.0)
	for c: Dictionary in arena.hostile.charges:
		var gone: float = c["t"] / ThreatsS.VOLATILE_FUSE
		_draw_mark(c["pos"], ThreatsS.VOLATILE_R, DarkFX.VOLATILE, 0.7 + 0.3 * hurry, gone)
	for h in arena.hazards:
		if "extent" in h:
			# Its own line or reticle is above the dark.
			continue
		var warm: bool = h.warn_left > 0.0
		_draw_mark(h.position, BalanceS.HAZARD_RADIUS, DarkFX.HAZARD, hurry if warm else 1.0)


func _draw_mark(at: Vector2, r: float, col: Color, a: float, closing := 0.0) -> void:
	## As dark as at its far side, so a mark half in the light has it too.
	var far: float = at.distance_to(arena.hero.position) + r
	a *= shade * DarkFX.falloff(far)
	if a > 0.0:
		DarkFX.mark(self, at - position, r, col, a, closing)
