extends "res://tests/playtest_dark.gd"
## The boss's fourth phase, Nightfall (docs/THREATS_PLAN.md section 5): when
## it comes, what its rings do, that the slowest hero can always walk out of
## one, and what the items, the boss's other attacks and the bot make of it.

const Kit := preload("res://src/combat/boss_kit.gd")
const Strike := preload("res://src/combat/strike.gd")
const NightS := preload("res://src/combat/nightfall.gd")
const BotRingsS := preload("res://src/combat/bot_rings.gd")
const NIGHT_ITEMS := ["trowel", "return_sender", "doubling_gate"]

var _stick := Stick.new()
var _heard: Array = []


func test_night() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.state = "fight"
	arena._is_boss_wave = true
	arena.clock_total = 0.0
	arena._spawn_queue.clear()
	arena.joy_move = _stick
	arena.joy_aim = null
	arena.threat_met.connect(func(id: String) -> void: _heard.append(id))
	# The rings' own dice, so the openings are the same every time.
	arena.fixed_seed = 7
	run.threat_ring = ThreatsS.RING_NIGHT
	var spot := open_spot()
	_test_slowest(spot)
	_test_ring_places()
	_test_way_out(spot)
	_test_no_way_out(spot)
	_test_exit_clearance()
	# The rest in an arena without crates.
	arena.terrain.boxes.clear()
	spot = Bank.ARENA_RECT.get_center()
	_test_bullet_patterns(spot)
	_test_strikes(spot)
	_test_kits(spot)
	_test_night_comes(spot)
	_test_night_attacks(spot)
	_test_ring(spot)
	_test_ring_shut(spot)
	_test_ring_hit(spot)
	_test_charges(spot)
	_test_ring_times(spot)
	_test_ring_items(spot)
	_test_night_dark(spot)
	_test_night_end(spot)
	_test_night_rows(spot)
	_test_ring_bot(spot)
	arena.fixed_seed = 0
	arena.joy_move = game.joy_move
	arena.joy_aim = game.joy_aim
	run.threat_ring = 1
	_finished = true


# ---------------------------------------------------------------- helpers


func _night(at: Vector2, left := 0.19, mega := false):
	## A fresh boss with `left` of its HP and nothing but its rings to throw,
	## and a plain hero at `at`.
	for b in arena.enemy_bullets:
		b.alive = false
	for h in arena.hazards:
		h.done = true
	if arena.boss != null:
		arena.boss.alive = false
	clear_field()
	reset_traits()
	for f: String in NIGHT_ITEMS:
		run.set(f, false)
	run.dmg = 0.0
	run.mega = mega
	_heard.clear()
	_stick.vec = Vector2.ZERO
	hero.position = at
	hero.iframes = 0.0
	hero.blocks = 0
	arena._spawn_boss()
	var boss = arena.boss
	boss.position = arena.terrain.free_point(at + Vector2(0, -180), boss.radius)
	boss.hp = boss.max_hp * left
	_hush(boss)
	return boss


func _hush(boss) -> void:
	for timer in ["_ring_t", "_aimed_t", "_charge_cd", "_summon_t", "_hazard_t"]:
		boss.set(timer, 999.0)


func _to_ring(boss, secs := 6.0) -> bool:
	## Steps until a ring is out.
	for i in int(secs / DT):
		if boss.night != null and boss.night.out():
			return true
		arena.step(DT)
	return false


func _ring_shots() -> Array:
	return arena.enemy_bullets.filter(func(b) -> bool: return b.alive and b.cause == "nightfall")


func _slowest() -> float:
	var least := INF
	for id: String in Bank.CHARACTERS:
		least = minf(least, float(Bank.CHARACTERS[id]["speed"]))
	return least


# ---------------------------------------------------------------- the phase


func _test_night_comes(spot: Vector2) -> void:
	## From ring 6, at a fifth of its HP, and never with --threats=1.
	for mega in [false, true]:
		for row: Array in [
			[ThreatsS.RING_NIGHT, ThreatsS.NIGHTFALL_AT + 0.01, 3],
			[ThreatsS.RING_NIGHT, ThreatsS.NIGHTFALL_AT, 4],
			[ThreatsS.RING_NIGHT + 3, 0.01, 4],
			[ThreatsS.RING_NIGHT - 1, 0.01, 3],
			[1, 0.01, 3]
		]:
			run.threat_ring = row[0]
			var boss = _night(spot, row[1], mega)
			arena.step(DT)
			var label := "threats %d at %d%%" % [row[0], roundi(row[1] * 100)]
			check(boss.phase == row[2], "%s: phase %d" % [label, row[2]])
			check((boss.night != null) == (row[2] == 4), "%s: rings only in the fourth" % label)
			check(_heard.count("nightfall") == (1 if row[2] == 4 else 0), "%s: told" % label)
	run.threat_ring = ThreatsS.RING_NIGHT
	_night(spot)
	arena.fx.clear()
	arena.step(DT)
	for i in 10:
		arena.step(DT)
	var said: Array = arena.fx.floaters.map(func(f: Dictionary) -> String: return f["text"])
	check(said.count("PHASE 4") == 1 and _heard.size() == 1, "it announces itself, once")


