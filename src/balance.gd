class_name Balance
extends RefCounted
## Every tuning knob in the game lives here so design iteration is one-file.
## Ball economy: balls are scarce (tens per wave, about 1-2.5K per run) and
## are the currency for upgrades. Elites pay a small guaranteed drop; the
## clean-clear bonus for taking little damage can pay more than all elite
## drops combined, so better play buys more upgrades, with no purchase cap.

# ---------------------------------------------------------------- arena / waves

const DESIGN_W := 480.0
const DESIGN_H := 854.0
const ARENA_RECT := Rect2(0, 0, 2400, 3360)

## A normal run: 15 waves, the 15th is the boss. The mega run (campaign,
## below) is MEGA_WAVE_COUNT long. Use RunState.wave_count / dropper_waves()
## in game code so both run types work.
const WAVE_COUNT := 15
const BOSS_WAVE := 15
const DROPPER_EVERY := 5
const WAVE_HEAL_PCT := 0.15
const WAVE_BANNER_TIME := 1.8
const ALIVE_CAP := 30
const SPAWN_INTERVAL := 1.35
const SPAWN_BATCH := 4
const SPAWN_INITIAL_FRAC := 0.35
## The wave clock (the owner, docs/PLAYTEST2_PLAN.md section 2): a regular
## wave not cleared in time lets the next wave in on top of it, never past
## the last wave before a Sieve. Its length grows with the wave's size;
## elites count for more.
const WAVE_CLOCK_BASE := 10.0
const WAVE_CLOCK_PER_PEON := 1.0
const WAVE_CLOCK_PER_ELITE := 3.0
## The clock's last seconds tick and pulse red.
const WAVE_CLOCK_WARN := 5.0
## The last wave of a block cannot push on, so when its clock runs out the
## enemies left turn frantic instead (a default the owner is asked about).
const FRANTIC_SPEED := 1.3
const FRANTIC_DMG := 1.25

# ---------------------------------------------------------------- characters

const HERO_COLORS := {
	"ranger": Color("50e5ee"),
	"blitz": Color("ffbf45"),
	"bastion": Color("c5d4f5"),
	"jinx": Color("ff80c3"),
	"volt": Color("73eeff"),
	"ember": Color("ff8743"),
	"fern": Color("86ee9b")
}

const CHARACTERS := {
	"ranger":
	{
		"name": "RANGER",
		"blurb": "Balanced all-rounder.",
		"hp": 100.0,
		"speed": 170.0,
		"dmg": 10.0,
		"fire_rate": 3.0,
		"crit": 0.05,
		"unlock": "",
		"innate": {},
	},
	"ember":
	{
		"name": "EMBER",
		"blurb": "Every fourth volley bursts on impact.",
		"hp": 88.0,
		"speed": 180.0,
		"dmg": 8.0,
		"fire_rate": 3.5,
		"crit": 0.05,
		"unlock": "",
		"innate": {"burst_interval": 4},
	},
	"fern":
	{
		"name": "FERN",
		"blurb": "Recovers 4 HP from each elite.",
		"hp": 110.0,
		"speed": 168.0,
		"dmg": 11.0,
		"fire_rate": 2.5,
		"crit": 0.05,
		"unlock": "",
		"innate": {"elite_heal": 4.0},
	},
	"blitz":
	{
		"name": "BLITZ",
		"blurb": "Fast and fragile. Sprays bullets.",
		"hp": 80.0,
		"speed": 195.0,
		"dmg": 6.0,
		"fire_rate": 5.5,
		"crit": 0.08,
		"unlock": "char_blitz",
		"innate": {},
	},
	"bastion":
	{
		"name": "BASTION",
		"blurb": "Slow, armored, hits like a truck.",
		"hp": 145.0,
		"speed": 148.0,
		"dmg": 14.0,
		"fire_rate": 2.2,
		"crit": 0.04,
		"unlock": "char_bastion",
		"innate": {"dmg_taken_mult": 0.92},
	},
	"jinx":
	{
		"name": "JINX",
		"blurb": "Crit-happy gambler. Gates love her.",
		"hp": 85.0,
		"speed": 172.0,
		"dmg": 9.0,
		"fire_rate": 3.2,
		"crit": 0.15,
		"unlock": "char_jinx",
		"innate": {"lucky_gates": 1, "golden_touch": 0.1},
	},
	"volt":
	{
		"name": "VOLT",
		"blurb": "Innate piercing arc rounds.",
		"hp": 95.0,
		"speed": 165.0,
		"dmg": 11.0,
		"fire_rate": 2.6,
		"crit": 0.06,
		"unlock": "char_volt",
		"innate": {"pierce": 1},
	},
}

# ---------------------------------------------------------------- biomes

