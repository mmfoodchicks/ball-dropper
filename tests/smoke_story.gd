extends RefCounted
## The rings' names, twists and rewards that need no scene
## (docs/THREATS_PLAN.md sections 1 and 5), and what a run that falls short
## or is given up pays (docs/PHASE_F_PLAN.md).

const BalanceS := preload("res://src/balance.gd")
const GearS := preload("res://src/gear.gd")
const MenuTextsS := preload("res://src/ui/menu/menu_texts.gd")
const MetaS := preload("res://src/autoload/meta.gd")
const RunPayS := preload("res://src/run_pay.gd")
const RunStateS := preload("res://src/run_state.gd")
const StoryS := preload("res://src/story.gd")
const ThreatsS := preload("res://src/threats.gd")

## The widest line the 480 px panels hold (smoke.gd checks the same).
const LINE := 44

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_title()
	_rings()
	_memories()
	_twists()
	_fall_gold()
	_pay()
	_pay_order()
	_run_log()


func _check(ok: bool, label: String) -> void:
	_report.call(ok, "story: " + label)


func _title() -> void:
	## One name everywhere, and the package keeps its old id: a new one would
	## install beside the old app and leave the saves behind.
	var game_name := str(ProjectSettings.get_setting("application/config/name"))
	_check(game_name == "Who Broke the Sun?", "the project's name: %s" % game_name)
	_check(str(MenuTextsS.BLOCKS["credits"][0][1]).begins_with(game_name), "the credits' name")
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "export presets load")
	var android := "preset.0.options"
	_check(presets.get_value(android, "package/name") == game_name, "the Android label")
	var id := str(presets.get_value(android, "package/unique_name"))
	_check(id == "com.mmfoodchicks.orbfallarena.playtest", "updates install over: %s" % id)
	# Computers name the save folder after the game unless told otherwise.
	var folder := OS.get_user_data_dir()
	_check(folder.ends_with("/app_userdata/Orbfall Arena"), "the save folder stays: %s" % folder)
	var version := str(ProjectSettings.get_setting("application/config/version"))
	_check(presets.get_value(android, "version/name") == version, "one version: %s" % version)


