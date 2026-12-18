extends RefCounted
## Gear (docs/MENU_PLAN.md, Equipment, revisions 6 and 7): every hero has
## four sets of its own, four pieces each (a weapon, an armor and two
## accessories). Two copies of an item at the same star merge at the Forge
## into one a star higher; the Forge's level caps the stars. A set gives a
## bonus at 2, 3 and 4 pieces, and with all four on, once more per set star
## (its lowest piece's star). Pure data and rules: Meta holds the player's
## copies and loadouts, RunState.build applies them.

const BalanceS := preload("res://src/balance.gd")
const UpgradesS := preload("res://src/upgrades.gd")

const SLOTS := ["weapon", "armor", "acc1", "acc2"]
const STAR_MAX := 5
## Gold to merge two copies at star N into one at N + 1 (index N).
const MERGE_COST := [0, 200, 600, 1800, 5000]
## Gold for selling one copy, by star. Small against a ring's gold, so
## spares cannot carry gold across the wipe (gear is kept, gold is not).
const SELL_PRICE := [0, 20, 40, 80, 160, 320]
## Half of all drops come from the set being built.
const DROP_SET_BIAS := 0.5
## A loss (or quitting) gives a drop from this wave on.
const DROP_MIN_WAVE := 10
## The Forge level each star needs: 2 stars at Forge 2, 3 at 4, and so on.
const FORGE_PER_STAR := 2

## The stat vocabulary: each item gives one stat, its 1-star value times
## its stars. "kind" picks the wording (see stat_text).
const STATS := {
	"dmg": {"v": 0.03, "kind": "pct", "text": "damage"},
	"rate": {"v": 0.03, "kind": "pct", "text": "fire rate"},
	"speed": {"v": 0.02, "kind": "pct", "text": "move speed"},
	"hp": {"v": 6.0, "kind": "flat", "text": "max HP"},
	"crit": {"v": 0.015, "kind": "pct", "text": "crit chance"},
	"crit_dmg": {"v": 0.08, "kind": "pct", "text": "crit damage"},
	"elite_dmg": {"v": 0.04, "kind": "pct", "text": "damage to elites"},
	"guard": {"v": 0.02, "kind": "less", "text": "damage taken"},
	"regen": {"v": 0.15, "kind": "flat", "text": "HP per second"},
	"elite_balls": {"v": 0.05, "kind": "pct", "text": "balls from elites"},
	"gold": {"v": 0.03, "kind": "pct", "text": "ball gold"},
	"balls": {"v": 2.0, "kind": "flat", "text": "starting balls"},
	"thorns": {"v": 4.0, "kind": "flat", "text": "thorns damage"},
	"shot_speed": {"v": 0.05, "kind": "pct", "text": "shot speed"},
	"shot_size": {"v": 0.05, "kind": "pct", "text": "shot size"},
	"burst": {"v": 0.08, "kind": "pct", "text": "burst damage"},
	"burst_area": {"v": 0.06, "kind": "pct", "text": "burst area"},
	"leech": {"v": 1.0, "kind": "flat", "text": "HP per elite"},
}

## The signature sets' 4-piece twists on their hero's own trait.
const TWISTS := {
	"sure_crit": "every fifth volley always crits",
	"burst3": "bursts every third volley, not fourth",
	"heal2": "heal per elite doubled",
	"overcharge": "+1 projectile while above half health",
	"armor2": "his armor trait counts twice",
	"jinx": "+1 lucky gate; crits pay 1 gold (at most 200 a run)",
}

## Each hero's weapon and armor shapes (src/ui/menu/gear_art.gd).
const HERO_SHAPES := {
	"ranger": ["bow", "coat"],
	"ember": ["torch", "robe"],
	"fern": ["staff", "robe"],
	"blitz": ["blaster", "vest"],
	"bastion": ["cannon", "plate"],
	"jinx": ["wand", "coat"],
	"volt": ["rod", "vest"],
}

