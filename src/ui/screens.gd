extends Control
## All full-screen UI panels, built in code: title / upgrade choice / dropper
## result / game over / victory / meta shop / pause. Panels that show live
## data are rebuilt every time they open. Run-flow decisions are emitted as
## signals for main.gd; pure-meta interactions (shop, character select,
## sound) talk to the Meta autoload directly.

signal start_requested(character_id, mega)
signal upgrade_chosen(upgrade_id)
signal reroll_requested
signal shop_continue
signal result_continue
signal gameover_retry
signal gameover_menu
signal victory_menu
signal resume_pressed
signal quit_pressed

const BalanceS := preload("res://src/balance.gd")
const UpgradePoolS := preload("res://src/upgrades.gd")
const TuneS := preload("res://src/item_tuning.gd")
const StoryS := preload("res://src/story.gd")
const ThreatsS := preload("res://src/threats.gd")
const GearS := preload("res://src/gear.gd")
const TownS := preload("res://src/town.gd")
const GearArtS := preload("res://src/ui/menu/gear_art.gd")

const Stage := preload("res://src/ui/hero_stage.gd")

## The four stats a shop card shows its change to.
const CARD_STATS := [
	["dmg", "DMG"], ["fire_rate", "RATE"], ["move_speed", "SPEED"], ["max_hp", "HP"]
]
## The shortest screen (in the game's own pixels) that shows the items' lines
## in the shop: five cards with them are about 930 tall.
const QUOTE_SCREEN := 960.0

var _panels := {}
var _boxes := {}
var _wipe_armed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	for panel_name in [
		"title",
		"upgrade",
		"result",
		"gameover",
		"victory",
		"shop",
		"pause",
		"guide",
		"story",
		"mega"
	]:
		_build_screen(panel_name)
	show_only("")


func show_only(panel_name: String) -> void:
	for key: String in _panels:
		_panels[key].visible = key == panel_name


# ---------------------------------------------------------------- builders


func _build_screen(panel_name: String) -> void:
	var screen := Control.new()
	screen.name = panel_name
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.visible = false
	add_child(screen)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.05, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	_panels[panel_name] = screen
	_boxes[panel_name] = box


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.062, 0.086, 0.16)
	sb.border_color = Color(0.17, 0.23, 0.36)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 16.0
	return sb


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _button(text: String, size: int, border := Color(0.3, 0.42, 0.65)) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _btn_style(Color(0.1, 0.14, 0.26), border))
	b.add_theme_stylebox_override("hover", _btn_style(Color(0.13, 0.19, 0.34), border))
	b.add_theme_stylebox_override("pressed", _btn_style(Color(0.08, 0.11, 0.2), border))
	b.add_theme_stylebox_override(
		"disabled", _btn_style(Color(0.07, 0.09, 0.15), Color(0.18, 0.22, 0.3))
	)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.55, 0.65))
	b.pressed.connect(func() -> void: Sfx.play("button", 0.05, -8.0))
	return b


