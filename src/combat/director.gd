extends RefCounted
## The F4 threats' part of the fights (docs/THREATS_PLAN.md): who comes in a
## wave, which elites carry powers, the extras (Mimic and Ball Thief) and
## the corrupted waves. The arena makes one per block of waves. Its rolls
## have their own generator, so a seeded run without threats stays the same.

const BalanceS := preload("res://src/balance.gd")
const ThreatsS := preload("res://src/threats.gd")

var arena = null
var run = null
var ring := 1
var rng := RandomNumberGenerator.new()
## This block's plan (0: none): the Ball Thief's wave and the corrupted one.
var thief_wave := 0
var corrupt_wave := 0
## Is the current wave the corrupted one?
var corrupt := false
## Elites with two powers or more so far in this corrupted wave.
var _doubles := 0
## Seconds until the Ball Thief comes (below 0: none on its way).
var _thief_t := -1.0
var _look_t := 0.0
## Fractional carry spaces the new shooters out even in a small wave.
var _armed_share := 0.0
var _gun_index := 0


func setup(arena_ref) -> void:
	arena = arena_ref
	run = arena.run
	ring = run.threat_ring
	if arena.fixed_seed != 0:
		rng.seed = hash("threats %d" % arena.fixed_seed)
	else:
		rng.randomize()
	var waves := ThreatsS.block_waves(run.wave, run.dropper_waves(), run.wave_count)
	thief_wave = _pick(waves, ThreatsS.RING_ENEMIES, ThreatsS.THIEF_CHANCE)
	waves.erase(thief_wave)
	waves = waves.filter(func(w): return w >= ThreatsS.CORRUPT_FROM_WAVE)
	corrupt_wave = _pick(waves, ThreatsS.RING_NIGHT, ThreatsS.CORRUPT_CHANCE)


func _pick(waves: Array, from_ring: int, chance: float) -> int:
	if ring < from_ring or waves.is_empty() or rng.randf() >= chance:
		return 0
	return waves[rng.randi_range(0, waves.size() - 1)]


# ---------------------------------------------------------------- a wave


func build_queue(w: int) -> Array:
	## Who comes in wave w: the biome's kinds, shuffled with the arena's
	## generator, then some elites give way to a Splitter or a Magnet.
	var queue: Array = []
	if w >= run.wave_count:
		return queue
	var biome := BalanceS.biome_for_wave(run.biomes, w)
	var peons: Array = biome["peons"]
	var elites: Array = biome["elites"]
	var dice: RandomNumberGenerator = arena.rng
	for i in BalanceS.peon_count(w):
		queue.append(peons[dice.randi_range(0, peons.size() - 1)])
	for i in BalanceS.elite_count(w, run.wave_count):
		queue.append(elites[dice.randi_range(0, elites.size() - 1)])
	# Fisher-Yates with the arena rng, so seeded runs stay reproducible.
	for i in range(queue.size() - 1, 0, -1):
		var j := dice.randi_range(0, i)
		var tmp = queue[i]
		queue[i] = queue[j]
		queue[j] = tmp
	if ring >= ThreatsS.RING_ENEMIES and w >= ThreatsS.POWER_FROM_WAVE:
		_cast(queue)
	return queue


func _cast(queue: Array) -> void:
	var splitters := 0
	var magnets := 0
	for i in queue.size():
		if BalanceS.enemy_def(queue[i])["class"] != "elite":
			continue
		var roll := rng.randf()
		if roll < ThreatsS.SPLITTER_SHARE:
			if splitters < ThreatsS.SPLITTER_PER_WAVE:
				splitters += 1
				queue[i] = "splitter"
		elif roll < ThreatsS.SPLITTER_SHARE + ThreatsS.MAGNET_SHARE:
			if ring >= ThreatsS.RING_MAGNET and magnets < 1:
				magnets += 1
				queue[i] = "magnet"


