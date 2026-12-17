class_name Town
extends RefCounted
## The Town (docs/MENU_PLAN.md, The Town): a grid around the Lantern where
## the six permanent upgrades stand as buildings. Pure data and rules, so
## the smoke suite can test it without autoloads; Meta owns the saved state
## and calls these.
##
## Power comes from building levels (Meta.upgrade_levels, same ids as
## BalanceS.META_UPGRADES), never from where things stand. The Town is kept
## when a ring is cleared; gold and Shards are not.
##
## Saved shape: {"lantern": level, "placed": [{"id": id, "x": col, "y": row,
## "turn": quarter turns}]}

const BalanceS := preload("res://src/balance.gd")

const GRID := Vector2i(24, 32)
const TILE := 32
const LANTERN_SIZE := Vector2i(3, 3)
## Top-left cell of the Lantern, which stands in the middle and never moves.
const LANTERN_AT := Vector2i(10, 14)
const BUILDING_SIZE := Vector2i(2, 2)
const LANTERN_MAX := 10
## A building faces one of four ways. "turn" counts quarter turns from its
## model's own facing; only the picture uses it, never the rules.
const TURNS := 4

## The six buildings, in drawer order. "id" is the META_UPGRADES id whose
## level the building carries; "lantern" is the Lantern level that unlocks it.
const BUILDINGS := [
	{"id": "vital", "name": "Hearth", "lantern": 1, "icon": "campfire"},
	{"id": "power", "name": "Forge", "lantern": 1, "icon": "anvil"},
	{"id": "headstart", "name": "Orb Cellar", "lantern": 2, "icon": "gold"},
	{"id": "rapid", "name": "Gunsmith", "lantern": 2, "icon": "stat_rate"},
	{"id": "bounty", "name": "Hunters' Hall", "lantern": 3, "icon": "trophy"},
	{"id": "swift", "name": "Scout Lodge", "lantern": 4, "icon": "stat_speed"},
]

## What it takes to raise the Lantern: index 0 is the step to level 2.
## Needs: ["level", id, n] a building at level n or more;
## ["many", count, n] that many buildings at level n or more;
## ["wins", n] this ring's Warden beaten n times.
## Ring 1 asks only gold, so a new player is never blocked by Shards.
const LANTERN_STEPS := [
	{"gold": 250, "shards": 0, "needs": [["level", "vital", 1], ["level", "power", 1]]},
	{"gold": 600, "shards": 0, "needs": [["level", "vital", 2], ["level", "power", 2]]},
	{
		"gold": 1200,
		"shards": 2,
		"needs": [["level", "headstart", 2], ["level", "rapid", 2], ["wins", 1]],
	},
	{"gold": 2000, "shards": 3, "needs": [["many", 3, 4]]},
	{"gold": 3000, "shards": 3, "needs": [["level", "bounty", 4], ["wins", 1]]},
	{"gold": 4500, "shards": 4, "needs": [["many", 4, 5]]},
	{"gold": 6500, "shards": 4, "needs": [["level", "swift", 5], ["wins", 1]]},
	{"gold": 9000, "shards": 5, "needs": [["many", 5, 7]]},
	{"gold": 12000, "shards": 6, "needs": [["many", 5, 8], ["wins", 1]]},
]


static func empty() -> Dictionary:
	return {"lantern": 1, "placed": []}


static func building(id: String) -> Dictionary:
	for b: Dictionary in BUILDINGS:
		if b["id"] == id:
			return b
	return {}


static func upgrade_def(id: String) -> Dictionary:
	for def: Dictionary in BalanceS.META_UPGRADES:
		if def["id"] == id:
			return def
	return {}


static func lantern_cap(area: int) -> int:
	## Level 3 in ring 1, two more per ring cleared, so ring 1 can never be
	## farmed into a full town.
	return mini(LANTERN_MAX, 3 + 2 * maxi(0, area - 1))


static func building_cap(id: String, lantern: int) -> int:
	## A building can reach the Lantern's level, up to its own ceiling.
	return mini(lantern, int(upgrade_def(id).get("max", 0)))


