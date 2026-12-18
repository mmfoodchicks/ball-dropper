extends Node
## The pair report (docs/ITEM_WEB.md section 4): lets the game speak about
## item combinations instead of us planning them. Each trial gives a plain
## Ranger some items and runs 20 s against a fixed crowd of tough enemies,
## once standing in contact and once kiting in a circle, then writes damage
## per second, self-damage, damage taken, peak shots and dropped blasts to
## a CSV. It flags only what breaks the game (section 4): load, runaways,
## suicides and unkillable builds. Script errors show in the log.
##
## godot --headless --fixed-fps 60 --path . tests/pairs.tscn -- --pairs=MODE
##   MODE: full (every pair; the default, and the run to do after any item
##         change: about five minutes), singles (each item alone, at one copy
##         and at its most copies), or an item id (that item against every
##         other).
##   --out=PATH for the CSV (default user://pairs.csv).

const Game := preload("res://main.tscn")
const Pool := preload("res://src/upgrades.gd")
const Bank := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")

const TIME := 20.0
const DT := 1.0 / 60.0
const CROWD := 8
const CROWD_HP := 1000000.0
const KITE_RADIUS := 220.0
## Stages that act in the arena (Sieve items do nothing here).
const STAGES := ["pattern", "feed", "flight", "hit", "body", "companion"]
const TERRAIN_SEED := 20261218

var game
var arena
var hero
var run
var _spot := Vector2.ZERO
var _rows: Array = []
var _single_dps := {}
var _start_hp := {}


func _ready() -> void:
	var mode := "full"
	var out := "user://pairs.csv"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--pairs="):
			mode = arg.trim_prefix("--pairs=")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	game = Game.instantiate()
	add_child(game)
	for i in 5:
		await get_tree().process_frame
	Meta.wipe()
	game.start_run("ranger")
	for i in 5:
		await get_tree().process_frame
	arena = game.arena
	run = game.run
	hero = arena.hero
	arena.external_stepping = true
	arena.state = "fight"
	arena.clock_total = 0.0
	# The arena lays out its crates from a fresh random seed each game, so
	# every report measured on a different map (two runs of the same code
	# differed on most rows). One fixed map makes the report repeatable.
	arena.terrain.build(TERRAIN_SEED)
	_spot = _open_spot()

	var ids: Array = []
	for def: Dictionary in Pool.POOL:
		if str(def["stage"]) in STAGES:
			ids.append(str(def["id"]))
	# Singles first: every flag compares against them.
	for id: String in ids:
		await _trial_both([id])
		var most := Pool.max_stacks(Pool.find(id))
		if most > 1:
			var many: Array = []
			for k in most:
				many.append(id)
			await _trial_both(many)
	if mode != "singles":
		for pair: Array in _pairs(mode, ids):
			await _trial_both(pair)
	_write(out)
	get_tree().quit()


func _pairs(mode: String, ids: Array) -> Array:
	var all: Array = []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if mode == "full" or mode in [ids[i], ids[j]]:
				all.append([ids[i], ids[j]])
	return all


func _trial_both(items: Array) -> void:
	for style: String in ["contact", "kite"]:
		_rows.append(_trial(items, style))
		# Let a frame pass so freed shots, enemies and effects really go:
		# thousands of trials in one frame ran the engine out of IDs.
		await get_tree().process_frame


func _trial(items: Array, style: String) -> Dictionary:
	_reset(items, style)
	var hp0: float = run.hp
	var refills := 0
	var peak := 0
	var steps := int(TIME / DT)
	for i in steps:
		var move := Vector2.ZERO
		if style == "kite":
			var off: Vector2 = hero.position - _spot
			var tangent := Vector2(-off.y, off.x).normalized()
			move = (tangent + off.normalized() * (KITE_RADIUS - off.length()) / 60.0).normalized()
		arena.shots.begin_step(DT)
		hero.step(DT, move, Vector2.ZERO)
		if run.doubling_gate:
			arena.step_gate(DT)
		arena.pals.step(DT)
		for e in arena.enemies.duplicate():
			if e.alive:
				e.step(DT)
		arena._step_bullets(DT)
		_note_copies()
		arena._cleanup()
		peak = maxi(peak, arena.bullets.size())
		if not hero.alive or run.hp < 1.0:
			# Keep measuring: note the death and stand back up.
			refills += 1
			hero.alive = true
			run.hp = run.max_hp
			arena.state = "fight"
	var dealt := 0.0
	for e in arena.enemies:
		# A Doubling Gate copy starts as hurt as its original: count only
		# what it took after that (second reviewer).
		dealt += float(_start_hp.get(e.get_instance_id(), CROWD_HP)) - e.hp
	var key := "+".join(items)
	var dps := dealt / TIME
	if items.size() == 1 or (items.size() > 1 and items.count(items[0]) == items.size()):
		_single_dps["%s|%s" % [key, style]] = dps
	var row := {
		"items": key,
		"style": style,
		"dps": snappedf(dps, 0.1),
		"self": snappedf(run.self_damage, 0.1),
		"taken": snappedf(run.damage_taken, 0.1),
		"deaths": refills,
		"peak_shots": peak,
		"blasts_dropped": run.blasts_dropped,
		"flags": "",
	}
	var flags: Array = []
	if peak >= Bank.SHOT_CAP or run.blasts_dropped >= int(steps * 0.9):
		flags.append("load")
	if items.size() == 2 and items[0] != items[1]:
		var best := maxf(
			float(_single_dps.get("%s|%s" % [items[0], style], 0.0)),
			float(_single_dps.get("%s|%s" % [items[1], style], 0.0))
		)
		if best > 0.0 and dps > 4.0 * best:
			flags.append("runaway")
	if run.self_damage > 0.5 * run.max_hp:
		flags.append("suicide")
	if style == "contact" and refills == 0 and run.hp >= hp0 - 0.01:
		flags.append("unkillable")
	row["flags"] = " ".join(flags)
	return row


