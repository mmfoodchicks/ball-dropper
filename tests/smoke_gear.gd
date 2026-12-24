extends RefCounted
## Equipment checks for tests/smoke.gd (split out to keep files short): the
## set table, stars and the Forge cap, set bonuses and twists in a run,
## granted upgrades, drops, healing saves, Meta's gear actions and save, and
## hero levels.

const BalanceS := preload("res://src/balance.gd")
const RunStateS := preload("res://src/run_state.gd")
const MetaS := preload("res://src/autoload/meta.gd")
const GearS := preload("res://src/gear.gd")
const GearArtS := preload("res://src/ui/menu/gear_art.gd")
const ShardMergeS := preload("res://src/shard_merge.gd")
const UpgradesS := preload("res://src/upgrades.gd")
const StoryS := preload("res://src/story.gd")
const TownS := preload("res://src/town.gd")

var _report: Callable


func run(report: Callable) -> void:
	## `report` is smoke.gd's _check(cond, msg).
	_report = report
	_test_table()
	_test_stars()
	_test_effects()
	_test_twists()
	_test_drops()
	_test_heal()
	_test_meta_gear()
	_test_hero_levels()
	_test_shard_merge()


func _check(cond: bool, msg: String) -> void:
	_report.call(cond, msg)


func _full(set_id: String, star := 1) -> Array:
	var out: Array = []
	for i in 4:
		out.append({"id": "%s_%d" % [set_id, i + 1], "star": star})
	return out


func _test_table() -> void:
	# The owner was told 28 sets and 112 items: four sets a hero, four
	# pieces a set, and only that hero wears them.
	_check(GearS.SETS.size() == 28, "28 sets (%d)" % GearS.SETS.size())
	var ids := {}
	for hero: String in BalanceS.CHARACTERS:
		var own := GearS.sets_of(hero)
		_check(own.size() == 4, "%s has four sets" % hero)
		_check(GearS.items_of(hero).size() == 16, "%s has 16 items" % hero)
		_check(GearS.HERO_SHAPES.has(hero), "%s has a weapon and armor shape" % hero)
		# Volt's signature bends his pierce with its 4-piece upgrade instead.
		_check(
			str(own[0]["twist"]) != "" or own[0]["four"] == "drill_tip",
			"%s's signature set bends its trait" % hero
		)
	var items := 0
	for s: Dictionary in GearS.SETS:
		var sid := str(s["id"])
		_check(not ids.has(sid), "set ids unique: %s" % sid)
		ids[sid] = true
		_check(Color.html_is_valid(str(s["color"])), "%s colour" % sid)
		_check(not UpgradesS.find(s["two"]).is_empty(), "%s 2-piece upgrade exists" % sid)
		_check(
			s["four"] == "" or not UpgradesS.find(s["four"]).is_empty(),
			"%s 4-piece upgrade exists" % sid
		)
		_check(s["twist"] == "" or GearS.TWISTS.has(s["twist"]), "%s twist known" % sid)
		_check(GearS.STATS.has(s["three"][0]), "%s 3-piece stat known" % sid)
		_check(GearS.STATS.has(s["star"][0]), "%s set-star stat known" % sid)
		_check(s["two"] != s["four"], "%s: two different upgrades" % sid)
		for i in 4:
			var it := GearS.item("%s_%d" % [sid, i + 1])
			items += 1
			_check(GearS.STATS.has(it["stat"]), "%s stat known" % it["id"])
			_check(
				GearArtS.SHAPES.has(it["shape"]), "%s has an icon (%s)" % [it["id"], it["shape"]]
			)
			_check(GearS.item_text(it["id"], 1) != "", "%s has effect text" % it["id"])
		_check(GearS.bonus_lines(sid).size() == 4, "%s lists four bonus lines" % sid)
	_check(items == 112, "112 items (%d)" % items)
	for shape: String in GearArtS.SHAPES:
		var rows: Array = GearArtS.SHAPES[shape]
		var ok := rows.size() == GearArtS.SIZE
		for row: String in rows:
			ok = ok and row.length() == GearArtS.SIZE
		_check(ok, "icon %s is %dx%d" % [shape, GearArtS.SIZE, GearArtS.SIZE])
	var tex := GearArtS.item_icon("wayfinder_1")
	_check(tex != null and tex.get_width() == GearArtS.SIZE, "an icon draws")
	_check(GearArtS.item_icon("wayfinder_1") == tex, "icons are cached")
	_check(GearS.fits("wayfinder_1", "weapon") and not GearS.fits("wayfinder_1", "acc1"), "fits")
	_check(GearS.fits("wayfinder_3", "acc2") and GearS.fits("wayfinder_4", "acc1"), "acc fits")
	_check(GearS.item("nope_1").is_empty(), "unknown items are empty")


