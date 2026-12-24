extends RefCounted
## The F4 threats' numbers and pure rules (docs/THREATS_PLAN.md): what each
## ring brings, the elites' powers, the four new enemies, the Sieve's
## treasure ball and cursed gate, and The Long Night. No state here: the
## director, the powers, the brains and the Sieve read it.

# ---------------------------------------------------------------- the rings

## The ring each threat first shows up in (earlier ones stay).
const RING_TREASURE := 1
const RING_POWERS := 2
const RING_ENEMIES := 3
const RING_MAGNET := 4
const RING_CURSED := 4
const RING_TWO := 5
const RING_NIGHT := 6

## What a ring adds, in one line: its map card and the screen that opens it.
const TWISTS := {
	1: "Treasure balls can drop last in the Sieve.",
	2: "Elites can carry a power.",
	3: "New: Splitter, Mimic, Ball Thief.",
	4: "New: Magnet, and cursed gates in the Sieve.",
	5: "Elites can carry two powers.",
	6: "Corrupted waves, three powers, Nightfall.",
}
## Told once, the first time each threat is met (Meta.met remembers): its
## name and a line. arena.gd and dropper.gd send the ids (threat_met).
const TIPS := {
	"volatile": ["VOLATILE", "Bursts after it falls. Let it blow, then grab the balls."],
	"molten": ["MOLTEN", "Leaves burning ground behind it. Don't cross its path."],
	"armoured": ["ARMOURED", "Its plates stop one hit each. Keep shooting."],
	"vampiric": ["VAMPIRIC", "Heals when it hits you. Keep your distance."],
	"regenerating": ["REGENERATING", "Heals when left alone. Finish it, don't split your shots."],
	"hasted": ["HASTED", "Flashes, then sprints. Step aside at the flash."],
	"splitter": ["SPLITTER", "Breaks in two, then in four. The last bits hold the balls."],
	"magnet": ["MAGNET", "Its field bends your shots. It takes more damage while on."],
	"mimic": ["MIMIC", "Real balls don't blink. Stand still near one to catch it."],
	"thief": ["BALL THIEF", "Stop it before it leaves: you get it all back, and more."],
	"treasure": ["TREASURE BALL", "Drops last and pays gold. Every × gate multiplies it."],
	"cursed": ["CURSED GATE", "Eats the first balls, then pays big on the rest."],
	"corrupt": ["CORRUPTED WAVE", "Dark until an elite falls. Beat the clock for a cache."],
	"nightfall": ["NIGHTFALL", "The ring closes on where you stood. Slip out by the gap."],
}

# ---------------------------------------------------------------- powers

## The six elite powers. A combination takes at most one from each family,
## so the worst pairs can't happen: `shell` is how it lasts, `ground` what
## it leaves, `pace` how it moves.
const POWERS := {
	"volatile": {"name": "VOLATILE", "family": "ground", "color": Color("ff5a4a")},
	"molten": {"name": "MOLTEN", "family": "ground", "color": Color("e8356d")},
	"armoured": {"name": "ARMOURED", "family": "shell", "color": Color("a9bccb")},
	"vampiric": {"name": "VAMPIRIC", "family": "shell", "color": Color("c22b45")},
	"regenerating": {"name": "REGENERATING", "family": "shell", "color": Color("6fe08a")},
	"hasted": {"name": "HASTED", "family": "pace", "color": Color("7fe3ff")},
}
const FAMILIES := ["shell", "ground", "pace"]
## Kinds that don't fit a power. Detonant's hit kills it and it already
## explodes; Forgemaster's shield already cycles; a Splitter's pieces would
## come out inside the blast; auto-aim takes a Broodmother's brood first,
## so she would heal behind it. The rest would be pay for nothing: a blast
## where nobody stands, feeding on hits that never land, a sprint that
## never arrives.
const NOT_FOR := {
	"detonant": ["volatile", "vampiric", "hasted"],
	"forgemaster": ["armoured"],
	"splitter": ["volatile"],
	"spitter": ["volatile"],
	"oracle": ["volatile"],
	"broodmother": ["regenerating", "vampiric", "hasted"],
	"magnet": ["volatile", "vampiric", "hasted"],
}
## Extras never carry a power.
const EXTRAS := ["mimic", "thief"]
const POWER_FROM_WAVE := 2
## Chance that an elite carries a power, by ring (the last entry holds on).
const POWER_CHANCE := {2: 0.25, 3: 0.3, 4: 0.35, 5: 0.45, 6: 0.55}
## Of those, the odds of one, two and three powers.
const POWER_COUNTS := {5: [0.6, 0.4, 0.0], 6: [0.4, 0.35, 0.25]}
## Elites with three powers, and Molten ones, alive at once.
const TRIPLES := 1
const TRIPLE_SIZE := 1.15
const MOLTEN_ALIVE := 2
## Extra balls for each power carried.
const POWER_PAY := 0.15

