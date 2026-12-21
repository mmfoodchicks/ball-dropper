extends "res://tests/playtest_night.gd"
## The first-time tips, the ring twists on the map and the story, and what a
## Long Night run pays (docs/THREATS_PLAN.md sections 1 and 5).
## tests/playtest.tscn runs this script, which inherits every other case.


func test_tips() -> void:
	await settle()
	_finished = true
