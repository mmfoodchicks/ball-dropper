extends Node2D
## A projectile. The arena steps it (so pausing and turbo stay
## deterministic) and resolves its hits. A player shot flies one of three
## ways (the shot pipeline's flight stage, docs/PLAYTEST2_PLAN.md):
##  - "straight": along vel, fading after `range_left` px; it may curve
##    toward enemies (homing), come back (boomerang), bounce (bounces_left)
##    or pass through cover (phasing);
##  - "lob": an arc over cover to a point, bursting there (the arena does
##    the burst when `landed` turns true); Seeker Eye pulls the point onto
##    enemies, and a boomerang shell flies back to land at the hero's feet;
##  - "lob_orbit": a shell that circles the hero, out of reach, then drops
##    at its side (Lob with Orbit);
##  - "orbit": circles the hero for a while, hitting what it passes.
## gen 0 is a fired shot, gen 1 a Splinter shard: shards never split.
## An enemy shot flies straight to the arena's edge; it may wait where it
## appears first (wait_t), and go out sooner (short).

const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")

var vel := Vector2.ZERO
var dmg := 10.0
var radius := 4.0
var pierce_left := 0
var hostile := false
var alive := true
var charged := false
## Wayfinder's twist: this shot always crits.
var sure_crit := false
var gen := 0
## Doubling Gate: passed through it once (a copy is marked too).
var doubled := false
## A companion's shot (shots.gd spawn_pal): no live bonus at the hit.
var pal := false
## Fired while aiming with the right stick: it finds a Mimic in disguise.
var by_hand := false
var mode := "straight"
var range_left := BalanceS.SHOT_RANGE
var travelled := 0.0
var bounces_left := 0
var homing := 0
var phasing := false
var boomerang := false
## The hero's live damage bonus when it fired (Momentum Coil, Anchor);
## shards and shell splash carry it on.
var live := 0.0
## The on-hit payloads it carries, copied from the run when it is fired
## (burn, chill, blast, chain and split copies).
var pay_burn := 0
var pay_chill := 0
var pay_blast := 0
var pay_chain := 0
var pay_split := 0
var returning := false
## Batch 2 (D4a-i): Gold Round's gold ball; Hang Fire (-1 not yet, above
## 0 hanging, 0 done); Swell Shot and the size it started at; Eggshell;
## Near Miss, still able to burst.
var gold := false
var hang := false
var hang_t := -1.0
var swell := false
var base_radius := 0.0
var eggshell := false
var can_near := false
## An enemy shot: who fired it (Return to Sender aims back at them), and
## what the run log calls it when not "<shooter> shot".
var shooter = null
var cause := ""
## An enemy shot that waits before it flies (the boss's Nightfall ring):
## while this lasts it hangs still. It is asleep, faint and harmless, until
## `wakes_at` s of it are left, and fills up over the WAKE s before that.
var wait_t := 0.0
var wakes_at := 0.0
const WAKE := 0.35
## An enemy shot that goes out at the end of its range_left.
var short := false
## Lob: from, to, time flown; `landed` once it arrives.
var lob_from := Vector2.ZERO
var lob_to := Vector2.ZERO
var lob_t := 0.0
var landed := false
## Orbit: angle, ring radius, time left.
var orbit_angle := 0.0
var orbit_r := BalanceS.ORBIT_RADIUS
var orbit_left := BalanceS.ORBIT_TIME
## The colour of the shot's payload (burn amber, frost blue, ...).
var tint := Color(1.0, 0.93, 0.55)
## The hero, for orbit and boomerang shots; the arena, for homing.
var hero = null
var arena = null

## Start of the segment travelled this step; collision is swept along
## prev_position -> position so fast bullets can't tunnel through small
## enemies in one fixed tick.
var prev_position := Vector2.ZERO

## Enemy id -> age after which it can be hit again (INF: never).
var _hit_ids := {}
var _age := 0.0
## Homing: the enemy it steers for, looked up again every HOMING_RECHECK.
var _seek = null
var _seek_t := 0.0
var _tex: Texture2D = null
## The flight it was last drawn for: the picture points along it.
var _drawn_vel := Vector2.ZERO


func _ready() -> void:
	var path := (
		"res://assets/sprites/bullet_enemy.png"
		if hostile
		else "res://assets/sprites/bullet_player.png"
	)
	if ResourceLoader.exists(path):
		_tex = load(path)


func twin() -> Node2D:
	## Doubling Gate: a copy of this shot as it is now (flight, payloads,
	## live bonus, the enemies it has hit), not yet in the tree.
	var c: Node2D = get_script().new()
	for p: Dictionary in get_property_list():
		if not p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var v = get(p["name"])
		if v is Array or v is Dictionary:
			v = v.duplicate()
		c.set(p["name"], v)
	c.position = position
	c.z_index = z_index
	return c


func asleep() -> bool:
	return wait_t > wakes_at


