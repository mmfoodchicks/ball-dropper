extends RefCounted
## Career mode for the balance bot (docs/PHASE_F_PLAN.md, F2a). One
## process plays one run on a career's own save: before the run this
## spends the save's gold and Shards by a policy, picks the run (the mega
## run or not), and its row joins the run log. main.gd loads this only
## with --career, so the export (which leaves tools/ out) never needs it.

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const GearS := preload("res://src/gear.gd")
const ShardMergeS := preload("res://src/shard_merge.gd")

const POLICIES := ["guided", "cheapest", "herolevel"]
const ADVANCE := ["eager", "patient"]
## The Forge first: it is damage and the gear star cap.
const COMBAT := ["power", "vital", "rapid", "swift"]
const RUN_BALLS := ["headstart", "bounty"]
## Shard unlocks after the Lantern and the hero, in this order.
const SHARD_UNLOCKS := ["fourth", "mystery"]
## Guided saves for a Lantern step when it is this many runs' income away.
const SAVE_RUNS := 2.0
## Patient: try the mega run after this many runs in a row with no
## permanent purchase, even below the ring's caps.
const PATIENT_QUIET := 3
## While guided saves for a Lantern step, this share of the last run's gold
## stays free to spend, hero levels first: a player still buys a little.
const SAVE_SHARE := 1.0 / 3.0

var career := ""
var policy := "guided"
var advance := "eager"
var bot := "average"
var hero := "ranger"
## The run this process plays: the mega run or a normal one.
var mega := false
## What was bought before this run: [kind, id, gold].
var bought: Array = []
## Guided may hold gold back for a Lantern step or a level it needs. Not
## before a mega run, whose win wipes the gold, unless the last mega try in
## this ring was lost (a loss keeps the gold, so the bot saves to come back
## stronger).
var _may_save := true
## This run's spending stopped to save for a Lantern step or a level.
var saving := false
## What is left of this run's free share while saving (a third of the
## last run's gold, plus what earlier saving runs left unspent).
var _share := 0


func begin(args: Array, fresh: bool) -> bool:
	## Read the flags, set a new career up, spend, pick the run. False on
	## a bad flag.
	for arg: String in args:
		if arg.begins_with("--career="):
			career = arg.trim_prefix("--career=")
		elif arg.begins_with("--policy="):
			policy = arg.trim_prefix("--policy=")
		elif arg.begins_with("--advance="):
			advance = arg.trim_prefix("--advance=")
		elif arg.begins_with("--bot="):
			bot = arg.trim_prefix("--bot=")
		elif arg.begins_with("--hero="):
			hero = arg.trim_prefix("--hero=")
	if policy not in POLICIES or advance not in ADVANCE or not BalanceS.CHARACTERS.has(hero):
		push_error("Career: bad --policy, --advance or --hero")
		return false
	if fresh:
		# A career on a locked hero starts with it unlocked, as if the
		# player chose to unlock it first (the report says so).
		var req := str(BalanceS.CHARACTERS[hero].get("unlock", ""))
		if req != "":
			Meta.unlocks[req] = true
		Meta.seed_starter_gear()
	Meta.selected_character = hero
	# Pick the run first: gold saved before a mega run would be wiped by
	# its win. Patient checks again once spent, in case that reached the
	# caps (no Lantern step or level is left to save for then).
	_share = int(SAVE_SHARE * _last_gold()) + _carried_share()
	mega = _pick_mega()
	_may_save = not mega or _lost_last_mega()
	_spend()
	if not mega and _pick_mega():
		mega = true
		_may_save = _lost_last_mega()
		_spend()
	Meta.save()
	return true


func print_row(gear_drops: int) -> void:
	## The run's log row for tools/career.py, with the gear it dropped
	## (granted after the row is logged).
	if Meta.run_log.is_empty():
		return
	var row: Dictionary = Meta.run_log.back().duplicate()
	row["gear"] = gear_drops
	print("CAREER_ROW %s" % JSON.stringify(row))


func row_extra() -> Dictionary:
	## The career columns added to this run's log row.
	var by_kind := {}
	var meaningful := 0
	for b: Array in bought:
		by_kind[b[0]] = int(by_kind.get(b[0], 0)) + int(b[2])
		if b[0] in ["lantern", "building", "statue", "merge"]:
			meaningful += 1
	var ids: Array = []
	for b: Array in bought:
		ids.append(str(b[1]))
	return {
		"career": career.get_file().get_basename(),
		"bot": bot,
		"policy": policy,
		"advance": advance,
		"buys": meaningful,
		"buys_all": bought.size(),
		"spent": by_kind,
		"bought": ";".join(ids),
		"area_wins": Meta.area_wins,
		"saving": int(saving),
		"share_left": _share if saving else 0,
	}


