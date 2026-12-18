extends RefCounted
## Item checks for tests/smoke.gd that need no arena (split out to keep
## files short): the batch-1 items built in D2b-ii (docs/ITEM_WEB.md
## section 6). Arena cases are in tests/playtest_items.gd.

const BalanceS := preload("res://src/balance.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")
const RunStateS := preload("res://src/run_state.gd")
const TuneS := preload("res://src/item_tuning.gd")
const UpgradePoolS := preload("res://src/upgrades.gd")

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_test_numbers()
	_test_oath_and_bank()
	_test_late_shop()
	_test_oath_gates()
	_test_pals()
	_test_batch2()
	_test_pacts()


func _test_numbers() -> void:
	# Red Line: nothing above 60% of the clock, full in the last fifth.
	_report.call(TuneS.red_line(1.0, false, true) == 0.0, "red line: nothing at the start")
	_report.call(TuneS.red_line(0.6, false, true) == 0.0, "red line: nothing at 60% left")
	_report.call(is_equal_approx(TuneS.red_line(0.4, false, true), 0.3), "red line: +30% at 40%")
	_report.call(is_equal_approx(TuneS.red_line(0.2, false, true), 0.6), "red line: +60% at 20%")
	_report.call(is_equal_approx(TuneS.red_line(0.05, false, true), 0.6), "red line: +60% after")
	_report.call(is_equal_approx(TuneS.red_line(1.0, true, false), 0.6), "red line: frenzy")
	_report.call(TuneS.red_line(0.1, false, false) == 0.0, "red line: nothing with no clock")
	# Hot Barrel: up to +30% when hot; nothing without it.
	var r = RunStateS.build("ranger", {}, {})
	_report.call(TuneS.hot_rate(3.0, r, 1.0) == 3.0, "no hot barrel, no heat bonus")
	UpgradePoolS.apply(r, "hot_barrel")
	_report.call(r.hot_barrel, "hot barrel is set")
	_report.call(is_equal_approx(TuneS.hot_rate(3.0, r, 1.0), 3.9), "hot barrel: +30% hot")
	_report.call(is_equal_approx(TuneS.hot_rate(3.0, r, 0.5), 3.45), "hot barrel: +15% warm")
	_report.call(TuneS.hot_rate(3.0, r, 0.0) == 3.0, "hot barrel: nothing cold")
	_report.call(TuneS.hot_rate(11.0, r, 1.0) == 12.0, "hot barrel: never past the ceiling")
	_report.call(
		TuneS.HOT_CEIL == UpgradePoolS.CEILS["fire_rate"], "hot barrel's ceiling is the shop's"
	)
	# One copy each, but Ball Bank (two).
	for id: String in [
		"doubling_gate",
		"hot_barrel",
		"crowd_surfer",
		"red_line",
		"ball_feed",
		"borrowed_time",
		"gatekeepers_oath"
	]:
		_report.call(UpgradePoolS.max_stacks(UpgradePoolS.find(id)) == 1, "%s: one copy" % id)
	_report.call(UpgradePoolS.max_stacks(UpgradePoolS.find("ball_bank")) == 2, "ball bank: two")
	for id: String in ["borrowed_time", "gatekeepers_oath"]:
		_report.call(UpgradePoolS.find(id)["stage"] == "clock", "%s is a clock item" % id)
	_report.call(UpgradePoolS.STAGE_COLORS.has("clock"), "the clock stage has a colour")


func _test_oath_and_bank() -> void:
	var r = RunStateS.build("ranger", {}, {})
	r.oath_step(true)
	_report.call(r.oath == 0, "no oath, no gates stored")
	UpgradePoolS.apply(r, "gatekeepers_oath")
	for i in 3:
		r.oath_step(true)
	_report.call(r.oath == 1 and TuneS.OATH_MAX_X2 == 1, "oath: one ×2 gate at most")
	r.oath_step(false)
	_report.call(r.oath == 0, "oath: running out of time loses it")
	for i in 4:
		r.oath_step(false)
	_report.call(r.oath == -TuneS.OATH_MAX_MINUS, "oath: at most two −30 gates (Fable)")
	r.oath_step(true)
	_report.call(r.oath == -1, "oath: a clear in time takes a −30 back")
	# Ball Bank: the balls kept back since the last Sieve earn 10%.
	var b = RunStateS.build("ranger", {}, {})
	b.balls = 300
	b.banked = 200
	_report.call(b.bank_interest() == 0, "no ball bank, no interest")
	UpgradePoolS.apply(b, "ball_bank")
	var gain: int = b.bank_interest()
	_report.call(gain == 20 and b.balls == 320, "ball bank: 10% of the 200 kept back")
	_report.call(b.banked == 220 and b.sieve_throw() == 100, "and it is kept back, not thrown")
	UpgradePoolS.apply(b, "ball_bank")
	b.banked = 100
	_report.call(b.bank_interest() == 20, "two copies: 20%")
	b.banked = 0
	_report.call(b.bank_interest() == 0, "nothing kept back, nothing earned")


