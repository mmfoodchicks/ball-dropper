#!/usr/bin/env python3
"""Writes src/item_data.gd, the in-run item catalog (docs/ITEM_WEB.md).

Run from the repo root: python3 tools/make_item_data.py
"""
import json
I = []
def it(id, name, quote, text, stage, weight, max=3, staple=False, add=None, pct=None, mul=None, set=None, take=None, needs=None):
    d = {"id": id, "name": name, "quote": quote, "text": text, "stage": stage, "weight": weight, "max": max}
    if staple: d["staple"] = True
    if needs: d["needs"] = needs
    for k, v in (("add", add), ("pct", pct), ("mul", mul), ("set", set), ("take", take)):
        if v: d[k] = v
    I.append(d)

# staples
it("hair_trigger", "Hair Trigger", "Twitchy.", "+20% fire rate.", "feed", 10, staple=True, pct={"fire_rate": 0.20})
it("whetstone", "Whetstone", "A little edge goes a long way.", "+20% damage.", "feed", 10, staple=True, pct={"dmg": 0.20})
it("light_boots", "Light Boots", "Lighter than they look.", "+12% speed.", "body", 10, staple=True, pct={"move_speed": 0.12})
it("heart_jar", "Heart Jar", "A spare, just in case.", "+25 max HP and heal 25.", "body", 10, staple=True, add={"max_hp": 25.0}, take={"heal": 25.0})
it("mending_moss", "Mending Moss", "Grows back, given time.", "Clear a wave in time: heal 12% of max HP.", "body", 10, staple=True, add={"mending": 0.12})
it("keen_edge", "Keen Edge", "Find the gap.", "+10% crit chance.", "feed", 10, staple=True, add={"crit_chance": 0.10})
# pattern
it("twin_barrel", "Twin Barrel", "Two mouths, one appetite.", "+1 shot per volley. Each shot −20% damage.", "pattern", 8, add={"projectiles": 1}, mul={"dmg": 0.8})
it("fan_choke", "Fan Choke", "Spread the word.", "+2 shots in a wide fan. Each shot −30% damage.", "pattern", 7, add={"projectiles": 2, "spread": 0.12}, mul={"dmg": 0.7})
it("rear_guard", "Rear Guard", "Eyes in the back of your head.", "+1 shot fires behind you.", "pattern", 7, add={"rear_shots": 1})
it("side_cannons", "Side Cannons", "Broadside!", "+1 shot to each side.", "pattern", 6, max=2, add={"side_shots": 1})
it("doubling_gate", "Doubling Gate", "Twice the trouble.", "A ×2 gate floats ahead of you. Shots and regular enemies that pass through it double; copies drop nothing.", "pattern", 4, max=1, set={"doubling_gate": True})
it("shaky_hands", "Shaky Hands", "Spray and pray.", "+3 shots, sprayed wide. Each shot −45% damage.", "pattern", 5, max=1, add={"projectiles": 3, "jitter": 0.22}, mul={"dmg": 0.55})
# feed
it("needle_feed", "Needle Feed", "A thousand little reasons.", "Fire rate ×2.5. Damage ×0.5, small shots.", "feed", 6, max=1, mul={"fire_rate": 2.5, "dmg": 0.5, "bullet_radius": 0.7})
it("cannon_bore", "Cannon Bore", "One shot. Make it count.", "Damage ×2.8, big slow shots. Fire rate ×0.45.", "feed", 6, max=1, mul={"dmg": 2.8, "fire_rate": 0.45, "bullet_radius": 1.6, "bullet_speed": 0.8})
it("heavy_slug", "Heavy Slug", "Lead, and plenty of it.", "+35% damage. Shots fly 15% slower.", "feed", 8, pct={"dmg": 0.35}, mul={"bullet_speed": 0.85})
it("recoil_spring", "Recoil Spring", "Every action has a reaction.", "+40% damage. Lose 1% fire rate per 2% damage above your start, down to −60%.", "feed", 6, max=1, pct={"dmg": 0.40}, set={"recoil": True})
it("hollow_point", "Hollow Point", "Make the good ones count.", "Crits deal +40% more damage.", "feed", 6, add={"crit_mult": 0.4})
it("big_shot", "Big Shot", "Hard to miss.", "Shots are 30% bigger.", "feed", 6, pct={"bullet_radius": 0.3})
it("big_game", "Big Game", "The bigger they are.", "+35% damage to elites and the boss.", "feed", 6, max=2, add={"big_game": 0.35})
it("glass_jaw", "Glass Jaw", "Hit first. Hit hard.", "+80% damage. −45% max HP. (One copy.)", "feed", 5, max=1, mul={"dmg": 1.8, "max_hp": 0.55})
it("loaded_dice", "Loaded Dice", "Roll it again.", "Crit rolls get a second try.", "feed", 5, max=1, set={"crit_reroll": True})
it("hot_barrel", "Hot Barrel", "Keep it coming.", "Firing without a break heats the barrel: up to +30% fire rate after 15 s. With no target in reach it cools.", "feed", 5, max=1, set={"hot_barrel": True})
it("crowd_surfer", "Crowd Surfer", "The more the merrier.", "+3% damage for every enemy on the field, up to +60%.", "feed", 5, max=1, set={"crowd_surfer": True})
it("red_line", "Red Line", "Cutting it close.", "Damage rises as the wave clock drains: up to +60% in its last fifth, and in a frenzy. Nothing at the boss.", "feed", 5, max=1, set={"red_line": True})
it("ball_feed", "Ball Feed", "It eats what you earn.", "While firing, spend 2 balls a second from your next Sieve throw: +50% damage. With none left, no bonus.", "feed", 4, max=1, set={"ball_feed": True})
# flight
it("lob_shell", "Lob Shell", "What goes up…", "Shots arc over walls and burst where they land. Fire rate −30%. Your blasts hurt you too.", "flight", 6, max=1, set={"lob": True}, mul={"fire_rate": 0.7})
it("orbit_ring", "Orbit Ring", "Keep your friends close.", "Shots circle you for 2.5 s instead of flying out.", "flight", 6, max=1, add={"orbit": 1})
it("boomerang", "Boomerang Fins", "It always comes back.", "Shots fly out and come back through you, hitting both ways. Range −25%.", "flight", 6, max=1, set={"boomerang": True}, mul={"shot_range": 0.75})
it("seeker_eye", "Seeker Eye", "It knows where they are.", "Shots curve toward enemies.", "flight", 7, max=1, add={"homing": 1})
it("phase_rounds", "Phase Rounds", "Walls are a suggestion.", "Shots pass through walls.", "flight", 6, max=1, set={"phasing": True})
it("long_barrel", "Long Barrel", "Reach out.", "Range +40%, shots 25% faster.", "flight", 7, max=1, mul={"shot_range": 1.4, "bullet_speed": 1.25})
it("short_fuse", "Short Fuse", "Up close and personal.", "+40% damage. Range −45%.", "flight", 7, max=1, pct={"dmg": 0.40}, mul={"shot_range": 0.55})
it("wild_eye", "Wild Eye", "Eeny, meeny, miny…", "+40% damage. Auto-aim picks a random enemy in reach instead of the nearest.", "flight", 6, max=1, pct={"dmg": 0.40}, set={"wild_eye": True})
it("tunnel_vision", "Tunnel Vision", "Only what's in front of you.", "+40% damage. Auto-aim only reaches 260 px (normally 440).", "flight", 5, max=1, pct={"dmg": 0.4}, set={"aim_reach": 260.0})
# on hit
it("blast_caps", "Blast Caps", "Handle with care.", "Shots explode on hit for half their damage. Bigger hits, bigger blasts. Your blasts hurt you too.", "hit", 7, add={"blast": 1})
it("ember_rounds", "Ember Rounds", "Let it burn.", "Hits set enemies burning; burns stack up to 10.", "hit", 7, add={"burn": 1})
it("frost_rounds", "Frost Rounds", "Chill out.", "Hits chill and slow enemies; four chills freeze them.", "hit", 7, add={"chill": 1})
it("chain_coil", "Chain Coil", "Share the love.", "Hits arc to a nearby enemy for half damage.", "hit", 7, add={"chain": 1})
it("splinter", "Splinter", "It breaks on impact. On purpose.", "Hits burst into 2 shards (40% damage each).", "hit", 7, add={"split": 1})
it("drill_tip", "Drill Tip", "Through and through.", "Shots pierce 2 more enemies.", "hit", 7, add={"pierce": 2})
it("ricochet", "Ricochet Lining", "Bank shot.", "Shots bounce off walls twice. Shots fly 10% slower.", "hit", 7, add={"bounces": 2}, mul={"bullet_speed": 0.9})
it("knockback_slug", "Knockback Slug", "Back off.", "Hits shove enemies back a little (not elites or the boss).", "hit", 6, max=2, add={"knockback": 1})
it("marked_rounds", "Marked Rounds", "You're it.", "Enemies you hit take +30% from blasts, burns, arcs and thorns for 3 s.", "hit", 6, max=1, add={"mark": 1})
it("copper_wire", "Copper Wire", "Better conductor.", "Arcs reach 60% farther and jump to one more enemy.", "hit", 5, max=1, mul={"chain_reach": 1.6}, add={"chain_extra": 1}, needs="chain")
it("deep_freeze", "Deep Freeze", "Stay a while.", "Freezes last twice as long.", "hit", 5, max=1, mul={"freeze_mult": 2.0}, needs="chill")
# body
it("iron_plating", "Iron Plating", "Heavy is the head.", "−25% damage taken. −12% speed.", "body", 7, mul={"dmg_taken_mult": 0.75}, pct={"move_speed": -0.12})
it("blast_plate", "Blast Plate", "Not this time.", "Half damage from exploders; none from your own blasts. −10% max HP.", "body", 6, max=1, set={"blast_proof": True, "exploder_guard": True}, pct={"max_hp": -0.10})
it("thornhide", "Thornhide", "Touch me and see.", "Enemies that touch you take twice your shot damage. −8% speed.", "body", 7, add={"thorn_shot": 2.0}, pct={"move_speed": -0.08})
it("kinetic_ward", "Kinetic Ward", "Once is a mistake.", "Blocks one hit every 5 s. Your own blasts count as hits.", "body", 6, max=1, set={"kinetic_shield": True, "shield_recharge": 5.0})
it("second_wind", "Second Wind", "Not yet.", "Once a run, get back up at 40% HP. −15% max HP.", "body", 5, max=1, pct={"max_hp": -0.15}, take={"second_wind": 0.4})
it("coal_heart", "Coal Heart", "Warm inside.", "+25 max HP. 15% of hits set a burn. Heal near burning enemies.", "body", 6, add={"max_hp": 25.0, "coal_heal": 1.5, "coal_ignite": 0.15}, take={"heal": 25.0})
it("static_field", "Static Field", "The air crackles.", "Enemies near you move 30% slower.", "body", 6, add={"static_k": 1})
it("dig_in", "Dig In", "Not one step back.", "−30% damage taken while standing still.", "body", 5, max=1, mul={"still_taken_mult": 0.7})
it("padded_coat", "Padded Coat", "Stuffed with something.", "−40% damage from enemy shots.", "body", 5, max=1, mul={"shot_taken_mult": 0.6})
it("thick_skin", "Thick Skin", "Takes a lot to leave a mark.", "After a hit, you stay safe 0.5 s longer.", "body", 5, max=2, add={"iframe_bonus": 0.5})
it("close_shave", "Close Shave", "Missed me.", "10% of hits miss you.", "body", 5, max=2, add={"dodge": 0.1})
it("poultice", "Poultice", "Smells awful. Works.", "+30% healing from everything.", "body", 5, pct={"heal_mult": 0.3})
it("sprint_boots", "Sprint Boots", "Gone in a blink.", "+25% speed. −10% max HP.", "body", 7, pct={"move_speed": 0.25, "max_hp": -0.10})
it("momentum_coil", "Momentum Coil", "Keep moving.", "+25% damage while moving. −25% while standing still.", "body", 6, add={"momentum_k": 1})
it("anchor", "Anchor", "Plant your feet.", "+30% damage while standing still. −30% speed while firing.", "body", 6, add={"anchor_k": 1})
it("colossal", "Colossal", "Big. Slow. Fine with both.", "+60% max HP and heal it. −25% speed.", "body", 6, max=2, pct={"max_hp": 0.6, "move_speed": -0.25}, take={"heal_gain": True})
it("fast_wind", "Fast as the Wind", "Catch me if you can.", "+12% speed. Deal more damage the faster you are than the enemy you hit, up to +60%.", "body", 6, pct={"move_speed": 0.12}, add={"fast_wind": 1})
# balls and the Sieve
it("hoarder", "Hoarder", "Mine, all mine.", "Elites drop 30% more balls.", "balls", 6, add={"elite_ball_mult": 0.3})
it("lucky", "Lucky Gates", "Feeling lucky?", "Higher multipliers on the Sieve, and bigger subtracts too.", "balls", 5, add={"lucky_gates": 1})
it("hacker", "Soft Gates", "Every fall is softer.", "Subtract gates on the Sieve take half as much.", "balls", 5, max=1, set={"gate_hacker": True})
it("mystery_plus", "Mystery Plus", "What's in the box?", "A ? gate on every Sieve board.", "balls", 5, max=1, set={"mystery_guaranteed": True})
it("golden", "Golden Touch", "Everything shines.", "+15% gold from the run's balls.", "balls", 5, add={"golden_touch": 0.15})
it("heavy_balls", "Heavy Balls", "Gravity wins.", "Sieve balls fall faster and bounce less.", "balls", 4, max=1, mul={"ball_gravity_mult": 1.25, "ball_restitution_mult": 0.7})
it("rubber_balls", "Rubber Balls", "Boing.", "Sieve balls bounce wildly off everything.", "balls", 4, max=1, mul={"ball_restitution_mult": 1.35})
it("magnet_gates", "Magnet Gates", "Opposites attract.", "Sieve gates pull nearby balls toward them.", "balls", 4, add={"magnet_strength": 140.0})
it("scoop", "Scoop", "Long arms.", "Pick up balls from 50% farther away.", "balls", 5, max=2, pct={"pickup_reach": 0.5})
it("deep_pockets", "Deep Pockets", "Room for a few more.", "+10% balls from everything you pick up.", "balls", 5, add={"pickup_bonus": 0.1})
it("feather_balls", "Feather Balls", "Light as anything.", "Sieve balls fall slower.", "balls", 4, max=1, mul={"ball_gravity_mult": 0.75})
it("ball_bank", "Ball Bank", "Slow and steady.", "Balls you kept from the last Sieve earn 10% at the next one.", "balls", 5, max=2, add={"bank_rate": 0.1})
# the shop
it("haggler", "Haggler", "That's my final offer.", "Shop prices −15%.", "shop", 5, pct={"price_mult": -0.15})
it("extra_shelf", "Extra Shelf", "Something out back.", "+1 card in the shop.", "shop", 4, max=1, add={"shop_extra": 1})
it("second_look", "Second Look", "Let me see that again.", "Your first reroll in each shop is free.", "shop", 4, max=1, add={"free_rerolls": 1})
# the clock
it("borrowed_time", "Borrowed Time", "Pay it back later.", "Kills add 0.3 s to the wave clock. An overrun brings one more elite.", "clock", 5, max=1, set={"borrowed_time": True})
it("gatekeepers_oath", "Gatekeeper's Oath", "A promise is a promise.", "Wave cleared in time: next Sieve gets a ×2 gate (one at most). Out of time: lose it, or get a −30 gate.", "clock", 4, max=1, set={"oath_keeper": True})
# companions (revision 6; docs/ITEM_WEB.md rule 8): a body companion adds one
# more per copy (up to 3), the Medic and the Courier get stronger instead.
it("gun_drone", "Gun Drone", "A second opinion, with a barrel.", "A drone circles you and fires at the nearest enemy you can see, once a second, for 35% of your damage.", "companion", 5, add={"gun_drones": 1, "companions": 1})
it("ghost", "Ghost", "It goes where you won't.", "A ghost drifts through walls to the enemy farthest from you. Its shots go through cover: 35% of your damage.", "companion", 5, add={"ghosts": 1, "companions": 1})
it("fetch_drone", "Fetch Drone", "Good drone. Fetch.", "A drone flies out to balls and parcels on the ground and brings them in, one pile at a time.", "companion", 5, add={"fetch_drones": 1, "companions": 1})
it("medic", "Medic", "Hold still. This won't hurt.", "Heals 3% of max HP every 8 s (+1.5% per extra copy). Stops when the wave clock runs out.", "companion", 5, add={"medic": 1, "companions": 1})
it("courier_drone", "Courier Drone", "Your package has arrived. Probably.", "Once a wave, maybe: drops a parcel nearby. Walk over it for +2.5% to one stat for the run. Gone at wave end.", "companion", 5, add={"courier": 1, "companions": 1})
it("guard_pup", "Guard Pup", "Who's a good shield?", "A pup circles close and blocks enemy shots: one a second for the pack, a third faster per extra pup.", "companion", 5, add={"guard_pups": 1, "companions": 1})
it("plinko_pal", "Plinko Pal", "It got out of the Sieve.", "A Sieve ball bounces around near you, hitting enemies for 45% of your damage.", "companion", 5, add={"plinko_pals": 1, "companions": 1})
it("overclock", "Overclock", "Faster, little friends.", "Your companions act 40% faster.", "companion", 4, max=1, set={"overclock": True}, needs="companions")
# batch 2, D4a-i: the shot items (docs/ITEM_WEB.md section 5, agreed in the
# D4 review). Numbers are in src/item_tuning.gd.
it("echo_step", "Echo Step", "Did you hear that?", "Every volley fires again 0.3 s later from where you stood, at half damage.", "pattern", 5, max=1, set={"echo_step": True})
it("spiral_barrel", "Spiral Barrel", "Round and round it goes.", "+2 shots at 60% damage that sweep round you in a spiral, a little further each volley.", "pattern", 5, max=2, add={"spiral_shots": 2})
it("burst_trigger", "Burst Trigger", "Brrt. Pause. Brrt.", "Fire in bursts of three quick volleys, then a pause. +15% damage.", "pattern", 5, max=1, set={"burst_fire": True}, pct={"dmg": 0.15})
it("clean_barrel", "Clean Barrel", "Fresh out of the box.", "The first 5 volleys of each wave deal +200% damage.", "feed", 5, max=1, set={"clean_barrel": True})
it("gold_round", "Gold Round", "Worth its weight.", "Each shot has a 5% chance to be a gold ball: ×4 damage, and a kill with it drops 3 balls.", "feed", 5, max=1, set={"gold_round": True})
it("opening_shot", "Opening Shot", "First impressions matter.", "Your first hit on each enemy deals +60%.", "feed", 5, max=1, set={"opening_shot": True})
it("stare_down", "Stare Down", "Don't blink.", "Each hit in a row on the same enemy: +5% damage, up to +40%. A new target starts it over.", "feed", 5, max=1, set={"stare_down": True})
it("straggler", "Straggler", "Pick off the slow one.", "+40% damage to an enemy with no other enemy close by.", "feed", 5, max=1, set={"straggler": True})
it("spotless", "Spotless", "Not a scratch.", "+5% damage for every 3 s without taking damage, up to +40%. Any damage starts it over, your own blasts too.", "feed", 5, max=1, set={"spotless": True})
it("hang_fire", "Hang Fire", "Wait for it.", "Shots stop after 240 px and hang in the air for 1.5 s, hitting everything that walks into them.", "flight", 5, max=1, set={"hang_fire": True})
it("slipstream", "Slipstream", "Put your back into it.", "Running while you fire throws your shots faster and farther.", "flight", 5, max=1, set={"slipstream": True})
it("long_shot", "Long Shot", "From way back.", "Hits deal +1% damage for every 10 px the shot flew, up to +50%.", "flight", 5, max=1, set={"long_shot": True})
it("swell_shot", "Swell Shot", "It keeps growing.", "Shots grow as they fly, up to twice their size. Shots fly 20% slower.", "flight", 5, max=1, set={"swell": True}, mul={"bullet_speed": 0.8})
it("eggshell", "Eggshell", "Handle with care. Or don't.", "+40% damage. Shots shatter on anything: no pierce, no bounce.", "hit", 5, max=1, set={"eggshell": True}, pct={"dmg": 0.4})
it("near_miss", "Near Miss", "Close enough.", "A shot that passes close to an enemy bursts once, for half damage. Your blasts hurt you too.", "hit", 5, max=1, set={"near_miss": True})
it("undertow", "Undertow", "Come here, you.", "Hits pull nearby enemies toward the one you hit (not elites or the boss).", "hit", 5, max=2, add={"undertow": 1})
it("wildfire", "Wildfire", "It spreads.", "An enemy that dies burning passes its burns to the nearest enemy.", "hit", 5, max=1, set={"wildfire": True}, needs="burn")
it("cork", "Cork", "Hush.", "Hits stop an enemy from shooting for 1.5 s, then it can't be corked for 3 s (not the boss).", "hit", 5, max=1, set={"cork": True})
it("grab_bag", "Grab Bag", "Something for everyone.", "Each volley carries one of burn, chill, arc or blast, at random. Your blasts hurt you too.", "hit", 5, max=1, set={"grab_bag": True})
# batch 2, D4a-ii: the body items (docs/ITEM_WEB.md section 5). Kinetic Ward,
# Pocket Shield and Brimful share one block counter, a charge per item.
it("pocket_shield", "Pocket Shield", "Just in case.", "Block the first hit of every wave.", "body", 5, max=1, set={"pocket_shield": True})
it("small_frame", "Small Frame", "Hard to hit what you can't see.", "You are 30% smaller. −15% max HP.", "body", 5, max=1, mul={"hero_scale": 0.7}, pct={"max_hp": -0.15})
it("last_gasp", "Last Gasp", "Not like this.", "Under 30% HP: +40% fire rate and +20% speed.", "body", 5, max=1, set={"last_gasp": True})
it("long_stride", "Long Stride", "Find the rhythm.", "After 2 s on the move, +20% speed until you stop.", "body", 5, max=1, set={"long_stride": True})
it("skittish", "Skittish", "Ow! Run!", "Take a hit: +40% speed for 2 s.", "body", 5, max=1, set={"skittish": True})
it("headlong", "Headlong", "Straight in.", "+20% speed while moving toward the nearest enemy.", "body", 5, max=1, set={"headlong": True})
it("back_wall", "Back to the Wall", "Nowhere left to go.", "−25% damage taken while you're next to cover.", "body", 5, max=1, set={"back_wall": True})
it("brimful", "Brimful", "Full to the brim.", "Healing past full HP charges a block: every 15% of max HP of it blocks one hit. Holds one.", "body", 5, max=1, set={"brimful": True})
it("startle", "Startle", "Boo!", "Take a hit: enemies within 250 px slow 40% for 1.5 s (not the boss).", "body", 5, max=1, set={"startle": True})
it("return_sender", "Return to Sender", "I think you dropped this.", "Enemy shots that hit you fly back at the shooter for your shot damage.", "body", 5, max=1, set={"return_sender": True})
it("stomp_boots", "Stomp Boots", "Stomp. Stomp.", "Every 150 px you walk sets off a blast at your feet for half your damage. It doesn't hurt you.", "body", 5, max=1, set={"stomp_boots": True})
# batch 2, D4b-i: the new combat systems (docs/ITEM_WEB.md section 5).
it("blight", "Blight", "It spreads from the inside.", "Hits stack blight; at 3 an enemy loses 3% of its max HP a second (not the boss).", "hit", 5, max=1, set={"blight": True})
it("static_charge", "Static Charge", "Building up to something.", "Hits charge an enemy; the 5th discharges into 3 enemies nearby for half that hit's damage.", "hit", 5, max=1, set={"static_charge": True})
it("cinder_trail", "Cinder Trail", "Mind your step.", "You leave embers as you walk; enemies standing in them catch fire.", "body", 5, max=1, set={"cinder_trail": True})
it("scorched_earth", "Scorched Earth", "Nothing grows back.", "Your blasts leave burning ground for 2 s.", "body", 5, max=1, set={"scorched": True}, needs="blast")
it("afterimage", "Afterimage", "Over here. No, here.", "Every 4 s you leave an afterimage; regular enemies near it chase it for 1 s.", "body", 5, max=1, set={"afterimage": True})
it("masons_trowel", "Mason's Trowel", "Built on the fallen.", "Every 8th kill leaves a low wall where the enemy fell for 8 s. It stops enemy shots, not bodies.", "body", 5, max=1, set={"trowel": True})
it("second_hand", "Second Hand", "Time stands still. Nearly.", "The wave clock runs 25% slower while you stand still.", "clock", 5, max=1, set={"second_hand": True})
it("snooze", "Snooze", "Five more minutes.", "Once a block, the first overrun waits 10 s before the next wave joins. You're still out of time.", "clock", 4, max=1, set={"snooze": True})
it("split_peg", "Split Peg", "Two for one.", "The Sieve gets green pegs that split a ball in two the first time it touches one, up to +20% a pour.", "balls", 5, max=1, set={"split_peg": True})
it("tight_gate", "Tight Gate", "Thread the needle.", "The Sieve's best × gate is half as wide and worth 50% more (rounded up).", "balls", 5, max=1, set={"tight_gate": True})
it("ball_armour", "Ball Armour", "Wear your savings.", "Balls you keep unspent from the shop: −1% damage taken for every 10, up to −25%.", "balls", 5, max=1, set={"ball_armour": True})
it("ball_rush", "Ball Rush", "Sugar rush.", "Each ball pile you pick up: +5% fire rate for 12 s, up to +40%.", "balls", 5, max=1, set={"ball_rush": True})
it("ripe_balls", "Ripe Balls", "Worth the wait.", "Ball piles grow 10% every 2 s on the ground, up to +30%. The wave-end sweep pays them plain.", "balls", 5, max=1, set={"ripe_balls": True})
it("ball_mines", "Ball Mines", "Watch your step. And theirs.", "Enemies set off ball piles they step on: a blast for 2× your damage. The balls are lost; it hurts you too.", "balls", 4, max=1, set={"ball_mines": True})
it("pick_me_up", "Pick-Me-Up", "Just what I needed.", "Every 4 balls you pick up heals 1 HP.", "balls", 5, max=1, set={"pick_me_up": True})
it("fools_gold", "Fool's Gold", "It glitters.", "Elites and clean clears give 50% more balls. Enemies move 15% faster.", "balls", 4, max=1, add={"elite_ball_mult": 0.5}, set={"fools_gold": True})
it("sieve_echo", "Sieve Echo", "Still ringing.", "+1% damage for every 10% your last Sieve grew your balls, up to +30%.", "balls", 5, max=1, set={"sieve_echo": True})
it("bruise_jar", "Bruise Jar", "Every bruise counts.", "Each hit you take jars balls equal to the wave number (10 hits a block); they join your next Sieve.", "balls", 5, max=1, set={"bruise_jar": True})
# pacts (D4b-iii): free, curse first, reward at the next Sieve; one a shop, never in the last
it("ember_pact", "Ember Pact", "Burn now. Blaze later.", "Elites get +50% HP, +20% speed and +30% damage until the next Sieve. After it: +1 shot per volley for good.", "pact", 5, max=1, take={"pact": True})
it("blood_oath", "Blood Oath", "Bleed first. Stand taller.", "−50% max HP until the next Sieve. After it: +50% max HP for good, and heal the gain.", "pact", 5, max=1, take={"pact": True})
it("debt_pact", "Debt Pact", "Borrowed against the board.", "Get 300 balls now. The next Sieve's gain is halved.", "pact", 5, max=1, take={"pact": True})

