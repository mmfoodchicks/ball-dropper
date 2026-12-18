extends Node
## Root orchestrator. Owns the GDD core loop as a state machine:
##   title -> combat (wave) -> upgrade shop -> combat (next wave) ...
##         waves 5/10: combat -> dropper -> upgrade shop -> combat ...
##         -> boss (wave 15) -> victory/defeat -> meta -> title
## The upgrade shop sells upgrades for balls; each purchase raises the next
## price (Balance.upgrade_cost), so the bank is spent instead of hoarded.
##
## Command-line flags (after "--") for headless verification:
##   --autoplay      bot plays the run (kite + auto-aim + auto menus)
##   --god           hero ignores damage (loop verification, not balance)
##   --turbo         steps the sim 8x per frame
##   --quit-on-end   print AUTOPLAY_RESULT json and quit when the run ends
##   --shop=none     autoplay buys no upgrades (balance check: should lose)
##   --career=FILE   one run of a career on its own save (tools/career_bot.gd)
##   --meta=N        autoplay starts with every permanent upgrade at level N
##   --town=N        a Town with the Lantern at N, every building and statue
##                   it opens at its cap (--statues=N sets the statues to
##                   level N instead; --no-statues leaves them out)
##   --reaction=S    bot re-decides movement every S seconds (human-like)
##   --aim=P         the bot's Sieve player: careless, average (default) or
##                   skilled (src/dropper/sieve_bot.gd)
##   --area=N        autoplay starts in campaign area N
##   --mega          autoplay plays the 20-wave mega run (unlocks it)
##   --gear=N        the hero's signature set, all four pieces at N stars,
##                   not capped by the Forge (--set=<id> picks another of
##                   its sets; --gear=0 none).
##                   Without it the hero has its two starter pieces.
##   --level=N       the hero starts at hero level N (default 0)
##   --items=a,b     the run starts owning these items (for measuring one)
##   --take=id@N,..  the bot takes these items at the Nth shop (pacts free)
##   --seed=N        set seeds, for paired runs (same seed, same block 1)
##   --old-title     show the pre-redesign title screen instead of the menu
##
## Screen fit (docs/MENU_PLAN.md): the window uses the EXPAND aspect. The
## menu fills the whole screen; gameplay (world, HUD, joysticks) sits in a
## centred 480x854 frame, and themed bands cover everything outside it.

const BalanceS := preload("res://src/balance.gd")
const RunStateS := preload("res://src/run_state.gd")
const UpgradePoolS := preload("res://src/upgrades.gd")
const StoryS := preload("res://src/story.gd")
const TownS := preload("res://src/town.gd")
const DecorS := preload("res://src/town_decor.gd")
const ArenaS := preload("res://src/combat/arena.gd")
const DropperS := preload("res://src/dropper/dropper.gd")
const HudS := preload("res://src/ui/hud.gd")
const ScreensS := preload("res://src/ui/screens.gd")
const JoystickS := preload("res://src/ui/joystick.gd")
const MainMenuS := preload("res://src/ui/menu/main_menu.gd")
const GearS := preload("res://src/gear.gd")

const TURBO_STEPS := 8

var run = null
var arena = null
var dropper = null
## Waves get the fight music; everything else the calm loop (Sfx).
var state := "title":
	set(value):
		state = value
		Sfx.set_fight(value == "combat")

var hud = null
var screens = null
var joy_move = null
var joy_aim = null
var menu = null
## The 480x854 gameplay frame in viewport units (see ScreenFit).
var frame := Rect2(Vector2.ZERO, ScreenFit.DESIGN)
## Show the old title screen instead of the new menu (--old-title, or set
## before the node enters the tree; the playtest's legacy cases use it).
var old_title := false

var _world: Node2D
var _game_ui: CanvasLayer
var _bands: Backdrop

var autoplay := false
var god_mode := false
var turbo := false
var quit_on_end := false
var current_offer: Array = []
## Autoplay shop behavior: "greedy" buys while affordable, "none" never buys.
var shop_policy := "greedy"
## Autoplay bot reaction time in seconds; 0 = frame-perfect.
var bot_reaction := 0.0
## Autoplay bot's Sieve aim: "best" or "random".
var bot_aim := "average"
## Autoplay plays the mega run instead of a normal run.
var autoplay_mega := false
## The career bot (tools/career_bot.gd) when playing a career, else null.
var career: RefCounted = null
## --items: items the run starts owning (verification only).
var bot_items: Array = []
## --take: items the bot takes and at which shop, as [id, shop] pairs
## (verification only).
var bot_takes: Array = []
var _shops := 0
## --seed: seeds every arena and board from one stream (0: random).
var bot_seed := 0

