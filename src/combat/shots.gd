extends RefCounted
## The shot pipeline's arena side (docs/PLAYTEST2_PLAN.md section 4): a
## shot's flight traits at spawn, and what a landed hit sets off. Shots and
## shards set off everything; blasts, chain arcs, burns and thorns only burn
## and chill (they never set off more blasts or arcs), spawned hits chill at
## half strength, and each step has a budget of blasts and arcs, so no item
## mix can run away (section 4c, rule 5).

const ItemFX := preload("res://src/fx/item_fx.gd")
const BalanceS := preload("res://src/balance.gd")
const TuneS := preload("res://src/item_tuning.gd")
const BulletS := preload("res://src/combat/bullet.gd")

var arena = null
var run = null
## The per-step budget (Balance.BLASTS_PER_FRAME, ...) and the gap between
## self-blasts.
var _blasts_left := 0
var _chains_left := 0
var _self_blast_t := 0.0
## The live bonus a shard takes from the shot that burst (set just before
## the shards spawn).
var _carry_live := 0.0
## Grab Bag: the payload this volley carries ("" when none; hero.gd sets it
## around each volley). Stare Down: the enemy hit last and the hits in a
## row on it.
var grab := ""
var _stare_id := 0
var _stare_n := 0
## What player shots can hit this step (set in step_bullets): those aimed
## by hand also find a Mimic in disguise.
var _hit_targets: Array = []
var _hand_targets: Array = []


func begin_step(dt: float) -> void:
	_blasts_left = BalanceS.BLASTS_PER_FRAME
	_chains_left = BalanceS.CHAINS_PER_FRAME
	_self_blast_t = maxf(0.0, _self_blast_t - dt)


func hit(b, e) -> void:
	## A shot (or shard) lands on e: damage, then the on-hit payloads.
	var crit: bool = b.sure_crit or roll_crit()
	# The live bucket (docs/ITEM_WEB.md section 3): every "+X% damage" read
	# at the moment adds up before it multiplies the shot once. The hero's
	# part rode in on the shot; the target's is read now.
	var live: float = 1.0
	if not b.pal:
		live += b.live + fast_wind_bonus(e) + big_game_bonus(e) + target_bonus(b, e)
	var dmg: float = b.dmg * maxf(0.0, live) * (run.crit_mult if crit else 1.0)
	if crit:
		run.crits += 1
		if run.crit_gold and run.crit_gold_earned < BalanceS.CRIT_GOLD_MAX:
			run.crit_gold_earned += 1
			run.bonus_gold += 1
	if e.is_elite and not e.is_boss:
		dmg *= run.elite_dmg_mult
	e.take_hit(dmg, crit)
	if b.gold and not e.alive and e.get("copy") != true:
		# Gold Round: a kill with a gold ball drops balls (doubled
		# enemies drop nothing; docs/ITEM_WEB.md section 3, no farms).
		arena.pickups.scatter(e.position, TuneS.GOLD_BALLS)
	if b.charged:
		b.charged = false
		arena.fx.burst(e.position, Color("ff8138"), 12, 170.0)
		for other in _targets():
			if other.alive and other.position.distance_to(e.position) < run.burst_radius:
				other.take_hit(b.dmg * run.burst_mult, false)
	Sfx.play("hit", 0.15, -10.0)
	if run.mark > 0:
		e.status.mark(TuneS.MARK_TIME)
	if run.knockback > 0:
		_shove(b, e)
	if run.undertow > 0:
		_pull(e)
	if run.cork and e.alive and not e.is_boss and e.status.cork():
		arena.fx.floater(e.position + Vector2(0, -18), "CORKED", Color(0.85, 0.65, 0.4), 12)
	if run.blight and e.alive and not e.is_boss:
		# Blight: a stack a hit, to the full; never the boss.
		e.status.blight = mini(TuneS.BLIGHT_AT, e.status.blight + 1)
	if run.static_charge:
		# Static Charge: the 5th charge discharges as arcs (Chain Coil's
		# rule: the chain budget, Marked Rounds, Copper Wire). Arcs add no
		# charges.
		e.status.charges += 1
		if e.status.charges >= TuneS.STATIC_AT:
			e.status.charges = 0
			_chain(e, dmg * TuneS.STATIC_SHARE, TuneS.STATIC_ARCS)
	if run.coal_ignite > 0.0 and e.alive and arena.rng.randf() < run.coal_ignite:
		# Coal Heart: some hits set a burn (before the chill, which puts it out).
		e.status.add_burn(dmg * BalanceS.BURN_SHARE)
	# The shot's own payloads (copied when it was fired).
	_statuses(e, dmg, b.gen > 0, b.pay_burn, b.pay_chill)
	if b.pay_blast > 0:
		blast(e.position, dmg * blast_share(b.pay_blast), e, -1.0, b.pay_burn, b.pay_chill)
	if b.pay_chain > 0:
		_chain(e, dmg * BalanceS.CHAIN_SHARE, b.pay_chain, b.pay_burn, b.pay_chill)
	if b.gen == 0 and b.pay_split > 0:
		_spawn_shards(b, e)