const PLATES := 5
## A hit worth this share of its max HP breaks two plates, so slow, heavy
## shots don't pay for armour that fast ones clear in a blink.
const PLATE_HEAVY := 0.3
const REGEN_AFTER := 1.8
const REGEN_RATE := 0.06
const VOLATILE_FUSE := 1.0
const VOLATILE_R := 84.0
const VOLATILE_DMG := 18.0
const MOLTEN_EVERY := 34.0
const MOLTEN_WARM := 0.45
const MOLTEN_LIFE := 7.0
const MOLTEN_R := 28.0
const MOLTEN_DPS := 20.0
const VAMP_HEAL := 0.15
## It feeds once in this long at most.
const VAMP_EVERY := 2.0
const HASTE_EVERY := 4.2
const HASTE_FLASH := 0.35
const HASTE_TIME := 1.3
const HASTE_SPEED := 2.2
## A sprint never passes this: the slowest hero runs at 148.
const HASTE_TOP := 140.0

# ---------------------------------------------------------------- enemies

## The new kinds (src/enemy_data.gd holds their stats).
const KINDS := ["splitter", "splitter_half", "splitter_bit", "magnet", "mimic", "thief"]

const SPLITTER_SHARE := 0.14
const SPLITTER_PER_WAVE := 2
const SPLITTER_PAY := 1.25
## How far the pieces are thrown, and how long before they act.
const SPLIT_THROW := 34.0
const SPLIT_REST := 0.35

const MAGNET_SHARE := 0.10
const MAGNET_HOLD := 150.0
const MAGNET_R := 140.0
const MAGNET_ON := 2.0
const MAGNET_OFF := 3.0
## A beat of warning before the field comes on.
const MAGNET_WARN := 0.5
const MAGNET_TURN := 4.5
## What it takes while its field is on: the shots it pulls in hurt more.
const MAGNET_TAKEN := 1.5

const MIMIC_CHANCE := 0.06
const MIMIC_NEAR := 45.0
const MIMIC_FAR := 70.0
const MIMIC_REACH := 46.0
## Shots pass through the disguise unless they are aimed by hand, or the
## hero has stood still this near for this long: then it is spotted.
const MIMIC_LOOK := 110.0
const MIMIC_LOOK_TIME := 0.4
## The mouth's warning; its leap's line locks for the last part of it.
const MIMIC_OPEN := 0.6
const MIMIC_LOCK := 0.3
const MIMIC_LEAP := 90.0
const MIMIC_LEAP_TIME := 0.28
const MIMIC_REST := 0.8
const MIMIC_STUN := 1.4
const MIMIC_STUN_TAKEN := 1.5
const MIMIC_CAUGHT_PAY := 1.5
## In disguise and the last one left: it gives up after this long.
const MIMIC_GIVE_UP := 1.5

const THIEF_CHANCE := 0.4
## Seconds into its wave before it comes (sooner when the field runs dry).
const THIEF_AT := 6.0
const THIEF_FEW := 3
const THIEF_PAUSE := 0.25
const THIEF_GRAB := 14.0
const THIEF_STAY := 10.0
const THIEF_EXIT_D := 300.0
## At its way out it stops to wave for this long: the last chance.
const THIEF_BOW := 0.6
## No nearer to its way out for this long: it leaves from where it is.
const THIEF_STUCK := 1.2
## Never faster than this, whatever speeds enemies up: the slowest hero
## runs at 148.
const THIEF_TOP := 140.0
const THIEF_TOUCH_SHARE := 0.1
const THIEF_TOUCH_MIN := 3
const THIEF_TOUCH_MAX := 150
const THIEF_TOUCHES := 2
## After a touch it backs off this long before it comes again.
const THIEF_SHY := 2.5
## How far off it keeps meanwhile: inside the light of any dark, or it would
## flicker in and out of aim.
const THIEF_LURK := 210.0

## Both extras add an elite's time to the wave clock.
const EXTRA_CLOCK := 3.0

# ---------------------------------------------------------------- the Sieve

## Every treasure ball pays gold times the × gates it passed; some hold a
## Shard as well, always one.
const TREASURE_CHANCE := 0.3
const TREASURE_SHARD := 0.1
const TREASURE_GOLD := 40
const TREASURE_CAP := 12
## How long after the last ball it drops.
const TREASURE_WAIT := 1.0

