extends RefCounted
## The autoplay bot's movement and its stall report (moved out of arena.gd
## to keep that file under the line limit). `a` is the arena.

const BalanceS := preload("res://src/balance.gd")
const ThreatBotS := preload("res://src/combat/bot_threats.gd")
const BotRingsS := preload("res://src/combat/bot_rings.gd")


static func stall_report(a) -> void:
	## Autoplay diagnostics: if a wave runs long, dump who is still alive so
	## CI logs identify the unkillable entity / stuck state exactly.
	var parts := PackedStringArray()
	for e in a.enemies:
		parts.append(
			(
				"%s hp%.0f sp%.2f al%s @(%.0f,%.0f)"
				% [e.kind, e.hp, e.spawn_t, e.alive, e.position.x, e.position.y]
			)
		)
	if a.boss != null and a.boss.alive:
		(
			parts
			. append(
				(
					"BOSS hp%.0f/%.0f %s @(%.0f,%.0f) dist%.0f los%s"
					% [
						a.boss.hp,
						a.boss.max_hp,
						a.boss._move_state,
						a.boss.position.x,
						a.boss.position.y,
						a.boss.position.distance_to(a.hero.position),
						not a.terrain.blocked(
							a.hero.position, a.boss.position, a.run.bullet_radius
						),
					]
				)
			)
		)
	print(
		(
			(
				"AUTOPLAY-STALL: w%d t=%.0fs st=%s q=%d bl=%d hero=(%.0f,%.0f) "
				+ "alive=%s god=%s hp=%.0f acc=%.2f aim=(%.2f,%.2f) tgt=%s | %s"
			)
			% [
				a.wave,
				a._wave_t,
				a.state,
				a._spawn_queue.size(),
				a.bullets.size(),
				a.hero.position.x,
				a.hero.position.y,
				a.hero.alive,
				a.hero.god,
				a.run.hp,
				a.hero._fire_acc,
				a.hero._aim.x,
				a.hero._aim.y,
				a.nearest_enemy(a.hero.position) != null,
				", ".join(parts),
			]
		)
	)


static func report(run) -> Dictionary:
	## The threats' part of the AUTOPLAY_RESULT line (main.gd).
	return ThreatBotS.report(run)


static func move(a) -> Vector2:
	var pos: Vector2 = a.hero.position
	if a.state == "loot" and a.pickups.remaining > 0:
		return a.terrain.heading(pos, a.pickups.closest(pos), a.hero.radius())
	# The F4 threats, as this kind of player meets them (null: none on).
	var th = ThreatBotS.of(a)
	var flee := Vector2.ZERO
	for e in a.enemies:
		if not e.alive or (th != null and th.ignores(e)):
			continue
		var d := pos.distance_to(e.position)
		if th != null:
			flee += (pos - e.position).normalized() * th.push(e, d)
		elif d < 150.0:
			flee += (pos - e.position).normalized() * ((150.0 - d) / 150.0)
	for w in a.wardens:
		var d := pos.distance_to(w.position)
		if w.alive and not w.kit.buried and d < 260.0:
			flee += (pos - w.position).normalized() * ((260.0 - d) / 260.0) * 1.5
	for b in a.enemy_bullets:
		var d := pos.distance_to(b.position)
		if d < 100.0:
			flee += (pos - b.position).normalized() * ((100.0 - d) / 100.0) * 1.2
	for h in a.hazards:
		if h.warn_left <= 0.0 and not h.done:
			var d := pos.distance_to(h.position)
			if d < BalanceS.HAZARD_RADIUS + 30.0:
				flee += (pos - h.position).normalized() * 1.5
	var ground: Vector2 = Vector2.ZERO if th == null else th.ground(pos)
	flee += ground
	if BotRingsS.sees(a):
		return BotRingsS.way_out(a, flee)
	var to_loot := Vector2.ZERO
	var tangent := flee.rotated(PI * 0.5) * 0.35
	var extra := Vector2.ZERO
	var near_e = a.nearest_enemy(pos)
	if near_e == null:
		near_e = a.nearest_enemy(pos, false)
		if near_e != null and ground != Vector2.ZERO:
			return ground.limit_length(1.0)
		if near_e != null:
			# Going around the same crate at full speed can make the bot
			# chase the enemy forever. Let nearby pursuers round the corner.
			if pos.distance_to(near_e.position) < 250 and fmod(a._wave_t, 6.0) < 4:
				return Vector2.ZERO
			return a.terrain.heading(pos, near_e.position, a.hero.radius()) * 0.58
	if th != null:
		var around = th.wary(pos, flee.length())
		if around != null and around == Vector2.ZERO:
			return Vector2.ZERO
		if around != null:
			flee += around
	if th != null and th.bait(pos) != null:
		# A Mimic it takes for a ball is one more pile to fetch.
		if flee.length() < 0.16:
			to_loot = a.terrain.heading(pos, th.ball(pos), a.hero.radius()) * 0.95
	elif a.pickups.remaining > 0 and flee.length() < 0.16:
		to_loot = a.terrain.heading(pos, a.pickups.closest(pos), a.hero.radius()) * 0.95
	if near_e != null:
		var nd := pos.distance_to(near_e.position)
		if flee.length() < 0.3 and nd < 150.0:
			# Surrounded: symmetric threats cancel out — break out sideways.
			extra = (pos - near_e.position).normalized().rotated(PI * 0.5) * 1.2
		elif flee.length() < 0.01 and nd > 230.0 and a.pickups.remaining == 0:
			# Nothing pressuring us: close distance so shots fly shorter.
			extra = (near_e.position - pos).normalized() * 0.7
		elif a.clock_frac() < 0.4 and nd > 150.0 and flee.length() < 0.5:
			# The clock is running out: stop backing off and press in, as a
			# player would (otherwise the gate measures only kiting).
			extra = (near_e.position - pos).normalized() * 0.9
	if th != null:
		var hunt: Vector2 = th.chase(pos, flee.length())
		if hunt != Vector2.ZERO:
			extra = hunt * 0.9
	# Never let flee pin us into walls/corners.
	var rect := BalanceS.ARENA_RECT
	var wall := Vector2.ZERO
	if pos.x - rect.position.x < 70.0:
		wall.x += 1.0
	if rect.end.x - pos.x < 70.0:
		wall.x -= 1.0
	if pos.y - rect.position.y < 70.0:
		wall.y += 1.0
	if rect.end.y - pos.y < 70.0:
		wall.y -= 1.0
	return (flee * 1.4 + to_loot + tangent + extra + wall * 1.1).limit_length(1.0)
