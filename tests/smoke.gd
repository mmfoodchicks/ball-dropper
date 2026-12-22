extends SceneTree
## Headless verification suite (no rendering, no autoloads needed):
##
##     godot --headless --path . --script res://tests/smoke.gd
##
## Covers the pure-logic layer: balance formulas, the Sieve's boards and
## gate rolls, ball physics termination, the upgrade pool and the meta
## save. The full game loop (combat -> dropper -> upgrades -> boss ->
## victory) is verified end-to-end with the autoplay bot:
##
##     godot --headless --path . -- --autoplay --god --turbo --quit-on-end
##
## which prints AUTOPLAY_RESULT json and exits 0 on a completed run.

const BalanceS := preload("res://src/balance.gd")
const UpgradePoolS := preload("res://src/upgrades.gd")
const RunStateS := preload("res://src/run_state.gd")
const MetaS := preload("res://src/autoload/meta.gd")
const StoryS := preload("res://src/story.gd")
const TownS := preload("res://src/town.gd")
const TownIsoS := preload("res://src/ui/menu/town_iso.gd")
const TownArtS := preload("res://src/ui/menu/town_art.gd")
const DecorS := preload("res://src/town_decor.gd")
const SmokeDecorS := preload("res://tests/smoke_decor.gd")
const SmokeGearS := preload("res://tests/smoke_gear.gd")
const SmokeSieveS := preload("res://tests/smoke_sieve.gd")
const SmokeItemsS := preload("res://tests/smoke_items.gd")
const SmokeThreatsS := preload("res://tests/smoke_threats.gd")
const SmokeStoryS := preload("res://tests/smoke_story.gd")

var checks := 0
var fails := 0


