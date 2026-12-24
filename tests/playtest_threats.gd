extends "res://tests/playtest_d4b3.gd"
## The F4 threats in a live fight (docs/THREATS_PLAN.md sections 2, 3 and
## 5): elite powers, the four new enemies and corrupted waves.

const DirectorS := preload("res://src/combat/director.gd")

var _spot := Vector2.ZERO


func test_threats() -> void:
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
	_spot = open_spot()
	_test_armoured()
	_test_regenerating()
	_test_vampiric()
	_test_hasted()
	_test_volatile()
	_test_molten()
	_test_pay()
	_test_splitter()
	_test_magnet()
	_test_mimic_hidden()
	_test_mimic_bites()
	_test_thief_steals()
	_test_thief_leaves()
	_test_frenzy_ends()
	_test_extras_alone()
	_test_casting()
	_test_limits()
	_test_corrupt()
	_test_looks()
	_finished = true


# ---------------------------------------------------------------- helpers


func _quiet(ring := 6, wave := 7) -> void:
	## An empty field, a plain hero in the open and the threats of `ring`.
	clear_field()
	reset_traits()
	arena.hostile.fade()
	arena.pickups.drops.clear()
	arena.pickups.remaining = 0
	arena.state = "fight"
	arena._spawn_queue.clear()
	arena.frantic = false
	arena.wave = wave
	run.wave = wave
	run.threat_ring = ring
	arena.director.setup(arena)
	arena.director.thief_wave = 0
	arena.director.corrupt_wave = 0
	arena.director.corrupt = false
	hero.position = _spot
	hero.iframes = 0.0
	hero.blocks = 0
	hero.by_hand = false
	hero.moving = false
	hero._scorch_t = 0.0
	run.max_hp = 1000.0
	run.hp = 1000.0
	run.area_dmg_mult = 1.0
	run.dmg_taken_mult = 1.0
	run.dodge = 0.0
	run.balls = 0
	run.banked = 0


func _put(kind: String, off: Vector2, powers: Array = []):
	var e = arena._spawn_enemy(kind, _spot + off)
	e.position = _spot + off
	e.spawn_t = 0.0
	e.give_powers(powers)
	return e


