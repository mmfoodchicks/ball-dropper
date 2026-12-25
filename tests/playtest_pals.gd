extends "res://tests/playtest_items.gd"
## The companions in a live arena (D2c; docs/ITEM_WEB.md rule 8 and
## section 6). Split from playtest_items.gd to keep it short;
## tests/playtest_batch2.gd extends it.

const DT := 1.0 / 60.0


func _test_shot_sounds() -> void:
	for id: String in Bank.CHARACTERS:
		var takes := {}
		for i in 40:
			var last: int = Sfx._last_take
			Sfx.shoot(id)
			check(Sfx._last_take != last, "%s: a new take each time" % id)
			takes[Sfx._last_take] = Sfx._streams.get("shot_%s_%d" % [id, Sfx._last_take + 1])
		check(takes.size() == Sfx.SHOT_TAKES and not null in takes.values(), "%s: all heard" % id)


func _test_music() -> void:
	var music = Sfx.music
	var hears := func(what: String) -> bool:
		game._process(0.0)
		return music.playing == what
	check(hears.call("fight") and music._want == 0.0, "a wave plays the fight music, at ease")
	run.hp = run.max_hp * 0.5
	check(hears.call("fight") and is_equal_approx(music._want, 0.25), "half health: some tension")
	run.hp = run.max_hp * 0.15
	check(hears.call("fight") and music._want == 1.0, "nearly dead: all of it")
	run.hp = run.max_hp
	check(hears.call("fight") and music._want == 0.0, "healed: at ease again")
	arena._is_boss_wave = true
	check(hears.call("boss") and music._want == 0.0, "the boss has its own music")
	arena._spawn_boss()
	arena.boss.hp = arena.boss.max_hp * 0.3
	check(
		hears.call("boss") and is_equal_approx(music._want, 0.75), "it tightens as the boss falls"
	)
	arena.boss.alive = false
	check(hears.call("boss") and music._want == 0.0, "and lets go when it is dead")
	arena.boss = null
	arena._is_boss_wave = false
	for place: Array in [["upgrade", "calm"], ["dropper", "sieve"], ["title", "calm"]]:
		game.state = place[0]
		check(hears.call(place[1]) and music._want == 0.0, "%s: %s" % place)
	game.state = "combat"
	# Leaving a run, the music comes up to its full level bit by bit.
	Sfx._duck = Sfx.RUN_MUSIC
	Sfx.set_in_run(false)
	var most := 0.0
	for i in 90:
		var was: float = Sfx._duck
		Sfx._process(1.0 / 60.0)
		most = maxf(most, absf(Sfx._duck - was))
	check(Sfx._duck == 1.0 and most < 0.01, "no step in the music's level (%.3f)" % most)
	Sfx.set_in_run(true)
	# The clock turns red in its last quarter, for five seconds at most.
	arena._start_clock(5)
	var last: float = Bank.wave_clock(5, run.wave_count) + Bank.WAVE_CLOCK_LAST
	check(arena.clock_total == last and arena.clock_left == last, "more time before a Sieve")
	arena._start_clock(14)
	check(arena.clock_warn == Bank.WAVE_CLOCK_WARN, "a long clock warns for 5 s")
	arena._start_clock(1)
	check(is_equal_approx(arena.clock_warn, arena.clock_total * 0.25), "wave 1's for a quarter")
	check(arena._tick_at == arena.clock_warn, "and ticks just as long")


func test_pals() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	# Waves get the fight music, the shop and the rest the calm loop.
	_test_music()
	_test_shot_sounds()
	arena.external_stepping = true
	arena.state = "fight"
	arena._spawn_queue.clear()
	clear_field()
	var spot := open_spot()
	hero.position = spot
	reset_traits()
	run.crit_chance = 0.0
	_test_gun(spot)
	_test_ghost(spot)
	_test_fetch(spot)
	_test_medic()
	_test_pup(spot)
	_test_plinko(spot)
	_test_courier(spot)
	_test_overclock(spot)
	_test_shop_cap()
	_none()
	check(arena.pals.bodies.is_empty(), "companions go when the run has none")
	_finished = true


func _none() -> void:
	for f: String in [
		"gun_drones", "ghosts", "fetch_drones", "guard_pups", "plinko_pals", "medic", "courier"
	]:
		run.set(f, 0)
	run.overclock = false
	arena.pals.step(DT)
	clear_field()


func _tick(n: int) -> void:
	## Companions, then shots, n times.
	for i in n:
		arena.shots.begin_step(DT)
		arena.pals.step(DT)
		arena._step_bullets(DT)
		arena._cleanup()


func _pal_shots() -> Array:
	return arena.bullets.filter(func(b) -> bool: return b.alive and b.pal)


