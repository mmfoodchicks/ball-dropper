extends RefCounted
## Decoration checks for tests/smoke.gd (split out to keep files short):
## ornaments on the grid, prices and Glow, healing saves, statues and their
## deeds, statue effects in a run, and Meta's decor actions and save.

const RunStateS := preload("res://src/run_state.gd")
const MetaS := preload("res://src/autoload/meta.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_test_decor()
	_test_decor_meta()


func _check(cond: bool, msg: String) -> void:
	_report.call(cond, msg)


func _test_decor() -> void:
	# Ornaments take cells like buildings: they block and are blocked.
	var town := TownS.empty()
	_check(TownS.place(town, "vital", Vector2i(2, 2)), "a building to work around")
	_check(TownS.add_decor(town, "shrub", "", Vector2i(3, 3), 0) < 0, "no ornament on a building")
	_check(
		TownS.add_decor(town, "shrub", "", Vector2i(11, 15), 0) < 0, "no ornament on the Lantern"
	)
	_check(TownS.add_decor(town, "nope", "", Vector2i(0, 0), 0) < 0, "unknown ornaments refused")
	var a := TownS.add_decor(town, "shrub", "", Vector2i(4, 2), 0)
	_check(a > 0, "a shrub beside the Hearth")
	_check(not TownS.fits(town, "power", Vector2i(4, 1)), "a building cannot cover a shrub")
	_check(not TownS.place(town, "vital", Vector2i(3, 1)), "nor can a moved one")
	var b := TownS.add_decor(town, "flag", "jp", Vector2i(5, 2), 2)
	_check(b > a, "uids grow")
	_check(int(TownS.decor_entry(town, b)["turn"]) == 0, "a flag never faces away (2 -> 0)")
	_check(TownS.add_decor(town, "shrub", "", Vector2i(5, 2), 0) < 0, "ornaments cannot overlap")
	_check(
		TownS.add_decor(town, "fountain", "", Vector2i(22, 31), 0) < 0, "a 2x2 must fit the grid"
	)
	var f := TownS.add_decor(town, "fountain", "", Vector2i(0, 8), 0)
	_check(f > 0 and not TownS.fits_rect(town, Rect2i(1, 9, 1, 1)), "the fountain takes 2x2")
	_check(str(TownS.decor_entry(town, a)["v"]) == "", "only flags keep a variant")
	# Moving, turning, storing.
	_check(TownS.move_decor(town, a, Vector2i(4, 3)), "a shrub moves")
	_check(not TownS.move_decor(town, a, Vector2i(5, 2)), "not onto the flag")
	_check(TownS.move_decor(town, b, Vector2i(6, 2), 3), "a flag moves and turns")
	_check(int(TownS.decor_entry(town, b)["turn"]) == 3, "to its other front-facing way")
	_check(DecorS.next_turn("flag", 0) == 3 and DecorS.next_turn("flag", 3) == 0, "flags: 0 <-> 3")
	_check(DecorS.next_turn("bench", 3) == 0 and DecorS.next_turn("shrub", 0) == 0, "turn cycles")
	_check(DecorS.next_turn("mage", 1) == 2, "statues turn all four ways")
	_check(TownS.store_decor(town, b) and TownS.decor_entry(town, b).is_empty(), "store the flag")
	_check(int(town["stock"].get("flag:jp", 0)) == 1, "it waits in the stock by country")
	_check(DecorS.ornament_count(town) == 3, "stored ornaments still count")
	_check(not TownS.take_stock(town, "flag", "fr"), "no French flag stored")
	_check(TownS.take_stock(town, "flag", "jp") and town["stock"].is_empty(), "take it back out")
	# Banners for players who would rather not fly a country.
	var banners := 0
	for code: String in DecorS.ArtS.FLAG_NAMES:
		if not DecorS.flag_is_country(code):
			banners += 1
	_check(banners >= 17, "the Town's banner, eight animals and eight silly ones")
	_check(DecorS.flag_is_country("jp") and DecorS.flag_is_country("ps"), "countries by ISO code")
	_check(not DecorS.flag_is_country("town") and not DecorS.flag_is_country("fox"), "banners")
	var w := TownS.add_decor(town, "flag", "wolf", Vector2i(8, 2), 3)
	_check(w > 0 and str(TownS.decor_entry(town, w)["v"]) == "wolf", "a wolf banner stands")
	_check(TownS.store_decor(town, w) and int(town["stock"].get("flag:wolf", 0)) == 1, "and stores")
	_check(TownS.take_stock(town, "flag", "wolf") and town["stock"].is_empty(), "and comes back")
	# A free spot near a point skips ornaments.
	var spot := TownS.free_spot(town, "shrub", Vector2(4.5, 3.5), false)
	_check(spot.x >= 0 and TownS.fits(town, "shrub", spot), "free spot for another shrub")
	# Prices rise 15% a copy; Glow counts three copies of a kind, capped.
	var g := TownS.empty()
	_check(DecorS.ornament_price(g, "shrub") == 80, "the first shrub is 80")
	g["bought"]["shrub"] = 2
	_check(DecorS.ornament_price(g, "shrub") == roundi(80 * 1.15 * 1.15), "the third is 106")
	for i in 5:
		TownS.add_decor(g, "lamp", "", Vector2i(i * 2, 0), 0)
	_check(DecorS.glow_points(g) == 6, "only three lamps glow (%d)" % DecorS.glow_points(g))
	_check(DecorS.glow_cap(g) == 2, "Lantern 1 caps Glow at 2")
	_check(is_equal_approx(DecorS.glow_bonus(g), 0.01), "so +1% gold")
	g["lantern"] = 10
	_check(is_equal_approx(DecorS.glow_bonus(g), 0.03), "+3% at Lantern 10 with 6 points")
	g["stock"]["lamp"] = 4
	_check(DecorS.glow_points(g) == 6, "stored ornaments give no Glow")

	# Saves heal without deleting a paid ornament.
	var raw := {
		"lantern": 3,
		"placed": [{"id": "vital", "x": 2, "y": 2}, {"id": "mage", "x": 6, "y": 6, "turn": 1}],
		"monuments": {"mage": 9, "bulwark": "x", "nope": 2},
		"decor":
		[
			{"uid": 4, "id": "shrub", "x": 3, "y": 3},
			{"uid": 4, "id": "lamp", "x": 9, "y": 2},
			{"uid": 7, "id": "flag", "v": "zz", "x": 0, "y": 0, "turn": 3},
			{"uid": 8, "id": "bench", "x": 40, "y": 0, "turn": 2},
			{"uid": 9, "id": "junk", "x": 1, "y": 1},
			"text",
		],
		"stock": {"flag:atlantis": 2, "brazier": 1, "junk": 3, "lamp": -4},
		"bought": {"shrub": 1, "brazier": 6},
		"next_uid": 2,
	}
	var v := TownS.validate(raw, {"vital": 1})
	_check(DecorS.monument_level(v, "mage") == DecorS.MONUMENT_MAX, "statue level clamped")
	_check(not v["monuments"].has("bulwark") and not v["monuments"].has("nope"), "bad levels go")
	_check(TownS.cell_of(v, "mage") == Vector2i(6, 6) and TownS.turn_of(v, "mage") == 1, "statue")
	_check(int(v["lantern"]) == 5, "the Lantern rises to cover a level 5 statue")
	_check(int(v["stock"].get("shrub", 0)) == 1, "a shrub under a building goes to the stock")
	_check(int(v["stock"].get("bench", 0)) == 1, "an off-grid bench goes to the stock")
	_check(int(v["stock"].get("flag:town", 0)) == 2, "unknown stored flags become Town banners")
	_check(int(v["stock"].get("brazier", 0)) == 1 and not v["stock"].has("junk"), "stock cleaned")
	_check(not v["stock"].has("lamp"), "negative stock is dropped")
	var uids := {}
	var town_flag := false
	for d: Dictionary in v["decor"]:
		uids[int(d["uid"])] = true
		if d["id"] == "flag":
			town_flag = d["v"] == "town" and int(d["turn"]) == 3
	_check(v["decor"].size() == 2 and uids.size() == 2, "two ornaments stand, uids unique")
	_check(town_flag, "an unknown placed flag becomes the Town banner, facing kept")
	_check(int(v["next_uid"]) == uids.keys().max() + 1, "next uid follows the highest")
	_check(TownS.validate(v, {"vital": 1}) == v, "healing a healed town changes nothing")
	_check(int(v["bought"]["shrub"]) == 1 and int(v["bought"]["brazier"]) == 6, "bought kept")
	_check(int(v["bought"].get("flag", 0)) == 3, "bought covers owned copies")
	var clash := true
	for d: Dictionary in v["decor"]:
		var r := Rect2i(Vector2i(int(d["x"]), int(d["y"])), TownS.size_of(d["id"]))
		clash = clash and TownS.fits_rect(v, r, DecorS.decor_key(int(d["uid"])))
	_check(clash, "healed ornaments stand clear")
	# The cap: stored extras go first.
	var heap := {"decor": [], "stock": {"shrub": DecorS.ORNAMENT_MAX + 5}}
	_check(DecorS.ornament_count(TownS.validate(heap, {})) == DecorS.ORNAMENT_MAX, "ornament cap")

	# Statues: earned by deeds, placed when the Lantern allows, raised.
	_check(DecorS.deed_level("bulwark", {}) == 0, "no deeds, no statue")
	_check(DecorS.deed_level("bulwark", {"waves": 36}) == 2, "two marks passed")
	_check(DecorS.deed_level("sun", {"wardens": 99}) == DecorS.MONUMENT_MAX, "deeds cap at 5")
	_check(DecorS.next_mark("bulwark", 2) == 90 and DecorS.next_mark("bulwark", 5) == 0, "marks")
	for m: Dictionary in DecorS.MONUMENTS:
		var marks: Array = m["marks"]
		_check(marks.size() == DecorS.MONUMENT_MAX, "%s has five marks" % m["id"])
		for i in range(1, marks.size()):
			_check(int(marks[i]) > int(marks[i - 1]), "%s marks rise" % m["id"])
		_check(DecorS.effect_text(m["id"], 1) != "", "%s says what it does" % m["id"])
		_check(DecorS.DEED_NAMES.has(m["deed"]), "%s deed has a name" % m["id"])
	var st := TownS.empty()
	var deeds := {"waves": 20}
	_check(not TownS.can_place_monument(st, "bulwark", deeds), "Bulwark waits for Lantern 2")
	st["lantern"] = 2
	_check(TownS.can_place_monument(st, "bulwark", deeds), "then it can stand")
	_check(not TownS.can_place_monument(st, "mage", {"crits": 99999}), "Mage needs Lantern 3")
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 9999) == "Not built yet", "raise: unbuilt")
	st["monuments"]["bulwark"] = 1
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 9999).begins_with("Next level at 35"), "deed")
	deeds["waves"] = 999
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 100) == "Not enough gold", "raise: gold")
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 399) == "Not enough gold", "raise: 400")
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 400) == "", "raise: 400 gold")
	st["monuments"]["bulwark"] = 2
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 9999).begins_with("Raise the Lantern"), "cap")
	st["monuments"]["bulwark"] = 5
	_check(DecorS.raise_blocker(st, "bulwark", deeds, 9999) == "Fully raised", "raise: top")
	_check(DecorS.raise_cost(1) == 400 and DecorS.raise_cost(4) == 6000, "raise costs")
	_check(DecorS.raise_cost(5) == 0, "nothing past the top")

	# Slower marks never take back a level a save already holds.
	var kept := TownS.validate({"lantern": 5, "monuments": {"bulwark": 4}}, {})
	_check(DecorS.monument_level(kept, "bulwark") == 4, "a raised statue keeps its level")
	_check(
		DecorS.raise_blocker(kept, "bulwark", {}, 99999).begins_with("Next level at 440"),
		"and waits for its deed to catch up"
	)
	# Every statue's marks open levels at about 1, 3, 8, 18 and 40 runs.
	var per_run := {"waves": 11.0, "crits": 350.0, "elites": 38.0, "wardens": 0.7}
	for m: Dictionary in DecorS.MONUMENTS:
		var runs := float(m["marks"][4]) / float(per_run[m["deed"]])
		_check(runs > 35.0 and runs < 45.0, "%s level 5 after about 40 runs (%d)" % [m["id"], runs])

	# Statue effects reach the run.
	var plain = RunStateS.build("ranger", {}, {})
	var full = RunStateS.build(
		"ranger", {}, {}, {"bulwark": 5, "mage": 5, "huntress": 5, "sun": 5, "nope": 3}
	)
	_check(is_equal_approx(full.dmg_taken_mult, plain.dmg_taken_mult * 0.85), "Bulwark -15%")
	_check(is_equal_approx(full.crit_chance, plain.crit_chance + 0.05), "Mage +5% crit")
	_check(is_equal_approx(full.crit_mult, plain.crit_mult + 0.5), "Mage +50% crit damage")
	_check(is_equal_approx(full.elite_dmg_mult, 1.4), "Huntress +40% on elites")
	_check(is_equal_approx(full.regen, plain.regen + 1.0), "Sun +1 HP a second")
	var over = RunStateS.build("ranger", {}, {}, {"bulwark": 50})
	_check(is_equal_approx(over.dmg_taken_mult, plain.dmg_taken_mult * 0.85), "levels clamp")
	_check(DecorS.statues_text({}) == "", "no statues, no line")
	_check(DecorS.statues_text({"sun": 2}) == "+0.4 HP per second", "the statue line")
	for m: Dictionary in DecorS.MONUMENTS:
		_check(DecorS.short_text(m["id"], 5) != "", "%s has a short effect" % m["id"])
	_check(DecorS.short_text("bulwark", 5) == "−15% damage taken", "short effect")