# ---------------------------------------------------------------- the run


func _pick_mega() -> bool:
	if not Meta.mega_unlocked():
		return false
	if _short_of_shards():
		# Shards come only from Warden wins: a normal run earns them.
		return false
	if advance == "eager":
		return true
	return _at_caps() or _quiet_runs() >= PATIENT_QUIET


func _short_of_shards() -> bool:
	## The next Lantern step this ring allows needs more Shards than held.
	var lantern := Meta.lantern_level()
	if lantern >= mini(TownS.lantern_cap(Meta.area), TownS.LANTERN_MAX):
		return false
	var step := TownS.next_step(lantern, Meta.area)
	return not step.is_empty() and Meta.materials < int(step["shards"])


func _lost_last_mega() -> bool:
	## This ring's latest mega try was a loss.
	for i in range(Meta.run_log.size() - 1, -1, -1):
		var e: Dictionary = Meta.run_log[i]
		if int(e.get("ring", 0)) != Meta.area:
			return false
		if int(e.get("mega", 0)) == 1:
			return str(e.get("result", "")) == "loss"
	return false


func _at_caps() -> bool:
	## The Lantern at the ring's cap and every building it allows at its own.
	var lantern := Meta.lantern_level()
	if lantern < mini(TownS.lantern_cap(Meta.area), TownS.LANTERN_MAX):
		return false
	for b: Dictionary in TownS.BUILDINGS:
		var id: String = b["id"]
		if TownS.unlocked(id, lantern) and Meta.upgrade_level(id) < TownS.building_cap(id, lantern):
			return false
	return true


func _quiet_runs() -> int:
	## Runs in a row, most recent first, with no permanent purchase.
	var n := 0
	for i in range(Meta.run_log.size() - 1, -1, -1):
		var e: Dictionary = Meta.run_log[i]
		if not e.has("buys"):
			continue
		# Saving on purpose is not quiet: the patient bot waits for the step.
		if int(e["buys"]) > 0 or int(e.get("saving", 0)) == 1:
			break
		n += 1
	return n


# ---------------------------------------------------------------- spending


func _spend() -> void:
	saving = false
	# Earned statues stand first, free, whatever the policy.
	while _place_statue():
		pass
	_equip_best()
	_spend_shards()
	for _i in 400:
		var done := false
		match policy:
			"cheapest":
				done = _buy_cheapest()
			"herolevel":
				done = _buy_hero_level() or _buy_guided()
			_:
				done = _buy_guided()
		if not done:
			break
		_spend_shards()
	_equip_best()


func _note(kind: String, id: String, gold_before: int) -> void:
	bought.append([kind, id, gold_before - Meta.gold])


func _buy_guided() -> bool:
	var g := Meta.gold
	if Meta.raise_lantern():
		_note("lantern", "lantern%d" % Meta.lantern_level(), g)
		return true
	var why := Meta.lantern_blocker()
	if why.begins_with("Needs: "):
		# Buy the building levels the step asks for, or save for one.
		if _buy_need():
			return true
		var need := _need_cost()
		var near := need - Meta.gold <= SAVE_RUNS * _income()
		if _may_save and need > 0 and (near or _eclipse_saving()):
			return _buy_from_share()
	elif why.ends_with("gold") or why.ends_with("shards"):
		if _may_save and _worth_saving():
			return _buy_from_share()
	return _buy_list()


func _buy_list() -> bool:
	## Combat buildings, run-ball buildings, then hero levels (the most
	## power per gold in a ring), then statues, Glow and merges.
	for list: Array in [COMBAT, RUN_BALLS]:
		if _buy_building(list):
			return true
	return _buy_hero_level() or _buy_statue() or _buy_glow() or _buy_merge()


func _buy_from_share() -> bool:
	## Saving for a Lantern step: buy from the guided list with what is
	## left of this run's free share only; the rest of the gold is held.
	saving = true
	var budget := mini(_share, Meta.gold)
	if budget <= 0:
		return false
	var held := Meta.gold - budget
	Meta.gold = budget
	var done := _buy_list()
	_share -= budget - Meta.gold
	Meta.gold += held
	return done


