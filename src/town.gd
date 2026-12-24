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
## "turn": quarter turns}], "decor": [{"uid": n, "id": kind, "v": variant,
## "x": col, "y": row, "turn": quarter turns}], "stock": {"kind" or
## "flag:code": count}, "bought": {kind: copies ever bought}, "monuments":
## {id: level}, "next_uid": n}. Buildings and monuments stand in "placed"
## (each is unique); ornaments in "decor" (any number, each with a uid).

const BalanceS := preload("res://src/balance.gd")
const DecorS := preload("res://src/town_decor.gd")
## Where Shards come from, for the Lantern panels.
const SHARDS_HINT := "Shards come from beating this ring's Warden."
## The Lantern panel's note where catch_up_ring() holds.
const CATCH_UP_HINT := "Past ring 5 the Lantern asks only for gold and buildings."

const GRID := Vector2i(24, 32)
const TILE := 32
const LANTERN_SIZE := Vector2i(3, 3)
## Top-left cell of the Lantern, which stands in the middle and never moves.
const LANTERN_AT := Vector2i(10, 14)
const BUILDING_SIZE := Vector2i(2, 2)
const LANTERN_MAX := 10
## A building faces one of four ways. "turn" counts quarter turns from its
## model's own facing; only the picture uses it, never the rules.
const TURNS := DecorS.TURNS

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
	{"gold": 625, "shards": 0, "needs": [["level", "vital", 1], ["level", "power", 1]]},
	{"gold": 4000, "shards": 0, "needs": [["level", "vital", 2], ["level", "power", 2]]},
	{
		"gold": 4500,
		"shards": 2,
		"needs": [["level", "headstart", 2], ["level", "rapid", 2], ["wins", 1]],
	},
	{"gold": 5000, "shards": 3, "needs": [["many", 3, 4]]},
	{"gold": 7500, "shards": 3, "needs": [["level", "bounty", 4], ["wins", 1]]},
	{"gold": 11250, "shards": 4, "needs": [["many", 4, 5]]},
	{"gold": 16250, "shards": 4, "needs": [["level", "swift", 5], ["wins", 1]]},
	{"gold": 22500, "shards": 5, "needs": [["many", 5, 7]]},
	{"gold": 30000, "shards": 6, "needs": [["many", 5, 8], ["wins", 1]]},
]


static func empty() -> Dictionary:
	return {
		"lantern": 1,
		"placed": [],
		"decor": [],
		"stock": {},
		"bought": {},
		"monuments": {},
		"next_uid": 1,
	}


static func building(id: String) -> Dictionary:
	for b: Dictionary in BUILDINGS:
		if b["id"] == id:
			return b
	return {}


static func size_of(id: String) -> Vector2i:
	## A piece's footprint in cells: 2x2 for buildings and monuments,
	## an ornament's own size (1x1 unless it says).
	var o := DecorS.ornament(id)
	if not o.is_empty():
		return o.get("size", Vector2i.ONE)
	return BUILDING_SIZE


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
	## Buildings, monuments and ornaments all open at a Lantern level.
	var def := building(id)
	if def.is_empty():
		def = DecorS.monument(id)
	if def.is_empty():
		def = DecorS.ornament(id)
	return lantern >= int(def.get("lantern", 99))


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


static func occupied(town: Dictionary, skip := "") -> Array:
	## Every footprint on the grid but the piece named `skip` (a building or
	## monument id, or "decor:<uid>"): the Lantern, then placed pieces, then
	## ornaments.
	var out := [lantern_rect()]
	for p: Dictionary in town.get("placed", []):
		if str(p.get("id")) != skip:
			out.append(Rect2i(Vector2i(int(p["x"]), int(p["y"])), size_of(str(p["id"]))))
	for d: Dictionary in town.get("decor", []):
		if DecorS.decor_key(int(d["uid"])) != skip:
			out.append(Rect2i(Vector2i(int(d["x"]), int(d["y"])), size_of(str(d["id"]))))
	return out


static func fits_rect(town: Dictionary, r: Rect2i, skip := "") -> bool:
	## In bounds and clear of everything else (the piece being moved, named
	## by `skip`, does not block itself).
	if not Rect2i(Vector2i.ZERO, GRID).encloses(r):
		return false
	for o: Rect2i in occupied(town, skip):
		if r.intersects(o):
			return false
	return true