## Every set. "pieces": weapon, armor, then two accessories, each
## [name, stat, icon shape] (the weapon and armor shapes come from the
## hero). "two" and "four" are in-run upgrades granted at the start of a
## run (in-run items, src/item_data.gd); "three" and "star" are
## [stat, value]; "twist" is a signature's 4-piece trait bend. Numbers are
## drafts for the phase 3 balance gate.
const SETS := [
	# ---------------------------------------------------------- Ranger
	{
		"id": "wayfinder",
		"hero": "ranger",
		"name": "Wayfinder",
		"style": "all-round",
		"color": "3fa7a0",
		"pieces":
		[
			["Wayfinder Bow", "dmg", ""],
			["Trail Coat", "speed", ""],
			["Compass Charm", "crit", "charm"],
			["Lamp Pendant", "hp", "amulet"],
		],
		"two": "light_boots",
		"three": ["dmg", 0.03],
		"four": "hair_trigger",
		"twist": "sure_crit",
		"star": ["dmg", 0.03],
	},
	{
		"id": "longwatch",
		"hero": "ranger",
		"name": "Longwatch",
		"style": "precision",
		"color": "6c7fd8",
		"pieces":
		[
			["Longwatch Bow", "crit", ""],
			["Sentinel Cloak", "shot_speed", ""],
			["Hawk Lens", "crit_dmg", "lens"],
			["Steady Glove", "elite_dmg", "glove"],
		],
		"two": "keen_edge",
		"three": ["crit_dmg", 0.05],
		"four": "heavy_slug",
		"twist": "",
		"star": ["crit", 0.015],
	},
	{
		"id": "lampkeeper",
		"hero": "ranger",
		"name": "Lampkeeper",
		"style": "survival",
		"color": "d9a441",
		"pieces":
		[
			["Keeper's Bow", "dmg", ""],
			["Lampkeeper Mail", "guard", ""],
			["Oil Flask", "regen", "flask"],
			["Wick Locket", "hp", "amulet"],
		],
		"two": "heart_jar",
		"three": ["hp", 10.0],
		"four": "mending_moss",
		"twist": "",
		"star": ["guard", 0.02],
	},
	{
		"id": "trailblazer",
		"hero": "ranger",
		"name": "Trailblazer",
		"style": "the board",
		"color": "7bbf5a",
		"pieces":
		[
			["Trailblazer Bow", "gold", ""],
			["Pathfinder Vest", "speed", ""],
			["Orb Satchel", "balls", "pouch"],
			["Lucky Pebble", "elite_balls", "gem"],
		],
		"two": "hoarder",
		"three": ["balls", 2.0],
		"four": "magnet_gates",
		"twist": "",
		"star": ["gold", 0.04],
	},
	# ---------------------------------------------------------- Ember
	{
		"id": "wildfire",
		"hero": "ember",
		"name": "Wildfire",
		"style": "bursts",
		"color": "ff6a2a",
		"pieces":
		[
			["Wildfire Torch", "burst", ""],
			["Cinderweave Robe", "hp", ""],
			["Spark Ring", "rate", "ring"],
			["Blaze Brand", "burst_area", "charm"],
		],
		"two": "hair_trigger",
		"three": ["burst", 0.10],
		"four": "",
		"twist": "burst3",
		"star": ["burst", 0.08],
	},
	{
		"id": "cinder",
		"hero": "ember",
		"name": "Cinder",
		"style": "crits",
		"color": "e0405a",
		"pieces":
		[
			["Cinder Torch", "crit", ""],
			["Ashen Robe", "crit_dmg", ""],
			["Smoulder Ring", "rate", "ring"],
			["Coal Eye", "crit", "gem"],
		],
		"two": "keen_edge",
		"three": ["crit_dmg", 0.05],
		"four": "momentum_coil",
		"twist": "",
		"star": ["crit_dmg", 0.08],
	},
	{
		"id": "hearthguard",
		"hero": "ember",
		"name": "Hearthguard",
		"style": "defence",
		"color": "c9763c",
		"pieces":
		[
			["Hearth Torch", "dmg", ""],
			["Hearthguard Robe", "guard", ""],
			["Warm Stone", "regen", "gem"],
			["Kindling Charm", "hp", "charm"],
		],
		"two": "heart_jar",
		"three": ["hp", 10.0],
		"four": "kinetic_ward",
		"twist": "",
		"star": ["hp", 8.0],
	},
	{
		"id": "ashfall",
		"hero": "ember",
		"name": "Ashfall",
		"style": "elites",
		"color": "8a6d7a",
		"pieces":
		[
			["Ashfall Torch", "elite_dmg", ""],
			["Pyre Mantle", "hp", ""],
			["Ember Fang", "elite_dmg", "charm"],
			["Soot Bead", "burst_area", "amulet"],
		],
		"two": "heavy_slug",
		"three": ["elite_dmg", 0.06],
		"four": "marked_rounds",
		"twist": "",
		"star": ["elite_dmg", 0.04],
	},
	# ---------------------------------------------------------- Fern
	{
		"id": "bloom",
		"hero": "fern",
		"name": "Bloom",
		"style": "heal per elite",
		"color": "5fc46d",
		"pieces":
		[
			["Bloom Staff", "leech", ""],
			["Petal Robe", "hp", ""],
			["Seed Charm", "regen", "charm"],
			["Dew Ring", "leech", "ring"],
		],
		"two": "mending_moss",
		"three": ["leech", 1.0],
		"four": "",
		"twist": "heal2",
		"star": ["leech", 1.0],
	},
	{
		"id": "thornroot",
		"hero": "fern",
		"name": "Thornroot",
		"style": "thorns",
		"color": "7a5c3a",
		"pieces":
		[
			["Thornroot Staff", "thorns", ""],
			["Barkskin Robe", "guard", ""],
			["Bramble Band", "thorns", "ring"],
			["Root Knot", "hp", "charm"],
		],
		"two": "thornhide",
		"three": ["thorns", 5.0],
		"four": "iron_plating",
		"twist": "",
		"star": ["thorns", 4.0],
	},
	{
		"id": "canopy",
		"hero": "fern",
		"name": "Canopy",
		"style": "control",
		"color": "3f8f6a",
		"pieces":
		[
			["Canopy Staff", "rate", ""],
			["Leafshade Robe", "speed", ""],
			["Moss Ring", "guard", "ring"],
			["Sap Vial", "regen", "flask"],
		],
		"two": "static_field",
		"three": ["guard", 0.02],
		"four": "kinetic_ward",
		"twist": "",
		"star": ["guard", 0.02],
	},
	{
		"id": "harvest",
		"hero": "fern",
		"name": "Harvest",
		"style": "the board",
		"color": "c8b04a",
		"pieces":
		[
			["Harvest Crook", "elite_balls", ""],
			["Gleaner Robe", "gold", ""],
			["Acorn Pouch", "balls", "pouch"],
			["Sheaf Charm", "elite_balls", "charm"],
		],
		"two": "hoarder",
		"three": ["elite_balls", 0.05],
		"four": "lucky",
		"twist": "",
		"star": ["elite_balls", 0.05],
	},
	# ---------------------------------------------------------- Blitz
	{
		"id": "overcharge",
		"hero": "blitz",
		"name": "Overcharge",
		"style": "fire rate",
		"color": "ffb020",
		"pieces":
		[
			["Overcharge Blaster", "rate", ""],
			["Volt Vest", "speed", ""],
			["Trigger Ring", "rate", "ring"],
			["Capacitor", "dmg", "gem"],
		],
		"two": "hair_trigger",
		"three": ["rate", 0.04],
		"four": "twin_barrel",
		"twist": "overcharge",
		"star": ["rate", 0.03],
	},
	{
		"id": "slipstream",
		"hero": "blitz",
		"name": "Slipstream",
		"style": "speed",
		"color": "5ab8e8",
		"pieces":
		[
			["Slipstream Blaster", "dmg", ""],
			["Windrunner Vest", "speed", ""],
			["Slick Boots", "speed", "boots"],
			["Gust Charm", "guard", "charm"],
		],
		"two": "light_boots",
		"three": ["speed", 0.03],
		"four": "momentum_coil",
		"twist": "",
		"star": ["speed", 0.02],
	},
	{
		"id": "spray",
		"hero": "blitz",
		"name": "Spray",
		"style": "projectiles",
		"color": "e86a5a",
		"pieces":
		[
			["Spray Blaster", "dmg", ""],
			["Padded Vest", "hp", ""],
			["Wide Muzzle", "shot_size", "ring"],
			["Ammo Belt", "rate", "belt"],
		],
		"two": "twin_barrel",
		"three": ["dmg", 0.03],
		"four": "fan_choke",
		"twist": "",
		"star": ["dmg", 0.03],
	},
	{
		"id": "daredevil",
		"hero": "blitz",
		"name": "Daredevil",
		"style": "crits",
		"color": "c04ad0",
		"pieces":
		[
			["Daredevil Blaster", "crit", ""],
			["Stunt Vest", "speed", ""],
			["Lucky Coin", "crit", "coin"],
			["Thrill Ring", "crit_dmg", "ring"],
		],
		"two": "keen_edge",
		"three": ["crit", 0.02],
		"four": "heavy_slug",
		"twist": "",
		"star": ["crit", 0.015],
	},
	# ---------------------------------------------------------- Bastion
	{
		"id": "rampart",
		"hero": "bastion",
		"name": "Rampart",
		"style": "armor",
		"color": "8fa3c8",
		"pieces":
		[
			["Rampart Cannon", "dmg", ""],
			["Rampart Plate", "guard", ""],
			["Tower Sigil", "hp", "amulet"],
			["Iron Ward", "guard", "charm"],
		],
		"two": "iron_plating",
		"three": ["hp", 10.0],
		"four": "",
		"twist": "armor2",
		"star": ["guard", 0.02],
	},
	{
		"id": "siegebreaker",
		"hero": "bastion",
		"name": "Siegebreaker",
		"style": "heavy hits",
		"color": "b0603a",
		"pieces":
		[
			["Siege Cannon", "dmg", ""],
			["Breaker Plate", "hp", ""],
			["Powder Keg", "crit_dmg", "flask"],
			["Ram's Horn", "dmg", "charm"],
		],
		"two": "heavy_slug",
		"three": ["crit_dmg", 0.05],
		"four": "cannon_bore",
		"twist": "",
		"star": ["dmg", 0.03],
	},
	{
		"id": "juggernaut",
		"hero": "bastion",
		"name": "Juggernaut",
		"style": "push through",
		"color": "6f7d8c",
		"pieces":
		[
			["Juggernaut Cannon", "dmg", ""],
			["Juggernaut Plate", "hp", ""],
			["Stride Boots", "speed", "boots"],
			["Iron Heart", "hp", "gem"],
		],
		"two": "heart_jar",
		"three": ["speed", 0.03],
		"four": "momentum_coil",
		"twist": "",
		"star": ["hp", 8.0],
	},
	{
		"id": "wardens_oath",
		"hero": "bastion",
		"name": "Warden's Oath",
		"style": "elites",
		"color": "9a7b2f",
		"pieces":
		[
			["Oathkeeper Cannon", "elite_dmg", ""],
			["Oath Plate", "guard", ""],
			["Warden's Seal", "elite_dmg", "coin"],
			["Vow Chain", "hp", "amulet"],
		],
		"two": "heavy_slug",
		"three": ["elite_dmg", 0.06],
		"four": "marked_rounds",
		"twist": "",
		"star": ["elite_dmg", 0.04],
	},
	# ---------------------------------------------------------- Jinx
	{
		"id": "high_roller",
		"hero": "jinx",
		"name": "High Roller",
		"style": "crits and gates",
		"color": "e0509a",
		"pieces":
		[
			["High Roller Wand", "crit_dmg", ""],
			["Dealer's Coat", "crit", ""],
			["Loaded Die", "crit", "die"],
			["Gilded Chip", "gold", "coin"],
		],
		"two": "keen_edge",
		"three": ["crit_dmg", 0.05],
		"four": "",
		"twist": "jinx",
		"star": ["crit_dmg", 0.08],
	},
	{
		"id": "jackpot",
		"hero": "jinx",
		"name": "Jackpot",
		"style": "gold",
		"color": "e8c040",
		"pieces":
		[
			["Jackpot Wand", "gold", ""],
			["Golden Coat", "gold", ""],
			["Coin Purse", "balls", "pouch"],
			["Fortune Charm", "elite_balls", "charm"],
		],
		"two": "golden",
		"three": ["gold", 0.04],
		"four": "lucky",
		"twist": "",
		"star": ["gold", 0.04],
	},
	{
		"id": "wildcard",
		"hero": "jinx",
		"name": "Wildcard",
		"style": "the board",
		"color": "9a60e0",
		"pieces":
		[
			["Wildcard Wand", "dmg", ""],
			["Joker's Coat", "hp", ""],
			["Mystery Box", "balls", "die"],
			["Trick Deck", "elite_balls", "coin"],
		],
		"two": "mystery_plus",
		"three": ["balls", 2.0],
		"four": "hacker",
		"twist": "",
		"star": ["balls", 2.0],
	},
	{
		"id": "black_cat",
		"hero": "jinx",
		"name": "Black Cat",
		"style": "luck and speed",
		"color": "6a5a8a",
		"pieces":
		[
			["Black Cat Wand", "crit", ""],
			["Shadow Coat", "speed", ""],
			["Cat's Eye", "crit", "gem"],
			["Nine Lives Charm", "hp", "charm"],
		],
		"two": "light_boots",
		"three": ["crit", 0.02],
		"four": "momentum_coil",
		"twist": "",
		"star": ["crit", 0.015],
	},
	# ---------------------------------------------------------- Volt
	{
		"id": "arc",
		"hero": "volt",
		"name": "Arc",
		"style": "pierce",
		"color": "40c8f0",
		"pieces":
		[
			["Arc Rod", "dmg", ""],
			["Coil Vest", "hp", ""],
			["Spark Plug", "shot_speed", "gem"],
			["Ion Ring", "rate", "ring"],
		],
		"two": "ricochet",
		"three": ["shot_speed", 0.05],
		"four": "drill_tip",
		"twist": "",
		"star": ["dmg", 0.03],
	},
	{
		"id": "conduit",
		"hero": "volt",
		"name": "Conduit",
		"style": "static",
		"color": "5a7ae0",
		"pieces":
		[
			["Conduit Rod", "rate", ""],
			["Grounding Vest", "guard", ""],
			["Static Band", "speed", "ring"],
			["Fuse Charm", "guard", "charm"],
		],
		"two": "static_field",
		"three": ["guard", 0.02],
		"four": "kinetic_ward",
		"twist": "",
		"star": ["guard", 0.02],
	},
	{
		"id": "railgun",
		"hero": "volt",
		"name": "Railgun",
		"style": "big hits",
		"color": "a0d8f0",
		"pieces":
		[
			["Railgun Rod", "crit_dmg", ""],
			["Rail Harness", "hp", ""],
			["Focus Lens", "crit", "lens"],
			["Magnet Core", "shot_speed", "gem"],
		],
		"two": "heavy_slug",
		"three": ["crit_dmg", 0.05],
		"four": "long_barrel",
		"twist": "",
		"star": ["crit_dmg", 0.08],
	},
	{
		"id": "overload",
		"hero": "volt",
		"name": "Overload",
		"style": "fire rate",
		"color": "e8e060",
		"pieces":
		[
			["Overload Rod", "rate", ""],
			["Surge Vest", "speed", ""],
			["Battery", "rate", "flask"],
			["Relay Ring", "dmg", "ring"],
		],
		"two": "hair_trigger",
		"three": ["rate", 0.04],
		"four": "twin_barrel",
		"twist": "",
		"star": ["rate", 0.03],
	},
]