func step(dt: float) -> void:
	prev_position = position
	_age += dt
	if wait_t > 0.0:
		wait_t -= dt
		queue_redraw()
		return
	if vel != _drawn_vel:
		queue_redraw()
	if (
		not hostile
		and (swell or hang or boomerang or homing > 0 or mode == "orbit" or bounces_left > 0)
	):
		queue_redraw()
	match mode:
		"orbit":
			_step_orbit(dt)
			return
		"lob_orbit":
			_step_orbit(dt)
			if orbit_left <= 0.0 and hero != null:
				# Drops at the hero's side.
				alive = true
				landed = true
			return
		"lob":
			_step_lob(dt)
			return
	if hang_t > 0.0:
		_step_hang(dt)
		return
	if homing > 0 and arena != null and not returning:
		_steer(dt)
	if returning and hero != null:
		vel = (hero.position - position).normalized() * vel.length()
	var travel := vel * dt
	position += travel
	range_left -= travel.length()
	travelled += travel.length()
	if swell and base_radius > 0.0:
		radius = base_radius * (1.0 + minf(1.0, travelled / TuneS.SWELL_DIST))
	if hang and hang_t < 0.0 and not returning and travelled >= TuneS.HANG_AT:
		hang_t = TuneS.HANG_TIME
	if hostile:
		var out := not BalanceS.ARENA_RECT.grow(40.0).has_point(position)
		if out or (short and range_left <= 0.0):
			alive = false
		return
	if returning and hero != null and position.distance_to(hero.position) < 14.0:
		alive = false
		return
	if range_left <= 0.0:
		if boomerang and not returning:
			turn_back()
		else:
			alive = false
			return
	var r := BalanceS.ARENA_RECT
	if not r.has_point(position):
		if bounces_left > 0:
			bounces_left -= 1
			if position.x < r.position.x or position.x > r.end.x:
				vel.x = -vel.x
			if position.y < r.position.y or position.y > r.end.y:
				vel.y = -vel.y
			position.x = clampf(position.x, r.position.x, r.end.x)
			position.y = clampf(position.y, r.position.y, r.end.y)
		elif not r.grow(40.0).has_point(position):
			alive = false


func _step_hang(dt: float) -> void:
	## Hang Fire: held where it stopped (still hitting what walks into it),
	## then gone, or home if it is a boomerang.
	hang_t -= dt
	if hang_t > 0.0:
		return
	hang_t = 0.0
	if boomerang and not returning:
		turn_back()
	else:
		alive = false


func flown() -> float:
	## How far the shot has come (Long Shot): a shell's straight line, an
	## orbit's arc, a straight shot's path.
	if mode == "lob":
		return lob_from.distance_to(position)
	return travelled


func _step_orbit(dt: float) -> void:
	orbit_left -= dt
	if orbit_left <= 0.0 or hero == null:
		alive = false
		return
	orbit_angle += BalanceS.ORBIT_SPEED * dt
	travelled += BalanceS.ORBIT_SPEED * orbit_r * dt
	position = hero.position + Vector2.from_angle(orbit_angle) * orbit_r


func _step_lob(dt: float) -> void:
	if homing > 0 and arena != null and not returning:
		var target = arena.dark.nearest(lob_to)
		if target != null and target.position.distance_to(lob_to) < BalanceS.LOB_SEEK:
			lob_to = lob_to.lerp(target.position, minf(1.0, homing * 4.0 * dt))
	lob_t += dt
	var u := minf(1.0, lob_t / BalanceS.LOB_TIME)
	position = lob_from.lerp(lob_to, u)
	if u >= 1.0:
		landed = true
	queue_redraw()


func _steer(dt: float) -> void:
	_seek_t -= dt
	if _seek_t <= 0.0 or _seek == null or not _seek.alive:
		_seek_t = BalanceS.HOMING_RECHECK
		_seek = arena.dark.nearest(position)
	var target = _seek
	if target == null or not target.alive:
		return
	var to: Vector2 = target.position - position
	if to.length() > BalanceS.HOMING_REACH:
		return
	var turn := BalanceS.HOMING_TURN * homing * dt
	var ang := clampf(vel.angle_to(to), -turn, turn)
	vel = vel.rotated(ang)


func turn_back() -> void:
	## A boomerang heads home and may hit everything again on the way. The
	## way back gets the way out's length again, and a margin, since the
	## hero may have moved.
	returning = true
	range_left = travelled + 160.0
	_hit_ids.clear()


func relaunch_home() -> void:
	## A boomerang shell, landed once, flies back to land at the hero's feet.
	returning = true
	landed = false
	lob_from = position
	lob_to = hero.position
	lob_t = 0.0


func reflect(blocked_x: bool) -> void:
	## Bounced off cover: flip the side that ran into it.
	bounces_left -= 1
	if blocked_x:
		vel.x = -vel.x
	else:
		vel.y = -vel.y
	position = prev_position


func already_hit(id: int) -> bool:
	return _hit_ids.has(id) and float(_hit_ids[id]) > _age