static func fits(town: Dictionary, id: String, cell: Vector2i) -> bool:
	## Can the building or monument `id` (or a new ornament of kind `id`)
	## stand at `cell`? A building being moved does not block itself.
	return fits_rect(town, Rect2i(cell, size_of(id)), id)


static func place(town: Dictionary, id: String, cell: Vector2i) -> bool:
	## Place or move a building or monument (a move keeps its facing).
	## Returns false (and changes nothing) when the spot does not fit.
	if (building(id).is_empty() and DecorS.monument(id).is_empty()) or not fits(town, id, cell):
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


static func free_spot(
	town: Dictionary, id: String, near := Vector2(-1, -1), gap := true
) -> Vector2i:
	## The nearest spot to `near` (in cells; the Lantern by default) where
	## `id` fits, leaving a one-tile path around it unless `gap` is false.
	## (-1, -1) when the grid is full. Ornaments and everything else count
	## as occupied.
	var cells := size_of(id)
	var centre := near if near.x >= 0.0 else Vector2(LANTERN_AT) + Vector2(LANTERN_SIZE) * 0.5
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(0, GRID.y - cells.y + 1):
		for x in range(0, GRID.x - cells.x + 1):
			var cell := Vector2i(x, y)
			if not (_fits_with_gap(town, id, cell) if gap else fits(town, id, cell)):
				continue
			var d := (Vector2(cell) + Vector2(cells) * 0.5).distance_squared_to(centre)
			if d < best_d:
				best_d = d
				best = cell
	if best.x < 0:
		for y in range(0, GRID.y - cells.y + 1):
			for x in range(0, GRID.x - cells.x + 1):
				if fits(town, id, Vector2i(x, y)):
					return Vector2i(x, y)
	return best


static func _fits_with_gap(town: Dictionary, id: String, cell: Vector2i) -> bool:
	if not fits(town, id, cell):
		return false
	var grown := Rect2i(cell, size_of(id)).grow(1)
	for o: Rect2i in occupied(town, id):
		if grown.intersects(o):
			return false
	return true


# ---------------------------------------------------------------- ornaments


static func decor_entry(town: Dictionary, uid: int) -> Dictionary:
	for d: Dictionary in town.get("decor", []):
		if int(d["uid"]) == uid:
			return d
	return {}


static func add_decor(
	town: Dictionary, kind: String, variant: String, cell: Vector2i, turn: int
) -> int:
	## Stand a new ornament on the grid. Returns its uid, or -1 when the spot
	## does not fit. (No gold or stock here: Meta does that.)
	if DecorS.ornament(kind).is_empty() or not fits_rect(town, Rect2i(cell, size_of(kind))):
		return -1
	var uid := int(town.get("next_uid", 1))
	town["next_uid"] = uid + 1
	var list: Array = town.get("decor", [])
	(
		list
		. append(
			{
				"uid": uid,
				"id": kind,
				"v": variant if kind == "flag" else "",
				"x": cell.x,
				"y": cell.y,
				"turn": DecorS.snap_turn(kind, turn),
			}
		)
	)
	town["decor"] = list
	return uid


static func move_decor(town: Dictionary, uid: int, cell: Vector2i, turn := -1) -> bool:
	var d := decor_entry(town, uid)
	if d.is_empty():
		return false
	var kind := str(d["id"])
	if not fits_rect(town, Rect2i(cell, size_of(kind)), DecorS.decor_key(uid)):
		return false
	d["x"] = cell.x
	d["y"] = cell.y
	if turn >= 0:
		d["turn"] = DecorS.snap_turn(kind, turn)
	return true


static func store_decor(town: Dictionary, uid: int) -> bool:
	## Take an ornament off the grid and keep it in the drawer.
	var d := decor_entry(town, uid)
	if d.is_empty():
		return false
	town["decor"].erase(d)
	_stock_add(town, DecorS.stock_key(str(d["id"]), str(d["v"])), 1)
	return true