## One biome per 5-wave segment; the order is shuffled per run. Each biome
## themes the arena and defines which enemy kinds its waves cycle through.
const BIOMES := {
	"foundry":
	{
		"name": "THE FOUNDRY",
		"tint": Color(1.0, 0.62, 0.3),
		"bg": Color(0.075, 0.055, 0.045),
		"peons": ["scrapper", "sparker", "sentry"],
		"elites": ["crusher", "forgemaster"],
	},
	"mire":
	{
		"name": "THE MIRE",
		"tint": Color(0.55, 0.92, 0.45),
		"bg": Color(0.045, 0.075, 0.05),
		"peons": ["sporeling", "croaker", "mite"],
		"elites": ["spitter", "broodmother"],
	},
	"void":
	{
		"name": "THE VOID",
		"tint": Color(0.62, 0.55, 1.0),
		"bg": Color(0.055, 0.05, 0.095),
		"peons": ["wisp", "blinker", "husk"],
		"elites": ["detonant", "oracle"],
	},
}

## Enemy roster. "class" peon|elite decides ball drops and scaling curve;
## "behavior" picks the AI: chase, weave, hop, turret, blink, charge,
## orbit_ranged, burst_ranged, spawner, shieldcycle, exploder.
const ENEMY_KINDS := {
	# -------- foundry (mechanical)
	"scrapper":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 8.0,
		"speed": 58.0,
		"dmg": 6.0,
		"radius": 10.0,
		"shape": "circle",
		"color": Color(1.0, 0.45, 0.3),
	},
	"sparker":
	{
		"class": "peon",
		"behavior": "weave",
		"hp": 6.0,
		"speed": 74.0,
		"dmg": 5.0,
		"radius": 8.0,
		"shape": "triangle",
		"color": Color(1.0, 0.8, 0.3),
	},
	"sentry":
	{
		"class": "peon",
		"behavior": "turret",
		"hp": 14.0,
		"speed": 12.0,
		"dmg": 4.0,
		"radius": 11.0,
		"shape": "square",
		"color": Color(0.95, 0.55, 0.25),
		"shot_dmg": 6.0,
		"shot_interval": 2.6,
		"burst": 2,
	},
	"crusher":
	{
		"class": "elite",
		"behavior": "charge",
		"hp": 70.0,
		"speed": 46.0,
		"dmg": 12.0,
		"radius": 16.0,
		"shape": "hex",
		"color": Color(1.0, 0.6, 0.25),
	},
	"forgemaster":
	{
		"class": "elite",
		"behavior": "shieldcycle",
		"hp": 85.0,
		"speed": 40.0,
		"dmg": 14.0,
		"radius": 17.0,
		"shape": "hex",
		"color": Color(0.85, 0.75, 0.65),
		"shield_on": 1.8,
		"shield_off": 3.2,
	},
	# -------- mire (organic)
	"sporeling":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 9.0,
		"speed": 55.0,
		"dmg": 6.0,
		"radius": 10.0,
		"shape": "circle",
		"color": Color(0.55, 0.9, 0.4),
		"split_into": ["mite", "mite"],
	},
	"mite":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 3.0,
		"speed": 95.0,
		"dmg": 3.0,
		"radius": 6.0,
		"shape": "circle",
		"color": Color(0.7, 1.0, 0.55),
	},
	"croaker":
	{
		"class": "peon",
		"behavior": "hop",
		"hp": 10.0,
		"speed": 210.0,
		"dmg": 7.0,
		"radius": 11.0,
		"shape": "circle",
		"color": Color(0.35, 0.7, 0.35),
		"hop_time": 0.45,
		"rest_time": 0.75,
	},
	"spitter":
	{
		"class": "elite",
		"behavior": "orbit_ranged",
		"hp": 55.0,
		"speed": 55.0,
		"dmg": 8.0,
		"radius": 13.0,
		"shape": "diamond",
		"color": Color(0.7, 0.55, 0.95),
		"shot_dmg": 8.0,
		"shot_interval": 1.9,
		"burst": 1,
	},
	"broodmother":
	{
		"class": "elite",
		"behavior": "spawner",
		"hp": 95.0,
		"speed": 30.0,
		"dmg": 10.0,
		"radius": 18.0,
		"shape": "hex",
		"color": Color(0.5, 0.8, 0.35),
		"spawn_kind": "mite",
		"spawn_count": 2,
		"spawn_interval": 5.0,
	},
	# -------- void (cosmic)
	"wisp":
	{
		"class": "peon",
		"behavior": "weave",
		"hp": 6.0,
		"speed": 68.0,
		"dmg": 5.0,
		"radius": 8.0,
		"shape": "circle",
		"color": Color(0.6, 0.8, 1.0),
	},
	"blinker":
	{
		"class": "peon",
		"behavior": "blink",
		"hp": 8.0,
		"speed": 30.0,
		"dmg": 6.0,
		"radius": 9.0,
		"shape": "diamond",
		"color": Color(0.75, 0.55, 1.0),
		"blink_interval": 2.2,
		"blink_range": 90.0,
	},
	"husk":
	{
		"class": "peon",
		"behavior": "chase",
		"hp": 18.0,
		"speed": 40.0,
		"dmg": 8.0,
		"radius": 12.0,
		"shape": "square",
		"color": Color(0.45, 0.4, 0.7),
	},
	"detonant":
	{
		"class": "elite",
		"behavior": "exploder",
		"hp": 60.0,
		"speed": 75.0,
		"dmg": 22.0,
		"radius": 14.0,
		"shape": "spike",
		"color": Color(1.0, 0.4, 0.75),
		"fuse_range": 70.0,
		"fuse_time": 0.8,
		"blast_radius": 90.0,
	},
	"oracle":
	{
		"class": "elite",
		"behavior": "burst_ranged",
		"hp": 70.0,
		"speed": 50.0,
		"dmg": 8.0,
		"radius": 14.0,
		"shape": "diamond",
		"color": Color(0.5, 0.7, 1.0),
		"shot_dmg": 8.0,
		"shot_interval": 2.4,
		"burst": 3,
	},
}

