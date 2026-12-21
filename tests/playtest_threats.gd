extends "res://tests/playtest_d4b3.gd"
## The F4 threats in a live fight (docs/THREATS_PLAN.md sections 2, 3 and
## 5): elite powers, the four new enemies and corrupted waves.


func test_threats() -> void:
	await settle()
	_finished = true
