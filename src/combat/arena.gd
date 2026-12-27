extends Node2D
## Combat phase controller: scrolling top-down arena (GDD: no scrolling).
## Owns the hero, enemies, projectiles, hazards and the wave spawner, and
## steps them explicitly so pause/turbo behave deterministically.
##
## Signals tell main.gd when the phase changes hands:
##   shop_ready(wave)     -> any other wave cleared; idle until next_wave()
##                           (main.gd goes straight on: the shop only
##                           opens after the Sieve)
##   dropper_ready(wave)  -> waves 5/10 cleared, hand over to the dropper
##   boss_defeated        -> wave 15 boss killed, hand over to victory flow
##   hero_down            -> run ended in defeat

signal shop_ready(wave)
signal dropper_ready(wave)
signal boss_defeated
signal hero_down
## A threat came into view (an id in Threats.TIPS).
signal threat_met(id)

const ItemFX := preload("res://src/fx/item_fx.gd")
const BalanceS := preload("res://src/balance.gd")
const HeroS := preload("res://src/combat/hero.gd")
const EnemyS := preload("res://src/combat/enemy.gd")
const KitS := preload("res://src/combat/boss_kit.gd")
const BossS := preload("res://src/combat/boss.gd")
const BulletS := preload("res://src/combat/bullet.gd")
const TuneS := preload("res://src/item_tuning.gd")
const DoublingGateS := preload("res://src/combat/doubling_gate.gd")
const PalsS := preload("res://src/combat/companions.gd")
const GroundS := preload("res://src/combat/ground.gd")
const BotS := preload("res://src/combat/arena_bot.gd")
const HazardS := preload("res://src/combat/hazard.gd")
const FxS := preload("res://src/fx/fx.gd")
const StoryS := preload("res://src/story.gd")
const DirectorS := preload("res://src/combat/director.gd")
const HostileS := preload("res://src/combat/hostile_ground.gd")
const NightS := preload("res://src/combat/night.gd")

var run = null
var joy_move = null
var joy_aim = null
var external_stepping := false

const VIEW := Rect2(0, 98, 480, 744)
var camera_origin := Vector2.ZERO
var terrain := preload("res://src/combat/terrain.gd").new()
## The shot pipeline: payloads, blasts, chains, lobs (shots.gd).
var shots := preload("res://src/combat/shots.gd").new()
## The targets of this step's shots (_step_bullets).
var pickups := preload("res://src/combat/pickups.gd").new()
var rng := RandomNumberGenerator.new()
var wave := 1
var state := "banner"

var hero = null
var fx = null
var boss = null
var wardens: Array = []
var boss_style := -1
var enemies: Array = []
var bullets: Array = []
var enemy_bullets: Array = []
var hazards: Array = []
## The Doubling Gate, made when the run first has it.
var gate = null
## The companions (companions.gd).
var pals
## Batch 2 (D4b-i): fire patches, Trowel walls and the afterimage.
var ground
## The F4 threats (docs/THREATS_PLAN.md): who comes and with what
## (director.gd), and the ground that hurts the hero (hostile_ground.gd).
var director := DirectorS.new()
var hostile
## The dark of a corrupted wave and of Nightfall (night.gd).
var dark

var _banner_text := ""
var _banner_t := 0.0
var _inter_t := 0.0
## Seconds spent looting; the bot leaves after BOT_LOOT_GIVE_UP.
var _loot_t := 0.0
const BOT_LOOT_GIVE_UP := 20.0
var _end_t := 0.0
var _spawn_queue: Array = []
var _spawn_timer := 0.0
var _is_boss_wave := false
var _wave_t := 0.0
## The wave clock (Balance.wave_clock): seconds left, the full length, and
## whether running out lets the next wave in (false on the last wave of a
## block, which turns frantic instead, and on the boss).
var clock_left := 0.0
var clock_total := 0.0
## Snooze: time left before the overrun's join comes in.
var snooze_t := 0.0
var clock_pushes := false
var frantic := false
## How long it has been.
var frenzy_t := 0.0
## The clock ran out on this wave and the next one joined it, so it can no
## longer be cleared in time (Mending Moss).
var _overran := false
## Seconds left when the clock turns red and ticks.
var clock_warn := 0.0
var _tick_at := 0.0
var _stall_report_at := 45.0
var _biome_banner := ""
var _bot_think_t := 0.0
## --seed: a set seed for paired bot runs (0: random).
var fixed_seed := 0
var _bot_last_move := Vector2.ZERO