## Gear found at the end of the last run (for the result screen and bot).
var new_gear: Array = []
## --gear=N: the bot's stars go into runs uncapped by the Forge.
var bot_gear_uncapped := false

var _rng := RandomNumberGenerator.new()
var _auto_t := 0.0
var _elapsed := 0.0
## When the run started (wall clock, for the run log).
var _run_started_ms := 0
## Unix time the run started, and each Sieve's × this run, for the run log.
var _run_started_unix := 0
var _sieve_mults: Array = []
## Boss health left (fraction) and fight time when the hero fell, for the
## bot's summary; -1 when no boss was up.
var _boss_left := -1.0
var _boss_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	# Flags after "--" land in get_cmdline_user_args(), not get_cmdline_args().
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	autoplay = "--autoplay" in args
	if autoplay:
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
		for arg in args:
			if arg.begins_with("--shop="):
				shop_policy = arg.trim_prefix("--shop=")
				if shop_policy not in ["greedy", "careless", "expert", "none"]:
					# A typo must not silently run a different balance check.
					push_error(
						"Unknown --shop=%s (use greedy, careless, expert or none)" % shop_policy
					)
					get_tree().quit(2)
					return
			if arg.begins_with("--reaction="):
				bot_reaction = maxf(0.0, float(arg.trim_prefix("--reaction=")))
			if arg.begins_with("--aim="):
				bot_aim = arg.trim_prefix("--aim=")
			if arg.begins_with("--items="):
				bot_items = Array(arg.trim_prefix("--items=").split(",", false))
			if arg.begins_with("--take="):
				for entry in arg.trim_prefix("--take=").split(",", false):
					var parts: PackedStringArray = entry.split("@")
					bot_takes.append([parts[0], int(parts[1]) if parts.size() > 1 else 1])
			if arg.begins_with("--seed="):
				bot_seed = int(arg.trim_prefix("--seed="))
				_rng.seed = bot_seed
				# The biome order shuffles with the global generator.
				seed(bot_seed)
			if path != "":
				continue
			if arg.begins_with("--area="):
				Meta.area = maxi(1, int(arg.trim_prefix("--area=")))
			if arg == "--mega":
				autoplay_mega = true
				Meta.area_wins = BalanceS.MEGA_UNLOCK_WINS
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
			career = load("res://tools/career_bot.gd").new()
			if not career.begin(args, fresh):
				get_tree().quit(2)
				return
			autoplay_mega = career.mega
		elif not _bot_gear(args):
			return
		for arg: String in args:
			if path == "" and arg.begins_with("--level="):
				var lvl := clampi(int(arg.trim_prefix("--level=")), 0, BalanceS.HERO_LEVEL_MAX)
				Meta.hero_levels[Meta.selected_character] = lvl
	Meta.town = TownS.validate(Meta.town, Meta.upgrade_levels)
	god_mode = "--god" in args
	turbo = "--turbo" in args
	quit_on_end = "--quit-on-end" in args
	old_title = old_title or "--old-title" in args
	if DisplayServer.get_name() == "headless" and get_window().size.x < 200:
		# Headless windows start at 64x64; give layout a real phone shape.
		get_window().size = Vector2i(ScreenFit.DESIGN)

	_world = Node2D.new()
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)

	# Themed bands above the world, below the HUD: under EXPAND nothing else
	# hides what the world draws outside the gameplay frame.
	var bands_layer := CanvasLayer.new()
	bands_layer.layer = 5
	add_child(bands_layer)
	_bands = Backdrop.new()
	_bands.embers = false
	_bands.visible = false
	bands_layer.add_child(_bands)

	# main stays ALWAYS so the pause overlay keeps working, but everything
	# gameplay-facing must explicitly be PAUSABLE or it would inherit ALWAYS
	# and keep simulating while paused.
	var ui := CanvasLayer.new()
	ui.name = "GameUI"
	ui.layer = 10
	ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(ui)
	_game_ui = ui

	joy_move = JoystickS.new()
	joy_move.role = "move"
	ui.add_child(joy_move)
	joy_aim = JoystickS.new()
	joy_aim.role = "aim"
	ui.add_child(joy_aim)
	joy_move.partner = joy_aim
	joy_aim.partner = joy_move

	hud = HudS.new()
	var menu_theme := Theme.new()
	menu_theme.default_font = preload("res://assets/font/DMSans_700Bold.ttf")
	hud.theme = menu_theme
	ui.add_child(hud)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.drop_pressed.connect(_on_drop_pressed)

	var menu_layer := CanvasLayer.new()
	menu_layer.name = "MenuLayer"
	menu_layer.layer = 11
	add_child(menu_layer)
	menu = MainMenuS.new()
	menu.visible = false
	menu_layer.add_child(menu)
	menu.start_requested.connect(start_run)

	# In-run overlays (shop, results, pause) cover the whole screen.
	var overlay := CanvasLayer.new()
	overlay.name = "Overlays"
	overlay.layer = 12
	add_child(overlay)
	screens = ScreensS.new()
	screens.theme = menu_theme
	overlay.add_child(screens)
	screens.start_requested.connect(start_run)
	screens.upgrade_chosen.connect(_on_upgrade_chosen)
	screens.reroll_requested.connect(_on_reroll)
	screens.shop_continue.connect(_on_shop_next_pressed)
	screens.result_continue.connect(_on_result_continue)
	screens.gameover_retry.connect(_on_gameover_retry)
	screens.gameover_menu.connect(_go_title)
	screens.victory_menu.connect(_go_title)
	screens.resume_pressed.connect(_on_resume)
	screens.quit_pressed.connect(_on_abandon)

	get_viewport().size_changed.connect(_layout)
	_layout()
	# Android can report the cutout insets late, with no resize to follow.
	for delay: float in [0.1, 0.6]:
		get_tree().create_timer(delay).timeout.connect(_layout)
	_set_joysticks(false)
	_go_title()


