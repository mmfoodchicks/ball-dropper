extends "res://tests/playtest_d4b2.gd"
## The pacts in a live run (D4b-iii; docs/ITEM_WEB.md section 6): free,
## one a shop, never in the last, curse first and reward at the next Sieve.
## tests/playtest.tscn runs this script, which inherits every other case.

const PACTS := ["ember_pact", "blood_oath", "debt_pact"]


func test_pacts() -> void:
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
	hero.position = open_spot()
	reset_traits()
	_test_pact_data()
	_test_pact_offer()
	_test_pact_free()
	_test_ember()
	_test_blood()
	_test_debt()
	# Last: opening the board frees the arena.
	await _test_pact_sieve()
	_finished = true


func _pacts_plain() -> void:
	for id: String in PACTS:
		run.picked_upgrades.erase(id)
		run.granted_upgrades.erase(id)
	run.ember = TuneS.PACT_NONE
	run.blood = TuneS.PACT_NONE
	run.debt = TuneS.PACT_NONE
	run.pact_shop = false
	UpgradesS.recompute(run)
	run.hp = run.max_hp


func _test_pact_data() -> void:
	for id: String in PACTS:
		var def: Dictionary = UpgradesS.find(id)
		check(UpgradesS.is_pact(def) and int(def["max"]) == 1, "%s: a pact, one copy" % id)
		check(UpgradesS.price_of(run, def) == 0, "%s is free" % id)
		check(UpgradesS.bot_avoids(run, id), "the average bot leaves %s" % id)
		check(str(def["text"]).length() <= 108, "%s card fits" % id)


func _test_pact_offer() -> void:
	_pacts_plain()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var most := 0
	var seen := 0
	for i in 300:
		var offer: Array = UpgradesS.roll_offer(rng, run, 60)
		var n := offer.filter(func(d: Dictionary) -> bool: return UpgradesS.is_pact(d)).size()
		most = maxi(most, n)
		seen += n
	check(most == 1 and seen > 0, "one pact on show at most (%d seen)" % seen)
	var refill: Array = UpgradesS.roll_offer(rng, run, 60, ["ember_pact"], "item")
	check(
		not refill.any(func(d: Dictionary) -> bool: return UpgradesS.is_pact(d)),
		"a refill beside a pact on show draws none"
	)
	var keep: int = run.wave
	run.wave = run.dropper_waves().back()
	for id: String in PACTS:
		check(not UpgradesS.eligible(run, UpgradesS.find(id)), "%s not in the last shop" % id)
	run.wave = keep
	check(UpgradesS.eligible(run, UpgradesS.find("debt_pact")), "but before it")


func _test_pact_free() -> void:
	## Taken in the shop with no balls; the next price doesn't move, and no
	## second pact is offered until the next shop.
	_pacts_plain()
	run.balls = 0
	run.banked = 0
	var price: int = run.upgrade_price()
	game.state = "upgrade"
	game.current_offer = [UpgradesS.find("ember_pact"), UpgradesS.find("whetstone")]
	game._on_upgrade_chosen("ember_pact")
	check(UpgradesS.has_upgrade(run, "ember_pact"), "a pact is taken with no balls")
	check(run.upgrade_price() == price, "and the next price doesn't rise")
	check(run.pact_shop, "a pact was taken in this shop")
	for id: String in ["blood_oath", "debt_pact"]:
		check(not UpgradesS.eligible(run, UpgradesS.find(id)), "so %s is not offered" % id)
	check(
		not game.current_offer.any(func(d: Dictionary) -> bool: return UpgradesS.is_pact(d)),
		"nor refills its slot"
	)
	game.state = "combat"
	game.screens.hide_all()


