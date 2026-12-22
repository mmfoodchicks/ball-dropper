extends "res://tests/playtest_sieve2.gd"
## The dark of a corrupted wave (docs/THREATS_PLAN.md section 5): what the
## light limits and what it doesn't, what gives an enemy away, and the light
## an elite's fall brings. Nightfall's own dark is in playtest_night.gd.

const BotS := preload("res://src/combat/arena_bot.gd")
const DarkS := preload("res://src/combat/night.gd")
const DarkFX := preload("res://src/fx/dark_fx.gd")
const ThreatFX := preload("res://src/fx/threat_fx.gd")

## Well outside the light.
const OUT := Vector2(300, 0)


class Stick:
	## Stands in for a stick, so a test uses the real one's way into the
	## arena.
	var active := true
	var vec := Vector2.ZERO


func test_dark() -> void:
	Meta.wipe()
	game.start_run("ranger")
	await settle()
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.terrain.boxes.clear()
	_spot = Bank.ARENA_RECT.get_center()
	_test_no_dark()
	_test_dark_falls()
	_test_light()
	_test_light_items()
	_test_shots_in_the_dark()
	_test_gives_away()
	_test_answers()
	_test_elite_light()
	_test_dark_bot()
	_test_dark_ends()
	_test_eyes()
	await _test_dark_draws()
	arena.joy_aim = game.joy_aim
	_finished = true


# ---------------------------------------------------------------- helpers


func _night_wave() -> void:
	## An empty field, all dark, and no clock.
	_quiet()
	run.dmg = 0.0
	arena.clock_total = 0.0
	arena.director.corrupt = true
	arena.dark.flash_t = 0.0
	_pass(1.0)


func _pass(seconds: float) -> void:
	## Time for the dark alone: the fight stands still.
	for i in roundi(seconds / DT):
		arena.dark.step(DT)


func _aimed():
	return arena.nearest_enemy(hero.position)


# ---------------------------------------------------------------- the light


func _test_no_dark() -> void:
	## Without it nothing changes, for whatever looks for an enemy.
	_quiet()
	_pass(0.1)
	check(not arena.dark.visible and arena.dark.shade == 0.0, "a plain wave has no dark")
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var same := 0
	var hidden := 0
	for i in 40:
		clear_field()
		for j in 6:
			var far := Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(40.0, 600.0)
			var e = _put("scrapper", far)
			e.shielded = dice.randf() < 0.3
			e.disguised = dice.randf() < 0.2
			hidden += 1 if arena.dark.hides(e) else 0
		var from := _spot + Vector2.from_angle(dice.randf() * TAU) * 200.0
		same += 1 if arena.dark.nearest(from) == arena.nearest_enemy(from, false) else 0
	check(hidden == 0, "it hides nobody")
	check(same == 40, "a seeking shot turns to the enemy it always did (%d of 40)" % same)


func _test_dark_falls() -> void:
	_quiet()
	var far = _put("scrapper", OUT)
	arena.director.corrupt = true
	arena.state = "banner"
	_pass(1.0)
	check(arena.dark.shade == 0.0, "the banner is read in the light")
	arena.state = "fight"
	_pass(0.1)
	check(_aimed() == far, "what can still be seen can be aimed at")
	var t := 0.1
	while arena.dark.shade < 1.0 and t < 2.0:
		_pass(DT)
		t += DT
	check(absf(t - DarkS.FADE) < 0.05, "the dark takes %.2fs to fall" % t)
	check(_aimed() == null, "then aim finds nobody out there")


func _test_light() -> void:
	_night_wave()
	var near = _put("scrapper", Vector2(ThreatsS.DARK_LIGHT - 2.0, 0))
	var far = _put("scrapper", Vector2(0, ThreatsS.DARK_LIGHT + 2.0))
	check(_aimed() == near, "aim reaches to the light's edge")
	near.alive = false
	check(_aimed() == null, "and no further")
	check(arena.random_target(_spot, 0.99) == null, "nor does Wild Eye's")
	check(arena.dark.nearest(far.position) == null, "nor a seeking shot's")
	var beside: Vector2 = far.position + Vector2(20, 0)
	check(arena.nearest_enemy(beside) == null, "a companion out there sees no more than you")
	check(arena.nearest_enemy(_spot, false) == far, "the pointer still knows where it is")
	hero.position = _spot + Vector2(0, 10)
	check(_aimed() == far, "two steps nearer, it stands in the light")
	hero.position = _spot
	arena._spawn_boss()
	arena.boss.position = _spot + Vector2(0, -400)
	check(_aimed() == arena.boss, "the boss is always lit")
	check(arena.random_target(_spot, 0.5) == arena.boss, "for Wild Eye too")
	check(arena.dark.nearest(_spot) == arena.boss, "for a seeking shot")
	check(arena.pals._farthest() == arena.boss, "and for the ghost")
	arena.boss.alive = false
	arena._cleanup()