func _bot_gear(args: Array) -> bool:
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
		get_tree().quit(2)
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
		bot_gear_uncapped = true
	for i in pieces:
		var uid: int = Meta.add_gear("%s_%d" % [set_id, i + 1], stars, false)
		Meta.loadouts[hero][GearS.SLOTS[i]] = uid
	return true


func _layout() -> void:
	## Place the gameplay frame and the menu for the current screen shape.
	var view := ScreenFit.view_size(get_viewport())
	var insets := ScreenFit.safe_insets(get_viewport())
	frame = ScreenFit.game_frame(view, insets)
	_world.position = frame.position
	_game_ui.offset = frame.position
	for c: Control in [hud, joy_move, joy_aim]:
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = Vector2.ZERO
		c.size = ScreenFit.DESIGN
	# With no spare height (a 480x854 screen with a notch) the frame cannot
	# dodge the insets, so the HUD moves its own bars clear of them.
	hud.set_insets(
		maxf(0.0, insets.position.y - frame.position.y),
		maxf(0.0, frame.end.y - (view.y - insets.size.y))
	)
	_bands.frame_hole = frame
	_bands.queue_redraw()
	# DROP moves with the insets, which Android can report late.
	if dropper != null:
		dropper.aim_block = hud.drop_button_rect()
	menu.set_insets(insets)


func _go_title() -> void:
	state = "title"
	hud.set_mode("hidden")
	_set_joysticks(false)
	_bands.visible = false
	Sfx.set_in_run(false)
	if old_title:
		screens.show_title()
		return
	screens.hide_all()
	menu.visible = true
	menu.open("play")


func _set_joysticks(shown: bool) -> void:
	joy_move.visible = shown
	joy_aim.visible = shown
	joy_move.reset()
	joy_aim.reset()


# ---------------------------------------------------------------- run flow


