extends RefCounted
## The three F4 enemies with a mind of their own (docs/THREATS_PLAN.md
## section 3): the Magnet, the Mimic and the Ball Thief. enemy.gd steps the
## body (statuses, slows, walls) and hands the moves to one of these.

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")


static func make(behavior: String, e, arena):
	var b = null
	match behavior:
		"magnet":
			b = Magnet.new()
		"mimic":
			b = Mimic.new()
		"thief":
			b = Thief.new()
	if b != null:
		b.e = e
		b.arena = arena
		b.begin()
	return b


class Brain:
	extends RefCounted
	var e = null
	var arena = null
	var clock := 0.0

	func begin() -> void:
		pass

	func step(_dt: float, _hero, _sf: float) -> void:
		pass

	func touches() -> bool:
		## Does its body hurt on contact now?
		return true

	func taken_mult() -> float:
		return 1.0

	func wind_up() -> float:
		## For the warning pose: under 1 just before it acts, 0 as it does.
		return 1.0

	func waiting() -> bool:
		## Lying still, no part of the fight: nothing waits for it.
		return false

	func pose() -> Vector2i:
		## A frame of its sheet it holds to now (x below 0: the usual ones).
		return Vector2i(-1, 0)

	func struck() -> void:
		## A hit is landing on it.
		pass

	func fell() -> void:
		pass

	func draw_disguise() -> bool:
		## True when it drew something else in the body's place.
		return false

	func draw_under(_a: float) -> void:
		pass

	func draw_over(_a: float) -> void:
		pass

	func go(goal: Vector2, pace: float, dt: float) -> void:
		## Walk toward `goal`, around cover.
		var dir: Vector2 = arena.terrain.heading(e.position, goal, e.radius)
		e.position += dir * pace * dt


class Magnet:
	extends Brain
	## Keeps MAGNET_HOLD px off. Its field bends straight shots that cross it
	## toward the Magnet (shots.gd asks `bend`), and it takes more damage
	## while the field is on.
	var _side := 1.0

	func begin() -> void:
		_side = e.orbit_dir

	func cycle() -> float:
		return fmod(clock, ThreatsS.MAGNET_ON + ThreatsS.MAGNET_OFF)

	func on() -> bool:
		## Off first, so it can be read (and shot) as it arrives.
		return (
			cycle() >= ThreatsS.MAGNET_OFF
			and e.alive
			and e.spawn_t <= 0.0
			and not e.status.frozen()
			and not e.status.corked()
		)

	func warning() -> float:
		## 0 to 1 over the beat before the field comes on.
		var left := ThreatsS.MAGNET_OFF - cycle()
		return clampf(1.0 - left / ThreatsS.MAGNET_WARN, 0.0, 1.0) if left > 0.0 else 0.0

	func wind_up() -> float:
		return 1.0 - warning()

	func pose() -> Vector2i:
		return Vector2i(3 + ThreatFX.frame(clock, 5), 2) if on() else Vector2i(-1, 0)

	func step(dt: float, hero, sf: float) -> void:
		var was := cycle() >= ThreatsS.MAGNET_OFF
		clock += dt
		if not was and cycle() >= ThreatsS.MAGNET_OFF:
			Sfx.play("freeze", 0.0, -8.0)
		var to: Vector2 = hero.position - e.position
		var d := to.length()
		var behind: bool = arena.terrain.blocked(e.position, hero.position, e.radius)
		if d > ThreatsS.MAGNET_HOLD + 25.0 or behind:
			go(hero.position, maxf(e.speed, 135.0) * sf if d > 390.0 else e.speed * sf, dt)
			return
		var dir := to / maxf(d, 0.01)
		var drift := dir.orthogonal() * _side * 0.5
		if d < ThreatsS.MAGNET_HOLD - 25.0:
			drift -= dir
		e.position += (drift * e.speed * sf + e._separation()) * dt

	func taken_mult() -> float:
		return ThreatsS.MAGNET_TAKEN if on() else 1.0

	func bend(b, dt: float) -> void:
		## A straight shot inside the field turns toward the Magnet. One that
		## already hit it flies on (else a piercing shot would circle it).
		var to: Vector2 = e.position - b.position
		if to.length_squared() > ThreatsS.MAGNET_R * ThreatsS.MAGNET_R:
			return
		if b.already_hit(e.get_instance_id()):
			return
		var turn := ThreatsS.MAGNET_TURN * dt
		b.vel = b.vel.rotated(clampf(b.vel.angle_to(to), -turn, turn))

	func draw_under(a: float) -> void:
		if on():
			ThreatFX.field(e, ThreatsS.MAGNET_R, clock, a)
		elif warning() > 0.0:
			var r: float = ThreatsS.MAGNET_R * warning()
			e.draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(0.6, 0.8, 1.0, 0.5 * a), 1.5)


