extends RefCounted
## The shot pipeline's arena side (docs/PLAYTEST2_PLAN.md section 4): a
## shot's flight traits at spawn, and what a landed hit sets off. Shots and
## shards set off everything; blasts, chain arcs, burns and thorns only burn
## and chill (they never set off more blasts or arcs), spawned hits chill at
## half strength, and each step has a budget of blasts and arcs, so no item
## mix can run away (section 4c, rule 5).

const BalanceS := preload("res://src/balance.gd")
const BulletS := preload("res://src/combat/bullet.gd")

var arena = null
var run = null
## The per-step budget (Balance.BLASTS_PER_FRAME, ...) and the gap between
## self-blasts.
var _blasts_left := 0
var _chains_left := 0
var _self_blast_t := 0.0


func begin_step(dt: float) -> void:
	_blasts_left = BalanceS.BLASTS_PER_FRAME
	_chains_left = BalanceS.CHAINS_PER_FRAME
	_self_blast_t = maxf(0.0, _self_blast_t - dt)


func hit(b, e) -> void:
	## A shot (or shard) lands on e: damage, then the on-hit payloads.
	var crit: bool = b.sure_crit or arena.rng.randf() < run.crit_chance
	var dmg: float = b.dmg * (run.crit_mult if crit else 1.0)
	if crit:
		run.crits += 1
		if run.crit_gold and run.crit_gold_earned < BalanceS.CRIT_GOLD_MAX:
			run.crit_gold_earned += 1
			run.bonus_gold += 1
	if run.executioner and e.is_elite:
		dmg *= run.executioner_mult
	if e.is_elite and not e.is_boss:
		dmg *= run.elite_dmg_mult
	if run.hollow_points and e.hp >= e.max_hp:
		dmg *= 1.3
	e.take_hit(dmg, crit)
	if b.charged:
		b.charged = false
		arena.fx.burst(e.position, Color("ff8138"), 12, 170.0)
		for other in _targets():
			if other.alive and other.position.distance_to(e.position) < run.burst_radius:
				other.take_hit(b.dmg * run.burst_mult, false)
	Sfx.play("hit", 0.15, -10.0)
	_statuses(e, dmg, b.gen > 0)
	if run.blast > 0:
		blast(e.position, dmg * blast_share(), e)
	if run.chain > 0:
		_chain(e, dmg * BalanceS.CHAIN_SHARE)
	if b.gen == 0 and (run.split > 0 or run.splitshot):
		_spawn_shards(b, e)


func _targets() -> Array:
	## Enemies past their spawn-in, and the boss.
	return arena._live_targets()


func _statuses(e, dmg: float, spawned := false) -> void:
	## Burn first, then chill: a chill puts the burn out (rule 3).
	if not e.alive:
		return
	if run.burn > 0:
		e.status.add_burn(dmg * BalanceS.BURN_SHARE * run.burn)
	if run.chill > 0 and e.status.add_chill(run.chill, spawned):
		arena.fx.burst(e.position, Color(0.7, 0.9, 1.0), 8, 90.0)
		Sfx.play("freeze", 0.1, -6.0)


func blast_share() -> float:
	return BalanceS.BLAST_SHARE + BalanceS.BLAST_SHARE_STEP * (run.blast - 1)


func blast_radius(dmg: float) -> float:
	## Bigger hits, bigger blasts.
	return minf(
		BalanceS.BLAST_RADIUS_MAX,
		BalanceS.BLAST_RADIUS + BalanceS.BLAST_RADIUS_PER_ROOT * sqrt(maxf(0.0, dmg))
	)


