extends RefCounted
## The biomes and the enemy roster: data only (src/combat/enemy.gd plays
## it). Balance.BIOMES and Balance.ENEMY_KINDS point here.

# ---------------------------------------------------------------- biomes

## One biome per 5-wave segment; the order is shuffled per run. Each biome
## themes the arena and defines which enemy kinds its waves cycle through.
const BIOMES := {
	"foundry":
	{
		"name": "THE FOUNDRY",
		"tint": Color(1.0, 0.62, 0.3),
		"bg": Color(0.075, 0.055, 0.045),
		"peons": ["scrapper", "sparker", "sentry"],
		"elites": ["crusher", "forgemaster"],
	},
	"mire":
	{
		"name": "THE MIRE",
		"tint": Color(0.55, 0.92, 0.45),
		"bg": Color(0.045, 0.075, 0.05),
		"peons": ["sporeling", "croaker", "mite"],
		"elites": ["spitter", "broodmother"],
	},
	"void":
	{
		"name": "THE VOID",
		"tint": Color(0.62, 0.55, 1.0),
		"bg": Color(0.055, 0.05, 0.095),
		"peons": ["wisp", "blinker", "husk"],
		"elites": ["detonant", "oracle"],
	},
}

## Enemy roster. "class" peon|elite decides ball drops and scaling curve;
## "behavior" picks the AI: chase, weave, hop, turret, blink, charge,
## orbit_ranged, burst_ranged, spawner, shieldcycle, exploder; and magnet,
## mimic and thief, which src/combat/brains.gd plays. "pieces" is what it
## breaks into, twice, when it falls (the Splitter).
const KINDS := {
	# -------- foundry (mechanical)
	"scrapper":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 8.0,
		"speed": 58.0,
		"dmg": 6.0,
		"radius": 10.0,
		"shape": "circle",
		"color": Color(1.0, 0.45, 0.3),
	},
	"sparker":
	{
		"class": "peon",
		"behavior": "weave",
		"hp": 6.0,
		"speed": 74.0,
		"dmg": 5.0,
		"radius": 8.0,
		"shape": "triangle",
		"color": Color(1.0, 0.8, 0.3),
	},
	"sentry":
	{
		"class": "peon",
		"behavior": "turret",
		"hp": 14.0,
		"speed": 12.0,
		"dmg": 4.0,
		"radius": 11.0,
		"shape": "square",
		"color": Color(0.95, 0.55, 0.25),
		"shot_dmg": 6.0,
		"shot_interval": 2.6,
		"burst": 2,
	},
	"crusher":
	{
		"class": "elite",
		"behavior": "charge",
		"hp": 70.0,
		"speed": 46.0,
		"dmg": 12.0,
		"radius": 16.0,
		"shape": "hex",
		"color": Color(1.0, 0.6, 0.25),
	},
	"forgemaster":
	{
		"class": "elite",
		"behavior": "shieldcycle",
		"hp": 85.0,
		"speed": 40.0,
		"dmg": 14.0,
		"radius": 17.0,
		"shape": "hex",
		"color": Color(0.85, 0.75, 0.65),
		"shield_on": 1.8,
		"shield_off": 3.2,
	},
	# -------- mire (organic)
	"sporeling":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 9.0,
		"speed": 55.0,
		"dmg": 6.0,
		"radius": 10.0,
		"shape": "circle",
		"color": Color(0.55, 0.9, 0.4),
		"split_into": ["mite", "mite"],
	},
	"mite":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 3.0,
		"speed": 95.0,
		"dmg": 3.0,
		"radius": 6.0,
		"shape": "circle",
		"color": Color(0.7, 1.0, 0.55),
	},
	"croaker":
	{
		"class": "peon",
		"behavior": "hop",
		"hp": 10.0,
		"speed": 210.0,
		"dmg": 7.0,
		"radius": 11.0,
		"shape": "circle",
		"color": Color(0.35, 0.7, 0.35),
		"hop_time": 0.45,
		"rest_time": 0.75,
	},
	"spitter":
	{
		"class": "elite",
		"behavior": "orbit_ranged",
		"hp": 55.0,
		"speed": 55.0,
		"dmg": 8.0,
		"radius": 13.0,
		"shape": "diamond",
		"color": Color(0.7, 0.55, 0.95),
		"shot_dmg": 8.0,
		"shot_interval": 1.9,
		"burst": 1,
	},
	"broodmother":
	{
		"class": "elite",
		"behavior": "spawner",
		"hp": 95.0,
		"speed": 30.0,
		"dmg": 10.0,
		"radius": 18.0,
		"shape": "hex",
		"color": Color(0.5, 0.8, 0.35),
		"spawn_kind": "mite",
		"spawn_count": 2,
		"spawn_interval": 5.0,
	},
	# -------- void (cosmic)
	"wisp":
	{
		"class": "peon",
		"behavior": "weave",
		"hp": 6.0,
		"speed": 68.0,
		"dmg": 5.0,
		"radius": 8.0,
		"shape": "circle",
		"color": Color(0.6, 0.8, 1.0),
	},
	"blinker":
	{
		"class": "peon",
		"behavior": "blink",
		"hp": 8.0,
		"speed": 30.0,
		"dmg": 6.0,
		"radius": 9.0,
		"shape": "diamond",
		"color": Color(0.75, 0.55, 1.0),
		"blink_interval": 2.2,
		"blink_range": 90.0,
	},
	"husk":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 18.0,
		"speed": 40.0,
		"dmg": 8.0,
		"radius": 12.0,
		"shape": "square",
		"color": Color(0.45, 0.4, 0.7),
	},
	"detonant":
	{
		"class": "elite",
		"behavior": "exploder",
		"hp": 60.0,
		"speed": 75.0,
		"dmg": 17.0,
		"radius": 14.0,
		"shape": "spike",
		"color": Color(1.0, 0.4, 0.75),
		"fuse_range": 70.0,
		"fuse_time": 0.8,
		"blast_radius": 90.0,
	},
	"oracle":
	{
		"class": "elite",
		"behavior": "burst_ranged",
		"hp": 70.0,
		"speed": 50.0,
		"dmg": 8.0,
		"radius": 14.0,
		"shape": "diamond",
		"color": Color(0.5, 0.7, 1.0),
		"shot_dmg": 8.0,
		"shot_interval": 2.4,
		"burst": 3,
	},
	# -------- the F4 four, in any biome (docs/THREATS_PLAN.md section 3)
	"splitter":
	{
		"class": "elite",
		"behavior": "chase",
		"hp": 46.0,
		"speed": 44.0,
		"dmg": 9.0,
		"radius": 17.0,
		"shape": "circle",
		"color": Color(0.95, 0.52, 0.72),
		"pieces": "splitter_half",
	},
	"splitter_half":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 17.0,
		"speed": 62.0,
		"dmg": 6.0,
		"radius": 12.0,
		"shape": "circle",
		"color": Color(0.95, 0.52, 0.72),
		"pieces": "splitter_bit",
	},
	"splitter_bit":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 6.0,
		"speed": 84.0,
		"dmg": 4.0,
		"radius": 8.0,
		"shape": "circle",
		"color": Color(1.0, 0.68, 0.82),
	},
	"magnet":
	{
		"class": "elite",
		"behavior": "magnet",
		"hp": 60.0,
		"speed": 46.0,
		"dmg": 6.0,
		"radius": 15.0,
		"shape": "hex",
		"color": Color(0.45, 0.62, 0.95),
	},
	"mimic":
	{
		"class": "elite",
		"behavior": "mimic",
		"hp": 30.0,
		"speed": 74.0,
		"dmg": 15.0,
		"radius": 11.0,
		"shape": "circle",
		"color": Color(1.0, 0.85, 0.38),
	},
	"thief":
	{
		"class": "elite",
		"behavior": "thief",
		"hp": 110.0,
		"speed": 128.0,
		"dmg": 0.0,
		"radius": 12.0,
		"shape": "triangle",
		"color": Color(0.5, 0.42, 0.62),
	},
}