static var _items := {}

# ---------------------------------------------------------------- lookups


static func set_def(id: String) -> Dictionary:
	for s: Dictionary in SETS:
		if s["id"] == id:
			return s
	return {}


static func sets_of(hero: String) -> Array:
	## A hero's four sets, the signature first.
	var out: Array = []
	for s: Dictionary in SETS:
		if s["hero"] == hero:
			out.append(s)
	return out


static func signature(hero: String) -> String:
	var own := sets_of(hero)
	return str(own[0]["id"]) if not own.is_empty() else ""


static func item(id: String) -> Dictionary:
	## {id, set, hero, kind ("weapon", "armor" or "acc"), name, stat,
	## shape, index}; empty for an unknown id.
	if _items.is_empty():
		for s: Dictionary in SETS:
			for i in 4:
				var p: Array = s["pieces"][i]
				var kind: String = ["weapon", "armor", "acc", "acc"][i]
				var shape := str(p[2])
				if i < 2:
					shape = str(HERO_SHAPES[s["hero"]][i])
				var item_id := "%s_%d" % [s["id"], i + 1]
				_items[item_id] = {
					"id": item_id,
					"set": s["id"],
					"hero": s["hero"],
					"kind": kind,
					"name": p[0],
					"stat": p[1],
					"shape": shape,
					"index": i,
				}
	return _items.get(id, {})