func step_bullets(dt: float) -> void:
	## Moved from arena.gd (D4b-i), unchanged.
	_hit_targets = arena._live_targets()
	_hand_targets = arena._live_targets(true)
	var field = arena.director.field_magnet()
	for b in arena.bullets.duplicate():
		if not b.alive:
			continue
		var prior_bounces: int = b.bounces_left
		if field != null and b.mode == "straight" and not b.returning and b.hang_t <= 0.0:
			# A Magnet's field bends straight shots (brains.gd).
			field.bend(b, dt)
		b.step(dt)
		if b.mode == "lob" or b.mode == "lob_orbit":
			if b.landed:
				lob_burst(b)
			continue
		if b.alive and b.mode == "straight" and not b.phasing:
			if arena.terrain.blocked(b.prev_position, b.position, b.radius):
				if b.bounces_left > 0:
					var step_x := Vector2(b.position.x, b.prev_position.y)
					b.reflect(arena.terrain.blocked(b.prev_position, step_x, b.radius))
				else:
					b.alive = false
		if b.bounces_left < prior_bounces:
			arena.fx.accent(b.position, b.vel.normalized() * 10, ItemFX.Cue.SHARD)
		if b.alive:
			hit_pass(b, _hand_targets if b.by_hand else _hit_targets)
		if b.eggshell and not b.alive and b.range_left > 0:
			arena.fx.accent(b.position, Vector2(9, -8), ItemFX.Cue.SHARD)
			arena.fx.accent(b.position, Vector2(-9, -5), ItemFX.Cue.SHARD)
	_hit_targets = []
	_hand_targets = []
	for b in arena.enemy_bullets.duplicate():
		if not b.alive:
			continue
		b.step(dt)
		if b.alive and arena.terrain.blocked(b.prev_position, b.position, b.radius):
			b.alive = false
		if b.alive and arena.ground.stops(b.prev_position, b.position, b.radius):
			# Mason's Trowel: a low wall stops enemy shots.
			b.alive = false
		if b.alive and b.wait_t <= 0.0 and arena.hero.alive:
			var near := Geometry2D.get_closest_point_to_segment(
				arena.hero.position, b.prev_position, b.position
			)
			if near.distance_to(arena.hero.position) < b.radius + arena.hero.radius():
				b.alive = false
				if arena.hero.take_damage(b.dmg, false, true, _shot_by(b)):
					if is_instance_valid(b.shooter) and b.shooter.has_method("fed"):
						b.shooter.fed()
					if run.return_sender:
						send_back(b.shooter)


func _shot_by(b) -> String:
	## Who fired an enemy shot, for the run log.
	if b.cause != "":
		return b.cause
	if not is_instance_valid(b.shooter):
		return "shot"
	return "%s shot" % (b.shooter.kind if "kind" in b.shooter else "boss")