func next_kind(kind: String) -> String:
	## One Magnet on the field at a time: a second one's place goes to one
	## of the biome's own elites.
	if kind != "magnet" or magnet() == null:
		return kind
	var elites: Array = BalanceS.biome_for_wave(run.biomes, arena.wave)["elites"]
	return elites[rng.randi_range(0, elites.size() - 1)]


func wave_started(w: int) -> void:
	_armed_share = 0.5
	corrupt = w == corrupt_wave
	if w == thief_wave:
		_thief_t = ThreatsS.THIEF_AT
	if corrupt:
		_doubles = 0
		run.corrupt_waves += 1
		arena.threat_met.emit("corrupt")


func arrived(e) -> void:
	## Only wave peons get sidearms. Keep drops, summons and threat rolls intact.
	if not e.is_elite and e.def["behavior"] in ["chase", "weave", "hop"]:
		_armed_share += minf(0.55, 0.30 + 0.02 * (arena.wave - 1))
		if _armed_share >= 1.0:
			_armed_share -= 1.0
			e.sidearm = true
			# Alternate aimed fire with a beam or mortar across ordinary waves.
			e.weapon = [0, 1, 0, 2][_gun_index % 4]
			_gun_index += 1
	## An enemy from the wave's queue: an elite may carry powers, and in a
	## corrupted wave they all do.
	if not e.is_elite:
		return
	var n := 0
	if rng.randf() < ThreatsS.power_chance(ring, arena.wave):
		n = ThreatsS.power_count(ring, rng.randf())
	if corrupt:
		n = maxi(n, ThreatsS.CORRUPT_POWERS)
	if n <= 0:
		return
	# Limits: what is on the field must stay readable.
	var triples := 0
	var molten := 0
	for other in arena.enemies:
		if other.alive and other.powers != null:
			triples += 1 if other.powers.list.size() > 2 else 0
			molten += 1 if other.powers.has("molten") else 0
	if triples >= ThreatsS.TRIPLES:
		n = mini(n, 2)
	if corrupt and _doubles >= ThreatsS.CORRUPT_DOUBLES:
		n = 1
	var barred: Array = ["molten"] if molten >= ThreatsS.MOLTEN_ALIVE else []
	e.give_powers(ThreatsS.roll_powers(e.kind, n, rng, barred))
	if e.powers != null and e.powers.list.size() > 1:
		_doubles += 1


func step(dt: float) -> void:
	if _thief_t >= 0.0:
		_thief_t -= dt
		# A field running dry brings it early, so it never arrives alone.
		var dry: bool = arena._spawn_queue.is_empty()
		if _thief_t < 0.0 or (dry and arena.field_count() <= ThreatsS.THIEF_FEW):
			_send_thief()
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.25
		_look()


func holds_wave() -> bool:
	## The last enemies fell before the Ball Thief came: it comes now.
	if _thief_t < 0.0:
		return false
	_send_thief()
	return true


func _send_thief() -> void:
	_thief_t = -1.0
	arena._spawn_enemy("thief", arena._edge_point())
	arena.add_clock(ThreatsS.EXTRA_CLOCK)
	run.thieves += 1
	arena.fx.floater(arena.hero.position + Vector2(0, -64), "BALL THIEF!", Color("d9b8ff"), 24)
	Sfx.play("thief_laugh")


func _look() -> void:
	## What has come into view for the first time this fight (the tips).
	var view := Rect2(arena.camera_origin, arena.VIEW.size)
	for e in arena.enemies:
		if e.seen or e.disguised or not e.alive or not view.has_point(e.position):
			continue
		e.seen = true
		if ThreatsS.TIPS.has(e.kind):
			arena.threat_met.emit(e.kind)
		if e.powers != null:
			for id: String in e.powers.list:
				arena.threat_met.emit(id)


# ---------------------------------------------------------------- a kill


func fallen(e) -> bool:
	## True when this handled the balls it carried.
	arena.dark.fallen(e)
	if e.powers != null:
		e.powers.fell()
	if e.brain != null:
		e.brain.fell()
	if e.def.has("pieces"):
		_split(e)
		return true
	if e.is_elite and e.kind not in ThreatsS.EXTRAS:
		_maybe_mimic(e)
	return false