static func items_of(hero: String) -> Array:
	var out: Array = []
	for s: Dictionary in sets_of(hero):
		for i in 4:
			out.append("%s_%d" % [s["id"], i + 1])
	return out


static func slot_kind(slot: String) -> String:
	return "acc" if slot.begins_with("acc") else slot


static func fits(item_id: String, slot: String) -> bool:
	var it := item(item_id)
	return not it.is_empty() and it["kind"] == slot_kind(slot)


# ---------------------------------------------------------------- stars


static func star_cap(forge_level: int) -> int:
	## 1 star at Forge 0-1, 2 at Forge 2, 3 at 4, 4 at 6, 5 at 8.
	return clampi(1 + forge_level / FORGE_PER_STAR, 1, STAR_MAX)


static func forge_for_star(star: int) -> int:
	return (star - 1) * FORGE_PER_STAR


static func merge_cost(star: int) -> int:
	## Gold to merge two copies at `star` into one a star higher.
	return int(MERGE_COST[clampi(star, 1, STAR_MAX - 1)])


static func sell_price(star: int) -> int:
	return int(SELL_PRICE[clampi(star, 1, STAR_MAX)])


static func stars_text(star: int) -> String:
	## "2-star". The game fonts have no star glyph; icons draw star pips.
	return "%d-star" % clampi(star, 0, STAR_MAX)


