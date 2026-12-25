extends RefCounted
## Long-form text pages reached from Settings: how to play, privacy, terms
## and credits. The privacy text must stay true for the shipped build: no
## accounts, no network (internet permission is off), save on device only.

const ThreatsS := preload("res://src/threats.gd")

const TITLES := {
	"guide": "HOW TO PLAY",
	"privacy": "PRIVACY",
	"terms": "TERMS",
	"credits": "CREDITS",
}

const BLOCKS := {
	"guide":
	[
		[
			"MOVE & AIM",
			(
				"Drag anywhere to move, or use WASD. Crates give cover, and shots"
				+ " stop at walls. A second finger aims by hand; let go and the"
				+ " hero aims for you."
			)
		],
		[
			"BUILD YOUR BANK",
			(
				"Elites drop gold balls; walk over them. Take no hits in a wave"
				+ " for bonus balls. Clearing a wave heals you."
			)
		],
		[
			"THE SIEVE",
			(
				"Every 5 waves, and before the last boss, pour the balls you"
				+ " earned since the last Sieve through it. Aim, then tap DROP."
				+ " Green multipliers never run out, and a jump pad lets a ball"
				+ " use them again. Blue adds balls until it runs dry; red takes"
				+ " balls until its counter hits zero. Rings of one color"
				+ " teleport. ? hides a random gate until a ball hits it."
			)
		],
		[
			"POWER UP",
			(
				"After each Sieve, buy upgrades with balls. There is no limit,"
				+ " but each buy raises the next price. Beat the wave 15 Warden"
				+ " for gold and shards, and spend them at the Camp and the Store."
			)
		],
		[
			"THE RINGS",
			(
				"Beat a ring's Warden three times to draw out the Eclipse. The"
				+ " MEGA RUN is 20 waves. Winning it opens the next ring and costs"
				+ " you most of what you hold. Each ring adds new threats, listed"
				+ " on the map, and keeps the old ones. If you die in an Eclipse"
				+ " on wave 10 or later, you leave a Dawnlight there. Each light"
				+ " makes that ring's next Eclipse easier, up to 8."
			)
		],
	],
	"privacy":
	[
		[
			"WHAT IS STORED",
			(
				"Your progress (gold, shards, upgrades, unlocked heroes, campaign"
				+ " progress, records and settings) is saved in the game's private"
				+ " storage on this device."
			)
		],
		[
			"WHAT IS SENT",
			(
				"Nothing. This build has no accounts, no ads, no analytics and no"
				+ " network access. Sign-in buttons are shown but are not available"
				+ " in this build."
			)
		],
		[
			"DELETING YOUR DATA",
			"Use Reset save in Settings, or uninstall the game. Both delete the save.",
		],
	],
	"terms":
	[
		[
			"",
			(
				"Orbfall Arena is provided as is, without warranty of any kind. It"
				+ " has no purchases. Progress lives only on this device and can be"
				+ " lost if the app's data is cleared."
			)
		],
		["", "Third-party art and fonts are used under their own licenses; see Credits."],
	],
	"credits":
	[
		["GAME", "Orbfall Arena. Built with the Godot Engine (MIT license)."],
		[
			"ICONS",
			(
				"From game-icons.net by Lorc, Delapouite, Skoll and sbed, used"
				+ " under CC BY 3.0. Recoloured with gradients and outlines."
			)
		],
		[
			"FONTS",
			(
				"Cinzel, by the Cinzel Project Authors, and DM Sans, by the DM Sans"
				+ " Project Authors. Both under the SIL Open Font License 1.1."
			)
		],
		["MUSIC", "Generated for this game."],
	],
}


static func title(key: String) -> String:
	return TITLES.get(key, key.to_upper())


static func blocks(key: String, met: Array = []) -> Array:
	## The page's parts, [heading, text] each. The guide ends with the tips
	## of the threats in `met`: in the game each shows only once.
	var out: Array = BLOCKS.get(key, []).duplicate()
	if key != "guide":
		return out
	for id: String in ThreatsS.TIPS:
		if id in met:
			out.append(ThreatsS.TIPS[id])
	return out