const CRIT_MULT := 2.0
## However damage reductions stack (armor, Bulwark, statues, gear), a hit
## always does at least this share (docs/MENU_PLAN.md, Equipment).
const DMG_TAKEN_FLOOR := 0.35
## High Roller's crit gold: at most this much a run (before multipliers).
const CRIT_GOLD_MAX := 200
const BULLET_SPEED := 545.0
const BULLET_RADIUS := 4.0
# No automatic per-wave power growth: in-run upgrades (bought with balls)
# and permanent meta upgrades are the hero's only sources of power.
const HERO_RADIUS := 12.0
const HERO_IFRAMES := 0.55
const CONTACT_COOLDOWN := 0.8

# ---------------------------------------------------------------- shot pipeline
# A shot runs through five stages (docs/PLAYTEST2_PLAN.md section 4):
# pattern (how many, which way), feed (damage, rate, size, speed), flight
# (how it travels), on hit (what it does when it lands) and the body. Items
# change a stage; the rules below hold for every item, so what two items do
# together comes out of the rules and is never written down.

## Shots fade after flying this far (Long Barrel and Short Fuse scale it).
const SHOT_RANGE := 640.0
## How far auto-aim looks for a target (Tunnel Vision makes it a run stat).
const AIM_REACH := 440.0
## Angle between shots of one volley (Fan Choke widens it).
const SPREAD_STEP := 0.14
## Lob: the shot arcs over cover to where it was aimed (at most LOB_REACH
## away) in LOB_TIME and bursts there, hitting everything in LOB_RADIUS.
## Flight items settle in one order, Lob > Orbit > Boomerang > Straight
## (rule 2), and the losers bend the winner: with Orbit a shell circles at
## LOB_ORBIT_RADIUS for LOB_ORBIT_TIME, then drops at your side; with a
## Boomerang it lands again back at your feet; Seeker Eye pulls its landing
## point onto enemies.
const LOB_TIME := 0.5
const LOB_REACH := 300.0
const LOB_RADIUS := 34.0
const LOB_ORBIT_RADIUS := 30.0
const LOB_ORBIT_TIME := 1.0
const LOB_SEEK := 140.0
## Orbit: the shot circles the hero for ORBIT_TIME at ORBIT_RADIUS (wider
## per copy), hitting each enemy it passes at most every ORBIT_REHIT.
const ORBIT_TIME := 2.5
const ORBIT_RADIUS := 46.0
const ORBIT_RING_STEP := 14.0
const ORBIT_SPEED := 5.5
const ORBIT_REHIT := 0.45
## Homing: turn rate per copy (rad/s) toward the nearest enemy in reach.
const HOMING_TURN := 3.0
const HOMING_REACH := 260.0
const HOMING_RECHECK := 0.15
## Blast: a share of the hit's damage to everything in the radius, which
## grows with the hit (bigger hits, bigger blasts). The hero is caught too
## (SELF_BLAST_FRAC of max HP, at most once every SELF_BLAST_GAP seconds)
## unless blast-proof. At most BLASTS_PER_FRAME go off in one step.
const BLAST_SHARE := 0.5
const BLAST_SHARE_STEP := 0.25
const BLAST_RADIUS := 28.0
const BLAST_RADIUS_PER_ROOT := 2.2
const BLAST_RADIUS_MAX := 84.0
const BLASTS_PER_FRAME := 10
const SELF_BLAST_FRAC := 0.04
const SELF_BLAST_GAP := 1.0
## "OWN BLAST" floats up this many times a run.
const SELF_BLAST_NOTES := 3
## Burn: per stack, this share of the hit's damage each second.
const BURN_SHARE := 0.12
const BURN_TIME := 3.0
const BURN_MAX_STACKS := 10
## Chill: slow per stack; a regular enemy freezes at CHILL_FREEZE_AT (an
## elite at twice that) and cannot freeze again for THAW_GUARD after it
## thaws. A frozen enemy takes FROZEN_BLAST_MULT from blasts (rule 3).
const CHILL_SLOW := 0.12
const CHILL_TIME := 2.5
const CHILL_FREEZE_AT := 4
const FREEZE_TIME := 1.2
const THAW_GUARD := 3.0
const BOSS_CHILL_MAX := 0.3
const FROZEN_BLAST_MULT := 2.0
## Chain: arcs to the nearest enemies in reach for a share of the hit.
const CHAIN_SHARE := 0.5
const CHAIN_REACH := 120.0
const CHAINS_PER_FRAME := 24
## Splinter: each shard carries this share of the hit. No shard bursts
## while SHOT_CAP player shots are in flight (a frame-time guard).
const SHARD_SHARE := 0.4
const SHOT_CAP := 200
## Static Field: enemies this close slow by STATIC_SLOW per copy.
const STATIC_RADIUS := 110.0
const STATIC_SLOW := 0.3
## Coal Heart heals while a burning enemy is this close.
const COAL_RADIUS := 150.0
## Ward (Kinetic Ward): blocks one hit, then recharges.
const WARD_RECHARGE := 5.0
## Momentum Coil and Anchor, per copy (Anchor also slows you while you
## fire).
const MOMENTUM_GAIN := 1.25
const MOMENTUM_LOSS := 0.75
const ANCHOR_GAIN := 1.3
const ANCHOR_SLOW := 0.7
## Forms (three members of one hidden family).
## Stormcaller: every STORM_PERIOD seconds lightning strikes the toughest
## enemy in sight for STORM_MULT shots' damage.
const STORM_PERIOD := 2.5
const STORM_MULT := 3.0
const STORM_REACH := 420.0
## Swarm: every SWARM_EVERY volleys a ring of SWARM_SHOTS.
const SWARM_EVERY := 8
const SWARM_SHOTS := 8
## Juggernaut: what touches the hero takes this many shots' damage and is
## thrown back.
const JUGGERNAUT_MULT := 4.0
const JUGGERNAUT_PUSH := 70.0
## Kilnborn: a burning enemy bursts when it dies, for this many seconds of
## its burn.
const KILN_BURST_SECONDS := 2.0

