class_name RunState
extends RefCounted
## All mutable state for a single run: character stats (after meta perks and
## in-run upgrades), the ball bank, and flags set by upgrades.

const BalanceS := preload("res://src/balance.gd")
const DecorS := preload("res://src/town_decor.gd")
const GearS := preload("res://src/gear.gd")
const TuneS := preload("res://src/item_tuning.gd")
const DawnS := preload("res://src/dawnlight.gd")
const UpgradesS := preload("res://src/upgrades.gd")

var character_id := "ranger"
## The hero's own level when the run began (Meta.hero_level).
var hero_level := 0

# Combat stats (mutated by upgrades).
var max_hp := 100.0
var hp := 100.0
var dmg := 10.0
var fire_rate := 3.0
var move_speed := 170.0
var crit_chance := 0.05
var crit_mult := BalanceS.CRIT_MULT
var projectiles := 1
var pierce := 0
var burst_interval := 0
var volleys := 0
var elite_heal := 0.0
var bullet_speed := BalanceS.BULLET_SPEED
var bullet_radius := BalanceS.BULLET_RADIUS
var dmg_taken_mult := 1.0
## The ring's damage scale (Balance.area_dmg_mult times ENEMY_DMG_SCALE),
## applied after the hero's own reductions and their floor. Set by
## set_campaign.
var area_dmg_mult := 1.0
## The ring's lights this Eclipse started with (src/dawnlight.gd).
var dawn := 0
## The ring's health scale (Balance.area_hp_mult). Flat thorns damage is
## multiplied by it so Thornroot keeps its bite in later rings (Fable).
var area_hp_mult := 1.0
var regen := 0.0
## Damage against elites (not bosses): the Huntress Statue.
var elite_dmg_mult := 1.0
## The Town's Glow: extra run gold (0.1 is +10%). Set when the run starts.
var glow_bonus := 0.0
## Ember's burst: damage (a share of the shot) and radius (gear raises both).
var burst_mult := 0.8
var burst_radius := 72.0
## Gear twists (src/gear.gd): Wayfinder's sure crit every Nth volley,
## Overcharge's extra projectile above half health, High Roller's crit gold.
var sure_crit_every := 0
var overcharge := false
var crit_gold := false
var crit_gold_earned := 0

# One-shot flags.
var second_wind_ready := false
var second_wind_frac := 0.3

