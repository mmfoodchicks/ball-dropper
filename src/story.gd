class_name Story
extends RefCounted
## The story. Built on what works in roguelites (see docs/STORY.md):
## the fiction explains the loop (the Lantern relights fallen Wicks), each
## boss shard pays out a memory so progress is rewarded with story, the
## mystery is drip-fed across many runs, the Lamplighter reacts to how a
## run ended, and the area wipe is the toll for descending a ring.
##
## Pure data and lookups; screens.gd, main.gd and arena.gd call these at
## milestones. Every line fits a 480 px portrait screen (smoke-tested).

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")

const MEGA_BOSS := "THE ECLIPSE"

const PREMISE := (
	"The sun did not set. It broke, and the\n"
	+ "pieces came down as orbs. People call it\n"
	+ "the Orbfall. It has been dark since, and\n"
	+ "the Wardens take every orb they can reach.\n"
	+ "The Lamplighter runs the last Lantern and\n"
	+ "relights anyone who'll go down and bring\n"
	+ "the light home. Those people are called\n"
	+ "Wicks. You're one. When you die, you get\n"
	+ "relit. It has happened before. Nobody will\n"
	+ "tell you how many times."
)

## One ring per campaign area. Rings past the last reuse it, numbered.
const RINGS := [
	{
		"name": "THE RIM",
		"boss": "THE FOREMAN",
		"intro":
		(
			"The first ring below the Lantern. The\n"
			+ "Foreman has a shard of the sun and is\n"
			+ "standing in front of the way down."
		),
	},
	{
		"name": "THE ASHFALL",
		"boss": "THE CINDER WARDEN",
		"intro":
		(
			"The orbs come down as ash here. The\n"
			+ "Lantern spent all it had to get you in.\n"
			+ "These Wardens are older, and hungry."
		),
	},
	{
		"name": "THE HOLLOW",
		"boss": "THE NAMELESS",
		"intro":
		(
			"It has been dark here so long that the\n"
			+ "Wardens forgot their own names. The\n"
			+ "Eclipse still knows yours."
		),
	},
	{
		"name": "THE HEARTWARD",
		"boss": "THE LAST ENGINEER",
		"intro":
		(
			"The last ring before the heart. The\n"
			+ "shards are warm here. The Eclipse is\n"
			+ "warm too, and it's getting scared."
		),
	},
	{
		"name": "THE EMBERHEART",
		"boss": "THE TWICE-LIT",
		"intro":
		(
			"The sun's heart is here, burning low. Its\n"
			+ "Warden was lit once by the sun and once\n"
			+ "by the Lantern, and kept both lights."
		),
	},
	{
		"name": "THE LONG NIGHT",
		"boss": "THE UNLIT",
		"intro":
		(
			"The sun never reached down here. It was\n"
			+ "night before the Orbfall and it still is.\n"
			+ "You can barely see the Lantern from here."
		),
	},
]

## Memories recovered from boss shards, in order: three Warden kills and
## one Eclipse kill per ring. The mystery: who broke the sun, and why.
## Rings 5 and 6 answer the second half: it was never allowed to set.
const MEMORIES := [
	"There's a voice in the Foreman's shard:\n'It was supposed to open, not break.'",
	"A city in full daylight. They're cheering\nwhile a machine goes up under the sun.",
	"The machine was the Sieve. It multiplied\nsunlight, so they kept turning it up.",
	"The Eclipse is the hole where the sun's\nheart used to be, and it's still falling.",
	"The Wardens were the Sieve's engineers.\nThey swallowed shards to stay alive.",
	"Every shard remembers who pulled the\nlever. It was the Lamplighter.",
	"The Lamplighter stayed, built the Lantern\nand relit anyone willing to go down.",
	"The Eclipse fell through to the next ring.\nThe gate won't open until somebody pays.",
	"The sun was already dying. They built the\nSieve to save it.",
	"It nearly worked. They got more light out\nthan went in, but it came out as orbs.",
	"The Lamplighter has been putting the sun\nback together from the orbs you bring.",
	"The Eclipse finally talks to you. 'Put it\nback together and it dies again.'",
	"You tell the Lamplighter what it said.\n'Then we build a better Sieve.'",
	"Every Wick used to work on the Sieve. The\nLantern can't relight anyone else.",
	"The Lantern relit the Lamplighter first.\nThey went straight back to work.",
	"You can feel a beat through the floor.\nThe sun's heart is down there, alive.",
	"The Twice-Lit used to be a Wick. It died,\ngot relit, and swallowed the next shard.",
	"The Twice-Lit knows how often you've been\nrelit. You don't let it finish.",
	"The heart still beats in time with the\nSieve. Nobody told it the shift was over.",
	"The Eclipse got to the heart before you.\nIt has been keeping the light off it.",
	"Two people pulled the lever and only one\ngot relit. The other one is the Unlit.",
	"The Lantern was built for the Unlit. It\nnever worked. The Wicks were practice.",
	"The sun was dying because nobody ever\nlet it set. The Unlit was outvoted.",
	"The Eclipse closes over the heart like an\neyelid. It'll want light when it wakes up.",
]

## After the written arc runs out, the deeper rings cycle these.
const ENDLESS_MEMORIES := [
	"The heart is louder every time the\nLantern comes down.",
	"The Eclipse was a bit smaller this time.\nThe dark didn't reach as far.",
	"The new sun isn't bright enough yet.\nThe Lamplighter needs more orbs.",
]