func _rings() -> void:
	var want := {
		4: ["THE HEARTWARD", "THE CHIEF ENGINEER"],
		5: ["THE HEART", "THE TWICE-LIT"],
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


# ---------------------------------------------------------------- the pay


func _fall_gold() -> void:
	var run = RunStateS.build("ranger", {"headstart": 10}, {}, {}, [], 5)
	_check(run.start_balls > 50 and run.balls == run.start_balls, "it starts with balls")
	_check(run.gold_balls() == 0, "which pay no gold")
	run.wave = 1
	_check(RunPayS.fall_gold(run, 0, 0.0, true) <= 3, "to start and quit pays next to nothing")
	run.balls += 300
	run.spend(320)
	_check(run.gold_balls() == 300, "every ball won counts, spent or not")
	run = RunStateS.new()
	run.balls = 400
	run.wave = 11
	_check(RunPayS.fall_gold(run, 10) == 11 * 12 + 17 * 20, "eleven waves and 400 balls")
	_check(RunPayS.fall_gold(run, 5) < RunPayS.fall_gold(run, 10), "fewer waves, a lower root")
	run.wave = 15
	var fell: int = RunPayS.fall_gold(run, 14)
	_check(RunPayS.fall_gold(run, 14, 0.5) == fell + 75, "half the boss's health pays 75")
	_check(RunPayS.fall_gold(run, 14, 3.0) == fell + 150, "all of it 150, and no more")
	run.balls = 1000
	var close: int = RunPayS.fall_gold(run, 14, 0.99)
	_check(close < BalanceS.victory_gold(1000, 0.01, 0.0), "a win pays more than any loss")
	# Every wave more pays more, and quitting never more than falling.
	for n in 20:
		run.wave = n + 1
		var falls: int = RunPayS.fall_gold(run, n)
		var quits: int = RunPayS.fall_gold(run, n, 0.0, true)
		_check(quits <= falls, "%d waves cleared: quitting pays %d of %d" % [n, quits, falls])
		_check((quits == falls) == (n >= BalanceS.GOLD_FULL_WAVES), "in full from wave ten on")
		run.wave = n + 2
		_check(RunPayS.fall_gold(run, n + 1) > falls, "%d waves: one more pays more" % n)
		_check(RunPayS.fall_gold(run, n + 1, 0.0, true) > quits, "quitting too")
	# Gold found on the way is paid in full either way.
	run.wave = 1
	run.balls = 0
	run.bonus_gold = 80
	_check(RunPayS.fall_gold(run, 0, 0.0, true) == 82, "found gold is no part of the share")
	# The lines name all of it, before the ring's and the Town's shares.
	run.wave = 15
	run.balls = 900
	run.treasure_gold = 50
	run.crit_gold_earned = 30
	var sum := 0
	for line: Array in RunPayS.fall_lines(run, 14, 0.4):
		sum += int(line[1])
		_check(("%s  %s" % line).length() <= LINE, "fits: %s" % str(line))
	_check(sum == RunPayS.fall_gold(run, 14, 0.4), "the lines add up")
	run.area = 6
	run.glow_bonus = 0.12
	var full := roundi(sum * BalanceS.area_gold_mult(6) * 1.12)
	_check(RunPayS.fall_gold(run, 14, 0.4) == full, "times the ring's and the Town's")
	_check(RunPayS.fall_lines(run, 14, 0.4).size() == 7, "seven lines at most")


func _pay() -> void:
	## Found on the way and won in The Long Night: how much, and named.
	var run = RunStateS.new()
	_check(RunPayS.found_shards(run) == 0, "nothing found, nothing paid")
	_check(RunPayS.found_lines(run).is_empty(), "and nothing listed")
	_check(RunPayS.gold_lines(run).is_empty(), "no treasure, no line")
	run.bonus_shards = 2
	run.treasure_gold = 120
	run.night_caches = 1
	var cache: int = ThreatsS.CACHE_SHARDS
	_check(RunPayS.found_shards(run) == 2 + cache, "treasure and cache Shards add up")
	_check(RunPayS.cache_stars(run) == [ThreatsS.CACHE_STAR], "a cache holds one copy")
	run.night_caches = 9
	_check(RunPayS.found_shards(run) == 2 + ThreatsS.CACHES * cache, "one cache a run at most")
	_check(RunPayS.cache_stars(run).size() == ThreatsS.CACHES, "and one copy")
	# What the arena sent does not matter, only the ring played.
	run.area = 1
	run.threat_ring = 6
	_check(RunPayS.win_shards(run.area) == 0, "--threats=6 in ring 1 pays as ring 1")
	for ring in range(1, 10):
		var night: bool = ring >= ThreatsS.RING_NIGHT
		var shards: int = ThreatsS.NIGHT_WIN_SHARDS if night else 0
		_check(RunPayS.win_shards(ring) == shards, "ring %d's win: %d more" % [ring, shards])
		var star: int = ThreatsS.NIGHT_WIN_STAR if night else 1
		_check(RunPayS.win_star(ring) == star, "ring %d's win: a %d-star copy" % [ring, star])
		_check(RunPayS.win_lines(ring).is_empty() != night, "ring %d names it" % ring)
	# A lost run never pays more than a win's own bonus (star N: 2^(N-1) copies).
	_check(ThreatsS.CACHES * cache <= ThreatsS.NIGHT_WIN_SHARDS, "a cache's Shard: a win's")
	_check(ThreatsS.CACHE_STAR < ThreatsS.NIGHT_WIN_STAR, "a cache's gear: less than a win's")
	var lines: Array = RunPayS.gold_lines(run) + RunPayS.found_lines(run) + RunPayS.win_lines(6)
	_check(lines.size() == 3 + ThreatsS.CACHES, "%d lines name them" % lines.size())
	for line: Array in lines:
		var text := "%s  %s" % line
		_check(text.length() <= LINE, "fits: %s" % text)


func _pay_order() -> void:
	## Clearing a ring wipes Shards and keeps gear, so what was found is paid
	## after it. A plain win and a loss pay it as well.
	var m = MetaS.new()
	m.save_path = "user://smoke_pay.json"
	m.wipe()
	m.area = 6
	m.materials = 7
	var run = RunStateS.new()
	run.night_caches = 1
	run.bonus_shards = 1
	m.record_boss_win(true)
	_check(m.area == 7 and m.materials == 0, "a clear wipes the Shards it held")
	m.add_rewards(0, RunPayS.found_shards(run))
	var found: Array = m.grant_gear("fern", RunPayS.cache_stars(run))
	_check(m.materials == 1 + ThreatsS.CACHE_SHARDS, "the run's own come through")
	_check(found.size() == 1 and int(found[0]["star"]) == ThreatsS.CACHE_STAR, "and its gear")
	var back = MetaS.new()
	back.save_path = m.save_path
	back.load_save()
	_check(back.materials == m.materials and back.gear.size() == m.gear.size(), "saved")
	_check(m.grant_gear("fern", []).is_empty(), "no cache, no copy")
	_check(m.grant_gear("nobody", [2]).is_empty(), "no copy for a hero without gear")
	# A win's own copy has the ring's stars; a loss keeps its 1-star one.
	m.gear = []
	var won: Array = m.grant_run_gear("fern", true, 15, true, RunPayS.win_star(6))
	_check(won.map(func(g): return int(g["star"])) == [ThreatsS.NIGHT_WIN_STAR, 5], "%s" % [won])
	var lost: Array = m.grant_run_gear("fern", false, 12, false, RunPayS.win_star(6))
	_check(lost.map(func(g): return int(g["star"])) == [1], "a loss: 1 star, as ever")
	m.wipe()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(m.save_path))
	m.free()
	back.free()