static func _stock_add(town: Dictionary, key: String, n: int) -> void:
	var stock: Dictionary = town.get("stock", {})
	stock[key] = int(stock.get(key, 0)) + n
	if int(stock[key]) <= 0:
		stock.erase(key)
	town["stock"] = stock


static func take_stock(town: Dictionary, kind: String, variant: String) -> bool:
	## Use one stored ornament. False when none is stored.
	var key := DecorS.stock_key(kind, variant)
	if int(town.get("stock", {}).get(key, 0)) <= 0:
		return false
	_stock_add(town, key, -1)
	return true


# ---------------------------------------------------------------- monuments


static func can_place_monument(town: Dictionary, id: String, deeds: Dictionary) -> bool:
	## Earned (first mark passed), opened by the Lantern and not standing.
	return (
		DecorS.deed_level(id, deeds) >= 1
		and unlocked(id, int(town.get("lantern", 1)))
		and not is_placed(town, id)
	)


static func validate(raw: Variant, levels: Dictionary) -> Dictionary:
	## Make any saved (or missing) town safe to use: unknown ids, duplicates,
	## overlaps and out-of-bounds pieces are dropped and re-placed, every
	## building and monument with a level is placed, and the Lantern is high
	## enough for the levels the save already has (old saves had no
	## Lantern). A paid ornament is never deleted: one that cannot stand
	## where it was goes to the stock, and a flag of a country the game no
	## longer knows becomes the Town's banner. (The one exception: a corrupted
	## save holding more than DecorS.ORNAMENT_MAX.)
	var town := empty()
	var src: Dictionary = raw if raw is Dictionary else {}
	var lantern := clampi(_num(src.get("lantern"), 1), 1, LANTERN_MAX)
	var mons: Variant = src.get("monuments", {})
	if mons is Dictionary:
		for m: Dictionary in DecorS.MONUMENTS:
			var lvl := clampi(_num((mons as Dictionary).get(m["id"]), 0), 0, DecorS.MONUMENT_MAX)
			if lvl > 0:
				town["monuments"][m["id"]] = lvl
	town["next_uid"] = maxi(1, _num(src.get("next_uid"), 1))
	# 1. Buildings and monuments where they stood.
	var placed_src: Variant = src.get("placed", [])
	if placed_src is Array:
		for p: Variant in placed_src:
			if not p is Dictionary:
				continue
			var id := str((p as Dictionary).get("id", ""))
			if is_placed(town, id) or (DecorS.monument(id).is_empty() and building(id).is_empty()):
				continue
			if DecorS.is_monument(id) and DecorS.monument_level(town, id) <= 0:
				continue
			var cell := Vector2i(_num(p.get("x"), -1), _num(p.get("y"), -1))
			if place(town, id, cell):
				set_turn(town, id, _num(p.get("turn"), 0))
	# 2. Ornaments where they stood, or into the stock.
	var stock_src: Variant = src.get("stock", {})
	if stock_src is Dictionary:
		for key: Variant in stock_src:
			var k := str(key)
			var kind := k.get_slice(":", 0)
			if DecorS.ornament(kind).is_empty():
				continue
			if kind == "flag" and not DecorS.flag_known(k.trim_prefix("flag:")):
				k = DecorS.stock_key("flag", DecorS.TOWN_FLAG)
			_stock_add(town, k, maxi(0, _num((stock_src as Dictionary)[key], 0)))
	var used := {}
	var decor_src: Variant = src.get("decor", [])
	if decor_src is Array:
		for d: Variant in decor_src:
			if not d is Dictionary:
				continue
			var kind := str((d as Dictionary).get("id", ""))
			if DecorS.ornament(kind).is_empty():
				continue
			var variant := str(d.get("v", "")) if kind == "flag" else ""
			if kind == "flag" and not DecorS.flag_known(variant):
				variant = DecorS.TOWN_FLAG
			var cell := Vector2i(_num(d.get("x"), -1), _num(d.get("y"), -1))
			var uid := add_decor(town, kind, variant, cell, _num(d.get("turn"), 0))
			if uid < 0:
				_stock_add(town, DecorS.stock_key(kind, variant), 1)
				continue
			# Keep the saved uid when it is a fresh, whole number.
			var saved := _num(d.get("uid"), -1)
			if saved > 0 and not used.has(saved):
				decor_entry(town, uid)["uid"] = saved
				used[saved] = true
				town["next_uid"] = maxi(int(town["next_uid"]), saved + 1)
			else:
				used[uid] = true
	# Never more than DecorS.ORNAMENT_MAX: extra stored copies go first. Only
	# a corrupted save gets here (the game never sells past the cap), and it
	# is the one case where ornaments are dropped.
	while DecorS.ornament_count(town) > DecorS.ORNAMENT_MAX and not town["stock"].is_empty():
		_stock_add(town, str(town["stock"].keys()[0]), -1)
	while DecorS.ornament_count(town) > DecorS.ORNAMENT_MAX:
		town["decor"].pop_back()
	# The next uid follows the highest one standing, so loading is stable.
	var top := 0
	for d: Dictionary in town["decor"]:
		top = maxi(top, int(d["uid"]))
	town["next_uid"] = top + 1
	# Copies bought set the next price: never fewer than are owned.
	var owned := {}
	for d: Dictionary in town["decor"]:
		owned[d["id"]] = int(owned.get(d["id"], 0)) + 1
	for key: String in town["stock"]:
		var kind := key.get_slice(":", 0)
		owned[kind] = int(owned.get(kind, 0)) + int(town["stock"][key])
	var bought_src: Variant = src.get("bought", {})
	for o: Dictionary in DecorS.ORNAMENTS:
		var n := int(owned.get(o["id"], 0))
		if bought_src is Dictionary:
			n = maxi(n, _num((bought_src as Dictionary).get(o["id"]), 0))
		if n > 0:
			town["bought"][o["id"]] = n
	# 3. Anything with a level that is not standing gets the nearest spot.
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
	for m: Dictionary in DecorS.MONUMENTS:
		var id: String = m["id"]
		var lvl := DecorS.monument_level(town, id)
		if lvl <= 0:
			continue
		lantern = maxi(lantern, maxi(lvl, int(m["lantern"])))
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


