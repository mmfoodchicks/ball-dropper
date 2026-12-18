extends "res://tests/playtest_shots.gd"
## Item cases for D2b (docs/ITEM_WEB.md section 5): the batch 1b items
## that need a live arena (the rest are in tests/smoke.gd). Split from
## playtest_shots.gd to keep it short; tests/playtest.tscn runs this
## script, which inherits every other case.

const TuneS := preload("res://src/item_tuning.gd")


func test_items() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.state = "fight"
	for e in arena.enemies:
		e.alive = false
	arena._spawn_queue.clear()
	arena._cleanup()
	var spot := open_spot()
	hero.position = spot
	hero._aim = Vector2.RIGHT
	reset_traits()
	_test_body()
	_test_hits(spot)
	_test_reach(spot)
	_test_live(spot)
	_test_clock(spot)
	_test_gate(spot)
	await _test_sieve()
	_finished = true


func _hurt(amount: float, shot := false) -> float:
	## What one hit takes off, from full health with no safe time left.
	run.hp = run.max_hp
	hero.iframes = 0.0
	hero._no_dmg_t = 0.0
	hero.take_damage(amount, false, shot)
	return run.max_hp - run.hp


func _test_body() -> void:
	var plain: float = 10.0 * run.dmg_taken_mult * run.area_dmg_mult
	hero.moving = false
	check(is_equal_approx(_hurt(10.0), plain), "a plain hit (%.2f)" % plain)
	# Close Shave: a miss costs nothing and gives the usual safe beat.
	run.dodge = 1.0
	check(_hurt(10.0) == 0.0, "close shave: the hit misses")
	check(hero.iframes >= Bank.HERO_IFRAMES - 0.01, "and a miss is as safe as a hit")
	run.dodge = 0.0
	# Dig In counts only while standing still; Padded Coat only for shots.
	run.still_taken_mult = 0.7
	check(is_equal_approx(_hurt(10.0), plain * 0.7), "dig in: standing still takes 30% less")
	hero.moving = true
	check(is_equal_approx(_hurt(10.0), plain), "dig in: moving takes it all")
	run.shot_taken_mult = 0.6
	check(is_equal_approx(_hurt(10.0), plain), "padded coat: a touch is not a shot")
	check(is_equal_approx(_hurt(10.0, true), plain * 0.6), "padded coat: a shot takes 40% less")
	# A real enemy bullet says it is a shot.
	run.hp = run.max_hp
	hero.iframes = 0.0
	arena.spawn_enemy_bullet(hero.position - Vector2(30, 0), Vector2.RIGHT * 300, 10.0)
	var sent: float = arena.enemy_bullets.back().dmg
	for i in 10:
		fly(1)
	check(
		is_equal_approx(run.max_hp - run.hp, sent * run.dmg_taken_mult * 0.6 * run.area_dmg_mult),
		"an enemy bullet counts as a shot"
	)
	# Reductions multiply, then stop at the floor.
	hero.moving = false
	run.dmg_taken_mult = 0.5
	check(
		is_equal_approx(_hurt(10.0, true), 10.0 * Bank.DMG_TAKEN_FLOOR * run.area_dmg_mult),
		"stacked reductions stop at the floor"
	)
	run.dmg_taken_mult = 1.0
	run.still_taken_mult = 1.0
	run.shot_taken_mult = 1.0
	hero.moving = false
	# Thick Skin: a longer safe beat after a hit.
	run.iframe_bonus = 0.5
	_hurt(10.0)
	check(is_equal_approx(hero.iframes, Bank.HERO_IFRAMES + 0.5), "thick skin: +0.5 s safe")
	run.iframe_bonus = 0.0
	hero.iframes = 0.0
	# Poultice: every heal goes through one function.
	run.heal_mult = 1.3
	run.hp = 50.0
	check(is_equal_approx(run.heal(10.0), 13.0), "poultice: heals 30% more")
	run.hp = run.max_hp - 2.0
	check(is_equal_approx(run.heal(10.0), 2.0), "and never past max health")
	run.hp = 50.0
	run.regen = 1.0
	hero.step(1.0, Vector2.ZERO, Vector2.ZERO)
	check(is_equal_approx(run.hp, 51.3), "regen heals through it too (%.2f)" % run.hp)
	run.regen = 0.0
	run.heal_mult = 1.0
	run.hp = run.max_hp