func _test_ember() -> void:
	_pacts_plain()
	var plain = arena._spawn_enemy("crusher", hero.position + Vector2(200, 0))
	UpgradesS.apply(run, "ember_pact")
	check(run.ember == TuneS.PACT_OWED, "Ember Pact: owed at once")
	var shots: int = run.projectiles
	var mad = arena._spawn_enemy("crusher", hero.position + Vector2(-200, 0))
	check(mad.enraged and not plain.enraged, "elites spawned while owed are enraged")
	check(is_equal_approx(mad.max_hp, plain.max_hp * 1.5), "×1.5 HP")
	check(is_equal_approx(mad.speed, plain.speed * 1.2), "×1.2 speed")
	check(is_equal_approx(mad.contact_dmg, plain.contact_dmg * 1.3), "×1.3 damage")
	check(mad.ball_drop == plain.ball_drop, "the usual balls")
	var peon = arena._spawn_enemy("scrapper", hero.position + Vector2(0, 200))
	check(not peon.enraged, "regular enemies are not")
	var lines: Array = run.keep_pacts()
	check(run.ember == TuneS.PACT_KEPT and lines.size() == 1, "kept at the Sieve")
	check(run.projectiles == shots + 1, "+1 shot for good")
	var calm = arena._spawn_enemy("crusher", hero.position + Vector2(0, -200))
	check(not calm.enraged, "and elites calm down")
	check(run.keep_pacts().is_empty(), "kept once")
	clear_field()
	_pacts_plain()
	check(run.projectiles == shots, "plain again")


func _test_blood() -> void:
	_pacts_plain()
	var top: float = run.max_hp
	var card: Dictionary = UpgradesS.compute(run, "blood_oath")
	var owed := 1.0 + TuneS.BLOOD_OWED
	check(is_equal_approx(float(card["max_hp"]), top * owed), "Blood Oath's card shows −50%")
	UpgradesS.apply(run, "blood_oath")
	check(is_equal_approx(run.max_hp, top * owed), "−50% max HP at once")
	check(run.hp <= run.max_hp + 0.001, "HP clamps")
	run.hp = run.max_hp - 10.0
	var hp_before: float = run.hp
	run.keep_pacts()
	check(is_equal_approx(run.max_hp, top * 1.5), "+50% max HP once kept")
	check(
		is_equal_approx(run.hp, minf(run.max_hp, hp_before + top * (1.5 - owed) * run.heal_mult)),
		"and the gain is healed"
	)
	_pacts_plain()
	check(is_equal_approx(run.max_hp, top), "plain again")


func _test_debt() -> void:
	_pacts_plain()
	run.balls = 500
	run.banked = 500
	var price: int = run.upgrade_price()
	UpgradesS.apply(run, "debt_pact")
	check(run.balls == 800 and run.banked == 800, "Debt Pact: 300 balls, banked")
	check(run.sieve_throw() == 0, "so the next Sieve doesn't throw them")
	check(run.upgrade_price() == price, "the price doesn't rise")
	check(run.debt == TuneS.PACT_OWED, "owed")
	run.keep_pacts()
	check(run.debt == TuneS.PACT_OWED, "still owed as the board opens")
	check(run.pay_debt(100, 301) == 101, "half the gain is taken (rounded against you)")
	check(run.debt == TuneS.PACT_KEPT and run.pay_debt(100, 301) == 0, "once")
	run.debt = TuneS.PACT_OWED
	check(run.pay_debt(100, 60) == 0 and run.debt == TuneS.PACT_KEPT, "a losing pour pays none")
	# Through the result screen.
	run.debt = TuneS.PACT_OWED
	run.balls = 0
	run.banked = 0
	var result := {"start": 100, "final": 300, "mult": 3.0, "board": "t", "jackpot": false}
	game.autoplay = false
	game._on_dropper_finished(result)
	check(int(result["debt"]) == 100 and int(result["final"]) == 200, "the result shows the debt")
	check(run.balls == 200 and is_equal_approx(float(result["mult"]), 2.0), "and banks the rest")
	game.state = "combat"
	game.screens.hide_all()
	_pacts_plain()


func _test_pact_sieve() -> void:
	## A board with nothing to throw is skipped: the pacts are still kept.
	_pacts_plain()
	UpgradesS.apply(run, "ember_pact")
	run.pact_shop = false
	UpgradesS.apply(run, "debt_pact")
	run.banked = run.balls
	run.jar = 0
	run.bank_rate = 0.0
	game._on_dropper_ready(run.wave)
	await settle()
	check(run.ember == TuneS.PACT_KEPT, "a skipped board keeps Ember Pact")
	check(run.debt == TuneS.PACT_KEPT, "and settles Debt Pact for nothing")
	check(not run.pact_shop, "the next shop may offer a pact again")
	if game.dropper != null:
		game.hud.dropper = null
		game.dropper.queue_free()
		game.dropper = null
	await settle()