func start_run(character_id: String, mega := false) -> void:
	_shops = 0
	run = RunStateS.build(
		character_id,
		Meta.snapshot_levels(),
		Meta.snapshot_unlocks(),
		Meta.snapshot_monuments(),
		Meta.equipped(character_id) if bot_gear_uncapped else Meta.snapshot_gear(character_id),
		Meta.hero_level(character_id)
	)
	run.glow_bonus = Meta.glow_bonus()
	run.set_campaign(Meta.area, mega and Meta.mega_unlocked())
	run.autoplay = autoplay
	run.bot_reaction = bot_reaction
	run.bot_aim = bot_aim
	for id: String in bot_items:
		UpgradePoolS.grant(run, id)
	_elapsed = 0.0
	_run_started_ms = Time.get_ticks_msec()
	_run_started_unix = int(Time.get_unix_time_from_system())
	_sieve_mults = []
	menu.visible = false
	_bands.visible = true
	Sfx.set_in_run(true)
	_enter_combat(1)


func _enter_combat(wave: int) -> void:
	state = "combat"
	run.wave = wave
	if autoplay:
		print(
			(
				"AUTOPLAY: wave %d (balls %d, hp %d, upgrades %s)"
				% [wave, run.balls, int(run.hp), run.picked_upgrades]
			)
		)
	screens.hide_all()
	arena = ArenaS.new()
	arena.run = run
	if bot_seed != 0:
		arena.fixed_seed = _rng.randi() | 1
	arena.joy_move = joy_move
	arena.joy_aim = joy_aim
	arena.external_stepping = turbo
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	_world.add_child(arena)
	arena.hero.god = god_mode
	arena.shop_ready.connect(_on_shop_ready)
	arena.dropper_ready.connect(_on_dropper_ready)
	arena.boss_defeated.connect(_on_boss_defeated)
	arena.hero_down.connect(_on_hero_down)
	hud.run = run
	hud.arena = arena
	hud.set_mode("combat")
	_set_joysticks(not autoplay)


func _on_dropper_ready(_wave: int) -> void:
	_free_arena()
	# Ball Bank pays on the balls kept back since the last Sieve; Bruise
	# Jar's balls join this throw.
	var interest: int = run.bank_interest()
	var jarred: int = run.empty_jar()
	var kept: Array = run.keep_pacts()
	if run.sieve_throw() <= 0:
		# Nothing earned since the last Sieve: there is nothing to drop, so
		# skip the board (it would only show DROP 0 and an x0.00 result).
		# Gatekeeper's Oath gates were for this board, so they go too.
		run.oath = 0
		run.pay_debt(0, 0)
		state = "result"
		_open_shop()
		return
	state = "dropper"
	_set_joysticks(false)
	dropper = DropperS.new()
	dropper.run = run
	if bot_seed != 0:
		dropper.fixed_seed = _rng.randi() | 1
	dropper.external_stepping = turbo
	dropper.process_mode = Node.PROCESS_MODE_PAUSABLE
	_world.add_child(dropper)
	dropper.finished.connect(_on_dropper_finished)
	hud.dropper = dropper
	hud.set_mode("dropper")
	dropper.aim_block = hud.drop_button_rect()
	if interest > 0:
		dropper.fx.floater(Vector2(240, 150), "BALL BANK  +%d" % interest, Color("ffda61"), 18)
	if jarred > 0:
		dropper.fx.floater(Vector2(240, 178), "BRUISE JAR  +%d" % jarred, Color("c98bd9"), 18)
	for i in kept.size():
		dropper.fx.floater(Vector2(240, 206 + 28 * i), str(kept[i]), Color("e0405a"), 18)


func _on_drop_pressed() -> void:
	if dropper != null:
		dropper.begin_drop()


func _on_dropper_finished(result: Dictionary) -> void:
	# Debt Pact: this Sieve keeps half its gain (shown on the result).
	var start := int(result["start"])
	var owed: int = run.pay_debt(start, int(result["final"]))
	if owed > 0:
		result["debt"] = owed
		result["final"] = int(result["final"]) - owed
		result["mult"] = int(result["final"]) / float(maxi(1, start))
	run.bank_sieve(start, int(result["final"]))
	_sieve_mults.append("%.2f" % float(result["mult"]))
	if autoplay:
		print(
			(
				"AUTOPLAY: dropper %d -> %d (x%.2f) board %s%s"
				% [
					int(result["start"]),
					int(result["final"]),
					float(result["mult"]),
					result["board"],
					" JACKPOT" if result["jackpot"] else "",
				]
			)
		)
	state = "result"
	hud.set_mode("hidden")
	screens.show_result(result)


