extends RefCounted
## The F4 threats' rules that need no arena (docs/THREATS_PLAN.md): which
## ring brings what, the elites' powers and the numbers' limits. Arena
## cases are in tests/playtest_threats.gd.

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_test_texts()
	_test_rings()
	_test_powers()
	_test_blocks()
	_test_limits()


func _test_texts() -> void:
	for ring in range(1, 8):
		var line: String = ThreatsS.twist(ring)
		_report.call(line != "" and line.length() <= 44, "ring %d says what it adds" % ring)
	for id: String in ThreatsS.POWERS:
		_report.call(ThreatsS.TIPS.has(id), "%s has a tip" % id)
	for id: String in ThreatsS.TIPS:
		var tip: Array = ThreatsS.TIPS[id]
		_report.call(tip[0] != "" and tip[1].length() <= 60, "%s: the tip fits" % id)


func _test_rings() -> void:
	## Each ring adds to the one before, and past the last nothing is lost.
	_report.call(ThreatsS.power_chance(1, 9) == 0.0, "no powers in ring 1")
	_report.call(ThreatsS.power_chance(0, 9) == 0.0, "nor with the threats off")
	_report.call(ThreatsS.power_chance(6, 1) == 0.0, "nor in a run's first wave")
	var last := 0.0
	for ring in range(2, 7):
		var chance: float = ThreatsS.power_chance(ring, 5)
		_report.call(chance > last and chance < 0.7, "ring %d: more powers (%.2f)" % [ring, chance])
		last = chance
	_report.call(ThreatsS.power_chance(9, 5) == last, "later rings keep ring 6's")
	var most := {}
	for ring in range(1, 8):
		most[ring] = 0
		for i in 100:
			most[ring] = maxi(most[ring], ThreatsS.power_count(ring, i / 100.0))
	_report.call(most[2] == 1 and most[4] == 1, "one power up to ring 4")
	_report.call(most[5] == 2, "two in ring 5")
	_report.call(most[6] == 3 and most[7] == 3, "three from ring 6")
	for ring: int in ThreatsS.POWER_COUNTS:
		var total := 0.0
		for odds: float in ThreatsS.POWER_COUNTS[ring]:
			total += odds
		_report.call(is_equal_approx(total, 1.0), "ring %d: the odds add up" % ring)


func _test_powers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var elites: Array = BalanceS.ENEMY_KINDS.keys().filter(
		func(k): return BalanceS.ENEMY_KINDS[k]["class"] == "elite"
	)
	for kind: String in ThreatsS.NOT_FOR:
		_report.call(kind in elites, "%s is an elite" % kind)
	var three := 0
	for kind: String in elites:
		var pool: Array = ThreatsS.POWERS.keys().filter(func(p): return ThreatsS.fits(kind, p))
		_report.call(
			pool.is_empty() == (kind in ThreatsS.EXTRAS), "%s: powers to choose from" % kind
		)
		for i in 200:
			var barred: Array = ["molten"] if i % 2 == 0 else []
			var got: Array = ThreatsS.roll_powers(kind, 1 + i % 3, rng, barred)
			var families := {}
			var ok := got.size() <= 1 + i % 3
			for id: String in got:
				var family: String = ThreatsS.POWERS[id]["family"]
				ok = ok and ThreatsS.fits(kind, id) and id not in barred
				ok = ok and not families.has(family)
				families[family] = true
			if kind not in ThreatsS.EXTRAS:
				ok = ok and not got.is_empty()
			three += 1 if got.size() == 3 else 0
			if not ok:
				_report.call(false, "%s: %s breaks the rules" % [kind, got])
				break
	_report.call(three > 0, "three powers do come together (%d)" % three)
	for id: String in ThreatsS.POWERS:
		_report.call(ThreatsS.POWERS[id]["family"] in ThreatsS.FAMILIES, "%s has a family" % id)


func _test_blocks() -> void:
	## A block's surprises: never the run's first wave, never the boss's.
	_report.call(ThreatsS.block_waves(1, [5, 10, 15], 15) == [2, 3, 4, 5], "the first block")
	_report.call(ThreatsS.block_waves(6, [5, 10, 15], 15) == [6, 7, 8, 9, 10], "the second")
	_report.call(ThreatsS.block_waves(11, [5, 10, 15], 15) == [11, 12, 13, 14], "not the boss's")


func _test_limits() -> void:
	var slowest := INF
	for id: String in BalanceS.CHARACTERS:
		slowest = minf(slowest, float(BalanceS.CHARACTERS[id]["speed"]))
	_report.call(ThreatsS.HASTE_TOP < slowest, "a sprint never outruns a hero")
	_report.call(ThreatsS.THIEF_TOP < slowest, "nor does a Ball Thief")
	_report.call(ThreatsS.NIGHTFALL_PACE < slowest * 1.3, "Nightfall's ring can be left in time")
	_report.call(ThreatsS.touch_take(0) == 0, "an empty pocket has nothing to take")
	_report.call(ThreatsS.touch_take(2) == 2, "nor more than there is")
	_report.call(ThreatsS.touch_take(200) == 20, "a tenth as a rule")
	_report.call(ThreatsS.touch_take(5000) == ThreatsS.THIEF_TOUCH_MAX, "with a limit")
	_report.call(ThreatsS.treasure_mult(0.4) == 1, "a treasure ball never pays less than its gold")
	_report.call(ThreatsS.treasure_mult(6.0) == 6, "the × gates multiply it")
	_report.call(ThreatsS.treasure_mult(90.0) == ThreatsS.TREASURE_CAP, "up to a limit")
	_report.call(is_equal_approx(ThreatsS.pay_mult(0), 1.0), "no powers, plain pay")
	_report.call(is_equal_approx(ThreatsS.pay_mult(3), 1.75), "three pay three quarters more")
	_report.call(ThreatsS.CACHE_STAR < ThreatsS.NIGHT_WIN_STAR, "a cache pays less than a win")
	_report.call(ThreatsS.CORRUPT_FROM_WAVE > 5, "no corrupted wave in the first block")