func _buy_cheapest() -> bool:
	## The cheapest purchase of any kind; never saves. The Lantern comes
	## first when it can rise: the Town and the Eclipse confirm name its
	## next step, so even a careless spender sees it.
	var g := Meta.gold
	if Meta.raise_lantern():
		_note("lantern", "lantern%d" % Meta.lantern_level(), g)
		return true
	var best := ""
	var best_cost := 1 << 40
	var options := {}
	for b: Dictionary in TownS.BUILDINGS:
		var id: String = b["id"]
		if TownS.upgrade_blocker(id, Meta.town, Meta.upgrade_levels, Meta.gold) == "":
			options["b:" + id] = _building_cost(id)
	var statue := _cheapest_statue()
	if statue != "":
		options["s:" + statue] = DecorS.raise_cost(DecorS.monument_level(Meta.town, statue))
	var orn := _best_glow()
	if orn != "":
		options["o:" + orn] = DecorS.ornament_price(Meta.town, orn)
	var merge := _next_merge()
	if merge > 0:
		options["m"] = GearS.merge_cost(int(Meta.gear_entry(merge)["star"]))
	if Meta.hero_level_blocker(hero) == "":
		options["h"] = BalanceS.hero_level_cost(Meta.hero_level(hero))
	for key: String in options:
		if int(options[key]) < best_cost:
			best = key
			best_cost = int(options[key])
	if best == "":
		return _place_statue()
	if best.begins_with("b:"):
		return _buy_building([best.trim_prefix("b:")])
	if best.begins_with("s:"):
		return _buy_statue()
	if best.begins_with("o:"):
		return _buy_glow()
	if best == "m":
		return _buy_merge()
	return _buy_hero_level()


func _worth_saving() -> bool:
	## A Lantern step blocked only by gold or Shards, which about SAVE_RUNS
	## runs' income would pay for (income: the last few runs' gold). Once
	## the Eclipse is open, after a lost try or while Shards are short, it
	## saves for the whole step (the Eclipse confirm names it).
	var step := TownS.next_step(Meta.lantern_level(), Meta.area)
	if step.is_empty():
		return false
	if _eclipse_saving():
		return true
	if Meta.materials < int(step["shards"]):
		# Shards come only from Warden wins: saving gold does not help yet.
		return false
	var short := int(step["gold"]) - Meta.gold
	return short <= SAVE_RUNS * _income()


func _eclipse_saving() -> bool:
	## Save for the whole next Lantern step: the Eclipse is open and its
	## last try in this ring was lost, or the step still lacks Shards.
	return Meta.mega_unlocked() and (_lost_last_mega() or _short_of_shards())


func _carried_share() -> int:
	## What the last run left of its free share, if it was saving too (a
	## hero level dearer than one run's share is bought in the end). A ring
	## clear wipes the gold, and the carried share with it.
	if Meta.run_log.is_empty():
		return 0
	var e: Dictionary = Meta.run_log.back()
	if int(e.get("saving", 0)) != 1 or str(e.get("result", "")) == "ring clear":
		return 0
	return int(e.get("share_left", 0))


func _last_gold() -> int:
	## The gold the last run earned (0 before the first run).
	for i in range(Meta.run_log.size() - 1, -1, -1):
		if Meta.run_log[i].has("gold"):
			return int(Meta.run_log[i]["gold"])
	return 0


func _income() -> float:
	## Mean gold of the last three runs (a first run guesses 300).
	var total := 0
	var n := 0
	for i in range(Meta.run_log.size() - 1, -1, -1):
		var e: Dictionary = Meta.run_log[i]
		if not e.has("gold"):
			continue
		total += int(e["gold"])
		n += 1
		if n >= 3:
			break
	return 300.0 if n == 0 else total / float(n)


func _buy_need() -> bool:
	## A building level the next Lantern step needs.
	var step := TownS.next_step(Meta.lantern_level(), Meta.area)
	for need: Array in step.get("needs", []):
		if TownS.need_met(need, Meta.upgrade_levels, Meta.area_wins):
			continue
		match str(need[0]):
			"level":
				if _buy_building([str(need[1])]):
					return true
			"many":
				var below: Array = []
				for b: Dictionary in TownS.BUILDINGS:
					if Meta.upgrade_level(b["id"]) < int(need[2]):
						below.append(b["id"])
				if _buy_building(below):
					return true
	return false


