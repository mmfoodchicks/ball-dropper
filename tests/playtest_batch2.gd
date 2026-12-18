extends "res://tests/playtest_pals.gd"
## Batch 2's items in a live arena (D4; docs/ITEM_WEB.md sections 5 and 6).
## Split from playtest_pals.gd to keep it short; tests/playtest.tscn runs
## this script, which inherits every other case.

const BulletS := preload("res://src/combat/bullet.gd")
const D4 := [
	"echo_step",
	"burst_fire",
	"clean_barrel",
	"gold_round",
	"opening_shot",
	"stare_down",
	"straggler",
	"spotless",
	"snake",
	"hang_fire",
	"slipstream",
	"long_shot",
	"swell",
	"eggshell",
	"near_miss",
	"wildfire",
	"cork",
	"grab_bag"
]


func test_batch2() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.state = "fight"
	arena._spawn_queue.clear()
	clear_field()
	var spot := open_spot()
	hero.position = spot
	reset_traits()
	run.crit_chance = 0.0
	run.projectiles = 1
	run.pierce = 0
	_test_echo(spot)
	_test_spiral(spot)
	_test_burst(spot)
	_test_clean(spot)
	_test_gold(spot)
	_test_target_bonuses(spot)
	_test_spotless()
	_test_flights(spot)
	_test_eggshell(spot)
	_test_near_miss(spot)
	_test_undertow(spot)
	_test_wildfire(spot)
	_test_cork(spot)
	_test_grab(spot)
	_plain()
	_finished = true


func _plain() -> void:
	for f: String in D4:
		run.set(f, false)
	run.spiral_shots = 0
	run.undertow = 0
	run.burn = 0
	run.chill = 0
	clear_field()


func _bolt(dmg := -1.0):
	## A plain shot, out of the arena, for hitting by hand (free it after).
	var b = BulletS.new()
	b.dmg = run.dmg if dmg < 0.0 else dmg
	return b


func _dealt(e, b = null) -> float:
	## What one hit by `b` (a fresh plain shot if none) takes off e.
	var own: bool = b == null
	if own:
		b = _bolt()
	var before: float = e.hp
	arena.shots.hit(b, e)
	if own:
		b.free()
	return before - e.hp