func hit_pass(b, targets: Array = []) -> void:
	## Also runs once at spawn: bullets spawn ahead of the muzzle, so a
	## point-blank enemy would otherwise sit in a dead zone between the hero
	## and the first post-move collision check and never get hit.
	if targets.is_empty():
		targets = _hand_targets if b.by_hand else _hit_targets
		if targets.is_empty():
			targets = arena._live_targets(b.by_hand)
	var mid: Vector2 = (b.prev_position + b.position) * 0.5
	# Near Miss looks a little wider, for shots that pass by.
	var gap: float = TuneS.NEAR_GAP if b.can_near else 0.0
	var reach: float = b.prev_position.distance_to(b.position) * 0.5 + b.radius + gap
	for e in targets:
		if not e.alive or not b.alive:
			continue
		# Cheap reject before the swept test.
		if mid.distance_squared_to(e.position) > (reach + e.radius) * (reach + e.radius):
			continue
		var id: int = e.get_instance_id()
		if b.already_hit(id):
			continue
		# Swept test: fast bullets cross more than a small enemy's diameter
		# in one fixed tick, so check the whole segment travelled this step.
		var near := Geometry2D.get_closest_point_to_segment(e.position, b.prev_position, b.position)
		var dist: float = near.distance_to(e.position)
		if dist >= b.radius + e.radius:
			# Passing by (closest before the end of this step), not closing in.
			var passing: bool = near.distance_to(b.position) > 0.5
			if b.can_near and passing and dist < b.radius + e.radius + gap:
				near_miss(b, near)
			continue
		b.mark_hit(id)
		hit(b, e)
		if not b.alive:
			return
		# Orbits and hanging shots (Hang Fire) hit all they touch.
		if (b.mode == "orbit" or b.hang_t > 0.0) and not b.eggshell:
			continue
		if b.pierce_left > 0:
			b.pierce_left -= 1
		elif b.boomerang and not b.returning and not b.eggshell:
			# A boomerang that can't pierce turns for home at its first hit.
			b.turn_back()
			b.mark_hit(id)
		else:
			b.alive = false


func target_bonus(b, e) -> float:
	## The live bonuses read at the hit from the target or the shot (D4a-i):
	## Opening Shot, Stare Down, Straggler and Long Shot.
	var bonus := 0.0
	if run.opening_shot and not e.has_meta("opened"):
		e.set_meta("opened", true)
		arena.fx.accent(e.position, Vector2(0, -14), ItemFX.Cue.MARK)
		bonus += TuneS.OPENING
	if run.stare_down:
		var id: int = e.get_instance_id()
		_stare_n = _stare_n + 1 if id == _stare_id else 1
		_stare_id = id
		if _stare_n == 1 + roundi(TuneS.STARE_MAX / TuneS.STARE_PER):
			arena.fx.accent(e.position, Vector2(0, -20), ItemFX.Cue.MARK)
		bonus += minf(TuneS.STARE_MAX, TuneS.STARE_PER * (_stare_n - 1))
	if run.straggler and _alone(e):
		bonus += TuneS.STRAGGLER
	if run.long_shot:
		bonus += minf(TuneS.LONG_MAX, TuneS.LONG_PER * b.flown())
	return bonus


func _alone(e) -> bool:
	## Straggler: no other enemy within STRAGGLER_GAP, edge to edge.
	for other in _targets():
		if other == e or not other.alive:
			continue
		var gap: float = other.position.distance_to(e.position) - other.radius - e.radius
		if gap < TuneS.STRAGGLER_GAP:
			return false
	return true


func _pull(e) -> void:
	## Undertow: nearby enemies slide toward the one hit (never elites or
	## the boss), stopping at its edge.
	for o in _targets():
		if o == e or not o.alive or o.is_elite or o.is_boss:
			continue
		var d: float = o.position.distance_to(e.position)
		var room: float = d - o.radius - e.radius
		if d >= TuneS.UNDERTOW_R or room <= 0.0:
			continue
		var before: Vector2 = o.position
		var pull: float = minf(TuneS.UNDERTOW_PULL * run.undertow, room)
		o.position = arena.terrain.slide(
			o.position, (e.position - o.position).normalized() * pull, o.radius
		)
		if before != o.position:
			arena.fx.accent(before, o.position - before, ItemFX.Cue.SHARD)


func near_miss(b, at: Vector2) -> void:
	## Near Miss: a shot that passed close bursts once there, for half its
	## damage, with its burn and chill. A blast like any other: it hurts you.
	b.can_near = false
	var dmg: float = b.dmg * maxf(0.0, 1.0 + b.live) * TuneS.NEAR_SHARE
	blast(at, dmg, null, TuneS.NEAR_RADIUS, b.pay_burn, b.pay_chill)