func _test_hits(spot: Vector2) -> void:
	# Big Game: the live bonus against elites and the boss, read at the hit.
	var grunt = foe(spot + Vector2(200, 0))
	var elite = foe(spot + Vector2(200, 80))
	elite.is_elite = true
	run.elite_dmg_mult = 1.0
	run.big_game = 0.35
	for target in [grunt, elite]:
		arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10.0, 4, 0)
		var b = arena.bullets.back()
		var before: float = target.hp
		arena.shots.hit(b, target)
		var want := 13.5 if target == elite else 10.0
		check(
			is_equal_approx(before - target.hp, want),
			(
				"big game: %.1f to %s"
				% [before - target.hp, "an elite" if target == elite else "a grunt"]
			)
		)
	run.big_game = 0.0
	clear_field()
	# Loaded Dice: with a 50% crit chance, about 75% of rolls crit.
	run.crit_chance = 0.5
	run.crit_reroll = true
	var crits := 0
	for i in 4000:
		crits += 1 if arena.shots.roll_crit() else 0
	check(absf(crits / 4000.0 - 0.75) < 0.03, "loaded dice: 50%% becomes 75%% (%d)" % crits)
	run.crit_reroll = false
	run.crit_chance = 0.0
	# Copper Wire: arcs reach farther and jump once more.
	var src = foe(spot + Vector2(150, 0))
	var near1 = foe(spot + Vector2(150, 100))
	var near2 = foe(spot + Vector2(150, -100))
	var far1 = foe(spot + Vector2(150 + 170, 0))
	arena.shots.begin_step(1.0)
	arena.shots._chain(src, 10.0, 1)
	var hit_plain := 0
	for e in [near1, near2, far1]:
		hit_plain += 1 if e.hp < e.max_hp else 0
	check(hit_plain == 1, "one plain arc jumps once (%d)" % hit_plain)
	for e in [near1, near2, far1]:
		e.hp = e.max_hp
	run.chain_reach = Bank.CHAIN_REACH * 1.6
	run.chain_extra = 1
	arena.shots.begin_step(1.0)
	arena.shots._chain(src, 10.0, 1)
	var hit_wired := 0
	for e in [near1, near2, far1]:
		hit_wired += 1 if e.hp < e.max_hp else 0
	check(hit_wired == 2, "copper wire: one more jump (%d)" % hit_wired)
	near1.hp = near1.max_hp
	near2.hp = near2.max_hp
	far1.hp = far1.max_hp
	near1.alive = false
	near2.alive = false
	arena.shots.begin_step(1.0)
	arena.shots._chain(src, 10.0, 1)
	check(far1.hp < far1.max_hp, "copper wire: and 60% farther")
	run.chain_reach = Bank.CHAIN_REACH
	run.chain_extra = 0
	clear_field()
	# Deep Freeze: a freeze lasts twice as long.
	var cold = foe(spot + Vector2(150, 0))
	run.freeze_mult = 2.0
	arena.shots._statuses(cold, 10.0, false, 0, Bank.CHILL_FREEZE_AT)
	check(
		is_equal_approx(cold.status.frozen_t, Bank.FREEZE_TIME * 2.0),
		"deep freeze: %.1f s" % cold.status.frozen_t
	)
	run.freeze_mult = 1.0
	clear_field()


func _test_reach(spot: Vector2) -> void:
	# Tunnel Vision: the aim reach is one run stat, read by the hero's aim,
	# the nearest-enemy search and Wild Eye's pick.
	var mid = foe(spot + Vector2(280, 0))
	check(arena.nearest_enemy(spot) == mid, "plain aim reaches 280 px")
	check(arena.random_target(spot, 0.0) == mid, "and so does wild eye's pick")
	run.aim_reach = 260.0
	check(arena.nearest_enemy(spot) == null, "tunnel vision: not past 260 px")
	check(arena.random_target(spot, 0.0) == null, "nor for wild eye")
	var close = foe(spot + Vector2(200, 0))
	check(arena.nearest_enemy(spot) == close, "but inside it, as before")
	run.aim_reach = Bank.AIM_REACH
	clear_field()
	# Scoop: farther pickups (Deep Pockets is in tests/smoke.gd).
	arena.pickups.drops.clear()
	arena.pickups.drops.append({"from": spot, "pos": spot + Vector2(60, 0), "age": 1.0, "value": 7})
	arena.pickups.remaining = 7
	check(arena.pickups.collect(0.0, hero) == 0, "a ball 60 px away stays put")
	check(arena.pickups.collect(0.0, hero, 1.5) == 7, "scoop: picked up at 60 px")


