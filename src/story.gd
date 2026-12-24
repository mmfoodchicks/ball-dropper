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
	"The sun did not set. It broke, and fell\n"
	+ "as a rain of light: the Orbfall.\n"
	+ "In the dark it left, Wardens grew, and\n"
	+ "they hoard every orb they can catch.\n"
	+ "The Lamplighter keeps the last Lantern\n"
	+ "lit, and relights anyone brave enough\n"
	+ "to go down and bring the light home.\n"
	+ "Those are the Wicks. You are one. When\n"
	+ "you fall, the Lantern relights you. It\n"
	+ "always has. Nobody asks how many times."
)

## One ring per campaign area. Rings past the last reuse it, numbered.
const RINGS := [
	{
		"name": "THE RIM",
		"boss": "THE FOREMAN",
		"intro":
		(
			"The first ring below the Lantern. The\n"
			+ "Foreman guards a shard of the old sun\n"
			+ "and the way down. Bring its light home."
		),
	},
	{
		"name": "THE ASHFALL",
		"boss": "THE CINDER WARDEN",
		"intro":
		(
			"Down here the orbs fall as ash. The\n"
			+ "Lantern paid everything to reach it,\n"
			+ "and the Wardens are older and hungrier."
		),
	},
	{
		"name": "THE HOLLOW",
		"boss": "THE NAMELESS",
		"intro":
		(
			"No light has touched the Hollow in an\n"
			+ "age. Its Wardens forgot their names.\n"
			+ "The Eclipse did not forget yours."
		),
	},
	{
		"name": "THE HEARTWARD",
		"boss": "THE LAST ENGINEER",
		"intro":
		(
			"The last ring before the heart. Every\n"
			+ "shard here is warm. So is the Eclipse.\n"
			+ "For the first time, it is afraid."
		),
	},
	{
		"name": "THE EMBERHEART",
		"boss": "THE TWICE-LIT",
		"intro":
		(
			"The heart itself, banked like a fire.\n"
			+ "Its Warden was lit twice: once by the\n"
			+ "sun, once by the Lantern. It kept both."
		),
	},
	{
		"name": "THE LONG NIGHT",
		"boss": "THE UNLIT",
		"intro":
		(
			"Under the heart, no sun ever rose. This\n"
			+ "night is older than the Orbfall, and the\n"
			+ "Lantern has never looked so small."
		),
	},
]

## Memories recovered from boss shards, in order: three Warden kills and
## one Eclipse kill per ring. The mystery: who broke the sun, and why.
## Rings 5 and 6 answer the second half: it was never allowed to set.
const MEMORIES := [
	"Inside the Foreman's shard, a voice:\n'It was never meant to break. Only open.'",
	"A memory: a city under one great light,\ncheering as a machine rose beneath it.",
	"The machine was the Sieve. It drew light\nfrom the sun and multiplied it. Then more.",
	"The Eclipse is no beast. It is a hole the\nshape of the sun's heart, falling deeper.",
	"The Wardens were the Sieve's engineers.\nThey swallowed shards to outlast the dark.",
	"Every shard repeats one title: the\nLamplighter. The one who pulled the lever.",
	"The Lamplighter stayed. Built the Lantern.\nBegan relighting anyone who would go down.",
	"The Eclipse drops another ring. The gate\nwill not open without a toll.",
	"The sun was not broken by greed. It was\ndying. The Sieve was a last-ditch rescue.",
	"It nearly worked. The light came out\nmultiplied, but as orbs, not as a sun.",
	"Every orb you carry home is old sunlight.\nThe Lamplighter is rebuilding it. Slowly.",
	"Cornered, the Eclipse speaks at last:\n'Put it back together and it dies again.'",
	"You tell the Lamplighter. They only nod:\n'Then we build a better Sieve.'",
	"Before the Orbfall, every Wick worked the\nSieve. The Lantern only relights its crew.",
	"The Lamplighter was the first one the\nLantern relit. They never stopped.",
	"Below the last ring, something warm beats\nonce. The sun's heart. Still alive.",
	"The Twice-Lit was a Wick once. It fell,\nwas relit, and swallowed the next shard.",
	"The Twice-Lit kept count of your relights.\nYou do not let it finish the number.",
	"The heart still keeps the Sieve's time.\nNobody told it the shift was over.",
	"The Eclipse got to the heart before you.\nIt did not take it. It gave it shade.",
	"It took two to pull the lever. The Lantern\nrelit one. The Unlit is the other.",
	"The Lantern was built to relight the Unlit.\nIt never took. You were the practice.",
	"The sun was dying because nobody ever\nlet it set. The Unlit was outvoted.",
	"The Eclipse closes over the heart like an\neyelid. Bring light for when it wakes.",
]

## After the written arc runs out, the deeper rings cycle these.
const ENDLESS_MEMORIES := [
	"Deeper still. The heart beats louder\neach time the Lantern comes down.",
	"The Eclipse is smaller every time. So\nis the dark. Keep going.",
	"Somewhere below, a new sun waits for\nenough light. Bring it home.",
]

## Why each Wick keeps going down.
const MOTIVES := {
	"ranger": "Counted every lamp in the Rim as it\nwent out. Means to relight them all.",
	"ember": "Fed the Sieve's furnaces once. Knows\nexactly how much light it can take.",
	"fern": "Grows things in the dark. Thinks the\nsun only needs tending.",
	"blitz": "Too fast to stay dead. Treats every\nrelight as a rematch.",
	"bastion": "Guarded the Lantern before anyone\nasked. Has never asked why.",
	"jinx": "Bet the Lamplighter a sunrise. Fully\nintends to collect.",
	"volt": "Hears the orbs hum. Swears they all\nhum the same song.",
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
		return "This shard holds no new memory.\n%s is still waiting below." % MEGA_BOSS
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
		"The gate burns open. The Lantern pays",
		"with everything it held, and grows:",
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
	## wave before this run, so "further than ever" is only said when true.
	if wave >= wave_count and mega:
		return "'The Eclipse does not fight fair. Neither\nshould you. Spend more orbs, Wick.'"
	if wave >= wave_count:
		return "'%s keeps its shard close.\nBuy more before you face it.'" % boss_name(area, false)
	if wave >= wave_count - 4:
		return "'So close the Lantern flickered.\nRest. Then go again.'"
	if prior_best > 0 and wave > prior_best:
		return "'Further than ever before. The Lantern\nnoticed. Go again.'"
	if wave >= 6:
		return "'Not your best, but the light came home.\nGo again.'"
	return "'Back already? The Lantern barely\ndimmed. Go again.'"


static func motive(hero_id: String) -> String:
	return str(MOTIVES.get(hero_id, ""))