func _need_cost() -> int:
	## The cheapest building level the next Lantern step needs that the
	## Lantern allows now (gold aside), or 0.
	var best := 0
	var step := TownS.next_step(Meta.lantern_level(), Meta.area)
	for need: Array in step.get("needs", []):
		if TownS.need_met(need, Meta.upgrade_levels, Meta.area_wins) or need[0] == "wins":
			continue
		var ids: Array = [str(need[1])] if need[0] == "level" else []
		if need[0] == "many":
			for b: Dictionary in TownS.BUILDINGS:
				if Meta.upgrade_level(b["id"]) < int(need[2]):
					ids.append(b["id"])
		for id: String in ids:
			var why := TownS.upgrade_blocker(id, Meta.town, Meta.upgrade_levels, 1 << 40)
			if why == "" and (best == 0 or _building_cost(id) < best):
				best = _building_cost(id)
	return best


func _building_cost(id: String) -> int:
	return BalanceS.meta_cost(TownS.upgrade_def(id), Meta.upgrade_level(id))


func _buy_building(ids: Array) -> bool:
	## The cheapest next level among `ids` that can be bought now.
	var best := ""
	for id: String in ids:
		if TownS.upgrade_blocker(id, Meta.town, Meta.upgrade_levels, Meta.gold) != "":
			continue
		if best == "" or _building_cost(id) < _building_cost(best):
			best = id
	if best == "":
		return false
	var g := Meta.gold
	if not Meta.buy_upgrade(best):
		return false
	_note("building", "%s%d" % [best, Meta.upgrade_level(best)], g)
	return true


func _place_statue() -> bool:
	## Stand every earned statue (free).
	for m: Dictionary in DecorS.MONUMENTS:
		var id: String = m["id"]
		if TownS.can_place_monument(Meta.town, id, Meta.deeds):
			var spot := TownS.free_spot(Meta.town, id)
			if spot.x >= 0 and Meta.place_building(id, spot):
				bought.append(["statue", id + "1", 0])
				return true
	return false


func _cheapest_statue() -> String:
	var best := ""
	for m: Dictionary in DecorS.MONUMENTS:
		var id: String = m["id"]
		if DecorS.raise_blocker(Meta.town, id, Meta.deeds, Meta.gold) != "":
			continue
		var cost := DecorS.raise_cost(DecorS.monument_level(Meta.town, id))
		if best == "" or cost < DecorS.raise_cost(DecorS.monument_level(Meta.town, best)):
			best = id
	return best


func _buy_statue() -> bool:
	if _place_statue():
		return true
	var id := _cheapest_statue()
	if id == "":
		return false
	var g := Meta.gold
	if not Meta.raise_monument(id):
		return false
	_note("statue", "%s%d" % [id, DecorS.monument_level(Meta.town, id)], g)
	return true


func _best_glow() -> String:
	## The ornament with the most Glow per gold, while Glow is under its cap
	## and the next copy of that kind still counts.
	if DecorS.glow_points(Meta.town) >= DecorS.glow_cap(Meta.town):
		return ""
	var placed := {}
	for d: Dictionary in Meta.town.get("decor", []):
		placed[d["id"]] = int(placed.get(d["id"], 0)) + 1
	var best := ""
	var best_rate := 0.0
	for o: Dictionary in DecorS.ORNAMENTS:
		var kind: String = o["id"]
		if int(placed.get(kind, 0)) >= DecorS.GLOW_COPIES:
			continue
		if Meta.ornament_blocker(kind, _variant(kind)) != "":
			continue
		var rate := float(o["glow"]) / maxf(1.0, DecorS.ornament_price(Meta.town, kind))
		if rate > best_rate:
			best = kind
			best_rate = rate
	return best


func _variant(kind: String) -> String:
	return DecorS.TOWN_FLAG if kind == "flag" else ""


func _buy_glow() -> bool:
	var kind := _best_glow()
	if kind == "":
		return false
	var size := TownS.size_of(kind)
	var spot := TownS.free_spot(Meta.town, kind)
	if spot.x < 0 or size == Vector2i.ZERO:
		return false
	var g := Meta.gold
	if Meta.place_ornament(kind, _variant(kind), spot, 0) < 0:
		return false
	_note("glow", kind, g)
	return true