# ---------------------------------------------------------------- text


static func stat_text(key: String, v: float) -> String:
	## "+6% damage", "4% less damage taken", "+12 max HP".
	var s: Dictionary = STATS.get(key, {})
	if s.is_empty():
		return ""
	match str(s["kind"]):
		"pct":
			return "+%s%% %s" % [_num(v * 100.0), s["text"]]
		"less":
			return "%s%% less %s" % [_num(v * 100.0), s["text"]]
	return "+%s %s" % [_num(v), s["text"]]


static func _num(v: float) -> String:
	var r := snappedf(v, 0.01)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else str(r)


static func item_value(item_id: String, star: int) -> float:
	var it := item(item_id)
	if it.is_empty():
		return 0.0
	return float(STATS[it["stat"]]["v"]) * clampi(star, 1, STAR_MAX)


static func item_text(item_id: String, star: int) -> String:
	var it := item(item_id)
	return "" if it.is_empty() else stat_text(it["stat"], item_value(item_id, star))


static func upgrade_name(id: String) -> String:
	var def := UpgradesS.find(id)
	return str(def.get("name", id))


static func bonus_lines(set_id: String) -> Array:
	## [[label, text]] for the set's bonuses, for cards and the sets panel.
	var s := set_def(set_id)
	if s.is_empty():
		return []
	var four := "start with " + upgrade_name(s["four"]) if s["four"] != "" else ""
	if s["twist"] != "":
		var twist: String = TWISTS[s["twist"]]
		four = twist if four == "" else "%s; %s" % [four, twist]
	return [
		["2 pieces", "start with " + upgrade_name(s["two"])],
		["3 pieces", stat_text(s["three"][0], float(s["three"][1]))],
		["4 pieces", four],
		["Per set star", stat_text(s["star"][0], float(s["star"][1]))],
	]