func _test_late_shop() -> void:
	# After the last Sieve only the boss is left: no clock, no board.
	var r = RunStateS.build("ranger", {}, {})
	r.wave = r.dropper_waves().back()
	var late_dead := ["red_line", "borrowed_time", "gatekeepers_oath", "ball_bank", "ball_feed"]
	for id: String in late_dead:
		_report.call(not UpgradePoolS.eligible(r, UpgradePoolS.find(id)), "%s: not at the end" % id)
	for id: String in ["hot_barrel", "crowd_surfer", "doubling_gate"]:
		_report.call(UpgradePoolS.eligible(r, UpgradePoolS.find(id)), "%s: still at the end" % id)
	r.wave = 1
	for id: String in late_dead:
		_report.call(UpgradePoolS.eligible(r, UpgradePoolS.find(id)), "%s: offered early" % id)


func _test_oath_gates() -> void:
	## Gatekeeper's gates follow the lane rules on every board (section 6):
	## only on still levels of two or more lanes; a ×2 never replaces a
	## multiplier or a "?"; a −30 never takes an empty lane.
	var placed_good := 0
	var placed_bad := 0
	var empty_taken := 0
	var catalogue: Array = BoardGenS.catalogue()
	for seed_i in 120:
		var def: Dictionary = catalogue[seed_i % catalogue.size()]
		var oath: int = [2, 1, -1, -2][seed_i % 4]
		var hacker := seed_i % 8 >= 4
		var opts := {"board": def["id"], "sieve": seed_i % 3, "hacker": hacker}
		var rng_a := RandomNumberGenerator.new()
		rng_a.seed = 7000 + seed_i
		var plain := BoardGenS.setup(rng_a, opts)
		opts["oath"] = oath
		var rng_b := RandomNumberGenerator.new()
		rng_b.seed = 7000 + seed_i
		var sworn := BoardGenS.setup(rng_b, opts)
		var tag := "oath %d seed %d (%s)" % [oath, seed_i, def["id"]]
		var lanes := {}
		for si in sworn["slots"].size():
			var t := int(sworn["slot_tier"][si])
			lanes[t] = int(lanes.get(t, 0)) + 1
		var before := {}
		for gate: Dictionary in plain["gates"]:
			before[int(gate["slot"])] = gate
		# Lanes an oath gate may take, and the levels they are on.
		var open_lanes := 0
		var open_levels := {}
		for si in sworn["slots"].size():
			var t := int(sworn["slot_tier"][si])
			if t <= 0 or int(lanes[t]) < 2 or (sworn["slot_motion"][si] as Vector3).x > 0.0:
				continue
			var was: Dictionary = before.get(si, {})
			var ok := was.is_empty() if oath > 0 else false
			if not was.is_empty():
				ok = was["type"] != "mult" and not was["hidden"]
			if ok:
				open_lanes += 1
				open_levels[t] = true
		var oaths: Array = sworn["gates"].filter(func(g: Dictionary) -> bool: return g["oath"])
		_report.call(
			oaths.size() == mini(absi(oath), open_lanes),
			"%s: %d oath gates (got %d)" % [tag, mini(absi(oath), open_lanes), oaths.size()]
		)
		var levels := {}
		for gate: Dictionary in oaths:
			var si := int(gate["slot"])
			var t := int(sworn["slot_tier"][si])
			_report.call(t > 0 and int(lanes[t]) >= 2, "%s: on a level of 2+ lanes" % tag)
			_report.call(not gate.has("amp"), "%s: never on a moving slot" % tag)
			_report.call(not gate["hidden"], "%s: never a ?" % tag)
			var was: Dictionary = before.get(si, {})
			if not was.is_empty():
				_report.call(
					was["type"] != "mult" and not was["hidden"], "%s: never over a × or ?" % tag
				)
			if oath > 0:
				placed_good += 1
				levels[t] = int(levels.get(t, 0)) + 1
				_report.call(
					gate["type"] == "mult" and int(gate["value"]) == 2, "%s: a ×2 gate" % tag
				)
				if was.is_empty():
					empty_taken += 1
			else:
				placed_bad += 1
				var want := TuneS.OATH_MINUS
				if hacker:
					want = int(ceil(want / 2.0))
				_report.call(
					gate["type"] == "sub" and int(gate["counter"]) == want,
					"%s: a −%d gate (got %s %d)" % [tag, want, gate["type"], int(gate["counter"])]
				)
				_report.call(not was.is_empty(), "%s: a −30 never takes an empty lane" % tag)
		if oath < 0:
			_report.call(
				sworn["gates"].size() == plain["gates"].size(), "%s: −30s add no gates" % tag
			)
		if oath == 2 and oaths.size() == 2 and open_levels.size() >= 2:
			# Two ×2 gates share a level only when no other level can take one.
			_report.call(levels.size() == 2, "%s: two ×2 gates on two levels" % tag)
	_report.call(placed_good >= 80, "oath ×2 gates were placed (%d)" % placed_good)
	_report.call(placed_bad >= 60, "oath −30 gates were placed (%d)" % placed_bad)
	_report.call(empty_taken > 0, "a ×2 takes an empty lane when there is one (%d)" % empty_taken)