func blast(pos: Vector2, dmg: float, skip = null, radius := -1.0) -> void:
	## An explosion: dmg to every enemy in the radius (but `skip`, already
	## hit) and the hero too, unless blast-proof.
	if dmg <= 0.0:
		return
	if _blasts_left <= 0:
		run.blasts_dropped += 1
		return
	_blasts_left -= 1
	var r := radius if radius > 0.0 else blast_radius(dmg)
	arena.fx.ring(pos, r, Color(1.0, 0.55, 0.2))
	arena.fx.burst(pos, Color(1.0, 0.6, 0.25), 6, 120.0)
	Sfx.play("blast", 0.2, -6.0)
	for other in _targets():
		if other == skip or not other.alive:
			continue
		if other.position.distance_to(pos) < r + other.radius:
			# Frozen enemies shatter: double damage (rule 3).
			var frozen: bool = other.status.frozen()
			other.take_hit(dmg * (BalanceS.FROZEN_BLAST_MULT if frozen else 1.0), false)
			_statuses(other, dmg, true)
	if arena.hero.alive and arena.hero.position.distance_to(pos) < r + arena.hero.radius():
		self_blast()


func self_blast() -> void:
	## Your own blast caught you: a share of max HP, at most every
	## SELF_BLAST_GAP seconds. A ward takes it like any hit.
	if run.blast_proof or _self_blast_t > 0.0:
		return
	_self_blast_t = BalanceS.SELF_BLAST_GAP
	run.self_blasts += 1
	arena.hero.self_hit(run.max_hp * BalanceS.SELF_BLAST_FRAC)


func _chain(from_e, dmg: float) -> void:
	## Arcs from the enemy hit to the nearest others in reach, one per copy.
	var near: Array = []
	for other in _targets():
		if other == from_e or not other.alive:
			continue
		var d: float = other.position.distance_to(from_e.position)
		if d < BalanceS.CHAIN_REACH:
			near.append([d, other])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(run.chain, near.size()):
		if _chains_left <= 0:
			return
		_chains_left -= 1
		var other = near[i][1]
		arena.fx.zap(from_e.position, other.position, Color(1.0, 0.95, 0.5))
		Sfx.play("zap", 0.2, -10.0)
		other.take_hit(dmg, false)
		_statuses(other, dmg, true)


func lob_burst(b) -> void:
	## A lobbed shell lands: the enemy nearest the point takes the shot's
	## hit (and its payloads); everything else in LOB_RADIUS takes the
	## shell's damage and statuses, so with Blast Caps a crowd is hit by the
	## shell and then by the blast. Its burst catches the hero like any
	## blast. A boomerang shell then flies back to land at the hero's feet.
	var r := BalanceS.LOB_RADIUS
	arena.fx.ring(b.position, r, Color(1.0, 0.7, 0.3))
	arena.fx.burst(b.position, Color(1.0, 0.75, 0.35), 8, 130.0)
	Sfx.play("blast", 0.2, -8.0)
	var caught: Array = []
	for e in _targets():
		if e.alive and e.position.distance_to(b.position) < r + e.radius:
			caught.append([e.position.distance_to(b.position), e])
	caught.sort_custom(func(x, y): return x[0] < y[0])
	for k in caught.size():
		var e = caught[k][1]
		if not e.alive:
			continue
		if k == 0:
			hit(b, e)
		else:
			var crit: bool = arena.rng.randf() < run.crit_chance
			e.take_hit(b.dmg * (run.crit_mult if crit else 1.0), crit)
			_statuses(e, b.dmg, true)
	if arena.hero.alive and arena.hero.position.distance_to(b.position) < r + arena.hero.radius():
		self_blast()
	if b.boomerang and not b.returning and b.mode == "lob":
		b.relaunch_home()
	else:
		b.alive = false


func storm_strike() -> void:
	## Stormcaller: lightning on the toughest enemy in sight.
	var best = null
	for e in _targets():
		if not e.alive or (e.get("spawn_t") != null and e.spawn_t > 0.0):
			continue
		if e.position.distance_to(arena.hero.position) > BalanceS.STORM_REACH:
			continue
		if best == null or e.hp > best.hp:
			best = e
	if best == null:
		return
	var dmg: float = run.dmg * BalanceS.STORM_MULT
	arena.fx.zap(arena.hero.position, best.position, Color(0.6, 0.9, 1.0))
	arena.fx.burst(best.position, Color(0.6, 0.9, 1.0), 10, 150.0)
	Sfx.play("hit", 0.1, -2.0)
	best.take_hit(dmg, false)
	_statuses(best, dmg, true)
	if run.chain > 0:
		_chain(best, dmg * BalanceS.CHAIN_SHARE)