func _ready() -> void:
	if fixed_seed != 0:
		rng.seed = fixed_seed
	else:
		rng.randomize()
	director.setup(self)
	var floor_art := preload("res://src/combat/floor.gd").new()
	floor_art.biome_id = run.biomes[BalanceS.biome_index(run.biomes.size(), run.wave)]
	terrain.build(rng.randi())
	floor_art.terrain = terrain
	floor_art.z_index = -1
	add_child(floor_art)
	pickups.terrain = terrain
	pickups.z_index = 2
	add_child(pickups)
	fx = FxS.new()
	fx.z_index = 10
	add_child(fx)
	shots.arena = self
	shots.run = run
	hero = HeroS.new()
	hero.arena = self
	hero.run = run
	hero.z_index = 5
	hero.position = BalanceS.ARENA_RECT.get_center()
	_follow()
	add_child(hero)
	ground = GroundS.new()
	ground.arena = self
	ground.run = run
	ground.z_index = 1
	add_child(ground)
	hostile = HostileS.new()
	hostile.arena = self
	hostile.z_index = 1
	add_child(hostile)
	pals = PalsS.new()
	pals.setup(self)
	pals.z_index = 6
	add_child(pals)
	dark = NightS.over(self)
	start_wave(run.wave)


func _physics_process(delta: float) -> void:
	if not external_stepping:
		step(delta)


# ---------------------------------------------------------------- wave flow


func start_wave(w: int) -> void:
	wave = w
	run.wave = w
	if run.autoplay:
		print(
			(
				"AUTOPLAY: wave %d starting (balls %d, hp %d/%d)"
				% [w, run.balls, int(run.hp), int(run.max_hp)]
			)
		)
	_is_boss_wave = w >= run.wave_count
	_spawn_queue = director.build_queue(w)
	_spawn_timer = 0.0
	_wave_t = 0.0
	_start_clock(w)
	frantic = false
	_overran = false
	snooze_t = 0.0
	_stall_report_at = 45.0
	run.wave_damage = 0.0
	# Clean Barrel and Pocket Shield refill after a break, never on an
	# overrun's join.
	hero.clean_left = TuneS.CLEAN_VOLLEYS if run.clean_barrel else 0
	if run.pocket_shield:
		hero.add_block()
	if pals != null:
		pals.new_wave()
	state = "banner"
	_banner_text = "WAVE %d" % w
	if _is_boss_wave:
		_banner_text = "MEGA BOSS INCOMING" if run.mega else "BOSS INCOMING"
	_biome_banner = ""
	if _is_boss_wave:
		_biome_banner = StoryS.boss_name(run.area, run.mega)
	elif (w - 1) % 5 == 0:
		_biome_banner = str(BalanceS.biome_for_wave(run.biomes, w)["name"])
	_open_wave(w)
	if director.corrupt:
		_banner_text = "CORRUPTED WAVE"
	_banner_t = 2.4 if _is_boss_wave else BalanceS.WAVE_BANNER_TIME
	if _is_boss_wave:
		Sfx.play("boss_roar")


func _open_wave(w: int) -> void:
	## The threats' side of a wave's start.
	director.wave_started(w)