class Mimic:
	extends Brain
	## A false ball. In disguise nothing aims at it and shots pass through,
	## but for those aimed by hand (arena._live_targets); a hero who stands
	## still near it spots it, and then auto-aim finds it too. A hit on the
	## disguise catches it. Coming close opens its mouth.
	enum { HIDDEN, OPEN, LEAP, REST, HUNT, STUNNED }
	var state := HIDDEN
	var t := 0.0
	var spotted := false
	var caught := false
	var _dir := Vector2.RIGHT
	var _alone := 0.0
	var _look := 0.0

	func begin() -> void:
		e.disguised = true
		t = arena.director.rng.randf_range(0.0, 2.0)

	func _to(next: int, left: float) -> void:
		state = next
		t = left
		e.disguised = false

	func step(dt: float, hero, sf: float) -> void:
		clock += dt
		if state == HIDDEN:
			_wait(dt, hero)
			return
		t -= dt
		var to: Vector2 = hero.position - e.position
		match state:
			OPEN:
				# It turns with the hero, then its line locks: step aside.
				if t > ThreatsS.MIMIC_LOCK and to.length() > 0.01:
					_dir = to.normalized()
				if t <= 0.0:
					_to(LEAP, ThreatsS.MIMIC_LEAP_TIME)
					e._strike_t = 0.4
			LEAP:
				var pace := ThreatsS.MIMIC_LEAP / ThreatsS.MIMIC_LEAP_TIME
				e.position += _dir * pace * sf * dt
				if t <= 0.0:
					_to(REST, ThreatsS.MIMIC_REST)
			HUNT:
				# Short hops, then the mouth again once in reach.
				if fmod(clock, 0.7) < 0.45:
					go(hero.position, e.speed * 1.55 * sf, dt)
				if to.length() < ThreatsS.MIMIC_LEAP * 0.8:
					_bite()
			_:
				if t <= 0.0:
					_to(HUNT, 0.0)

	func _wait(dt: float, hero) -> void:
		t += dt
		var far: float = e.position.distance_to(hero.position)
		if far < ThreatsS.MIMIC_REACH:
			arena.run.mimic_bites += 1
			_bite()
			return
		if not spotted:
			var looks: bool = far < ThreatsS.MIMIC_LOOK and not hero.moving
			if looks and arena.terrain.blocked(hero.position, e.position, 2.0):
				looks = false
			_look = _look + dt if looks else 0.0
			if _look >= ThreatsS.MIMIC_LOOK_TIME:
				spotted = true
				e.disguised = false
				arena.fx.floater(e.position + Vector2(0, -18), "?!", Color("ffda61"), 18)
		_alone = _alone + dt if arena.director.only(e) else 0.0
		if _alone >= ThreatsS.MIMIC_GIVE_UP:
			# The last one left: the wave must not hang on a disguise.
			e.alive = false
			arena.fx.burst(e.position, e.body_color, 10, 120.0)
			arena.fx.floater(e.position + Vector2(0, -16), "A MIMIC!", Color("ffda61"), 14)

	func _bite() -> void:
		_to(OPEN, ThreatsS.MIMIC_OPEN)
		Sfx.play("mimic_open")

	func struck() -> void:
		if state != HIDDEN:
			return
		# Caught by a shot: it lies there, stunned, and pays more.
		caught = true
		_to(STUNNED, ThreatsS.MIMIC_STUN)
		e.ball_drop = roundi(e.ball_drop * ThreatsS.MIMIC_CAUGHT_PAY)
		arena.fx.floater(e.position + Vector2(0, -20), "CAUGHT!", Color("ffda61"), 18)
		Sfx.play("upgrade", 0.05)

	func taken_mult() -> float:
		return ThreatsS.MIMIC_STUN_TAKEN if state == STUNNED else 1.0

	func wind_up() -> float:
		return maxf(0.0, t / ThreatsS.MIMIC_OPEN) if state == OPEN else 1.0

	func touches() -> bool:
		return state == LEAP or state == HUNT

	func waiting() -> bool:
		return state == HIDDEN

	func pose() -> Vector2i:
		return (
			Vector2i(4 + ThreatFX.frame(clock, 4, 6.0), 3) if state == STUNNED else Vector2i(-1, 0)
		)

	func eyes() -> int:
		## Now and then, twice in a row; they stay open once it is spotted.
		## Below 0 none, 0 half open, 1 open, 2 staring at the hero.
		if spotted:
			return 2
		var at := fmod(t, 2.6)
		if at > 0.3:
			at -= 0.3
		if at >= 0.16:
			return -1
		return 1 if at > 0.04 and at < 0.12 else 0

	func draw_disguise() -> bool:
		if state != HIDDEN:
			return false
		var wiggle := 1.0 if fmod(t, 1.9) < 0.22 else 0.0
		var flight: float = e.spawn_t / arena.pickups.LAND_TIME
		ThreatFX.false_ball(e, t, eyes(), wiggle, clampf(1.0 - flight, 0.0, 1.0))
		return true

	func draw_over(a: float) -> void:
		if state == OPEN:
			# The jump's reach, as long as it lasts.
			var beat := 0.5 + 0.5 * sin(t * 40.0)
			e.draw_line(
				Vector2.ZERO, _dir * ThreatsS.MIMIC_LEAP, Color(1, 0.4, 0.2, 0.35 + 0.3 * beat), 3
			)
		elif state == STUNNED:
			for i in 3:
				var at := Vector2.from_angle(clock * 5.0 + TAU * i / 3.0) * Vector2(12, 5)
				e.draw_circle(at + Vector2(0, -e.radius - 6), 2.0, Color(1, 0.95, 0.5, a))


