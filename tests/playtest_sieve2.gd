extends "res://tests/playtest_threats.gd"
## The Sieve's treasure ball and cursed gate (docs/THREATS_PLAN.md
## section 4) in a live run.


func test_sieve2() -> void:
	await settle()
	_finished = true