# ---------------------------------------------------------------- enemies


static func peon_count(wave: int) -> int:
	return int(round(5.0 + 1.42 * wave))


static func wave_clock(wave: int, boss_wave := BOSS_WAVE) -> float:
	## Seconds a regular wave has before the next one joins it.
	return (
		WAVE_CLOCK_BASE
		+ WAVE_CLOCK_PER_PEON * peon_count(wave)
		+ WAVE_CLOCK_PER_ELITE * elite_count(wave, boss_wave)
	)


static func elite_count(wave: int, boss_wave := BOSS_WAVE) -> int:
	if wave >= boss_wave:
		return 0
	return mini(6, 1 + int(floor((wave - 1) / 3.0)))


static func enemy_def(kind: String) -> Dictionary:
	return ENEMY_KINDS.get(kind, ENEMY_KINDS["scrapper"])


## Enemy HP multiplies per wave (x growth^(wave-1)). Bought upgrades stack
## multiplicatively (each Heavy Caliber is x1.25 damage), so linear growth
## fell behind and waves died before they could threaten; compounding HP
## keeps pace. The owner wants a win to take several attempts: sweeps with
## a quarter-second-reaction bot still won at these values but took damage
## most waves, so a person should need permanent meta upgrades to win.
## Phase E: slower, so overruns stop stacking into frantic block ends.
const ELITE_HP_GROWTH := 1.18
const PEON_HP_GROWTH := 1.16


static func enemy_hp(kind: String, wave: int, area := 1) -> float:
	var def := enemy_def(kind)
	var growth := ELITE_HP_GROWTH if def["class"] == "elite" else PEON_HP_GROWTH
	return float(def["hp"]) * pow(growth, wave - 1) * area_hp_mult(area)


static func enemy_speed_scale(wave: int) -> float:
	return minf(1.45, 1.0 + 0.03 * (wave - 1))


static func enemy_shot_dmg(kind: String, wave: int) -> float:
	return float(enemy_def(kind).get("shot_dmg", 8.0)) + 0.5 * wave


static func biome_index(biome_count: int, wave: int) -> int:
	## One biome per 5-wave segment; a 20-wave mega run wraps to the first.
	return int(floor((wave - 1) / 5.0)) % maxi(1, biome_count)