func _test_stars() -> void:
	var caps := {0: 1, 1: 1, 2: 2, 3: 2, 4: 3, 6: 4, 8: 5, 30: 5}
	for forge: int in caps:
		_check(GearS.star_cap(forge) == caps[forge], "Forge %d caps at %d" % [forge, caps[forge]])
	for star in range(2, 6):
		_check(GearS.star_cap(GearS.forge_for_star(star)) == star, "forge_for_star(%d)" % star)
	_check(GearS.merge_cost(1) < GearS.merge_cost(4), "merging costs more higher up")
	_check(GearS.sell_price(5) > GearS.sell_price(1), "a 5-star copy sells for more")
	_check(is_equal_approx(GearS.item_value("longwatch_1", 5), 0.075), "5-star = 5x the 1-star")
	# Set star: the weakest piece of a full set.
	var mixed := _full("longwatch", 3)
	mixed[2]["star"] = 2
	var counts := GearS.set_counts(mixed)
	_check(int(counts["longwatch"]["count"]) == 4, "four pieces counted")
	_check(int(counts["longwatch"]["star"]) == 2, "set star is the weakest piece")
	mixed.pop_back()
	_check(int(GearS.set_counts(mixed)["longwatch"]["star"]) == 0, "no set star below 4 pieces")
	_check(GearS.set_being_built("ranger", []) == "wayfinder", "empty doll builds the signature")
	_check(GearS.set_being_built("ranger", mixed) == "longwatch", "the set with most pieces")
	var tie := [{"id": "longwatch_1", "star": 1}, {"id": "wayfinder_1", "star": 1}]
	_check(GearS.set_being_built("ranger", tie) == "wayfinder", "a tie goes to the signature")


func _test_effects() -> void:
	var bare = RunStateS.build("ranger", {}, {})
	var dressed = RunStateS.build("ranger", {}, {}, {}, _full("longwatch", 2))
	# Longwatch: Bow crit 1.5%, Coat crit dmg 8%, two accessories; 3-piece
	# +5% crit damage; 4-piece Deadly Precision; set star 2.
	_check(dressed.crit_chance > bare.crit_chance + 0.04, "items and set stars add crit")
	_check("keen_edge" in dressed.granted_upgrades, "2 pieces grant Keen Edge")
	_check("heavy_slug" in dressed.granted_upgrades, "4 pieces grant Heavy Slug")
	_check(dressed.picked_upgrades.is_empty(), "granted upgrades are not picks")
	_check(dressed.upgrade_price() == bare.upgrade_price(), "granted upgrades leave prices alone")
	var half = RunStateS.build("ranger", {}, {}, {}, _full("longwatch").slice(0, 2))
	_check(half.granted_upgrades == ["keen_edge"], "2 pieces: only the 2-piece upgrade")
	var other = RunStateS.build("ranger", {}, {}, {}, _full("cinder", 5))
	_check(other.granted_upgrades.is_empty(), "another hero's gear does nothing")
	_check(is_equal_approx(other.crit_mult, bare.crit_mult), "not even its stats")
	# Granted upgrades use up stack caps (Fable: eligible reads granted).
	var spray = RunStateS.build("blitz", {}, {}, {}, _full("spray"))
	_check(UpgradesS.stacks_of(spray, "twin_barrel") == 1, "Spray's Twin Barrel counts as a stack")
	_check(spray.projectiles == 1 + 1 + 2, "Twin Barrel and Fan Choke both apply")
	var keep := RunStateS.build("ranger", {}, {})
	for i in 3:
		UpgradesS.grant(keep, "twin_barrel")
	_check(not UpgradesS.eligible(keep, UpgradesS.find("twin_barrel")), "eligible reads granted")
	# Damage taken has a floor however reductions stack.
	_check(is_equal_approx(BalanceS.DMG_TAKEN_FLOOR, 0.35), "damage floor is 35%")
	var wall = RunStateS.build("bastion", {}, {}, {"bulwark": 5}, _full("rampart", 5))
	UpgradesS.apply(wall, "iron_plating")
	UpgradesS.apply(wall, "iron_plating")
	_check(wall.dmg_taken_mult > 0.0, "reductions stay positive")
	_check(
		maxf(wall.dmg_taken_mult, BalanceS.DMG_TAKEN_FLOOR) >= 0.35, "the floor holds in the hero"
	)