func _test_night_attacks(spot: Vector2) -> void:
	## The spiral stops; everything else of the third phase goes on.
	for ring: int in [ThreatsS.RING_NIGHT - 1, ThreatsS.RING_NIGHT]:
		run.threat_ring = ring
		var boss = _night(spot)
		boss.set("_spiral_t", 0.0)
		for i in 30:
			arena.step(DT)
		var spun: int = arena.enemy_bullets.size()
		if ring < ThreatsS.RING_NIGHT:
			check(spun >= 8, "the third phase's spiral turns (%d shots)" % spun)
		else:
			check(spun == 0, "and stops at Nightfall (%d shots)" % spun)
	var boss = _night(spot)
	arena.step(DT)
	for timer in ["_ring_t", "_aimed_t", "_charge_cd", "_summon_t", "_hazard_t"]:
		boss.set(timer, 0.0)
	arena.step(DT)
	check(arena.enemy_bullets.size() == 21, "a ring of 18 and a fan of 3 go on")
	check(arena.hazards.size() == 2, "hazards go on")
	check(arena.enemies.size() == 3, "summons go on")
	check(boss._move_state == "windup", "charges go on")


# ---------------------------------------------------------------- the ring


func _test_ring(spot: Vector2) -> void:
	var boss = _night(spot)
	check(_to_ring(boss), "a ring comes")
	var night = boss.night
	var shots := _ring_shots()
	var n := ThreatsS.NIGHTFALL_SHOTS - ThreatsS.NIGHTFALL_GAP
	check(night.centre == spot, "around the hero")
	check(shots.size() == n, "%d shots in the open" % n)
	var placed := shots.all(
		func(b) -> bool: return absf(b.position.distance_to(spot) - ThreatsS.NIGHTFALL_R) < 0.1
	)
	check(placed, "all on the ring")
	# One opening, in the middle of `way`; elsewhere they stand side by side.
	var turns: Array = shots.map(
		func(b) -> float: return fposmod((b.position - spot).angle() - night.way, TAU)
	)
	turns.sort()
	var side := TAU / ThreatsS.NIGHTFALL_SHOTS
	check(is_equal_approx(turns[0], side * (ThreatsS.NIGHTFALL_GAP + 1) * 0.5), "a side's gap")
	check(is_equal_approx(turns[-1], TAU - turns[0]), "and the other's")
	var even := true
	for i in n - 1:
		even = even and is_equal_approx(turns[i + 1] - turns[i], side)
	check(even, "no other opening")
	# It hangs and fills in, harmless: walk into a shot and stay there.
	var held = shots[n / 2]
	hero.position = held.position
	var still := true
	for i in int(ThreatsS.NIGHTFALL_FILL / DT) - 2:
		arena.step(DT)
		still = still and shots.all(func(b) -> bool: return b.alive and b.asleep())
	check(still and held.position == hero.position, "it hangs still while it fills in")
	check(run.hp == run.max_hp, "and hurts nobody")
	for i in 4:
		arena.step(DT)
	check(run.hp < run.max_hp and not held.alive, "then it bites")
	hero.position = spot + Vector2(0, 290)
	hero.iframes = 99.0
	while night.radius_now() == ThreatsS.NIGHTFALL_R:
		arena.step(DT)
	check(absf(night.age - ThreatsS.NIGHTFALL_WAIT) < 1.5 * DT, "and waits before it sets off")
	# It closes on where the hero stood, at one pace, and goes out there.
	var past := 0.0
	var fast := 0.0
	var was := night.radius_now() as float
	for i in 60:
		arena.step(DT)
		for b in _ring_shots():
			past = maxf(past, (b.position - spot).dot(b.vel.normalized()))
			fast = maxf(fast, b.prev_position.distance_to(b.position) / DT)
	check(absf(was - night.radius_now() - ThreatsS.NIGHTFALL_PACE) < 1.0, "it closes at its pace")
	check(absf(fast - ThreatsS.NIGHTFALL_PACE) < 0.1, "and so does every shot")
	for i in int(ThreatsS.NIGHTFALL_R / ThreatsS.NIGHTFALL_PACE / DT):
		arena.step(DT)
		for b in _ring_shots():
			past = maxf(past, (b.position - spot).dot(b.vel.normalized()))
	check(past <= ThreatsS.NIGHTFALL_PACE * DT + 0.01, "no shot flies on past the centre")
	check(_ring_shots().is_empty() and not night.out(), "and then it is gone")