func _test_pals() -> void:
	## The companions' rules (D2c; arena cases in tests/playtest_pals.gd).
	var bodies := ["gun_drone", "ghost", "fetch_drone", "guard_pup", "plinko_pal"]
	for id: String in bodies + ["medic", "courier_drone", "overclock"]:
		var def: Dictionary = UpgradePoolS.find(id)
		_report.call(def["stage"] == "companion", "%s is a companion" % id)
	_report.call(UpgradePoolS.STAGE_COLORS.has("companion"), "companions have a colour")
	for id: String in bodies + ["medic", "courier_drone"]:
		_report.call(UpgradePoolS.max_stacks(UpgradePoolS.find(id)) == 3, "%s: three copies" % id)
	var oc: Dictionary = UpgradePoolS.find("overclock")
	_report.call(UpgradePoolS.max_stacks(oc) == 1, "overclock: one copy")
	_report.call(oc.get("needs", "") == "companions", "overclock needs a companion")
	_report.call(
		TuneS.medic_heal(1) == 0.03 and TuneS.medic_heal(3) == 0.06, "medic: 3%, then +1.5%"
	)
	_report.call(TuneS.courier_chance(0) == 0.0, "no courier, no parcels")
	_report.call(is_equal_approx(TuneS.courier_chance(3), 0.8), "courier: 40%, then +20%")
	# Six bodies at most: the shop stops offering more, but still the
	# Courier, Overclock and a second Medic.
	var r = RunStateS.build("ranger", {}, {})
	for id: String in ["gun_drone", "gun_drone", "gun_drone", "ghost", "ghost", "medic"]:
		UpgradePoolS.apply(r, id)
	_report.call(r.pal_bodies() == 6 and r.companions == 6, "six bodies (%d)" % r.pal_bodies())
	for id: String in ["fetch_drone", "guard_pup", "plinko_pal", "ghost"]:
		_report.call(not UpgradePoolS.eligible(r, UpgradePoolS.find(id)), "%s: no room" % id)
	for id: String in ["courier_drone", "overclock", "medic"]:
		_report.call(UpgradePoolS.eligible(r, UpgradePoolS.find(id)), "%s: still offered" % id)
	var r2 = RunStateS.build("ranger", {}, {})
	for id: String in ["gun_drone", "gun_drone", "gun_drone", "ghost", "ghost", "plinko_pal"]:
		UpgradePoolS.apply(r2, id)
	_report.call(
		not UpgradePoolS.eligible(r2, UpgradePoolS.find("medic")), "a first medic: no room"
	)
	# Parcels are "+X%" in the summed tier.
	var p = RunStateS.build("ranger", {}, {})
	var dmg0: float = p.dmg
	p.parcels = {"dmg": 0.05}
	UpgradePoolS.recompute(p)
	_report.call(is_equal_approx(p.dmg, dmg0 * 1.05), "a parcel adds to damage's +X%")
	UpgradePoolS.apply(p, "heavy_slug")
	_report.call(is_equal_approx(p.dmg, dmg0 * 1.40), "summed with the items' (+35% +5%)")