func step(dt: float) -> void:
	shots.begin_step(dt)
	match state:
		"banner":
			_banner_t -= dt
			if _banner_t <= 0.0:
				state = "fight"
				if _is_boss_wave:
					_spawn_boss(KitS.choose(fixed_seed) if boss_style < 0 else boss_style)
				else:
					var initial := int(ceil(_spawn_queue.size() * BalanceS.SPAWN_INITIAL_FRAC))
					for i in initial:
						_spawn_next()
		"fight":
			_spawn_tick(dt)
			_wave_t += dt
			director.step(dt)
			_step_clock(dt)
			# Watchdog: a dead hero while the wave still "fights" is an
			# illegal state — resolve it instead of hanging the run.
			if not hero.alive:
				if hero.god:
					hero.alive = true
					print("WATCHDOG: god hero resurrected (illegal death)")
				else:
					print("WATCHDOG: dead hero in fight state, ending run")
					on_hero_died()
			if run.autoplay and _wave_t >= _stall_report_at:
				_stall_report_at += 25.0
				BotS.stall_report(self)
		"cleared":
			_inter_t -= dt
			if _inter_t <= 0.0:
				if wave in run.dropper_waves():
					state = "loot"
					_loot_t = 0.0
				else:
					# Same field next wave. Every pile retains its original age.
					state = "idle"
					shop_ready.emit(wave)
		"loot":
			_loot_t += dt
			if pickups.remaining == 0:
				finish_looting()
				return
			# A ball the bot cannot reach would hold the run forever; a
			# player taps LEAVE (the HUD's button) and so does the bot.
			if run.autoplay and _loot_t > BOT_LOOT_GIVE_UP:
				print("AUTOPLAY: left %d balls on the ground" % pickups.remaining)
				finish_looting()
				return
		"boss_dead":
			_end_t -= dt
			if _end_t <= 0.0:
				state = "loot"
				_loot_t = 0.0
		"hero_dead":
			_end_t -= dt
			if _end_t <= 0.0:
				state = "idle"
				hero_down.emit()
	if state in ["banner", "fight", "cleared"]:
		_step_entities(dt)
		ground.step(dt)
		hostile.step(dt)
		if run.ball_mines:
			shots.step_mines()
		_check_cleared()
	if hero.alive and state in ["banner", "fight", "cleared", "loot"]:
		pals.step(dt)
	if state == "loot":
		var move := BotS.move(self) if run.autoplay else _move_input()
		hero.step(dt, move, Vector2.ZERO)
	if hero.alive and state != "idle":
		_pick_up(dt)
	dark.step(dt)
	fx.step(dt)
	_follow()
	queue_redraw()


func _pick_up(dt: float) -> void:
	## Balls off the floor, yours and the Fetch Drone's (rule 8): Deep
	## Pockets on the plain part, Ripe Balls' growth on top. Pick-Me-Up
	## heals on what was paid; Ball Rush stacks on the piles.
	pickups.show_mines = run.ball_mines
	var paid: int = pickups.collect(dt, hero, run.pickup_reach, run.ripe_balls)
	if paid <= 0:
		return
	var amount: int = run.pocket(paid - pickups.last_ripe) + pickups.last_ripe
	run.balls += amount
	if run.pickup_reach > 1 or amount > paid:
		fx.accent(hero.position + Vector2(-14, 0), Vector2(14, -17), ItemFX.Cue.GEM)
	fx.floater(hero.position - Vector2(0, 30), "+%s" % BalanceS.fmt(amount), Color("ffda61"), 18)
	Sfx.play("ball_tick", 0.15)
	if run.pick_me_up and run.heal(paid / TuneS.PICK_PER_HP) > 0.0:
		fx.burst(hero.position, Color("70ffc2"), 4, 60.0)
	if run.ball_rush:
		hero.rush(pickups.last_piles)


func _start_clock(w: int) -> void:
	clock_total = 0.0
	if w < run.wave_count:
		clock_total = BalanceS.wave_clock(w, run.wave_count)
	clock_pushes = clock_total > 0.0 and w not in run.dropper_waves()
	if clock_total > 0.0 and not clock_pushes:
		clock_total += BalanceS.WAVE_CLOCK_LAST
	clock_left = clock_total
	clock_warn = minf(BalanceS.WAVE_CLOCK_WARN, clock_total * BalanceS.WAVE_CLOCK_WARN_SHARE)
	_tick_at = clock_warn


func add_clock(seconds: float) -> void:
	## An extra enemy brings its own time (Mimic, Ball Thief).
	if has_clock():
		clock_left += seconds
		clock_total = maxf(clock_total, clock_left)


func has_clock() -> bool:
	return clock_total > 0.0 and not frantic


func clock_frac() -> float:
	## 1 at the start of the wave, 0 when it runs out (1 with no clock).
	if clock_total <= 0.0 or frantic:
		return 1.0
	return clampf(clock_left / clock_total, 0.0, 1.0)


func _step_clock(dt: float) -> void:
	if snooze_t > 0.0:
		# Snooze: out of time all the same; only the join waits.
		snooze_t -= dt
		if snooze_t <= 0.0:
			_join()
		return
	if frantic:
		frenzy_t += dt
	if not has_clock():
		return
	if run.second_hand and not hero.moving:
		# Second Hand: the clock runs slower while you stand still.
		dt *= TuneS.SECOND_HAND
	clock_left -= dt
	if clock_left <= _tick_at and clock_left > 0.0:
		_tick_at -= 1.0
		Sfx.play("clock_tick")
	if clock_left > 0.0:
		return
	if clock_pushes:
		_overrun()
	else:
		_go_frantic()