static func biome_for_wave(biomes: Array, wave: int) -> Dictionary:
	return BIOMES.get(biomes[biome_index(biomes.size(), wave)], BIOMES["foundry"])


const PEON_DMG := 6.0
const BRUTE_DMG := 12.0
const SPITTER_CONTACT_DMG := 8.0
const ENEMY_BULLET_SPEED := 210.0


## Balls dropped by one elite: a small guaranteed payout (5 at wave 1, 31 at
## wave 14). Deliberately low; the clean-clear bonus carries the skill reward.
static func elite_ball_drop(wave: int, bounty_mult: float) -> int:
	return int(round((3.0 + 2.0 * wave) * bounty_mult))


## Clean-clear bonus: paid when a wave is cleared. clean_clear_max scales
## down linearly with damage taken that wave, reaching zero at
## CLEAN_DAMAGE_ZERO of max HP lost; a wave with no damage at all pays
## FLAWLESS_MULT times the maximum. Summed over a run the maximum (~980,
## ~1,470 all flawless) is larger than the guaranteed elite drops (~870).
const CLEAN_DAMAGE_ZERO := 0.25
const FLAWLESS_MULT := 1.5


static func clean_clear_max(wave: int) -> int:
	return 10 + 8 * wave


static func clean_clear_bonus(wave: int, damage_taken: float, max_hp: float) -> int:
	if damage_taken <= 0.0:
		return int(round(clean_clear_max(wave) * FLAWLESS_MULT))
	var lost := damage_taken / maxf(1.0, max_hp)
	var quality := clampf(1.0 - lost / CLEAN_DAMAGE_ZERO, 0.0, 1.0)
	return int(round(clean_clear_max(wave) * quality))


# ---------------------------------------------------------------- boss

const BOSS_HP := 7000.0
## Boss summons spawn with this wave's enemy stats (see arena.spawn_summons).
const SUMMON_STATS_WAVE := 6
const BOSS_RADIUS := 34.0
## The boss steers around cover until this thin line of fire to the hero
## is clear (also gates its aimed shots).
const BOSS_LINE_OF_FIRE := 5.0
const BOSS_SPEED := 55.0
const BOSS_CONTACT_DMG := 10.5
const BOSS_BULLET_DMG := 5.5
const BOSS_BALL_DROP := 300
const BOSS_PHASE2_FRAC := 0.7
const BOSS_PHASE3_FRAC := 0.35
## The boss enrages late (docs/SIEVE_PLAN.md, section 6), so a tanky hero
## with little damage cannot stall forever: after BOSS_ENRAGE_AFTER seconds
## (twice that for the mega boss) its attacks come faster and hit harder,
## one step more every BOSS_ENRAGE_STEP seconds, up to BOSS_ENRAGE_MAX.
const BOSS_ENRAGE_AFTER := 180.0
const BOSS_ENRAGE_STEP := 15.0
const BOSS_ENRAGE_MAX := 10
## Per step: attack timers divide by (1 + RATE * step), damage multiplies by
## (1 + DMG * step).
const BOSS_ENRAGE_RATE := 0.1
const BOSS_ENRAGE_DMG := 0.1
const HAZARD_RADIUS := 64.0
const HAZARD_WARN_TIME := 1.0
const HAZARD_ACTIVE_TIME := 2.5
const HAZARD_DPS := 14.0

# ---------------------------------------------------------------- the Sieve
# The dropper board (docs/SIEVE_PLAN.md): fixed layouts in
# src/dropper/boards.gd, random gates placed in their slots each visit.

const BOARD_LEFT := 16.0
const BOARD_RIGHT := 464.0
const BOARD_TOP := 100.0
const BOARD_EXIT_Y := 812.0
const DROP_Y := 118.0
const BALL_RADIUS := 5.0
const GRAVITY := 1500.0
const WALL_RESTITUTION := 0.6
const LINE_RESTITUTION := 0.55
const PEG_RESTITUTION := 0.45
const BUMPER_RESTITUTION := 0.8
const MAX_BALL_SPEED := 900.0
## Balls on screen at once. Past this a multiplier or an add puts the extra
## balls inside the passing ball, which is drawn larger.
const MAX_SIM_BALLS := 600
## At most this many balls are dropped; each carries an equal share of the
## throw, so a big throw still has room to double on screen (Fable).
const DROP_MAX_VISIBLE := 150
const DROP_RATE := 38.0
## Every pour lasts at least this long, so there is time to steer (Fable).
const DROP_TIME := 4.5
const DROP_RATE_MIN := 6.0
const BOARD_TIMEOUT := 40.0
## A Sieve pays at most this many times its throw: the jackpot (Fable).
const JACKPOT_MULT := 12

