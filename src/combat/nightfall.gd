extends RefCounted
## The boss's fourth phase, Nightfall (docs/THREATS_PLAN.md section 5), from
## ring 6 on. Every few seconds a ring of shots appears around the hero with
## an opening in it, hangs there a moment, then closes on the spot where the
## hero stood and goes out there. It must be fair for the slowest hero, so:
##  - the opening lies at the end of a straight walk with no wall, crate or
##    boss in the way for the ring's whole radius. No such way: no ring;
##  - no ring comes during a charge, and the boss starts none while one is
##    out (boss.gd);
##  - the shots fill in before they can hurt. From then on the ring is shut
##    but for its opening, so nobody outruns it while it hangs;
##  - a shot whose place is past the arena's edge waits at the edge, harmless,
##    until the ring reaches it; one whose place is in a crate doesn't come,
##    and one behind a crate breaks on it like any shot.
## The rules only: src/fx/nightfall_fx.gd draws the ring.

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")
const BulletS := preload("res://src/combat/bullet.gd")

## Base damage of one of the ring's shots.
const DMG := 10.0
const SHOT_R := 5.0
## Seconds into the phase before its first ring.
const FIRST := 1.2
## The ways tried for the opening, all round.
const WAYS := 24
## The way out keeps this far from the boss, body to body: it drifts about
## while the ring is out.
const BOSS_ROOM := 40.0
## How far off the straight way a thumb may stray (radians): ways that are
## open that much to either side come first.
const STRAY := 0.14
## An edge shot nearer than this would sit on the hero.
const NEAREST := 20.0

var arena = null
var boss = null
var rng := RandomNumberGenerator.new()
## The ring that is out: where it closes, which way its opening faces
## (radians) and how long it has been there (below 0: none is out).
var centre := Vector2.ZERO
var way := 0.0
var age := -1.0
## Rings so far, and those that found no way out to leave open.
var rings := 0
var skipped := 0
var _next := FIRST


func setup(boss_ref) -> void:
	boss = boss_ref
	arena = boss.arena
	if arena.fixed_seed != 0:
		rng.seed = hash("nightfall %d" % arena.fixed_seed)
	else:
		rng.randomize()


func step(dt: float, hero, busy: bool) -> void:
	## `busy`: the boss is winding up a charge, or charging.
	_next -= dt
	if out():
		age += dt
		if radius_now() <= 0.0:
			age = -1.0
	elif _next <= 0.0 and not busy:
		_next = ThreatsS.NIGHTFALL_EVERY * boss._rate()
		_close_in(hero)


func out() -> bool:
	return age >= 0.0


func radius_now() -> float:
	## How far the ring still is from its centre.
	var closed := (age - ThreatsS.NIGHTFALL_WAIT) * ThreatsS.NIGHTFALL_PACE
	return minf(ThreatsS.NIGHTFALL_R, ThreatsS.NIGHTFALL_R - closed)


static func half_opening() -> float:
	## From the middle of the opening to the first shot beside it (radians).
	return TAU / ThreatsS.NIGHTFALL_SHOTS * (ThreatsS.NIGHTFALL_GAP + 1) * 0.5


# ---------------------------------------------------------------- the opening


func pick_way(from: Vector2, body: float) -> float:
	## Which way the opening faces: any of the roomiest ways out, at random.
	## INF when none is open.
	var turn := rng.randf() * TAU
	var best: Array = []
	var most := 1
	for i in WAYS:
		var ang := turn + TAU * i / WAYS
		var room := _room(from, ang, body)
		if room > most:
			most = room
			best.clear()
		if room == most:
			best.append(ang)
	return INF if best.is_empty() else best[rng.randi_range(0, best.size() - 1)]