func _test_twists() -> void:
	var ranger = RunStateS.build("ranger", {}, {}, {}, _full("wayfinder"))
	_check(ranger.sure_crit_every == 5, "Wayfinder: every fifth volley crits")
	var ember = RunStateS.build("ember", {}, {}, {}, _full("wildfire"))
	_check(ember.burst_interval == 3, "Wildfire: bursts every third volley")
	var plain_ember = RunStateS.build("ember", {}, {})
	_check(plain_ember.burst_interval == 4, "Ember bursts every fourth without it")
	_check(ember.burst_mult > plain_ember.burst_mult, "Wildfire raises burst damage")
	var fern = RunStateS.build("fern", {}, {}, {}, _full("bloom"))
	var plain_fern = RunStateS.build("fern", {}, {})
	_check(fern.elite_heal >= plain_fern.elite_heal * 2.0, "Bloom doubles heal per elite")
	var blitz = RunStateS.build("blitz", {}, {}, {}, _full("overcharge"))
	_check(blitz.overcharge, "Overcharge: +1 projectile above half health")
	var bastion = RunStateS.build("bastion", {}, {}, {}, _full("rampart"))
	var plain_bastion = RunStateS.build("bastion", {}, {})
	_check(
		bastion.dmg_taken_mult < plain_bastion.dmg_taken_mult * 0.89,
		"Rampart: Bastion's armor counts twice"
	)
	var jinx = RunStateS.build("jinx", {}, {}, {}, _full("high_roller"))
	var plain_jinx = RunStateS.build("jinx", {}, {})
	_check(jinx.lucky_gates == plain_jinx.lucky_gates + 1, "High Roller: +1 lucky gate")
	_check(jinx.crit_gold and not plain_jinx.crit_gold, "High Roller: crits pay gold")
	_check(BalanceS.CRIT_GOLD_MAX == 200, "crit gold capped at 200 a run")
	var volt = RunStateS.build("volt", {}, {}, {}, _full("arc"))
	var plain_volt = RunStateS.build("volt", {}, {})
	_check(volt.pierce >= plain_volt.pierce + 2, "Arc: Piercing Rounds plus Pinball")


func _test_drops() -> void:
	var owned := {}
	# Nothing equipped: any of the hero's items.
	for pick in 40:
		var id := GearS.pick_drop("fern", [], owned, 0.9, pick)
		_check(GearS.item(id)["hero"] == "fern", "drops are the hero's own")
	# Set-directed: the missing pieces of the set being built.
	var on := _full("thornroot").slice(0, 2)
	owned = {"thornroot_1": true, "thornroot_2": true}
	for pick in 8:
		var id := GearS.pick_drop("fern", on, owned, 0.1, pick)
		_check(id in ["thornroot_3", "thornroot_4"], "set drops fill the gaps (%s)" % id)
	for i in 4:
		owned["thornroot_%d" % (i + 1)] = true
	_check(
		GearS.pick_drop("fern", on, owned, 0.1, 5).begins_with("thornroot_"),
		"a complete set still drops its own pieces"
	)