func wildfire(e) -> void:
	## Wildfire: a burning enemy's burns jump to the nearest other enemy
	## in reach that isn't frozen when it dies.
	if not run.wildfire or not e.status.burning():
		return
	var best = null
	var best_d: float = TuneS.WILDFIRE_REACH
	for o in _targets():
		# Ice doesn't catch, so the burns pass it by (second reviewer).
		if o == e or not o.alive or o.status.frozen():
			continue
		var d: float = o.position.distance_to(e.position)
		if d < best_d:
			best_d = d
			best = o
	if best == null:
		return
	best.status.catch_fire(e.status)
	arena.fx.zap(e.position, best.position, Color(1.0, 0.6, 0.25))


func roll_crit() -> bool:
	## Loaded Dice: a missed crit roll gets one more try.
	if arena.rng.randf() < run.crit_chance:
		return true
	return run.crit_reroll and arena.rng.randf() < run.crit_chance


func big_game_bonus(e) -> float:
	## Big Game: read at the hit, against elites and the boss.
	if run.big_game <= 0.0 or e == null:
		return 0.0
	return run.big_game if (e.is_elite or e.is_boss) else 0.0


func fast_wind_bonus(e) -> float:
	## Fast as the Wind: how much faster you are than the enemy you hit
	## (its speed as it is now: chilled, in Static Field, in a frenzy).
	if run.fast_wind <= 0:
		return 0.0
	var raw = e.get("speed")
	var es: float = float(raw) if raw != null else TuneS.FAST_WIND_BOSS_SPEED
	es *= arena.enemy_speed_mult() * e.status.speed_mult()
	var hero = arena.hero
	if run.static_k > 0 and e.position.distance_to(hero.position) < BalanceS.STATIC_RADIUS:
		es *= maxf(0.25, 1.0 - BalanceS.STATIC_SLOW * run.static_k)
	var over: float = hero.speed() - (es + TuneS.FAST_WIND_MARGIN)
	return clampf(over * TuneS.FAST_WIND_PER, 0.0, TuneS.FAST_WIND_MAX)


func _shove(b, e) -> void:
	## Knockback Slug: a small push along the shot (never elites or the boss).
	if not e.alive or e.is_elite or e.is_boss:
		return
	var dir: Vector2 = b.vel.normalized() if b.vel.length() > 1.0 else Vector2.ZERO
	if dir == Vector2.ZERO:
		dir = (e.position - arena.hero.position).normalized()
	var before: Vector2 = e.position
	e.position = arena.terrain.slide(
		e.position, dir * TuneS.KNOCKBACK_PUSH * run.knockback, e.radius
	)
	if before != e.position:
		arena.fx.accent(before, e.position - before, ItemFX.Cue.SHARD)


func step_mines() -> void:
	## Ball Mines: an enemy (the boss and copies too) that steps on a
	## landed pile on the ground sets it off. The balls are lost; it goes
	## off as your own blast (it hurts you, and the budget holds).
	var p = arena.pickups
	if p.drops.is_empty():
		return
	var targets: Array = _targets()
	var dmg: float = run.dmg * maxf(0.0, 1.0 + arena.hero.live_bonus()) * TuneS.MINE_SHARE
	for i in range(p.drops.size() - 1, -1, -1):
		var d: Dictionary = p.drops[i]
		if d.get("carried", false) or float(d["age"]) < p.LAND_TIME:
			continue
		for e in targets:
			if e.alive and e.position.distance_to(d["pos"]) < e.radius + TuneS.MINE_REACH:
				p.drops.remove_at(i)
				p.remaining -= int(d["value"])
				p.queue_redraw()
				blast(d["pos"], dmg)
				break


func _targets() -> Array:
	## Enemies past their spawn-in, and the boss.
	return arena._live_targets()


func _statuses(e, dmg: float, spawned := false, burn := -1, chill := -1) -> void:
	## Burn first, then chill: a chill puts the burn out (rule 3). A shot
	## passes its own copies; blasts and arcs use the run's.
	if not e.alive:
		return
	if burn < 0:
		burn = run.burn
	if chill < 0:
		chill = run.chill
	if burn > 0:
		e.status.add_burn(dmg * BalanceS.BURN_SHARE * burn)
	if chill > 0 and e.status.add_chill(chill, spawned, run.freeze_mult):
		arena.fx.burst(e.position, Color(0.7, 0.9, 1.0), 8, 90.0)
		Sfx.play("freeze", 0.1, -6.0)


func blast_share(copies := -1) -> float:
	if copies < 0:
		copies = run.blast
	return BalanceS.BLAST_SHARE + BalanceS.BLAST_SHARE_STEP * (copies - 1)