# Defense modifiers.
var thorns := 0.0
var kinetic_shield := false
var shield_recharge := 4.0
## The shot pipeline (Balance, "shot pipeline"; docs/PLAYTEST2_PLAN.md
## section 4). Pattern and feed:
var spread := BalanceS.SPREAD_STEP
var rear_shots := 0
## Side Cannons: shots to each side, per volley.
var side_shots := 0
## Random stray of each shot (radians, standard deviation).
var jitter := 0.0
## Flight:
var shot_range := BalanceS.SHOT_RANGE
var lob := false
var orbit := 0
var boomerang := false
var homing := 0
var phasing := false
var bounces := 0
## On hit (stacks):
var blast := 0
var burn := 0
var chill := 0
var chain := 0
var split := 0
## Knockback Slug's shove (copies) and Marked Rounds' mark (copies).
var knockback := 0
var mark := 0
## Body:
var blast_proof := false
## Blast Plate: half damage from exploders.
var exploder_guard := false
## Thornhide: contact damage in shots (times dmg).
var thorn_shot := 0.0
var coal_heal := 0.0
## Coal Heart: the chance a hit sets a burn of its own.
var coal_ignite := 0.0
var static_k := 0
var momentum_k := 0
var anchor_k := 0
## Live items (read at the moment they act): Recoil Spring (against the
## damage the run started with), Wild Eye, Fast as the Wind (copies) and
## Mending Moss (the share healed on a wave cleared in time).
var recoil := false
var start_dmg := 10.0
var wild_eye := false
var fast_wind := 0
var mending := 0.0
## Batch 1b (docs/ITEM_WEB.md section 5): Big Game's live bonus against
## elites and the boss; Loaded Dice; Tunnel Vision's aim reach (also Wild
## Eye's and the nearest-enemy search's); Copper Wire's arc reach and
## extra jump; Deep Freeze; Dig In and Padded Coat (damage taken while
## still, and from enemy shots); Thick Skin's extra safe time; Close
## Shave's miss chance; Poultice's share on every heal.
var big_game := 0.0
var crit_reroll := false
var aim_reach := BalanceS.AIM_REACH
var chain_reach := BalanceS.CHAIN_REACH
var chain_extra := 0
var freeze_mult := 1.0
var still_taken_mult := 1.0
var shot_taken_mult := 1.0
var iframe_bonus := 0.0
var dodge := 0.0
var heal_mult := 1.0
## D2b-ii (docs/ITEM_WEB.md section 6).
var hot_barrel := false
var crowd_surfer := false
var red_line := false
var ball_feed := false
var borrowed_time := false
var oath_keeper := false
var bank_rate := 0.0
var doubling_gate := false
## Companions (D2c; docs/ITEM_WEB.md rule 8): bodies per kind, the Medic's
## and the Courier's copies, and how many companion items in all.
var gun_drones := 0
var ghosts := 0
var fetch_drones := 0
var guard_pups := 0
var plinko_pals := 0
var medic := 0
var courier := 0
var companions := 0
var overclock := false
## Courier parcels taken this run: stat -> the "+X%" it adds (summed with
## the items' "+X%", at most TuneS.PARCEL_MAX each).
var parcels := {}
## D4a-i, the shot items of batch 2 (docs/ITEM_WEB.md section 6): flags,
## Spiral Barrel's sweeping shots and Undertow's copies.
var echo_step := false
var spiral_shots := 0
var burst_fire := false
var clean_barrel := false
var gold_round := false
var opening_shot := false
var stare_down := false
var straggler := false
var spotless := false
var hang_fire := false
var slipstream := false
var long_shot := false
var swell := false
var eggshell := false
var near_miss := false
var undertow := 0
var wildfire := false
var cork := false
var grab_bag := false
## D4a-ii, the body items of batch 2 (docs/ITEM_WEB.md section 6): flags,
## and Small Frame's size.
var pocket_shield := false
var hero_scale := 1.0
var last_gasp := false
var long_stride := false
var skittish := false
var headlong := false
var back_wall := false
var brimful := false
var startle := false
var return_sender := false
var stomp_boots := false
## Healing that went past full HP since the hero last looked (Brimful).
var overheal := 0.0
## D4b-i, the new combat systems of batch 2 (docs/ITEM_WEB.md section 6).
var blight := false
var static_charge := false
var cinder_trail := false
var scorched := false
var afterimage := false
var trowel := false
var second_hand := false
var snooze := false
## Snooze: the block (the next Sieve's index) whose snooze is spent.
var snooze_block := -1
## D4b-ii, balls and the Sieve (docs/ITEM_WEB.md section 6).
var split_peg := false
var tight_gate := false
var ball_armour := false
var ball_rush := false
var ripe_balls := false
var ball_mines := false
var pick_me_up := false
var fools_gold := false
var sieve_echo := false
var bruise_jar := false
## Sieve Echo: the damage share the last Sieve's growth is worth (set at
## every Sieve, owned or not, so buying it after one pays at once).
var echo := 0.0
## Bruise Jar: balls jarred this block and the hits that filled it.
var jar := 0
var jar_hits := 0
## Pacts (TuneS.PACT_*): none, owed (the curse is on) or kept (the reward).
## A pact is taken in a shop and kept as the next Sieve's board opens.
var ember := 0
var blood := 0
var debt := 0
## A pact was taken in this shop: no second one until the next.
var pact_shop := false
## Gatekeeper's Oath: gates stored for the next Sieve (above 0, that many
## ×2 gates; below, that many −30 gates).
var oath := 0
## Forms: the families completed, those not yet announced, and their powers.
var forms: Array = []
var pending_forms: Array = []
var kiln_bursts := false
var storm := false
var swarm_every := 0
var juggernaut := false
## Damage the hero took from its own blasts, and all damage taken (the gate
## keeps the self-blast share in view).
var self_damage := 0.0
var damage_taken := 0.0
var self_blasts := 0
## Blasts the per-step budget swallowed (Balance.BLASTS_PER_FRAME).
var blasts_dropped := 0
var blasts_fired := 0

