extends RefCounted
## What a run pays besides its gold (docs/THREATS_PLAN.md sections 4 and 5):
## what was found on the way, paid however the run ends, and what a win adds
## from The Long Night on. The numbers are in src/threats.gd. No autoloads
## here, so the smoke suite can check it.
##
## Always the ring really played: --threats=N changes who comes, not the pay.

const GearS := preload("res://src/gear.gd")
const ThreatsS := preload("res://src/threats.gd")
const TownS := preload("res://src/town.gd")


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


static func gold_lines(run) -> Array:
	## [name, amount], like every line on an end screen.
	if run.treasure_gold <= 0:
		return []
	return [["treasure balls", "+%d" % run.treasure_gold]]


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