func _go(e, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		if e.alive:
			e.step(DT)


func _burnt(seconds: float) -> float:
	## What standing here costs over `seconds` of hostile ground.
	var hp: float = run.hp
	for i in roundi(seconds * 60.0):
		arena.hostile.step(DT)
	return hp - run.hp


func _alive(kind: String) -> Array:
	return arena.enemies.filter(func(e) -> bool: return e.alive and e.kind == kind)


func _on_ground() -> int:
	var total := 0
	for d: Dictionary in arena.pickups.drops:
		total += int(d["value"])
	return total


# ---------------------------------------------------------------- powers


func _test_armoured() -> void:
	_quiet()
	var e = _put("crusher", Vector2(120, 0), ["armoured"])
	var full: float = e.hp
	for i in ThreatsS.PLATES:
		e.take_hit(1.0, false)
	check(e.hp == full and e.powers.plates == 0, "each light hit breaks one plate, no more")
	e.take_hit(1.0, false)
	check(e.hp == full - 1.0, "without plates it is hurt as usual")
	e = _put("crusher", Vector2(120, 0), ["armoured"])
	e.take_hit(e.max_hp * ThreatsS.PLATE_HEAVY, false)
	check(e.powers.plates == ThreatsS.PLATES - 2, "a heavy hit breaks two")
	e.take_dot(3.0)
	check(e.hp == e.max_hp - 3.0, "a burn goes through the plates")
	check(arena.nearest_enemy(_spot) != null, "auto-aim still finds an armoured elite")


func _test_regenerating() -> void:
	_quiet()
	var e = _put("crusher", Vector2(260, 0), ["regenerating"])
	e.take_hit(e.max_hp * 0.5, false)
	var hurt: float = e.hp
	_go(e, ThreatsS.REGEN_AFTER - 0.1)
	check(e.hp == hurt, "no healing at once")
	_go(e, 1.1)
	var gain: float = (e.hp - hurt) / e.max_hp
	check(absf(gain - ThreatsS.REGEN_RATE) < 0.01, "left alone it heals (%.3f in a second)" % gain)
	e.take_hit(1.0, false)
	check(not e.powers.healing, "a hit stops it")
	e.take_dot(1.0)
	hurt = e.hp
	_go(e, ThreatsS.REGEN_AFTER - 0.1)
	check(e.hp == hurt, "a burn holds it off too")
	_go(e, 60.0)
	check(e.hp <= e.max_hp, "never past full health")


func _test_vampiric() -> void:
	_quiet()
	var e = _put("crusher", Vector2(8, 0), ["vampiric"])
	e.hp = e.max_hp * 0.5
	e._try_contact(hero)
	check(
		is_equal_approx(e.hp, e.max_hp * (0.5 + ThreatsS.VAMP_HEAL)), "a touch that lands feeds it"
	)
	var fed: float = e.hp
	hero.iframes = 0.0
	e.contact_cd = 0.0
	e._try_contact(hero)
	check(e.hp == fed, "but not twice in a row")
	e.powers.step(ThreatsS.VAMP_EVERY)
	hero.iframes = 0.0
	run.pocket_shield = true
	hero.blocks = 1
	e.contact_cd = 0.0
	e._try_contact(hero)
	check(e.hp == fed and hero.blocks == 0, "a blocked touch feeds nothing")
	run.pocket_shield = false


func _test_hasted() -> void:
	_quiet()
	run.max_hp = 100000.0
	run.hp = 100000.0
	var slowest := INF
	for id: String in Bank.CHARACTERS:
		slowest = minf(slowest, float(Bank.CHARACTERS[id]["speed"]))
	check(ThreatsS.HASTE_TOP < slowest, "a sprint is slower than the slowest hero")
	check(ThreatsS.THIEF_TOP < slowest, "and so is the Ball Thief")
	var e = _put("forgemaster", Vector2(260, 0), ["hasted"])
	var top := 0.0
	var calm := INF
	for i in 60 * 6:
		var from: Vector2 = e.position
		hero.position = e.position + Vector2(-260, 0)
		e.step(DT)
		var pace: float = e.position.distance_to(from) / DT
		if e.powers.sprinting():
			top = maxf(top, pace)
		else:
			calm = minf(calm, pace)
	check(top > calm * 1.5, "it sprints now and then (%.0f, else %.0f)" % [top, calm])
	check(top <= ThreatsS.HASTE_TOP + 1.0, "never past its top speed (%.0f)" % top)
	# Far off, a chase is already quick: the sprint must not stack on it.
	hero.position = _spot
	e.position = _spot + Vector2(-420, 0)
	e.powers.haste_t = ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME
	var before: Vector2 = e.position
	e.step(DT)
	var far: float = e.position.distance_to(before) / DT
	check(far <= maxf(ThreatsS.HASTE_TOP, 135.0 * 1.6) + 1.0, "nor from far off (%.0f)" % far)
	# A charge keeps its own speed.
	var c = _put("crusher", Vector2(150, 0), ["hasted"])
	c.charge_state = "charge"
	c.charge_t = 0.5
	c.charge_dir = Vector2.UP
	c.powers.haste_t = ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME
	before = c.position
	c.step(DT)
	check(
		absf(c.position.distance_to(before) - 380.0 * arena.enemy_speed_mult() * DT) < 0.5,
		"a charge is not sped up"
	)
	# A shooter's clock runs with the sprint.
	var s = _put("spitter", Vector2(200, 0), ["hasted"])
	s.shot_cd = 1.0
	s.powers.haste_t = 0.0
	s.step(DT)
	var slow: float = 1.0 - s.shot_cd
	s.shot_cd = 1.0
	s.powers.haste_t = ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME
	s.step(DT)
	check(1.0 - s.shot_cd > slow * 2.0, "a Hasted Spitter fires faster in its sprint")


func _test_volatile() -> void:
	_quiet()
	var e = _put("crusher", Vector2(40, 0), ["volatile"])
	e.take_hit(1e9, false)
	check(arena.hostile.charges.size() == 1, "a Volatile elite leaves a charge")
	var hp: float = run.hp
	for i in roundi((ThreatsS.VOLATILE_FUSE - 0.05) * 60.0):
		arena.hostile.step(DT)
	check(run.hp == hp, "the charge waits out its fuse")
	for i in 10:
		arena.hostile.step(DT)
	check(run.hp < hp and arena.hostile.charges.is_empty(), "then it goes off")
	check(run.hurt_by.get("volatile blast", 0.0) > 0.0, "and the run log knows by what")
	hp = run.hp
	hero.iframes = 0.0
	arena.hostile.add_charge(_spot + Vector2(ThreatsS.VOLATILE_R + 2.0, 0))
	for i in 80:
		arena.hostile.step(DT)
	check(run.hp == hp, "outside its ring nothing happens")
	arena.hostile.add_charge(_spot)
	arena.hostile.fade()
	for i in 80:
		arena.hostile.step(DT)
	check(run.hp == hp, "a cleared wave leaves no charge behind")


func _test_molten() -> void:
	_quiet()
	var e = _put("crusher", Vector2(290, 0), ["molten"])
	e.charge_cd = 99.0
	_go(e, 3.0)
	check(arena.hostile.patches.size() >= 2, "a Molten elite leaves a trail")
	arena.hostile.fade()
	arena.hostile.add_patch(_spot)
	check(_burnt(ThreatsS.MOLTEN_WARM - 0.05) == 0.0, "a patch warms up first")
	arena.hostile.fade()
	arena.hostile.add_patch(_spot)
	arena.hostile.patches[0]["age"] = ThreatsS.MOLTEN_WARM
	run.wave_damage = 0.0
	check(_burnt(ThreatsS.GROUND_GRACE - 0.03) == 0.0, "a graze costs nothing")
	hero.position = _spot + Vector2(80, 0)
	arena.hostile.step(DT)
	hero.position = _spot
	check(_burnt(ThreatsS.GROUND_GRACE - 0.03) == 0.0, "stepping out starts the grace again")
	check(run.wave_damage == 0.0, "so a graze keeps a clean wave clean")
	var one := _burnt(0.5)
	check(absf(one - ThreatsS.MOLTEN_DPS * 0.5) < 1.0, "standing in it burns (%.1f)" % one)
	for i in 3:
		arena.hostile.add_patch(_spot)
		arena.hostile.patches[-1]["age"] = ThreatsS.MOLTEN_WARM
	var many := _burnt(0.5)
	check(absf(many - one) < 1.0, "four patches burn like one (%.1f)" % many)
	hero.iframes = 1.0
	check(_burnt(0.2) > 0.0, "safe beats don't stop a burn")
	hero.iframes = 0.0
	_burnt(ThreatsS.MOLTEN_LIFE + 0.5)
	check(arena.hostile.patches.is_empty(), "the trail goes out")
	for i in ThreatsS.PATCH_CAP + 9:
		arena.hostile.add_patch(_spot + Vector2(200, 0))
	check(arena.hostile.patches.size() == ThreatsS.PATCH_CAP, "with a limit on patches")


func _test_pay() -> void:
	_quiet()
	var plain: int = _put("crusher", Vector2(120, 0)).ball_drop
	var one: int = _put("crusher", Vector2(120, 0), ["molten"]).ball_drop
	var three = _put("crusher", Vector2(120, 0), ["armoured", "volatile", "hasted"])
	check(one == roundi(plain * 1.15), "a power pays 15%% more (%d for %d)" % [one, plain])
	check(three.ball_drop == roundi(plain * 1.45), "three pay not quite half more")
	check(three.radius > float(three.def["radius"]), "and it stands out by size")
	var splits: int = _put("splitter", Vector2(120, 0)).ball_drop
	check(splits == roundi(plain * ThreatsS.SPLITTER_PAY), "a Splitter pays more (%d)" % splits)


# ---------------------------------------------------------------- Splitter


func _test_splitter() -> void:
	_quiet()
	var e = _put("splitter", Vector2(120, 0))
	e.ball_drop = 47
	var elites: int = run.elite_kills
	e.take_hit(1e9, false)
	arena._cleanup()
	var halves := _alive("splitter_half")
	check(halves.size() == 2, "a Splitter breaks in two")
	check(_on_ground() == 0, "and holds on to its balls")
	check(run.elite_kills == elites + 1, "one elite kill")
	var purse := 0
	for h in halves:
		purse += h.ball_drop
		var hp: float = h.hp
		h.take_hit(1e9, false)
		check(h.alive and h.hp == hp, "a piece can't be hit while it is thrown")
	check(purse == 47, "the halves share all of it")
	var from: Vector2 = halves[0].position
	for i in 24:
		for h in halves:
			h.step(DT)
	check(halves[0].position.distance_to(from) > ThreatsS.SPLIT_THROW * 0.7, "thrown apart")
	for h in halves:
		h.take_hit(1e9, false)
	arena._cleanup()
	var bits := _alive("splitter_bit")
	check(bits.size() == 4 and _on_ground() == 0, "then in four")
	for b in bits:
		b.spawn_t = 0.0
		b.take_hit(1e9, false)
	arena._cleanup()
	check(_on_ground() == 47, "the bits drop every ball (%d)" % _on_ground())
	check(run.elite_kills == elites + 1, "the pieces are no elites")
	# A copy the Doubling Gate made breaks nothing open.
	var h = _put("splitter_half", Vector2(140, 0))
	h.copy = true
	h.take_hit(1e9, false)
	arena._cleanup()
	check(_alive("splitter_bit").is_empty(), "a gate's copy just falls")
	# A full field: the share drops where the piece would have stood.
	_quiet()
	e = _put("splitter", Vector2(120, 0))
	e.ball_drop = 20
	while arena.alive_enemy_count() < Bank.ALIVE_CAP:
		_put("scrapper", Vector2(-200, 0))
	e.take_hit(1e9, false)
	var kept := 0
	for half in _alive("splitter_half"):
		kept += half.ball_drop
	check(kept + _on_ground() == 20, "no ball is lost on a full field (%d kept)" % kept)


# ---------------------------------------------------------------- Magnet


func _test_magnet() -> void:
	_quiet()
	var m = _put("magnet", Vector2(150, 0))
	m.brain.clock = 0.0
	check(
		not m.brain.on() and arena.director.field_magnet() == null, "it arrives with its field off"
	)
	var hp: float = m.hp
	m.take_hit(10.0, false)
	check(is_equal_approx(hp - m.hp, 10.0), "off, it takes plain damage")
	m.brain.clock = ThreatsS.MAGNET_OFF + 0.1
	check(m.brain.on() and arena.director.field_magnet() == m.brain, "then it comes on")
	hp = m.hp
	m.take_hit(10.0, false)
	check(is_equal_approx(hp - m.hp, 10.0 * ThreatsS.MAGNET_TAKEN), "on, it takes more")
	# A shot that would pass 60 px beside it is drawn in.
	m.hp = 1e6
	hero._aim = (Vector2(150, 60)).normalized()
	hero._fire_volley()
	fly(40)
	check(m.hp < 1e6, "a shot through the field bends into it")
	m.brain.clock = 0.0
	m.hp = 1e6
	clear_shots()
	hero._fire_volley()
	fly(40)
	check(m.hp == 1e6, "with the field off the same shot passes")
	m.brain.clock = ThreatsS.MAGNET_OFF + 0.1
	run.pierce = 3
	clear_shots()
	hero._aim = Vector2.RIGHT
	hero._fire_volley()
	var shot = arena.bullets.back()
	fly(50)
	check(
		m.hp < 1e6 and absf(shot.vel.angle()) < 0.3, "a piercing shot flies on, it doesn't circle"
	)
	check(arena.director.next_kind("magnet") != "magnet", "one Magnet at a time")
	check(arena.director.next_kind("crusher") == "crusher", "the others come as they are")
	m.alive = false
	arena._cleanup()
	check(arena.director.next_kind("magnet") == "magnet", "the next may come once it is gone")
	# It keeps its distance.
	_quiet()
	m = _put("magnet", Vector2(290, 0))
	_go(m, 14.0)
	var d: float = m.position.distance_to(_spot)
	check(absf(d - ThreatsS.MAGNET_HOLD) < 45.0, "it holds its distance (%.0f px)" % d)


func clear_shots() -> void:
	for b in arena.bullets:
		b.alive = false
	arena._cleanup()


# ---------------------------------------------------------------- Mimic


func _test_mimic_hidden() -> void:
	_quiet()
	_put("crusher", Vector2(-280, 0)).charge_cd = 99.0
	var m = _put("mimic", Vector2(90, 0))
	check(m.disguised and arena.nearest_enemy(_spot) != m, "nothing aims at a Mimic in disguise")
	check(arena.field_count() == 1, "the field count doesn't give it away")
	hero._aim = Vector2.RIGHT
	hero._fire_volley()
	fly(30)
	check(m.disguised and m.hp == m.max_hp, "a stray shot passes through")
	hero.moving = true
	_go(m, 1.0)
	check(m.disguised, "running past tells you nothing")
	hero.moving = false
	_go(m, ThreatsS.MIMIC_LOOK_TIME - 0.1)
	check(m.disguised, "a short look isn't enough")
	_go(m, 0.2)
	check(not m.disguised and m.brain.spotted, "stand still near it and you spot it")
	check(arena.nearest_enemy(_spot) == m, "then auto-aim finds it")
	var pay: int = m.ball_drop
	clear_shots()
	hero._fire_volley()
	fly(30)
	check(m.brain.caught, "and a shot catches it")
	check(m.ball_drop == roundi(pay * ThreatsS.MIMIC_CAUGHT_PAY), "a caught one pays more")
	check(m.brain.taken_mult() == ThreatsS.MIMIC_STUN_TAKEN, "it lies there stunned")
	# By hand, from anywhere, also with others on the field and with the
	# stick let go before the shot lands.
	m = _by_hand(200.0)
	fly(40)
	check(m.brain.caught, "a shot aimed by hand catches it in disguise")
	m = _by_hand(24.0)
	check(m.brain.caught, "also at arm's length")
	run.lob = true
	hero._aim_dist = 150.0
	m = _by_hand(150.0)
	hero._aim_dist = -1.0
	fly(90)
	run.lob = false
	check(m.brain.caught, "and so does a shell lobbed at it")


func _by_hand(far: float):
	## One shot aimed by hand at a Mimic in disguise `far` px off.
	var lob: bool = run.lob
	_quiet()
	run.lob = lob
	_put("crusher", Vector2(0, -300)).charge_cd = 99.0
	var m = _put("mimic", Vector2(far, 0))
	hero.by_hand = true
	hero._aim = Vector2.RIGHT
	hero._shot(Vector2.RIGHT, 1.0, false, false)
	hero.by_hand = false
	return m


func _test_mimic_bites() -> void:
	_quiet()
	_put("crusher", Vector2(-280, 0)).charge_cd = 99.0
	var m = _put("mimic", Vector2(ThreatsS.MIMIC_REACH + 30.0, 0))
	hero.moving = true
	_go(m, 0.5)
	check(m.brain.state == m.brain.HIDDEN, "it waits")
	var bites: int = run.mimic_bites
	hero.position = m.position - Vector2(ThreatsS.MIMIC_REACH - 4.0, 0)
	m.step(DT)
	check(m.brain.state == m.brain.OPEN and not m.disguised, "come close and its mouth opens")
	check(run.mimic_bites == bites + 1, "the run log counts it")
	var hp: float = run.hp
	_go(m, ThreatsS.MIMIC_OPEN - 0.1)
	check(run.hp == hp, "it warns before it bites")
	_go(m, 0.5)
	check(run.hp < hp, "stand there and it bites")
	# Step aside once its line has locked.
	_quiet()
	_put("crusher", Vector2(-280, 0)).charge_cd = 99.0
	m = _put("mimic", Vector2(40, 0))
	hero.moving = true
	_go(m, ThreatsS.MIMIC_OPEN - ThreatsS.MIMIC_LOCK + 0.05)
	hp = run.hp
	hero.position = _spot + Vector2(0, 45)
	_go(m, ThreatsS.MIMIC_LOCK + ThreatsS.MIMIC_LEAP_TIME)
	check(run.hp == hp, "step aside in time and it misses")


# ---------------------------------------------------------------- Ball Thief


func _test_thief_steals() -> void:
	_quiet()
	_put("crusher", Vector2(0, -290)).charge_cd = 99.0
	var t = _put("thief", Vector2(220, 0))
	check(t.speed == float(t.def["speed"]), "waves don't make it faster")
	arena.pickups.scatter(_spot + Vector2(150, 60), 40)
	for d: Dictionary in arena.pickups.drops:
		d["age"] = 1.0
	hero.position = _spot + Vector2(-250, 0)
	check(_arrows() == ["balls", "enemy", "thief"], "an arrow of its own %s" % [_arrows()])
	_go(t, 7.0)
	check(t.brain.sack == 40 and arena.pickups.remaining == 0, "it empties the ground")
	check(_arrows() == ["thief with balls"], "which shows a ball now %s" % [_arrows()])
	check(t.brain.size() > 0, "and its sack grows")
	check(run.balls == 0, "nobody was paid for them")
	# With nothing on the ground it goes for the hero's pockets.
	run.balls = 300
	run.banked = 100
	t.position = hero.position + Vector2(10, 0)
	var hp: float = run.hp
	t.step(DT)
	t.brain.pause = 0.0
	t.step(DT)
	var took: int = t.brain.sack - 40
	check(
		took == ThreatsS.touch_take(200), "a touch takes a tenth of what the Sieve gets (%d)" % took
	)
	check(run.balls == 300 - took and run.hp == hp, "and never hurts")
	t.brain.pause = 0.0
	t.position = hero.position + Vector2(10, 0)
	t.step(DT)
	check(t.brain.sack == 40 + took, "it backs off after a touch")
	run.balls = 105
	t.brain.shy = 0.0
	t.brain.pause = 0.0
	t.position = hero.position + Vector2(10, 0)
	t.step(DT)
	check(run.balls >= 100, "the bank is safe (%d)" % run.balls)
	# Felled: all of it back, an elite's pay, and a treasure ball.
	var sack: int = t.brain.sack
	var pay: int = t.ball_drop
	run.treasure_due = false
	var had: int = run.balls
	t.take_hit(1e9, false)
	arena._cleanup()
	check(_on_ground() == 40 + pay, "felled, it drops the piles it took and its pay")
	check(run.balls == had + sack - 40, "what it took from the pockets goes right back")
	check(run.treasure_due and run.thieves_caught == 1, "and the next Sieve has a treasure ball")


func _arrows() -> Array:
	## What the HUD's arrows point to.
	var hud = game.hud
	var names := {
		hud.BALL_ARROW: "balls",
		hud.ENEMY_ARROW: "enemy",
		hud.THIEF_ARROW: "thief",
		Color.WHITE: "thief, leaving",
	}
	var out: Array = []
	for p: Dictionary in hud.pointers():
		var what: String = names[p["color"]]
		out.append(what + (" with balls" if p["ball"] and what != "balls" else ""))
	return out


func _test_frenzy_ends() -> void:
	## A frenzy has no clock, so it must run dry: with Broodmothers still
	## hatching, a slow gun shot at nothing but mites for 50 minutes.
	_quiet()
	var mother = _put("broodmother", Vector2(0, -290))
	for frenzy: bool in [false, true, false]:
		arena.frantic = frenzy
		mother.spawn_timer = 0.05
		var before: int = arena.enemies.size()
		for i in 30:
			mother.step(DT)
		var hatched: int = arena.enemies.size() - before
		check(hatched == (0 if frenzy else 2), "frenzy %s: %d hatched" % [frenzy, hatched])
	arena._cleanup()
	# Nor does a Regenerating elite left alone heal.
	var elite = _put("crusher", Vector2(0, -290), ["regenerating"])
	for frenzy: bool in [false, true]:
		arena.frantic = frenzy
		elite.hp = elite.max_hp * 0.5
		for i in 240:
			elite.powers.step(DT)
		check((elite.hp > elite.max_hp * 0.5) != frenzy, "frenzy %s: heals or not" % frenzy)
	arena._cleanup()
	# The backstop: one that drags on for minutes hits harder and harder.
	arena.frantic = false
	arena._go_frantic()
	var dealt: Array = []
	for minutes: float in [0.0, 2.9, 3.6, 10.0]:
		arena.frenzy_t = minutes * 60.0
		arena._step_clock(DT)
		dealt.append(arena.enemy_dmg_mult())
	check(
		dealt[0] == preload("res://src/balance.gd").FRANTIC_DMG and dealt[1] == dealt[0],
		"three minutes as ever"
	)
	check(dealt[2] > dealt[1] and dealt[3] > dealt[2] * 1.5, "then worse and worse: %s" % [dealt])
	arena.frantic = false
	check(arena.enemy_dmg_mult() == 1.0, "and over when the frenzy is")
	arena._cleanup()


func _test_thief_leaves() -> void:
	_quiet()
	_put("crusher", Vector2(0, -290)).charge_cd = 99.0
	arena.frantic = true
	var t = _put("thief", Vector2(120, 0))
	check(_arrows() == ["thief"], "nearest of all, it has one arrow, not two %s" % [_arrows()])
	t.brain.stay = 0.05
	t.brain.sack = 30
	var top := 0.0
	var seconds := 0.0
	var waved := 0.0
	var blinks := 0
	while t.alive and seconds < 12.0:
		var from: Vector2 = t.position
		t.step(DT)
		blinks += 1 if _arrows().any(func(a): return a.begins_with("thief, leaving")) else 0
		top = maxf(top, t.position.distance_to(from) / DT)
		waved += DT if t.brain.bow > 0.0 else 0.0
		seconds += DT
	arena.frantic = false
	check(not t.alive and t.brain.gone, "its time up, it leaves (%.1f s)" % seconds)
	check(absf(waved - ThreatsS.THIEF_BOW) < 0.05, "waving first, the last chance")
	check(top <= ThreatsS.THIEF_TOP + 1.0, "never faster than its top speed (%.0f)" % top)
	check(absf(blinks * DT - seconds * 0.5) < 0.3, "its arrow blinks half the time")
	check(run.thief_lost >= 30 and _on_ground() == 0, "with the sack")
	arena._cleanup()
	check(arena.enemies.size() == 1, "and is off the field")


func _test_extras_alone() -> void:
	## Extras never hold a wave: alone together, both go, a Mimic that was
	## spotted but left alone too.
	for spotted: bool in [false, true]:
		_quiet()
		var t = _put("thief", Vector2(150, 0))
		var m = _put("mimic", Vector2(-150, 0))
		hero.moving = true
		m.brain.spotted = spotted
		m.disguised = not spotted
		var away: int = run.thieves_away
		var seconds := 0.0
		while (t.alive or m.alive) and seconds < 15.0:
			for e in [t, m]:
				if e.alive:
					e.step(DT)
			arena._cleanup()
			seconds += DT
		check(not t.alive and not m.alive, "a Thief and a Mimic alone both go (%.1f s)" % seconds)
		check(run.thieves_away == away + 1, "the Thief got away")


# ---------------------------------------------------------------- the waves


func _test_casting() -> void:
	## Who comes: nothing new in ring 1 or 2, Splitters from ring 3, the
	## Magnet from ring 4, and never in a run's first wave.
	var seen := {}
	for ring in [0, 1, 2, 3, 4, 6]:
		_quiet(ring, 7)
		seen[ring] = {}
		for i in 40:
			var magnets := 0
			var splitters := 0
			for kind: String in arena.director.build_queue(13):
				seen[ring][kind] = true
				magnets += 1 if kind == "magnet" else 0
				splitters += 1 if kind == "splitter" else 0
			if magnets > 1 or splitters > ThreatsS.SPLITTER_PER_WAVE:
				check(false, "ring %d: too many at once" % ring)
	for ring in [0, 1, 2]:
		var plain: bool = not seen[ring].has("splitter") and not seen[ring].has("magnet")
		check(plain, "ring %d keeps the old crowd" % ring)
	check(seen[3].has("splitter") and not seen[3].has("magnet"), "ring 3 brings the Splitter")
	check(seen[4].has("magnet") and seen[6].has("splitter"), "ring 4 the Magnet, and both stay")
	_quiet(6, 1)
	var first: Array = arena.director.build_queue(1)
	check(not first.has("splitter") and not first.has("magnet"), "wave 1 is plain")
	# Old rolls stay old: the arena's generator is drawn the same.
	_quiet(1, 7)
	arena.rng.seed = 5
	var old: Array = arena.director.build_queue(9)
	var after: int = arena.rng.randi()
	_quiet(6, 7)
	arena.rng.seed = 5
	var now: Array = arena.director.build_queue(9)
	check(old.size() == now.size(), "as many come")
	check(arena.rng.randi() == after, "and the threats have dice of their own")


func _test_limits() -> void:
	## One elite with three powers at a time and two Molten ones. With dice of
	## their own the share below is off by 0.12 once in 1,250 test runs.
	_quiet()
	arena.director.rng.seed = 7
	var triples := 0
	var molten := 0
	var powered := 0
	for round in 40:
		clear_field()
		for i in 5:
			var e = _put("crusher", Vector2(-200 + 100 * i, 200))
			arena.director.arrived(e)
			if e.powers != null:
				powered += 1
		var here: Array = arena.enemies.filter(func(e) -> bool: return e.powers != null)
		triples = maxi(triples, here.filter(func(e) -> bool: return e.powers.triple()).size())
		molten = maxi(molten, here.filter(func(e) -> bool: return e.powers.has("molten")).size())
	check(triples == 1, "one elite with three powers at a time")
	check(molten == ThreatsS.MOLTEN_ALIVE, "two Molten ones at most")
	var share := powered / 200.0
	check(absf(share - ThreatsS.POWER_CHANCE[6]) < 0.12, "about as many as planned (%.2f)" % share)
	_quiet(1)
	var e = _put("crusher", Vector2(200, 0))
	for i in 30:
		arena.director.arrived(e)
	check(e.powers == null, "none in ring 1")


func _test_corrupt() -> void:
	var waves := {}
	for i in 200:
		run.wave = 6
		run.threat_ring = 6
		arena.director.setup(arena)
		waves[arena.director.corrupt_wave] = true
		if arena.director.corrupt_wave == arena.director.thief_wave and i < 0:
			check(false, "a corrupted wave and a Thief together")
	check(waves.has(0) and waves.size() > 2, "a block may have a corrupted wave, or not")
	var early := {}
	for i in 60:
		run.wave = 1
		arena.director.setup(arena)
		early[arena.director.corrupt_wave] = true
	check(early.keys() == [0], "never in the run's first block")
	_quiet(6, 7)
	arena.director.corrupt_wave = 7
	arena.director.wave_started(7)
	check(arena.director.corrupt and run.corrupt_waves > 0, "the wave is corrupted")
	var bare := 0
	var doubles := 0
	for i in 8:
		var e = _put("crusher", Vector2(-280 + 80 * i, 250))
		arena.director.arrived(e)
		bare += 1 if e.powers == null else 0
		doubles += 1 if e.powers != null and e.powers.list.size() > 1 else 0
	check(bare == 0, "every elite in it carries a power")
	check(doubles <= ThreatsS.CORRUPT_DOUBLES, "two of them more than one (%d)" % doubles)
	run.night_caches = 0
	run.corrupt_clean = 0
	arena.director.wave_cleared(false)
	check(run.night_caches == 0 and not arena.director.corrupt, "late, there is no cache")
	for i in 2:
		arena.director.corrupt = true
		arena.director.wave_cleared(true)
	check(run.night_caches == ThreatsS.CACHES, "in time there is one, once a run")
	check(run.corrupt_clean == 2, "and the log counts both waves")


# ---------------------------------------------------------------- the looks


func _test_looks() -> void:
	## Which frame of a sheet shows when (docs/THREATS_ART.md).
	_quiet()
	var m = _put("mimic", Vector2(200, 0))
	var shut := 0
	for i in 156:
		m.brain.t = i / 60.0
		shut += 1 if m.brain.eyes() < 0 else 0
	check(shut > 125 and shut < 150, "a Mimic's eyes show now and then (%d of 156 shut)" % shut)
	m.brain.spotted = true
	check(m.brain.eyes() == 2, "spotted, it stares at you")
	m.take_hit(1.0, false)
	check(m.brain.pose().y == 3 and m.brain.pose().x > 3, "caught, it lies there dazed")
	var g = _put("magnet", Vector2(150, 0))
	g.brain.clock = ThreatsS.MAGNET_OFF * 0.5
	check(g.brain.pose().x < 0, "a resting Magnet stands and walks like the others")
	g.brain.clock = ThreatsS.MAGNET_OFF + 0.5
	check(g.brain.pose().y == 2 and g.brain.pose().x > 2, "it pulls while its field is on")
	var t = _put("thief", Vector2(150, 0))
	t.brain.bow = 0.1
	t._tex = null
	check(t.brain.pose().x < 0, "no goodbye in the sheet: the drawn hand does it")
