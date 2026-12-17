extends RefCounted
## The Town's decorations (docs/MENU_PLAN.md, Decorations): ornaments bought
## with gold for looks and Glow, and monuments, earned statues that grow
## from lifetime deeds and give combat power. Pure data and helpers; the
## grid rules (where things fit) stay in src/town.gd.

const BalanceS := preload("res://src/balance.gd")
const ArtS := preload("res://src/ui/menu/town_art.gd")

## Quarter turns in a full turn (Town.TURNS is this).
const TURNS := 4

## Earned statues (docs/MENU_PLAN.md, Decorations): each grows from a
## lifetime deed. "marks" are the deed counts that open levels 1-5, set so
## that at a normal pace the levels open after about 1, 3, 8, 18 and 40
## runs: the first levels come quickly, the last are earned (the owner:
## "longer to upgrade so that strength feels deserved"). "per" is the
## effect of one level (see RunState.build).
const MONUMENTS := [
	{
		"id": "bulwark",
		"name": "Bulwark Statue",
		"lantern": 2,
		"deed": "waves",
		"marks": [12, 35, 90, 200, 440],
		"per": 0.03,
	},
	{
		"id": "mage",
		"name": "Mage Statue",
		"lantern": 3,
		"deed": "crits",
		"marks": [300, 1000, 2800, 6300, 14000],
		"per": 0.01,
	},
	{
		"id": "huntress",
		"name": "Huntress Statue",
		"lantern": 4,
		"deed": "elites",
		"marks": [40, 115, 300, 680, 1500],
		"per": 0.08,
	},
	{
		"id": "sun",
		"name": "Sun Shrine",
		"lantern": 5,
		"deed": "wardens",
		"marks": [1, 2, 6, 13, 28],
		"per": 0.2,
	},
]

const MONUMENT_MAX := 5

## The Mage Statue's critical damage per level, beside its crit chance.
const MAGE_CRIT_DMG := 0.10

## Crits a single run can add to the Mage Statue's deed, so a crit build
## gets there sooner but not in a handful of runs (a typical run lands
## about 350; the most seen was 3,116).
const CRITS_PER_RUN_MAX := 800

## Gold to raise a monument to levels 2, 3, 4 and 5 (level 1 is free).
const MONUMENT_RAISE := [400, 1200, 3000, 6000]

const DEED_NAMES := {
	"waves": "Waves cleared",
	"crits": "Critical hits",
	"elites": "Elites slain",
	"wardens": "Wardens felled",
}

## Ornaments, bought with gold for looks and Glow. "turns" are the quarter
## turns each may face (flags only their two front-facing ways, never
## mirrored); one turn means it has no TURN button.
const ORNAMENTS := [
	{"id": "flag", "name": "Flag", "lantern": 1, "gold": 120, "glow": 1, "turns": [0, 3]},
	{"id": "shrub", "name": "Shrub", "lantern": 1, "gold": 80, "glow": 1, "turns": [0]},
	{"id": "lamp", "name": "Lamp Post", "lantern": 1, "gold": 150, "glow": 2, "turns": [0]},
	{"id": "bench", "name": "Bench", "lantern": 2, "gold": 120, "glow": 1, "turns": [0, 1, 2, 3]},
	{"id": "flower", "name": "Flower Bed", "lantern": 2, "gold": 100, "glow": 1, "turns": [0]},
	{"id": "brazier", "name": "Brazier", "lantern": 3, "gold": 250, "glow": 2, "turns": [0]},
	{"id": "banner", "name": "Banner Pole", "lantern": 3, "gold": 200, "glow": 1, "turns": [0, 3]},
	{
		"id": "fountain",
		"name": "Orb Fountain",
		"lantern": 5,
		"gold": 1500,
		"glow": 6,
		"turns": [0],
		"size": Vector2i(2, 2),
	},
]

## Each copy of an ornament costs this much more than the last.
const ORNAMENT_GROWTH := 1.15

## The most ornaments a town can hold, placed and stored together.
const ORNAMENT_MAX := 120

## Only this many placed copies of each kind give Glow.
const GLOW_COPIES := 3

## Run gold per Glow point, and the cap: this many points per Lantern level.
const GLOW_GOLD := 0.005

const GLOW_PER_LANTERN := 2

## The Town's own banner: the default flag and the fallback for a country
## the game no longer knows.
const TOWN_FLAG := "town"


static func monument(id: String) -> Dictionary:
	for m: Dictionary in MONUMENTS:
		if m["id"] == id:
			return m
	return {}


static func ornament(id: String) -> Dictionary:
	for o: Dictionary in ORNAMENTS:
		if o["id"] == id:
			return o
	return {}


static func is_monument(id: String) -> bool:
	return not monument(id).is_empty()


static func turns_of(id: String) -> Array:
	## The quarter turns a piece may face.
	var o := ornament(id)
	return o["turns"] if not o.is_empty() else [0, 1, 2, 3]


static func next_turn(id: String, turn: int) -> int:
	## The next allowed facing after `turn`, clockwise on screen.
	var turns := turns_of(id)
	var i := turns.find(turn)
	return int(turns[(i + 1) % turns.size()]) if i >= 0 else int(turns[0])


static func snap_turn(id: String, turn: int) -> int:
	## A saved turn made allowed: kept if allowed, else the first allowed.
	var t := posmod(turn, TURNS)
	return t if turns_of(id).has(t) else int(turns_of(id)[0])


static func flag_known(code: String) -> bool:
	return ArtS.FLAG_NAMES.has(code)


static func flag_is_country(code: String) -> bool:
	## Countries use their two-letter ISO code; the Town's banner, animals
	## and silly banners have longer codes (tools/town_flags.py).
	return code.length() == 2