func _overrun() -> void:
	## The clock ran out: the next wave joins this one, banner-free, from
	## the edges all around. Only the field as a whole can clear now, as
	## the newest wave (its heal and clean-clear bonus).
	run.overruns += 1
	_overran = true
	_oath(false)
	var block := 0
	for d: int in run.dropper_waves():
		block += 1 if d < wave else 0
	if run.snooze and run.snooze_block != block:
		# Snooze, once a block (up to the next Sieve): the wave is out of
		# time (no Oath, heal or clean clear), but the next one waits.
		run.snooze_block = block
		snooze_t = TuneS.SNOOZE_TIME
		fx.floater(hero.position + Vector2(0, -60), "SNOOZE", Color("b8c4d8"), 19)
		return
	_join()


func _join() -> void:
	## The next wave joins this one (an overrun, or a snooze run out).
	var joining := wave + 1
	if run.autoplay:
		print("AUTOPLAY: wave %d overran at %.1fs, wave %d joins" % [wave, _wave_t, joining])
	wave = joining
	run.wave = joining
	var added: Array = director.build_queue(joining)
	_open_wave(joining)
	if run.borrowed_time:
		# Borrowed Time: the debt comes due as one more elite.
		var elites: Array = BalanceS.biome_for_wave(run.biomes, joining)["elites"]
		added.append(elites[rng.randi_range(0, elites.size() - 1)])
	_spawn_queue.append_array(added)
	_start_clock(joining)
	var initial := int(ceil(added.size() * BalanceS.SPAWN_INITIAL_FRAC))
	for i in initial:
		if alive_enemy_count() >= BalanceS.ALIVE_CAP:
			break
		_spawn_next()
	Sfx.play("wave_sting")
	fx.shake(5.0)
	var note := "CORRUPTED WAVE %d" if director.corrupt else "WAVE %d INCOMING"
	fx.floater(hero.position + Vector2(0, -60), note % joining, Color("ff6b5e"), 19)


func _go_frantic() -> void:
	## The last wave before a Sieve cannot push on: what is left of it
	## turns frantic (faster and harder-hitting) instead.
	frantic = true
	frenzy_t = 0.0
	run.frantic_waves += 1
	_oath(false)
	if run.autoplay:
		print("AUTOPLAY: wave %d frantic at %.1fs" % [wave, _wave_t])
	Sfx.play("wave_sting")
	fx.shake(5.0)
	fx.floater(hero.position + Vector2(0, -60), "FRENZY!", Color("ff6b5e"), 19)


func enemy_dmg_mult() -> float:
	if not frantic:
		return 1.0
	var late := maxf(0.0, frenzy_t - BalanceS.FRENZY_LONG)
	return BalanceS.FRANTIC_DMG * (1.0 + BalanceS.FRENZY_STEP * ceilf(late / 30.0))


func enemy_speed_mult() -> float:
	## The frenzy's, and Fool's Gold's (the same multiplier, so Fast as the
	## Wind and Static Field read it).
	var m: float = BalanceS.FRANTIC_SPEED if frantic else 1.0
	return m * TuneS.FOOL_SPEED if run.fools_gold else m


func next_wave() -> void:
	## Called by main.gd when the between-wave shop closes.
	if state == "idle" and hero.alive and not _is_boss_wave:
		start_wave(wave + 1)


func finish_looting() -> void:
	if state != "loot":
		return
	state = "idle"
	if _is_boss_wave:
		boss_defeated.emit()
	else:
		dropper_ready.emit(wave)


func _follow() -> void:
	var desired: Vector2 = hero.position - VIEW.size * 0.5
	var edge := Vector2(20, 16)
	camera_origin = desired.clamp(-edge, BalanceS.ARENA_RECT.end - VIEW.size + edge).round()
	position = VIEW.position - camera_origin + fx.offset().round()


func _spawn_tick(dt: float) -> void:
	if _spawn_queue.is_empty():
		return
	_spawn_timer -= dt
	if _spawn_timer > 0.0:
		return
	_spawn_timer = BalanceS.SPAWN_INTERVAL
	var batch := mini(BalanceS.SPAWN_BATCH, _spawn_queue.size())
	for i in batch:
		if alive_enemy_count() >= BalanceS.ALIVE_CAP:
			return
		_spawn_next()