## Why each Wick keeps going down.
const MOTIVES := {
	"ranger": "Knows how many lamps went out on the Rim\nand plans to light every one again.",
	"ember": "Used to feed the Sieve's furnaces, and\nknows how much light it can take.",
	"fern": "Got plants to grow in the dark. Thinks\nthe sun needs looking after too.",
	"blitz": "Gets relit, runs straight back down and\ncalls it a rematch.",
	"bastion": "Started guarding the Lantern before\nanyone asked. Never asked why, either.",
	"jinx": "Bet the Lamplighter there'd be a sunrise\nand wants the money.",
	"volt": "Says the orbs hum. Says it's the same\ntune every time.",
}


static func steps_per_ring() -> int:
	return BalanceS.MEGA_UNLOCK_WINS + 1


static func area_info(area: int) -> Dictionary:
	var last := RINGS.size() - 1
	var info: Dictionary = RINGS[clampi(area - 1, 0, last)].duplicate()
	if area - 1 > last:
		info["name"] = "%s %d" % [info["name"], area - last]
	return info


static func toll(area: int) -> String:
	## What clearing ring `area` costs (Meta.advance_area).
	var burnt := "gold, shards, hero levels, feature unlocks.\n"
	var stays := "Your Wicks, Town and gear come with you.\n"
	if BalanceS.keeps_hero_levels(area):
		burnt = "gold, shards and feature unlocks.\n"
		stays = "Your Wicks keep their levels.\n" + "The Town and gear come with you.\n"
	return (
		"Winning opens the gate to the next ring.\n"
		+ "The Lantern burns all it holds to pass:\n"
		+ burnt
		+ stays
		+ "Spend your gold and shards first."
	)


static func boss_name(area: int, mega: bool) -> String:
	return MEGA_BOSS if mega else str(area_info(area)["boss"])


static func memory(step: int) -> String:
	## step is 1-based progress: ring r's wins are steps (r-1)*4 + 1..3, its
	## Eclipse kill is (r-1)*4 + 4.
	if step <= 0:
		return ""
	if step <= MEMORIES.size():
		return MEMORIES[step - 1]
	return ENDLESS_MEMORIES[(step - MEMORIES.size() - 1) % ENDLESS_MEMORIES.size()]


static func memories_found(area: int, wins: int) -> int:
	return (area - 1) * steps_per_ring() + mini(wins, BalanceS.MEGA_UNLOCK_WINS)


static func objective(area: int, wins: int) -> String:
	var need := BalanceS.MEGA_UNLOCK_WINS
	if wins >= need:
		return "%s has turned to face you. Take\nthe MEGA RUN to drive it down a ring." % MEGA_BOSS
	return "Defeat %s  %d / %d\nto draw out %s." % [boss_name(area, false), wins, need, MEGA_BOSS]


static func win_line(area: int, wins_after: int) -> String:
	## After a Warden kill: the shard's memory, or a nudge once the Eclipse
	## is already out (extra wins keep paying gold, not story).
	if wins_after > BalanceS.MEGA_UNLOCK_WINS:
		return "Nothing new in this shard.\n%s is still down there." % MEGA_BOSS
	var text := memory(memories_found(area, wins_after))
	if wins_after == BalanceS.MEGA_UNLOCK_WINS:
		text += "\n%s has turned to face you." % MEGA_BOSS
	return text


static func mega_win_lines(next_area: int) -> Array:
	## next_area is the ring just reached; the memory is the previous ring's
	## Eclipse step. The last line is what the new ring adds.
	var step := (next_area - 1) * steps_per_ring()
	var pay := roundi(100.0 * (BalanceS.area_gold_mult(next_area) - 1.0))
	var lines := [
		memory(step),
		"",
		"The gate is open. The Lantern spent all",
		"it had, and it came back bigger:",
		"+%d%% gold from every run, forever." % pay,
		"Next: %s" % area_info(next_area)["name"],
		ThreatsS.twist(next_area),
	]
	if BalanceS.keeps_hero_levels(next_area - 1) and not BalanceS.keeps_hero_levels(next_area - 2):
		# News the first time only: every ring before took them.
		lines.insert(
			lines.find("Next: %s" % area_info(next_area)["name"]), "Hero levels stay from now on."
		)
	return lines


static func defeat_line(
	area: int, wave: int, wave_count: int, mega: bool, prior_best := 0
) -> String:
	## The Lamplighter reacts to how the run ended. prior_best is the best
	## wave before this run, so "your best yet" is only said when true.
	if wave >= wave_count and mega:
		return "'It cheats. You should too. Spend more\norbs next time, Wick.'"
	if wave >= wave_count:
		return "'%s got you? Buy more\nbefore you go in there.'" % boss_name(area, false)
	if wave >= wave_count - 4:
		return "'You nearly had it. Sit down a minute,\nthen go again.'"
	if prior_best > 0 and wave > prior_best:
		return "'That's your best yet. I wrote it down.\nGo again.'"
	if wave >= 6:
		return "'I've seen you do better. The orbs still\ncount, though. Go again.'"
	return "'Back already? I hadn't even sat down.\nGo again.'"


static func motive(hero_id: String) -> String:
	return str(MOTIVES.get(hero_id, ""))