func _test_ring_shut(spot: Vector2) -> void:
	## Nobody outruns it: a hero twice as fast as the fastest, off the moment
	## it shows, is caught everywhere but in the opening and in the thin
	## slits between two shots.
	var speed: float = run.move_speed
	var fastest := 0.0
	for id: String in Bank.CHARACTERS:
		fastest = maxf(fastest, float(Bank.CHARACTERS[id]["speed"]))
	var half := NightS.half_opening()
	var through := 0
	var tries := 48
	for i in tries:
		var boss = _night(spot)
		boss.position = spot + Vector2(0, -900)
		run.move_speed = fastest * 2.0
		_to_ring(boss)
		var night = boss.night
		var ang: float = night.way + half + (TAU - 2.0 * half) * (i + 0.5) / tries
		# Straight out, whatever stands there.
		var gone := 0.0
		while night.out() and run.hp == run.max_hp and gone < ThreatsS.NIGHTFALL_R + 40.0:
			arena.step(DT)
			gone += run.move_speed * DT
			hero.position = night.centre + Vector2.from_angle(ang) * gone
		through += 1 if run.hp == run.max_hp else 0
	run.move_speed = speed
	check(
		through <= tries / 3, "the ring is shut but for its opening (%d of %d)" % [through, tries]
	)


func _test_ring_hit(spot: Vector2) -> void:
	## Standing still costs one hit: the shots arrive together.
	var boss = _night(spot)
	boss.enrage = 2
	_to_ring(boss)
	var hits := 0
	var last: float = run.hp
	hero.last_hit = ""
	while boss.night.out():
		arena.step(DT)
		hits += 1 if run.hp < last else 0
		last = run.hp
	var due: float = NightS.DMG * (1.0 + 2 * Bank.BOSS_ENRAGE_DMG) * run.area_dmg_mult
	check(hits == 1, "a missed ring is one hit (%d)" % hits)
	check(is_equal_approx(run.max_hp - run.hp, due), "of its damage, harder when enraged")
	check(hero.last_hit == "nightfall", "and the run log can name it")


func _walk_out(at: Vector2, off: Vector2, late: float, astray: bool, dice: int) -> String:
	## The slowest hero walks from the ring's centre out through the gap,
	## setting off `late` s after it shows: standing until then, or running
	## the wrong way (`astray`). "" when that went well.
	var boss = _night(at)
	for i in 8:
		# Where a wall or crate doesn't push it onto the hero.
		var there := at + off.rotated(TAU * i / 8.0)
		boss.position = arena.terrain.free_point(there, boss.radius)
		if boss.position.distance_to(at) > 60.0:
			break
	run.move_speed = _slowest()
	arena.step(DT)
	boss.night.rng.seed = dice
	boss.night._next = 0.0
	arena.step(DT)
	var night = boss.night
	if not night.out():
		return "no ring"
	var way := Vector2.from_angle(night.way)
	var goal: Vector2 = at + way * (ThreatsS.NIGHTFALL_R + 40.0)
	var t := 0.0
	while night.out():
		t += DT
		if astray:
			# It may run into the boss there; this is about the ring.
			boss.contact_cd = 1.0
		_stick.vec = -way if astray else Vector2.ZERO
		if t >= late:
			_stick.vec = (
				arena.terrain.heading(hero.position, goal, hero.radius()) if astray else way
			)
		arena.step(DT)
		if run.hp < run.max_hp:
			return "hit by %s after %.2f s" % [hero.last_hit, t]
	var far: float = hero.position.distance_to(night.centre)
	return "" if far > 28.0 else "only %d px out" % int(far)


func _test_slowest(spot: Vector2) -> void:
	## The promise: the slowest hero can always walk out from the centre. In
	## the open, in the arena's corners, along its walls and beside crates,
	## with the boss near by; setting off at once, a full second late, or
	## half a second late after running the wrong way.
	var room: Rect2 = Bank.ARENA_RECT.grow(-Bank.HERO_RADIUS)
	var spots: Array = [spot, room.position, room.end]
	spots.append(Vector2(room.position.x, room.end.y))
	spots.append(Vector2(room.end.x, room.position.y))
	for k in [0.13, 0.41, 0.77]:
		spots.append(Vector2(room.position.x, room.end.y * k))
		spots.append(Vector2(room.end.x * k, room.position.y))
	for key: Vector2i in [Vector2i(0, 1), Vector2i(9, 7), Vector2i(4, 6), Vector2i(3, 13)]:
		if arena.terrain.boxes.has(key):
			var box: Rect2 = arena.terrain.boxes[key].grow(Bank.HERO_RADIUS)
			spots.append(box.position)
			spots.append(Vector2(box.position.x, box.get_center().y))
	var bad: Array = []
	var walks := 0
	var none := 0
	for i in spots.size():
		var at: Vector2 = arena.terrain.free_point(spots[i], Bank.HERO_RADIUS)
		for k in 6:
			var off := Vector2.from_angle(2.4 * i + 1.1 * k) * (70.0 + 55.0 * ((i + k) % 4))
			var late: float = [0.0, 1.0, 0.5][k % 3]
			var went := _walk_out(at, off, late, k % 3 == 2, 10 * i + k)
			if went == "no ring":
				none += 1
				continue
			walks += 1
			if went != "":
				bad.append("%s, %.1f s late, boss at %s: %s" % [at, late, off, went])
	check(bad.is_empty(), "the slowest hero walks out unhurt: %s" % str(bad.slice(0, 4)))
	check(walks > 5 * none, "at every kind of spot (%d walks, %d skipped)" % [walks, none])


