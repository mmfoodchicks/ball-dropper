extends RefCounted
## The rings' names, twists and rewards that need no scene
## (docs/THREATS_PLAN.md sections 1 and 5).

const StoryS := preload("res://src/story.gd")
const ThreatsS := preload("res://src/threats.gd")

## The widest line the 480 px panels hold (smoke.gd checks the same).
const LINE := 44

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_rings()
	_memories()
	_twists()


func _check(ok: bool, label: String) -> void:
	_report.call(ok, "story: " + label)


func _rings() -> void:
	var want := {
		4: ["THE HEARTWARD", "THE LAST ENGINEER"],
		5: ["THE EMBERHEART", "THE TWICE-LIT"],
		6: ["THE LONG NIGHT", "THE UNLIT"],
		7: ["THE LONG NIGHT 2", "THE UNLIT"],
		9: ["THE LONG NIGHT 4", "THE UNLIT"],
	}
	for ring: int in want:
		var info: Dictionary = StoryS.area_info(ring)
		_check(info["name"] == want[ring][0], "ring %d is %s" % [ring, want[ring][0]])
		_check(StoryS.boss_name(ring, false) == want[ring][1], "ring %d's Warden" % ring)
		_check(StoryS.boss_name(ring, true) == "THE ECLIPSE", "ring %d's mega boss" % ring)
	var seen := {}
	for ring: Dictionary in StoryS.RINGS:
		for key: String in ["name", "boss", "intro"]:
			_check(not seen.has(ring[key]), "no two rings share %s" % ring[key])
			seen[ring[key]] = true


func _memories() -> void:
	var steps: int = StoryS.steps_per_ring()
	_check(
		StoryS.MEMORIES.size() == StoryS.RINGS.size() * steps,
		"%d memories for %d rings" % [StoryS.MEMORIES.size(), StoryS.RINGS.size()]
	)
	var seen := {}
	for text: String in StoryS.MEMORIES:
		_check(not seen.has(text), "told once: %s" % text)
		_check(text.split("\n").size() == 2, "a memory is two lines: %s" % text)
		seen[text] = true
	# The last ring with its own name ends the written arc.
	_check(
		StoryS.memory(StoryS.memories_found(7, 0)) == StoryS.MEMORIES[-1],
		"clearing The Long Night tells the last memory"
	)
	_check(
		StoryS.memory(StoryS.memories_found(7, 1)) == StoryS.ENDLESS_MEMORIES[0],
		"the endless lines start in ring 7"
	)


func _twists() -> void:
	## A cleared ring says what the next one adds, in ThreatsS's words.
	for ring in range(2, 10):
		var lines: Array = StoryS.mega_win_lines(ring)
		_check(ThreatsS.twist(ring) in lines, "ring %d's twist when it opens" % ring)
		_check(
			(
				lines.find(ThreatsS.twist(ring))
				> lines.find("Next: %s" % StoryS.area_info(ring)["name"])
			),
			"ring %d: the twist comes after its name" % ring
		)
		for line: String in "\n".join(lines).split("\n"):
			_check(line.length() <= LINE, "fits: %s" % line)