func _test_light_items() -> void:
	## What picks its own target needs the light.
	_night_wave()
	var near = _put("scrapper", Vector2(100, 0))
	var far = _put("crusher", OUT)
	run.wild_eye = true
	hero._wild = far
	check(hero._pick_target() == near, "Wild Eye lets go of one that the dark took")
	run.wild_eye = false
	hero._wild = null
	check(arena.pals._farthest() == near, "the ghost keeps to the light")
	check(arena.pals._nearest_to(far.position, 80.0) == null, "and shoots at nobody beyond it")
	run.dmg = 1.0
	far.hp = 1000.0
	var hp: float = near.hp
	arena.storm_strike()
	check(near.hp < hp and far.hp == 1000.0, "lightning strikes the toughest in sight")
	run.dmg = 0.0


func _test_shots_in_the_dark() -> void:
	## A hand can aim into it, and a shot hits what it touches.
	_night_wave()
	run.dmg = 1.0
	var e = _put("scrapper", Vector2(340, 0))
	e.hp = 1000.0
	for i in 30:
		arena.step(DT)
	check(arena.bullets.is_empty(), "with nobody in the light, nobody shoots")
	var stick := Stick.new()
	stick.vec = Vector2.RIGHT
	arena.joy_aim = stick
	var struck := false
	for i in 60:
		var dark: bool = arena.dark.hides(e)
		arena.step(DT)
		struck = struck or (dark and e.hp < 1000.0)
	check(struck, "a shot aimed by hand hits it in the dark")
	arena.joy_aim = null
	# A seeking shot flies past one it cannot see.
	for lit in [false, true]:
		_night_wave()
		e = _put("scrapper", Vector2(300, 90))
		if lit:
			arena.dark._shown[e.get_instance_id()] = 1.0
		run.homing = 2
		var b = arena.spawn_bullet(_spot + Vector2(200, 0), Vector2(300, 0), 1.0, 4.0, 0)
		run.homing = 0
		b.step(DT)
		check(
			(b.vel.y > 0.0) == lit,
			"a seeking shot %s" % ("turns to a lit one" if lit else "doesn't")
		)


# ---------------------------------------------------------------- giving away


func _test_gives_away() -> void:
	## Whatever attacks, or warns of it, shows from then until DARK_LIT s
	## after, and stands over the dark for as long.
	var way: Vector2 = _spot + Vector2(400, 0)
	var sprint: float = ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME
	for row: Array in [
		["a shooter that loads", "sentry", [], func(e): e.shot_cd = 0.3, func(e): e.shot_cd = 9.0],
		[
			"one that has fired",
			"sentry",
			[],
			func(e): e._strike_t = 0.4,
			func(e): e._strike_t = 0.0
		],
		[
			"a charge's wind-up",
			"crusher",
			[],
			func(e): e.charge_state = "windup",
			func(e): e.charge_state = "approach"
		],
		["a burning fuse", "detonant", [], func(e): e.fuse_t = 0.5, func(e): e.fuse_t = -1.0],
		[
			"a Hasted elite's flash",
			"crusher",
			["hasted"],
			func(e): e.powers.haste_t = sprint - 0.1,
			func(e): e.powers.haste_t = 0.0
		],
		[
			"its sprint",
			"crusher",
			["hasted"],
			func(e): e.powers.haste_t = sprint + 0.1,
			func(e): e.powers.haste_t = 0.0
		],
		[
			"a Magnet's warning",
			"magnet",
			[],
			func(e): e.brain.clock = ThreatsS.MAGNET_OFF - 0.1,
			func(e): e.brain.clock = 0.0
		],
		[
			"a Magnet's field",
			"magnet",
			[],
			func(e): e.brain.clock = ThreatsS.MAGNET_OFF + 0.1,
			func(e): e.brain.clock = 0.0
		],
		[
			"a Ball Thief that leaves",
			"thief",
			[],
			func(e): e.brain.way = way,
			func(e): e.brain.way = Vector2.INF
		]
	]:
		_night_wave()
		var e = _put(row[1], OUT, row[2])
		row[4].call(e)
		_pass(0.1)
		var was: bool = arena.dark.hides(e) and e.z_index == DarkS.UNDER
		row[3].call(e)
		_pass(0.1)
		var shows: bool = _aimed() == e and e.z_index == DarkS.OVER
		row[4].call(e)
		_pass(ThreatsS.DARK_LIT - 0.1)
		var still: bool = _aimed() == e
		_pass(0.2)
		var gone: bool = _aimed() == null and e.z_index == DarkS.UNDER
		check(was and shows and still and gone, "%s shows, and for a while after" % row[0])


func _test_answers() -> void:
	## A whole fight: one fires from the dark, and the hero shoots back.
	_night_wave()
	run.dmg = 1.0
	var e = _put("sentry", Vector2(330, 0))
	e.hp = 1000.0
	e.shot_cd = 1.0
	var shots := 0
	var asked := -1
	var answered := -1
	for i in 150:
		arena.step(DT)
		if asked < 0 and arena.enemy_bullets.size() > shots:
			asked = i
		if answered < 0 and not arena.bullets.is_empty():
			answered = i
	check(asked > 0 and e.position.distance_to(_spot) > ThreatsS.DARK_LIGHT, "it fires unseen")
	check(answered > 0 and answered <= asked + 3, "the hero answers (%d, %d)" % [asked, answered])