# ---------------------------------------------------------------- walls and crates


func _test_ring_places() -> void:
	## No shot past the arena's edge or in a crate; those the edge holds back
	## join the ring as it passes; one behind a crate breaks on it.
	var body := Bank.HERO_RADIUS
	var end: Vector2 = Bank.ARENA_RECT.end
	var held := 0
	var broke := 0
	var ok_in := true
	var ok_crate := true
	var ok_time := true
	var ok_cover := true
	for at: Vector2 in [
		Vector2(body, body), Vector2(60, 60), Vector2(end.x - 40, 1500), Vector2(700, end.y - 90)
	]:
		at = arena.terrain.free_point(at, body)
		var boss = _night(at)
		hero.iframes = 99.0
		check(_to_ring(boss), "a ring comes at %s" % at)
		var due := ThreatsS.NIGHTFALL_WAIT + ThreatsS.NIGHTFALL_R / ThreatsS.NIGHTFALL_PACE - DT
		var behind: Array = []
		for b in _ring_shots():
			ok_in = ok_in and Bank.ARENA_RECT.has_point(b.position)
			ok_crate = ok_crate and not arena.terrain.blocked(b.position, b.position, b.radius)
			ok_time = (
				ok_time and absf(b.wait_t + b.range_left / ThreatsS.NIGHTFALL_PACE - due) < 0.01
			)
			held += 1 if b.wait_t > ThreatsS.NIGHTFALL_WAIT else 0
			if arena.terrain.blocked(b.position, at, b.radius):
				behind.append(b)
		broke += behind.size()
		while boss.night.out():
			arena.step(DT)
			for b in behind:
				if is_instance_valid(b) and b.alive:
					ok_cover = ok_cover and b.position.distance_to(at) > 20.0
	check(ok_in, "no shot past the arena's edge")
	check(ok_crate, "none in a crate")
	check(held > 5 and ok_time, "those at the edge wait for the ring (%d)" % held)
	check(broke > 5 and ok_cover, "those behind a crate break on it (%d)" % broke)


func _test_way_out(spot: Vector2) -> void:
	## Wherever the hero stands, the opening is at the end of an open walk:
	## checked step by step, not with the boss's own test.
	var boss = _night(spot)
	arena.step(DT)
	var dice := RandomNumberGenerator.new()
	dice.seed = 66
	var body := Bank.HERO_RADIUS
	var shut := 0
	var bad := 0
	var near := 0
	for i in 400:
		var at := Vector2(dice.randf_range(0, 2400), dice.randf_range(0, 3360))
		if i % 4 == 0:
			at.x = 0.0 if i % 8 == 0 else 2400.0
		at = arena.terrain.free_point(at, body)
		var off := Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(40, 260)
		boss.position = arena.terrain.free_point(at + off, boss.radius)
		var way: float = boss.night.pick_way(at, body)
		if way == INF:
			shut += 1
			continue
		var from_boss: float = boss.position.distance_to(at)
		for d in range(2, int(ThreatsS.NIGHTFALL_R) + 1, 4):
			var p := at + Vector2.from_angle(way) * d
			if arena.terrain.free_point(p, body - 0.1).distance_to(p) > 0.01:
				bad += 1
			if boss.position.distance_to(p) < minf(from_boss - 1.0, boss.radius + body + 30.0):
				near += 1
	check(bad == 0, "no wall or crate in the opening's way (%d steps)" % bad)
	check(near == 0, "nor the boss (%d steps)" % near)
	check(shut <= 40, "and there is nearly always one (%d of 400 without)" % shut)


func _test_no_way_out(spot: Vector2) -> void:
	## Boxed in: that ring is skipped, and the next comes in its own time.
	var keep: Dictionary = arena.terrain.boxes.duplicate()
	var key := Vector2i(spot / 240.0)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var at := key + Vector2i(dx, dy)
			if dx != 0 or dy != 0:
				arena.terrain.boxes[at] = Rect2(Vector2(at) * 240.0, Vector2(240, 240))
	arena.terrain.boxes.erase(key)
	var boss = _night((Vector2(key) + Vector2(0.5, 0.5)) * 240.0)
	boss.position = hero.position
	arena.step(DT)
	hero.god = true
	boss.night._next = 0.0
	arena.step(DT)
	var night = boss.night
	check(night.skipped == 1 and not night.out(), "no way out: no ring")
	check(_ring_shots().is_empty(), "and no shots")
	var due: float = ThreatsS.NIGHTFALL_EVERY * boss._rate()
	check(absf(night._next - due) < 0.02, "the next is due in its own time")
	hero.god = false
	arena.terrain.boxes = keep


# ---------------------------------------------------------------- the boss around it