class Thief:
	extends Brain
	## Steals the nearest piles; with none on the ground, a touch takes some
	## of the balls earned since the last Sieve. It leaves when its time is up
	## or it is the last one, and drops everything if it falls.
	var sack := 0
	var stay := ThreatsS.THIEF_STAY
	var hands := ThreatsS.THIEF_TOUCHES
	var pause := 0.0
	var shy := 0.0
	var way := Vector2.INF
	var gone := false
	## The part of the sack that came out of the hero's pockets.
	var pocketed := 0
	## How near its way out it has been, and for how long it got no nearer.
	var _near := INF
	var _stuck := 0.0
	## Waving goodbye at its way out: the last chance.
	var bow := 0.0
	var _side := 1.0
	## An elite's pay in its wave: the sack's sizes follow it.
	var _pay := 1

	func begin() -> void:
		_side = e.orbit_dir
		_pay = maxi(1, e.ball_drop)
		# Waves don't make it faster: it has to stay catchable.
		e.speed = float(e.def["speed"])

	func waves() -> bool:
		## Does its sheet have the goodbye (a sixth row)?
		return e._tex != null and e._tex.get_height() >= 240

	func pose() -> Vector2i:
		if bow <= 0.0 or not waves():
			return Vector2i(-1, 0)
		return Vector2i(mini(7, int(bow / ThreatsS.THIEF_BOW * 8.0)), 5)

	func size() -> int:
		## The sack's size, 0 to 4, against an elite's pay.
		if sack <= 0:
			return 0
		var k := sack / float(_pay)
		return 1 if k < 1.0 else (2 if k < 2.5 else (3 if k < 5.0 else 4))

	func touches() -> bool:
		return false

	func step(dt: float, hero, sf: float) -> void:
		clock += dt
		stay -= dt
		shy = maxf(0.0, shy - dt)
		if way == Vector2.INF and (stay <= 0.0 or arena.director.only(e)):
			_leave(hero)
		if pause > 0.0:
			pause -= dt
			return
		var pace: float = minf(e.speed * sf, ThreatsS.THIEF_TOP)
		if way != Vector2.INF:
			var left: float = e.position.distance_to(way)
			if left > 12.0:
				go(way, pace, dt)
				_stuck = 0.0 if left < _near - 2.0 else _stuck + dt
				_near = minf(_near, left)
				if _stuck > ThreatsS.THIEF_STUCK:
					# Held up at a crate's edge: it leaves from right there,
					# or the wave would wait for it for ever.
					way = e.position
				return
			if bow <= 0.0:
				Sfx.play("thief_laugh", 0.05)
			bow += dt
			if bow >= ThreatsS.THIEF_BOW:
				_away()
			return
		var pile = _nearest()
		if pile != null:
			go(pile["pos"], pace, dt)
			if e.position.distance_to(pile["pos"]) < ThreatsS.THIEF_GRAB:
				arena.pickups.take(pile)
				_stuff(int(pile["value"]))
		elif hands > 0 and shy <= 0.0 and arena.run.sieve_throw() > 0:
			go(hero.position, pace, dt)
			if e.position.distance_to(hero.position) < e.radius + hero.radius():
				_pick_pocket(hero)
		else:
			_lurk(hero, pace, dt)

	func _nearest():
		var best = null
		var best_d := INF
		for d: Dictionary in arena.pickups.drops:
			if d.get("carried", false) or not arena.pickups.landed(d):
				continue
			var far: float = e.position.distance_squared_to(d["pos"])
			if far < best_d:
				best_d = far
				best = d
		return best

	func _stuff(n: int) -> void:
		sack += n
		pause = ThreatsS.THIEF_PAUSE
		e._strike_t = 0.4
		arena.fx.burst(e.position, Color("ffda61"), 5, 90.0)
		Sfx.play("thief_grab", 0.1)

	func _pick_pocket(hero) -> void:
		var run = arena.run
		var n := ThreatsS.touch_take(run.sieve_throw())
		hands -= 1
		shy = ThreatsS.THIEF_SHY
		run.balls -= n
		pocketed += n
		_stuff(n)
		arena.fx.floater(hero.position + Vector2(0, -34), "-%d BALLS" % n, Color("ff6b5e"), 18)

	func _lurk(hero, pace: float, dt: float) -> void:
		var to: Vector2 = hero.position - e.position
		var d := maxf(to.length(), 0.01)
		var goal: Vector2 = hero.position - (to / d).rotated(0.5 * _side) * ThreatsS.THIEF_LURK
		go(goal, pace * (1.0 if d < ThreatsS.THIEF_LURK - 30.0 else 0.6), dt)

	func _leave(hero) -> void:
		## It opens a way out, away from the hero, and runs for it.
		var from: Vector2 = e.position
		var base: float = (from - hero.position).angle() if from != hero.position else 0.0
		var best := from
		for off: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
			var p: Vector2 = from + Vector2.from_angle(base + off) * ThreatsS.THIEF_EXIT_D
			var inside := BalanceS.ARENA_RECT.grow(-60.0)
			p = arena.terrain.free_point(p.clamp(inside.position, inside.end), 20.0)
			if p.distance_to(from) > best.distance_to(from) + 1.0:
				best = p
			if best.distance_to(from) > ThreatsS.THIEF_EXIT_D * 0.85:
				break
		way = best
		arena.fx.floater(from + Vector2(0, -30), "IT'S LEAVING!", Color("d9b8ff"), 15)
		Sfx.play("thief_laugh")

	func _away() -> void:
		gone = true
		e.alive = false
		arena.run.thief_lost += sack
		arena.run.thieves_away += 1
		arena.fx.burst(e.position, Color(0.7, 0.5, 1.0), 14, 140.0)
		if sack > 0:
			var note := "THE THIEF TOOK %s" % BalanceS.fmt(sack)
			arena.fx.floater(arena.hero.position + Vector2(0, -52), note, Color("ff6b5e"), 17)

	func fell() -> void:
		## Everything back, an elite's pay, and a treasure ball next Sieve.
		## What it took from the pockets goes straight back there: picked up
		## off the floor it would pay the pickup items a second time.
		e.ball_drop += sack - pocketed
		arena.run.balls += pocketed
		if pocketed > 0:
			var note := "+%s BACK" % BalanceS.fmt(pocketed)
			arena.fx.floater(arena.hero.position + Vector2(0, -34), note, Color("ffda61"), 17)
		arena.run.thieves_caught += 1
		arena.run.treasure_due = true
		arena.fx.floater(e.position + Vector2(0, -34), "GOT IT ALL BACK!", Color("ffda61"), 18)

	func draw_under(a: float) -> void:
		if way != Vector2.INF:
			ThreatFX.way_out(e, way - e.position, clock)
		if a > 0.5:
			ThreatFX.sack(e, size(), clock)

	func draw_over(a: float) -> void:
		if bow > 0.0 and not waves():
			# A hand up, waving.
			var tip := Vector2(sin(clock * 16.0) * 6.0, -e.radius - 14.0)
			e.draw_line(Vector2(0, -e.radius * 0.6), tip, Color(0.36, 0.28, 0.5, a), 3.0)
			e.draw_circle(tip, 3.0, Color(0.95, 0.85, 0.7, a))
		if sack <= 0:
			return
		var font := ThemeDB.fallback_font
		var text := BalanceS.fmt(sack)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var at := Vector2(-w * 0.5, -e.radius - 22.0)
		e.draw_string(font, at + Vector2(1, 1), text, 0, -1, 13, Color(0, 0, 0, 0.7 * a))
		e.draw_string(font, at, text, 0, -1, 13, Color(1.0, 0.85, 0.38, a))