static func unlocked(id: String, lantern: int) -> bool:
	return lantern >= int(building(id).get("lantern", 99))


# ---------------------------------------------------------------- the grid


static func cell_of(town: Dictionary, id: String) -> Vector2i:
	## The building's top-left cell, or (-1, -1) when it is not placed.
	for p: Dictionary in town.get("placed", []):
		if p.get("id") == id:
			return Vector2i(int(p["x"]), int(p["y"]))
	return Vector2i(-1, -1)


static func is_placed(town: Dictionary, id: String) -> bool:
	return cell_of(town, id).x >= 0


static func turn_of(town: Dictionary, id: String) -> int:
	## A placed building's quarter turns (0 when it is not placed).
	for p: Dictionary in town.get("placed", []):
		if p.get("id") == id:
			return posmod(_num(p.get("turn"), 0), TURNS)
	return 0


static func set_turn(town: Dictionary, id: String, turn: int) -> bool:
	## Face a placed building another way. False when it is not placed.
	for p: Dictionary in town.get("placed", []):
		if p.get("id") == id:
			p["turn"] = posmod(turn, TURNS)
			return true
	return false


static func footprint(cell: Vector2i) -> Rect2i:
	return Rect2i(cell, BUILDING_SIZE)


static func lantern_rect() -> Rect2i:
	return Rect2i(LANTERN_AT, LANTERN_SIZE)


static func fits(town: Dictionary, id: String, cell: Vector2i) -> bool:
	## In bounds and clear of the Lantern and every other building (the one
	## being moved does not block itself).
	var r := footprint(cell)
	if not Rect2i(Vector2i.ZERO, GRID).encloses(r) or r.intersects(lantern_rect()):
		return false
	for p: Dictionary in town.get("placed", []):
		if p.get("id") == id:
			continue
		if r.intersects(footprint(Vector2i(int(p["x"]), int(p["y"])))):
			return false
	return true


static func place(town: Dictionary, id: String, cell: Vector2i) -> bool:
	## Place or move a building (a move keeps its facing). Returns false (and
	## changes nothing) when the spot does not fit.
	if building(id).is_empty() or not fits(town, id, cell):
		return false
	var placed: Array = town.get("placed", [])
	for p: Dictionary in placed:
		if p.get("id") == id:
			p["x"] = cell.x
			p["y"] = cell.y
			return true
	placed.append({"id": id, "x": cell.x, "y": cell.y, "turn": 0})
	town["placed"] = placed
	return true


static func free_spot(town: Dictionary, id: String) -> Vector2i:
	## The nearest spot to the Lantern that fits, leaving a one-tile path
	## around each building. (-1, -1) when the grid is full.
	var centre := Vector2(LANTERN_AT) + Vector2(LANTERN_SIZE) * 0.5
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(0, GRID.y - 1):
		for x in range(0, GRID.x - 1):
			var cell := Vector2i(x, y)
			if not _fits_with_gap(town, id, cell):
				continue
			var d := (Vector2(cell) + Vector2(BUILDING_SIZE) * 0.5).distance_squared_to(centre)
			if d < best_d:
				best_d = d
				best = cell
	if best.x < 0:
		for y in range(0, GRID.y - 1):
			for x in range(0, GRID.x - 1):
				if fits(town, id, Vector2i(x, y)):
					return Vector2i(x, y)
	return best


static func _fits_with_gap(town: Dictionary, id: String, cell: Vector2i) -> bool:
	if not fits(town, id, cell):
		return false
	var grown := footprint(cell).grow(1)
	if grown.intersects(lantern_rect()):
		return false
	for p: Dictionary in town.get("placed", []):
		if p.get("id") != id and grown.intersects(footprint(Vector2i(int(p["x"]), int(p["y"])))):
			return false
	return true