func _test_batch2() -> void:
	## Batch 2's data (D4; arena cases in tests/playtest_batch2.gd).
	var stages := {
		"pattern": ["echo_step", "spiral_barrel", "burst_trigger"],
		"feed":
		["clean_barrel", "gold_round", "opening_shot", "stare_down", "straggler", "spotless"],
		"flight": ["hang_fire", "slipstream", "long_shot", "swell_shot"],
		"hit": ["eggshell", "near_miss", "undertow", "wildfire", "cork", "grab_bag"],
	}
	var n := 0
	for stage: String in stages:
		for id: String in stages[stage]:
			n += 1
			var def: Dictionary = UpgradePoolS.find(id)
			_report.call(not def.is_empty() and def["stage"] == stage, "%s: %s" % [id, stage])
			var icon := "res://assets/sprites/items/%s.png" % id
			_report.call(ResourceLoader.exists(icon), "%s has an icon" % id)
			_report.call(str(def.get("text", "")).length() <= 108, "%s: card fits" % id)
	_report.call(n == 19, "D4a-i: 19 items")
	for id: String in ["spiral_barrel", "undertow"]:
		_report.call(UpgradePoolS.max_stacks(UpgradePoolS.find(id)) == 2, "%s: two copies" % id)
	_report.call(UpgradePoolS.find("wildfire").get("needs", "") == "burn", "wildfire needs burn")
	var r = RunStateS.build("ranger", {}, {})
	var dmg0: float = r.dmg
	var speed0: float = r.bullet_speed
	UpgradePoolS.apply(r, "eggshell")
	_report.call(is_equal_approx(r.dmg, dmg0 * 1.4) and r.eggshell, "eggshell: +40%")
	UpgradePoolS.apply(r, "burst_trigger")
	_report.call(is_equal_approx(r.dmg, dmg0 * 1.55) and r.burst_fire, "burst: +15%, summed")
	UpgradePoolS.apply(r, "swell_shot")
	_report.call(is_equal_approx(r.bullet_speed, speed0 * 0.8), "swell: shots 20% slower")
	UpgradePoolS.apply(r, "spiral_barrel")
	UpgradePoolS.apply(r, "spiral_barrel")
	_report.call(r.spiral_shots == 4, "two spirals: four sweeping shots")
	for f: String in ["echo_step", "gold_round", "near_miss", "cork", "grab_bag", "undertow"]:
		_report.call(f in UpgradePoolS.FIELDS, "%s is a rebuilt field" % f)
	# D4a-ii, the body items: one copy each.
	var body := [
		"pocket_shield",
		"small_frame",
		"last_gasp",
		"long_stride",
		"skittish",
		"headlong",
		"back_wall",
		"brimful",
		"startle",
		"return_sender",
		"stomp_boots"
	]
	for id: String in body:
		var def: Dictionary = UpgradePoolS.find(id)
		_report.call(not def.is_empty() and def["stage"] == "body", "%s: body" % id)
		_report.call(UpgradePoolS.max_stacks(def) == 1, "%s: one copy" % id)
		var icon := "res://assets/sprites/items/%s.png" % id
		_report.call(ResourceLoader.exists(icon), "%s has an icon" % id)
		_report.call(str(def.get("text", "")).length() <= 108, "%s: card fits" % id)
	_report.call(body.size() == 11, "D4a-ii: 11 items")
	var s = RunStateS.build("ranger", {}, {})
	var hp0: float = s.max_hp
	UpgradePoolS.apply(s, "small_frame")
	_report.call(is_equal_approx(s.hero_scale, 0.7), "small frame: 30% smaller")
	_report.call(is_equal_approx(s.max_hp, hp0 * 0.85), "small frame: −15% max HP")
	for f: String in ["pocket_shield", "hero_scale", "brimful", "startle", "stomp_boots"]:
		_report.call(f in UpgradePoolS.FIELDS, "%s is a rebuilt field" % f)
	# D4b-i, the new combat systems: one copy each.
	var systems := {
		"blight": "hit",
		"static_charge": "hit",
		"cinder_trail": "body",
		"scorched_earth": "body",
		"afterimage": "body",
		"masons_trowel": "body",
		"second_hand": "clock",
		"snooze": "clock"
	}
	for id: String in systems:
		var def: Dictionary = UpgradePoolS.find(id)
		_report.call(not def.is_empty() and def["stage"] == systems[id], "%s: stage" % id)
		_report.call(UpgradePoolS.max_stacks(def) == 1, "%s: one copy" % id)
		var icon := "res://assets/sprites/items/%s.png" % id
		_report.call(ResourceLoader.exists(icon), "%s has an icon" % id)
		_report.call(str(def.get("text", "")).length() <= 108, "%s: card fits" % id)
	_report.call(systems.size() == 8, "D4b-i: 8 items")
	_report.call(UpgradePoolS.find("scorched_earth").get("needs", "") == "blast", "scorch: blasts")
	for f: String in ["blight", "static_charge", "scorched", "trowel", "snooze"]:
		_report.call(f in UpgradePoolS.FIELDS, "%s is a rebuilt field" % f)
	_report.call(not "snooze_block" in UpgradePoolS.FIELDS, "the spent snooze isn't rebuilt")
	# D4b-ii, balls and the Sieve: one copy each, ball items.
	var balls := [
		"split_peg",
		"tight_gate",
		"ball_armour",
		"ball_rush",
		"ripe_balls",
		"ball_mines",
		"pick_me_up",
		"fools_gold",
		"sieve_echo",
		"bruise_jar"
	]
	for id: String in balls:
		var def: Dictionary = UpgradePoolS.find(id)
		_report.call(not def.is_empty() and def["stage"] == "balls", "%s: balls" % id)
		_report.call(UpgradePoolS.max_stacks(def) == 1, "%s: one copy" % id)
		_report.call(def.get("needs", "") == "", "%s: needs nothing" % id)
		var icon := "res://assets/sprites/items/%s.png" % id
		_report.call(ResourceLoader.exists(icon), "%s has an icon" % id)
		_report.call(str(def.get("text", "")).length() <= 108, "%s: card fits" % id)
		_report.call(id in UpgradePoolS.FIELDS, "%s is a rebuilt field" % id)
	_report.call(balls.size() == 10, "D4b-ii: 10 items")
	for f: String in ["echo", "jar", "jar_hits"]:
		_report.call(not f in UpgradePoolS.FIELDS, "%s is run state, not rebuilt" % f)
	# The helpers.
	_report.call(TuneS.armour(0) == 0.0 and is_equal_approx(TuneS.armour(99), 0.09), "armour")
	_report.call(is_equal_approx(TuneS.armour(100000), 0.25), "armour: up to −25%")
	_report.call(
		TuneS.ripe_share(1.99) == 0.0 and is_equal_approx(TuneS.ripe_share(2.0), 0.1), "ripe"
	)
	_report.call(is_equal_approx(TuneS.ripe_share(60.0), 0.3), "ripe: up to +30%")
	_report.call(is_equal_approx(TuneS.echo_share(0.3), 0.03), "echo: a whole 10% counts")
	_report.call(TuneS.echo_share(-0.5) == 0.0, "echo: never below 0")
	var jar = RunStateS.build("ranger", {}, {})
	jar.wave = 4
	jar.jar_hit()
	_report.call(jar.jar == 0, "no jar, no balls")
	jar.bruise_jar = true
	for i in 12:
		jar.jar_hit()
	_report.call(jar.jar == 40 and jar.jar_hits == 10, "the jar: 10 hits a block")


