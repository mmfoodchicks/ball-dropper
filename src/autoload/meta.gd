# gdlint: disable=max-public-methods
# Meta is the save's one owner: every read and change of saved state goes
# through it, so its public surface is wide on purpose.
extends Node
## Autoload "Meta": persistent currencies (gold, materials), permanent upgrade
## levels, high-tier unlocks, settings, and lifetime stats. Saved as JSON in
## user:// so it survives between sessions on device.

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const GearS := preload("res://src/gear.gd")
const ShardMergeS := preload("res://src/shard_merge.gd")
const DawnS := preload("res://src/dawnlight.gd")

## Volume or mute changed; the Sfx autoload listens. (A signal, not a call,
## so this script still compiles in the headless smoke suite, which has no
## autoloads.)
signal settings_changed

## 2: the Town gained decorations and Meta its lifetime deeds.
## 3: gear (every copy, each hero's loadout, the starter pieces given).
## 4: hero levels.
## 5: the threats already told about.
const SAVE_VERSION := 5
## Lifetime counts that grow the monuments (src/town_decor.gd). Never wiped
## by a ring clear.
const DEED_KEYS := ["waves", "crits", "elites", "wardens"]
## Menu settings. Music defaults low; "muted" stays a separate master mute
## (the pause menu's SOUND toggle), so old saves keep their choice.
const DEFAULT_SETTINGS := {"music": 0.35, "sfx": 0.8, "haptics": true}

var save_path := "user://orbfall_save.json"

var gold := 0
var materials := 0
var upgrade_levels := {}
## The Town (src/town.gd): Lantern level and where each building stands.
## Kept when a ring is cleared.
var town: Dictionary = TownS.empty()
var unlocks := {}
var selected_character := "ranger"
var muted := false
var settings := DEFAULT_SETTINGS.duplicate()
var best_wave := 0
var runs_played := 0
var runs_won := 0
## Campaign progress (see the campaign section of balance.gd). Never wiped
## by an area clear; only by a full save reset.
var area := 1
var area_wins := 0
## The lights lost Eclipses left in this ring (src/dawnlight.gd).
var dawnlight := 0
## Lifetime deeds: {waves, crits, elites, wardens}. Kept through ring clears.
var deeds := {}
## Gear (src/gear.gd): every copy [{uid, id, star}], each hero's loadout
## {hero: {slot: uid}}, and the heroes already given their starter pieces.
## Kept through ring clears (the owner: "gear stays").
var gear: Array = []
var loadouts := {}
var gear_next_uid := 1
var gear_seeded: Array = []
## The set each hero's drops are aimed at ({hero: set_id}); unset, drops
## lean towards the set being built.
var gear_aim := {}
## Each hero's own level ({hero: 1..30}), bought with gold. Wiped with gold
## at a ring clear, up to ring 5's.
var hero_levels := {}
## The threats the player has been told about (ThreatsS.TIPS): each gets one
## tip, the first time it is met. Kept through ring clears.
var met: Array = []
## The run log (phase F): one entry per run, kept on this device in its own
## file next to the save, newest last. Settings copies it out for the
## developer to compare a person's runs with the bot's. A save reset
## leaves it, with a "wipe" entry where the new career starts.
const RUN_LOG_MAX := 300
var run_log: Array = []
## The kept power the current run started with (career_snapshot at its start).
var run_start := {}


func _ready() -> void:
	load_save()
	seed_starter_gear()


# ---------------------------------------------------------------- persistence


func run_log_path() -> String:
	return save_path.get_basename() + "_runs.json"