func _test_charges(spot: Vector2) -> void:
	var boss = _night(spot)
	_to_ring(boss)
	boss._charge_cd = 0.0
	hero.iframes = 99.0
	var early := false
	while boss.night.out():
		early = early or boss._move_state != "drift"
		boss.night._next = 0.0
		arena.step(DT)
	check(not early, "no charge starts while a ring is out")
	for i in 3:
		arena.step(DT)
	check(boss._move_state == "windup" and not boss.night.out(), "it comes right after")
	var both := false
	var ticks := 0
	while boss._move_state != "drift" and ticks < 200:
		hero.iframes = 99.0
		both = both or boss.night.out()
		arena.step(DT)
		ticks += 1
	check(not both and ticks > 60, "and no ring comes during a charge")
	for i in 3:
		arena.step(DT)
	check(boss.night.out(), "the ring that was due comes after it")


func _test_ring_times(spot: Vector2) -> void:
	## Every NIGHTFALL_EVERY s, faster for the mega boss and the enraged one,
	## and never two at once.
	for row: Array in [[false, 0], [true, 0], [true, Bank.BOSS_ENRAGE_MAX]]:
		var boss = _night(spot, 0.19, row[0])
		var starts: Array = []
		var was := false
		var most := 0
		for i in int(14.0 / DT):
			boss.enrage = row[1]
			hero.iframes = 99.0
			run.hp = run.max_hp
			arena.step(DT)
			var now: bool = boss.night.out()
			if now and not was:
				starts.append(i * DT)
			was = now
			most = maxi(most, _ring_shots().size())
		var label := "%s boss, enrage %d" % ["mega" if row[0] else "normal", row[1]]
		check(absf(starts[0] - NightS.FIRST) < 0.1, "%s: the first ring" % label)
		var lasts := ThreatsS.NIGHTFALL_WAIT + ThreatsS.NIGHTFALL_R / ThreatsS.NIGHTFALL_PACE
		var due: float = maxf(ThreatsS.NIGHTFALL_EVERY * boss._rate(), lasts)
		check(absf(starts[2] - starts[1] - due) < 0.1, "%s: one every %.1f s" % [label, due])
		var n := ThreatsS.NIGHTFALL_SHOTS - ThreatsS.NIGHTFALL_GAP
		check(most == n, "%s: never two at once (%d shots)" % [label, most])


# ---------------------------------------------------------------- items


func _test_ring_items(spot: Vector2) -> void:
	var boss = _night(spot)
	# Mason's Trowel: a wall stops the ring's shots like any other.
	run.trowel = true
	_to_ring(boss)
	var wall_at := spot - Vector2.from_angle(boss.night.way) * 60.0
	var across := Vector2.from_angle(boss.night.way).orthogonal() * TuneS.TROWEL_LEN
	arena.ground.walls.append({"a": wall_at - across, "b": wall_at + across, "t": 9.0})
	var close := 0
	while boss.night.out():
		hero.iframes = 99.0
		arena.step(DT)
		for b in _ring_shots():
			var off: Vector2 = b.position - spot
			var back := -off.dot(Vector2.from_angle(boss.night.way))
			if back > 40.0 and back < 50.0 and off.length() < 60.0:
				close += 1
	arena.ground.walls.clear()
	check(close == 0, "a Trowel wall stops the ring's shots")
	# Return to Sender aims at the boss.
	boss = _night(spot)
	run.return_sender = true
	_to_ring(boss)
	while boss.night.out() and run.hp == run.max_hp:
		arena.step(DT)
	var back: Array = arena.bullets.filter(func(b) -> bool: return b.gen == 1)
	check(back.size() == 1, "Return to Sender answers the ring")
	if not back.is_empty():
		var to_boss: Vector2 = boss.position - hero.position
		check(back[0].vel.normalized().dot(to_boss.normalized()) > 0.98, "at the boss")
	_test_ring_pup(spot)
	_test_ring_gate(spot)


func _test_ring_pup(spot: Vector2) -> void:
	## The Guard Pup saves its block for a shot that can hurt.
	var boss = _night(spot)
	run.guard_pups = 1
	_to_ring(boss)
	var shot = _ring_shots()[0]
	shot.position = spot + Vector2(24, 0)
	shot.prev_position = shot.position
	shot.vel = Vector2.LEFT * ThreatsS.NIGHTFALL_PACE
	arena.pals._pup_t = 0.0
	for i in int(ThreatsS.NIGHTFALL_FILL / DT) - 2:
		arena.step(DT)
	check(shot.alive and arena.pals._pup_t == 0.0, "the Guard Pup lets a faint shot be")
	for i in 30:
		arena.step(DT)
	check(not shot.alive and run.hp == run.max_hp, "and eats it once it can hurt")
	run.guard_pups = 0
	arena.pals.step(DT)