func _spawn_next() -> void:
	if _spawn_queue.is_empty():
		return
	var kind: String = _spawn_queue.pop_back()
	director.arrived(_spawn_enemy(director.next_kind(kind), _edge_point()))


func _spawn_enemy(kind: String, pos: Vector2, as_wave := -1) -> Node2D:
	## as_wave lets boss summons spawn with an earlier wave's stats.
	var e := EnemyS.new()
	e.position = terrain.free_point(pos, 20.0)
	e.z_index = 3
	add_child(e)
	e.setup(kind, as_wave if as_wave > 0 else wave, self)
	enemies.append(e)
	return e


func _spawn_boss(style := KitS.BASIC) -> void:
	KitS.spawn(self, style)


func boss_fraction() -> float:
	return KitS.fraction(self)


func _edge_point(inset := 22.0) -> Vector2:
	# Spawn just beyond the camera, choosing another edge near map borders.
	var window := Rect2(camera_origin, VIEW.size).grow(14)
	for i in 14:
		var p := window.position + window.size * Vector2(rng.randf(), rng.randf())
		match rng.randi_range(0, 3):
			0:
				p.y = window.position.y
			1:
				p.y = window.end.y
			2:
				p.x = window.position.x
			_:
				p.x = window.end.x
		if not BalanceS.ARENA_RECT.grow(-inset).has_point(p):
			continue
		var safe := terrain.free_point(p, inset)
		if safe.distance_to(hero.position) > 185 and safe.distance_to(p) < 10:
			return safe
	var dir: Vector2 = hero.position.direction_to(BalanceS.ARENA_RECT.get_center())
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	return terrain.free_point(hero.position + dir * 310, inset)


func _check_cleared() -> void:
	if state != "fight":
		return
	if _is_boss_wave:
		return
	if _spawn_queue.is_empty() and enemies.is_empty():
		if director.holds_wave():
			return
		if run.autoplay:
			print(
				(
					"AUTOPLAY: wave %d cleared in %.1fs, damage %d"
					% [wave, _wave_t, int(run.wave_damage)]
				)
			)
		for projectile in enemy_bullets:
			projectile.alive = false
		for h in hazards:
			h.done = true
		_cleanup()
		hostile.fade()
		pals.end_wave()
		state = "cleared"
		_inter_t = 1.2
		run.heal_fraction(BalanceS.WAVE_HEAL_PCT)
		var in_time: bool = not frantic and not _overran
		run.clocks.append(str(roundi(100.0 * (1.0 - clock_frac()))) if in_time else "x")
		if run.mending > 0.0 and in_time:
			# Mending Moss: a wave cleared in time heals more.
			run.heal_fraction(run.mending)
		if in_time:
			_oath(true)
		director.wave_cleared(in_time)
		fx.floater(hero.position + Vector2(0, -26), "WAVE CLEAR  +HP", Color(0.5, 1.0, 0.7), 17)
		# Skill reward: the cleaner the wave, the bigger the ball bonus.
		var bonus := BalanceS.clean_clear_bonus(wave, run.wave_damage, run.max_hp)
		if run.fools_gold:
			bonus = int(round(bonus * (1.0 + TuneS.FOOL_BALLS)))
		if bonus > 0:
			run.balls += bonus
			run.clean_bonus_total += bonus
			var label := "FLAWLESS" if run.wave_damage <= 0.0 else "CLEAN CLEAR"
			fx.floater(
				hero.position + Vector2(0, -48),
				"%s  +%d BALLS" % [label, bonus],
				Color("ffda61"),
				17
			)
			Sfx.play("ball_tick", 0.1)


# ---------------------------------------------------------------- stepping