func _test_gun(spot: Vector2) -> void:
	_none()
	hero.position = spot
	run.gun_drones = 2
	arena.pals.step(DT)
	check(arena.pals.bodies.size() == 2, "two gun drones")
	var e = foe(spot + Vector2(160, 0))
	var seen: Array = []
	for i in 90:
		_tick(1)
		for b in _pal_shots():
			if not seen.has(b):
				seen.append(b)
	check(seen.size() >= 2, "gun drones fire (%d shots)" % seen.size())
	var b = seen[0] if not seen.is_empty() else null
	check(
		b != null and b.gen == 1 and b.live == 0.0 and b.mode == "straight",
		"a drone's shot: spawned, straight, no live bonus"
	)
	check(b != null and is_equal_approx(b.dmg, run.dmg * TuneS.PAL_SHARE), "at 35% of your damage")
	check(e.hp < e.max_hp, "and it lands")
	# No live bucket at the hit either: Big Game is not added.
	clear_field()
	run.big_game = 0.35
	var elite = foe(spot + Vector2(60, 0))
	elite.is_elite = true
	arena.shots.spawn_pal(spot + Vector2(40, 0), Vector2(300, 0), 10.0, false)
	_tick(5)
	check(is_equal_approx(elite.max_hp - elite.hp, 10.0 * run.elite_dmg_mult), "big game skips it")
	run.big_game = 0.0


func _test_ghost(spot: Vector2) -> void:
	_none()
	hero.position = spot
	run.ghosts = 1
	foe(spot + Vector2(70, 0))
	var far = foe(spot + Vector2(0, 260))
	var phased := false
	for i in 150:
		_tick(1)
		for b in _pal_shots():
			phased = phased or b.phasing
	var g: Dictionary = arena.pals.bodies[0]
	check(g["pos"].distance_to(far.position) < 90.0, "the ghost goes for the farthest enemy")
	check(phased, "and its shots pass through cover")


func _test_fetch(spot: Vector2) -> void:
	_none()
	hero.position = spot
	run.fetch_drones = 1
	arena.pickups.collect_all()
	arena.pickups.scatter(spot + Vector2(220, 0), 30)
	for d: Dictionary in arena.pickups.drops:
		d["age"] = 1.0
	var got := 0
	for i in 400:
		arena.pals.step(DT)
		got += arena.pickups.collect(DT, hero, run.pickup_reach)
		if arena.pickups.remaining == 0:
			break
	check(
		got == 30 and arena.pickups.remaining == 0, "the fetch drone brings the pile in (%d)" % got
	)


func _test_medic() -> void:
	_none()
	run.medic = 1
	arena.frantic = false
	arena._overran = false
	run.hp = run.max_hp * 0.5
	arena.pals._medic_t = 0.0
	for i in int(TuneS.MEDIC_EVERY / DT) + 2:
		arena.pals.step(DT)
	var want: float = run.max_hp * (0.5 + TuneS.MEDIC_HEAL * run.heal_mult)
	check(is_equal_approx(run.hp, want), "the medic heals 3%% (%.1f)" % run.hp)
	var hp: float = run.hp
	arena.frantic = true
	for i in int(TuneS.MEDIC_EVERY / DT) + 2:
		arena.pals.step(DT)
	check(run.hp == hp, "but not in a frenzy")
	arena.frantic = false
	run.hp = run.max_hp


func _test_pup(spot: Vector2) -> void:
	_none()
	hero.position = spot
	hero.iframes = 0.0
	run.guard_pups = 1
	for i in 30:
		arena.pals.step(DT)
	run.hp = run.max_hp
	arena.spawn_enemy_bullet(spot + Vector2(130, 0), Vector2(-200, 0), 10.0)
	check(arena.enemy_bullets.size() == 1, "an enemy shot flies at you")
	_tick(60)
	check(run.hp == run.max_hp, "the guard pup blocks a shot")
	check(arena.pals._pup_t > 0.0, "and rests after it")
	check(
		(
			is_equal_approx(TuneS.pup_every(1), 1.0)
			and is_equal_approx(TuneS.pup_every(2), 0.75)
			and is_equal_approx(TuneS.pup_every(3), 0.6)
		),
		"the pack rests 1.0, 0.75 and 0.6 s with one, two and three pups"
	)
	# Three pups share one rest: two shots at once, only one is eaten.
	run.guard_pups = 3
	arena.pals._pup_t = 0.0
	for i in 30:
		arena.pals.step(DT)
	run.hp = run.max_hp
	hero.iframes = 0.0
	arena.spawn_enemy_bullet(spot + Vector2(130, 0), Vector2(-200, 0), 10.0)
	arena.spawn_enemy_bullet(spot + Vector2(-130, 0), Vector2(200, 0), 10.0)
	_tick(60)
	check(run.hp < run.max_hp, "three pups share one block: the second shot gets through")
	check(arena.pals._pup_t > 0.0 and arena.pals._pup_t <= 0.6, "and the pack rests 0.6 s at most")
	run.hp = run.max_hp
	run.guard_pups = 1
	# The same shot with no pup hits.
	_none()
	hero.iframes = 0.0
	hero._no_dmg_t = 0.0
	arena.spawn_enemy_bullet(spot + Vector2(130, 0), Vector2(-200, 0), 10.0)
	_tick(60)
	check(run.hp < run.max_hp, "with no pup, it hits")
	run.hp = run.max_hp


