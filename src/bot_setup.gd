extends RefCounted
## The autoplay bot's command-line flags (main.gd lists them): the profile a
## verification run starts from. `main` is the root node.

const BalanceS := preload("res://src/balance.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const GearS := preload("res://src/gear.gd")


static func apply(main, args: Array) -> bool:
	## False (and quitting) on a bad flag.
	# A verification run must never spend or award the player's save. A
	# career (--career=<file>) plays on its own save, kept between runs.
	var path := ""
	for arg: String in args:
		path = arg.trim_prefix("--career=") if arg.begins_with("--career=") else path
	var fresh := path == "" or not FileAccess.file_exists(path)
	Meta.save_path = path if path != "" else "user://orbfall_autoplay.json"
	if fresh:
		Meta.run_log = []
		Meta.wipe()
	else:
		Meta.load_save()
	for arg: String in args:
		if arg.begins_with("--shop="):
			main.shop_policy = arg.trim_prefix("--shop=")
			if main.shop_policy not in ["greedy", "careless", "expert", "none"]:
				# A typo must not silently run a different balance check.
				push_error(
					"Unknown --shop=%s (use greedy, careless, expert or none)" % main.shop_policy
				)
				main.get_tree().quit(2)
				return false
		if arg.begins_with("--reaction="):
			main.bot_reaction = maxf(0.0, float(arg.trim_prefix("--reaction=")))
		if arg.begins_with("--aim="):
			main.bot_aim = arg.trim_prefix("--aim=")
		if arg.begins_with("--items="):
			main.bot_items = Array(arg.trim_prefix("--items=").split(",", false))
		if arg.begins_with("--take="):
			for entry in arg.trim_prefix("--take=").split(",", false):
				var parts: PackedStringArray = entry.split("@")
				main.bot_takes.append([parts[0], int(parts[1]) if parts.size() > 1 else 1])
		if arg.begins_with("--threats="):
			main.bot_threats = maxi(0, int(arg.trim_prefix("--threats=")))
		if arg.begins_with("--seed="):
			main.bot_seed = int(arg.trim_prefix("--seed="))
			main._rng.seed = main.bot_seed
			# The biome order shuffles with the global generator.
			seed(main.bot_seed)
		if path != "":
			continue
		if arg.begins_with("--area="):
			Meta.area = maxi(1, int(arg.trim_prefix("--area=")))
		if arg == "--mega":
			main.autoplay_mega = true
			Meta.area_wins = BalanceS.MEGA_UNLOCK_WINS
		if arg.begins_with("--dawn="):
			Meta.dawnlight = maxi(0, int(arg.trim_prefix("--dawn=")))
		if arg.begins_with("--meta="):
			# Simulate a profile that has played a few runs already.
			var level := int(arg.trim_prefix("--meta="))
			for def: Dictionary in BalanceS.META_UPGRADES:
				Meta.upgrade_levels[def["id"]] = clampi(level, 0, int(def["max"]))
		if arg.begins_with("--town="):
			# A Town with the Lantern at N and every building it allows
			# at its cap (what a player at that Lantern level can have).
			var lantern := clampi(int(arg.trim_prefix("--town=")), 1, TownS.LANTERN_MAX)
			Meta.town = TownS.empty()
			Meta.town["lantern"] = lantern
			for b: Dictionary in TownS.BUILDINGS:
				if TownS.unlocked(b["id"], lantern):
					Meta.upgrade_levels[b["id"]] = TownS.building_cap(b["id"], lantern)
			# And every statue it opens, at the Lantern's level (its cap),
			# or at --statues=N (what a player at a normal pace has).
			var statue_lvl := DecorS.MONUMENT_MAX
			for other: String in args:
				if other.begins_with("--statues="):
					statue_lvl = clampi(int(other.trim_prefix("--statues=")), 0, statue_lvl)
			if "--no-statues" in args:
				statue_lvl = 0
			for m: Dictionary in DecorS.MONUMENTS:
				var lvl := mini(statue_lvl, lantern)
				if TownS.unlocked(m["id"], lantern) and lvl > 0:
					Meta.town["monuments"][m["id"]] = lvl
		if arg.begins_with("--hero="):
			var id := arg.trim_prefix("--hero=")
			if id in BalanceS.CHARACTERS:
				Meta.selected_character = id
	if path != "":
		main.career = load("res://tools/career_bot.gd").new()
		if not main.career.begin(args, fresh):
			main.get_tree().quit(2)
			return false
		main.autoplay_mega = main.career.mega
	elif not _gear(main, args):
		return false
	for arg: String in args:
		if path == "" and arg.begins_with("--level="):
			var lvl := clampi(int(arg.trim_prefix("--level=")), 0, BalanceS.HERO_NIGHT_MAX)
			Meta.hero_levels[Meta.selected_character] = lvl
	return true


static func _gear(main, args: Array) -> bool:
	## The bot hero's gear. By default its two starter pieces (signature
	## weapon and armor at the ring's star), as a player has. --gear=N gives
	## a full set at N stars, uncapped by the Forge; --set=<id> picks the
	## set. Returns false (and quits) on a bad flag.
	var hero := Meta.selected_character
	var stars := -1
	var set_id := GearS.signature(hero)
	for arg: String in args:
		if arg.begins_with("--gear="):
			stars = clampi(int(arg.trim_prefix("--gear=")), 0, GearS.STAR_MAX)
		if arg.begins_with("--set="):
			set_id = arg.trim_prefix("--set=")
			stars = maxi(stars, 1)
	if GearS.set_def(set_id).get("hero", "") != hero:
		push_error("Unknown --set=%s for %s" % [set_id, hero])
		main.get_tree().quit(2)
		return false
	Meta.gear = []
	Meta.loadouts = {hero: {}}
	var pieces := 2
	if stars < 0:
		stars = mini(Meta.area, GearS.STAR_MAX)
	else:
		pieces = 4 if stars > 0 else 0
		# The stars go into the run as they are: raising the Forge to allow
		# them would add its damage too (Fable).
		main.bot_gear_uncapped = true
	for i in pieces:
		var uid: int = Meta.add_gear("%s_%d" % [set_id, i + 1], stars, false)
		Meta.loadouts[hero][GearS.SLOTS[i]] = uid
	return true