# Dropper / economy modifiers.
var elite_ball_mult := 1.0
var lucky_gates := 0
var gate_hacker := false
var mystery_guaranteed := false
var golden_touch := 0.0
var ball_gravity_mult := 1.0
var ball_restitution_mult := 1.0
var magnet_strength := 0.0
## Scoop (pickup reach, a share of Pickups.REACH), Deep Pockets (bonus on
## balls picked up, with the fraction carried) and the shop's own items:
## Haggler's price share, Extra Shelf's cards and Second Look's free
## rerolls. The fourth-card unlock is copied in so Extra Shelf is only
## offered while the shop has room.
var pickup_reach := 1.0
var pickup_bonus := 0.0
var pickup_carry := 0.0
var price_mult := 1.0
var shop_extra := 0
var free_rerolls := 0
var fourth_card := false

## The item-driven fields as they stood before any item (src/upgrades.gd,
## recompute).
var base := {}

# Biome order for this run: one biome per 5-wave segment.
var biomes: Array = ["foundry", "mire", "void"]

# Campaign: which area this run is in and whether it's the mega run.
var area := 1
var mega := false
var wave_count := BalanceS.WAVE_COUNT

# Progress.
var wave := 1
var balls := 0
## Balls spent in the shop (upgrades and rerolls); still counted for
## end-of-run gold.
var balls_spent := 0
## In the bag before the first wave: they buy upgrades but pay no gold.
var start_balls := 0
## The part of the bank already thrown in a Sieve. Each Sieve throws only
## the balls earned since the last one (the owner: no double dipping), so
## this part is never thrown again. Spending lowers it.
var banked := 0
## Net balls the Sieves added this run (what came back minus what was
## thrown).
var sieve_gain := 0
## Sieve boards seen this run (base ids), so a run does not repeat one.
var sieve_boards: Array = []
## Damage taken in the current wave; the clean-clear bonus shrinks with it.
var wave_damage := 0.0
## Clean-clear bonus balls earned this run (the skill reward).
var clean_bonus_total := 0
var bonus_gold := 0
## F4 (docs/THREATS_PLAN.md): the ring the threats follow (the run's own,
## unless --threats=N sets another for a test); a Ball Thief fell, so the
## next Sieve has a treasure ball; Shards and Night Caches found on the way,
## paid when the run ends, won or lost; and counts for the run log.
var threat_ring := 1
var treasure_due := false
var bonus_shards := 0
var night_caches := 0
var corrupt_waves := 0
var corrupt_clean := 0
var treasure_gold := 0
var treasure_shards := 0
var thieves := 0
var thieves_caught := 0
var thieves_away := 0
var thief_lost := 0
var mimics := 0
var mimic_bites := 0
## Damage taken this run by what dealt it (the run log's worst five).
var hurt_by := {}
var kills := 0
var elite_kills := 0
## Critical hits landed: a deed for the Mage Statue.
var crits := 0
var rerolls_this_phase := 0
## Waves whose clock ran out and let the next wave in, and block-end waves
## that turned frantic (the wave clock).
var overruns := 0
var frantic_waves := 0
## How much of its clock each cleared wave used, in percent ("x": ran out).
var clocks: Array[String] = []
## Damage taken while a wave was frantic (the gate checks it bites).
var frantic_damage := 0.0
var picked_upgrades: Array = []
## Upgrades a gear set started the run with (not bought: no price rise).
var granted_upgrades: Array = []
var boss_flawless := true
var autoplay := false
## Autoplay only: seconds between bot movement decisions (0 = every frame).
var bot_reaction := 0.0
## Autoplay only: the Sieve player (careless, average or skilled).
var bot_aim := "average"


