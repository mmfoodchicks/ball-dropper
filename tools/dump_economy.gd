extends SceneTree
## Writes the game's meta prices to JSON for the career model
## (docs/PHASE_F_PLAN.md, F2b), so the model reads the same numbers as the
## game and never drifts from it.
##
##   godot --headless --path . --script res://tools/dump_economy.gd -- OUT.json

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const GearS := preload("res://src/gear.gd")
const ThreatsS := preload("res://src/threats.gd")


func _init() -> void:
	var out_path := "economy.json"
	for arg: String in OS.get_cmdline_user_args():
		out_path = arg
	var hero_costs: Array = []
	for lvl in BalanceS.HERO_LEVEL_MAX:
		hero_costs.append(BalanceS.hero_level_cost(lvl))
	var night_costs: Array = []
	for lvl in range(BalanceS.HERO_LEVEL_MAX, BalanceS.HERO_NIGHT_MAX):
		night_costs.append(BalanceS.hero_level_cost(lvl))
	var lantern_caps: Array = []
	for area in range(1, 8):
		lantern_caps.append(TownS.lantern_cap(area))
	var area_gold: Array = []
	var catch_up: Array = []
	for area in range(1, 8):
		area_gold.append(BalanceS.area_gold_mult(area))
		catch_up.append(TownS.catch_up_ring(area))
	var data := {
		"buildings": TownS.BUILDINGS,
		"upgrades": BalanceS.META_UPGRADES,
		"lantern_steps": TownS.LANTERN_STEPS,
		"lantern_max": TownS.LANTERN_MAX,
		"lantern_caps": lantern_caps,
		"catch_up_rings": catch_up,
		"monuments": DecorS.MONUMENTS,
		"monument_raise": DecorS.MONUMENT_RAISE,
		"monument_max": DecorS.MONUMENT_MAX,
		"ornaments": DecorS.ORNAMENTS,
		"ornament_growth": DecorS.ORNAMENT_GROWTH,
		"glow_copies": DecorS.GLOW_COPIES,
		"glow_gold": DecorS.GLOW_GOLD,
		"glow_per_lantern": DecorS.GLOW_PER_LANTERN,
		"hero_level_costs": hero_costs,
		"hero_night_costs": night_costs,
		"hero_night_ring": BalanceS.AREA_LATE_RING,
		"hero_night_power": BalanceS.HERO_NIGHT_POWER,
		"hero_level_hp": BalanceS.HERO_LEVEL_HP,
		"hero_level_dmg": BalanceS.HERO_LEVEL_DMG,
		"merge_cost": GearS.MERGE_COST,
		"forge_per_star": GearS.FORGE_PER_STAR,
		"star_max": GearS.STAR_MAX,
		"unlocks": BalanceS.META_UNLOCKS,
		"mega_unlock_wins": BalanceS.MEGA_UNLOCK_WINS,
		"area_gold_mult": area_gold,
		"loss_pay":
		{
			"per_wave": BalanceS.GOLD_PER_WAVE,
			"root_early": BalanceS.GOLD_ROOT_EARLY,
			"root": BalanceS.GOLD_ROOT_LOSS,
			"full_waves": BalanceS.GOLD_FULL_WAVES,
			"boss_hurt": BalanceS.GOLD_BOSS_HURT,
		},
		"found": _found(),
	}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	print("ECONOMY: wrote %s" % out_path)
	quit(0)


func _found() -> Dictionary:
	## What a run finds besides its own gold (docs/THREATS_PLAN.md).
	return {
		"sieves":
		{
			"normal": BalanceS.dropper_waves(BalanceS.WAVE_COUNT),
			"mega": BalanceS.dropper_waves(BalanceS.MEGA_WAVE_COUNT),
		},
		"treasure_chance": ThreatsS.TREASURE_CHANCE,
		"treasure_gold": ThreatsS.TREASURE_GOLD,
		"treasure_shard": ThreatsS.TREASURE_SHARD,
		"thief_ring": ThreatsS.RING_ENEMIES,
		"thief_chance": ThreatsS.THIEF_CHANCE,
		"night_ring": ThreatsS.RING_NIGHT,
		"corrupt_chance": ThreatsS.CORRUPT_CHANCE,
		"corrupt_from": ThreatsS.CORRUPT_FROM_WAVE,
		"caches": ThreatsS.CACHES,
		"cache_shards": ThreatsS.CACHE_SHARDS,
		"cache_star": ThreatsS.CACHE_STAR,
		"win_shards": ThreatsS.NIGHT_WIN_SHARDS,
		"win_star": ThreatsS.NIGHT_WIN_STAR,
	}