func _test_ring_gate(spot: Vector2) -> void:
	## The Doubling Gate doubles shots that fly through it, not the ones it
	## is swept across while they hang.
	var boss = _night(spot)
	run.doubling_gate = true
	_to_ring(boss)
	var n: int = _ring_shots().size()
	var shot = _ring_shots()[0]
	_stick.vec = Vector2.RIGHT
	hero.iframes = 99.0
	# In the gate's way, but not in the hero's.
	shot.position = hero.position + Vector2(TuneS.GATE_AHEAD + 60.0, 24.0)
	shot.prev_position = shot.position
	for i in 45:
		arena.step(DT)
	check(arena.gate.centre.x > shot.position.x + 5.0, "the gate passed a hanging shot")
	check(not shot.doubled and _ring_shots().size() == n, "and didn't double it")
	run.doubling_gate = false
	_stick.vec = Vector2.ZERO


func _test_night_dark(spot: Vector2) -> void:
	## The light shrinks as in a corrupted wave, but never over the boss.
	var boss = _night(spot, ThreatsS.NIGHTFALL_AT + 0.1)
	var e = foe(spot + Vector2(360, 0))
	for i in 10:
		arena.step(DT)
	check(not arena.dark.on, "the third phase has no dark")
	boss.hp = boss.max_hp * 0.1
	for i in 60:
		arena.step(DT)
	check(arena.dark.on and arena.dark.shade == 1.0, "Nightfall is dark")
	check(arena.dark.hides(e), "its summons hide in it")
	boss.position = spot + Vector2(0, -400)
	check(not arena.dark.hides(boss), "the boss doesn't")
	check(arena.nearest_enemy(spot) == boss, "so aim finds it")
	var edge := absf(ThreatsS.NIGHTFALL_R - ThreatsS.DARK_LIGHT)
	check(edge <= DarkFX.SOFT, "the ring comes at the light's edge")
	clear_field()
	boss.take_hit(boss.max_hp, false)
	for i in 60:
		arena.step(DT)
	check(not arena.dark.visible, "the dark lifts as the boss falls")
	arena.pickups.collect_all()
	arena.state = "fight"


func _test_night_end(spot: Vector2) -> void:
	## The boss falls with a ring out: the shots go with it. (A wave's end
	## clears enemy shots the same way.)
	var boss = _night(spot)
	_to_ring(boss)
	var shots := _ring_shots()
	run.hp = 5.0
	boss.take_hit(boss.max_hp, false)
	check(arena.state == "boss_dead", "the boss falls with a ring out")
	check(shots.all(func(b) -> bool: return not b.alive), "and its shots with it")
	arena.state = "fight"
	arena.step(DT)
	check(arena.boss == null and _ring_shots().is_empty() and run.hp == 5.0, "nothing is left")
	arena.pickups.collect_all()
	boss = _night(spot)
	_to_ring(boss)
	shots = _ring_shots()
	arena._is_boss_wave = false
	arena._check_cleared()
	check(shots.all(func(b) -> bool: return not b.alive), "a cleared wave takes them too")
	arena._is_boss_wave = true
	arena.state = "fight"


# ---------------------------------------------------------------- the look


func _test_night_rows(spot: Vector2) -> void:
	## Rows 15-19 of a sheet that has them, else the third phase's.
	var boss = _night(spot)
	arena.step(DT)
	check(boss.phase == 4, "the fourth phase")
	var today: Texture2D = boss._tex
	for tall: bool in [false, true]:
		var first := 15 if tall else 10
		if tall:
			boss._tex = ImageTexture.create_from_image(
				Image.create_empty(512, 1280, false, Image.FORMAT_RGBA8)
			)
		elif today.get_height() >= 1280:
			continue
		boss._move_state = "charge"
		boss._charge_t = 0.4
		check(boss._pose() == Vector2i(3, first + 2), "charge row %d" % (first + 2))
		boss._move_state = "drift"
		boss._strike_t = 0.0
		boss.flash_t = 0.0
		check(boss._pose().y == first + 1, "move row %d" % (first + 1))
		boss.show_fall()
		check(arena.fx.falls.back().node.frame == (first + 4) * 8, "fall row %d" % (first + 4))
	for phase in [1, 2, 3]:
		boss.phase = phase
		check(boss._row() == phase * 5 - 5, "the others keep theirs")
	# The Eclipse's violet stays off the night colours of rows 15-19.
	boss.flash_t = 0.0
	boss.mega = true
	check(boss._tint() != Color.WHITE, "the Eclipse is tinted")
	boss.phase = 4
	check(boss._row() == 15 and boss._tint() == Color.WHITE, "its night as painted")
	boss.mega = false


# ---------------------------------------------------------------- the bot


func _test_ring_bot(spot: Vector2) -> void:
	## It notices a ring a reaction time after it shows, and gets out.
	var boss = _night(spot)
	run.bot_reaction = 0.25
	_to_ring(boss)
	hero.iframes = 0.0
	var night = boss.night
	check(not BotRingsS.sees(arena), "the bot needs a moment to see the ring")
	while night.age < run.bot_reaction:
		arena.step(DT)
	check(BotRingsS.sees(arena), "then it does")
	var off: float = BotS.move(arena).angle_to(Vector2.from_angle(night.way))
	check(absf(off) < 0.3, "and makes for the opening (%.2f off)" % off)
	run.autoplay = true
	arena._stall_report_at = INF
	arena._bot_think_t = 0.0
	run.move_speed = _slowest()
	while night.out():
		arena.step(DT)
	check(run.hp == run.max_hp, "it gets out unhurt")
	check(hero.position.distance_to(night.centre) > 60.0, "by the way out")
	check(not BotRingsS.sees(arena), "and has done with the ring")
	run.autoplay = false
	run.bot_reaction = 0.0