static func build(
	char_id: String,
	meta_levels: Dictionary,
	unlocks: Dictionary,
	monuments := {},
	gear := [],
	hero_level := 0
) -> RunState:
	## meta_levels: {upgrade_id: level}, unlocks: {unlock_id: true},
	## monuments: {statue_id: level} (the Town's earned statues),
	## gear: the hero's equipped items, [{id, star}] with stars already
	## capped by the Forge (Meta.snapshot_gear), hero_level: the hero's own
	## level (Meta.hero_level).
	var run := RunState.new()
	run.character_id = char_id
	var cfg: Dictionary = BalanceS.CHARACTERS.get(char_id, BalanceS.CHARACTERS["ranger"])
	run.max_hp = cfg["hp"]
	run.dmg = cfg["dmg"]
	run.fire_rate = cfg["fire_rate"]
	run.move_speed = cfg["speed"]
	run.crit_chance = cfg["crit"]

	for def: Dictionary in BalanceS.META_UPGRADES:
		var lvl: int = int(meta_levels.get(def["id"], 0))
		if lvl <= 0:
			continue
		var bonus: float = def["per"] * lvl
		match def["id"]:
			"vital":
				run.max_hp += bonus
			"power":
				run.dmg *= 1.0 + bonus
			"rapid":
				run.fire_rate *= 1.0 + bonus
			"swift":
				run.move_speed *= 1.0 + bonus
			"headstart":
				run.balls += int(bonus)
			"bounty":
				run.elite_ball_mult += bonus

	# The Town's statues (src/town_decor.gd).
	for m: Dictionary in DecorS.MONUMENTS:
		var lvl: int = clampi(int(monuments.get(m["id"], 0)), 0, DecorS.MONUMENT_MAX)
		if lvl <= 0:
			continue
		var per: float = float(m["per"]) * lvl
		match m["id"]:
			"bulwark":
				run.dmg_taken_mult *= 1.0 - per
			"mage":
				run.crit_chance += per
				run.crit_mult += DecorS.MAGE_CRIT_DMG * lvl
			"huntress":
				run.elite_dmg_mult += per
			"sun":
				run.regen += per

	# The hero's own level (bought on the Equipment page, wiped at a ring
	# clear).
	run.hero_level = clampi(hero_level, 0, BalanceS.HERO_NIGHT_MAX)
	var steps := BalanceS.hero_level_steps(run.hero_level)
	run.max_hp *= 1.0 + BalanceS.HERO_LEVEL_HP * steps
	run.dmg *= 1.0 + BalanceS.HERO_LEVEL_DMG * steps
	run.balls += BalanceS.hero_level_balls(run.hero_level)

	# Character innate perks.
	var innate: Dictionary = cfg.get("innate", {})
	for key: String in innate:
		match key:
			"dmg_taken_mult":
				run.dmg_taken_mult *= float(innate[key])
			"lucky_gates":
				run.lucky_gates += int(innate[key])
			"golden_touch":
				run.golden_touch += float(innate[key])
			"burst_interval":
				run.burst_interval = int(innate[key])
			"elite_heal":
				run.elite_heal = float(innate[key])
			"pierce":
				run.pierce += int(innate[key])

	if unlocks.get("mystery", false):
		run.mystery_guaranteed = true
	run.fourth_card = bool(unlocks.get("fourth", false))
	# Gear last: its twists bend the innate traits above. Its set grants are
	# items, taken once the base is fixed.
	var grants: Array = GearS.apply(run, gear)
	UpgradesS.snapshot(run)
	for id: String in grants:
		UpgradesS.grant(run, id)
	# Recoil Spring measures from here, gear-set grants included.
	run.start_dmg = run.dmg
	run.start_balls = run.balls
	run.biomes = BalanceS.BIOMES.keys()
	run.biomes.shuffle()
	run.hp = run.max_hp
	return run


