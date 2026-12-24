extends RefCounted
## What a run pays: the gold of one that falls short or is given up
## (src/balance.gd, docs/PHASE_F_PLAN.md), what was found on the way, paid
## however it ends, and what a win adds from The Long Night on
## (src/threats.gd, docs/THREATS_PLAN.md sections 4 and 5). No autoloads here,
## so the smoke suite can check it.
##
## Always the ring really played: --threats=N changes who comes, not the pay.

const BalanceS := preload("res://src/balance.gd")
const GearS := preload("res://src/gear.gd")
const ThreatsS := preload("res://src/threats.gd")
const TownS := preload("res://src/town.gd")


static func gold_mult(run) -> float:
	## What the ring and the Town make of any gold a run pays.
	return BalanceS.area_gold_mult(run.area) * (1.0 + run.glow_bonus)


static func fall_gold(run, cleared: int, boss_hurt := 0.0, quit := false, pouring := 0) -> int:
	## A run that ends short of its goal after `cleared` waves, having taken
	## `boss_hurt` (0 to 1) of the boss's health. `quit`: given up, which
	## pays a share, but all of the gold found on the way. `pouring`: balls a
	## Sieve is still handing back.
	var gold: float = _waves_gold(run) + _balls_gold(run, cleared, pouring)
	gold += BalanceS.boss_gold(boss_hurt)
	if quit:
		gold *= BalanceS.quit_share(cleared)
	return int(round((gold + run.bonus_gold) * gold_mult(run)))


static func _waves_gold(run) -> int:
	return run.wave * BalanceS.GOLD_PER_WAVE


static func _balls_gold(run, cleared: int, pouring := 0) -> int:
	var root: float = BalanceS.loss_root(cleared)
	return BalanceS.ball_conversion(run.gold_balls() + pouring, root, run.golden_touch)


static func caches(run) -> int:
	return clampi(run.night_caches, 0, ThreatsS.CACHES)


static func found_shards(run) -> int:
	## The treasure balls' Shards and the Night Cache's.
	return maxi(0, run.bonus_shards) + caches(run) * ThreatsS.CACHE_SHARDS


static func cache_stars(run) -> Array:
	## The stars of each Night Cache's gear copy.
	var out: Array = []
	for i in caches(run):
		out.append(ThreatsS.CACHE_STAR)
	return out


static func win_shards(ring: int) -> int:
	## On top of what every Warden pays.
	return ThreatsS.NIGHT_WIN_SHARDS if ring >= ThreatsS.RING_NIGHT else 0


static func win_star(ring: int) -> int:
	## The stars of the gear copy every win pays.
	return ThreatsS.NIGHT_WIN_STAR if ring >= ThreatsS.RING_NIGHT else 1


# ------------------------------------------------- lines for the end screens


static func fall_lines(run, cleared: int, boss_hurt := 0.0) -> Array:
	## Where a lost run's gold comes from: [name, amount], like every line on
	## an end screen.
	var lines := [
		["wave %d" % run.wave, "+%d" % _waves_gold(run)],
		["balls won (%d)" % run.gold_balls(), "+%d" % _balls_gold(run, cleared)],
	]
	var hurt: int = BalanceS.boss_gold(boss_hurt)
	if hurt > 0:
		lines.append(["boss wounded (%d%%)" % roundi(boss_hurt * 100.0), "+%d" % hurt])
	return lines + gold_lines(run)


static func gold_lines(run) -> Array:
	## The gold found on the way, and what the ring and the Town make of it
	## all.
	var lines: Array = []
	if run.crit_gold_earned > 0:
		lines.append(["lucky crits", "+%d" % run.crit_gold_earned])
	if run.treasure_gold > 0:
		lines.append(["treasure balls", "+%d" % run.treasure_gold])
	var ring: float = BalanceS.area_gold_mult(run.area)
	if ring > 1.0:
		lines.append(["Lantern bonus", "x%.2f" % ring])
	if run.glow_bonus > 0.0:
		lines.append(["Town Glow", "+%d%%" % roundi(run.glow_bonus * 100.0)])
	return lines


static func quit_line(run, cleared: int, pouring := 0) -> String:
	## Under the pause screen's ABANDON RUN: what it pays right now.
	var line := "pays %d gold now" % fall_gold(run, cleared, 0.0, true, pouring)
	if BalanceS.quit_share(cleared) < 1.0:
		line += ", in full after wave %d" % BalanceS.GOLD_FULL_WAVES
	return line


static func found_lines(run) -> Array:
	var out: Array = []
	if run.bonus_shards > 0:
		out.append(["treasure balls", "+" + TownS.shards_text(run.bonus_shards)])
	for star: int in cache_stars(run):
		out.append(["Night Cache", _pair(ThreatsS.CACHE_SHARDS, star)])
	return out


static func win_lines(ring: int) -> Array:
	if ring < ThreatsS.RING_NIGHT:
		return []
	return [["won in The Long Night", _pair(win_shards(ring), win_star(ring))]]


static func _pair(shards: int, star: int) -> String:
	return "+%s, %s gear" % [TownS.shards_text(shards), GearS.stars_text(star)]
