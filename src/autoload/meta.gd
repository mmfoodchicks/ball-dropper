extends Node
## Autoload "Meta": persistent currencies (gold, materials), permanent upgrade
## levels, high-tier unlocks, settings, and lifetime stats. Saved as JSON in
## user:// so it survives between sessions on device.

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")

## Volume or mute changed; the Sfx autoload listens. (A signal, not a call,
## so this script still compiles in the headless smoke suite, which has no
## autoloads.)
signal settings_changed

## 2: the Town gained decorations and Meta its lifetime deeds.
const SAVE_VERSION := 2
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
## Lifetime deeds: {waves, crits, elites, wardens}. Kept through ring clears.
var deeds := {}


func _ready() -> void:
	load_save()


# ---------------------------------------------------------------- persistence


func load_save() -> void:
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
	deeds = _clean_deeds(data.get("deeds"))
	# Older saves have no town: their upgrades are stood up as buildings.
	town = TownS.validate(data.get("town"), upgrade_levels)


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
		"town": town,
		"deeds": deeds,
	}
	var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Orbfall: could not write save file at %s" % save_path)
		return
	f.store_string(JSON.stringify(data, "  "))
	f.flush()
	var status := f.get_error()
	f.close()
	if status != OK or DirAccess.rename_absolute(save_path + ".tmp", save_path) != OK:
		push_warning("Orbfall: could not commit save")


func wipe() -> void:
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
	deeds = {}
	save()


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


func advance_area() -> void:
	## Ring cleared: the Lantern burns what it holds to pass. Gold,
	## Shards and feature unlocks reset. The Town (its buildings and their
	## levels) and unlocked characters stay: "Keep the Town, wipe
	## everything else" (the owner, docs/MENU_PLAN.md).
	area += 1
	area_wins = 0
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
	var step := TownS.next_step(lantern_level())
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
