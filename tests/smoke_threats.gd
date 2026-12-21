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


func _test_texts() -> void:
	for ring in range(1, 8):
		var line: String = ThreatsS.twist(ring)
		_report.call(line != "" and line.length() <= 44, "ring %d says what it adds" % ring)
	for id: String in ThreatsS.POWERS:
		_report.call(ThreatsS.TIPS.has(id), "%s has a tip" % id)
	for id: String in ThreatsS.TIPS:
		var tip: Array = ThreatsS.TIPS[id]
		_report.call(tip[0] != "" and tip[1].length() <= 60, "%s: the tip fits" % id)