func _test_live(spot: Vector2) -> void:
	## The D2b-ii live bonuses, read when a shot is fired.
	clear_field()
	hero.position = spot
	hero.moving = false
	check(is_zero_approx(hero.live_bonus()), "a plain hero has no live bonus")
	# Crowd Surfer: +3% for every enemy on the field, up to +60%.
	run.crowd_surfer = true
	for i in 5:
		foe(spot + Vector2(200, -100 + i * 40))
	check(is_equal_approx(hero.live_bonus(), 0.15), "crowd surfer: five enemies, +15%")
	for i in 20:
		foe(spot + Vector2(-200, -200 + i * 20))
	check(is_equal_approx(hero.live_bonus(), 0.6), "crowd surfer: never past +60%")
	run.crowd_surfer = false
	clear_field()
	# Red Line: nothing early, rising to +60% in the last fifth, +60% in a
	# frenzy, nothing with no clock (the boss).
	run.red_line = true
	var total: float = arena.clock_total
	var left: float = arena.clock_left
	arena.clock_total = 40.0
	arena.clock_left = 40.0
	check(is_zero_approx(hero.live_bonus()), "red line: nothing with the clock full")
	arena.clock_left = 16.0
	check(is_equal_approx(hero.live_bonus(), 0.3), "red line: +30% with 40% left")
	arena.clock_left = 4.0
	check(is_equal_approx(hero.live_bonus(), 0.6), "red line: +60% in the last fifth")
	arena.spawn_bullet(spot, Vector2.RIGHT * 545, 10.0, 4, 0)
	check(is_equal_approx(arena.bullets.back().live, 0.6), "red line: a shot keeps it as fired")
	arena.clock_left = 40.0
	arena.frantic = true
	check(is_equal_approx(hero.live_bonus(), 0.6), "red line: +60% in a frenzy")
	arena.frantic = false
	arena.clock_total = 0.0
	check(is_zero_approx(hero.live_bonus()), "red line: nothing without a clock")
	arena.clock_total = total
	arena.clock_left = left
	run.red_line = false
	clear_field()
	# Ball Feed: while firing, 2 balls a second from the next Sieve's throw
	# (never the balls already thrown once): +50% while it has any.
	run.ball_feed = true
	run.balls = 10
	run.banked = 6
	var spent: int = run.balls_spent
	check(is_equal_approx(hero.live_bonus(), 0.5), "ball feed: +50% with balls to eat")
	for i in 60:
		hero.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
	check(run.balls == 10, "ball feed: nothing eaten without a target to fire at")
	foe(spot + Vector2(150, 0))
	for i in 180:
		hero.step(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO)
	check(run.balls == 6 and run.sieve_throw() == 0, "ball feed: eats the throw, not the bank")
	check(run.balls_spent == spent + 4, "and what it ate still counts as earned")
	check(is_zero_approx(hero.live_bonus()), "ball feed: no bonus with nothing to eat")
	run.ball_feed = false
	run.balls = 0
	run.banked = 0
	# Hot Barrel: firing at a target heats it to +30% over 15 s; with no
	# target it cools in 3 s. The shop shows the cold rate.
	run.hot_barrel = true
	hero.heat = 0.0
	var cold: float = hero.fire_rate()
	for i in 60:
		hero.step(0.25, Vector2.ZERO, Vector2.ZERO)
	check(is_equal_approx(hero.heat, 1.0), "hot barrel: hot after 15 s")
	check(is_equal_approx(hero.fire_rate(), cold * 1.3), "hot barrel: +30% fire rate")
	check(is_equal_approx(TuneS.fire_rate(run), cold), "the shop's rate is the cold barrel")
	clear_field()
	for i in 6:
		hero.step(0.25, Vector2.ZERO, Vector2.ZERO)
	check(is_equal_approx(hero.heat, 0.5), "hot barrel: half cooled after 1.5 s")
	for i in 6:
		hero.step(0.25, Vector2.ZERO, Vector2.ZERO)
	check(is_zero_approx(hero.heat), "hot barrel: cold after 3 s")
	run.hot_barrel = false
	clear_field()