## Multipliers never run out. x2 is common and x5 rare; the first Sieve of
## a run tops out at x4.
const MULT_WEIGHTS := [[2, 80], [3, 15], [4, 4], [5, 1]]


static func gate_limit(sieve_index: int) -> int:
	return 4 if sieve_index <= 0 else 5


## Adds give +2 to +5 balls (of the drop's size) per pass and run out.
const ADD_WEIGHTS := [[2, 35], [3, 30], [4, 22], [5, 13]]
const ADD_USES_MIN := 2
const ADD_USES_MAX := 5
## Subtracts take balls as they pass until their counter reaches 0, then
## switch off. The counter starts at 5 in ring 1's first Sieve and grows
## with each Sieve and ring, to at most 35 (the owner's range).
const SUB_START := 5
const SUB_PER_SIEVE := 4
const SUB_PER_RING := 3
const SUB_SPREAD := 4
const SUB_MAX := 35
## A moving subtract, the one to dodge, takes twice as many (Fable: a
## threat worth steering around), still at most SUB_MAX.
const MOVING_SUB_SCALE := 2


static func moving_sub_range(area: int, sieve_index: int) -> Vector2i:
	var span := sub_range(area, sieve_index)
	return Vector2i(
		mini(span.x * MOVING_SUB_SCALE, SUB_MAX), mini(span.y * MOVING_SUB_SCALE, SUB_MAX)
	)


static func sub_range(area: int, sieve_index: int) -> Vector2i:
	var low := SUB_START + SUB_PER_SIEVE * maxi(0, sieve_index) + SUB_PER_RING * maxi(0, area - 1)
	low = mini(low, SUB_MAX)
	return Vector2i(low, mini(low + SUB_SPREAD, SUB_MAX))


## Gates per visit, by level (revision 4b, so a good route takes reading):
## each level of lanes gets one multiplier (on a board of three levels, two
## of them do; a level of two lanes, half the time, as its multiplier is
## too easy to find); its other lanes get a subtract, then an add, in turn.
## A moving gate is a multiplier to chase or a subtract to dodge. A moving
## multiplier takes one level's multiplier away (Fable: following it earns
## value rather than adding it), and the level left keeps its multiplier
## even with two lanes. A "?" takes the place of one lane's subtract or add.
const LEVEL_MULTS := 1
const MULT_LEVELS_MAX := 2
const TWO_LANE_MULT_CHANCE := 0.5
const MOVING_MULT_CHANCE := 0.4
## At most this many gates on a board; lanes past it stay empty (Fable).
const GATE_MAX := 8
## The "?" gate: rolled once per board, hidden until a ball hits it.
const MYSTERY_CHANCE := 0.55
const MYSTERY_WEIGHTS := [["mult", 50], ["add", 30], ["sub", 20]]

# ---------------------------------------------------------------- economy

## Upgrades cost balls. The shop opens only after the Sieve (the dropper,
## every DROPPER_EVERY waves), not after regular waves. There is no purchase
## limit, but every upgrade bought this run makes the next UPGRADE_GROWTH
## times dearer, so items bought grow only with the log of balls earned:
## twice the balls buys about three more (the owner: a lucky Sieve bought
## "15 pages" under the old fixed step; docs/PLAYTEST2_PLAN.md section 3a).
const UPGRADE_BASE_COST := 20
const UPGRADE_GROWTH := 1.25
## A reroll costs this share of the next item's price (at least
## REROLL_MIN), doubling within a shop: under geometric prices a flat
## reroll would be nearly free and every shop would be fished (Fable).
const REROLL_SHARE := 0.15
const REROLL_MIN := 5


static func upgrade_cost(bought: int) -> int:
	return int(round(UPGRADE_BASE_COST * pow(UPGRADE_GROWTH, maxi(0, bought))))


static func reroll_cost(price: int, rerolls_used: int) -> int:
	var base := maxi(REROLL_MIN, int(round(price * REROLL_SHARE)))
	return base * int(pow(2.0, rerolls_used))


## End-of-run gold grows with the square root of every ball the run earned
## (the bank, balls spent in the shop, and what the Sieves added), so a
## jackpot run pays more but not a ring's worth (the owner: one run "fully
## leveled my town"; docs/PLAYTEST2_PLAN.md section 3b).
const GOLD_ROOT_WIN := 30.0
const GOLD_ROOT_LOSS := 14.0


static func ball_conversion(balls_earned: int, root: float, golden_touch: float) -> int:
	return int(root * sqrt(maxf(0.0, balls_earned)) * (1.0 + golden_touch))


static func defeat_gold(wave: int, balls_earned: int, golden_touch := 0.0) -> int:
	return wave * 12 + ball_conversion(balls_earned, GOLD_ROOT_LOSS, golden_touch)