func _load_run_log() -> void:
	run_log = []
	if not FileAccess.file_exists(run_log_path()):
		return
	var f := FileAccess.open(run_log_path(), FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f != null else null
	if data is Array:
		run_log = data


func log_run(entry: Dictionary) -> void:
	## Adds a run (or a "wipe" marker) to the log and writes it out.
	var e := entry.duplicate()
	e["t"] = int(Time.get_unix_time_from_system())
	e["n"] = runs_played
	e["v"] = str(ProjectSettings.get_setting("application/config/version", ""))
	run_log.append(e)
	if run_log.size() > RUN_LOG_MAX:
		run_log = run_log.slice(run_log.size() - RUN_LOG_MAX)
	var f := FileAccess.open(run_log_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(run_log))


## The log's columns, in the order Settings copies them out.
const RUN_LOG_COLUMNS := [
	"t",
	"t0",
	"n",
	"v",
	"result",
	"hero",
	"ring",
	"mega",
	"wave",
	"waves",
	"boss_left",
	"cause",
	"play_s",
	"wall_s",
	"max_hp",
	"dmg_taken",
	"overruns",
	"frantic",
	"balls",
	"gold",
	"gold_bank",
	"mats",
	"lantern",
	"forge",
	"statues",
	"gear_stars",
	"hero_lvl",
	"sieves",
	"items",
	# F4. New ones go last: a sheet of older rows still lines up.
	"thieves",
	"thieves_caught",
	"thief_lost",
	"mimic_bites",
	"corrupt_waves",
	"corrupt_clean",
	"night_caches",
	"treasure_gold",
	"treasure_shards",
	"hurt_by",
	"dawn",
	"clocks"
]


func run_log_text() -> String:
	## The log as CSV with a header, for the clipboard.
	var lines := [",".join(RUN_LOG_COLUMNS)]
	for e: Dictionary in run_log:
		var row := []
		for c: String in RUN_LOG_COLUMNS:
			row.append(str(e.get(c, "")).replace(",", ";"))
		lines.append(",".join(row))
	return "\n".join(lines)


static func worst_hurts(hurt_by: Dictionary, most := 5) -> String:
	## The log's "boss:120/mimic:31": what hurt the hero most this run.
	var names: Array = hurt_by.keys().filter(func(k: String) -> bool: return hurt_by[k] >= 0.5)
	names.sort_custom(
		func(a: String, b: String) -> bool:
			return a < b if hurt_by[a] == hurt_by[b] else hurt_by[a] > hurt_by[b]
	)
	var out: Array = []
	for k: String in names.slice(0, most):
		out.append("%s:%d" % [k, roundi(hurt_by[k])])
	return "/".join(out)


func mark_run_start() -> void:
	run_start = career_snapshot()


func career_snapshot() -> Dictionary:
	## The kept power a run starts with, for the run log.
	var stars := 0
	for g: Dictionary in equipped(selected_character):
		stars += int(g["star"])
	var statues := 0
	for lvl in town.get("monuments", {}).values():
		statues += int(lvl)
	return {
		"gold_bank": gold,
		"mats": materials,
		"lantern": lantern_level(),
		"forge": forge_level(),
		"statues": statues,
		"gear_stars": stars,
		"hero_lvl": hero_level(selected_character),
	}


func load_save() -> void:
	_load_run_log()
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	gold = int(data.get("gold", 0))
	materials = int(data.get("materials", 0))
	upgrade_levels = (
		data.get("upgrade_levels", {}) if data.get("upgrade_levels") is Dictionary else {}
	)
	unlocks = data.get("unlocks", {}) if data.get("unlocks") is Dictionary else {}
	selected_character = str(data.get("selected_character", "ranger"))
	if not character_available(selected_character):
		selected_character = "ranger"
	muted = bool(data.get("muted", false))
	settings = DEFAULT_SETTINGS.duplicate()
	var saved: Variant = data.get("settings", {})
	if saved is Dictionary:
		for key: String in DEFAULT_SETTINGS:
			if (saved as Dictionary).has(key):
				var v: Variant = saved[key]
				if typeof(DEFAULT_SETTINGS[key]) == TYPE_BOOL:
					settings[key] = bool(v)
				else:
					settings[key] = clampf(float(v), 0.0, 1.0)
	best_wave = int(data.get("best_wave", 0))
	runs_played = int(data.get("runs_played", 0))
	runs_won = int(data.get("runs_won", 0))
	area = maxi(1, int(data.get("area", 1)))
	area_wins = maxi(0, int(data.get("area_wins", 0)))
	dawnlight = clampi(GearS.num(data.get("dawnlight"), 0), 0, DawnS.MOST)
	deeds = _clean_deeds(data.get("deeds"))
	# Older saves have no town: their upgrades are stood up as buildings.
	town = TownS.validate(data.get("town"), upgrade_levels)
	var healed := GearS.heal(data.get("gear"), data.get("loadouts"))
	gear = healed[0]
	loadouts = healed[1]
	gear_next_uid = maxi(GearS.num(data.get("gear_next_uid"), 1), int(healed[2]))
	gear_aim = {}
	var aim: Variant = data.get("gear_aim", {})
	if aim is Dictionary:
		for hero: Variant in aim:
			var sid: Variant = aim[hero]
			if sid is String and GearS.set_def(sid).get("hero", "") == str(hero):
				gear_aim[str(hero)] = sid
	gear_seeded = []
	var seeded: Variant = data.get("gear_seeded", [])
	if seeded is Array:
		for hero: Variant in seeded:
			if BalanceS.CHARACTERS.has(str(hero)) and not str(hero) in gear_seeded:
				gear_seeded.append(str(hero))
	hero_levels = _clean_hero_levels(data.get("hero_levels"), BalanceS.hero_level_max(area))
	met = _clean_met(data.get("met"))


func save() -> void:
	var data := {
		"version": SAVE_VERSION,
		"gold": gold,
		"materials": materials,
		"upgrade_levels": upgrade_levels,
		"unlocks": unlocks,
		"selected_character": selected_character,
		"muted": muted,
		"settings": settings,
		"best_wave": best_wave,
		"runs_played": runs_played,
		"runs_won": runs_won,
		"area": area,
		"area_wins": area_wins,
		"dawnlight": dawnlight,
		"town": town,
		"deeds": deeds,
		"gear": gear,
		"loadouts": loadouts,
		"gear_next_uid": gear_next_uid,
		"gear_seeded": gear_seeded,
		"gear_aim": gear_aim,
		"hero_levels": hero_levels,
		"met": met,
	}
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save: could not write the file at %s" % save_path)
		return
	f.store_string(JSON.stringify(data, "  "))
	f.flush()
	var status := f.get_error()
	f.close()
	if status != OK or DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
		push_warning("Save: could not commit the file")


func wipe() -> void:
	log_run({"result": "wipe"})
	gold = 0
	materials = 0
	upgrade_levels = {}
	town = TownS.empty()
	unlocks = {}
	selected_character = "ranger"
	best_wave = 0
	runs_played = 0
	runs_won = 0
	area = 1
	area_wins = 0
	dawnlight = 0
	deeds = {}
	gear = []
	loadouts = {}
	gear_next_uid = 1
	gear_seeded = []
	gear_aim = {}
	hero_levels = {}
	met = []
	seed_starter_gear()
	save()


static func _clean_hero_levels(raw: Variant, cap: int) -> Dictionary:
	## Saved hero levels made valid: known heroes only, 1 to the cap.
	var out := {}
	if raw is Dictionary:
		for hero: Variant in raw:
			var lvl := clampi(GearS.num((raw as Dictionary)[hero]), 0, cap)
			if BalanceS.CHARACTERS.has(str(hero)) and lvl > 0:
				out[str(hero)] = lvl
	return out


static func _clean_met(raw: Variant) -> Array:
	## Ids this version doesn't know stay: a newer save may hold them.
	var out: Array = []
	if raw is Array:
		for id: Variant in raw:
			if id is String and id != "" and id not in out:
				out.append(id)
	return out


static func _clean_deeds(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for key: String in DEED_KEYS:
			var v: Variant = (raw as Dictionary).get(key)
			if (v is int or v is float) and int(v) > 0:
				out[key] = int(v)
	return out


# ---------------------------------------------------------------- queries


func upgrade_level(id: String) -> int:
	return int(upgrade_levels.get(id, 0))


func has_unlock(id: String) -> bool:
	return bool(unlocks.get(id, false))


func snapshot_levels() -> Dictionary:
	return upgrade_levels.duplicate()


func snapshot_unlocks() -> Dictionary:
	return unlocks.duplicate()


func mega_unlocked() -> bool:
	return area_wins >= BalanceS.MEGA_UNLOCK_WINS


func character_available(id: String) -> bool:
	var cfg: Dictionary = BalanceS.CHARACTERS.get(id, {})
	var req: String = cfg.get("unlock", "")
	return not cfg.is_empty() and (req == "" or has_unlock(req))


# ---------------------------------------------------------------- mutations


func add_rewards(gold_amount: int, material_amount: int) -> void:
	gold += maxi(0, gold_amount)
	materials += maxi(0, material_amount)
	save()


func record_run(wave_reached: int, won: bool) -> void:
	runs_played += 1
	if won:
		runs_won += 1
	best_wave = maxi(best_wave, wave_reached)
	save()


func record_deeds(waves_cleared: int, crits: int, elites: int, wardens: int) -> void:
	## Add a run's deeds. Only waves past the third count, so quitting early
	## cannot farm them, and crits are capped per run (docs/MENU_PLAN.md,
	## Decorations).
	var add := {
		"waves": maxi(0, waves_cleared - 3),
		"crits": clampi(crits, 0, DecorS.CRITS_PER_RUN_MAX),
		"elites": maxi(0, elites),
		"wardens": maxi(0, wardens),
	}
	for key: String in add:
		if int(add[key]) > 0:
			deeds[key] = int(deeds.get(key, 0)) + int(add[key])
	save()


func mark_met(id: String) -> void:
	## Its tip was shown: never again.
	if id not in met:
		met.append(id)
		save()


func snapshot_monuments() -> Dictionary:
	return town.get("monuments", {}).duplicate()


func glow_bonus() -> float:
	return DecorS.glow_bonus(town)


func record_boss_win(mega: bool) -> bool:
	## Returns true when this win cleared the area (a mega boss kill).
	if mega:
		advance_area()
		return true
	area_wins += 1
	save()
	return false


func add_dawnlight() -> void:
	dawnlight = mini(dawnlight + 1, DawnS.MOST)
	save()


func advance_area() -> void:
	## Ring cleared: the Lantern burns what it holds to pass. Gold,
	## Shards, hero levels and feature unlocks reset. The Town (its
	## buildings and their levels), gear and unlocked characters stay: "Keep
	## the Town, wipe everything else" (the owner, docs/MENU_PLAN.md). From
	## ring 6 on the hero levels stay too.
	if not BalanceS.keeps_hero_levels(area):
		hero_levels = {}
	area += 1
	area_wins = 0
	dawnlight = 0
	gold = 0
	materials = 0
	var kept := {}
	for id: String in unlocks:
		if id.begins_with("char_"):
			kept[id] = unlocks[id]
	unlocks = kept
	save()


func buy_upgrade(id: String) -> bool:
	## Upgrade a building. Capped by the Lantern; a building that is not
	## standing yet is placed in the nearest free spot first.
	var def := TownS.upgrade_def(id)
	if def.is_empty() or TownS.upgrade_blocker(id, town, upgrade_levels, gold) != "":
		return false
	if not TownS.is_placed(town, id):
		var spot := TownS.free_spot(town, id)
		if spot.x < 0 or not TownS.place(town, id, spot):
			return false
	var lvl := upgrade_level(id)
	gold -= BalanceS.meta_cost(def, lvl)
	upgrade_levels[id] = lvl + 1
	save()
	return true


func lantern_level() -> int:
	return int(town.get("lantern", 1))


func lantern_blocker() -> String:
	return TownS.lantern_blocker(lantern_level(), area, upgrade_levels, area_wins, gold, materials)


func raise_lantern() -> bool:
	if lantern_blocker() != "":
		return false
	var step := TownS.next_step(lantern_level(), area)
	gold -= int(step["gold"])
	materials -= int(step["shards"])
	town["lantern"] = lantern_level() + 1
	save()
	return true


func place_building(id: String, cell: Vector2i, turn := -1) -> bool:
	## Place or move a building or monument (free), facing `turn` quarter
	## turns (or as it was, when -1). It must be unlocked by the Lantern; a
	## monument must also be earned, and stands at level 1 when new.
	if not TownS.unlocked(id, lantern_level()):
		return false
	var monument := DecorS.is_monument(id)
	if monument and not TownS.is_placed(town, id):
		if not TownS.can_place_monument(town, id, deeds):
			return false
	if not TownS.place(town, id, cell):
		return false
	if monument and DecorS.monument_level(town, id) <= 0:
		town["monuments"][id] = 1
	if turn >= 0:
		TownS.set_turn(town, id, turn)
	save()
	return true


func turn_building(id: String) -> bool:
	## Face a standing building or monument the next way round (free).
	if not TownS.set_turn(town, id, DecorS.next_turn(id, TownS.turn_of(town, id))):
		return false
	save()
	return true


func raise_monument(id: String) -> bool:
	if DecorS.raise_blocker(town, id, deeds, gold) != "":
		return false
	var lvl := DecorS.monument_level(town, id)
	gold -= DecorS.raise_cost(lvl)
	town["monuments"][id] = lvl + 1
	save()
	return true


func ornament_blocker(kind: String, variant := "") -> String:
	## Why a new ornament of `kind` cannot be placed now, or "". A stored
	## copy is free; otherwise it costs the next copy's price.
	if not TownS.unlocked(kind, lantern_level()):
		return "Raise the Lantern to level %d" % int(DecorS.ornament(kind).get("lantern", 1))
	if int(town.get("stock", {}).get(DecorS.stock_key(kind, variant), 0)) > 0:
		return ""
	if DecorS.ornament_count(town) >= DecorS.ORNAMENT_MAX:
		return "The town holds %d ornaments at most" % DecorS.ORNAMENT_MAX
	if gold < DecorS.ornament_price(town, kind):
		return "Not enough gold"
	return ""


func place_ornament(kind: String, variant: String, cell: Vector2i, turn: int) -> int:
	## Stand a new ornament: a stored copy if there is one, else a bought
	## one. Returns its uid, or -1 (and changes nothing) when it cannot.
	if kind == "flag" and not DecorS.flag_known(variant):
		return -1
	if ornament_blocker(kind, variant) != "":
		return -1
	if not TownS.fits_rect(town, Rect2i(cell, TownS.size_of(kind))):
		return -1
	if not TownS.take_stock(town, kind, variant):
		gold -= DecorS.ornament_price(town, kind)
		town["bought"][kind] = int(town["bought"].get(kind, 0)) + 1
	var uid := TownS.add_decor(town, kind, variant, cell, turn)
	save()
	return uid


func move_ornament(uid: int, cell: Vector2i, turn := -1) -> bool:
	if not TownS.move_decor(town, uid, cell, turn):
		return false
	save()
	return true


func turn_ornament(uid: int) -> bool:
	var d := TownS.decor_entry(town, uid)
	if d.is_empty() or DecorS.turns_of(str(d["id"])).size() < 2:
		return false
	d["turn"] = DecorS.next_turn(str(d["id"]), int(d["turn"]))
	save()
	return true


func store_ornament(uid: int) -> bool:
	if not TownS.store_decor(town, uid):
		return false
	save()
	return true


func buy_unlock(id: String) -> bool:
	for def: Dictionary in BalanceS.META_UNLOCKS:
		if def["id"] != id:
			continue
		if has_unlock(id):
			return false
		var cost := int(def["cost"])
		if materials < cost:
			return false
		materials -= cost
		unlocks[id] = true
		seed_starter_gear()
		save()
		return true
	return false


func set_muted(value: bool) -> void:
	muted = value
	settings_changed.emit()
	save()


func set_setting(key: String, value: Variant, persist := true) -> void:
	if not DEFAULT_SETTINGS.has(key):
		return
	settings[key] = value
	settings_changed.emit()
	if persist:
		save()


func set_character(id: String) -> void:
	if character_available(id):
		selected_character = id
		save()


# ---------------------------------------------------------------- gear


func forge_level() -> int:
	return upgrade_level("power")


func gear_cap() -> int:
	## The highest star the Forge allows; a copy above it works at it.
	return GearS.star_cap(forge_level())


func gear_entry(uid: int) -> Dictionary:
	for g: Dictionary in gear:
		if int(g["uid"]) == uid:
			return g
	return {}


func gear_of(hero: String) -> Array:
	## The hero's copies: by set (signature first), then piece, then stars.
	var order := GearS.items_of(hero)
	var out: Array = []
	for g: Dictionary in gear:
		if order.has(g["id"]):
			out.append(g)
	out.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var ia := order.find(a["id"])
			var ib := order.find(b["id"])
			if ia != ib:
				return ia < ib
			return int(a["star"]) > int(b["star"])
	)
	return out


func loadout(hero: String) -> Dictionary:
	return loadouts.get(hero, {})


func equipped(hero: String) -> Array:
	## [{id, star}] on the hero's doll, stars as owned.
	var out: Array = []
	var lo := loadout(hero)
	for slot: String in GearS.SLOTS:
		var g := gear_entry(int(lo.get(slot, 0)))
		if not g.is_empty():
			out.append({"id": g["id"], "star": int(g["star"])})
	return out


func snapshot_gear(hero: String) -> Array:
	## What a run gets: the equipped items with stars capped by the Forge.
	var cap := gear_cap()
	var out: Array = []
	for e: Dictionary in equipped(hero):
		out.append({"id": e["id"], "star": mini(int(e["star"]), cap)})
	return out


func gear_slot(uid: int) -> String:
	## The slot holding this copy on its hero's doll, or "".
	var g := gear_entry(uid)
	var it := GearS.item(str(g.get("id", "")))
	if it.is_empty():
		return ""
	var lo := loadout(it["hero"])
	for slot: String in GearS.SLOTS:
		if int(lo.get(slot, 0)) == uid:
			return slot
	return ""


func add_gear(id: String, star: int, persist := true) -> int:
	if GearS.item(id).is_empty():
		return -1
	var uid := gear_next_uid
	gear_next_uid += 1
	gear.append({"uid": uid, "id": id, "star": clampi(star, 1, GearS.STAR_MAX)})
	if persist:
		save()
	return uid


func equip_gear(uid: int, slot := "") -> bool:
	## Put a copy on its hero's doll. No slot: its own kind's slot, or the
	## first free accessory slot (else the first). The same item is never
	## on twice: equipping it moves it.
	var g := gear_entry(uid)
	var it := GearS.item(str(g.get("id", "")))
	if it.is_empty():
		return false
	var hero: String = it["hero"]
	var lo: Dictionary = loadout(hero).duplicate()
	if slot == "" and gear_slot(uid) != "":
		return true
	if slot == "":
		slot = it["kind"]
		if slot == "acc":
			slot = "acc2" if lo.has("acc1") and not lo.has("acc2") else "acc1"
	if not GearS.fits(it["id"], slot):
		return false
	for other: String in GearS.SLOTS:
		if other == slot or not lo.has(other):
			continue
		var o := gear_entry(int(lo[other]))
		if o.is_empty() or int(o["uid"]) == uid or o["id"] == it["id"]:
			lo.erase(other)
	lo[slot] = uid
	loadouts[hero] = lo
	save()
	return true


func unequip_gear(uid: int) -> bool:
	var slot := gear_slot(uid)
	if slot == "":
		return false
	var hero: String = GearS.item(str(gear_entry(uid)["id"]))["hero"]
	loadouts[hero].erase(slot)
	save()
	return true


func merge_partner(uid: int) -> int:
	## Another copy of the same item at the same star (not on the doll if
	## there is a choice), or -1.
	var g := gear_entry(uid)
	var best := -1
	for o: Dictionary in gear:
		if int(o["uid"]) == uid or o["id"] != g.get("id") or o["star"] != g.get("star"):
			continue
		if best < 0 or gear_slot(best) != "":
			best = int(o["uid"])
	return best


func merge_blocker(uid: int) -> String:
	## Why this copy cannot merge now, or "".
	var g := gear_entry(uid)
	if g.is_empty():
		return "Unknown item"
	var star := int(g["star"])
	if star >= GearS.STAR_MAX:
		return "At the most stars"
	if star >= gear_cap():
		var need := GearS.forge_for_star(star + 1)
		return "Forge level %d allows %s gear" % [need, GearS.stars_text(star + 1)]
	if merge_partner(uid) < 0:
		return "Needs a second %s copy" % GearS.stars_text(star)
	if gold < GearS.merge_cost(star):
		return "Not enough gold"
	return ""


func merge_gear(uid: int) -> int:
	## Two copies at the same star become one a star higher, for gold. The
	## one on the doll is kept. Returns the kept copy's uid, or -1.
	if merge_blocker(uid) != "":
		return -1
	var partner := merge_partner(uid)
	var keep := uid
	var spent := partner
	if gear_slot(partner) != "" and gear_slot(uid) == "":
		keep = partner
		spent = uid
	var kept := gear_entry(keep)
	gold -= GearS.merge_cost(int(kept["star"]))
	kept["star"] = int(kept["star"]) + 1
	gear.erase(gear_entry(spent))
	save()
	return keep


func shard_price(uid: int) -> int:
	## The Shards that can stand in for this copy's missing second one, or 0:
	## Shards have better uses in this ring, no merge waits for a copy, or
	## the hero's own copies suffice (its lower ones merge up to one).
	var g := gear_entry(uid)
	if g.is_empty() or not ShardMergeS.open(area) or merge_partner(uid) >= 0:
		return 0
	var star := int(g["star"])
	if star >= mini(gear_cap(), GearS.STAR_MAX):
		return 0
	var price: int = ShardMergeS.worth(star)
	return price if ShardMergeS.spares(gear, g) < price else 0


func merge_with_shards(uid: int) -> bool:
	## This copy goes a star up for the merge's gold and Shards in place of
	## the second copy.
	var price := shard_price(uid)
	if price <= 0 or materials < price:
		return false
	var g := gear_entry(uid)
	var cost := GearS.merge_cost(int(g["star"]))
	if gold < cost:
		return false
	gold -= cost
	materials -= price
	g["star"] = int(g["star"]) + 1
	save()
	return true


func sell_blocker(uid: int) -> String:
	if gear_entry(uid).is_empty():
		return "Unknown item"
	if gear_slot(uid) != "":
		return "Take it off first"
	return ""


func sell_gear(uid: int) -> bool:
	if sell_blocker(uid) != "":
		return false
	var g := gear_entry(uid)
	gold += GearS.sell_price(int(g["star"]))
	gear.erase(g)
	save()
	return true


func grant_run_gear(
	hero: String, won: bool, wave_reached: int, warden := false, win_star := 1
) -> Array:
	## Run-end drops for the hero played: an item of `win_star` stars for a
	## win (RunPay.win_star), or a 1-star one for a loss (or quitting) from
	## wave 10 on. `warden`: the win was one of the
	## ring's first three (those that open the mega run), which adds a copy
	## at the ring's cap, ring + 1 stars. Later wins do not, so the top stars
	## still come from merging (Fable, 3a/3b review). Returns the new copies.
	var stars: Array = []
	if won:
		stars.append(win_star)
	elif wave_reached >= GearS.DROP_MIN_WAVE:
		stars.append(1)
	if won and warden:
		stars.append(mini(area + 1, GearS.STAR_MAX))
	return grant_gear(hero, stars)


func grant_gear(hero: String, stars: Array) -> Array:
	## One item for the hero per entry, with that many stars. Returns the
	## new copies.
	var out: Array = []
	if stars.is_empty() or GearS.items_of(hero).is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for star: int in stars:
		out.append(_drop(hero, star, rng))
	save()
	return out


func _drop(hero: String, star: int, rng: RandomNumberGenerator) -> Dictionary:
	var owned := {}
	for g: Dictionary in gear:
		owned[g["id"]] = true
	var id := GearS.pick_drop(
		hero, equipped(hero), owned, rng.randf(), rng.randi(), str(gear_aim.get(hero, ""))
	)
	return gear_entry(add_gear(id, star, false)).duplicate()


func aim_gear(hero: String, set_id: String) -> void:
	## Aim the hero's drops at one of its sets; "" (or its own set again)
	## goes back to the set being built.
	if set_id == "" or gear_aim.get(hero, "") == set_id:
		gear_aim.erase(hero)
	elif GearS.set_def(set_id).get("hero", "") == hero:
		gear_aim[hero] = set_id
	save()


func seed_starter_gear() -> void:
	## Every hero, when first available, gets its signature weapon and armor
	## at the ring's star, on its doll: a hero unlocked late is not
	## empty-handed. Once per hero, even if they are sold later.
	var changed := false
	for hero: String in BalanceS.CHARACTERS:
		if hero in gear_seeded or not character_available(hero):
			continue
		gear_seeded.append(hero)
		var sig := GearS.signature(hero)
		var lo: Dictionary = loadout(hero).duplicate()
		for i in 2:
			var uid := add_gear("%s_%d" % [sig, i + 1], mini(area, GearS.STAR_MAX), false)
			if not lo.has(GearS.SLOTS[i]):
				lo[GearS.SLOTS[i]] = uid
		loadouts[hero] = lo
		changed = true
	if changed:
		save()


# ---------------------------------------------------------------- hero levels


func hero_level(hero: String) -> int:
	return int(hero_levels.get(hero, 0))


func hero_level_blocker(hero: String) -> String:
	## Why LEVEL UP cannot be bought for `hero` now, or "".
	if not character_available(hero):
		return (
			"Unlock %s first"
			% str(BalanceS.CHARACTERS.get(hero, {}).get("name", hero)).capitalize()
		)
	var lvl := hero_level(hero)
	if lvl >= BalanceS.hero_level_max(area):
		return "At the top level"
	if gold < BalanceS.hero_level_cost(lvl):
		return "Not enough gold"
	return ""


func level_up_hero(hero: String) -> bool:
	## Buy the hero's next level with gold. It lasts until the ring is
	## cleared.
	if hero_level_blocker(hero) != "":
		return false
	var lvl := hero_level(hero)
	gold -= BalanceS.hero_level_cost(lvl)
	hero_levels[hero] = lvl + 1
	save()
	return true