func _on_result_continue() -> void:
	_free_dropper()
	_open_shop()


func _on_shop_ready(_wave: int) -> void:
	## A regular wave was cleared. The shop only opens after the Sieve (the
	## owner: a shop every wave "interrupts play too much"), so the same
	## arena goes straight on to the next wave.
	_on_shop_continue()


func _offer_size() -> int:
	## Items on show (the staple comes on top): three, four with the
	## fourth-card unlock or Extra Shelf, never more (five cards fill the
	## phone screen).
	return mini(4, (4 if Meta.has_unlock("fourth") else 3) + run.shop_extra)


func _open_shop() -> void:
	run.rerolls_this_phase = 0
	run.pact_shop = false
	_shops += 1
	var takes: Array = bot_takes if autoplay else []
	for take in takes:
		if take[1] != _shops:
			continue
		# The probes: take this item here, as a player would (an item is
		# paid for, to compare a pact with buying it instead).
		if not UpgradePoolS.is_pact(UpgradePoolS.find(take[0])):
			run.spend(run.upgrade_price())
		UpgradePoolS.apply(run, take[0])
		print("AUTOPLAY: took %s at shop %d (bank %d)" % [take[0], _shops, run.balls])
	current_offer = UpgradePoolS.roll_offer(_rng, run, _offer_size())
	# Nothing affordable: don't make the player tap through an empty shop.
	# A pact on show is free, so the shop opens for it.
	var free := current_offer.any(func(d: Dictionary) -> bool: return UpgradePoolS.is_pact(d))
	if current_offer.is_empty() or (run.balls < run.upgrade_price() and not free):
		if arena != null:
			arena.fx.floater(
				arena.hero.position + Vector2(0, -70),
				"NEXT UPGRADE  %d BALLS" % run.upgrade_price(),
				Color(0.7, 0.78, 0.95),
				14
			)
		_on_shop_continue()
		return
	state = "upgrade"
	hud.set_mode("hidden")
	_set_joysticks(false)
	_show_shop()


func _show_shop() -> void:
	screens.show_upgrades(current_offer, run, run.upgrade_price(), run.reroll_cost())


func _on_reroll() -> void:
	var cost: int = run.reroll_cost()
	if state != "upgrade" or run.balls < cost:
		return
	run.spend(cost)
	run.rerolls_this_phase += 1
	Sfx.play("reroll")
	current_offer = UpgradePoolS.roll_offer(_rng, run, _offer_size())
	_show_shop()


func _on_upgrade_chosen(upgrade_id: String) -> void:
	## Buy one upgrade. The shop stays open: keep buying while affordable.
	if state != "upgrade":
		return
	var index := -1
	for i in current_offer.size():
		if str(current_offer[i]["id"]) == upgrade_id:
			index = i
	if index < 0:
		return
	var price: int = UpgradePoolS.price_of(run, current_offer[index])
	if run.balls < price:
		return
	if not UpgradePoolS.eligible(run, current_offer[index]):
		return
	run.spend(price)
	var triggered: Array = UpgradePoolS.apply(run, upgrade_id)
	# The bought card is replaced by a fresh one in the same place (the
	# owner: buying everything on show must not force a paid reroll).
	# "A new one": never the card just bought, nor one already on show.
	var showing: Array = [upgrade_id]
	for i in current_offer.size():
		if i != index:
			showing.append(str(current_offer[i]["id"]))
	# A staple's slot stays a staple, an item's an item (if any are left).
	var bought: Dictionary = UpgradePoolS.find(upgrade_id)
	var kind := "staple" if UpgradePoolS.is_staple(bought) else "item"
	var fresh: Array = UpgradePoolS.roll_offer(_rng, run, 1, showing, kind)
	if fresh.is_empty():
		fresh = UpgradePoolS.roll_offer(_rng, run, 1, showing)
	if fresh.is_empty():
		current_offer.remove_at(index)
	else:
		current_offer[index] = fresh[0]
	_swap_stale_cards(upgrade_id)
	run.pending_forms.append_array(triggered)
	if autoplay:
		print("AUTOPLAY: bought %s for %d (bank %d)" % [upgrade_id, price, run.balls])
	Sfx.play("upgrade")
	_show_shop()


