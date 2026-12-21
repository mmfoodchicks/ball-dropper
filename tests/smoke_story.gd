extends RefCounted
## The rings' names, twists and rewards that need no scene
## (docs/THREATS_PLAN.md sections 1 and 5).

const StoryS := preload("res://src/story.gd")
const ThreatsS := preload("res://src/threats.gd")

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