def gd(v):
    if isinstance(v, bool): return "true" if v else "false"
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        return repr(v)
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, dict): return "{" + ", ".join(f"{gd(k)}: {gd(x)}" for k, x in v.items()) + "}"
    raise TypeError(v)

out = ['# gdlint: disable=max-file-lines,max-line-length',
       'extends RefCounted',
       '## The in-run item catalog: batch 1, 1b, the companions and batch 2 (docs/ITEM_WEB.md).',
       '## Generated by tools/make_item_data.py; edit that, not this.',
       '##',
       '## Each item: id, name, quote, text (its card: what it does alone, costs',
       '## included), stage, weight (how often it is offered), max (copies),',
       '## staple (one shop card is always a staple), and its effect on the',
       '## run, rebuilt from the copies owned (src/upgrades.gd, recompute):',
       '##  - add: flat, per copy (Heart Jar\'s +20 HP, +1 shot);',
       '##  - pct: "+X%" of the stat, summed over all items, applied once;',
       '##  - mul: "×N", per copy;',
       '##  - set: a flag or value the item turns on;',
       '##  - take: what happens once, when a copy is taken (a heal);',
       '##  - needs: a field that must be above zero for the item to do',
       '##    anything (the average bot skips it until then).',
       '',
       'const ITEMS := [']
for d in I:
    out.append("\t" + gd(d) + ",")
out.append("]")
open("src/item_data.gd", "w").write("\n".join(out) + "\n")
print(len(I), "items")