func _test_plinko(spot: Vector2) -> void:
	_none()
	hero.position = spot
	run.plinko_pals = 1
	run.burn = 1
	var ring: Array = []
	for k in 8:
		ring.append(foe(spot + Vector2.from_angle(TAU * k / 8.0) * 90.0))
	_tick(600)
	var dealt := 0.0
	var burning := false
	for e in ring:
		dealt += e.max_hp - e.hp
		burning = burning or e.status.burning()
	check(dealt > 0.0, "plinko pal hits enemies (%.0f)" % dealt)
	check(not burning, "with plain hits: no payloads")
	var hit: float = run.dmg * TuneS.PLINKO_SHARE
	var whole: float = dealt / hit
	check(absf(whole - roundf(whole)) < 0.01, "each at 45% of your damage")
	run.burn = 0
	var b: Dictionary = arena.pals.bodies[0]
	# Off cover it may fly past its leash; at PLINKO_HOME of them it turns home.
	var off: float = b["pos"].distance_to(hero.position)
	var most: float = TuneS.PLINKO_LEASH * TuneS.PLINKO_HOME + 20.0
	check(off < most, "it stays near you (%.0f px)" % off)
	# Knocked far off, it paths home round cover.
	var far: float = TuneS.PLINKO_LEASH * (TuneS.PLINKO_HOME + 1.0)
	b["pos"] = arena.terrain.free_point(hero.position + Vector2(far, 0), TuneS.PLINKO_R)
	b["free"] = TuneS.PLINKO_FREE
	arena.pals.step(DT)
	check(b["home"], "far off, it heads home")
	var back := false
	for i in 300:
		arena.pals.step(DT)
		if b["pos"].distance_to(hero.position) < TuneS.PLINKO_LEASH:
			back = true
			break
	check(back, "far off, it comes back to you")


func _test_courier(spot: Vector2) -> void:
	_none()
	hero.position = spot
	run.courier = 1
	run.parcels = {}
	Pool.recompute(run)
	arena.pals.send_courier()
	var stat: String = arena.pals.courier.get("stat", "")
	for i in 300:
		arena.pals.step(DT)
		if not arena.pals.parcels.is_empty():
			break
	check(arena.pals.parcels.size() == 1, "the courier drops a parcel")
	var before: float = float(run.get(stat))
	var p: Dictionary = arena.pals.parcels[0]
	hero.position = p["pos"]
	arena.pals.step(DT)
	check(is_equal_approx(float(run.parcels.get(stat, 0.0)), 0.025), "walk over it: +2.5%")
	check(float(run.get(stat)) > before, "%s goes up" % stat)
	# Each stat stops at +10%; with all four there, the courier brings none.
	for s: String in TuneS.PARCEL_STATS:
		run.parcels[s] = TuneS.PARCEL_MAX
	arena.pals.courier = {}
	arena.pals.send_courier()
	check(arena.pals.courier.is_empty(), "nothing left to bring, no courier")
	arena.pals.parcels.append({"pos": spot + Vector2(100, 0), "stat": "dmg", "age": 0.0})
	arena.pals.end_wave()
	check(arena.pals.parcels.is_empty(), "parcels go when the wave ends")
	run.parcels = {}
	Pool.recompute(run)
	hero.position = spot


func _test_overclock(spot: Vector2) -> void:
	_none()
	hero.position = spot
	run.gun_drones = 1
	arena.pals.step(DT)
	var g: Dictionary = arena.pals.bodies[0]
	g["t"] = 1.0
	run.overclock = true
	for i in 30:
		arena.pals.step(DT)
	check(absf(float(g["t"]) - (1.0 - 0.5 * TuneS.OVERCLOCK)) < 0.02, "overclock: 40% faster")
	run.overclock = false


func _test_shop_cap() -> void:
	## Buying a body can't leave a second body card on show past the cap
	## (second reviewer: the shop checked only the price).
	_none()
	for id: String in ["gun_drone", "gun_drone", "ghost", "ghost", "fetch_drone"]:
		Pool.apply(run, id)
	check(run.pal_bodies() == 5, "five bodies")
	var bodies := ["gun_drone", "ghost", "fetch_drone", "guard_pup", "plinko_pal"]
	game.state = "upgrade"
	game.current_offer = [Pool.find("guard_pup"), Pool.find("plinko_pal"), Pool.find("whetstone")]
	run.balls = 100000
	game._on_upgrade_chosen("guard_pup")
	check(run.pal_bodies() == 6, "the sixth body")
	var still := 0
	for def: Dictionary in game.current_offer:
		still += 1 if str(def["id"]) in bodies else 0
	check(still == 0, "no body card left on show past the cap")
	var before: int = run.pal_bodies()
	# Put the card back on show, so the buy guard itself is what refuses it.
	game.current_offer.append(Pool.find("plinko_pal"))
	game._on_upgrade_chosen("plinko_pal")
	check(run.pal_bodies() == before, "and none can be bought")
	game.screens.hide_all()
	game.state = "combat"
	run.picked_upgrades.clear()
	Pool.recompute(run)