func _test_echo(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.echo_step = true
	hero._fire_volley()
	var first: int = arena.bullets.size()
	check(first == 1, "one shot fired")
	hero._step_echoes(TuneS.ECHO_DELAY * 0.5)
	check(arena.bullets.size() == first, "no echo yet")
	hero.position = spot + Vector2(0, 80)
	hero._step_echoes(TuneS.ECHO_DELAY)
	check(arena.bullets.size() == 2, "Echo Step: the volley fires again")
	var echo = arena.bullets.back()
	check(echo.position.distance_to(spot) < 20.0, "from where you stood")
	check(is_equal_approx(echo.dmg, run.dmg * 0.5), "at half damage")


func _test_spiral(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.spiral_shots = 2
	hero._fire_volley()
	check(arena.bullets.size() == 3, "Spiral Barrel: +2 shots")
	var a: Vector2 = arena.bullets[1].vel.normalized()
	var b: Vector2 = arena.bullets[2].vel.normalized()
	check(a.dot(b) < -0.99, "the pair fires opposite ways")
	check(is_equal_approx(arena.bullets[1].dmg, run.dmg * 0.6), "at 60% damage")
	hero._fire_volley()
	var c: Vector2 = arena.bullets[4].vel.normalized()
	check(absf(a.angle_to(c) - TuneS.SPIRAL_STEP) < 0.01, "and turns each volley")


func _test_burst(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	foe(spot + Vector2(200, 0))
	# Both start ready to fire: a volley, or a whole burst.
	hero._fire_acc = 0.999
	var times := _volley_times(6.0)
	var plain: int = times.size()
	clear_field()
	foe(spot + Vector2(200, 0))
	run.burst_fire = true
	hero._fire_acc = TuneS.BURST_N - 0.001
	times = _volley_times(6.0)
	var same: bool = absi(times.size() - plain) <= 2
	check(same, "Burst Trigger: the same volleys a second (%d, %d)" % [times.size(), plain])
	var quick := 0
	var slow := 0
	for i in range(1, times.size()):
		var gap: float = times[i] - times[i - 1]
		quick += 1 if gap < TuneS.BURST_GAP + 0.02 else 0
		slow += 1 if gap > 0.25 else 0
	check(quick >= times.size() / 2 and slow >= 2, "in quick threes with pauses")
	run.burst_fire = false


func _volley_times(secs: float) -> Array:
	var out: Array = []
	var seen: int = run.volleys
	for i in int(secs / DT):
		hero.step(DT, Vector2.ZERO, Vector2.ZERO)
		for b in arena.bullets:
			b.alive = false
		arena._cleanup()
		while run.volleys > seen:
			seen += 1
			out.append(i * DT)
	return out


func _test_clean(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.clean_barrel = true
	hero.clean_left = TuneS.CLEAN_VOLLEYS
	var lives: Array = []
	for i in TuneS.CLEAN_VOLLEYS + 1:
		hero._fire_volley()
		lives.append(arena.bullets.back().live)
	check(is_equal_approx(lives[0], TuneS.CLEAN_BONUS), "Clean Barrel: triple damage")
	check(is_equal_approx(lives[4], TuneS.CLEAN_BONUS), "for 5 volleys")
	check(is_equal_approx(lives[5], 0.0), "then plain")


func _test_gold(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.gold_round = true
	var gold := 0
	for i in 600:
		hero._fire_volley()
		var b = arena.bullets.back()
		gold += 1 if b.gold else 0
		b.alive = false
		if i % 50 == 0:
			arena._cleanup()
	arena._cleanup()
	check(gold > 10 and gold < 60, "Gold Round: about 1 shot in 20 (%d of 600)" % gold)
	var e = foe(spot + Vector2(150, 0))
	e.hp = 1.0
	var b = _bolt()
	b.gold = true
	var before: int = arena.pickups.remaining
	arena.shots.hit(b, e)
	check(arena.pickups.remaining - before == TuneS.GOLD_BALLS, "a gold kill drops 3 balls")
	var c = foe(spot + Vector2(150, 60))
	c.copy = true
	c.hp = 1.0
	before = arena.pickups.remaining
	arena.shots.hit(b, c)
	check(arena.pickups.remaining == before, "a doubled enemy drops nothing")
	b.free()


func _test_target_bonuses(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	var e = foe(spot + Vector2(150, 0))
	var base: float = _dealt(e)
	run.opening_shot = true
	var f = foe(spot + Vector2(150, 100))
	check(is_equal_approx(_dealt(f), base * 1.6), "Opening Shot: the first hit +60%")
	check(is_equal_approx(_dealt(f), base), "only the first")
	run.opening_shot = false
	run.stare_down = true
	var hits: Array = []
	for i in 10:
		hits.append(_dealt(e))
	check(is_equal_approx(hits[0], base), "Stare Down: the first hit is plain")
	check(is_equal_approx(hits[2], base * 1.1), "+5% a hit in a row")
	check(is_equal_approx(hits[9], base * 1.4), "up to +40%")
	_dealt(f)
	check(is_equal_approx(_dealt(e), base), "a new target starts it over")
	run.stare_down = false
	run.straggler = true
	var lone = foe(spot + Vector2(-200, -200))
	check(is_equal_approx(_dealt(lone), base * 1.4), "Straggler: +40% on a lone enemy")
	check(is_equal_approx(_dealt(e), base), "not with another close by")
	run.straggler = false
	run.long_shot = true
	var b = _bolt()
	b.travelled = 300.0
	check(is_equal_approx(_dealt(e, b), base * 1.3), "Long Shot: +1% per 10 px")
	b.travelled = 2000.0
	check(is_equal_approx(_dealt(e, b), base * 1.5), "up to +50%")
	b.free()


func _test_spotless() -> void:
	_plain()
	run.spotless = true
	hero.spotless_t = 9.5
	check(is_equal_approx(hero.live_bonus(), 0.15), "Spotless: +5% per 3 s")
	hero.spotless_t = 100.0
	check(is_equal_approx(hero.live_bonus(), TuneS.SPOTLESS_MAX), "up to +40%")
	run.kinetic_shield = true
	hero._no_dmg_t = 99.0
	hero.iframes = 0.0
	hero.take_damage(5.0)
	check(hero.spotless_t > 50.0, "a blocked hit is not a hit")
	run.kinetic_shield = false
	hero.iframes = 0.0
	hero.take_damage(5.0)
	check(hero.spotless_t == 0.0, "a hit starts it over")
	hero.spotless_t = 100.0
	hero.self_hit(1.0)
	check(hero.spotless_t == 0.0, "your own blast too")
	run.hp = run.max_hp
	hero.iframes = 0.0


func _fly(_b, secs: float) -> void:
	for i in int(secs / DT):
		arena.shots.begin_step(DT)
		arena._step_bullets(DT)


func _test_flights(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.snake = true
	var b = arena.spawn_bullet(spot, Vector2(run.bullet_speed, 0), run.dmg, 4.0, 0)
	var off := 0.0
	for i in 20:
		_fly(b, DT)
		off = maxf(off, absf(b.position.y - spot.y))
	check(off > TuneS.SNAKE_AMP * 0.8, "Snake Shot: weaves off its line (%.0f px)" % off)
	run.snake = false
	run.hang_fire = true
	b = arena.spawn_bullet(spot, Vector2(run.bullet_speed, 0), run.dmg, 4.0, 0)
	_fly(b, TuneS.HANG_AT / run.bullet_speed + 0.2)
	var held: Vector2 = b.position
	_fly(b, 0.5)
	check(b.alive and b.position == held, "Hang Fire: stops and hangs")
	check(absf(held.x - spot.x - TuneS.HANG_AT) < 20.0, "about 200 px out")
	var x1 = foe(held)
	var x2 = foe(held + Vector2(0, 6))
	_fly(b, DT)
	var both: bool = x1.hp < x1.max_hp and x2.hp < x2.max_hp
	check(both and b.alive, "hitting everything that walks into it")
	_fly(b, TuneS.HANG_TIME)
	check(not b.alive, "then is gone")
	run.hang_fire = false
	run.swell = true
	b = arena.spawn_bullet(spot, Vector2(run.bullet_speed, 0), run.dmg, 4.0, 0)
	_fly(b, TuneS.SWELL_DIST * 0.5 / run.bullet_speed)
	var grown: float = 4.0 * (1.0 + b.travelled / TuneS.SWELL_DIST)
	check(b.radius > 5.5 and is_equal_approx(b.radius, grown), "Swell Shot: grows as it flies")
	b.travelled = 5000.0
	_fly(b, DT)
	check(is_equal_approx(b.radius, 8.0), "up to twice its size")
	run.swell = false
	run.slipstream = true
	hero.velocity = Vector2(200, 0)
	hero._shot(Vector2.RIGHT, run.dmg, false, false)
	b = arena.bullets.back()
	check(is_equal_approx(b.vel.x, run.bullet_speed + 200.0), "Slipstream: run with it, faster")
	check(b.range_left > run.shot_range, "and farther")
	hero.velocity = Vector2(-300, 0)
	hero._shot(Vector2.RIGHT, run.dmg, false, false)
	b = arena.bullets.back()
	check(is_equal_approx(b.vel.x, run.bullet_speed), "backing away never slows it")
	check(is_equal_approx(b.range_left, run.shot_range), "nor shortens it")
	hero.velocity = Vector2.ZERO
	run.slipstream = false
	clear_field()


func _test_eggshell(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.eggshell = true
	run.pierce = 2
	foe(spot + Vector2(120, 0))
	foe(spot + Vector2(160, 0))
	var b = arena.spawn_bullet(spot, Vector2(run.bullet_speed, 0), run.dmg, 4.0, run.pierce)
	check(b.pierce_left == 0, "Eggshell: no pierce")
	_fly(b, 0.6)
	check(not b.alive, "shatters on the first enemy")
	var hurt := 0
	for e in arena.enemies:
		hurt += 1 if e.hp < e.max_hp else 0
	check(hurt == 1, "and hits only it")
	run.pierce = 0
	run.eggshell = false


func _test_near_miss(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.near_miss = true
	var e = foe(spot + Vector2(220, 30))
	var fired: int = run.blasts_fired
	var b = arena.spawn_bullet(spot, Vector2(run.bullet_speed, 0), run.dmg, 4.0, 0)
	_fly(b, 0.8)
	check(run.blasts_fired == fired + 1, "Near Miss: a shot passing close bursts once")
	check(e.hp < e.max_hp, "and the burst hurts it")
	clear_field()
	var f = foe(spot + Vector2(220, 0))
	fired = run.blasts_fired
	b = arena.spawn_bullet(spot, Vector2(run.bullet_speed, 0), run.dmg, 4.0, 0)
	_fly(b, 0.8)
	check(run.blasts_fired == fired, "a shot that hits doesn't burst first")
	check(f.hp < f.max_hp, "it just hits")
	run.near_miss = false


func _test_undertow(spot: Vector2) -> void:
	_plain()
	run.undertow = 1
	var e = foe(spot + Vector2(150, 0))
	var near = foe(spot + Vector2(150, 80))
	var elite = foe(spot + Vector2(150, -80))
	elite.is_elite = true
	var far = foe(spot + Vector2(150, 260))
	_dealt(e)
	check(absf(near.position.y - spot.y - 68.0) < 0.5, "Undertow: pulls a near enemy 12 px")
	check(is_equal_approx(elite.position.y, spot.y - 80.0), "not an elite")
	check(is_equal_approx(far.position.y, spot.y + 260.0), "nor one out of reach")
	run.undertow = 0


func _test_wildfire(spot: Vector2) -> void:
	_plain()
	run.wildfire = true
	var e = foe(spot + Vector2(150, 0))
	var near = foe(spot + Vector2(150, 90))
	var ice = foe(spot + Vector2(150, -60))
	ice.status.frozen_t = 2.0
	for i in 4:
		e.status.add_burn(3.0)
	e.take_hit(e.hp + 1.0, false)
	check(not ice.status.burning(), "Wildfire: ice doesn't catch")
	check(not near.status.burning(), "the nearest enemy takes them (the frozen one)")
	clear_field()
	e = foe(spot + Vector2(150, 0))
	near = foe(spot + Vector2(150, 90))
	for i in 4:
		e.status.add_burn(3.0)
	e.take_hit(e.hp + 1.0, false)
	check(near.status.burn_stacks == 4, "a dying enemy passes its burns on")
	run.wildfire = false


func _test_cork(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.cork = true
	var e = foe(spot + Vector2(150, 0), "spitter")
	_dealt(e)
	check(e.status.corked(), "Cork: a hit silences it")
	e.shot_cd = 0.0
	var shots_before: int = arena.enemy_bullets.size()
	e._step_shooting(DT, hero, 0.0)
	check(arena.enemy_bullets.size() == shots_before, "it can't shoot")
	for i in int((TuneS.CORK_TIME + 0.1) / DT):
		e.status.step(DT)
	check(not e.status.corked(), "for 1.5 s")
	_dealt(e)
	check(not e.status.corked(), "then can't be corked for 3 s")
	for i in int(TuneS.CORK_GUARD / DT):
		e.status.step(DT)
	_dealt(e)
	check(e.status.corked(), "and then can again")
	run.cork = false


func _test_grab(spot: Vector2) -> void:
	_plain()
	hero.position = spot
	run.grab_bag = true
	run.projectiles = 3
	var drawn := {}
	var same := true
	for i in 60:
		hero._fire_volley()
		var n: int = arena.bullets.size()
		var vol: Array = arena.bullets.slice(n - 3, n)
		var key := ""
		for b in vol:
			var k := "%d%d%d%d" % [b.pay_burn, b.pay_chill, b.pay_chain, b.pay_blast]
			same = same and (key == "" or key == k)
			key = k
		drawn[key] = true
		for b in vol:
			b.alive = false
		arena._cleanup()
	check(same, "Grab Bag: a volley carries one payload")
	check(drawn.size() == 4, "all four turn up (%d)" % drawn.size())
	check(arena.shots.grab == "", "and it stays with the volley")
	run.projectiles = 1