static func catch_up_ring(area: int) -> bool:
	## From ring 6 on, raising the Lantern is only catching up: the ring
	## before already allowed the top. A clear wipes wins and Shards, and a
	## hero that far behind might win neither back, so there the steps ask
	## only for gold and building levels (docs/PHASE_F_PLAN.md, F3).
	return lantern_cap(area - 1) >= LANTERN_MAX


static func next_step(lantern: int, area: int) -> Dictionary:
	## What the next Lantern level asks for in ring `area`, or {} at the top.
	if lantern >= LANTERN_MAX or lantern - 1 >= LANTERN_STEPS.size():
		return {}
	var step: Dictionary = LANTERN_STEPS[lantern - 1]
	if not catch_up_ring(area):
		return step
	var needs: Array = step["needs"].filter(func(need: Array) -> bool: return need[0] != "wins")
	return {"gold": step["gold"], "shards": 0, "needs": needs}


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
	var step := next_step(lantern, area)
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


static func lantern_nudge(
	lantern: int, area: int, levels: Dictionary, area_wins: int, gold: int, shards: int
) -> Array:
	## Short lines on what the next Lantern step this ring allows still
	## needs, for the Eclipse confirm; empty at the ring's cap.
	var step := next_step(lantern, area)
	if step.is_empty() or lantern >= lantern_cap(area):
		return []
	var cost := int(step["gold"])
	var need_sh := int(step["shards"])
	var head := "Next Lantern (level %d): %s gold" % [lantern + 1, BalanceS.fmt(cost)]
	if need_sh > 0:
		head += ", %s" % shards_text(need_sh)
	var short: Array = []
	if gold < cost:
		short.append("%s gold" % BalanceS.fmt(cost - gold))
	if shards < need_sh:
		short.append(shards_text(need_sh - shards))
	for need: Array in step["needs"]:
		if not need_met(need, levels, area_wins):
			short.append(need_text(need))
	var lines: Array = [head]
	lines.append(
		"Ready to raise in the Town." if short.is_empty() else "To go: " + ", ".join(short)
	)
	if shards < need_sh:
		lines.append(SHARDS_HINT)
	return lines


static func shards_text(n: int) -> String:
	return "%d shard%s" % [n, "" if n == 1 else "s"]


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