func _test_heal() -> void:
	var healed := GearS.heal("junk", 7)
	_check(healed[0].is_empty() and healed[1].is_empty() and healed[2] == 1, "junk heals empty")
	var raw := [
		{"uid": 3, "id": "wayfinder_1", "star": 9},
		{"uid": 3, "id": "wayfinder_2", "star": 1},
		{"uid": 4, "id": "gone_1", "star": 1},
		{"uid": 5, "id": "wayfinder_3", "star": -2},
		{"uid": 6, "id": "wayfinder_3", "star": 1},
		{"uid": 7, "id": "cinder_1", "star": 1},
		"nonsense",
	]
	var lo := {
		"ranger": {"weapon": 3, "armor": 4, "acc1": 5, "acc2": 6},
		"ember": {"weapon": 3},
		"nobody": {"weapon": 7},
	}
	healed = GearS.heal(raw, lo)
	var gear: Array = healed[0]
	_check(gear.size() == 5, "duplicate uids and junk dropped, unknown items kept")
	_check(int(gear[0]["star"]) == 5 and int(gear[2]["star"]) == 1, "stars clamped to 1-5")
	_check(healed[2] == 8, "next uid past the highest")
	var clean: Dictionary = healed[1]
	_check(clean["ranger"].get("weapon") == 3, "a good slot stays")
	_check(not clean["ranger"].has("armor"), "an unknown item is never on")
	_check(
		clean["ranger"].get("acc1") == 5 and not clean["ranger"].has("acc2"),
		"the same item is never on twice"
	)
	_check(not clean.has("ember"), "another hero's item comes off")
	_check(not clean.has("nobody"), "unknown heroes dropped")

	# A hand-edited or damaged save: nulls, strings and doubled slots.
	raw = [
		{"uid": null, "id": "wayfinder_1", "star": 1},
		{"uid": 10, "id": "wayfinder_1", "star": null},
		{"uid": 11, "id": null, "star": 1},
		{"uid": "12", "id": "wayfinder_2", "star": "3"},
		{"uid": 13.0, "id": "wayfinder_3", "star": 2.0},
		{"uid": 14, "id": "wayfinder_4", "star": 1},
		{"uid": 15, "id": 42, "star": 1},
	]
	lo = {
		"ranger": {"weapon": null, "armor": "12", "acc1": 13, "acc2": 13},
		"ember": "junk",
		"fern": {"weapon": 14.5, "armor": "x"},
	}
	healed = GearS.heal(raw, lo)
	gear = healed[0]
	var uids := gear.map(func(g: Dictionary) -> int: return int(g["uid"]))
	_check(not uids.has(0) and gear.size() == 4, "a null uid or id is dropped (%s)" % [uids])
	_check(int(gear[0]["star"]) == 1, "a null star reads as 1")
	_check(int(gear[1]["uid"]) == 12 and int(gear[1]["star"]) == 3, "numbers saved as text read")
	_check(int(gear[2]["uid"]) == 13 and int(gear[2]["star"]) == 2, "whole floats read")
	_check(healed[2] == 15, "the next uid follows them")
	clean = healed[1]
	_check(not clean["ranger"].has("weapon"), "a null slot comes off")
	_check(clean["ranger"].get("armor") == 12, "a slot uid saved as text is kept")
	_check(
		clean["ranger"].get("acc1") == 13 and not clean["ranger"].has("acc2"),
		"one copy is never in two slots"
	)
	_check(not clean.has("ember") and not clean.has("fern"), "junk loadouts are dropped")