func _init() -> void:
	## All of it, or with --only=sieve,town (after "--") just those parts, so
	## they can run side by side.
	var parts := {
		"balance": _test_balance,
		"content": _test_content,
		"sieve": _suite.bind(SmokeSieveS),
		"upgrades": _test_upgrades,
		"items": _test_items,
		"items2": _suite.bind(SmokeItemsS),
		"threats": _suite.bind(SmokeThreatsS),
		"story": _suite.bind(SmokeStoryS),
		"meta": _test_meta,
		"town": _test_town,
		"decor": _suite.bind(SmokeDecorS),
		"gear": _suite.bind(SmokeGearS),
		"town_art": _test_town_art,
		"campaign": _test_campaign,
		"boss_pathing": _test_boss_pathing,
	}
	var only: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = Array(arg.trim_prefix("--only=").split(",", false))
	for part: String in parts:
		if only.is_empty() or part in only:
			var since := Time.get_ticks_msec()
			parts[part].call()
			print("CASE %s %.1f s" % [part, (Time.get_ticks_msec() - since) / 1000.0])
	print("SMOKE: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _suite(script: GDScript) -> void:
	script.new().run(_check)


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: %s" % msg)


# ---------------------------------------------------------------- balance


func _test_balance() -> void:
	_check(
		BalanceS.enemy_hp("scrapper", 10) > BalanceS.enemy_hp("scrapper", 1),
		"peon hp scales with wave"
	)
	_check(
		BalanceS.enemy_hp("crusher", 10) > BalanceS.enemy_hp("crusher", 1),
		"elite hp scales with wave"
	)
	_check(BalanceS.peon_count(14) > BalanceS.peon_count(1), "peon count scales")
	_check(BalanceS.elite_count(1) == 1, "wave 1 has one elite (first dropper is funded)")
	_check(BalanceS.elite_count(15) == 0, "boss wave has no regular elites")
	for w in range(1, 15):
		_check(BalanceS.elite_count(w) <= 6, "elite count capped (wave %d)" % w)

	# Scarce balls: a single elite pays a handful, a whole run's guaranteed
	# drops stay in the hundreds (no more banks in the thousands).
	var w1 := BalanceS.elite_ball_drop(1, 1.0)
	var w14 := BalanceS.elite_ball_drop(14, 1.0)
	_check(w1 >= 3 and w1 <= 10, "wave-1 elite drops a handful (%d)" % w1)
	_check(w14 > w1 and w14 <= 40, "wave-14 elite drop stays small (%d)" % w14)
	var run_drops := 0
	var run_clean := 0
	for w in range(1, BalanceS.BOSS_WAVE):
		run_drops += BalanceS.elite_count(w) * BalanceS.elite_ball_drop(w, 1.0)
		run_clean += BalanceS.clean_clear_max(w)
	_check(run_drops < 1500, "guaranteed run drops stay in the hundreds (%d)" % run_drops)
	_check(BalanceS.BOSS_BALL_DROP < 1000, "boss drop is not thousands")
	_check(
		run_clean > run_drops,
		"clean play out-earns guaranteed drops (%d vs %d drops)" % [run_clean, run_drops]
	)
	_check(BalanceS.elite_ball_drop(5, 1.3) > BalanceS.elite_ball_drop(5, 1.0), "bounty multiplier")

	# Clean-clear bonus rewards taking less damage.
	var flawless := BalanceS.clean_clear_bonus(8, 0.0, 100.0)
	var grazed := BalanceS.clean_clear_bonus(8, 20.0, 100.0)
	var mauled := BalanceS.clean_clear_bonus(8, 60.0, 100.0)
	var kicker := int(round(BalanceS.clean_clear_max(8) * BalanceS.FLAWLESS_MULT))
	_check(flawless == kicker, "flawless pays the full bonus with the kicker")
	_check(
		BalanceS.clean_clear_bonus(8, 1.0, 100.0) < flawless, "any hit loses the flawless kicker"
	)
	_check(grazed > 0 and grazed < flawless, "some damage shrinks the bonus (%d)" % grazed)
	_check(mauled == 0, "heavy damage forfeits the bonus")
	_check(BalanceS.clean_clear_bonus(12, 0.0, 100.0) > flawless, "later waves pay a bigger bonus")

	# Upgrades cost balls, each one UPGRADE_GROWTH times the last, no cap.
	_check(BalanceS.upgrade_cost(0) == BalanceS.UPGRADE_BASE_COST, "first upgrade at base price")
	for n in range(1, 40):
		var ratio := BalanceS.upgrade_cost(n + 1) / float(BalanceS.upgrade_cost(n))
		_check(absf(ratio - BalanceS.UPGRADE_GROWTH) < 0.03, "price grows by a share (%d)" % n)
	# Twice the balls buys only a few more items (the owner's "15 pages").
	var bought := [0, 0]
	for i in 2:
		var bank := 4700 * (i + 1)
		while bank >= BalanceS.upgrade_cost(bought[i]):
			bank -= BalanceS.upgrade_cost(bought[i])
			bought[i] += 1
	_check(bought[1] - bought[0] <= 4, "a 2x bank buys at most 4 more (%s)" % str(bought))

	# End-of-run gold counts balls invested in upgrades, not just the bank.
	_check(
		BalanceS.victory_gold(500, 1.0, 0.0) > BalanceS.victory_gold(100, 1.0, 0.0),
		"victory gold grows with balls earned"
	)
	_check(
		BalanceS.defeat_gold(6, 400) == 6 * 12 + int(BalanceS.GOLD_ROOT_LOSS * 20.0),
		"defeat gold formula"
	)
	var jackpot := (
		BalanceS.victory_gold(9000, 1.0, 0.0) / float(BalanceS.victory_gold(4700, 1.0, 0.0))
	)
	_check(jackpot < 1.5, "a jackpot run pays under 1.5x a median one (%.2f)" % jackpot)

	_check(BalanceS.fmt(999) == "999", "fmt small")
	_check(BalanceS.fmt(1200) == "1.2K", "fmt K (%s)" % BalanceS.fmt(1200))
	_check(BalanceS.fmt(2500000) == "2.5M", "fmt M (%s)" % BalanceS.fmt(2500000))
	_check(BalanceS.fmt(150000) == "150K", "fmt 150K (%s)" % BalanceS.fmt(150000))
	_check(BalanceS.fmt(-1200) == "-1.2K", "fmt negative")

	_check(BalanceS.reroll_cost(20, 0) == BalanceS.REROLL_MIN, "a cheap card's reroll is the floor")
	_check(BalanceS.reroll_cost(400, 0) == 60, "a reroll costs a share of the card")
	_check(BalanceS.reroll_cost(400, 2) == 240, "reroll cost doubles in a shop")

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 200:
		var v := int(BalanceS.pick_weighted(rng, BalanceS.MULT_WEIGHTS))
		_check(v >= 1 and v <= 10, "mult weight pick in range")
		if fails > 0:
			break

	_check(
		BalanceS.victory_gold(1000, 1.0, 0.0) > BalanceS.defeat_gold(14, 1000),
		"victory pays better than defeat"
	)
	for def: Dictionary in BalanceS.META_UPGRADES:
		_check(
			BalanceS.meta_cost(def, 3) > BalanceS.meta_cost(def, 0),
			"meta cost grows: %s" % def["id"]
		)


# ---------------------------------------------------------------- content


func _test_content() -> void:
	# Biomes reference real enemy kinds of the right class.
	_check(BalanceS.BIOMES.size() >= 3, "3+ biomes")
	for biome_id: String in BalanceS.BIOMES:
		var biome: Dictionary = BalanceS.BIOMES[biome_id]
		_check(biome["peons"].size() >= 3, "%s has 3+ peon kinds" % biome_id)
		_check(biome["elites"].size() >= 2, "%s has 2+ elite kinds" % biome_id)
		for k in biome["peons"]:
			_check(BalanceS.ENEMY_KINDS.has(k), "%s: peon kind exists: %s" % [biome_id, k])
			_check(BalanceS.ENEMY_KINDS[k]["class"] == "peon", "%s is peon-class" % k)
		for k in biome["elites"]:
			_check(BalanceS.ENEMY_KINDS.has(k), "%s: elite kind exists: %s" % [biome_id, k])
			_check(BalanceS.ENEMY_KINDS[k]["class"] == "elite", "%s is elite-class" % k)
	_check(BalanceS.ENEMY_KINDS.size() >= 15, "15+ enemy kinds")
	for kind: String in BalanceS.ENEMY_KINDS:
		var d: Dictionary = BalanceS.ENEMY_KINDS[kind]
		_check(d["class"] == "peon" or d["class"] == "elite", "class valid: %s" % kind)
		_check(BalanceS.enemy_hp(kind, 10) > BalanceS.enemy_hp(kind, 1), "hp scales: %s" % kind)
		for c in d.get("split_into", []):
			_check(BalanceS.ENEMY_KINDS.has(c), "split child exists: %s" % c)
		if d.has("spawn_kind"):
			_check(BalanceS.ENEMY_KINDS.has(d["spawn_kind"]), "spawn child exists: %s" % kind)

	# Characters and their unlocks.
	_check(BalanceS.CHARACTERS.size() >= 5, "5+ playable characters")
	var unlock_ids := {}
	for u: Dictionary in BalanceS.META_UNLOCKS:
		unlock_ids[u["id"]] = true
	for cid: String in BalanceS.CHARACTERS:
		var req: String = BalanceS.CHARACTERS[cid]["unlock"]
		_check(req == "" or unlock_ids.has(req), "character unlock purchasable: %s" % cid)
	var volt = RunStateS.build("volt", {}, {})
	_check(volt.pierce == 1, "volt innate pierce")
	var bastion = RunStateS.build("bastion", {}, {})
	_check(bastion.dmg_taken_mult < 1.0, "bastion innate armor")
	var any_run = RunStateS.build("ranger", {}, {})
	_check(any_run.biomes.size() == BalanceS.BIOMES.size(), "run gets a full biome order")
	for b in any_run.biomes:
		_check(BalanceS.BIOMES.has(b), "run biome exists: %s" % b)


# ---------------------------------------------------------------- upgrades


func _test_upgrades() -> void:
	var base = RunStateS.build("ranger", {}, {})
	var cfg: Dictionary = BalanceS.CHARACTERS["ranger"]
	_check(base.max_hp == cfg["hp"], "base hp matches character")
	_check(base.dmg == cfg["dmg"], "base dmg matches character")

	# Meta perks land on the run.
	var perked = RunStateS.build("ranger", {"vital": 2, "headstart": 3}, {"mystery": true})
	_check(perked.max_hp == cfg["hp"] + 24.0, "vitality meta adds hp")
	_check(perked.balls == 15, "head start meta adds balls (%d)" % perked.balls)
	_check(perked.mystery_guaranteed, "mystery unlock flags the run")

	# Every pool entry applies cleanly and is recorded.
	var ids := {}
	for def: Dictionary in UpgradePoolS.POOL:
		var id := str(def["id"])
		_check(not ids.has(id), "upgrade ids unique: %s" % id)
		ids[id] = true
		var run = RunStateS.build("ranger", {}, {})
		UpgradePoolS.apply(run, id)
		_check(run.picked_upgrades == [id], "apply records pick: %s" % id)
		_check(UpgradePoolS.STAGE_COLORS.has(str(def["stage"])), "stage known: %s" % id)
		for key: String in ["name", "quote", "text"]:
			_check(str(def.get(key, "")) != "", "%s has a %s" % [id, key])
		for kind: String in ["add", "pct", "mul", "set"]:
			for f: String in def.get(kind, {}):
				_check(f in UpgradePoolS.FIELDS, "%s touches a known field: %s" % [id, f])

	var run = RunStateS.build("ranger", {}, {})
	UpgradePoolS.apply(run, "heavy_slug")
	_check(absf(run.dmg - 13.5) < 0.001, "heavy slug: +35%% damage (%.2f)" % run.dmg)
	UpgradePoolS.apply(run, "twin_barrel")
	_check(run.projectiles == 2, "twin barrel adds a shot")
	_check(absf(run.dmg - 10.8) < 0.001, "twin barrel: each shot x0.8 (%.2f)" % run.dmg)

	# Offers: items plus one staple on top, no duplicates, eligibility kept.
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var sw = RunStateS.build("ranger", {}, {})
	UpgradePoolS.apply(sw, "second_wind")
	UpgradePoolS.apply(sw, "twin_barrel")
	UpgradePoolS.apply(sw, "twin_barrel")
	UpgradePoolS.apply(sw, "twin_barrel")
	for i in 120:
		var offer := UpgradePoolS.roll_offer(rng, sw, 3)
		_check(offer.size() == 4, "offer: 3 items and a staple")
		var staples := 0
		var seen := {}
		for def: Dictionary in offer:
			var id := str(def["id"])
			_check(not seen.has(id), "offer has no duplicates")
			seen[id] = true
			_check(id != "second_wind", "one-time upgrade not re-offered")
			_check(id != "twin_barrel", "capped stack not re-offered")
			staples += 1 if UpgradePoolS.is_staple(def) else 0
		_check(staples == 1, "exactly one staple on show")
		var refill := UpgradePoolS.roll_offer(rng, sw, 1, seen.keys(), "staple")
		_check(refill.size() == 1 and UpgradePoolS.is_staple(refill[0]), "a staple refill")
		if fails > 0:
			break


# ---------------------------------------------------------------- items


func _test_items() -> void:
	## Stats are rebuilt from what you own (docs/ITEM_WEB.md section 2,
	## rule 7): order never matters, costs stop at floors, gains at caps.
	_check(UpgradePoolS.POOL.size() >= 138, "pool has 138+ items (%d)" % UpgradePoolS.POOL.size())
	var staples := 0
	for def: Dictionary in UpgradePoolS.POOL:
		staples += 1 if UpgradePoolS.is_staple(def) else 0
	_check(staples == 6, "six staples (%d)" % staples)
	var buys := ["needle_feed", "whetstone", "heavy_slug", "light_boots", "iron_plating"]
	var one = RunStateS.build("ranger", {}, {})
	var two = RunStateS.build("ranger", {}, {})
	for id: String in buys:
		UpgradePoolS.apply(one, id)
	for i in range(buys.size() - 1, -1, -1):
		UpgradePoolS.apply(two, buys[i])
	for f: String in ["dmg", "fire_rate", "move_speed", "bullet_radius", "dmg_taken_mult"]:
		_check(is_equal_approx(float(one.get(f)), float(two.get(f))), "order-free: %s" % f)
	# Needle Feed x0.5; Whetstone (+20%) and Heavy Slug (+35%) sum to +55%.
	_check(is_equal_approx(one.dmg, 10.0 * 1.55 * 0.5), "+X%% sums, xN multiplies (%.3f)" % one.dmg)

	var slow = RunStateS.build("bastion", {}, {})
	for id: String in ["colossal", "colossal", "iron_plating", "iron_plating", "iron_plating"]:
		UpgradePoolS.apply(slow, id)
	_check(slow.move_speed >= slow.base["move_speed"] * 0.4 - 0.01, "speed floor holds")
	_check(is_equal_approx(slow.hp, slow.max_hp), "colossal heals what it adds")

	var fast = RunStateS.build("blitz", {}, {})
	for id: String in ["needle_feed", "hair_trigger", "hair_trigger", "hair_trigger"]:
		UpgradePoolS.apply(fast, id)
	_check(fast.fire_rate <= 12.0 + 0.001, "fire rate ceiling (%.2f)" % fast.fire_rate)

	# Gear grants count toward the cap and survive a recompute.
	var geared = RunStateS.build("ranger", {}, {})
	UpgradePoolS.grant(geared, "hair_trigger")
	UpgradePoolS.apply(geared, "hair_trigger")
	_check(UpgradePoolS.stacks_of(geared, "hair_trigger") == 2, "granted copies count")
	_check(
		is_equal_approx(geared.fire_rate, 3.0 * 1.4), "both copies apply (%.2f)" % geared.fire_rate
	)

	# A shop card's preview (compute with one extra copy) touches nothing
	# and matches what buying it does.
	var shop = RunStateS.build("ranger", {}, {})
	UpgradePoolS.apply(shop, "heavy_slug")
	var same := UpgradePoolS.compute(shop)
	var settled := true
	for f: String in same:
		settled = settled and is_equal_approx(float(same[f]), float(shop.get(f)))
	_check(settled, "compute() matches the fields recompute() set")
	var dmg_before: float = shop.dmg
	var owned_before: int = shop.picked_upgrades.size()
	var preview := UpgradePoolS.compute(shop, "colossal")
	_check(
		shop.dmg == dmg_before and shop.picked_upgrades.size() == owned_before,
		"the preview changes nothing"
	)
	UpgradePoolS.apply(shop, "colossal")
	for f: String in ["dmg", "move_speed", "max_hp", "fire_rate"]:
		_check(
			is_equal_approx(float(preview[f]), float(shop.get(f))),
			"the preview matches the buy: %s" % f
		)

	# The average bot skips the pairs a player learns and the items that
	# ask it to move differently; the careless one doesn't.
	var lob = RunStateS.build("ranger", {}, {})
	UpgradePoolS.apply(lob, "lob_shell")
	_check(UpgradePoolS.bot_avoids(lob, "cannon_bore") == false, "lob alone is fine")
	_check(UpgradePoolS.bot_avoids(lob, "orbit_ring"), "the bot skips orbit ring")
	_check(not UpgradePoolS.bot_avoids(lob, "whetstone"), "and nothing else")
	var plain = RunStateS.build("ranger", {}, {})
	UpgradePoolS.apply(plain, "recoil_spring")
	_check(UpgradePoolS.bot_avoids(plain, "cannon_bore"), "the bot learned recoil + bore")
	_test_items_1b()


func _test_items_1b() -> void:
	## Batch 1b (docs/ITEM_WEB.md section 5): rebuilt like the rest, plus
	## the shop's own rules and "needs". Arena cases: playtest_items.gd.
	var jaw = RunStateS.build("ranger", {}, {})
	var hp0: float = jaw.max_hp
	UpgradePoolS.apply(jaw, "glass_jaw")
	_check(
		is_equal_approx(jaw.dmg, 18.0) and is_equal_approx(jaw.max_hp, hp0 * 0.55),
		"glass jaw: x1.8 damage, x0.55 health"
	)
	UpgradePoolS.apply(jaw, "tunnel_vision")
	_check(
		jaw.aim_reach == 260.0 and is_equal_approx(jaw.dmg, 10.0 * 1.4 * 1.8),
		"tunnel vision: reach 260, +40%% damage (%.1f)" % jaw.dmg
	)
	_check(UpgradePoolS.stacks_of(jaw, "glass_jaw") == 1, "one glass jaw")
	_check(not UpgradePoolS.eligible(jaw, UpgradePoolS.find("glass_jaw")), "never a second")

	var shop = RunStateS.build("ranger", {}, {})
	var p0: int = shop.upgrade_price()
	UpgradePoolS.apply(shop, "haggler")
	_check(shop.upgrade_price() == roundi(p0 * 0.85), "haggler: 15% off, no price rise")
	UpgradePoolS.apply(shop, "haggler")
	UpgradePoolS.apply(shop, "haggler")
	_check(is_equal_approx(shop.price_mult, 0.6), "haggler stops at 60%% (%.2f)" % shop.price_mult)
	UpgradePoolS.apply(shop, "whetstone")
	_check(
		shop.upgrade_price() == roundi(BalanceS.upgrade_cost(1) * 0.6),
		"other items still raise the price"
	)
	_check(shop.reroll_cost() > 0, "a plain reroll costs")
	UpgradePoolS.apply(shop, "second_look")
	shop.rerolls_this_phase = 0
	_check(shop.reroll_cost() == 0, "second look: the first reroll is free")
	shop.rerolls_this_phase = 1
	_check(
		shop.reroll_cost() == BalanceS.reroll_cost(shop.upgrade_price(), 0),
		"then rerolls start at the first price"
	)
	var shelf = RunStateS.build("ranger", {}, {})
	var full = RunStateS.build("ranger", {}, {"fourth": true})
	var shelf_def := UpgradePoolS.find("extra_shelf")
	_check(UpgradePoolS.eligible(shelf, shelf_def), "extra shelf while the shop has room")
	_check(not UpgradePoolS.eligible(full, shelf_def), "not with the fourth card")
	shelf.wave = shelf.dropper_waves().back()
	_check(not UpgradePoolS.eligible(shelf, shelf_def), "no shop items after the last sieve")
	_check(UpgradePoolS.eligible(shelf, UpgradePoolS.find("scoop")), "but scoop still pays")
	_check(not UpgradePoolS.eligible(shelf, UpgradePoolS.find("feather_balls")), "feather doesn't")

	var wire = RunStateS.build("ranger", {}, {})
	_check(UpgradePoolS.bot_avoids(wire, "copper_wire"), "needs: the bot waits for arcs")
	_check(UpgradePoolS.bot_avoids(wire, "deep_freeze"), "and for chill")
	UpgradePoolS.apply(wire, "chain_coil")
	_check(not UpgradePoolS.bot_avoids(wire, "copper_wire"), "and buys it once it has them")
	UpgradePoolS.apply(wire, "copper_wire")
	_check(
		wire.chain_extra == 1 and is_equal_approx(wire.chain_reach, BalanceS.CHAIN_REACH * 1.6),
		"copper wire: one more jump, 60% farther"
	)

	var pockets = RunStateS.build("ranger", {}, {})
	_check(pockets.pocket(7) == 7, "plain pickups pay what they are")
	UpgradePoolS.apply(pockets, "deep_pockets")
	var got := 0
	for i in 3:
		got += pockets.pocket(7)
	_check(
		got == 23 and is_equal_approx(pockets.pickup_carry, 0.1),
		"deep pockets: 21 balls pay 23, 0.1 carried (%d)" % got
	)
	var balm = RunStateS.build("ranger", {}, {})
	UpgradePoolS.apply(balm, "poultice")
	balm.hp = 10.0
	balm.heal(10.0)
	_check(is_equal_approx(balm.hp, 23.0), "poultice: heals 30%% more (%.1f)" % balm.hp)
	UpgradePoolS.apply(balm, "heart_jar")
	_check(is_equal_approx(balm.hp, 23.0 + 25.0 * 1.3), "item heals go through it too")


# ---------------------------------------------------------------- meta save


func _test_boss_pathing() -> void:
	## Mirrors the boss's drift rule (boss.gd _move): with no line of fire it
	## follows terrain.heading toward the hero, and after FLANK_AFTER seconds
	## toward terrain.flank_point instead. CI caught the mega boss parked
	## behind a crate forever, and a later fix froze it near walls and in
	## corners, so heroes are placed in the interior, a wall band and corners.
	var terrain_s := preload("res://src/combat/terrain.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var radius := BalanceS.BOSS_RADIUS
	var lof := BalanceS.BOSS_LINE_OF_FIRE
	var w := BalanceS.ARENA_RECT.end
	var limits := {"interior": 1, "wall": 1, "corner": 3}
	for kind: String in limits:
		var misses := 0
		for map in 8:
			var t = terrain_s.new()
			t.build(rng.randi())
			for k in 8:
				var hero := Vector2(
					rng.randf_range(100, w.x - 100), rng.randf_range(100, w.y - 100)
				)
				if kind == "wall":
					var band: float = rng.randf_range(14, 60)
					match rng.randi_range(0, 3):
						0:
							hero.x = band
						1:
							hero.x = w.x - band
						2:
							hero.y = band
						3:
							hero.y = w.y - band
				elif kind == "corner":
					var cx: float = rng.randf_range(14, 80)
					var cy: float = rng.randf_range(14, 80)
					hero = Vector2(
						cx if rng.randf() < 0.5 else w.x - cx, cy if rng.randf() < 0.5 else w.y - cy
					)
				hero = t.free_point(hero, 12.0)
				var pos: Vector2 = t.free_point(
					Vector2(rng.randf_range(100, w.x - 100), rng.randf_range(100, w.y - 100)),
					radius + 2.0
				)
				var reached := false
				var no_lof_t := 0.0
				var flank := hero
				var flank_t := 0.0
				for frame in 3000:
					var dist := pos.distance_to(hero)
					var no_lof: bool = t.blocked(pos, hero, lof)
					if dist <= 360.0 and not no_lof:
						reached = true
						break
					no_lof_t = no_lof_t + 1.0 / 60.0 if no_lof else 0.0
					var goal := hero
					if no_lof_t > 2.0:
						flank_t -= 1.0 / 60.0
						if flank_t <= 0.0:
							flank_t = 1.0
							flank = t.flank_point(hero, pos, radius, lof)
						goal = flank
					var dir: Vector2 = t.heading(pos, goal, radius)
					pos = t.slide(pos, dir * (150.0 if dist > 360.0 else 85.0) / 60.0, radius)
				if not reached:
					misses += 1
		_check(
			misses <= int(limits[kind]),
			"boss reaches a line of fire, %s heroes (%d/64 missed)" % [kind, misses]
		)


func _test_campaign() -> void:
	# Run shapes.
	_check(BalanceS.dropper_waves(15) == [5, 10, 14], "normal run: Sieves after 5, 10 and 14")
	_check(BalanceS.dropper_waves(20) == [5, 10, 15, 19], "mega run: Sieves after 5, 10, 15, 19")
	# No double dipping: a Sieve throws only what was earned since the last.
	var dip = RunStateS.build("ranger", {}, {})
	dip.balls = 34
	_check(dip.sieve_throw() == 34, "the first Sieve throws everything earned")
	dip.balls -= 34
	dip.bank_sieve(34, 204)
	_check(dip.balls == 204 and dip.sieve_throw() == 0, "a Sieve's return is banked")
	dip.spend(46)
	_check(dip.balls == 158 and dip.banked == 158, "spending lowers the bank")
	dip.balls += 79
	_check(dip.sieve_throw() == 79, "the next Sieve throws only the new 79")
	_check(dip.sieve_gain == 170, "the Sieve's net gain is tracked")
	_check(dip.gold_balls() == dip.balls_earned(), "Sieve gains count for gold like any ball")
	var lost = RunStateS.build("ranger", {}, {})
	lost.balls = 40
	lost.balls -= 40
	lost.bank_sieve(40, 0)
	_check(lost.balls == 0 and lost.gold_balls() == 0, "a Sieve can lose the whole throw")
	var mega_run = RunStateS.build("ranger", {}, {})
	mega_run.set_campaign(1, true)
	_check(mega_run.wave_count == BalanceS.MEGA_WAVE_COUNT, "mega run is 20 waves")
	_check(BalanceS.elite_count(17, 20) > 0, "mega waves past 15 still have elites")
	_check(BalanceS.elite_count(20, 20) == 0, "mega boss wave has no regular elites")
	_check(
		BalanceS.biome_index(3, 16) == 0 and BalanceS.biome_index(3, 11) == 2,
		"biomes wrap for the 4th segment"
	)
	# Area scaling.
	_check(is_equal_approx(BalanceS.boss_hp(1, false), BalanceS.BOSS_HP), "area 1 boss HP")
	_check(
		is_equal_approx(BalanceS.boss_hp(1, true), BalanceS.BOSS_HP * BalanceS.MEGA_BOSS_HP_MULT),
		"mega boss HP"
	)
	_check(
		BalanceS.enemy_hp("scrapper", 5, 2) > BalanceS.enemy_hp("scrapper", 5, 1),
		"later areas have tougher enemies"
	)
	_check(
		BalanceS.area_dmg_mult(1) == 1.0 and BalanceS.area_hp_mult(1) == 1.0,
		"ring 1 enemies are the base"
	)
	_check(
		(
			is_equal_approx(BalanceS.area_hp_mult(2), BalanceS.AREA_HP_FIRST)
			and is_equal_approx(BalanceS.area_dmg_mult(2), BalanceS.AREA_DMG_FIRST)
		),
		"ring 2 takes the first, biggest step"
	)
	_check(
		(
			is_equal_approx(
				BalanceS.area_dmg_mult(4), BalanceS.AREA_DMG_FIRST * pow(BalanceS.AREA_DMG_SCALE, 2)
			)
			and is_equal_approx(
				BalanceS.area_hp_mult(4), BalanceS.AREA_HP_FIRST * pow(BalanceS.AREA_HP_SCALE, 2)
			)
		),
		"then each ring multiplies by its scale"
	)
	_check(
		(
			BalanceS.AREA_HP_FIRST > BalanceS.AREA_HP_SCALE
			and BalanceS.AREA_DMG_FIRST > BalanceS.AREA_DMG_SCALE
		),
		"the first step is the biggest"
	)
	var late := BalanceS.AREA_LATE_RING
	_check(
		(
			is_equal_approx(
				BalanceS.area_hp_mult(late) / BalanceS.area_hp_mult(late - 1), BalanceS.AREA_HP_LATE
			)
			and is_equal_approx(
				BalanceS.area_dmg_mult(late + 3) / BalanceS.area_dmg_mult(late + 2),
				BalanceS.AREA_DMG_LATE
			)
			and is_equal_approx(
				BalanceS.area_hp_mult(late - 1) / BalanceS.area_hp_mult(late - 2),
				BalanceS.AREA_HP_SCALE
			)
		),
		"from the late ring on, rings climb by the gentler late scale"
	)
	_check(
		(
			BalanceS.AREA_HP_LATE < BalanceS.AREA_HP_SCALE
			and BalanceS.AREA_DMG_LATE < BalanceS.AREA_DMG_SCALE
			and BalanceS.AREA_HP_LATE > 1.0
			and BalanceS.AREA_DMG_LATE > 1.0
		),
		"the late climb is gentler but still a climb"
	)
	var ring3 = RunStateS.build("ranger", {}, {})
	ring3.set_campaign(3, false)
	_check(
		(
			is_equal_approx(
				ring3.area_dmg_mult, BalanceS.area_dmg_mult(3) * BalanceS.ENEMY_DMG_SCALE
			)
			and is_equal_approx(ring3.area_hp_mult, BalanceS.area_hp_mult(3))
		),
		"a run takes its ring's scale"
	)
	ring3.thorns = 10.0
	_check(
		is_equal_approx(ring3.thorns_damage(), 10.0 * BalanceS.area_hp_mult(3)),
		"thorns scale with the ring's enemy health"
	)
	_check(BalanceS.area_gold_mult(1) == 1.0, "no Lantern bonus in ring 1")
	# +25% a ring up to ring 4, then +50% a ring (docs/PHASE_F_PLAN.md, F3).
	var pays := [1.0, 1.25, 1.5, 1.75, 2.25, 2.75, 3.25]
	for i in pays.size():
		_check(is_equal_approx(BalanceS.area_gold_mult(i + 1), pays[i]), "ring %d gold" % (i + 1))

	# Meta progression: wins unlock the mega run, a mega win clears the area.
	var path := "user://smoke_campaign_save.json"
	var m = MetaS.new()
	m.save_path = path
	m.gold = 700
	m.materials = 5
	m.upgrade_levels = {"power": 3}
	m.town = TownS.validate(m.town, m.upgrade_levels)
	m.unlocks = {"char_blitz": true, "fourth": true}
	for i in BalanceS.MEGA_UNLOCK_WINS:
		_check(not m.mega_unlocked(), "mega locked before %d wins" % BalanceS.MEGA_UNLOCK_WINS)
		_check(not m.record_boss_win(false), "normal win does not clear the area")
	_check(m.mega_unlocked(), "mega run unlocks after enough boss wins")
	_check(m.record_boss_win(true), "mega win clears the area")
	_check(m.area == 2 and m.area_wins == 0, "next area, progress reset")
	_check(m.gold == 0 and m.materials == 0, "area clear wipes gold and materials")
	_check(
		m.upgrade_level("power") == 3 and TownS.is_placed(m.town, "power"),
		"area clear keeps the Town and its building levels"
	)
	_check(m.character_available("blitz"), "unlocked characters survive the wipe")
	_check(not m.has_unlock("fourth"), "feature unlocks are wiped with the area")
	m.area_wins = 2
	m.save()
	var m2 = MetaS.new()
	m2.save_path = path
	m2.load_save()
	_check(m2.area == 2 and m2.area_wins == 2, "save roundtrip: campaign progress")
	m2.wipe()
	_check(m2.area == 1 and m2.area_wins == 0, "full wipe resets the campaign")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.free()
	m2.free()

	# Story lookups never come up empty, even past the last written area.
	for area in range(1, 8):
		var info: Dictionary = StoryS.area_info(area)
		_check(str(info["name"]) != "" and str(info["intro"]) != "", "story for area %d" % area)
		_check(StoryS.objective(area, 0) != "", "objective text area %d" % area)
	_check(StoryS.area_info(6)["name"] != StoryS.area_info(5)["name"], "endless areas numbered")
	for wins in range(1, BalanceS.MEGA_UNLOCK_WINS + 3):
		_check(StoryS.win_line(1, wins) != "", "win line after %d wins" % wins)
	# Every memory is used exactly once along the campaign, then the
	# endless lines take over; nothing comes back empty.
	_check(StoryS.memory(1) == StoryS.MEMORIES[0], "first memory on the first win")
	_check(
		StoryS.memory(StoryS.MEMORIES.size() + 1) == StoryS.ENDLESS_MEMORIES[0],
		"endless memories after the written arc"
	)
	_check(StoryS.memories_found(2, 0) == StoryS.steps_per_ring(), "a cleared ring counts 4")
	for hero: String in BalanceS.CHARACTERS:
		_check(StoryS.motive(hero) != "", "every hero has a motive: %s" % hero)
	# Every line fits the 480 px portrait panels (44 chars at these sizes).
	var texts: Array = [StoryS.PREMISE, StoryS.TOLL]
	texts.append_array(StoryS.MEMORIES)
	texts.append_array(StoryS.ENDLESS_MEMORIES)
	texts.append_array(StoryS.MOTIVES.values())
	for area in range(1, 7):
		texts.append(StoryS.area_info(area)["intro"])
		texts.append(StoryS.objective(area, 0))
		texts.append(StoryS.objective(area, BalanceS.MEGA_UNLOCK_WINS))
		texts.append_array(StoryS.mega_win_lines(area + 1))
		for wave in [2, 8, 12, 15]:
			texts.append(StoryS.defeat_line(area, wave, 15, false))
		texts.append(StoryS.defeat_line(area, 20, 20, true))
		texts.append(StoryS.defeat_line(area, 9, 15, false, 7))
	_check(
		StoryS.defeat_line(1, 9, 15, false, 7) != StoryS.defeat_line(1, 9, 15, false, 12),
		"'further than ever' only on a new best wave"
	)
	for text: String in texts:
		for line in text.split("\n"):
			_check(line.length() <= 44, "story line fits the screen: '%s'" % line)


func _test_town_art() -> void:
	# The isometric mapping goes there and back.
	for c: Vector2 in [Vector2.ZERO, Vector2(3, 7), Vector2(23.5, 0.25), Vector2(11.5, 15.5)]:
		var back := TownIsoS.art_to_cell(TownIsoS.cell_to_art(c))
		_check(back.distance_to(c) < 0.0001, "iso round trip %s" % c)
		back = TownIsoS.surface_to_cell(TownIsoS.cell_to_surface(c))
		_check(back.distance_to(c) < 0.0001, "iso surface round trip %s" % c)
	_check(TownIsoS.cell_to_art(Vector2(1, 0)) == Vector2(16, 8), "a step along x")
	_check(TownIsoS.cell_to_art(Vector2(0, 1)) == Vector2(-16, 8), "a step along y")
	# Draw order: the Lantern (3 x 3) against a 2 x 2 on each side.
	var lantern := TownS.lantern_rect()
	var box := Rect2(0, 0, 10, 10)
	for case: Array in [
		[Vector2i(13, 12), true],
		[Vector2i(8, 17), true],
		[Vector2i(13, 15), true],
		[Vector2i(8, 12), false],
		[Vector2i(11, 11), false],
		[Vector2i(7, 15), false],
	]:
		var foot := TownS.footprint(case[0])
		var order: Array = TownIsoS.draw_order([lantern, foot], [box, box])
		var lantern_first: bool = order[0] == 0
		_check(lantern_first == case[1], "draw order: Lantern vs %s" % case[0])
	var three: Array = TownIsoS.draw_order(
		[TownS.footprint(Vector2i(0, 5)), TownS.footprint(Vector2i(3, 0)), lantern], [box, box, box]
	)
	_check(three.size() == 3 and three.has(0) and three.has(1) and three.has(2), "order covers all")
	# The art table has every look the view asks for, inside its textures.
	var atlas: Texture2D = load("res://assets/town/town_atlas.png")
	var bloom: Texture2D = load("res://assets/town/town_bloom.png")
	var keys := ["foundation"]
	for b: Dictionary in TownS.BUILDINGS:
		_check(TownArtS.FACES.has(b["id"]), "%s has a facing" % b["id"])
		for tier in 3:
			for turn in TownS.TURNS:
				keys.append("%s_%d_%d" % [b["id"], tier + 1, turn])
	for look in 5:
		keys.append("lantern_%d" % (look + 1))
	# Decorations: every statue look and turn, every ornament and flag in
	# each way it may face, and the flag names match the flag sprites.
	for m: Dictionary in DecorS.MONUMENTS:
		_check(TownArtS.FACES.has(m["id"]), "%s has a facing" % m["id"])
		for lvl in range(1, DecorS.MONUMENT_MAX + 1):
			for turn in TownS.TURNS:
				var k := "%s_%d_%d" % [m["id"], DecorS.monument_look(lvl), turn]
				if not keys.has(k):
					keys.append(k)
	for o: Dictionary in DecorS.ORNAMENTS:
		for turn: int in o["turns"]:
			if o["id"] == "flag":
				for code: String in TownArtS.FLAG_NAMES:
					keys.append(DecorS.ornament_key("flag", code, turn))
			else:
				keys.append(DecorS.ornament_key(o["id"], "", turn))
	var flag_sprites := {}
	for key: String in TownArtS.PIECES:
		if key.begins_with("flag_"):
			flag_sprites[key.trim_prefix("flag_").rsplit("_", true, 1)[0]] = true
	_check(flag_sprites.size() == TownArtS.FLAG_NAMES.size(), "a sprite for every named flag")
	_check(TownArtS.FLAG_NAMES.has(DecorS.TOWN_FLAG), "the Town banner is a flag")
	var atlas_rect := Rect2i(Vector2i.ZERO, atlas.get_size())
	var bloom_rect := Rect2i(Vector2i.ZERO, bloom.get_size())
	for key: String in keys:
		_check(TownArtS.PIECES.has(key), "town art has %s" % key)
		if not TownArtS.PIECES.has(key):
			continue
		var piece: Array = TownArtS.PIECES[key]
		_check(atlas_rect.encloses(piece[0]), "%s sprite inside the atlas" % key)
		var lit: Rect2i = piece[1]
		_check(lit.size.x == 0 or atlas_rect.encloses(lit), "%s light inside the atlas" % key)
		var glow: Rect2i = piece[2]
		_check(glow.size.x == 0 or bloom_rect.encloses(glow), "%s glow inside the bloom" % key)


func _test_town() -> void:
	# Lantern caps: 3 in ring 1, +2 per ring cleared, never past 10.
	_check(TownS.lantern_cap(1) == 3 and TownS.lantern_cap(2) == 5, "Lantern caps by ring")
	_check(TownS.lantern_cap(9) == TownS.LANTERN_MAX, "Lantern cap tops out")
	_check(TownS.LANTERN_STEPS.size() == TownS.LANTERN_MAX - 1, "a step for every level")
	# The Eclipse confirm's nudge: what the next step still needs, the
	# Shards hint when Shards are short, nothing at the ring's cap.
	var lv := {"vital": 3, "power": 3, "headstart": 3, "rapid": 3, "swift": 3, "bounty": 1}
	var nudge := TownS.lantern_nudge(5, 3, lv, 3, 5000, 1)
	_check(nudge.size() == 3 and str(nudge[1]).contains("2.5K gold"), "nudge: gold to go")
	_check(str(nudge[1]).contains("2 shards") and nudge[2] == TownS.SHARDS_HINT, "nudge: shards")
	_check(TownS.lantern_nudge(7, 3, lv, 3, 0, 0).is_empty(), "nudge: none at the ring's cap")
	lv["bounty"] = 4
	nudge = TownS.lantern_nudge(5, 3, lv, 3, 9000, 5)
	_check(nudge.size() == 2 and str(nudge[1]).begins_with("Ready"), "nudge: ready to raise")
	# Ring 6 on: the Lantern asks only for gold and building levels, so a
	# hero who cleared ring 5 early can always catch up. Rings 1-5 ask the
	# full step.
	_check(not TownS.catch_up_ring(5) and TownS.catch_up_ring(6), "ring 6 is for catching up")
	for lantern in range(1, TownS.LANTERN_MAX):
		var full: Dictionary = TownS.LANTERN_STEPS[lantern - 1]
		_check(TownS.next_step(lantern, 5) == full, "ring 5 asks the full step %d" % lantern)
		var open := TownS.next_step(lantern, 6)
		_check(open["gold"] == full["gold"] and open["shards"] == 0, "ring 6 step costs only gold")
		var asked: Array = full["needs"].map(TownS.need_text)
		asked.erase("Beat this ring's Warden")
		_check(open["needs"].map(TownS.need_text) == asked, "ring 6 keeps the building needs")
	_check(TownS.next_step(TownS.LANTERN_MAX, 6).is_empty(), "no step past the top")
	for b: Dictionary in TownS.BUILDINGS:
		lv[b["id"]] = 9
	_check(TownS.lantern_blocker(9, 5, lv, 0, 30000, 6).contains("Warden"), "ring 5 needs a win")
	_check(TownS.lantern_blocker(9, 6, lv, 0, 30000, 0) == "", "ring 6 needs no win or shards")
	nudge = TownS.lantern_nudge(9, 6, lv, 0, 10000, 0)
	_check(nudge.size() == 2 and str(nudge[1]) == "To go: 20.0K gold", "ring 6 nudge: %s" % [nudge])
	# Every building maps to a permanent upgrade, and every Lantern step can
	# be met with what the level before it allows (buildings unlocked, levels
	# within their caps). Ring 1 steps cost no Shards.
	for b: Dictionary in TownS.BUILDINGS:
		_check(not TownS.upgrade_def(b["id"]).is_empty(), "building %s has an upgrade" % b["id"])
	for i in TownS.LANTERN_STEPS.size():
		var from := i + 1
		var step: Dictionary = TownS.LANTERN_STEPS[i]
		var best := {}
		for b: Dictionary in TownS.BUILDINGS:
			if TownS.unlocked(b["id"], from):
				best[b["id"]] = TownS.building_cap(b["id"], from)
		for need: Array in step["needs"]:
			_check(
				TownS.need_met(need, best, 99), "Lantern %d->%d need %s" % [from, from + 1, need]
			)
			_check(TownS.need_text(need) != "?", "need text for %s" % [need])
		if from + 1 <= TownS.lantern_cap(1):
			_check(int(step["shards"]) == 0, "ring 1 Lantern steps cost no shards")
		if i > 0:
			_check(
				int(step["gold"]) > int(TownS.LANTERN_STEPS[i - 1]["gold"]), "Lantern costs rise"
			)

	# Placement: in bounds, clear of the Lantern and of other buildings.
	var town := TownS.empty()
	_check(not TownS.place(town, "vital", TownS.LANTERN_AT), "cannot build on the Lantern")
	_check(not TownS.place(town, "vital", Vector2i(23, 0)), "cannot build off the grid")
	_check(TownS.place(town, "vital", Vector2i(2, 2)), "place the Hearth")
	_check(not TownS.place(town, "power", Vector2i(3, 3)), "buildings cannot overlap")
	_check(TownS.place(town, "power", Vector2i(4, 2)), "a neighbour fits")
	_check(TownS.place(town, "vital", Vector2i(6, 8)), "moving a building")
	_check(TownS.cell_of(town, "vital") == Vector2i(6, 8), "moved, not duplicated")
	_check(town["placed"].size() == 2, "two buildings placed")
	_check(not TownS.place(town, "nope", Vector2i(0, 0)), "unknown ids are refused")
	# Facing: four quarter turns, kept through a move, healed in a save.
	_check(TownS.turn_of(town, "vital") == 0, "a new building faces its own way")
	_check(TownS.set_turn(town, "vital", 5) and TownS.turn_of(town, "vital") == 1, "turns wrap")
	_check(not TownS.set_turn(town, "bounty", 1), "an unplaced building cannot turn")
	TownS.place(town, "vital", Vector2i(10, 2))
	_check(TownS.turn_of(town, "vital") == 1, "a move keeps the facing")
	var turned := {
		"placed":
		[
			{"id": "vital", "x": 2, "y": 2, "turn": 2.0},
			{"id": "power", "x": 6, "y": 2, "turn": -1},
			{"id": "rapid", "x": 10, "y": 2, "turn": "west"},
		]
	}
	var kept := TownS.validate(turned, {"vital": 1, "power": 1, "rapid": 1})
	_check(TownS.turn_of(kept, "vital") == 2, "a saved facing is kept")
	_check(TownS.turn_of(kept, "power") == 3, "a negative facing wraps")
	_check(TownS.turn_of(kept, "rapid") == 0, "a broken facing heals to 0")

	# Old saves and broken layouts heal: upgrades stand up as buildings, the
	# Lantern rises to cover their levels, overlaps and junk are re-placed.
	var healed := TownS.validate(null, {"vital": 4, "bounty": 1})
	_check(
		TownS.is_placed(healed, "vital") and TownS.is_placed(healed, "bounty"), "old save placed"
	)
	_check(not TownS.is_placed(healed, "power"), "level 0 buildings are not placed")
	_check(int(healed["lantern"]) == 4, "Lantern covers old levels (%d)" % healed["lantern"])
	var broken := {
		"lantern": 99,
		"placed":
		[
			{"id": "vital", "x": 2, "y": 2},
			{"id": "power", "x": 2, "y": 3},
			{"id": "vital", "x": 8, "y": 8},
			{"id": "junk", "x": 0, "y": 0},
			"not a dict",
			{"id": "rapid", "x": 30, "y": 40},
		],
	}
	healed = TownS.validate(broken, {"power": 1, "rapid": 2})
	_check(int(healed["lantern"]) == TownS.LANTERN_MAX, "Lantern clamped")
	_check(TownS.cell_of(healed, "vital") == Vector2i(2, 2), "first good spot kept")
	_check(TownS.cell_of(healed, "power") != Vector2i(2, 3), "overlap re-placed")
	_check(TownS.is_placed(healed, "rapid"), "out-of-bounds re-placed")
	var ids := {}
	var clear := true
	for p: Dictionary in healed["placed"]:
		ids[p["id"]] = int(ids.get(p["id"], 0)) + 1
		if not TownS.fits(healed, p["id"], Vector2i(p["x"], p["y"])):
			clear = false
	_check(ids.get("vital") == 1 and not ids.has("junk") and clear, "healed layout is clean")
	# Nulls and text from a corrupted save never throw (int(null) would).
	var nulls := {"lantern": null, "placed": [{"id": "vital", "x": null, "y": "2"}]}
	healed = TownS.validate(nulls, {"vital": null, "power": 2})
	_check(int(healed["lantern"]) == 2, "null Lantern falls back (%s)" % healed["lantern"])
	_check(TownS.is_placed(healed, "power"), "null fields still heal")
	var full := TownS.empty()
	for b: Dictionary in TownS.BUILDINGS:
		var spot := TownS.free_spot(full, b["id"])
		_check(spot.x >= 0 and TownS.place(full, b["id"], spot), "free spot for %s" % b["id"])

	# Meta: Lantern-capped upgrades, raising the Lantern, the ring clear.
	var path := "user://smoke_town_save.json"
	var m = MetaS.new()
	m.save_path = path
	m.gold = 100000
	_check(not m.buy_upgrade("rapid"), "Gunsmith locked at Lantern 1")
	_check(m.buy_upgrade("vital"), "Hearth level 1")
	_check(TownS.is_placed(m.town, "vital"), "upgrading stands the building up")
	_check(not m.buy_upgrade("vital"), "Lantern 1 caps buildings at level 1")
	_check(m.lantern_blocker().begins_with("Needs: Forge"), "Lantern names what it needs")
	_check(m.buy_upgrade("power") and m.raise_lantern(), "Lantern to 2")
	var first_two: int = (
		BalanceS.meta_cost(TownS.upgrade_def("vital"), 0)
		+ BalanceS.meta_cost(TownS.upgrade_def("power"), 0)
		+ int(TownS.LANTERN_STEPS[0]["gold"])
	)
	_check(m.lantern_level() == 2 and m.gold == 100000 - first_two, "Lantern paid in gold")
	_check(m.buy_upgrade("vital") and m.buy_upgrade("power"), "level 2 allowed at Lantern 2")
	_check(m.raise_lantern() and m.lantern_level() == 3, "Lantern to 3")
	_check(m.lantern_blocker().begins_with("Clear this ring"), "ring 1 caps the Lantern at 3")
	m.area = 2
	_check(m.lantern_blocker().contains("Orb Cellar"), "next need named in ring 2")
	_check(m.place_building("headstart", Vector2i(1, 1)), "place the Orb Cellar")
	_check(not m.place_building("swift", Vector2i(5, 1)), "Scout Lodge locked until Lantern 4")
	# Ring 6, below the top Lantern, with no win and no Shards: gold is enough.
	m.area = 6
	m.town["lantern"] = 9
	m.upgrade_levels = lv
	m.gold = 30500
	_check(m.materials == 0 and m.area_wins == 0, "a ring starts with no Shards and no wins")
	_check(m.raise_lantern() and m.lantern_level() == 10, "ring 6 raises the Lantern for gold")
	_check(m.gold == 500 and m.materials == 0, "and takes only gold")
	m.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_meta() -> void:
	var path := "user://smoke_test_save.json"
	var m = MetaS.new()
	m.save_path = path
	m.gold = 1000
	m.materials = 10
	_check(m.buy_upgrade("vital"), "can buy vitality")
	var hearth: int = BalanceS.meta_cost(BalanceS.META_UPGRADES[0], 0)
	_check(m.gold == 1000 - hearth, "gold deducted (%d)" % m.gold)
	_check(m.upgrade_level("vital") == 1, "level recorded")
	_check(m.buy_unlock("mystery"), "can buy unlock")
	_check(m.materials == 7, "materials deducted")
	_check(not m.buy_unlock("mystery"), "cannot re-buy unlock")
	_check(not m.character_available("blitz"), "blitz locked by default")
	m.unlocks["char_blitz"] = true
	_check(m.character_available("blitz"), "blitz unlocks via material unlock")
	m.record_run(9, false)
	m.save()

	var m2 = MetaS.new()
	m2.save_path = path
	m2.load_save()
	_check(m2.gold == 1000 - hearth, "save roundtrip: gold")
	_check(m2.upgrade_level("vital") == 1, "save roundtrip: upgrade level")
	_check(m2.has_unlock("mystery"), "save roundtrip: unlock")
	_check(m2.best_wave == 9, "save roundtrip: best wave")

	_check(TownS.is_placed(m2.town, "vital"), "save roundtrip: an upgraded building stands")
	m2.wipe()
	_check(m2.gold == 0 and m2.upgrade_levels.is_empty(), "wipe clears state")
	_check(m2.town["placed"].is_empty() and m2.lantern_level() == 1, "wipe clears the Town")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.free()
	m2.free()