static func ornament_key(kind: String, variant: String, turn: int) -> String:
	## An ornament's sprite in the art table (src/ui/menu/town_art.gd).
	if kind == "flag":
		return "flag_%s_%d" % [variant, turn]
	return "%s_%d" % [kind, turn]


static func monument_look(lvl: int) -> int:
	## A statue's material: stone (levels 1-2), bronze (3-4), gold (5).
	return 1 if lvl <= 2 else (2 if lvl <= 4 else 3)


static func decor_key(uid: int) -> String:
	## How a placed ornament is named in taps and moves: "decor:<uid>".
	return "decor:%d" % uid


static func decor_uid(key: String) -> int:
	return int(key.trim_prefix("decor:")) if key.begins_with("decor:") else -1


static func stock_key(kind: String, variant: String) -> String:
	return "flag:" + variant if kind == "flag" else kind


static func ornament_count(town: Dictionary) -> int:
	## Ornaments placed and stored together (capped at ORNAMENT_MAX).
	var n: int = town.get("decor", []).size()
	for k: String in town.get("stock", {}):
		n += int(town["stock"][k])
	return n


static func ornament_price(town: Dictionary, kind: String) -> int:
	## The next copy's gold: each copy ever bought adds 15%.
	var o := ornament(kind)
	var n := int(town.get("bought", {}).get(kind, 0))
	return int(round(float(o.get("gold", 0)) * pow(ORNAMENT_GROWTH, n)))


static func glow_points(town: Dictionary) -> int:
	## Glow from placed ornaments: the first GLOW_COPIES of each kind count.
	var counts := {}
	var points := 0
	for d: Dictionary in town.get("decor", []):
		var kind := str(d["id"])
		counts[kind] = int(counts.get(kind, 0)) + 1
		if int(counts[kind]) <= GLOW_COPIES:
			points += int(ornament(kind).get("glow", 0))
	return points


static func glow_cap(town: Dictionary) -> int:
	return GLOW_PER_LANTERN * int(town.get("lantern", 1))


static func glow_bonus(town: Dictionary) -> float:
	## The run-gold bonus from Glow (0.10 is +10%).
	return mini(glow_points(town), glow_cap(town)) * GLOW_GOLD


static func deed_level(id: String, deeds: Dictionary) -> int:
	## How many of a monument's marks its deed has passed (0-5).
	var m := monument(id)
	if m.is_empty():
		return 0
	var count := int(deeds.get(m["deed"], 0))
	var lvl := 0
	for mark: int in m["marks"]:
		if count >= mark:
			lvl += 1
	return lvl


static func next_mark(id: String, lvl: int) -> int:
	## The deed count that opens level lvl + 1, or 0 past the top.
	var marks: Array = monument(id).get("marks", [])
	return int(marks[lvl]) if lvl < marks.size() else 0


static func monument_level(town: Dictionary, id: String) -> int:
	return int(town.get("monuments", {}).get(id, 0))


static func raise_cost(lvl: int) -> int:
	## Gold to go from level lvl to lvl + 1 (level 1 is free).
	return int(MONUMENT_RAISE[lvl - 1]) if lvl >= 1 and lvl <= MONUMENT_RAISE.size() else 0


static func raise_blocker(town: Dictionary, id: String, deeds: Dictionary, gold: int) -> String:
	## Why a standing monument cannot rise right now, or "".
	var lvl := monument_level(town, id)
	if lvl <= 0:
		return "Not built yet"
	if lvl >= MONUMENT_MAX:
		return "Fully raised"
	var m := monument(id)
	if deed_level(id, deeds) <= lvl:
		return (
			"Next level at %s %s"
			% [BalanceS.fmt(next_mark(id, lvl)), str(DEED_NAMES[m["deed"]]).to_lower()]
		)
	if lvl >= int(town.get("lantern", 1)):
		return "Raise the Lantern to go higher"
	if gold < raise_cost(lvl):
		return "Not enough gold"
	return ""


static func effect_text(id: String, lvl: int) -> String:
	## What a monument gives at level lvl, in words.
	var per := float(monument(id).get("per", 0.0)) * lvl
	match id:
		"bulwark":
			return "%d%% less damage taken" % roundi(per * 100.0)
		"mage":
			return (
				"+%d%% crit chance, +%d%% crit damage"
				% [roundi(per * 100.0), roundi(MAGE_CRIT_DMG * lvl * 100.0)]
			)
		"huntress":
			return "+%d%% damage to elites" % roundi(per * 100.0)
		"sun":
			return "+%s HP per second" % str(snappedf(per, 0.01))
	return ""


static func short_text(id: String, lvl: int) -> String:
	## A statue's effect in a few words, for the Play page's chips.
	var per := float(monument(id).get("per", 0.0)) * lvl
	match id:
		"bulwark":
			return "−%d%% damage taken" % roundi(per * 100.0)
		"mage":
			return (
				"+%d%% crit, +%d%% crit dmg"
				% [roundi(per * 100.0), roundi(MAGE_CRIT_DMG * lvl * 100.0)]
			)
		"huntress":
			return "+%d%% vs elites" % roundi(per * 100.0)
		"sun":
			return "+%s HP/s" % str(snappedf(per, 0.01))
	return ""


static func statues_text(levels: Dictionary) -> String:
	## Every standing statue's effect, for the hero's stats on Play.
	var parts := []
	for m: Dictionary in MONUMENTS:
		var lvl := int(levels.get(m["id"], 0))
		if lvl > 0:
			parts.append(effect_text(m["id"], lvl))
	return "  ·  ".join(parts)