static func victory_gold(
	balls_earned: int, hp_frac: float, golden_touch: float, wave_count := WAVE_COUNT
) -> int:
	var conversion := ball_conversion(balls_earned, GOLD_ROOT_WIN, golden_touch)
	var perf := int(round(200.0 * clampf(hp_frac, 0.0, 1.0)))
	return wave_count * 12 + 300 + conversion + perf


static func victory_materials(flawless_boss: bool) -> int:
	return 4 if flawless_boss else 3


# ---------------------------------------------------------------- campaign
# Areas: beat the boss MEGA_UNLOCK_WINS times in an area to unlock the mega
# run (MEGA_WAVE_COUNT waves, mega boss). Beating the mega boss clears the
# area: the next area wipes gold, materials and feature unlocks (the Town,
# its building levels and unlocked characters stay), its enemies are
# tougher, and every cleared area adds a permanent gold bonus.

const MEGA_UNLOCK_WINS := 3
const MEGA_WAVE_COUNT := 20
const MEGA_BOSS_HP_MULT := 5.0
## Ring difficulty: ring 2's enemies have AREA_HP_FIRST times ring 1's
## health and hit AREA_DMG_FIRST times as hard; each ring after multiplies
## those by AREA_HP_SCALE and AREA_DMG_SCALE. The first step is the biggest
## because clearing ring 1 is the player's biggest jump in kept power (the
## Town fills out); a single compounding scale made ring 2 too easy and
## ring 4 too hard (docs/MENU_PLAN.md, 3d).
## All damage the hero takes in every ring, the boss's too, is also scaled
## by ENEMY_DMG_SCALE (run_state.set_campaign; phase E).
const ENEMY_DMG_SCALE := 0.7
const AREA_HP_FIRST := 2.0
const AREA_HP_SCALE := 1.57
const AREA_DMG_FIRST := 1.70
const AREA_DMG_SCALE := 1.16
## Kept power stops growing around ring 5 (Lantern 10, 5-star gear, statues
## at 5), so from AREA_LATE_RING on each ring climbs only by AREA_HP_LATE and
## AREA_DMG_LATE: a slow, endless climb, not a wall with nothing left to buy.
const AREA_LATE_RING := 6
const AREA_HP_LATE := 1.15
const AREA_DMG_LATE := 1.07
## Gold bonus per cleared ring, never wiped; double from AREA_GOLD_LATE_RING.
const AREA_GOLD_BONUS := 0.25
const AREA_GOLD_LATE_RING := 5


static func dropper_waves(wave_count: int) -> Array:
	## A Sieve after every DROPPER_EVERY waves, and one just before the boss
	## (the last block of waves ends in the boss, so its Sieve comes first;
	## the owner, docs/SIEVE_PLAN.md): [5, 10, 14] for a 15-wave run and
	## [5, 10, 15, 19] for the 20-wave mega run.
	var waves: Array = range(DROPPER_EVERY, wave_count - 1, DROPPER_EVERY)
	if wave_count > 2:
		waves.append(wave_count - 1)
	return waves


static func area_curve(area: int, first: float, scale: float, late: float) -> float:
	## 1 in ring 1, `first` in ring 2, times `scale` per ring up to the ring
	## before AREA_LATE_RING, then times `late` per ring.
	if area <= 1:
		return 1.0
	var steady := mini(area, AREA_LATE_RING - 1)
	return first * pow(scale, steady - 2) * pow(late, area - steady)


static func area_hp_mult(area: int) -> float:
	return area_curve(area, AREA_HP_FIRST, AREA_HP_SCALE, AREA_HP_LATE)


static func area_dmg_mult(area: int) -> float:
	return area_curve(area, AREA_DMG_FIRST, AREA_DMG_SCALE, AREA_DMG_LATE)


static func boss_hp(area: int, mega: bool) -> float:
	return BOSS_HP * area_hp_mult(area) * (MEGA_BOSS_HP_MULT if mega else 1.0)


static func area_gold_mult(area: int) -> float:
	return 1.0 + AREA_GOLD_BONUS * (maxi(0, area - 1) + maxi(0, area + 1 - AREA_GOLD_LATE_RING))


# ---------------------------------------------------------------- meta shop

const META_UPGRADES := [
	{
		"id": "vital",
		"name": "Vitality",
		"desc": "+12 Max HP per level",
		"max": 10,
		"base_cost": 250,
		"growth": 1.55,
		"per": 12.0,
	},
	{
		"id": "power",
		"name": "Power",
		"desc": "+8% Damage per level",
		"max": 10,
		"base_cost": 300,
		"growth": 1.6,
		"per": 0.08,
	},
	{
		"id": "rapid",
		"name": "Rapid Fire",
		"desc": "+6% Fire Rate per level",
		"max": 8,
		"base_cost": 300,
		"growth": 1.6,
		"per": 0.06,
	},
	{
		"id": "swift",
		"name": "Swiftness",
		"desc": "+4% Move Speed per level",
		"max": 6,
		"base_cost": 225,
		"growth": 1.5,
		"per": 0.04,
	},
	{
		"id": "headstart",
		"name": "Head Start",
		"desc": "+5 starting Balls per level",
		"max": 10,
		"base_cost": 200,
		"growth": 1.5,
		"per": 5.0,
	},
	{
		"id": "bounty",
		"name": "Elite Bounty",
		"desc": "+12% Balls from elites per level",
		"max": 10,
		"base_cost": 275,
		"growth": 1.6,
		"per": 0.12,
	},
]