func _merge_candidate() -> int:
	## A copy that can merge now, the worn ones first.
	var best := -1
	for g: Dictionary in Meta.gear_of(hero):
		var uid := int(g["uid"])
		if Meta.merge_blocker(uid) != "":
			continue
		if best < 0 or (Meta.gear_slot(uid) != "" and Meta.gear_slot(best) == ""):
			best = uid
	return best


func _shard_candidate() -> int:
	## The copy to raise with Shards, once every unlock is bought (where a
	## merge takes them, the Lantern asks for none): it goes for the worn
	## piece the fewest Shards short of its next star, by way of its lowest
	## spare copy, so what it has counts first. Only with the Shards for all
	## of it and the gold for this step.
	if not _unlocks_left().is_empty():
		return -1
	var goal := {}
	var least := Meta.materials + 1
	for g: Dictionary in Meta.gear_of(hero):
		var price := Meta.shard_price(int(g["uid"]))
		if price <= 0 or Meta.gear_slot(int(g["uid"])) == "":
			continue
		var short: int = price - ShardMergeS.spares(Meta.gear, g)
		if short < least:
			least = short
			goal = g
	var next := goal
	for g: Dictionary in Meta.gear_of(hero):
		if g["id"] == goal.get("id") and int(g["star"]) < int(next["star"]):
			next = g
	if next.is_empty() or Meta.gold < GearS.merge_cost(int(next["star"])):
		return -1
	return int(next["uid"])


func _next_merge() -> int:
	## Two copies if any can merge now, else one copy and Shards.
	var uid := _merge_candidate()
	return uid if uid > 0 else _shard_candidate()


func _buy_merge() -> bool:
	var uid := _next_merge()
	if uid < 0:
		return false
	var g := Meta.gold
	var kept := Meta.merge_gear(uid)
	if kept < 0 and Meta.merge_with_shards(uid):
		kept = uid
	if kept < 0:
		return false
	var e := Meta.gear_entry(kept)
	_note("merge", "%s*%d" % [e["id"], int(e["star"])], g)
	_equip_best()
	return true


func _buy_hero_level() -> bool:
	var g := Meta.gold
	if not Meta.level_up_hero(hero):
		return false
	_note("hero", "lvl%d" % Meta.hero_level(hero), g)
	return true


func _unlocks_left() -> Array:
	## The Shard unlocks still to buy, in order: the career hero's, then
	## Wider Choice and Mystery Magnet.
	var req := str(BalanceS.CHARACTERS[hero].get("unlock", ""))
	var out: Array = [] if req == "" else [req]
	out.append_array(SHARD_UNLOCKS)
	return out.filter(func(id: String) -> bool: return not Meta.has_unlock(id))


func _spend_shards() -> void:
	## Shards: the ring's Lantern steps first, then the unlocks. What is left
	## in ring 6 stands in for gear copies, when merges have their turn.
	var reserve := 0
	var lantern := Meta.lantern_level()
	var cap := mini(TownS.lantern_cap(Meta.area), TownS.LANTERN_MAX)
	for lvl in range(lantern, cap):
		reserve += int(TownS.next_step(lvl, Meta.area).get("shards", 0))
	for id: String in _unlocks_left():
		var cost := 0
		for def: Dictionary in BalanceS.META_UNLOCKS:
			if def["id"] == id:
				cost = int(def["cost"])
		# In order: wait for this one before buying the next.
		if Meta.materials - cost < reserve or not Meta.buy_unlock(id):
			return
		bought.append(["unlock", id, 0])


func _equip_best() -> void:
	## Wear the set with the most stars: each slot gets its best copy.
	var stars := {}
	for g: Dictionary in Meta.gear_of(hero):
		var s: String = GearS.item(g["id"])["set"]
		stars[s] = int(stars.get(s, 0)) + int(g["star"])
	var top := GearS.signature(hero)
	for s: String in stars:
		if int(stars[s]) > int(stars.get(top, 0)):
			top = s
	for i in GearS.SLOTS.size():
		var id := "%s_%d" % [top, i + 1]
		var best := -1
		var best_star := 0
		for g: Dictionary in Meta.gear_of(hero):
			if g["id"] == id and int(g["star"]) > best_star:
				best = int(g["uid"])
				best_star = int(g["star"])
		if best > 0 and Meta.gear_slot(best) != GearS.SLOTS[i]:
			Meta.equip_gear(best, GearS.SLOTS[i])