func mark_hit(id: int) -> void:
	_hit_ids[id] = _age + BalanceS.ORBIT_REHIT if mode == "orbit" else INF


func _draw() -> void:
	_drawn_vel = vel
	var lift := 0.0
	if mode == "lob":
		var u := minf(1.0, lob_t / BalanceS.LOB_TIME)
		lift = sin(u * PI) * 46.0
		draw_circle(Vector2.ZERO, radius * 1.1, Color(0, 0, 0, 0.28))
	elif mode == "lob_orbit":
		lift = 30.0
		draw_circle(Vector2.ZERO, radius * 1.1, Color(0, 0, 0, 0.28))
	var at := Vector2(0, -lift)
	if charged:
		draw_circle(at, radius + 4, Color(1, 0.3, 0.06, 0.6))
	if hostile:
		if asleep():
			_draw_waiting(at)
			return
		if _tex != null:
			_draw_tex(at)
			return
		draw_circle(at, radius + 3.0, Color(1.0, 0.35, 0.45, 0.25))
		draw_circle(at, radius, Color(1.0, 0.45, 0.55))
		draw_circle(at, radius * 0.45, Color(1.0, 0.85, 0.9))
		return
	var glow := Color(tint.r, tint.g, tint.b, 0.22 if not phasing else 0.12)
	draw_circle(at, radius + 3.0, glow)
	if hang_t > 0:
		var tick := Vector2.from_angle(TAU * hang_t / TuneS.HANG_TIME) * (radius + 5)
		draw_rect(Rect2(at + tick - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
	elif mode == "orbit" or mode == "lob_orbit":
		var tangent := Vector2.from_angle(orbit_angle).orthogonal()
		draw_line(at, at - tangent * radius * 3, Color(tint, 0.55), 2)
	elif (
		vel.length_squared() > 0
		and (
			gen > 0
			or boomerang
			or homing > 0
			or phasing
			or pierce_left > 0
			or bounces_left > 0
			or doubled
			or eggshell
			or pay_blast > 0
			or pay_chain > 0
			or pay_burn > 0
			or pay_chill > 0
		)
	):
		var dir := vel.normalized()
		var tail := at - dir * radius
		var ink := Color(tint, 0.33 if phasing else 0.72)
		if boomerang or homing > 0:
			var wing := dir.orthogonal() * radius
			draw_line(at, tail - dir * radius + wing, ink, 2)
			draw_line(at, tail - dir * radius - wing, ink, 2)
		elif gen > 0 or pierce_left > 0:
			draw_line(at + dir * radius, tail - dir * radius * 2, ink, 2)
		else:
			draw_rect(Rect2((tail - dir * 3).round() - Vector2.ONE, Vector2(2, 2)), ink)
			draw_rect(Rect2((tail - dir * 6).round(), Vector2.ONE), ink)
	if gold:
		draw_line(at - Vector2(radius + 3, 0), at + Vector2(radius + 3, 0), Color("fff2ad"), 1)
		draw_circle(at, radius + 2.0, Color(1.0, 0.95, 0.6))
		draw_circle(at, radius, TuneS.GOLD_TINT)
		draw_circle(at + Vector2(-1, -1) * radius * 0.35, radius * 0.3, Color(1, 1, 1, 0.9))
		return
	if hang_t > 0.0:
		draw_arc(at, radius + 5.0, 0, TAU, 16, Color(tint.r, tint.g, tint.b, 0.5), 1.5)
	if _tex != null and tint == Color(1.0, 0.93, 0.55) and not phasing:
		_draw_tex(at)
		return
	draw_circle(at, radius, Color(tint.r, tint.g, tint.b, 0.55 if phasing else 1.0))
	draw_circle(at, radius * 0.45, Color(1, 1, 1, 0.6 if phasing else 1.0))


func _draw_waiting(at: Vector2) -> void:
	## Not harmful yet: faint and hollow, with a tick where it will fly. It
	## fills up over its last moments.
	var near := clampf(1.0 - (wait_t - wakes_at) / WAKE, 0.0, 1.0)
	var ink := Color(1.0, 0.45, 0.55, 0.3 + 0.3 * near)
	draw_circle(at, radius * near, Color(ink, 0.5 * near))
	draw_arc(at, radius, 0, TAU, 14, ink, 1.5)
	var dir := vel.normalized()
	draw_line(at + dir * (radius + 3.0), at + dir * (radius + 8.0), ink, 1.5)


func heading() -> float:
	## Where its nose points: along its flight, or round the hero.
	return orbit_angle + PI * 0.5 if mode in ["orbit", "lob_orbit"] else vel.angle()


func _draw_tex(at: Vector2) -> void:
	## The sheet's shot points right.
	var side := _tex.get_width() / 4.0 * (radius / 4.0)
	draw_set_transform(at, heading(), Vector2.ONE)
	draw_texture_rect(_tex, Rect2(-side * 0.5, -side * 0.5, side, side), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