const CURSED_CHANCE := 0.55
## The balls it eats before it opens, and the × it opens as; in a run's
## first, smaller pour less of both. Measured on every board: at the toll of
## 30 and the ×5 first planned a good aim made nearly twice a plain board's
## pay. The bar is 1.25 times, whoever aims.
const CURSED_TOLL := 70
const CURSED_MULT := 4
const CURSED_FIRST_TOLL := 50
const CURSED_FIRST_MULT := 3

# ---------------------------------------------------------------- the night

const CORRUPT_CHANCE := 0.5
## Not in a run's first block: nobody clears one, quits and starts again.
const CORRUPT_FROM_WAVE := 6
## Every elite of a corrupted wave carries this many powers at least, and
## this many of them carry two or more at most.
const CORRUPT_POWERS := 1
const CORRUPT_DOUBLES := 2
## Its dark: the light round the hero, which is also as far as anything
## can aim by itself (a shot still hits what it touches); how long an enemy
## that fires or warns is lit; how long an elite's fall lights the field;
## and how much the dark hides.
const DARK_LIGHT := 230.0
const DARK_LIT := 1.0
const DARK_FLASH := 4.0
const DARK_SHADE := 0.75
## One cache a run, and always less than the win's own bonus.
const CACHES := 1
const CACHE_SHARDS := 1
const CACHE_STAR := 2
const NIGHT_WIN_SHARDS := 1
const NIGHT_WIN_STAR := 3

const NIGHTFALL_AT := 0.2
const NIGHTFALL_EVERY := 4.0
## So close together that slipping between two of them takes a steady hand,
## and once the ring closes in, can't be done at all.
const NIGHTFALL_SHOTS := 32
const NIGHTFALL_GAP := 4
const NIGHTFALL_R := 230.0
## Seconds it hangs before it closes, and how soon its shots can hurt.
const NIGHTFALL_WAIT := 0.8
const NIGHTFALL_FILL := 0.45
## How fast the ring closes, in px a second at most.
const NIGHTFALL_PACE := 180.0

## Patches of molten ground at once; the oldest goes.
const PATCH_CAP := 32
## Time standing in it before it hurts: a graze costs nothing.
const GROUND_GRACE := 0.2

# ---------------------------------------------------------------- rules


static func by_ring(table: Dictionary, ring: int, none: Variant) -> Variant:
	## The entry for `ring`, or for the highest ring below it that has one.
	var best = none
	var best_ring := -1
	for r: int in table:
		if r <= ring and r > best_ring:
			best = table[r]
			best_ring = r
	return best


static func twist(ring: int) -> String:
	return str(by_ring(TWISTS, ring, ""))


static func block_waves(from: int, sieves: Array, boss_wave: int) -> Array:
	## The waves up to the next Sieve that can hold a surprise: never the
	## run's first wave, never the boss.
	var out: Array = []
	for w in range(from, boss_wave):
		if w > 1:
			out.append(w)
		if w in sieves:
			break
	return out


static func power_chance(ring: int, wave: int) -> float:
	if ring < RING_POWERS or wave < POWER_FROM_WAVE:
		return 0.0
	return float(by_ring(POWER_CHANCE, ring, 0.0))


static func power_count(ring: int, roll: float) -> int:
	## How many powers an elite that carries any has, from a roll in [0, 1).
	var odds: Array = by_ring(POWER_COUNTS, ring, [1.0, 0.0, 0.0])
	for i in odds.size():
		roll -= float(odds[i])
		if roll < 0.0:
			return i + 1
	return 1


static func fits(kind: String, power: String) -> bool:
	return kind not in EXTRAS and power not in NOT_FOR.get(kind, [])


static func roll_powers(
	kind: String, count: int, rng: RandomNumberGenerator, barred: Array = []
) -> Array:
	## Up to `count` powers that fit the kind, one from a family at most and
	## none of the `barred`.
	var pool: Array = POWERS.keys().filter(func(p): return fits(kind, p) and p not in barred)
	var out: Array = []
	while out.size() < count and not pool.is_empty():
		var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
		var family: String = POWERS[pick]["family"]
		out.append(pick)
		pool = pool.filter(func(p): return POWERS[p]["family"] != family)
	return out


static func pay_mult(powers: int) -> float:
	return 1.0 + POWER_PAY * powers


static func touch_take(thrown: int) -> int:
	## What a Ball Thief's touch takes from the balls earned since the last
	## Sieve (never the bank).
	var n := clampi(int(round(thrown * THIEF_TOUCH_SHARE)), THIEF_TOUCH_MIN, THIEF_TOUCH_MAX)
	return mini(n, maxi(0, thrown))


static func treasure_mult(mults: float) -> int:
	## What the × gates a treasure ball passed come to, capped.
	return clampi(int(round(mults)), 1, TREASURE_CAP)
