extends RefCounted
## Shards standing in for a missing copy when gear is merged. From ring 6 on
## the Lantern asks for no more of them, so they would only pile up. Before
## that they are better kept: there it is not offered, nor even mentioned.
## Meta does the merging; this only says what it takes.

const GearS := preload("res://src/gear.gd")
const TownS := preload("res://src/town.gd")


static func open(ring: int) -> bool:
	return TownS.catch_up_ring(ring)


static func worth(star: int) -> int:
	## Shards for one copy. Two copies make the next star, so a Shard is
	## always worth one 1-star copy.
	return 1 << (clampi(star, 1, GearS.STAR_MAX) - 1)


static func spares(gear: Array, copy: Dictionary) -> int:
	## What the same item's copies with fewer stars come to, in Shards.
	var sum := 0
	for g: Dictionary in gear:
		if g["id"] == copy["id"] and int(g["star"]) < int(copy["star"]):
			sum += worth(int(g["star"]))
	return sum