func _swap_stale_cards(bought_id: String) -> void:
	## A buy can make another card on show ineligible (the companions' body
	## cap, second reviewer): swap each for a fresh card of the same kind,
	## or drop it if none is left.
	for i in range(current_offer.size() - 1, -1, -1):
		var def: Dictionary = current_offer[i]
		if UpgradePoolS.eligible(run, def):
			continue
		var shown: Array = [bought_id]
		for other: Dictionary in current_offer:
			shown.append(str(other["id"]))
		var kind := "staple" if UpgradePoolS.is_staple(def) else "item"
		var fresh: Array = UpgradePoolS.roll_offer(_rng, run, 1, shown, kind)
		if fresh.is_empty():
			current_offer.remove_at(i)
		else:
			current_offer[i] = fresh[0]


func _on_shop_next_pressed() -> void:
	# Ignore a double tap that lands after the shop already closed.
	if state == "upgrade" and not get_tree().paused:
		_on_shop_continue()


func _on_shop_continue() -> void:
	screens.hide_all()
	current_offer = []
	if arena != null:
		# Between regular waves the same arena carries on.
		state = "combat"
		hud.set_mode("combat")
		_set_joysticks(not autoplay)
		arena.next_wave()
	else:
		_enter_combat(run.wave + 1)


func _on_boss_defeated() -> void:
	Meta.record_run(run.wave_count, true)
	Meta.record_deeds(run.wave_count, run.crits, run.elite_kills, 1)
	var boss_kind := "ring clear" if run.mega else "win"
	_free_arena()
	state = "victory"
	hud.set_mode("hidden")
	_set_joysticks(false)
	Sfx.jingle_win()
	if run.mega:
		# Ring cleared: the Lantern burns everything it holds to pass the
		# gate (see Story), so this run's gold would be wiped at once; the
		# reward is the next ring and the Lantern's permanent gold bonus.
		Meta.record_boss_win(true)
		_log_run(boss_kind, 0, 0.0)
		new_gear = []
		var cleared := {
			"title": "RING CLEARED",
			"subtitle": "%s driven down a ring" % StoryS.MEGA_BOSS,
			"story": "\n".join(StoryS.mega_win_lines(Meta.area)),
			"lines": [],
			"gold": 0,
			"mats": 0,
		}
		screens.show_victory(cleared)
		return
	var earned: int = run.gold_balls()
	var mult: float = BalanceS.area_gold_mult(run.area) * (1.0 + run.glow_bonus)
	var conversion := BalanceS.ball_conversion(earned, BalanceS.GOLD_ROOT_WIN, run.golden_touch)
	var performance := int(round(200.0 * run.hp_frac()))
	var gold := BalanceS.victory_gold(earned, run.hp_frac(), run.golden_touch, run.wave_count)
	gold = int(round((gold + run.bonus_gold) * mult))
	var mats := BalanceS.victory_materials(run.boss_flawless)
	Meta.add_rewards(gold, mats)
	Meta.record_boss_win(false)
	_log_run(boss_kind, gold, 0.0)
	var warden: bool = Meta.area_wins <= BalanceS.MEGA_UNLOCK_WINS
	new_gear = Meta.grant_run_gear(run.character_id, true, run.wave, warden)
	var lines := [
		["waves cleared", "+%d" % (run.wave_count * 12)],
		["boss bonus", "+300"],
		["balls earned (%d)" % earned, "+%d" % conversion],
		["performance", "+%d" % performance],
	]
	if run.crit_gold_earned > 0:
		lines.append(["lucky crits", "+%d" % run.crit_gold_earned])
	if BalanceS.area_gold_mult(run.area) > 1.0:
		lines.append(["Lantern bonus", "x%.2f" % BalanceS.area_gold_mult(run.area)])
	if run.glow_bonus > 0.0:
		lines.append(["Town Glow", "+%d%%" % roundi(run.glow_bonus * 100.0)])
	if run.boss_flawless:
		lines.append(["kept at least 50% HP", "+1 shard"])
	var rewards := {
		"gold": gold,
		"mats": mats,
		"lines": lines,
		"story": StoryS.win_line(run.area, Meta.area_wins),
		"gear": new_gear,
	}
	screens.show_victory(rewards)