func _reset(items: Array, style: String) -> void:
	## A plain Ranger with just these items, and a fresh crowd around the
	## spot. The kiter starts on its circle, the stander in the middle.
	for e in arena.enemies:
		e.alive = false
	for b in arena.bullets:
		b.alive = false
	for b in arena.enemy_bullets:
		b.alive = false
	arena._cleanup()
	if arena.gate != null:
		arena.gate.queue_free()
		arena.gate = null
	arena.shots._self_blast_t = 0.0
	_start_hp.clear()
	arena.pals.bodies.clear()
	arena.pals.parcels.clear()
	arena.pals.courier = {}
	arena.pals._courier_in = -1.0
	arena.pals._medic_t = 0.0
	# A death in the trial before leaves the arena "hero_dead", and the
	# companions only act in a fight.
	arena.state = "fight"
	run.picked_upgrades = []
	run.granted_upgrades = []
	run.second_wind_ready = false
	Pool.recompute(run)
	for id: String in items:
		Pool.apply(run, id)
	run.hp = run.max_hp
	for f: String in ["self_damage", "damage_taken", "wave_damage"]:
		run.set(f, 0.0)
	for f: String in ["blasts_dropped", "self_blasts", "crits"]:
		run.set(f, 0)
	arena.rng.seed = 1234
	hero.alive = true
	hero.position = _spot + (Vector2(KITE_RADIUS, 0.0) if style == "kite" else Vector2.ZERO)
	hero.iframes = 0.0
	hero._firing = false
	hero._storm_t = 0.0
	hero._wild = null
	# Nothing carried over from the trial before (the order of trials
	# differs between the full and singles runs).
	hero._fire_acc = 0.0
	hero._no_dmg_t = 99.0
	hero._aim = Vector2.RIGHT
	hero.heat = 0.0
	hero._feed_acc = 0.0
	hero.last_move = Vector2.ZERO
	hero.moving = false
	run.volleys = 0
	# Batch 2 (D4a-i): each trial starts like a wave (Clean Barrel full).
	hero.velocity = Vector2.ZERO
	hero.spotless_t = 0.0
	hero.clean_left = TuneS.CLEAN_VOLLEYS if run.clean_barrel else 0
	hero._echoes.clear()
	hero._spiral = 0.0
	hero._burst_left = 0
	hero._burst_t = 0.0
	arena.shots.grab = ""
	arena.shots._stare_id = 0
	arena.shots._stare_n = 0
	# Batch 2 (D4a-ii): no charges, timers or stomps carried over; Pocket
	# Shield's charge as a wave starts.
	hero.blocks = 0
	hero._brim = 0.0
	hero._stride_t = 0.0
	hero.skittish_t = 0.0
	hero._stomp_d = 0.0
	hero._headlong = false
	hero._walled = false
	run.overheal = 0.0
	if run.pocket_shield:
		hero.add_block()
	# D4b-i: an empty ground (no fire, walls or afterimage).
	arena.ground.fires.clear()
	arena.ground.walls.clear()
	arena.ground.decoy = null
	arena.ground._image_t = 0.0
	arena.ground._kills = 0
	arena.ground._trail_d = 0.0
	arena.ground._last = Vector2.INF
	arena.snooze_t = 0.0
	# D4b-ii: no Ball Rush stacks.
	arena.hero.rush_piles = 0
	arena.hero.rush_t = 0.0
	for k in CROWD:
		var at := _spot + Vector2.from_angle(TAU * k / CROWD) * 160.0
		arena._spawn_enemy("scrapper", at)
		var e = arena.enemies.back()
		e.position = at
		e.spawn_t = 0.0
		# Max HP stays the enemy's own: Blight reads it (a share a second),
		# and at the crowd's padding it ran away (second reviewer).
		e.hp = CROWD_HP
		_start_hp[e.get_instance_id()] = CROWD_HP


func _note_copies() -> void:
	## Each new Doubling Gate copy's starting hp, the step it appears.
	for e in arena.enemies:
		var k: int = e.get_instance_id()
		if not _start_hp.has(k):
			_start_hp[k] = e.hp


func _open_spot() -> Vector2:
	## A point with no cover within 300 px in any direction.
	for gy in range(4, 30):
		for gx in range(3, 20):
			var p := Vector2(gx * 120.0, gy * 120.0)
			var clear := true
			for k in 16:
				var to := p + Vector2.from_angle(TAU * k / 16.0) * 300.0
				if not Bank.ARENA_RECT.grow(-20).has_point(to) or arena.terrain.blocked(p, to, 6):
					clear = false
					break
			if clear:
				return p
	return Bank.ARENA_RECT.get_center()


func _write(path: String) -> void:
	var cols := [
		"items", "style", "dps", "self", "taken", "deaths", "peak_shots", "blasts_dropped", "flags"
	]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_line(",".join(cols))
	var flagged := 0
	for row: Dictionary in _rows:
		var cells: Array = []
		for c: String in cols:
			cells.append(str(row[c]))
		file.store_line(",".join(cells))
		if str(row["flags"]) != "":
			flagged += 1
			print("PAIRS FLAG: %s (%s) %s" % [row["items"], row["style"], row["flags"]])
	file.close()
	print(
		(
			"PAIRS: %d trials, %d flagged, written to %s"
			% [_rows.size(), flagged, ProjectSettings.globalize_path(path)]
		)
	)