func _test_meta_gear() -> void:
	var path := "user://smoke_gear_save.json"
	var m = MetaS.new()
	m.save_path = path
	m.wipe()
	# Starter pieces: signature weapon and armor, on, for each free hero.
	for hero: String in ["ranger", "ember", "fern"]:
		var on: Array = m.equipped(hero)
		_check(on.size() == 2, "%s starts with two pieces" % hero)
		_check(
			on[0]["id"] == GearS.signature(hero) + "_1" and int(on[0]["star"]) == 1,
			"%s's signature weapon at 1 star" % hero
		)
	_check(m.equipped("blitz").is_empty(), "a locked hero has nothing yet")
	var starter = RunStateS.build("ranger", {}, {}, {}, m.snapshot_gear("ranger"))
	_check(
		starter.granted_upgrades == ["light_boots"], "two starter pieces give Wayfinder's 2-piece"
	)
	m.area = 3
	m.materials = 999
	_check(m.buy_unlock("char_blitz"), "unlock Blitz")
	var blitz: Array = m.equipped("blitz")
	_check(
		blitz.size() == 2 and int(blitz[0]["star"]) == 3, "a late hero starts at the ring's star"
	)
	var count: int = m.gear.size()
	m.seed_starter_gear()
	_check(m.gear.size() == count, "starter pieces are given once")
	_check(m.snapshot_gear("blitz")[0]["star"] == 1, "the Forge caps stars in a run")
	m.upgrade_levels["power"] = 4
	_check(m.snapshot_gear("blitz")[0]["star"] == 3, "Forge 4 lets 3 stars work")

	# Equip, the accessory rule, and taking off.
	var a: int = m.add_gear("wayfinder_3", 1)
	var b: int = m.add_gear("wayfinder_3", 1)
	var c: int = m.add_gear("wayfinder_4", 1)
	_check(m.equip_gear(a), "equip an accessory")
	_check(m.gear_slot(a) == "acc1", "first accessory slot")
	_check(m.equip_gear(c) and m.gear_slot(c) == "acc2", "second accessory slot")
	_check(m.equip_gear(b, "acc2"), "a second copy of the same item")
	_check(m.gear_slot(a) == "" and m.gear_slot(b) == "acc2", "it replaces the first copy")
	_check(m.gear_slot(c) == "", "and what was in its slot")
	_check(not m.equip_gear(a, "weapon"), "an accessory never goes in the weapon slot")
	var cinder: int = m.add_gear("cinder_1", 1)
	_check(m.equip_gear(cinder) and m.gear_slot(cinder) == "weapon", "Ember's gear on Ember")
	_check(m.equipped("ranger").size() == 3, "Ranger's doll untouched by it")
	_check(m.unequip_gear(b) and m.gear_slot(b) == "", "take off")

	# Merging: two copies at the same stars, a Forge that allows the next,
	# and gold. The one on the doll is the one kept.
	m.equip_gear(a)
	m.upgrade_levels["power"] = 0
	m.gold = 10000
	_check(m.merge_partner(a) == b, "a's partner is b")
	_check(m.merge_blocker(a).begins_with("Forge level 2"), "the Forge caps merging")
	m.upgrade_levels["power"] = 2
	m.gold = 100
	_check(m.merge_blocker(a) == "Not enough gold", "merging costs gold")
	m.gold = 1000
	_check(m.merge_gear(b) == a, "merging keeps the equipped copy")
	_check(m.gold == 800, "merge fee paid (%d)" % m.gold)
	_check(int(m.gear_entry(a)["star"]) == 2 and m.gear_entry(b).is_empty(), "one 2-star copy")
	_check(m.gear_slot(a) == "acc1", "still on")
	_check(m.merge_blocker(a).begins_with("Forge level 4"), "2 stars is Forge 2's cap")
	m.upgrade_levels["power"] = 4
	_check(m.merge_blocker(a).begins_with("Needs a second"), "no partner now")

	# Selling: never what is on.
	_check(m.sell_blocker(a) != "" and not m.sell_gear(a), "cannot sell what is on")
	var gold_before: int = m.gold
	_check(m.sell_gear(c) and m.gold == gold_before + GearS.sell_price(1), "sell for gold")
	_check(m.gear_entry(c).is_empty(), "sold copies are gone")

	# Run drops for the hero played.
	_check(m.grant_run_gear("fern", false, 9).is_empty(), "no drop before wave 10")
	var loss: Array = m.grant_run_gear("fern", false, 10)
	_check(loss.size() == 1 and int(loss[0]["star"]) == 1, "a loss at wave 10 drops 1-star")
	_check(GearS.item(loss[0]["id"])["hero"] == "fern", "for the hero played")
	var win: Array = m.grant_run_gear("fern", true, 15, true)
	_check(win.size() == 2, "a Warden win drops two (%d)" % win.size())
	_check(int(win[1]["star"]) == 4, "the Warden's at ring + 1 stars (ring 3)")
	var again: Array = m.grant_run_gear("fern", true, 15, false)
	_check(again.size() == 1 and int(again[0]["star"]) == 1, "later wins drop one 1-star piece")
	m.aim_gear("fern", "bloom")
	_check(m.gear_aim.get("fern", "") == "bloom", "aim drops at a set")
	m.aim_gear("fern", "spray")
	_check(m.gear_aim.get("fern", "") == "bloom", "never at another hero's set")
	m.aim_gear("fern", "bloom")
	_check(not m.gear_aim.has("fern"), "the same set again clears the aim")
	m.aim_gear("fern", "bloom")

	# Save, load, ring clear, old saves.
	m.save()
	var m2 = MetaS.new()
	m2.save_path = path
	m2.load_save()
	_check(m2.gear.size() == m.gear.size(), "gear survives a save")
	_check(m2.gear_slot(a) == "acc1", "loadouts survive a save")
	_check(m2.gear_next_uid == m.gear_next_uid, "the uid counter survives")
	_check("blitz" in m2.gear_seeded, "who got starter pieces survives")
	_check(m2.gear_aim.get("fern", "") == "bloom", "the aim survives a save")
	m2.advance_area()
	_check(m2.gear.size() == m.gear.size() and m2.gear_slot(a) == "acc1", "a ring clear keeps gear")
	_check("gear" in StoryS.toll(1), "the toll says gear is kept")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "gold": 5, "unlocks": {"char_volt": true}}))
	f.close()
	var old = MetaS.new()
	old.save_path = path
	old.load_save()
	_check(old.gear.is_empty() and old.gold == 5, "an old save loads with no gear")
	old.seed_starter_gear()
	_check(old.equipped("volt").size() == 2, "and its heroes get starter pieces")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.free()
	m2.free()
	old.free()