func _test_decor_meta() -> void:
	var path := "user://smoke_decor_save.json"
	var m = MetaS.new()
	m.save_path = path
	m.gold = 1000
	# Deeds: waves before the fourth never count.
	m.record_deeds(3, 10, 2, 0)
	_check(int(m.deeds.get("waves", 0)) == 0 and int(m.deeds["crits"]) == 10, "deeds: waves -3")
	m.record_deeds(15, -5, 40, 1)
	m.record_deeds(0, 5000, 0, 0)
	_check(int(m.deeds["crits"]) == 10 + DecorS.CRITS_PER_RUN_MAX, "crits capped per run")
	m.deeds["crits"] = 10
	_check(int(m.deeds["waves"]) == 12 and int(m.deeds["crits"]) == 10, "deeds add up")
	_check(int(m.deeds["elites"]) == 42 and int(m.deeds["wardens"]) == 1, "elites and wardens")
	# Ornaments: buy, the price rises, store, place again for free.
	_check(m.ornament_blocker("bench") != "", "a bench needs Lantern 2")
	_check(m.place_ornament("flag", "nowhere", Vector2i(0, 0), 0) < 0, "unknown flags refused")
	var u1: int = m.place_ornament("shrub", "", Vector2i(0, 0), 0)
	_check(u1 > 0 and m.gold == 920, "a shrub for 80 (%d)" % m.gold)
	var u2: int = m.place_ornament("shrub", "", Vector2i(1, 0), 0)
	_check(u2 > 0 and m.gold == 828, "the second for 92 (%d)" % m.gold)
	_check(m.place_ornament("shrub", "", Vector2i(1, 0), 0) < 0 and m.gold == 828, "no overlap")
	_check(m.store_ornament(u1) and m.ornament_blocker("shrub") == "", "stored")
	var u3: int = m.place_ornament("shrub", "", Vector2i(5, 0), 0)
	_check(u3 > 0 and m.gold == 828, "a stored shrub is free to place")
	var flag: int = m.place_ornament("flag", "br", Vector2i(7, 0), 3)
	_check(flag > 0 and m.gold == 708, "a flag of Brazil")
	_check(m.turn_ornament(flag) and int(TownS.decor_entry(m.town, flag)["turn"]) == 0, "turns")
	_check(not m.turn_ornament(u2), "a shrub has no turn")
	_check(m.move_ornament(u2, Vector2i(3, 0)), "move a shrub")
	m.gold = 10
	_check(m.ornament_blocker("lamp") == "Not enough gold", "too poor for a lamp")
	_check(m.place_ornament("lamp", "", Vector2i(9, 0), 0) < 0 and m.gold == 10, "nothing taken")
	# Statues: earned, placed at level 1, raised with gold.
	m.town["lantern"] = 2
	_check(m.place_building("bulwark", Vector2i(2, 4)), "the Bulwark Statue stands")
	_check(DecorS.monument_level(m.town, "bulwark") == 1, "at level 1")
	_check(not m.place_building("mage", Vector2i(6, 4)), "the Mage is not earned or open")
	_check(m.turn_building("bulwark") and TownS.turn_of(m.town, "bulwark") == 1, "a statue turns")
	m.deeds["waves"] = 40
	m.gold = 1000
	_check(m.raise_monument("bulwark") and m.gold == 600, "raised to 2 for 400")
	_check(not m.raise_monument("bulwark"), "level 3 waits for more waves")
	_check(is_equal_approx(m.glow_bonus(), 0.015), "3 Glow: +1.5%% gold (%s)" % m.glow_bonus())
	_check(m.snapshot_monuments() == {"bulwark": 2}, "the run gets the statue levels")
	# The save keeps it all, and a ring clear keeps deeds and decor.
	m.advance_area()
	var m2 = MetaS.new()
	m2.save_path = path
	m2.load_save()
	_check(int(m2.deeds["waves"]) == 40 and int(m2.deeds["wardens"]) == 1, "deeds saved")
	_check(DecorS.monument_level(m2.town, "bulwark") == 2, "statue level saved")
	_check(
		m2.town["decor"].size() == 3 and int(m2.town["stock"].get("shrub", 0)) == 0, "decor saved"
	)
	_check(int(m2.town["bought"]["shrub"]) == 2 and int(m2.town["bought"]["flag"]) == 1, "bought")
	_check(TownS.decor_entry(m2.town, flag)["v"] == "br", "the flag's country saved")
	m2.wipe()
	_check(
		m2.deeds.is_empty() and m2.town["decor"].is_empty(), "a full wipe clears decor and deeds"
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.free()
	m2.free()