# ---------------------------------------------------------------- the run log


func _run_log() -> void:
	## The threats' columns come last, so a sheet of older rows still lines
	## up, and a log from before them loads and copies out.
	var cols: Array = MetaS.RUN_LOG_COLUMNS
	var added := [
		"thieves",
		"thieves_caught",
		"thief_lost",
		"mimic_bites",
		"corrupt_waves",
		"corrupt_clean",
		"night_caches",
		"treasure_gold",
		"treasure_shards",
		"hurt_by",
		"dawn",
		"clocks"
	]
	var old: int = cols.find("items") + 1
	_check(cols.slice(old) == added, "the log's new columns: %s" % [cols.slice(old)])
	_check(old == 29 and cols[0] == "t", "the old ones keep their places")
	var m = MetaS.new()
	m.save_path = "user://smoke_log.json"
	m.wipe()
	var f := FileAccess.open(m.run_log_path(), FileAccess.WRITE)
	f.store_string('[{"t": 5, "result": "loss", "ring": 2, "items": "pierce+blast"}]')
	f.close()
	m.load_save()
	_check(m.run_log.size() == 1, "an old log loads")
	m.log_run({"result": "win", "thieves": 2, "hurt_by": "boss:90/dark, cold:3"})
	var rows: PackedStringArray = m.run_log_text().split("\n")
	_check(rows.size() == 3, "a header and both runs")
	for row: String in rows:
		_check(row.split(",").size() == cols.size(), "%d cells: %s" % [cols.size(), row])
	_check(rows[1].ends_with("pierce+blast" + ",".repeat(added.size())), "blank where unknown")
	_check(rows[2].split(",")[cols.find("thieves")] == "2", "and filled where known")
	# Hurt by: the five worst, worst first, in whole points.
	_check(MetaS.worst_hurts({}) == "", "unhurt: blank")
	var hurt := {"boss": 90.4, "spitter": 7.0, "mimic": 30.6, "molten ground": 30.6}
	hurt.merge({"brute": 7.0, "other": 2.0, "boss hazard": 0.2})
	var text: String = MetaS.worst_hurts(hurt)
	_check(text == "boss:90/mimic:31/molten ground:31/brute:7/spitter:7", "the five worst: " + text)
	_check(MetaS.worst_hurts({"boss": 0.2}) == "", "less than a point is nothing")
	m.wipe()
	for path: String in [m.save_path, m.run_log_path()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.free()