func blast_radius(dmg: float) -> float:
	## Bigger hits, bigger blasts.
	return minf(
		BalanceS.BLAST_RADIUS_MAX,
		BalanceS.BLAST_RADIUS + BalanceS.BLAST_RADIUS_PER_ROOT * sqrt(maxf(0.0, dmg))
	)


func blast(
	pos: Vector2, dmg: float, skip = null, radius := -1.0, burn := -1, chill := -1, hurts := true
) -> void:
	## An explosion: dmg to every enemy in the radius (but `skip`, already
	## hit) and the hero too, unless blast-proof or `hurts` is off (Stomp
	## Boots). A shot's blast passes on that shot's burn and chill; others
	## use the run's (-1).
	if dmg <= 0.0:
		return
	if _blasts_left <= 0:
		run.blasts_dropped += 1
		return
	_blasts_left -= 1
	run.blasts_fired += 1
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
			var mult: float = BalanceS.FROZEN_BLAST_MULT if frozen else 1.0
			other.take_hit(dmg * mult * other.status.marked_mult(), false)
			_statuses(other, dmg, true, burn, chill)
	if run.scorched:
		# Scorched Earth: the blast leaves burning ground.
		arena.ground.add_fire(pos, r * TuneS.SCORCH_SHARE, TuneS.SCORCH_TIME)
	if not hurts:
		return
	if arena.hero.alive and arena.hero.position.distance_to(pos) < r + arena.hero.radius():
		self_blast()


func stomp(pos: Vector2) -> void:
	## Stomp Boots: a blast at your feet for half your damage with the live
	## bonus (like Near Miss). A blast like any other (Marked Rounds), but
	## it never hurts you. With nobody in reach, just dust.
	var near := false
	for other in _targets():
		if other.alive and other.position.distance_to(pos) < TuneS.STOMP_RADIUS + other.radius:
			near = true
			break
	if not near:
		arena.fx.burst(pos + Vector2(0, 10), Color(0.62, 0.5, 0.38), 5, 60.0)
		return
	var dmg: float = run.dmg * maxf(0.0, 1.0 + arena.hero.live_bonus()) * TuneS.STOMP_SHARE
	blast(pos, dmg, null, TuneS.STOMP_RADIUS, -1, -1, false)


func send_back(src) -> void:
	## Return to Sender: an enemy shot that hit you flies back at whoever
	## fired it, for your shot damage. A spawned shot (gen 1: no live
	## bonus, no split, no flight items), so nothing can make it loop.
	if src == null or not is_instance_valid(src) or not src.alive:
		return
	var from: Vector2 = arena.hero.position
	var to: Vector2 = src.position - from
	if to.length() < 0.01:
		return
	var dir := to.normalized()
	_carry_live = 0.0
	var b = spawn(
		from + dir * (arena.hero.radius() - 2.0),
		dir * run.bullet_speed,
		run.dmg,
		run.bullet_radius,
		run.pierce,
		false,
		false,
		1
	)
	# It reaches the shooter even past your range.
	b.range_left = maxf(b.range_left, to.length() + 60.0)
	b.tint = b.tint.lerp(Color("8ceaff"), 0.45)
	arena.fx.accent(from, dir * 18, ItemFX.Cue.SHIELD)


func self_blast() -> void:
	## Your own blast caught you: a share of max HP, at most every
	## SELF_BLAST_GAP seconds. A ward takes it like any hit.
	if run.blast_proof or _self_blast_t > 0.0:
		return
	_self_blast_t = BalanceS.SELF_BLAST_GAP
	run.self_blasts += 1
	arena.hero.self_hit(run.max_hp * BalanceS.SELF_BLAST_FRAC)