func _split(e) -> void:
	## The Splitter breaks in two, and each half in two again. What it
	## carried goes with the pieces; one the field has no room for drops its
	## share where it would have stood.
	var kind: String = e.def["pieces"]
	var away: Vector2 = e.position - arena.hero.position
	var side := away.normalized().orthogonal() if away.length() > 0.01 else Vector2.RIGHT
	var left: int = e.ball_drop
	for i in 2:
		var share := (left + 1) / 2 if i == 0 else left
		left -= share
		if arena.alive_enemy_count() >= BalanceS.ALIVE_CAP:
			arena.pickups.scatter(e.position, share)
		else:
			var p = arena._spawn_enemy(kind, e.position, e.stat_wave)
			p.position = e.position
			p.ball_drop = share
			p.throw_out(side * ThreatsS.SPLIT_THROW, ThreatsS.SPLIT_REST)
		side = -side


func _maybe_mimic(e) -> void:
	## One of the balls that fly out may be a Mimic, a little apart from the
	## heap and never at the hero's feet.
	if ring < ThreatsS.RING_ENEMIES or arena.wave < ThreatsS.POWER_FROM_WAVE:
		return
	if rng.randf() >= ThreatsS.MIMIC_CHANCE:
		return
	for other in arena.enemies:
		if other.alive and other.kind == "mimic":
			return
	if arena.alive_enemy_count() >= BalanceS.ALIVE_CAP:
		return
	var from := rng.randf() * TAU
	for i in 8:
		var far := rng.randf_range(ThreatsS.MIMIC_NEAR, ThreatsS.MIMIC_FAR)
		var off := Vector2.from_angle(from + TAU * i / 8.0) * far
		var at: Vector2 = arena.terrain.free_point(e.position + off, 12.0)
		if at.distance_to(arena.hero.position) < ThreatsS.MIMIC_REACH * 2.0:
			continue
		if at.distance_to(e.position) < ThreatsS.MIMIC_NEAR - 8.0:
			continue
		var m = arena._spawn_enemy("mimic", e.position, e.stat_wave)
		m.position = e.position
		m.throw_out(at - e.position, arena.pickups.LAND_TIME)
		arena.add_clock(ThreatsS.EXTRA_CLOCK)
		run.mimics += 1
		return


func wave_cleared(in_time: bool) -> void:
	## A corrupted wave cleared in time leaves a Night Cache, one a run,
	## paid when the run ends, won or lost.
	if corrupt and in_time:
		run.corrupt_clean += 1
	if corrupt and in_time and run.night_caches < ThreatsS.CACHES:
		run.night_caches += 1
		var at: Vector2 = arena.hero.position + Vector2(0, -72)
		arena.fx.floater(at, "NIGHT CACHE!", Color("c9a6ff"), 24)
		arena.fx.burst(arena.hero.position, Color("c9a6ff"), 24, 200.0)
		Sfx.play("second_wind", 0.0, -2.0)
	corrupt = false


# ---------------------------------------------------------------- asking


func _find(kind: String):
	for e in arena.enemies:
		if e.alive and e.kind == kind:
			return e
	return null


func magnet():
	return _find("magnet") if ring >= ThreatsS.RING_ENEMIES else null


func thief():
	return _find("thief") if ring >= ThreatsS.RING_ENEMIES else null


func field_magnet():
	## The Magnet whose field is on now, for this step's shots.
	var m = magnet()
	return m.brain if m != null and m.brain.on() else null


func only(e) -> bool:
	## Is e the last one left (a Mimic lying in wait doesn't count)?
	if not arena._spawn_queue.is_empty() or arena.snooze_t > 0.0 or _thief_t >= 0.0:
		return false
	for other in arena.enemies:
		if other == e or not other.alive:
			continue
		if other.brain == null or not other.brain.waiting():
			return false
	return true
