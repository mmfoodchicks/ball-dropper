extends "res://tests/playtest_sieve2.gd"
## The boss's fourth phase, Nightfall (docs/THREATS_PLAN.md section 5).


func test_night() -> void:
	await settle()
	_finished = true