func _chain(from_e, dmg: float, copies := -1, burn := -1, chill := -1) -> void:
	## Arcs from the enemy hit to the nearest others in reach, one per copy.
	## Copper Wire: farther reach and one more jump.
	if copies < 0:
		copies = run.chain
	if copies > 0:
		copies += run.chain_extra
	var near: Array = []
	for other in _targets():
		if other == from_e or not other.alive:
			continue
		var d: float = other.position.distance_to(from_e.position)
		if d < run.chain_reach:
			near.append([d, other])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(copies, near.size()):
		if _chains_left <= 0:
			return
		_chains_left -= 1
		var other = near[i][1]
		arena.fx.zap(from_e.position, other.position, Color(1.0, 0.95, 0.5))
		Sfx.play("zap", 0.2, -10.0)
		other.take_hit(dmg * other.status.marked_mult(), false)
		_statuses(other, dmg, true, burn, chill)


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
	for e in arena._live_targets(b.by_hand):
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
			var crit: bool = roll_crit()
			var splash: float = b.dmg * maxf(0.0, 1.0 + b.live)
			e.take_hit(splash * (run.crit_mult if crit else 1.0), crit)
			_statuses(e, splash, true, b.pay_burn, b.pay_chill)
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
		if arena.dark.hides(e):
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
	_carry_live = src.live
	var n := 1 + maxi(1, src.pay_split)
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
	## is how far a lob should land (the target's distance). A fresh shot
	## carries the hero's live bonus as fired; a shard, its parent's.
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
	b.live = arena.hero.live_bonus() if gen == 0 else _carry_live
	b.by_hand = arena.hero.by_hand and gen == 0
	b.pay_burn = run.burn + (1 if grab == "burn" else 0)
	b.pay_chill = run.chill + (1 if grab == "chill" else 0)
	b.pay_blast = run.blast + (1 if grab == "blast" else 0)
	b.pay_chain = run.chain + (1 if grab == "chain" else 0)
	b.pay_split = run.split
	b.hero = arena.hero
	b.arena = arena
	b.range_left = run.shot_range
	b.bounces_left = run.bounces
	b.homing = run.homing
	b.phasing = run.phasing
	b.boomerang = run.boomerang and gen == 0
	b.base_radius = radius
	if gen == 0:
		_batch2_traits(b, vel)
	if run.eggshell:
		# Eggshell: shatters on anything (shards too).
		b.eggshell = true
		b.pierce_left = 0
		b.bounces_left = 0
	b.tint = shot_tint(b)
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
		hit_pass(b)
	return b


func _batch2_traits(b, vel: Vector2) -> void:
	## A fired shot's D4a-i traits: Hang Fire, Swell Shot, Near Miss,
	## Slipstream's reach and Gold Round.
	b.hang = run.hang_fire
	b.swell = run.swell
	b.can_near = run.near_miss
	if run.slipstream and run.bullet_speed > 0.0:
		# Thrown faster, it flies farther.
		b.range_left *= clampf(vel.length() / run.bullet_speed, 1.0, 3.0)
	if run.gold_round and arena.rng.randf() < TuneS.GOLD_CHANCE:
		b.gold = true
		b.dmg *= TuneS.GOLD_MULT


func spawn_pal(pos: Vector2, vel: Vector2, dmg: float, phasing: bool) -> Node2D:
	## A companion's shot (docs/ITEM_WEB.md rule 8): your on-hit payloads at
	## a share of your damage, flying straight, with no flight or pattern
	## items and no live bonus. As gen 1 its chill counts as spawned (half
	## rate) and it never splits. The Ghost's pass through cover.
	var b := BulletS.new()
	b.position = pos
	b.prev_position = pos
	b.vel = vel
	b.dmg = dmg
	b.radius = run.bullet_radius * 0.8
	b.gen = 1
	b.pal = true
	b.live = 0.0
	b.pay_burn = run.burn
	b.pay_chill = run.chill
	b.pay_blast = run.blast
	b.pay_chain = run.chain
	b.hero = arena.hero
	b.arena = arena
	b.range_left = run.shot_range
	b.phasing = phasing
	b.tint = shot_tint(b).lerp(Color(0.6, 1.0, 0.9), 0.35)
	b.z_index = 4
	arena.add_shot(b)
	hit_pass(b)
	return b


func shot_tint(b) -> Color:
	## A shot shows its strongest payload (its own: a Grab Bag volley
	## shows what it drew).
	if b.pay_blast > 0 or run.lob:
		return Color(1.0, 0.55, 0.25)
	if b.pay_burn > 0:
		return Color(1.0, 0.68, 0.3)
	if b.pay_chill > 0:
		return Color(0.62, 0.88, 1.0)
	if b.pay_chain > 0:
		return Color(1.0, 1.0, 0.62)
	if run.phasing:
		return Color(0.78, 0.62, 1.0)
	return Color(1.0, 0.93, 0.55)
