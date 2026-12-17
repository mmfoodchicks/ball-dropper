class_name Story
extends RefCounted
## The plot, such as it is. You are an orb wrangler of the Orb Wranglers'
## Union, Local 15 (contract: 15 waves per shift). Count Tilt, a sentient
## pinball machine in a cape, stole every ball in the arcade multiverse
## "for tax reasons". Each area's manager guards the loot; beat them enough
## times and they call Tilt in for a 20-wave overtime shift (the mega run).
## Beat Tilt and head office transfers you to the next sector, confiscating
## your gear as company property (the area wipe). Tilt always escapes.
##
## Pure data and lookups; screens.gd and arena.gd call these at milestones.
## Lines are kept short to fit a 480 px wide portrait screen.

const BalanceS := preload("res://src/balance.gd")

const MEGA_BOSS := "COUNT TILT"

const PREMISE := (
	"You are an orb wrangler of the Orb Wranglers'\n"
	+ "Union, Local 15. Contract: 15 waves a shift.\n"
	+ "Count Tilt, a pinball machine in a cape, has\n"
	+ "stolen every ball in the arcade multiverse.\n"
	+ "Beat an area's manager enough times and\n"
	+ "they'll call him in for a 20-wave overtime\n"
	+ "shift. Beat Tilt and head office moves you\n"
	+ "on, keeping your gear (company property).\n"
	+ "Tilt always escapes. That's capitalism."
)

const AREAS := [
	{
		"name": "THE BARGAIN BIN",
		"boss": "MANAGER GRUMBLE",
		"intro":
		(
			"Count Tilt, a pinball machine in a cape,\n"
			+ 'stole every ball in the arcade "for tax\n'
			+ 'reasons". Union rule 15: get them back.'
		),
	},
	{
		"name": "THE PRIZE COUNTER WASTES",
		"boss": "REGIONAL MANAGER PIP",
		"intro":
		(
			"Head office moved you here and kept your\n"
			+ "gear. Tilt robbed this sector too. The\n"
			+ "prize tickets out here have gone feral."
		),
	},
	{
		"name": "THE HIGH-SCORE HEAVENS",
		"boss": "THE VP OF FUN",
		"intro":
		(
			"Where initials go when they die. Tilt's\n"
			+ "goons keep spelling rude words on the\n"
			+ "leaderboard. This cannot stand."
		),
	},
	{
		"name": "THE COIN SLOT ABYSS",
		"boss": "THE BOARD OF DIRECTORS",
		"intro":
		(
			"Nobody comes back from the coin slot.\n"
			+ "Except you. Every single time. Tilt is\n"
			+ "running out of places to hide."
		),
	},
]


static func area_info(area: int) -> Dictionary:
	## Areas past the last one reuse it with a number: "THE COIN SLOT ABYSS 2".
	var last := AREAS.size() - 1
	var info: Dictionary = AREAS[clampi(area - 1, 0, last)].duplicate()
	if area - 1 > last:
		info["name"] = "%s %d" % [info["name"], area - last]
	return info


static func boss_name(area: int, mega: bool) -> String:
	return MEGA_BOSS if mega else str(area_info(area)["boss"])


static func boss_banner(area: int, mega: bool) -> String:
	return "%s INCOMING" % boss_name(area, mega)


static func objective(area: int, wins: int) -> String:
	## Title-screen "what am I doing" line.
	var need := BalanceS.MEGA_UNLOCK_WINS
	if wins >= need:
		return (
			"%s showed up. Take the MEGA RUN:\n%d waves of overtime clears the area."
			% [MEGA_BOSS, BalanceS.MEGA_WAVE_COUNT]
		)
	return (
		"Beat %s  %d / %d\nand they'll call in %s."
		% [boss_name(area, false), wins, need, MEGA_BOSS]
	)


static func win_line(area: int, wins_after: int) -> String:
	## Punchline after a normal boss kill; wins_after counts this one.
	var boss := boss_name(area, false)
	var need := BalanceS.MEGA_UNLOCK_WINS
	if wins_after >= need + 1:
		return "%s files a complaint.\n%s is still waiting. In overtime." % [boss, MEGA_BOSS]
	if wins_after == need:
		return (
			"%s calls in %s.\nOvertime unlocked: the %d-wave MEGA RUN."
			% [boss, MEGA_BOSS, BalanceS.MEGA_WAVE_COUNT]
		)
	if wins_after == 1:
		return "%s retreats, muttering about HR.\nThey'll be back. They always come back." % boss
	return "%s returns with a clipboard.\nYou defeat them with the clipboard." % boss


static func mega_win_lines(next_area: int) -> Array:
	return [
		"%s is TILTED. He flees to the next" % MEGA_BOSS,
		"sector with the balls. Head office takes",
		"your gear back (company property).",
		(
			"Seniority pay: +%d%% gold, forever."
			% roundi(100.0 * (BalanceS.area_gold_mult(next_area) - 1.0))
		),
		"Next: %s" % area_info(next_area)["name"],
	]


static func defeat_line(wave: int, wave_count: int) -> String:
	if wave >= wave_count:
		return "The boss sends you to the lost and found."
	return "Your shift ended early. Union rep is disappointed."
