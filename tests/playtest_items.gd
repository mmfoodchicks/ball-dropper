extends "res://tests/playtest_shots.gd"
## Item cases for D2b (docs/ITEM_WEB.md section 5): the batch 1b items
## that need a live arena (the rest are in tests/smoke.gd). Split from
## playtest_shots.gd to keep it short; tests/playtest.tscn runs this
## script, which inherits every other case.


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