func _step_entities(dt: float) -> void:
	if hero.alive:
		var move := _move_input()
		var aim := Vector2.ZERO
		if run.autoplay:
			# Optional human-like reaction time: keep the last decision until
			# it elapses (frame-perfect dodging says little about people).
			_bot_think_t -= dt
			if _bot_think_t <= 0.0:
				_bot_think_t = run.bot_reaction
				_bot_last_move = BotS.move(self)
			move = _bot_last_move
		elif joy_aim != null and joy_aim.active:
			aim = joy_aim.vec
		hero.step(dt, move, aim)
	for e in enemies.duplicate():
		if e.alive:
			e.step(dt)
	if boss != null and boss.alive and hero.alive:
		for b in wardens:
			if b.alive and hero.alive:
				b.step(dt, hero)
		if run.hp < run.max_hp * 0.5:
			run.boss_flawless = false
	if hero.alive:
		_step_bullets(dt)
	if run.doubling_gate:
		step_gate(dt)
	for h in hazards.duplicate():
		if state == "fight":
			h.step(dt)
	_cleanup()


func _move_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if joy_move != null and joy_move.active:
		v += joy_move.vec
	return v.limit_length(1.0)


func _step_bullets(dt: float) -> void:
	## Player and enemy shots: flight, cover and hits (shots.gd).
	shots.step_bullets(dt)


func _live_targets(by_hand := false) -> Array:
	## What player shots can hit this step (enemies past their spawn-in, and
	## the boss); spawned mid-step ones join next step. Only a shot aimed by
	## hand finds a Mimic in disguise.
	var out: Array = []
	for e in enemies:
		if e.alive and e.spawn_t <= 0.0 and (by_hand or not e.disguised):
			out.append(e)
	for b in wardens:
		if b.targetable():
			out.append(b)
	return out


func _bullet_hit_pass(b, targets: Array = []) -> void:
	shots.hit_pass(b, targets)


func _cleanup() -> void:
	enemies = _filter_alive(enemies)
	bullets = _filter_alive(bullets)
	enemy_bullets = _filter_alive(enemy_bullets)
	var keep_h: Array = []
	for h in hazards:
		if h.done:
			h.queue_free()
		else:
			keep_h.append(h)
	hazards = keep_h
	if not wardens.is_empty():
		wardens = _filter_alive(wardens)
		boss = null if wardens.is_empty() else wardens[0]


func _filter_alive(list: Array) -> Array:
	var keep: Array = []
	for item in list:
		if item.alive:
			keep.append(item)
		else:
			item.queue_free()
	return keep


# ---------------------------------------------------------------- services


func random_target(from: Vector2, rng_roll: float):
	## Wild Eye: any enemy auto-aim could see (in reach, not behind cover),
	## picked by `rng_roll` in [0, 1).
	var reach: float = run.aim_reach
	var seen: Array = []
	for e in enemies:
		if dark.hides(e):
			continue
		if e.alive and e.spawn_t <= 0.0 and not e.shielded and not e.disguised:
			if from.distance_squared_to(e.position) < reach * reach:
				if not terrain.blocked(from, e.position, run.bullet_radius):
					seen.append(e)
	for b in wardens:
		if b.targetable() and from.distance_squared_to(b.position) < reach * reach:
			if not terrain.blocked(from, b.position, run.bullet_radius):
				seen.append(b)
	if seen.is_empty():
		return null
	return seen[mini(seen.size() - 1, int(rng_roll * seen.size()))]


func nearest_enemy(from: Vector2, visible_only := true):
	var reach2: float = run.aim_reach * run.aim_reach
	var best = null
	var best_d := INF
	for e in enemies:
		if not e.alive or e.spawn_t > 0.0 or e.disguised or (visible_only and e.shielded):
			continue
		if visible_only and dark.hides(e):
			continue
		var d := from.distance_squared_to(e.position)
		if (
			d < best_d
			and (
				not visible_only
				or (d < reach2 and not terrain.blocked(from, e.position, run.bullet_radius))
			)
		):
			best_d = d
			best = e
	for b in wardens:
		if not b.targetable():
			continue
		var d := from.distance_squared_to(b.position)
		if (
			d < best_d
			and (
				not visible_only
				or (d < reach2 and not terrain.blocked(from, b.position, run.bullet_radius))
			)
		):
			best_d = d
			best = b
	return best


func alive_enemy_count() -> int:
	return enemies.size()


func field_count() -> int:
	## Enemies on the field, the boss included (Crowd Surfer).
	var n := 0
	for e in enemies:
		if e.alive and not e.disguised:
			n += 1
	return n + wardens.filter(func(b): return b.targetable()).size()


func random_arena_point() -> Vector2:
	var rect := Rect2(camera_origin, VIEW.size).grow(-60.0)
	return terrain.free_point(
		Vector2(
			rng.randf_range(rect.position.x, rect.end.x),
			rng.randf_range(rect.position.y, rect.end.y)
		),
		8
	)