func _on_hero_down() -> void:
	var prior_best: int = Meta.best_wave
	var gold := _defeat_gold()
	Meta.add_rewards(gold, 0)
	Meta.record_run(run.wave, false)
	var left := -1.0
	if arena != null and arena.boss != null:
		left = arena.boss.hp / arena.boss.max_hp
	_log_run("loss", gold, left)
	Meta.record_deeds(run.wave - 1, run.crits, run.elite_kills, 0)
	new_gear = Meta.grant_run_gear(run.character_id, false, run.wave)
	if arena.boss != null:
		# For the bot's summary: how close the hero came.
		_boss_left = arena.boss.hp / arena.boss.max_hp
		_boss_time = arena.boss.elapsed
	_free_arena()
	state = "gameover"
	hud.set_mode("hidden")
	_set_joysticks(false)
	Sfx.jingle_lose()
	var story := StoryS.defeat_line(run.area, run.wave, run.wave_count, run.mega, prior_best)
	screens.show_gameover(run.wave, gold, story, new_gear)


func _on_gameover_retry() -> void:
	start_run(run.character_id, run.mega)


func _log_run(result: String, gold: int, boss_left: float) -> void:
	## One line in the run log (Meta.run_log): how the run went and the kept
	## power it started with.
	var e := Meta.career_snapshot()
	(
		e
		. merge(
			{
				"result": result,
				"hero": run.character_id,
				"ring": run.area,
				"mega": int(run.mega),
				"wave": run.wave,
				"waves": run.wave_count,
				"boss_left": snappedf(boss_left, 0.01) if boss_left >= 0.0 else "",
				"cause": arena.hero.last_hit if arena != null and result == "loss" else "",
				"play_s": roundi(_elapsed),
				"wall_s": roundi((Time.get_ticks_msec() - _run_started_ms) / 1000.0),
				"max_hp": roundi(run.max_hp),
				"dmg_taken": roundi(run.damage_taken),
				"overruns": run.overruns,
				"frantic": run.frantic_waves,
				"balls": run.balls_earned(),
				"gold": gold,
				"hero_lvl": Meta.hero_level(run.character_id),
				"items": "+".join(run.picked_upgrades),
				"t0": _run_started_unix,
				"sieves": "/".join(_sieve_mults),
			},
			true
		)
	)
	if career != null:
		e.merge(career.row_extra(), true)
	Meta.log_run(e)


func _defeat_gold() -> int:
	var gold: int = (
		BalanceS.defeat_gold(run.wave, run.gold_balls(), run.golden_touch) + run.bonus_gold
	)
	return int(round(gold * BalanceS.area_gold_mult(run.area) * (1.0 + run.glow_bonus)))


# ---------------------------------------------------------------- pause


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if not autoplay and not get_tree().paused:
			_on_pause_pressed()
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		_layout()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()


func _back() -> void:
	if get_tree().paused:
		_on_resume()
	elif state == "title":
		if old_title:
			if screens.get_node("title").visible:
				get_tree().quit()
			else:
				_go_title()
		elif menu.modal_open():
			menu.open(menu.page)
		elif menu.page != "play":
			if not menu.page_back():
				menu.open("play")
		else:
			get_tree().quit()
	else:
		_on_pause_pressed()


func _on_pause_pressed() -> void:
	if state == "upgrade":
		# Back/pause in the shop opens the same menu (resume, abandon, mute).
		get_tree().paused = true
		screens.show_pause()
		return
	if state != "combat" and state != "dropper":
		return
	if arena != null and arena.state in ["hero_dead", "boss_dead", "idle"]:
		return
	_set_joysticks(false)
	get_tree().paused = true
	screens.show_pause()


func _on_resume() -> void:
	get_tree().paused = false
	if state == "upgrade":
		_show_shop()
		return
	_set_joysticks(state == "combat" and not autoplay)
	screens.hide_all()


func _on_abandon() -> void:
	get_tree().paused = false
	if dropper != null and dropper.phase != "aim" and not dropper._finished_emitted:
		var s: Dictionary = dropper.status()
		run.bank_sieve(dropper.started_bank, int(s["collected"]) + int(s["in_flight"]))
	var quit_gold := _defeat_gold()
	Meta.add_rewards(quit_gold, 0)
	Meta.record_run(run.wave, false)
	_log_run("quit", quit_gold, -1.0)
	# Quitting from the dropper, its result or the shop: that wave was cleared.
	var cleared: int = run.wave if state in ["dropper", "result", "upgrade"] else run.wave - 1
	Meta.record_deeds(cleared, run.crits, run.elite_kills, 0)
	new_gear = Meta.grant_run_gear(run.character_id, false, run.wave)
	_free_arena()
	_free_dropper()
	_go_title()