func _room(from: Vector2, ang: float, body: float) -> int:
	## 0 when the way out is shut, 1 when a body can walk it, and one more
	## each for room on both sides and for no fire on the way.
	if not _open(from, ang, body):
		return 0
	# When two exits are equally clear, prefer one with room to keep
	# moving. A crate just past the ring can bend the approach into shots.
	var room := 1
	if _open(from, ang - STRAY, body) and _open(from, ang + STRAY, body):
		room += 1
	if not _burns(from, ang):
		room += 1
	if room == 1:
		return 1
	var past := from + Vector2.from_angle(ang) * (ThreatsS.NIGHTFALL_R + 60.0)
	var clear := BalanceS.ARENA_RECT.grow(-body).has_point(past)
	return 2 * room + int(clear and not arena.terrain.blocked(from, past, body))


func _open(from: Vector2, ang: float, body: float) -> bool:
	## Can a body walk this way, in a straight line, for the ring's radius?
	var to := from + Vector2.from_angle(ang) * ThreatsS.NIGHTFALL_R
	if not BalanceS.ARENA_RECT.grow(0.01 - body).has_point(to):
		return false
	if arena.terrain.blocked(from, to, body):
		return false
	# With the boss already closer than that, the way must not lead nearer.
	var near := Geometry2D.get_closest_point_to_segment(boss.position, from, to)
	var room := minf(boss.radius + body + BOSS_ROOM, boss.position.distance_to(from) - 0.5)
	return near.distance_to(boss.position) >= room


func _burns(from: Vector2, ang: float) -> bool:
	## Does this way lead through a fire (or one about to start) that the
	## hero isn't standing in already?
	var to := from + Vector2.from_angle(ang) * ThreatsS.NIGHTFALL_R
	for h in arena.hazards:
		if h.done or h.position.distance_to(from) < BalanceS.HAZARD_RADIUS:
			continue
		var near := Geometry2D.get_closest_point_to_segment(h.position, from, to)
		if near.distance_to(h.position) < BalanceS.HAZARD_RADIUS:
			return true
	return false


# ---------------------------------------------------------------- the ring


func _close_in(hero) -> void:
	var ang := pick_way(hero.position, hero.radius())
	if ang == INF:
		skipped += 1
		return
	rings += 1
	centre = hero.position
	way = ang
	age = 0.0
	var step_ang := TAU / ThreatsS.NIGHTFALL_SHOTS
	for i in ThreatsS.NIGHTFALL_SHOTS - ThreatsS.NIGHTFALL_GAP:
		_hang(Vector2.from_angle(way + half_opening() + step_ang * i))
	Sfx.play("wave_sting", 0.0, -6.0)


func _hang(dir: Vector2) -> void:
	## One shot, hung in its place until the ring closes past it.
	var far := _to_edge(dir)
	var spot := centre + dir * far
	if far < NEAREST or arena.terrain.blocked(spot, spot, SHOT_R):
		return
	var b := BulletS.new()
	b.hostile = true
	b.shooter = boss
	b.cause = "nightfall"
	b.position = spot
	b.prev_position = spot
	b.radius = SHOT_R
	b.dmg = boss._harder(DMG) * arena.enemy_dmg_mult()
	b.vel = -dir * ThreatsS.NIGHTFALL_PACE
	b.wait_t = (ThreatsS.NIGHTFALL_WAIT + (ThreatsS.NIGHTFALL_R - far) / ThreatsS.NIGHTFALL_PACE)
	if far >= ThreatsS.NIGHTFALL_R:
		b.wakes_at = ThreatsS.NIGHTFALL_WAIT - ThreatsS.NIGHTFALL_FILL
	b.short = true
	b.range_left = far
	b.z_index = 4
	arena.add_child(b)
	arena.enemy_bullets.append(b)


func _to_edge(dir: Vector2) -> float:
	## How far out a shot hangs: the ring's radius, or the arena's edge where
	## that is nearer.
	var room := BalanceS.ARENA_RECT.grow(-SHOT_R)
	var far := ThreatsS.NIGHTFALL_R
	for axis in 2:
		var side: float = room.end[axis] if dir[axis] > 0.0 else room.position[axis]
		if absf(dir[axis]) > 0.0001:
			far = minf(far, (side - centre[axis]) / dir[axis])
	return far