func _spawn_shards(src, hit_e) -> void:
	## Splinter: a landed shot bursts into shards (two, plus one per extra
	## copy) that carry its other traits; shards never split again and skip
	## the enemy that spawned them.
	if arena.bullets.size() >= BalanceS.SHOT_CAP:
		return
	var n := 1 + maxi(1, run.split)
	for i in n:
		var ang := lerpf(-0.6, 0.6, float(i) / float(n - 1))
		var dir: Vector2 = src.vel.normalized() if src.vel.length() > 1.0 else Vector2.RIGHT
		var s = spawn(
			src.position,
			dir.rotated(ang) * maxf(src.vel.length(), run.bullet_speed) * 0.9,
			src.dmg * BalanceS.SHARD_SHARE,
			maxf(2.5, src.radius * 0.8),
			0,
			false,
			false,
			1,
			hit_e
		)
		s.range_left = minf(s.range_left, BalanceS.SHOT_RANGE * 0.4)


func spawn(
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
	## A player shot with the run's flight and payload traits. gen 1 is a
	## shard (no lob or orbit); `skip` is an enemy it may not hit; `reach`
	## is how far a lob should land (the target's distance).
	var b := BulletS.new()
	b.position = pos
	b.prev_position = pos
	b.vel = vel
	b.dmg = dmg
	b.radius = radius
	b.pierce_left = pierce
	b.charged = charged
	b.sure_crit = sure_crit
	b.gen = gen
	b.hero = arena.hero
	b.arena = arena
	b.range_left = run.shot_range
	b.bounces_left = maxi(run.bounces, 1 if run.ricochet else 0)
	b.homing = run.homing
	b.phasing = run.phasing
	b.boomerang = run.boomerang and gen == 0
	b.tint = shot_tint()
	if skip != null:
		b.mark_hit(skip.get_instance_id())
	if gen == 0 and run.lob and run.orbit > 0:
		# Lob beats Orbit, Orbit bends it: the shell circles, then drops.
		b.mode = "lob_orbit"
		b.orbit_r = BalanceS.LOB_ORBIT_RADIUS
		b.orbit_left = BalanceS.LOB_ORBIT_TIME
		b.orbit_angle = vel.angle()
		b.position = arena.hero.position + Vector2.from_angle(b.orbit_angle) * b.orbit_r
		b.prev_position = b.position
	elif gen == 0 and run.lob:
		b.mode = "lob"
		b.lob_from = pos
		var dist := reach if reach > 0.0 else BalanceS.LOB_REACH
		b.lob_to = pos + vel.normalized() * clampf(dist, 40.0, BalanceS.LOB_REACH)
	elif gen == 0 and run.orbit > 0:
		b.mode = "orbit"
		b.orbit_r = BalanceS.ORBIT_RADIUS + BalanceS.ORBIT_RING_STEP * (run.orbit - 1)
		b.orbit_angle = vel.angle()
		b.position = arena.hero.position + Vector2.from_angle(b.orbit_angle) * b.orbit_r
		b.prev_position = b.position
	b.z_index = 4
	arena.add_shot(b)
	if b.mode != "straight" and b.mode != "orbit":
		return b
	# Point-blank targets overlap the muzzle position; resolve immediately.
	# (Shards start where a shot already was.)
	var from_hero := gen == 0 and not b.phasing and b.mode == "straight"
	if from_hero and arena.terrain.blocked(arena.hero.position, pos, radius):
		b.alive = false
	else:
		arena._bullet_hit_pass(b)
	return b


func shot_tint() -> Color:
	## A shot shows its strongest payload.
	if run.blast > 0 or run.lob:
		return Color(1.0, 0.55, 0.25)
	if run.burn > 0:
		return Color(1.0, 0.68, 0.3)
	if run.chill > 0:
		return Color(0.62, 0.88, 1.0)
	if run.chain > 0:
		return Color(1.0, 1.0, 0.62)
	if run.phasing:
		return Color(0.78, 0.62, 1.0)
	return Color(1.0, 0.93, 0.55)