func _test_clock(spot: Vector2) -> void:
	## Borrowed Time and Gatekeeper's Oath in the arena.
	clear_field()
	run.borrowed_time = true
	var total: float = arena.clock_total
	var left: float = arena.clock_left
	arena.clock_total = 30.0
	arena.clock_left = 10.0
	var kills: int = run.kills
	var a = foe(spot + Vector2(150, 0))
	a.alive = false
	arena.on_enemy_died(a)
	check(is_equal_approx(arena.clock_left, 10.3), "borrowed time: a kill adds 0.3 s")
	arena.clock_left = 29.9
	var b = foe(spot + Vector2(150, 40))
	b.alive = false
	arena.on_enemy_died(b)
	check(is_equal_approx(arena.clock_left, 30.0), "borrowed time: never past the clock's start")
	var twin = foe(spot + Vector2(150, 80))
	twin.copy = true
	twin.alive = false
	arena.clock_left = 10.0
	arena.on_enemy_died(twin)
	check(arena.clock_left == 10.0 and run.kills == kills + 2, "a doubled enemy buys no time")
	clear_field()
	# An overrun brings one more elite with Borrowed Time, and costs the
	# oath a stored ×2 gate.
	var w0: int = arena.wave
	for owed in [false, true]:
		run.borrowed_time = owed
		run.oath_keeper = true
		run.oath = 1
		clear_field()
		arena._spawn_queue.clear()
		arena.wave = w0
		run.wave = w0
		arena._overrun()
		var j := w0 + 1
		var want := Bank.peon_count(j) + Bank.elite_count(j, run.wave_count) + (1 if owed else 0)
		var got: int = arena._spawn_queue.size() + arena.enemies.size()
		check(
			got == want,
			(
				"an overrun brings %d enemies (%d)%s"
				% [want, got, " with borrowed time" if owed else ""]
			)
		)
		check(run.oath == 0, "the oath loses its ×2 gate to the overrun")
	arena._spawn_queue.clear()
	clear_field()
	arena.wave = w0
	run.wave = w0
	run.borrowed_time = false
	# A wave cleared in time keeps the oath; one that overran does not.
	run.oath = 0
	arena.frantic = false
	arena._overran = false
	arena.state = "fight"
	arena._check_cleared()
	check(run.oath == 1, "oath: a clear in time stores a ×2 gate")
	arena._overran = true
	arena.state = "fight"
	arena._check_cleared()
	check(run.oath == 1, "oath: a wave that overran stores nothing")
	# Frenzy is running out of time too: the stored ×2 goes (second reviewer).
	arena.state = "fight"
	arena._overran = false
	arena._go_frantic()
	check(run.oath == 0, "oath: a wave that turned frantic loses the ×2 gate")
	arena._go_frantic()
	check(run.oath == -1, "oath: and a second frenzy adds a −30 gate")
	arena.frantic = false
	run.oath = 0
	arena._overran = false
	arena.state = "fight"
	arena.clock_total = total
	arena.clock_left = left
	run.oath_keeper = false
	run.oath = 0