func set_campaign(area_number: int, is_mega: bool) -> void:
	area = maxi(1, area_number)
	threat_ring = area
	area_dmg_mult = BalanceS.area_dmg_mult(area) * BalanceS.ENEMY_DMG_SCALE
	area_hp_mult = BalanceS.area_hp_mult(area)
	mega = is_mega
	wave_count = BalanceS.MEGA_WAVE_COUNT if is_mega else BalanceS.WAVE_COUNT


func take_dawn(lights: int) -> void:
	## Dawnlight, right after set_campaign: only an Eclipse has it. Recoil
	## Spring measures from the damage with it.
	dawn = lights if mega else 0
	dmg *= DawnS.dealt(dawn)
	start_dmg *= DawnS.dealt(dawn)
	# Every purchase rebuilds the damage from the base (upgrades.gd).
	if base.has("dmg"):
		base["dmg"] *= DawnS.dealt(dawn)
	area_dmg_mult *= DawnS.taken(dawn)


func foe_dmg() -> float:
	## What a blow is scaled by in this wave.
	var eased: bool = mega and wave >= BalanceS.MEGA_EASE_FROM
	return area_dmg_mult * (BalanceS.mega_ease(area) if eased else 1.0)


func thorns_damage() -> float:
	## What thorns deal to an attacker: gear's flat thorns scale with the
	## ring's enemy health; Thornhide and Juggernaut deal shots' damage.
	var shots := thorn_shot + (BalanceS.JUGGERNAUT_MULT if juggernaut else 0.0)
	return thorns * area_hp_mult * DawnS.dealt(dawn) + shots * dmg


func dropper_waves() -> Array:
	return BalanceS.dropper_waves(wave_count)


func upgrade_price() -> int:
	## Every upgrade bought this run raises the price of the next one,
	## except the shop's own items (Haggler, Extra Shelf, Second Look), so
	## buying them is never a hidden loss, and the pacts (free: the curse is
	## their price). Haggler takes a share off.
	var bought := 0
	for id: String in picked_upgrades:
		if str(UpgradesS.find(id).get("stage", "")) not in ["shop", "pact"]:
			bought += 1
	return maxi(1, int(round(BalanceS.upgrade_cost(bought) * price_mult)))


func pocket(picked: int) -> int:
	## Balls picked up off the floor, plus Deep Pockets' share (never on
	## the wave-end sweep or on its own bonus), the fraction carried so
	## small piles still count.
	if picked <= 0 or pickup_bonus <= 0.0:
		return picked
	pickup_carry += picked * pickup_bonus
	var extra := int(pickup_carry)
	pickup_carry -= extra
	return picked + extra


func reroll_cost() -> int:
	## Second Look: the first rerolls in each shop are free; paid ones
	## then start from the first price.
	if rerolls_this_phase < free_rerolls:
		return 0
	return BalanceS.reroll_cost(upgrade_price(), rerolls_this_phase - free_rerolls)


func balls_earned() -> int:
	return balls + balls_spent


func sieve_throw() -> int:
	## What the next Sieve throws: the balls earned since the last one.
	return maxi(0, balls - banked)


func spend(amount: int) -> void:
	## Pay for an upgrade or a reroll.
	balls -= amount
	balls_spent += amount
	banked = mini(banked, balls)


func bank_sieve(thrown: int, returned: int) -> void:
	## A Sieve threw `thrown` (already out of the bank) and returned
	## `returned`. Everything in the bank is now banked. Sieve Echo reads
	## the growth, in the "+X%" tier (second reviewer), so the stats are
	## rebuilt.
	balls += returned
	sieve_gain += returned - thrown
	banked = balls
	if thrown > 0:
		echo = TuneS.echo_share(returned / float(thrown) - 1.0)
		UpgradesS.recompute(self)