func _test_bullet_patterns(spot: Vector2) -> void:
	var boss = _night(spot, 0.1)
	var saved_hp: float = run.hp
	check(Sfx.music._heart.bus == "Music", "pulse follows the music setting")
	Sfx.music.follow("combat", arena)
	check(Sfx.music._danger == 0.0, "low boss HP alone has no heartbeat")
	run.hp = run.max_hp * 0.12
	Sfx.music.follow("combat", arena)
	check(Sfx.music._danger > 0.0, "wounded hero has a heartbeat")
	Sfx.music.step(DT)
	check(Sfx.music._beat_phase < 1.0, "first beat fires on entering danger")
	run.hp = run.max_hp * 0.25
	Sfx.music.follow("combat", arena)
	check(Sfx.music._danger == 0.0, "healing to 25 percent stops the pulse")
	run.hp = run.max_hp * 0.11
	Sfx.music.follow("combat", arena)
	Sfx.music.follow("upgrade", null)
	check(Sfx.music._danger == 0.0, "leaving combat cuts the beat")
	run.hp = saved_hp

	var seen := {}
	for seed_value in range(1, 151):
		boss.attacks.roll(seed_value)
		seen[Vector2i(boss.attacks.kind, boss.attacks.fan)] = true
	check(seen.size() == 12, "all combinations appear")
	boss.attacks.roll(7)
	var again := Vector2i(boss.attacks.kind, boss.attacks.fan)
	for kind in 4:
		boss.attacks.kind = kind
		boss.attacks.begin(PI / 2.0, 1, false)
		var start: int = arena.enemy_bullets.size()
		boss.attacks.step(0.5, boss)
		check(arena.enemy_bullets.size() == start, "warn before shooting")
		for frame in 60:
			boss.attacks.step(DT, boss)
		var fired: int = arena.enemy_bullets.size() - start
		check(fired == [24, 24, 18, 20][kind], "pattern %d fired %d" % [kind, fired])
		check(boss.attacks._pulse == -1, "pattern ends")
	boss.attacks.roll(7)
	check(again == Vector2i(boss.attacks.kind, boss.attacks.fan), "seed repeats")
	for fan in 3:
		boss.attacks.fan = fan
		var start: int = arena.enemy_bullets.size()
		boss._fire_fan(Vector2.DOWN)
		check(arena.enemy_bullets.size() - start == fan + 3, "fan %d" % fan)

	var saved_wave: int = arena.wave
	for wave in [1, 6, 11]:
		arena.wave = wave
		arena.director._armed_share = 0.5
		var armed := 0
		for i in 10:
			var e = arena._spawn_enemy("scrapper", spot + Vector2(200, 0))
			arena.director.arrived(e)
			if not e.sidearm:
				continue
			armed += 1
			e.shot_cd = 0.0
			var start: int = arena.enemy_bullets.size()
			var h: int = arena.hazards.size()
			e._step_shooting(DT, hero, 0.18)
			if e.weapon == 0:
				check(arena.enemy_bullets.size() - start == 1 + int(wave / 5.0), "peon fan")
			else:
				check(arena.hazards.size() == h + 1, "peon strike")
				var strike = arena.hazards.back()
				check(strike.kind == e.weapon - 1 and strike.warn_left > 0.9, "peon warning")
				check(
					strike.extent.length() > 200.0 if e.weapon == 1 else strike.position == spot,
					"aim"
				)
				strike.step(0.8)
				check(not strike._fired, "still time to dodge")
				hero.position += Vector2(0, 80)
				var before: float = run.hp
				strike.step(0.2)
				check(strike._fired and run.hp == before, "a sidestep dodges the locked mark")
				hero.position = spot
			e.position = spot + Vector2(55, 0)
			e.shot_cd = 0.0
			e._step_shooting(DT, hero, 0.18)
			check(e.shot_cd == 0.4, "no point blank shot")
		check(armed == 3 + int(wave / 5.0), "shooters in wave %d" % wave)
	arena.wave = saved_wave