const META_UNLOCKS := [
	{
		"id": "mystery",
		"name": "Mystery Magnet",
		"desc": "A ? gate spawns on every Sieve board",
		"cost": 3,
	},
	{
		"id": "fourth",
		"name": "Wider Choice",
		"desc": "Upgrade phases offer 4 options instead of 3",
		"cost": 5,
	},
	{
		"id": "char_blitz",
		"name": "Unlock BLITZ",
		"desc": "New playable character: fast, fragile, bullet hose",
		"cost": 8,
	},
	{
		"id": "char_bastion",
		"name": "Unlock BASTION",
		"desc": "New playable character: armored juggernaut",
		"cost": 6,
	},
	{
		"id": "char_jinx",
		"name": "Unlock JINX",
		"desc": "New playable character: crits, luck and gold",
		"cost": 7,
	},
	{
		"id": "char_volt",
		"name": "Unlock VOLT",
		"desc": "New playable character: innate piercing shots",
		"cost": 9,
	},
]


static func meta_cost(def: Dictionary, level: int) -> int:
	return int(round(def["base_cost"] * pow(def["growth"], level)))


# ---------------------------------------------------------------- hero levels
# Each hero's own level, bought with gold on the Equipment page and wiped
# with gold at a ring clear (docs/MENU_PLAN.md, Equipment, hero level). It
# spends the gold a ring leaves over once its buildings are at the cap.

const HERO_LEVEL_MAX := 15
const HERO_LEVEL_BASE_COST := 240
const HERO_LEVEL_GROWTH := 1.22
## Per level, multiplied in after the buildings and statues.
const HERO_LEVEL_HP := 0.02
const HERO_LEVEL_DMG := 0.02
## Milestone levels: each adds starting balls, so a level feels like a step.
const HERO_LEVEL_MILESTONES := [5, 10, 15]
const HERO_LEVEL_MILESTONE_BALLS := 5


static func hero_level_cost(level: int) -> int:
	## Gold to go from `level` to `level + 1`.
	return int(round(HERO_LEVEL_BASE_COST * pow(HERO_LEVEL_GROWTH, maxi(0, level))))


static func hero_level_balls(level: int) -> int:
	## Starting balls from the milestones reached at `level`.
	var n := 0
	for m: int in HERO_LEVEL_MILESTONES:
		if level >= m:
			n += 1
	return n * HERO_LEVEL_MILESTONE_BALLS


static func hero_level_text(level: int) -> String:
	## "+14% max HP · +14% damage · +5 starting balls" (or "No bonus yet").
	if level <= 0:
		return "No bonus yet"
	var pct := roundi(HERO_LEVEL_HP * 100.0 * level)
	var text := "+%d%% max HP  ·  +%d%% damage" % [pct, roundi(HERO_LEVEL_DMG * 100.0 * level)]
	var balls := hero_level_balls(level)
	if balls > 0:
		text += "  ·  +%d starting balls" % balls
	return text


# ---------------------------------------------------------------- helpers


static func fmt(n: int) -> String:
	## Compact number formatting for big ball banks: 1.2K, 3.4M ...
	var neg := n < 0
	var v := absi(n)
	var out: String
	if v < 1000:
		out = str(v)
	elif v < 1000000:
		out = _fmt_scaled(v, 1000.0, "K")
	elif v < 1000000000:
		out = _fmt_scaled(v, 1000000.0, "M")
	else:
		out = _fmt_scaled(v, 1000000000.0, "B")
	return ("-" + out) if neg else out


static func _fmt_scaled(v: int, div: float, suffix: String) -> String:
	var x := v / div
	if x >= 100.0:
		return "%d%s" % [int(round(x)), suffix]
	return "%.1f%s" % [x, suffix]


static func pick_weighted(rng: RandomNumberGenerator, pairs: Array) -> Variant:
	## pairs: Array of [value, weight]. Returns the picked value.
	var total := 0
	for p: Array in pairs:
		total += int(p[1])
	var roll := rng.randi_range(1, maxi(1, total))
	for p: Array in pairs:
		roll -= int(p[1])
		if roll <= 0:
			return p[0]
	return pairs[pairs.size() - 1][0]