func _test_hero_levels() -> void:
	# The price: 240 gold, 22% more each level; about 20,400 for all 15
	# (doubled in playtest 2: one run must not fill the track).
	_check(BalanceS.hero_level_cost(0) == 240, "level 1 costs 240")
	var total := 0
	var ten := 0
	for lvl in BalanceS.HERO_LEVEL_MAX:
		total += BalanceS.hero_level_cost(lvl)
		if lvl < 10:
			ten += BalanceS.hero_level_cost(lvl)
	_check(total > 20000 and total < 21000, "all 15 levels cost about 20,400 (%d)" % total)
	_check(ten > 6600 and ten < 7200, "the first ten cost about 6,900 (%d)" % ten)
	_check(
		(
			[4, 5, 9, 10, 15, 30].map(func(l: int) -> int: return BalanceS.hero_level_balls(l))
			== [0, 5, 5, 10, 15, 30]
		),
		"+5 starting balls every fifth level"
	)
	_check(BalanceS.hero_level_text(0) == "No bonus yet", "level 0 has no bonus")
	_check(
		BalanceS.hero_level_text(5) == "+10% max HP  ·  +10% damage  ·  +5 starting balls",
		"level 5 bonus text (%s)" % BalanceS.hero_level_text(5)
	)

	# In a run: +2% max HP and damage a level, and the milestone balls.
	var base = RunStateS.build("ranger", {}, {})
	var ten_up = RunStateS.build("ranger", {}, {}, {}, [], 10)
	_check(is_equal_approx(ten_up.max_hp, base.max_hp * 1.2), "level 10: +20% max HP")
	_check(is_equal_approx(ten_up.dmg, base.dmg * 1.2), "level 10: +20% damage")
	_check(ten_up.balls == base.balls + 10 and ten_up.hero_level == 10, "and 10 starting balls")
	var high = RunStateS.build("ranger", {}, {}, {}, [], 99)
	_check(high.hero_level == BalanceS.HERO_NIGHT_MAX, "a run takes no more than level 30")
	_night_levels(base, high)

	# Meta: gold, the cap, locked heroes, saves, and the ring clear.
	var path := "user://smoke_level_save.json"
	var m = MetaS.new()
	m.save_path = path
	m.wipe()
	_check(m.hero_level("ranger") == 0, "heroes start at level 0")
	_check(m.hero_level_blocker("ranger") == "Not enough gold", "LEVEL UP needs gold")
	_check(not m.level_up_hero("ranger"), "and does nothing without it")
	m.gold = 40000
	_check(m.level_up_hero("ranger") and m.gold == 39760, "level 1 for 240 gold")
	_check(m.hero_level("ranger") == 1 and m.hero_level("ember") == 0, "per hero")
	_check(m.hero_level_blocker("blitz") == "Unlock Blitz first", "a locked hero cannot level")
	_check(not m.level_up_hero("blitz"), "and LEVEL UP refuses it")
	while m.level_up_hero("ranger"):
		pass
	_check(m.hero_level("ranger") == BalanceS.HERO_LEVEL_MAX, "up to level 15")
	_check(m.hero_level_blocker("ranger") == "At the top level", "then it stops")
	_check(m.gold == 40000 - total, "the whole track paid for (%d)" % m.gold)
	m.save()
	var m2 = MetaS.new()
	m2.save_path = path
	m2.load_save()
	_check(m2.hero_level("ranger") == BalanceS.HERO_LEVEL_MAX, "levels survive a save")
	var gear_count: int = m2.gear.size()
	m2.advance_area()
	_check(m2.hero_levels.is_empty(), "a ring clear wipes hero levels")
	_check(m2.gear.size() == gear_count, "and keeps gear")
	_check("hero levels" in StoryS.toll(5), "the toll says hero levels are wiped")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(
		JSON.stringify(
			{"hero_levels": {"ranger": "7", "ember": 99, "nobody": 3, "fern": null, "volt": -2}}
		)
	)
	f.close()
	var healed = MetaS.new()
	healed.save_path = path
	healed.load_save()
	_check(
		healed.hero_levels == {"ranger": 7, "ember": BalanceS.HERO_LEVEL_MAX},
		"saved levels heal (%s)" % [healed.hero_levels]
	)
	# In The Long Night the same hero goes on past level 15.
	healed.area = BalanceS.AREA_LATE_RING
	healed.gold = 1000000
	while healed.level_up_hero("ember"):
		pass
	_check(healed.hero_level("ember") == BalanceS.HERO_NIGHT_MAX, "up to level 30 in ring 6")
	healed.save()
	healed.load_save()
	_check(healed.hero_level("ember") == BalanceS.HERO_NIGHT_MAX, "and a save keeps them")
	_night_clears(healed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.free()
	m2.free()
	healed.free()


func _night_clears(m) -> void:
	## Rings 1 to 5 wipe hero levels; clearing ring 6 and every ring after
	## it is a checkpoint that keeps them (the owner).
	for ring in range(1, 10):
		m.area = ring
		m.hero_levels = {"ranger": 12, "ember": 15}
		m.gold = 900
		m.materials = 4
		m.advance_area()
		var kept: bool = ring >= BalanceS.AREA_LATE_RING
		var want: Dictionary = {"ranger": 12, "ember": 15} if kept else {}
		_check(m.hero_levels == want, "ring %d cleared: %s" % [ring, m.hero_levels])
		_check(m.gold == 0 and m.materials == 0, "ring %d: gold and Shards still go" % ring)
		m.load_save()
		_check(m.hero_levels == want, "and the save says the same")
		var toll: String = StoryS.toll(ring)
		_check(("hero levels" in toll) != kept, "ring %d's toll names them only if they go" % ring)
		_check(("keep their levels" in toll) == kept, "or says that they stay")
		for line in toll.split("\n"):
			_check(line.length() <= 44, "fits: %s" % line)
	var won := "\n".join(StoryS.mega_win_lines(7))
	_check("Hero levels stay" in won, "the end of ring 6 says so once")
	for ring: int in [2, 6, 8]:
		_check(not "Hero levels" in "\n".join(StoryS.mega_win_lines(ring)), "not ring %d's" % ring)


func _night_levels(base, high) -> void:
	## Levels 16 to 30, from ring 6 on: worth more, and never cheaper than
	## the level before.
	_check(BalanceS.hero_level_max(5) == 15 and BalanceS.hero_level_max(6) == 30, "from ring 6 on")
	_check(is_equal_approx(high.max_hp, base.max_hp * 2.05), "level 30: +105% max HP")
	_check(is_equal_approx(high.dmg, base.dmg * 2.05), "level 30: +105% damage")
	_check(BalanceS.hero_level_text(30).begins_with("+105% max HP  ·  +105% damage"), "and says so")
	for lvl in range(1, BalanceS.HERO_NIGHT_MAX):
		var dearer := BalanceS.hero_level_cost(lvl) > BalanceS.hero_level_cost(lvl - 1)
		_check(dearer, "level %d costs more than the last" % (lvl + 1))


func _test_shard_merge() -> void:
	## Shards stand in for a missing copy, from the ring where the Lantern
	## asks for no more of them.
	for ring in range(1, 10):
		var asks := false
		for lantern in range(1, TownS.lantern_cap(ring)):
			asks = asks or int(TownS.next_step(lantern, ring).get("shards", 0)) > 0
		_check(ShardMergeS.open(ring) == (ring >= 6), "ring %d: Shards for copies?" % ring)
		_check(not (asks and ShardMergeS.open(ring)), "ring %d: never while it asks" % ring)
	_check(
		range(1, 5).map(func(n): return ShardMergeS.worth(n)) == [1, 2, 4, 8], "1, 2, 4, 8 a copy"
	)
	for star in range(1, GearS.STAR_MAX):
		# Two copies make the next star, whichever way they are paid for.
		var two := 2 * ShardMergeS.worth(star)
		_check(two == ShardMergeS.worth(star + 1), "a Shard is a 1-star copy at %d" % star)

	var path := "user://smoke_shards.json"
	var m = MetaS.new()
	m.save_path = path
	m.wipe()
	m.gear = []
	m.upgrade_levels["power"] = GearS.forge_for_star(GearS.STAR_MAX)
	m.gold = 20000
	m.materials = 20
	var bow: int = m.add_gear("trailblazer_1", 3)
	for ring in range(1, 6):
		m.area = ring
		_check(m.shard_price(bow) == 0 and not m.merge_with_shards(bow), "not in ring %d" % ring)
	_check(m.materials == 20 and m.gold == 20000, "and nothing was taken")
	m.area = 6
	_check(m.shard_price(bow) == 4, "ring 6: 4 Shards for the second 3-star copy")
	# Copies of its own always go first.
	var pair: int = m.add_gear("trailblazer_1", 3)
	_check(m.shard_price(bow) == 0, "not offered when it has its pair")
	_check(not m.merge_with_shards(bow) and m.materials == 20, "nor taken")
	m.gear.erase(m.gear_entry(pair))
	var low: int = m.add_gear("trailblazer_1", 2)
	_check(m.shard_price(bow) == 4 and m.shard_price(low) == 2, "a lower copy is too little")
	var low2: int = m.add_gear("trailblazer_1", 2)
	_check(m.shard_price(bow) == 0, "two of them merge up to it: no Shards needed")
	m.add_gear("trailblazer_2", 3)
	for uid: int in [low, low2]:
		m.gear.erase(m.gear_entry(uid))
	_check(m.shard_price(bow) == 4, "another item's copies don't count")
	# What it takes: the price, the merge's gold, nothing else.
	m.materials = 3
	_check(not m.merge_with_shards(bow) and m.materials == 3, "3 Shards are not 4")
	m.materials = 9
	m.gold = GearS.merge_cost(3) - 1
	_check(not m.merge_with_shards(bow) and m.materials == 9, "the merge's gold is due as ever")
	m.gold = 20000
	m.equip_gear(bow)
	var owned: int = m.gear.size()
	_check(m.merge_with_shards(bow), "merged")
	_check(m.materials == 5 and m.gold == 20000 - GearS.merge_cost(3), "4 Shards and the gold")
	_check(m.gear.size() == owned and m.gear_slot(bow) == "weapon", "the copy stays on the doll")
	var m2 = MetaS.new()
	m2.save_path = path
	m2.load_save()
	_check(int(m2.gear_entry(bow)["star"]) == 4 and m2.materials == 5, "saved and loaded")
	_check(m2.shard_price(bow) == 8, "the next star: 8")
	# The Forge's cap and the last star hold for Shards too.
	m2.upgrade_levels["power"] = GearS.forge_for_star(4)
	_check(m2.shard_price(bow) == 0, "not past the Forge's cap")
	m2.upgrade_levels["power"] = GearS.forge_for_star(GearS.STAR_MAX)
	m2.materials = 8
	_check(m2.merge_with_shards(bow) and m2.materials == 0, "all 8 for the last star")
	m2.materials = 99
	_check(m2.shard_price(bow) == 0 and not m2.merge_with_shards(bow), "nothing above it")
	_check(m2.shard_price(-1) == 0 and not m2.merge_with_shards(777), "no such copy")
	m2.wipe()
	for file: String in [path, m2.run_log_path()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	m.free()
	m2.free()