func jar_hit() -> void:
	## Bruise Jar: a hit that landed jars as many balls as the wave number,
	## for the first JAR_HITS hits of a block. Not after the last Sieve,
	## when no board is left to empty it (the boss wave).
	if wave > dropper_waves().back():
		return
	if bruise_jar and jar_hits < TuneS.JAR_HITS:
		jar_hits += 1
		jar += wave


func empty_jar() -> int:
	## As the Sieve opens, the jar joins the throw (earned since the last
	## one, so it is thrown and counts for gold), and a new block starts.
	var got := jar
	balls += got
	jar = 0
	jar_hits = 0
	return got


func take_pact(id: String) -> void:
	## The curse starts at once (Blood Oath's in the stats, rebuilt next).
	pact_shop = true
	match id:
		"ember_pact":
			ember = TuneS.PACT_OWED
		"blood_oath":
			blood = TuneS.PACT_OWED
		"debt_pact":
			debt = TuneS.PACT_OWED
			balls += TuneS.DEBT_BALLS
			banked += TuneS.DEBT_BALLS


func keep_pacts() -> Array:
	## As the next Sieve's board opens: Ember Pact and Blood Oath pay (the
	## max HP gained is healed). Debt Pact is paid by this Sieve's result.
	## Returns the floater lines.
	var lines: Array = []
	if ember == TuneS.PACT_OWED:
		ember = TuneS.PACT_KEPT
		lines.append("EMBER PACT KEPT  +1 SHOT")
	if blood == TuneS.PACT_OWED:
		blood = TuneS.PACT_KEPT
		lines.append("BLOOD OATH KEPT  +50% MAX HP")
	if not lines.is_empty():
		var before := max_hp
		UpgradesS.recompute(self)
		heal(maxf(0.0, max_hp - before))
	return lines


func pay_debt(thrown: int, returned: int) -> int:
	## Debt Pact: the Sieve after it keeps only DEBT_KEEP of its gain (a
	## losing pour is unchanged). Returns the balls taken off `returned`;
	## a skipped board (nothing thrown) settles it for nothing.
	if debt != TuneS.PACT_OWED:
		return 0
	debt = TuneS.PACT_KEPT
	var gain := returned - thrown
	if gain <= 0:
		return 0
	return gain - int(floor(gain * TuneS.DEBT_KEEP))


func pal_bodies() -> int:
	## Companion bodies on the field: one each, the Medic one however many
	## copies (the Courier only visits).
	return gun_drones + ghosts + fetch_drones + guard_pups + plinko_pals + mini(medic, 1)


func oath_step(in_time: bool) -> void:
	## Gatekeeper's Oath: a wave cleared in time stores a ×2 gate for the
	## next Sieve; running out of time takes it back, or stores a −30 gate.
	## One ×2 at most, two −30s at most.
	if not oath_keeper:
		return
	oath = clampi(oath + (1 if in_time else -1), -TuneS.OATH_MAX_MINUS, TuneS.OATH_MAX_X2)


func bank_interest() -> int:
	## Ball Bank: the balls kept back from the last Sieve earn a share as
	## the next one opens. They stay kept back (they are not thrown).
	if bank_rate <= 0.0 or banked <= 0:
		return 0
	var gain := int(banked * bank_rate)
	balls += gain
	banked += gain
	return gain


func gold_balls() -> int:
	## The balls that count for end-of-run gold: all that were won in the
	## run, not the ones it started with (they made quitting in wave 1 pay).
	## The square root in Balance.ball_conversion already flattens a jackpot,
	## so the Sieves' gains need no discount (Fable).
	return maxi(0, balls_earned() - start_balls)


func heal(amount: float) -> float:
	## Every heal goes through here, so Poultice reads them all. Returns
	## what was actually restored.
	if amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount * heal_mult)
	overheal += amount * heal_mult - (hp - before)
	return hp - before


func heal_fraction(frac: float) -> void:
	heal(max_hp * frac)


func hp_frac() -> float:
	return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
