extends "res://tests/playtest_tips.gd"
## How the autoplay bot meets the F4 threats (docs/THREATS_PLAN.md section
## 7): hostile ground, the Mimic, the Ball Thief and Hasted elites.
## tests/playtest.tscn runs this script, which inherits every other case.

const BotS := preload("res://src/combat/arena_bot.gd")
const ThreatBotS := preload("res://src/combat/bot_threats.gd")


func test_bots() -> void:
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
	_test_bot_untouched()
	_test_bot_ground()
	_test_bot_mimic_fooled()
	_test_bot_mimic_wary()
	_test_bot_mimic_odds()
	_test_bot_thief()
	_test_bot_hasted()
	_test_bot_report()
	_finished = true


func _bot(aim := "average", ring := 6) -> void:
	## An empty field and a bot of this kind that has met nothing yet.
	_quiet(ring)
	arena._wave_t = 0.0
	arena.clock_total = 0.0
	run.bot_aim = aim
	run.set_meta("bot_threats", null)


func _toward(off: Vector2) -> float:
	## How much of the bot's next move goes the way of `off`: 1 straight at
	## it, -1 straight away.
	return BotS.move(arena).dot(off.normalized())


func _test_bot_untouched() -> void:
	# No threats on: the bot keeps no threat state and flees as it did.
	_bot("average", 1)
	check(ThreatBotS.of(arena) == null, "no threat state at ring 1")
	_put("crusher", Vector2(90, 0))
	check(_toward(Vector2(-1, 0)) > 0.5, "flees a crusher at ring 1 (%.2f)" % _toward(Vector2.LEFT))
	check(not run.has_meta("bot_threats"), "a think at ring 1 leaves no state")
	_bot("average", 6)
	_put("mimic", Vector2(200, 0))
	var before: int = arena.rng.state
	BotS.move(arena)
	check(arena.rng.state == before, "the bot's rolls leave the arena's generator alone")


func _test_bot_ground() -> void:
	_bot()
	check(BotS.move(arena).length() < 0.01, "nothing about: stands (%s)" % BotS.move(arena))
	arena.hostile.patches.append({"pos": _spot + Vector2(10, 0), "age": 1.0})
	check(
		_toward(Vector2(-1, 0)) > 0.7, "steps out of molten ground (%.2f)" % _toward(Vector2.LEFT)
	)
	arena.hostile.fade()
	arena.hostile.charges.append({"pos": _spot + Vector2(0, 50), "t": 0.8})
	check(_toward(Vector2(0, -1)) > 0.7, "backs off a Volatile charge (%.2f)" % _toward(Vector2.UP))
	# With a fight on as well, the ground still counts.
	_put("crusher", Vector2(0, -400))
	check(_toward(Vector2(0, -1)) > 0.3, "and with an enemy far off (%.2f)" % _toward(Vector2.UP))
	arena.hostile.fade()
	# At ring 1 the same patch is not looked at (and cannot be there).
	_bot("average", 1)
	arena.hostile.patches.append({"pos": _spot + Vector2(10, 0), "age": 1.0})
	check(BotS.move(arena).length() < 0.01, "ring 1 does not read the ground")
	arena.hostile.fade()


func _test_bot_mimic_fooled() -> void:
	# A careless bot takes it for a ball and walks up to it.
	_bot("careless")
	var m = _put("mimic", Vector2(140, 0))
	check(m.disguised, "the Mimic starts in disguise")
	check(_toward(Vector2(1, 0)) > 0.7, "careless: walks up to it (%.2f)" % _toward(Vector2.RIGHT))
	check(m.get_meta("bot_fooled") == true, "careless: always fooled")
	m.position = _spot + Vector2(60, 0)
	check(_toward(Vector2(1, 0)) > 0.7, "careless: not fled from up close")
	# A real pile nearer by is fetched first.
	arena.pickups.drops.append(
		{"from": _spot, "pos": _spot + Vector2(0, 45), "age": 1.0, "value": 3}
	)
	arena.pickups.remaining = 1
	check(_toward(Vector2(0, 1)) > 0.7, "the nearer pile comes first")
	arena.pickups.drops.clear()
	arena.pickups.remaining = 0
	# Once it has shown itself it is an enemy like any other.
	m.disguised = false
	check(_toward(Vector2(-1, 0)) > 0.5, "fled from once it shows itself")


func _test_bot_mimic_wary() -> void:
	_bot("skilled")
	var m = _put("mimic", Vector2(90, 0))
	m.set_meta("bot_fooled", false)
	check(BotS.move(arena) == Vector2.ZERO, "not fooled: stands still to look at it")
	hero.moving = false
	_go(m, 0.5)
	check(m.brain.spotted and not m.disguised, "and that spots it")
	# Under pressure it does not stand about: it keeps clear of both.
	_bot("skilled")
	m = _put("mimic", Vector2(60, 0))
	m.set_meta("bot_fooled", false)
	_put("crusher", Vector2(0, 70))
	var step: Vector2 = BotS.move(arena)
	check(step.length() > 0.5 and step.x < -0.2, "pressed: goes around it (%s)" % step)
	# Too near to look: backs off first.
	_bot("skilled")
	m = _put("mimic", Vector2(50, 0))
	m.set_meta("bot_fooled", false)
	check(_toward(Vector2(-1, 0)) > 0.7, "too near: backs off (%.2f)" % _toward(Vector2.LEFT))
	# Far off with nothing else to do: goes to catch it.
	_bot("skilled")
	m = _put("mimic", Vector2(260, 0))
	m.set_meta("bot_fooled", false)
	check(_toward(Vector2(1, 0)) > 0.5, "idle: goes to look (%.2f)" % _toward(Vector2.RIGHT))