# ---------------------------------------------------------------- lifecycle


func _free_arena() -> void:
	if arena != null:
		arena.queue_free()
		arena = null
	hud.arena = null


func _free_dropper() -> void:
	if dropper != null:
		dropper.queue_free()
		dropper = null
	hud.dropper = null


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if not turbo and state in ["combat", "dropper"]:
		_elapsed += delta
	if turbo:
		var target = arena if arena != null else dropper
		if target != null:
			for i in TURBO_STEPS:
				if state not in ["combat", "dropper"]:
					break
				_elapsed += 1.0 / 60.0
				target.step(1.0 / 60.0)
	if autoplay:
		_autoplay_screens(delta)


# ---------------------------------------------------------------- autoplay


func _autoplay_screens(delta: float) -> void:
	if state == "combat" or state == "dropper":
		_auto_t = 0.0
		return
	_auto_t += delta
	if _auto_t < 0.35:
		return
	_auto_t = 0.0
	match state:
		"title":
			start_run(Meta.selected_character, autoplay_mega)
		"result":
			_on_result_continue()
		"upgrade":
			# Greedy shopper, like a player who wants every upgrade (kept
			# balls only buy dearer upgrades later, and spending costs no
			# end-of-run gold):
			# buy a random card while affordable; with the cards gone,
			# reroll while a reroll and the next upgrade are affordable.
			# "greedy" is the average player: it skips the few pairs a player
			# learns to avoid in a run or two. "careless" buys anything.
			# "expert" also prefers cards that add to its build.
			var buying := shop_policy != "none"
			var price: int = run.upgrade_price()
			var reroll: int = run.reroll_cost()
			var pick := ""
			if buying and run.balls >= price:
				pick = UpgradePoolS.bot_pick(run, current_offer, shop_policy, _rng)
			if pick != "":
				_on_upgrade_chosen(pick)
			elif buying and run.balls >= reroll + price:
				if autoplay:
					print("AUTOPLAY: reroll for %d (bank %d)" % [reroll, run.balls])
				_on_reroll()
			else:
				_on_shop_continue()
		"victory":
			_finish_autoplay(true)
		"gameover":
			_finish_autoplay(false)


func _finish_autoplay(won: bool) -> void:
	if quit_on_end:
		var summary := {
			"won": won,
			"hero": run.character_id,
			"hp": run.hp,
			"simulation_seconds": snappedf(_elapsed, 0.1),
			"wave": run.wave,
			"balls": run.balls,
			"balls_spent": run.balls_spent,
			"balls_earned": run.balls_earned(),
			"clean_bonus": run.clean_bonus_total,
			"overruns": run.overruns,
			"frantic": run.frantic_waves,
			"frantic_damage": int(run.frantic_damage),
			"self_damage": int(run.self_damage),
			"damage_taken": int(run.damage_taken),
			"self_blasts": run.self_blasts,
			"blasts_dropped": run.blasts_dropped,
			"upgrades_bought": run.picked_upgrades.size(),
			"area": Meta.area,
			"mega": run.mega,
			"gold": Meta.gold,
			"materials": Meta.materials,
			"kills": run.kills,
			"elite_kills": run.elite_kills,
			"crits": run.crits,
			"upgrades": run.picked_upgrades,
			"granted": run.granted_upgrades,
			"gear_found": new_gear.size(),
			"hero_level": run.hero_level,
		}
		if _boss_left >= 0.0:
			summary["boss_left"] = snappedf(_boss_left, 0.01)
			summary["boss_time"] = snappedf(_boss_time, 0.1)
		print("AUTOPLAY_RESULT %s" % JSON.stringify(summary))
		if career != null and not Meta.run_log.is_empty():
			print("CAREER_ROW %s" % JSON.stringify(Meta.run_log.back()))
		get_tree().quit(0 if won else 1)
	else:
		_go_title()