func spawn_bullet(
	pos: Vector2,
	vel: Vector2,
	dmg: float,
	radius: float,
	pierce: int,
	charged := false,
	sure_crit := false,
	gen := 0,
	skip = null,
	reach := -1.0
) -> Node2D:
	## A player shot with the run's flight and payload traits (shots.gd).
	return shots.spawn(pos, vel, dmg, radius, pierce, charged, sure_crit, gen, skip, reach)


func add_shot(b) -> void:
	add_child(b)
	bullets.append(b)


func storm_strike() -> void:
	shots.storm_strike()


func spawn_enemy_bullet(pos: Vector2, vel: Vector2, dmg: float, src = null) -> void:
	## `src`: the enemy or boss that fired it.
	if terrain.blocked(pos - vel.normalized() * 10, pos, 5):
		return
	var b := BulletS.new()
	b.shooter = src
	b.position = pos
	b.prev_position = pos
	b.vel = vel
	b.dmg = dmg * enemy_dmg_mult()
	b.radius = 5.0
	b.hostile = true
	b.z_index = 4
	add_child(b)
	enemy_bullets.append(b)


func spawn_summons(count: int) -> void:
	var biome := BalanceS.biome_for_wave(run.biomes, wave)
	var peons: Array = biome["peons"]
	for i in count:
		if alive_enemy_count() >= 26:
			return
		# Summons use an early wave's stats: at final-wave HP they soaked
		# auto-aim and stretched boss fights out to minutes.
		var kind: String = peons[rng.randi_range(0, peons.size() - 1)]
		_spawn_enemy(kind, _edge_point(), mini(wave, BalanceS.SUMMON_STATS_WAVE))


func spawn_reinforcement(kind: String, pos: Vector2, as_wave := -1) -> void:
	## Mid-wave additions (broodmother spawns, death splits), capped so
	## reinforcement loops can never flood the arena.
	if alive_enemy_count() >= BalanceS.ALIVE_CAP:
		return
	var rect := BalanceS.ARENA_RECT
	var p := Vector2(
		clampf(pos.x, rect.position.x + 20.0, rect.end.x - 20.0),
		clampf(pos.y, rect.position.y + 20.0, rect.end.y - 20.0)
	)
	_spawn_enemy(kind, p, as_wave)


func step_gate(dt: float) -> void:
	## The Doubling Gate, made the first time the run has it.
	if gate == null:
		gate = DoublingGateS.new()
		gate.arena = self
		add_child(gate)
	gate.step(dt)


func spawn_copy(e, pos: Vector2) -> Node2D:
	## Doubling Gate: a twin of a regular enemy, as hurt as the original,
	## that drops nothing and gives no kill credit. It fades in for
	## GATE_SPAWN_IN s before it can act or be hit.
	var c := _spawn_enemy(e.kind, pos, e.stat_wave)
	c.hp = e.hp
	c.doubled = true
	c.copy = true
	c.spawn_t = TuneS.GATE_SPAWN_IN
	return c


func spawn_hazard(pos: Vector2) -> void:
	var h := HazardS.new()
	h.arena = self
	h.position = terrain.free_point(pos, 8)
	h.z_index = 1
	add_child(h)
	hazards.append(h)


# ---------------------------------------------------------------- events


func _oath(in_time: bool) -> void:
	## Gatekeeper's Oath: a clear in time stores a ×2 gate for the next
	## Sieve; running out of time takes one back or stores a −30 gate.
	if not run.oath_keeper:
		return
	var before: int = run.oath
	run.oath_step(in_time)
	if run.oath == before:
		return
	var text := "×2 GATE KEPT" if run.oath > 0 else "−30 GATE GONE"
	if not in_time:
		text = "×2 GATE LOST" if before > 0 else "−30 GATE ADDED"
	var col := Color("7ef0a0") if in_time else Color("ff6b5e")
	fx.floater(hero.position + Vector2(0, -84), "OATH: %s" % text, col, 15)