func _test_kits(spot: Vector2) -> void:
	var kinds := {}
	for key in range(1, 101):
		kinds[Kit.choose(key)] = true
	check(kinds.size() == 8 and Kit.choose(17) == Kit.choose(17), "seeded boss variety")
	var b = _night(spot, 0.75)
	b.kit.kind = Kit.GUARD
	b.step(DT, hero)
	var before: float = b.hp
	b.take_hit(9000, false)
	b.take_dot(9000)
	check(b.hp == before and not arena._live_targets().has(b), "shield stops shots and burns")
	check(arena.enemies.size() == 3, "shield has guards")
	arena.enemies[0].alive = false
	b.step(DT, hero)
	check(not b.targetable(), "one guard down is not enough")
	clear_field()
	b.step(DT, hero)
	check(b.targetable(), "clearing the guards drops the shield")
	b = _night(spot, 0.65)
	b.kit.kind = Kit.BURROW
	b.kit._timer = 0.0
	b.step(DT, hero)
	check(not b.targetable() and arena.nearest_enemy(spot) == null, "hidden below ground")
	for frame in 225:
		b.step(DT, hero)
	check(arena.hazards.size() == 3, "three strikes before surfacing")
	check(
		b.targetable() and b.kit.recover > 0 and b.position == spot, "returns with a safe opening"
	)
	for row in [
		[Kit.LASER, Strike.BEAM, 3],
		[Kit.BATTERY, Strike.SHELL, 2],
		[Kit.GRAVITY, Strike.WELL, 1],
		[Kit.CROSSFIRE, Strike.PORTAL, 2]
	]:
		b = _night(spot, 0.85)
		b.kit.kind = row[0]
		b.kit._timer = 0.0
		b.step(DT, hero)
		check(arena.hazards.size() == row[2], "strike count for %d" % row[0])
		hero.position += Vector2(120, 95)
		for h in arena.hazards:
			check(h.kind == row[1] and h.warn_left > 0.9, "warn before strike")
			h.step(2.0)
		if row[0] in [Kit.CROSSFIRE, Kit.GRAVITY]:
			check(
				arena.enemy_bullets.size() == (10 if row[0] == Kit.CROSSFIRE else 12),
				"crossfire or gravity burst"
			)
	b = _night(spot)
	var full: float = b.max_hp
	b.alive = false
	clear_field()
	arena._spawn_boss(Kit.TRIO)
	var left: int = arena.pickups.remaining
	check(arena._live_targets().size() == 3 and arena.field_count() == 3, "three targets")
	check(is_equal_approx(arena.boss.max_hp * 3.0, full), "split one health pool")
	for i in 3:
		var w = arena.wardens[0 if i != 1 else 1]
		check(arena.nearest_enemy(w.position, false) == w, "each body is targetable")
		w.take_hit(full, false)
		arena._cleanup()
		check(is_equal_approx(arena.boss_fraction(), (2.0 - i) / 3.0), "shared bar")
		if i < 2:
			check(arena.state == "fight" and arena.pickups.remaining == left, "no early reward")
			check(arena.boss.alive and arena.wardens.size() == 2 - i, "live primary")
	check(
		arena.state == "boss_dead" and arena.pickups.remaining == left + Bank.BOSS_BALL_DROP,
		"one reward"
	)
	arena.pickups.collect_all()
	arena.state = "fight"


func _test_strikes(spot: Vector2) -> void:
	var boss = _night(spot, 0.8)
	var e = arena._spawn_enemy("scrapper", spot + Vector2(200, 0))
	var hp: float = run.hp
	var wall := Vector2i((spot + Vector2(110, 0)) / 240.0)
	arena.terrain.boxes[wall] = Rect2(spot + Vector2(90, -20), Vector2(40, 40))
	var line := Strike.new()
	line.launch(e, Strike.BEAM, spot, 4.0)
	line.step(1.0)
	check(line.extent.length() < 90.0 and run.hp == hp, "the crate blocks the beam")
	arena.terrain.boxes.clear()
	line = Strike.new()
	line.launch(e, Strike.BEAM, spot, 4.0)
	line.step(1.0)
	check(run.hp < hp and hero.last_hit == "scrapper", "a beam hits on its mark")
	run.hp = hp
	hero.iframes = 0.0
	line = Strike.new()
	line.launch(e, Strike.BEAM, spot, 4.0)
	var shell := Strike.new()
	shell.launch(e, Strike.SHELL, spot, 4.0)
	e.alive = false
	line.step(1.0)
	check(line.done and run.hp == hp, "killing the gunner cancels its beam")
	shell.step(1.0)
	check(run.hp < hp and hero.last_hit == "scrapper", "a shell still lands")
	run.hp = hp
	hero.iframes = 0.0
	shell.step(0.1)
	check(run.hp == hp, "no second hit in the flash")
	var well := Strike.new()
	well.launch(boss, Strike.WELL, spot + Vector2(120, 0), 4.0)
	well.step(0.25)
	check(hero.position.x > spot.x and hero.position.x < spot.x + 18, "gravity pulls gradually")


func _test_exit_clearance() -> void:
	# Start against a crate and move the wrong way for half a second.
	# These layouts put another crate just beyond a possible opening.
	var old = arena.terrain
	arena.terrain = old.get_script().new()
	for terrain_seed in [706, 1360, 1975, 2226, 2506]:
		arena.terrain.build(terrain_seed)
		var off := Vector2.from_angle(2.4 * 14 + 1.1 * 5) * 235.0
		var result := _walk_out(Vector2(2220, 1800), off, 0.5, true, 145)
		check(result == "", "exit past crates %d: %s" % [terrain_seed, result])
	arena.terrain = old