func _test_pacts() -> void:
	## D4b-iii's data and rules (live cases in tests/playtest_d4b3.gd).
	var r = RunStateS.build("ranger", {}, {})
	UpgradePoolS.snapshot(r)
	var price: int = r.upgrade_price()
	for id: String in ["ember_pact", "blood_oath", "debt_pact"]:
		var def: Dictionary = UpgradePoolS.find(id)
		_report.call(UpgradePoolS.is_pact(def), "%s: a pact" % id)
		_report.call(UpgradePoolS.max_stacks(def) == 1, "%s: one copy" % id)
		_report.call(UpgradePoolS.price_of(r, def) == 0, "%s: free" % id)
		_report.call(not UpgradePoolS.is_staple(def), "%s: not a staple" % id)
		var icon := "res://assets/sprites/items/%s.png" % id
		_report.call(ResourceLoader.exists(icon), "%s has an icon" % id)
		_report.call(str(def.get("text", "")).length() <= 108, "%s: card fits" % id)
	_report.call(UpgradePoolS.STAGE_COLORS.has("pact"), "pact cards have a colour")
	for f: String in ["ember", "blood", "debt", "pact_shop"]:
		_report.call(not f in UpgradePoolS.FIELDS, "%s is run state, not rebuilt" % f)
	UpgradePoolS.apply(r, "debt_pact")
	_report.call(r.upgrade_price() == price, "a pact doesn't raise the price")
	_report.call(r.balls == TuneS.DEBT_BALLS and r.banked == r.balls, "the loan is banked")
	_report.call(not UpgradePoolS.eligible(r, UpgradePoolS.find("ember_pact")), "one a shop")
	r.pact_shop = false
	_report.call(UpgradePoolS.eligible(r, UpgradePoolS.find("ember_pact")), "the next shop may")
	r.wave = r.dropper_waves().back()
	_report.call(not UpgradePoolS.eligible(r, UpgradePoolS.find("ember_pact")), "not the last")
	_report.call(r.pay_debt(0, 1000) == 500, "Debt Pact: half the gain")
	_report.call(r.pay_debt(0, 1000) == 0, "paid once")
	# No farm: the 300 never reach a Sieve (banked), and it is one copy.
	_report.call(r.sieve_throw() == 0, "the loan is never thrown")