func _test_bot_mimic_odds() -> void:
	var want := {"careless": 1.0, "average": 0.5, "skilled": 0.2}
	for aim: String in want:
		_bot(aim)
		var th = ThreatBotS.of(arena)
		var n := 400
		for i in n:
			var m = _put("mimic", Vector2(200, 0))
			th.look(arena)
			var first: bool = m.get_meta("bot_fooled")
			th.look(arena)
			if m.get_meta("bot_fooled") != first:
				check(false, "%s: decided once for each Mimic" % aim)
			m.alive = false
			arena._cleanup()
		var share: float = th.mimics_fooled / float(n)
		check(absf(share - want[aim]) < 0.08, "%s bot fooled %.2f of the time" % [aim, share])
	# The same seed makes the same calls.
	var calls: Array = []
	for go in 2:
		_bot("average")
		var kept: int = arena.fixed_seed
		arena.fixed_seed = 77
		var th = ThreatBotS.of(arena)
		var line := ""
		for i in 24:
			var m = _put("mimic", Vector2(200, 0))
			th.look(arena)
			line += "1" if m.get_meta("bot_fooled") else "0"
			m.alive = false
			arena._cleanup()
		calls.append(line)
		arena.fixed_seed = kept
	check(calls[0] == calls[1], "seeded: the same calls again")
	check("0" in calls[0] and "1" in calls[0], "and both kinds of call (%s)" % calls[0])


func _test_bot_thief() -> void:
	_bot()
	var t = _put("thief", Vector2(260, 0))
	check(
		_toward(Vector2(1, 0)) > 0.7,
		"nothing else on: goes after the Thief (%.2f)" % _toward(Vector2.RIGHT)
	)
	t.position = _spot + Vector2(60, 0)
	check(_toward(Vector2(-1, 0)) < 0.1, "never flees from it (%.2f)" % _toward(Vector2.LEFT))
	# Pressed by a crusher it lets an empty-handed Thief be...
	t.position = _spot + Vector2(260, 0)
	_put("crusher", Vector2(-95, 0))
	var plain: float = _toward(Vector2(0, 1))
	t.position = _spot + Vector2(0, 260)
	var pressed: float = _toward(Vector2(0, 1))
	check(pressed < 0.3, "pressed: lets an empty Thief be (%.2f)" % pressed)
	# ...but not one with a full sack, or one making off.
	t.brain.sack = 10 * t.brain._pay
	check(t.brain.size() == 4, "a full sack")
	var full: float = _toward(Vector2(0, 1))
	check(full > pressed + 0.2, "a full sack is worth the risk (%.2f > %.2f)" % [full, pressed])
	t.brain.sack = 0
	t.brain.way = _spot + Vector2(0, 600)
	var leaving: float = _toward(Vector2(0, 1))
	check(leaving > pressed + 0.2, "so is one that is leaving (%.2f > %.2f)" % [leaving, pressed])
	check(plain < 0.3, "the crusher alone sends it sideways (%.2f)" % plain)
	# A careless player lets it go sooner than a skilled one.
	t.brain.way = Vector2.INF
	t.brain.sack = t.brain._pay
	run.set_meta("bot_threats", null)
	run.bot_aim = "careless"
	var lax: float = _toward(Vector2(0, 1))
	run.set_meta("bot_threats", null)
	run.bot_aim = "skilled"
	var keen: float = _toward(Vector2(0, 1))
	check(keen > lax + 0.2, "skilled chases where careless does not (%.2f > %.2f)" % [keen, lax])


func _test_bot_hasted() -> void:
	_bot()
	var e = _put("crusher", Vector2(185, 0), ["hasted"])
	e.powers.haste_t = 0.0
	check(not e.powers.flashing() and not e.powers.sprinting(), "at rest")
	var calm: float = _toward(Vector2(-1, 0))
	e.powers.haste_t = ThreatsS.HASTE_EVERY - ThreatsS.HASTE_TIME - 0.1
	check(e.powers.flashing(), "flashing")
	var flash: float = _toward(Vector2(-1, 0))
	check(
		calm < 0.1 and flash > 0.5, "more room during the flash (%.2f, then %.2f)" % [calm, flash]
	)
	e.powers.haste_t = ThreatsS.HASTE_EVERY - 0.2
	check(_toward(Vector2(-1, 0)) > 0.5, "and during the sprint")
	# An elite with another power gets the usual room.
	_bot()
	_put("crusher", Vector2(185, 0), ["armoured"])
	check(_toward(Vector2(-1, 0)) < 0.1, "no more room for other powers")


func _test_bot_report() -> void:
	_bot()
	_put("crusher", Vector2(300, 0), ["hasted", "armoured"])
	_put("forgemaster", Vector2(-300, 0))
	_put("scrapper", Vector2(0, 300))
	_put("thief", Vector2(0, -300))
	var m = _put("mimic", Vector2(200, 200))
	BotS.move(arena)
	BotS.move(arena)
	m.brain.struck()
	BotS.move(arena)
	run.hurt_by = {"molten ground": 12.4, "crusher": 30.0}
	var out: Dictionary = BotS.report(run)
	check(
		out["elites_met"] == 2 and out["elites_powered"] == 1, "elites counted once each (%s)" % out
	)
	check(out["powers_met"] == 2, "and their powers")
	check(out["mimics_caught"] == 1, "a caught Mimic is counted")
	check(out["hurt_by"]["molten ground"] == 12, "damage by cause, in whole points")
	for key: String in ["thieves", "thieves_caught", "thief_lost", "mimic_bites", "corrupt_clean"]:
		check(out.has(key), "the result line carries %s" % key)
	run.hurt_by = {}
	_bot()