func _label(text: String, size: int, color := Color(0.88, 0.92, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _clear(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _spacer(box: VBoxContainer, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	box.add_child(c)


# ---------------------------------------------------------------- title


func show_title(preview := "") -> void:
	var box: VBoxContainer = _boxes["title"]
	_clear(box)
	_wipe_armed = false
	var current: String = Meta.selected_character if preview == "" else preview
	var cfg: Dictionary = BalanceS.CHARACTERS[current]
	var available: bool = Meta.character_available(current)
	var accent: Color = BalanceS.HERO_COLORS[current]
	var stage := Stage.new()
	stage.hero_id = current
	box.add_child(stage)
	box.add_child(_label("%s" % cfg["name"], 23, accent))
	box.add_child(_label(cfg["blurb"], 15))
	box.add_child(
		_label(
			(
				"HP  %d      DAMAGE  %d      SPEED  %d      CRIT  %d%%"
				% [cfg["hp"], cfg["dmg"], cfg["speed"], roundi(100 * cfg["crit"])]
			),
			13,
			Color("b3c3e6")
		)
	)
	var chars := HBoxContainer.new()
	chars.add_theme_constant_override("separation", 4)
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(chars)
	for cid: String in BalanceS.CHARACTERS:
		var selected := current == cid
		var border := accent if selected else Color("38466c")
		var b := _button("", 12, border)
		b.custom_minimum_size = Vector2(50, 58)
		b.tooltip_text = BalanceS.CHARACTERS[cid]["name"]
		b.pressed.connect(_on_char_pressed.bind(cid))
		chars.add_child(b)
		var icon := TextureRect.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = load("res://assets/sprites/anim_%s.png" % cid)
		atlas.region = Rect2(0, 0, 40, 40)
		icon.texture = atlas
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(1, 4)
		icon.size = Vector2(48, 48)
		b.add_child(icon)
		if not Meta.character_available(cid):
			icon.modulate = Color("959bc0")
			var lock := _label("LOCK", 9, Color("ffe092"))
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lock.position = Vector2(0, 43)
			lock.size.x = 50
			b.add_child(lock)

	# The area line doubles as the way into the story screen.
	var area_btn := _button(
		(
			"RING %d   /   %s\n%s"
			% [
				Meta.area,
				StoryS.area_info(Meta.area)["name"],
				StoryS.objective(Meta.area, Meta.area_wins)
			]
		),
		12,
		Color("8a6a2e")
	)
	area_btn.add_theme_color_override("font_color", Color("ffda75"))
	area_btn.pressed.connect(show_story)
	box.add_child(area_btn)
	var run_row := HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 8)
	box.add_child(run_row)
	var start := _button("START RUN", 22, accent)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.custom_minimum_size.y = 60
	if available:
		start.add_theme_color_override("font_color", Color("10132a"))
		start.add_theme_color_override("font_hover_color", Color("10132a"))
		start.add_theme_stylebox_override("normal", _btn_style(accent, accent.lightened(0.35)))
		start.add_theme_stylebox_override("hover", _btn_style(accent.lightened(0.15), Color.WHITE))
		start.pressed.connect(func() -> void: start_requested.emit(current, false))
	else:
		for item: Dictionary in BalanceS.META_UNLOCKS:
			if item["id"] == cfg["unlock"]:
				start.text = "SHOP   /   %d SHARDS" % item["cost"]
		start.pressed.connect(show_shop.bind(true))
	run_row.add_child(start)
	if available and Meta.mega_unlocked():
		# Beside START RUN, not below it: the title panel has no height to spare.
		var mega := _button("MEGA RUN\n%d WAVES" % BalanceS.MEGA_WAVE_COUNT, 15, Color("ff5d5d"))
		mega.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mega.custom_minimum_size.y = 60
		mega.pressed.connect(show_mega_confirm.bind(current))
		run_row.add_child(mega)
	box.add_child(
		_label(
			"GOLD  %s       SHARDS  %d" % [BalanceS.fmt(Meta.gold), Meta.materials],
			15,
			Color("ffda75")
		)
	)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	var shop := _button("UPGRADE SHOP", 15)
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop.custom_minimum_size.y = 50
	shop.pressed.connect(show_shop)
	actions.add_child(shop)
	var guide := _button("HOW TO PLAY", 15)
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide.pressed.connect(show_guide)
	actions.add_child(guide)
	box.add_child(
		_label(
			(
				"BEST WAVE  %d       RUNS  %d       WINS  %d"
				% [Meta.best_wave, Meta.runs_played, Meta.runs_won]
			),
			12,
			Color("9eafd4")
		)
	)
	var snd := _button("SOUND  %s" % ("OFF" if Meta.muted else "ON"), 13)
	snd.pressed.connect(
		func() -> void:
			Meta.set_muted(not Meta.muted)
			show_title(current)
	)
	box.add_child(snd)
	show_only("title")


func show_mega_confirm(character_id: String) -> void:
	## Winning the mega run wipes progress, so never start it on one tap.
	var box: VBoxContainer = _boxes["mega"]
	_clear(box)
	box.add_child(_label("MEGA RUN", 28, Color("ff5d5d")))
	box.add_child(
		_label(
			"%d waves, then %s" % [BalanceS.MEGA_WAVE_COUNT, StoryS.MEGA_BOSS],
			14,
			Color(0.85, 0.88, 1.0)
		)
	)
	_spacer(box, 4)
	box.add_child(_label(StoryS.toll(Meta.area), 13, Color("ffda75")))
	box.add_child(
		_label(
			"GOLD  %s       SHARDS  %d" % [BalanceS.fmt(Meta.gold), Meta.materials],
			14,
			Color("ffda75")
		)
	)
	_spacer(box, 4)
	var go := _button("START MEGA RUN", 20, Color("ff5d5d"))
	go.pressed.connect(func() -> void: start_requested.emit(character_id, true))
	box.add_child(go)
	var back := _button("BACK", 16)
	back.pressed.connect(show_title)
	box.add_child(back)
	show_only("mega")


func show_story() -> void:
	var box: VBoxContainer = _boxes["story"]
	_clear(box)
	box.add_child(_label("THE STORY SO FAR", 24, Color("ffda75")))
	box.add_child(_label(StoryS.PREMISE, 12))
	var info := StoryS.area_info(Meta.area)
	var ring := "RING %d   /   %s" % [Meta.area, info["name"]]
	var pay := roundi(100.0 * (BalanceS.area_gold_mult(Meta.area) - 1.0))
	if pay > 0:
		ring += "   /   LANTERN +%d%%" % pay
	box.add_child(_label(ring, 15, Color("ffda75")))
	box.add_child(_label(str(info["intro"]), 13, Color(0.85, 0.88, 1.0)))
	box.add_child(_label(ThreatsS.twist(Meta.area), 13, Color("ff9f5a")))
	box.add_child(_label(StoryS.objective(Meta.area, Meta.area_wins), 13, Color("66e3de")))
	# Drip-fed mystery: the latest memory recovered from a boss shard.
	var found := StoryS.memories_found(Meta.area, Meta.area_wins)
	if found > 0:
		box.add_child(_label("MEMORY %d" % found, 12, Color("ffda75")))
		box.add_child(_label(StoryS.memory(found), 12, Color(0.85, 0.88, 1.0)))
	var wick: String = BalanceS.CHARACTERS[Meta.selected_character]["name"]
	box.add_child(_label("YOUR WICK  /  %s" % wick, 12, Color("66e3de")))
	box.add_child(_label(StoryS.motive(Meta.selected_character), 12, Color(0.85, 0.88, 1.0)))
	var back := _button("BACK", 18)
	back.pressed.connect(show_title)
	box.add_child(back)
	show_only("story")


func show_guide() -> void:
	var box: VBoxContainer = _boxes["guide"]
	box.add_theme_constant_override("separation", 6)
	_clear(box)
	_wipe_armed = false
	box.add_child(_label("HOW TO PLAY", 26, Color("ffda75")))
	var tips := [
		[
			"01   /   MOVE & AIM",
			(
				"Drag anywhere or use WASD to move.\n"
				+ "Use crates for cover. Shots stop at walls.\n"
				+ "A second finger aims manually."
			)
		],
		[
			"02   /   BUILD YOUR BANK",
			(
				"Elites drop gold balls. Walk over them.\n"
				+ "Take no hits in a wave for bonus balls.\n"
				+ "Cleared waves heal you. Upgrades add power."
			)
		],
		[
			"03   /   THE SIEVE",
			(
				"Every 5 waves and before the boss, pour\n"
				+ "new balls through the Sieve. Aim, DROP.\n"
				+ "Green xN multiplies; jump pads reset it.\n"
				+ "Blue adds, red takes balls till it's empty.\n"
				+ "Rings teleport. ? hides a random gate."
			)
		],
		[
			"04   /   POWER UP",
			(
				"After each Sieve, buy upgrades with balls.\n"
				+ "No limit, but each buy raises the next price.\n"
				+ "Beat the wave 15 boss to earn shards."
			)
		],
	]
	for tip: Array in tips:
		_spacer(box, 3)
		box.add_child(_label(tip[0], 16, Color("66e3de")))
		box.add_child(_label(tip[1], 14))
	var back := _button("BACK", 18)
	back.pressed.connect(show_title)
	box.add_child(back)
	var wipe := _button("RESET SAVE", 12, Color("a45474"))
	wipe.pressed.connect(_on_wipe_pressed.bind(wipe))
	box.add_child(wipe)
	show_only("guide")


func _on_char_pressed(char_id: String) -> void:
	Meta.set_character(char_id)
	show_title(char_id)


func _on_wipe_pressed(btn: Button) -> void:
	if _wipe_armed:
		Meta.wipe()
		show_title()
	else:
		_wipe_armed = true
		btn.text = "SURE? TAP AGAIN"


# ---------------------------------------------------------------- upgrades


func show_upgrades(offer: Array, run_ref, price: int, reroll_cost: int) -> void:
	## Between-wave shop: buy any number of the offered upgrades with balls.
	## Every purchase raises the next price; CONTINUE starts the next wave.
	## The stats line shows the live fire rate (Recoil Spring); each card
	## shows only its own change to the four rebuilt stats.
	var balls: int = run_ref.balls
	var box: VBoxContainer = _boxes["upgrade"]
	_clear(box)
	box.add_child(_label("SPEND BALLS ON UPGRADES", 22, Color(1.0, 0.84, 0.3)))
	box.add_child(
		_label(
			"BALLS  %s     /     NEXT UPGRADE  %s" % [BalanceS.fmt(balls), BalanceS.fmt(price)],
			15,
			Color(1.0, 0.84, 0.3)
		)
	)
	var rate: float = TuneS.fire_rate(run_ref)
	box.add_child(
		_label(
			(
				"DMG %s  ·  RATE %s/s  ·  SPEED %d  ·  HP %d/%d"
				% [
					_stat_num(run_ref.dmg),
					_stat_num(rate),
					roundi(run_ref.move_speed),
					ceili(run_ref.hp),
					roundi(run_ref.max_hp)
				]
			),
			13,
			Color(0.78, 0.84, 0.95)
		)
	)
	_spacer(box, 2)
	if offer.is_empty():
		box.add_child(_label("Sold out.", 15, Color(0.55, 0.6, 0.75)))
	# A short screen has no room for the items' own lines on a full shop.
	var quoted := get_viewport().get_visible_rect().size.y >= QUOTE_SCREEN
	for def: Dictionary in offer:
		var id := str(def["id"])
		var stage := str(def["stage"])
		var color: Color = UpgradePoolS.STAGE_COLORS.get(stage, Color.WHITE)
		var tag := "STAPLE" if UpgradePoolS.is_staple(def) else stage.to_upper()
		var copies: int = UpgradePoolS.stacks_of(run_ref, id)
		var held := "   (have %d)" % copies if copies > 0 else ""
		var lines: Array = ["%s%s" % [def["name"], held], str(def["text"])]
		if quoted:
			lines.insert(1, "")
		var change := _change_line(run_ref, id)
		if change != "":
			lines.append(change)
		var cost: int = 0 if UpgradePoolS.is_pact(def) else price
		if cost == 0:
			lines.append("[%s]   FREE: TAKE IT" % tag)
		else:
			lines.append("[%s]   BUY %s BALLS" % [tag, BalanceS.fmt(cost)])
		var b := _button("\n".join(lines), 13, color)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(380, 84)
		var icon_path := "res://assets/sprites/items/%s.png" % id
		if ResourceLoader.exists(icon_path):
			b.icon = load(icon_path)
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 48)
		b.disabled = balls < cost
		b.pressed.connect(func() -> void: upgrade_chosen.emit(id))
		box.add_child(b)
		if quoted:
			_quote(b, str(def["quote"]))
	_spacer(box, 4)
	var reroll_text := (
		"REROLL  (free)" if reroll_cost == 0 else "REROLL  (-%s balls)" % BalanceS.fmt(reroll_cost)
	)
	var reroll := _button(reroll_text, 15)
	reroll.disabled = balls < reroll_cost
	reroll.pressed.connect(func() -> void: reroll_requested.emit())
	box.add_child(reroll)
	var next_wave: int = run_ref.wave + 1
	var next_text := (
		"NEXT: BOSS  >" if next_wave >= run_ref.wave_count else "NEXT: WAVE %d  >" % next_wave
	)
	var go := _button(next_text, 17, Color(0.36, 0.94, 0.55))
	go.pressed.connect(func() -> void: shop_continue.emit())
	box.add_child(go)
	var tip := "A bought card is replaced at once. Each buy raises the next price."
	box.add_child(_label(tip, 11, Color(0.55, 0.6, 0.75)))
	show_only("upgrade")


func _quote(card: Button, text: String) -> void:
	## The item's own line, small and muted, on the second line of its card,
	## which the card's text leaves empty.
	var l := _label(text, 11, Color(0.58, 0.63, 0.78))
	var x := 12.0
	if card.icon != null:
		x += 48.0 + card.get_theme_constant("h_separation")
	l.position = Vector2(x, 9.0 + card.get_theme_font("font").get_height(13))
	card.add_child(l)


# ---------------------------------------------------------------- dropper result


func show_result(result: Dictionary) -> void:
	var box: VBoxContainer = _boxes["result"]
	_clear(box)
	box.add_child(_label("BOARD COMPLETE", 24, Color(1.0, 0.84, 0.3)))
	_spacer(box, 4)
	var treasure: Dictionary = result.get("treasure", {})
	# A Sieve that opened for its treasure ball alone poured nothing.
	if int(result["start"]) > 0 or treasure.is_empty():
		_pour_lines(box, result)
	_treasure_lines(box, treasure)
	_spacer(box, 6)
	var cont := _button("CONTINUE", 20, Color(1.0, 0.84, 0.3))
	cont.pressed.connect(func() -> void: result_continue.emit())
	box.add_child(cont)
	show_only("result")


func _pour_lines(box: VBoxContainer, result: Dictionary) -> void:
	box.add_child(_label("thrown  %s" % BalanceS.fmt(result["start"]), 16))
	box.add_child(_label("returned  %s" % BalanceS.fmt(result["final"]), 26, Color(1.0, 0.84, 0.3)))
	if int(result.get("debt", 0)) > 0:
		var debt := "DEBT PACT  −%s  (half the gain)" % BalanceS.fmt(result["debt"])
		box.add_child(_label(debt, 14, Color("e0405a")))
	var mult: float = result["mult"]
	var mult_color := Color(0.45, 0.95, 0.55) if mult >= 1.0 else Color(1.0, 0.5, 0.4)
	box.add_child(_label("overall  x%.2f" % mult, 18, mult_color))
	if bool(result.get("jackpot", false)):
		box.add_child(
			_label("JACKPOT  (x%d cap)" % BalanceS.JACKPOT_MULT, 14, Color(1.0, 0.9, 0.5))
		)


func _treasure_lines(box: VBoxContainer, treasure: Dictionary) -> void:
	## What the treasure ball paid (sieve_threats.gd), if there was one.
	if treasure.is_empty():
		return
	_spacer(box, 4)
	if bool(treasure["eaten"]):
		box.add_child(_label("A gate ate the treasure ball.", 14, Color("ff8a94")))
		return
	box.add_child(_label("TREASURE BALL", 13, Color(0.6, 0.7, 0.9)))
	var gold := "+%s gold" % BalanceS.fmt(treasure["gold"])
	if int(treasure["mult"]) > 1:
		gold += "  (x%d)" % int(treasure["mult"])
	box.add_child(_label(gold, 20, Color(1.0, 0.84, 0.3)))
	if bool(treasure["shard"]):
		box.add_child(_label("+1 Shard", 20, Color("cc8cff")))


# ---------------------------------------------------------------- run end


func show_gameover(
	wave: int,
	gold_earned: int,
	story_line := "",
	new_gear := [],
	lines := [],
	shards := 0,
	dawn := []
) -> void:
	## `lines`: [name, amount] for what was found on the way, already in the
	## two totals under them. `dawn`: the light an Eclipse left, if any.
	var box: VBoxContainer = _boxes["gameover"]
	_clear(box)
	box.add_child(_label("RUN OVER", 30, Color(1.0, 0.45, 0.4)))
	box.add_child(_label("you fell on wave %d" % wave, 15))
	if story_line != "":
		box.add_child(_label(story_line, 12, Color(0.6, 0.7, 0.9)))
	if not lines.is_empty():
		_spacer(box, 2)
		_amounts(box, lines)
	box.add_child(_label("+%d gold" % gold_earned, 17, Color(1.0, 0.84, 0.3)))
	if shards > 0:
		box.add_child(_label("+" + TownS.shards_text(shards), 16, Color(0.8, 0.55, 1.0)))
	_gear_lines(box, new_gear)
	for i in dawn.size():
		box.add_child(_label(dawn[i], 16 if i == 0 else 12, Color("ffda75")))
	_spacer(box, 6)
	var retry := _button("TRY AGAIN", 20, Color(1.0, 0.84, 0.3))
	retry.pressed.connect(func() -> void: gameover_retry.emit())
	box.add_child(retry)
	var menu := _button("MENU", 16)
	menu.pressed.connect(func() -> void: gameover_menu.emit())
	box.add_child(menu)
	show_only("gameover")


func show_victory(rewards: Dictionary) -> void:
	var box: VBoxContainer = _boxes["victory"]
	_clear(box)
	var area_cleared: bool = rewards.has("title")
	box.add_child(_label(rewards.get("title", "VICTORY"), 34, Color(1.0, 0.84, 0.3)))
	box.add_child(_label(rewards.get("subtitle", "the arena is cleared"), 13, Color(0.6, 0.7, 0.9)))
	if rewards.has("story"):
		_spacer(box, 2)
		box.add_child(_label(str(rewards["story"]), 13, Color(0.85, 0.88, 1.0)))
	_spacer(box, 4)
	if area_cleared and not rewards["lines"].is_empty():
		# The story has just told that the Lantern burns all it held.
		box.add_child(_label("Yours to keep:", 13, Color(0.6, 0.7, 0.9)))
	_amounts(box, rewards["lines"])
	if not area_cleared:
		_spacer(box, 2)
		box.add_child(_label("TOTAL  +%d GOLD" % int(rewards["gold"]), 20, Color(1.0, 0.84, 0.3)))
		box.add_child(_label("+%d SHARDS" % int(rewards["mats"]), 16, Color(0.8, 0.55, 1.0)))
	_gear_lines(box, rewards.get("gear", []))
	_spacer(box, 6)
	var menu := _button("CONTINUE", 20, Color(1.0, 0.84, 0.3))
	menu.pressed.connect(func() -> void: victory_menu.emit())
	box.add_child(menu)
	show_only("victory")


func _amounts(box: VBoxContainer, lines: Array) -> void:
	## [name, amount] a line, close together: a win in The Long Night can
	## have a dozen, over three pieces of gear, and must fit the phone.
	if lines.is_empty():
		return
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	for line: Array in lines:
		list.add_child(_label("%s  %s" % line, 14))
	box.add_child(list)


func _gear_lines(box: VBoxContainer, new_gear: Array) -> void:
	## "NEW GEAR" and one line per copy found: its icon (gilded by its
	## stars), its name in its set's colour, and its stars.
	if new_gear.is_empty():
		return
	_spacer(box, 2)
	box.add_child(_label("NEW GEAR", 15, Color(1.0, 0.84, 0.3)))
	for g: Dictionary in new_gear:
		var it := GearS.item(str(g.get("id", "")))
		if it.is_empty():
			continue
		var star := int(g.get("star", 1))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		var icon := TextureRect.new()
		icon.texture = GearArtS.item_icon(it["id"], star)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(40, 40)
		row.add_child(icon)
		var color := GearArtS.set_color(it["set"]).lerp(Color.WHITE, 0.25)
		row.add_child(_label(it["name"], 15, color))
		row.add_child(GearArtS.Pips.new(star, 0, 12.0))
		box.add_child(row)


# ---------------------------------------------------------------- shop


func show_shop(unlocks := false) -> void:
	var box: VBoxContainer = _boxes["shop"]
	_clear(box)
	box.add_child(_label("UPGRADE SHOP", 24, Color(1.0, 0.84, 0.3)))
	box.add_child(
		_label("GOLD %d      SHARDS %d" % [Meta.gold, Meta.materials], 15, Color(1.0, 0.84, 0.3))
	)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(390, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	list.add_child(_label("PERMANENT UPGRADES", 14, Color(0.6, 0.7, 0.9)))
	for def: Dictionary in BalanceS.META_UPGRADES:
		var lvl: int = Meta.upgrade_level(str(def["id"]))
		var maxed: bool = lvl >= int(def["max"])
		var cost: int = BalanceS.meta_cost(def, lvl)
		var text := (
			"%s  [%d/%d]\n%s\n%s"
			% [
				def["name"],
				lvl,
				int(def["max"]),
				def["desc"],
				"MAXED" if maxed else "BUY: %d gold" % cost,
			]
		)
		var b := _button(text, 13, Color(1.0, 0.84, 0.3) if not maxed else Color(0.3, 0.35, 0.45))
		b.disabled = maxed or Meta.gold < cost
		b.pressed.connect(_on_buy_upgrade.bind(str(def["id"])))
		list.add_child(b)

	list.add_child(_label("HIGH-TIER UNLOCKS", 14, Color(0.8, 0.55, 1.0)))
	for def: Dictionary in BalanceS.META_UNLOCKS:
		var owned: bool = Meta.has_unlock(str(def["id"]))
		var text := (
			"%s\n%s\n%s"
			% [def["name"], def["desc"], "OWNED" if owned else "BUY: %d shards" % int(def["cost"])]
		)
		var b := _button(text, 13, Color(0.8, 0.55, 1.0) if not owned else Color(0.3, 0.35, 0.45))
		b.disabled = owned or Meta.materials < int(def["cost"])
		b.pressed.connect(_on_buy_unlock.bind(str(def["id"])))
		list.add_child(b)

	var back := _button("BACK", 17)
	back.pressed.connect(show_title)
	box.add_child(back)
	show_only("shop")
	if unlocks:
		await get_tree().process_frame
		if is_instance_valid(scroll):
			scroll.scroll_vertical = 10000


func _on_buy_upgrade(id: String) -> void:
	if Meta.buy_upgrade(id):
		Sfx.play("upgrade")
	show_shop()


func _on_buy_unlock(id: String) -> void:
	if Meta.buy_unlock(id):
		Sfx.play("upgrade")
		if id.begins_with("char_"):
			_on_char_pressed(id.trim_prefix("char_"))
			return
	show_shop(true)


# ---------------------------------------------------------------- pause


func show_pause(quit_line := "") -> void:
	## `quit_line`: what abandoning the run pays right now.
	var box: VBoxContainer = _boxes["pause"]
	_clear(box)
	box.add_child(_label("PAUSED", 26))
	_spacer(box, 4)
	box.add_child(_label("Drag anywhere to move    /    2nd finger aims", 14))
	box.add_child(_label("Release aim for automatic targeting", 13, Color("91ccd9")))
	var resume := _button("RESUME", 20, Color(1.0, 0.84, 0.3))
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	box.add_child(resume)
	var snd := _button("SOUND: %s" % ("OFF" if Meta.muted else "ON"), 14)
	snd.pressed.connect(
		func() -> void:
			Meta.set_muted(not Meta.muted)
			show_pause(quit_line)
	)
	box.add_child(snd)
	var quit := _button("ABANDON RUN", 14, Color(0.6, 0.3, 0.3))
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	box.add_child(quit)
	if quit_line != "":
		box.add_child(_label(quit_line, 12, Color(0.6, 0.7, 0.9)))
	show_only("pause")


func hide_all() -> void:
	show_only("")


func _change_line(run_ref, id: String) -> String:
	## What buying one more copy does to the four stats, from the rebuilt
	## stats alone (no live effects: what two items do together is never on
	## a card). Empty when none of them move.
	var after: Dictionary = UpgradePoolS.compute(run_ref, id)
	var parts: Array = []
	for pair: Array in CARD_STATS:
		var f: String = pair[0]
		if not after.has(f):
			continue
		var was := float(run_ref.get(f))
		var now := float(after[f])
		if absf(now - was) > 0.0005 * maxf(1.0, absf(was)):
			parts.append("%s %s → %s" % [pair[1], _stat_num(was), _stat_num(now)])
	return "  ·  ".join(parts)


func _stat_num(x: float) -> String:
	if absf(x - roundf(x)) < 0.05 or absf(x) >= 100.0:
		return str(int(roundf(x)))
	return "%.1f" % x