# ---------------------------------------------------------------- sets


static func set_counts(equipped: Array) -> Dictionary:
	## {set_id: {"count": pieces on, "star": set star (0 unless all 4)}}.
	## `equipped` is [{id, star}] with stars already capped.
	var out := {}
	for e: Dictionary in equipped:
		var it := item(str(e["id"]))
		if it.is_empty():
			continue
		var sid: String = it["set"]
		var entry: Dictionary = out.get(sid, {"count": 0, "low": STAR_MAX})
		entry["count"] = int(entry["count"]) + 1
		entry["low"] = mini(int(entry["low"]), int(e["star"]))
		out[sid] = entry
	for sid: String in out:
		var entry: Dictionary = out[sid]
		entry["star"] = int(entry["low"]) if int(entry["count"]) >= 4 else 0
	return out


static func set_being_built(hero: String, equipped: Array) -> String:
	## The set with the most pieces on; ties and an empty doll go to the
	## signature set (it is first in the table).
	var counts := set_counts(equipped)
	var best := signature(hero)
	var best_n := 0
	for s: Dictionary in sets_of(hero):
		var n := int(counts.get(s["id"], {}).get("count", 0))
		if n > best_n:
			best = s["id"]
			best_n = n
	return best


static func apply(run, equipped: Array) -> Array:
	## Gear into a run (after the hero's innate traits): item stats, set
	## bonuses and signature twists. Returns the in-run items the sets grant
	## (RunState.build takes them once the base is fixed).
	for e: Dictionary in equipped:
		var it := item(str(e["id"]))
		if not it.is_empty() and it["hero"] == run.character_id:
			_apply_stat(run, it["stat"], item_value(it["id"], int(e["star"])))
	var grants: Array = []
	var counts := set_counts(equipped)
	for s: Dictionary in SETS:
		if s["hero"] != run.character_id or not counts.has(s["id"]):
			continue
		var n := int(counts[s["id"]]["count"])
		if n >= 2:
			grants.append(s["two"])
		if n >= 3:
			_apply_stat(run, s["three"][0], float(s["three"][1]))
		if n >= 4:
			if s["four"] != "":
				grants.append(s["four"])
			if s["twist"] != "":
				_apply_twist(run, s["twist"])
			var set_star := int(counts[s["id"]]["star"])
			_apply_stat(run, s["star"][0], float(s["star"][1]) * set_star)
	return grants