static func validate(raw: Variant, levels: Dictionary) -> Dictionary:
	## Make any saved (or missing) town safe to use: unknown ids, duplicates,
	## overlaps and out-of-bounds pieces are dropped and re-placed, every
	## building with a level is placed, and the Lantern is high enough for
	## the levels the save already has (old saves had no Lantern).
	var town := empty()
	var src: Dictionary = raw if raw is Dictionary else {}
	var lantern := clampi(_num(src.get("lantern"), 1), 1, LANTERN_MAX)
	var placed_src: Variant = src.get("placed", [])
	if placed_src is Array:
		for p: Variant in placed_src:
			if not p is Dictionary:
				continue
			var id := str((p as Dictionary).get("id", ""))
			if building(id).is_empty() or is_placed(town, id):
				continue
			var cell := Vector2i(_num(p.get("x"), -1), _num(p.get("y"), -1))
			if place(town, id, cell):
				set_turn(town, id, _num(p.get("turn"), 0))
	for b: Dictionary in BUILDINGS:
		var id: String = b["id"]
		var lvl := _num(levels.get(id), 0)
		if lvl <= 0:
			continue
		lantern = maxi(lantern, maxi(lvl, int(b["lantern"])))
		if not is_placed(town, id):
			var spot := free_spot(town, id)
			if spot.x >= 0:
				place(town, id, spot)
	town["lantern"] = mini(lantern, LANTERN_MAX)
	return town


static func _num(v: Variant, fallback: int) -> int:
	## A saved number, or the fallback for null, text or anything else a
	## hand-edited or corrupted save might hold (int(null) would throw).
	return int(v) if v is int or v is float else fallback


# ---------------------------------------------------------------- the Lantern


static func next_step(lantern: int) -> Dictionary:
	## Requirements for the next Lantern level, or {} at the top.
	if lantern >= LANTERN_MAX or lantern - 1 >= LANTERN_STEPS.size():
		return {}
	return LANTERN_STEPS[lantern - 1]


static func need_met(need: Array, levels: Dictionary, area_wins: int) -> bool:
	match str(need[0]):
		"level":
			return int(levels.get(str(need[1]), 0)) >= int(need[2])
		"many":
			var count := 0
			for b: Dictionary in BUILDINGS:
				if int(levels.get(b["id"], 0)) >= int(need[2]):
					count += 1
			return count >= int(need[1])
		"wins":
			return area_wins >= int(need[1])
	return false


static func need_text(need: Array) -> String:
	match str(need[0]):
		"level":
			return "%s level %d" % [building(str(need[1]))["name"], int(need[2])]
		"many":
			return "%d buildings at level %d" % [int(need[1]), int(need[2])]
		"wins":
			return (
				"Beat this ring's Warden"
				if int(need[1]) == 1
				else ("Beat this ring's Warden %d times" % int(need[1]))
			)
	return "?"


static func lantern_blocker(
	lantern: int, area: int, levels: Dictionary, area_wins: int, gold: int, shards: int
) -> String:
	## Why the Lantern cannot rise right now, or "" when it can.
	var step := next_step(lantern)
	if step.is_empty():
		return "The Lantern burns at its brightest."
	if lantern >= lantern_cap(area):
		return "Clear this ring to raise the Lantern higher."
	for need: Array in step["needs"]:
		if not need_met(need, levels, area_wins):
			return "Needs: " + need_text(need)
	if gold < int(step["gold"]):
		return "Needs %s gold" % BalanceS.fmt(int(step["gold"]))
	if shards < int(step["shards"]):
		return "Needs %d shards" % int(step["shards"])
	return ""


static func upgrade_blocker(id: String, town: Dictionary, levels: Dictionary, gold: int) -> String:
	## Why a building cannot be upgraded right now, or "".
	var lantern := int(town.get("lantern", 1))
	if not unlocked(id, lantern):
		return "Raise the Lantern to level %d" % int(building(id)["lantern"])
	var lvl := int(levels.get(id, 0))
	var def := upgrade_def(id)
	if lvl >= int(def["max"]):
		return "Fully upgraded"
	if lvl >= building_cap(id, lantern):
		return "Raise the Lantern to go higher"
	if gold < BalanceS.meta_cost(def, lvl):
		return "Not enough gold"
	return ""