func _test_gate(spot: Vector2) -> void:
	## The Doubling Gate floats 80 px ahead of the hero's movement and
	## doubles what crosses it, once.
	clear_field()
	run.doubling_gate = true
	hero.position = spot
	hero.last_move = Vector2.RIGHT
	hero.moving = true
	for i in 30:
		arena.step_gate(1.0 / 60.0)
	var gate = arena.gate
	check(gate != null and gate.shown == 1.0, "the gate shows while moving")
	check(gate.centre.is_equal_approx(spot + Vector2(80, 0)), "80 px ahead of the hero")
	# A shot through it becomes two, turned a little apart.
	arena.spawn_bullet(spot + Vector2(10, 0), Vector2.RIGHT * 545, 10.0, 4, 0)
	for i in 20:
		fly(1)
		arena.step_gate(1.0 / 60.0)
	check(arena.bullets.size() == 2, "a shot through the gate doubles (%d)" % arena.bullets.size())
	if arena.bullets.size() == 2:
		var b0 = arena.bullets[0]
		var b1 = arena.bullets[1]
		check(b0.doubled and b1.doubled, "both carry the doubled mark")
		check(absf(b0.vel.angle_to(b1.vel)) > 0.2, "and fly a little apart")
	for i in 40:
		fly(1)
		arena.step_gate(1.0 / 60.0)
	check(arena.bullets.size() <= 2, "a doubled shot never doubles again")
	clear_field()
	# Standing still, it fades and doubles nothing.
	hero.moving = false
	for i in 30:
		arena.step_gate(1.0 / 60.0)
	check(gate.shown == 0.0, "the gate fades while standing still")
	arena.spawn_bullet(spot + Vector2(10, 0), Vector2.RIGHT * 545, 10.0, 4, 0)
	for i in 20:
		fly(1)
		arena.step_gate(1.0 / 60.0)
	check(arena.bullets.size() == 1, "a faded gate doubles nothing")
	clear_field()
	hero.moving = true
	for i in 30:
		arena.step_gate(1.0 / 60.0)
	# A regular enemy walking through it gets a twin that drops nothing.
	var grunt = foe(spot + Vector2(110, 0))
	for i in 30:
		grunt.position.x -= 2.0
		arena.step_gate(1.0 / 60.0)
	check(arena.enemies.size() == 2, "an enemy through the gate doubles")
	if arena.enemies.size() == 2:
		var twin = arena.enemies[1]
		check(twin.copy and twin.doubled and not grunt.copy, "the twin is marked a copy")
		check(grunt.doubled, "and the original never doubles again")
		check(is_equal_approx(twin.spawn_t, TuneS.GATE_SPAWN_IN), "the twin fades in first")
		check(twin.hp == grunt.hp, "as hurt as the original")
		var kills: int = run.kills
		twin.alive = false
		arena.on_enemy_died(twin)
		check(run.kills == kills, "a twin gives no kill credit")
	clear_field()
	# Elites never double.
	var elite = foe(spot + Vector2(110, 0))
	elite.is_elite = true
	for i in 30:
		elite.position.x -= 2.0
		arena.step_gate(1.0 / 60.0)
	check(arena.enemies.size() == 1, "an elite never doubles")
	clear_field()
	# Enemy shots double too.
	arena.spawn_enemy_bullet(spot + Vector2(130, 0), Vector2.LEFT * 300, 5.0)
	var doubled := false
	for i in 20:
		fly(1)
		arena.step_gate(1.0 / 60.0)
		if arena.enemy_bullets.size() == 2:
			doubled = true
			break
	check(doubled, "an enemy shot through the gate doubles")
	for eb in arena.enemy_bullets:
		eb.alive = false
	arena._cleanup()
	run.doubling_gate = false
	hero.moving = false
	clear_field()


func _test_sieve() -> void:
	## Gatekeeper's gates reach the board; Ball Bank pays as a Sieve opens;
	## a throw of zero (Ball Feed ate it) skips the board and still opens the
	## shop (Fable).
	var d = preload("res://src/dropper/dropper.gd").new()
	d.external_stepping = true
	d.run = run
	run.oath = 1
	add_child(d)
	var sworn := 0
	for gate: Dictionary in d.board["gates"]:
		sworn += 1 if gate["oath"] else 0
	check(sworn >= 1 and run.oath == 0, "the oath's ×2 gates are on the board (%d)" % sworn)
	d.queue_free()
	run.bank_rate = 0.1
	run.balls = 400
	run.banked = 400
	run.oath = 1
	game._on_dropper_ready(run.wave)
	await settle()
	check(game.dropper == null, "a throw of zero skips the board")
	check(game.state == "upgrade", "and the shop still opens")
	check(run.balls == 440, "ball bank: 10%% on the 400 kept back (%d)" % run.balls)
	check(run.oath == 0, "the oath's gates went with the skipped board")
	run.bank_rate = 0.0