static func _apply_stat(run, key: String, v: float) -> void:
	match key:
		"dmg":
			run.dmg *= 1.0 + v
		"rate":
			run.fire_rate *= 1.0 + v
		"speed":
			run.move_speed *= 1.0 + v
		"hp":
			run.max_hp += v
		"crit":
			run.crit_chance += v
		"crit_dmg":
			run.crit_mult += v
		"elite_dmg":
			run.elite_dmg_mult += v
		"guard":
			run.dmg_taken_mult *= 1.0 - v
		"regen":
			run.regen += v
		"elite_balls":
			run.elite_ball_mult += v
		"gold":
			run.golden_touch += v
		"balls":
			run.balls += int(round(v))
		"thorns":
			run.thorns += v
		"shot_speed":
			run.bullet_speed *= 1.0 + v
		"shot_size":
			run.bullet_radius *= 1.0 + v
		"burst":
			run.burst_mult += v
		"burst_area":
			run.burst_radius *= 1.0 + v
		"leech":
			run.elite_heal += v


static func _apply_twist(run, key: String) -> void:
	match key:
		"sure_crit":
			run.sure_crit_every = 5
		"burst3":
			if run.burst_interval > 0:
				run.burst_interval = 3
		"heal2":
			run.elite_heal *= 2.0
		"overcharge":
			run.overcharge = true
		"armor2":
			var cfg: Dictionary = BalanceS.CHARACTERS.get(run.character_id, {})
			run.dmg_taken_mult *= float(cfg.get("innate", {}).get("dmg_taken_mult", 1.0))
		"jinx":
			run.lucky_gates += 1
			run.crit_gold = true