func on_enemy_died(e) -> void:
	e.show_fall()
	shots.wildfire(e)
	if e.copy:
		# A doubled enemy drops nothing and gives no kill credit.
		fx.burst(e.position, e.body_color, 5, 90.0)
		return
	run.kills += 1
	ground.on_kill(e)
	if run.borrowed_time and has_clock():
		# Borrowed Time: each kill buys a little more clock.
		if clock_left < clock_total:
			fx.accent(e.position, Vector2(0, -19), ItemFX.Cue.HOURGLASS)
		clock_left = minf(clock_total, clock_left + TuneS.BORROW_PER_KILL)
	if run.kiln_bursts and e.status.burning():
		# Kilnborn: the burning burst when they fall.
		var st = e.status
		shots.blast(e.position, st.burn_per_stack * st.burn_stacks * BalanceS.KILN_BURST_SECONDS, e)
	# What it leaves behind; a Splitter's balls go on with its pieces.
	if not director.fallen(e):
		pickups.scatter(e.position, e.ball_drop)
	if e.is_elite:
		run.elite_kills += 1
		if run.elite_heal > 0.0 and hero.alive and run.hp < run.max_hp:
			run.heal(run.elite_heal)
			fx.burst(hero.position, Color("70ffc2"), 7, 85.0)
		fx.burst(e.position, Color(1.0, 0.82, 0.24), 14, 160.0)
		Sfx.play("elite_die", 0.06)
		Sfx.buzz(25)
	else:
		fx.burst(e.position, e.body_color, 7, 110.0)
		Sfx.play("peon_die", 0.2, -6.0)
	# Death splits (e.g. sporelings burst into mites).
	for child_kind in e.def.get("split_into", []):
		spawn_reinforcement(
			str(child_kind),
			e.position + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-12.0, 12.0)),
			e.stat_wave
		)


func on_boss_died(fallen) -> void:
	if state != "fight":
		return
	fallen.show_fall()
	for other in wardens:
		if other.alive:
			boss = other
			return
	boss = fallen
	if run.autoplay:
		print(
			(
				"AUTOPLAY: boss killed in %.1fs, damage %d, hp %d/%d"
				% [_wave_t, int(run.wave_damage), int(run.hp), int(run.max_hp)]
			)
		)
	for h in hazards:
		h.done = true
	hostile.fade()
	pickups.scatter(boss.position, BalanceS.BOSS_BALL_DROP)
	fx.shake(14.0)
	fx.floater(
		boss.position,
		"%s BALLS DROPPED" % BalanceS.fmt(BalanceS.BOSS_BALL_DROP),
		Color(1.0, 0.82, 0.24),
		24
	)
	fx.burst(boss.position, Color(1.0, 0.6, 0.3), 40, 260.0)
	for e in enemies:
		e.alive = false
	for b in enemy_bullets + bullets:
		b.alive = false
	state = "boss_dead"
	_end_t = 1.4
	Sfx.play("elite_die")
	Sfx.buzz(120)


func on_hero_died() -> void:
	if run.autoplay:
		print("AUTOPLAY: hero died on wave %d after %.1fs" % [wave, _wave_t])
	hero.show_fall()
	hero.visible = false
	fx.shake(12.0)
	fx.burst(hero.position, Color(0.45, 0.85, 1.0), 30, 240.0)
	state = "hero_dead"
	_end_t = 1.2


# ---------------------------------------------------------------- drawing


func _draw() -> void:
	var biome := BalanceS.biome_for_wave(run.biomes, wave)
	var tint: Color = biome["tint"]
	# Banner.
	if state == "banner":
		var font := preload("res://assets/font/DMSans_700Bold.ttf")
		var a := clampf(_banner_t / 0.4, 0.0, 1.0)
		_draw_center_text(
			font, _biome_banner, BalanceS.DESIGN_H * 0.36, 20, Color(tint.r, tint.g, tint.b, a)
		)
		var col := Color(1.0, 0.35, 0.35, a) if _is_boss_wave else Color(1, 1, 1, a)
		if director.corrupt:
			col = Color(0.8, 0.6, 1.0, a)
		_draw_center_text(font, _banner_text, BalanceS.DESIGN_H * 0.42, 36, col)


func _draw_center_text(font: Font, text: String, y: float, size: int, col: Color) -> void:
	if text == "":
		return
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2((BalanceS.DESIGN_W - w) * 0.5, y) - position
	draw_string(font, pos + Vector2(2, 2), text, 0, -1, size, Color(0, 0, 0, col.a * 0.6))
	draw_string(font, pos, text, 0, -1, size, col)