# ---------------------------------------------------------------- the flash


func _test_elite_light() -> void:
	for row: Array in [
		["crusher", true],
		["splitter", true],
		["splitter_half", false],
		["mimic", false],
		["thief", false],
		["scrapper", false]
	]:
		_night_wave()
		var far = _put("scrapper", OUT)
		var e = _put(row[0], Vector2(-90, 0))
		e.disguised = false
		e.hp = 1.0
		e.take_hit(1e6, false)
		var lit: bool = arena.dark.flash_t == ThreatsS.DARK_FLASH
		check(lit == row[1], "%s falls: %s" % [row[0], "light" if row[1] else "still dark"])
		check((_aimed() == far) == row[1], "%s: and what aim finds follows" % row[0])
	_night_wave()
	var far = _put("scrapper", OUT)
	_put("crusher", Vector2(-90, 0)).take_hit(1e6, false)
	_pass(0.2)
	check(arena.dark.shade == 0.0, "the dark gives way at once")
	_pass(ThreatsS.DARK_FLASH - 0.4)
	check(_aimed() == far, "the whole field stays lit for a while")
	_pass(0.2 + DarkS.FADE)
	check(_aimed() == null and arena.dark.shade > 0.99, "then the dark comes back")
	arena.director.corrupt = false
	_pass(1.0)
	_put("crusher", Vector2(-90, 0)).take_hit(1e6, false)
	check(arena.dark.flash_t == 0.0, "in a plain wave an elite's fall lights nothing")


# ---------------------------------------------------------------- the rest


func _test_dark_bot() -> void:
	## With nobody in the light it goes and looks, as a person would.
	_night_wave()
	_put("scrapper", Vector2(420, 0))
	arena._wave_t = 5.0
	check(_aimed() == null and BotS.move(arena).x > 0.3, "the bot walks toward the eyes")


func _test_dark_ends() -> void:
	_night_wave()
	var e = _put("sentry", OUT)
	e._strike_t = 0.4
	_pass(0.1)
	arena.director.wave_started(8)
	check(not arena.director.corrupt, "the next wave joins this one")
	_pass(DT)
	check(_aimed() == e, "and the light is back for whoever is left")
	_pass(1.0)
	check(not arena.dark.visible and e.z_index == DarkS.UNDER, "all of it")
	_night_wave()
	e = _put("scrapper", Vector2(60, 0))
	e.take_hit(1e6, false)
	arena.step(DT)
	check(arena.state == "cleared", "the last one falls")
	for i in 50:
		arena.step(DT)
	check(arena.dark.shade == 0.0 and not arena.dark.visible, "and the dark lifts")


func _test_eyes() -> void:
	## Which way they look, seen from the hero.
	for row: Array in [
		[Vector2(300, 40), 1, "to the right looks left"],
		[Vector2(-300, 40), 2, "to the left looks right"],
		[Vector2(40, 300), 0, "below looks ahead"],
		[Vector2(40, -300), 0, "above looks ahead"]
	]:
		check(DarkFX.eye_frame(row[0], false) == row[1], "an enemy %s" % row[2])
		check(DarkFX.eye_frame(row[0], true) == 3, "and blinks")


func _test_dark_draws() -> void:
	## Everything it draws, for a few frames: marks on the ground, eyes,
	## glints and glows (a mistake there shows as a script error).
	_night_wave()
	arena.hostile.add_patch(_spot + OUT)
	arena.hostile.add_charge(_spot - OUT)
	arena.spawn_hazard(_spot + Vector2(0, 300))
	arena.pickups.scatter(_spot + Vector2(0, -300), 5)
	arena.spawn_enemy_bullet(_spot + OUT, Vector2(-60, 0), 1.0)
	_put("mimic", Vector2(-280, 120))
	_put("crusher", Vector2(280, 120))
	var drawn := [0]
	arena.dark.draw.connect(func() -> void: drawn[0] += 1)
	var none = ThreatFX.sheet("dark_eyes")
	for tex in [
		null, ImageTexture.create_from_image(Image.create(64, 16, false, Image.FORMAT_RGBA8))
	]:
		# Without the eyes' sheet, then with one.
		ThreatFX._sheets["dark_eyes"] = tex
		drawn[0] = 0
		for i in 3:
			_pass(0.1)
			await get_tree().process_frame
		check(drawn[0] > 0, "the dark is drawn (%d times)" % drawn[0])
	ThreatFX._sheets["dark_eyes"] = none
	check(arena.dark.gloom(_spot + Vector2(150, 0)) == 0.0, "all clear around the hero")
	check(arena.dark.gloom(_spot + OUT) == 1.0, "and all dark out there")
	arena.director.corrupt = false
	_pass(1.0)