# ---------------------------------------------------------------- drops


static func pick_drop(
	hero: String, equipped: Array, owned: Dictionary, roll: float, pick: int, aim := ""
) -> String:
	## A drop for `hero`. `roll` in [0, 1) decides set-directed or any;
	## `pick` is any non-negative integer that chooses within the pool.
	## Set-directed drops come from the set the player aimed drops at (`aim`,
	## one of the hero's sets), else the set being built, and favour its
	## pieces the player does not own yet (`owned`: {item_id: true}).
	var pool: Array = items_of(hero)
	if pool.is_empty():
		return ""
	if roll < DROP_SET_BIAS:
		var sid := aim if set_def(aim).get("hero", "") == hero else set_being_built(hero, equipped)
		var pieces: Array = []
		var missing: Array = []
		for i in 4:
			var id := "%s_%d" % [sid, i + 1]
			pieces.append(id)
			if not owned.has(id):
				missing.append(id)
		pool = missing if not missing.is_empty() else pieces
	return str(pool[pick % pool.size()])


# ---------------------------------------------------------------- healing


static func num(v: Variant, fallback := 0) -> int:
	## A saved number, or `fallback` for null, junk or a non-finite float
	## (int(null) is a script error, and saves are untrusted).
	if v is int:
		return v
	if v is float and is_finite(v):
		return int(v)
	if v is String and (v as String).is_valid_int():
		return (v as String).to_int()
	return fallback


static func heal(raw_gear: Variant, raw_loadouts: Variant) -> Array:
	## A saved gear list and loadouts made valid: [gear, loadouts, next_uid].
	## Gear lasts the whole campaign, so it is healed on every load: copies
	## of unknown items are kept but never equipped, stars are clamped to
	## 1-5, uids are unique, and a loadout only points at copies that exist,
	## belong to its hero and fit the slot, with no item on twice.
	var gear: Array = []
	var seen := {}
	var next_uid := 1
	if raw_gear is Array:
		for e: Variant in raw_gear:
			if not e is Dictionary:
				continue
			var d: Dictionary = e
			var uid := num(d.get("uid"))
			if uid <= 0 or seen.has(uid) or not d.get("id") is String:
				continue
			seen[uid] = true
			var star := clampi(num(d.get("star"), 1), 1, STAR_MAX)
			gear.append({"uid": uid, "id": d["id"], "star": star})
			next_uid = maxi(next_uid, uid + 1)
	var by_uid := {}
	for g: Dictionary in gear:
		by_uid[g["uid"]] = g
	var loadouts := {}
	if raw_loadouts is Dictionary:
		for hero: Variant in raw_loadouts:
			if not BalanceS.CHARACTERS.has(str(hero)) or not raw_loadouts[hero] is Dictionary:
				continue
			var lo: Dictionary = raw_loadouts[hero]
			var clean := {}
			var used := {}
			for slot: String in SLOTS:
				var uid := num(lo.get(slot))
				if not by_uid.has(uid):
					continue
				var id: String = by_uid[uid]["id"]
				var it := item(id)
				if it.is_empty() or it["hero"] != str(hero) or not fits(id, slot):
					continue
				if used.has(id) or used.has(uid):
					continue
				used[id] = true
				used[uid] = true
				clean[slot] = uid
			if not clean.is_empty():
				loadouts[str(hero)] = clean
	return [gear, loadouts, next_uid]
