#!/usr/bin/env python3
"""The fast career model (docs/PHASE_F_PLAN.md, F2b and "F3: the agreed method").

    # the economy from the game, then the model on a win curve
    godot --headless --path . --script res://tools/dump_economy.gd -- econ.json
    tools/career_model.py --econ econ.json --rows B1 [--curve target|FILE]
                          [--knob loss_gold=1.5 --knob lantern=1.2 ...]
    # win rates the real careers saw, by ring and f (to fit a curve)
    tools/career_model.py --econ econ.json --rows B1 --fit

f is the share of a ring's gold sink a career owns: from the previous
ring's caps with no hero levels (f = 0) to this ring's caps with hero level
15 (f = 1). The sink is the Lantern steps, the building levels and the hero
levels. Statues, Glow and merges are bought too, as the bot buys them,
but add no f (the curve's own careers owned a usual amount of them). f is a
measure of power, so it is always counted at version 0.5.0's prices, which
the measured curves were fitted on (REFERENCE), whatever --econ costs.

Each modelled run:
  - picks the run like tools/career_bot.gd (eager or patient; a normal run
    while the next Lantern step lacks Shards);
  - wins with the curve's chance at (ring, run type, f);
  - takes its gold and play time from a real career row of the same ring,
    run type and result, moved to --econ's ring multiplier and scaled by the
    gold knobs; a normal win also pays 3 Shards (4 when flawless) and a
    Warden win;
  - finds what --econ's threats hide (its "found", 0.6.0 on): treasure
    balls, whose gold is added to rows from before them, their Shards, and
    ring 6's Night Caches and richer wins;
  - then spends like the guided bot: the Lantern, the levels it needs (or
    saves for them, spending at most a third of the last run's gold
    meanwhile, plus what earlier saving runs left of theirs), combat
    buildings, run-ball buildings, hero levels, statues (opened by the
    Lantern and by deeds), Glow ornaments and gear merges (from drops).
An Eclipse win wipes gold, Shards and hero levels and opens the next ring.
A career ends at its first ring 6 Warden win.

Knobs, over --econ's prices (TODAY): win_gold, loss_gold (run gold by
result), ring_gold (every ring's gold; ring_gold.N for ring N), lantern
(Lantern step gold; lantern.N for the step to level N), building (building
level gold), growth (added to every building's cost growth, e.g. 0.05), hero
(hero level gold; hero.N for ring N), night (levels past 15), shards (Lantern step Shards; shards.N).
A curve file is JSON: {"normal": {"2": [[f, p], ...]}, "mega": {...}}; rings
it leaves out are filled from their neighbours.
"""

import argparse
import glob
import json
import math
import os
import random
import statistics

CURVES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "curves")
REFERENCE = os.path.join(CURVES, "economy_0.5.0.json")  # f's prices
COMBAT = ["power", "vital", "rapid", "swift"]
RUN_BALLS = ["headstart", "bounty"]
SAVE_RUNS = 2.0
SAVE_SHARE = 1 / 3  # of the last run's gold, free to spend while saving
PATIENT_QUIET = 3
FLAWLESS = 0.25
START_BALLS = 50  # Head Start and hero levels, for rows from before 0.6.0
# Measured (average bot): what the gates make of a treasure ball's gold, eaten
# ones included; the Ball Thieves caught (each owes the next Sieve a treasure
# ball); and the middle of the plan's range for corrupted waves won in time.
TREASURE_GATES = 3.3
THIEF_CAUGHT = 0.55
CACHE_IN_TIME = 0.5
UNLOCKS = [5, 3]  # Wider Choice, Mystery Magnet: rebought each ring
# Statue deeds per wave cleared, from the fixed-state cells (average bot);
# waves and Wardens are counted from the run itself, as the game does.
CRITS_PER_WAVE = 55
CRITS_PER_RUN_MAX = 800
ELITES_PER_WAVE = 2.7
# Gear drops (src/gear.gd): 4 sets of 4 pieces a hero, half the drops from
# the set being built (here set 0, the signature set the hero starts with).
SETS, PIECES = 4, 4
DROP_SET_BIAS = 0.5
DROP_MIN_WAVE = 10

# GPT's win-rate targets (docs/PHASE_F_PLAN.md) as curves in f. Ring 1
# starts from a brand-new character; rings 2-5 from a first attempt; ring 6
# from its first attempt to the fully upgraded endgame. Below f = 0 (behind
# the last ring's caps) the chance keeps falling, so a lucky skip is paid
# back. The Eclipse is convex with a small floor: 42.5% at the caps (35-50%,
# agreed), rare but possible far below them (an exceptional build).
_ECLIPSE = [[-1, 0.0], [0, 0.015], [0.5, 0.10], [0.75, 0.22], [1, 0.425]]
TARGET = {
    "normal": {"1": [[-1, 0.02], [0, 0.055], [1, 0.475]],
               "2": [[-1, 0.04], [0, 0.15], [1, 0.55]],
               "3": [[-1, 0.04], [0, 0.15], [1, 0.55]],
               "4": [[-1, 0.04], [0, 0.15], [1, 0.55]],
               "5": [[-1, 0.04], [0, 0.15], [1, 0.55]],
               "6": [[-1, 0.01], [0, 0.035], [1, 0.725]]},
    "mega": {str(r): _ECLIPSE for r in range(1, 6)},
}
AT_CAPS = 0.9


TODAY = {"win_gold": 1.0, "loss_gold": 1.0, "ring_gold": 1.0, "lantern": 1.0, "building": 1.0,
         "growth": 0.0, "hero": 1.0, "night": 1.0, "shards": 1.0,
         # Dawnlight (src/dawnlight.gd): logit an Eclipse gains per light. Only
         # for a curve measured without lights; careers since 0.7.1 have them in.
         "dawn": 0.0}
DAWN_FROM_WAVE, DAWN_MOST = 10, 8


class Economy:
    def __init__(self, econ, knobs):
        self.e = econ
        self.k = knobs
        self.ups = {u["id"]: u for u in econ["upgrades"]}
        self.unlock_at = {b["id"]: int(b["lantern"]) for b in econ["buildings"]}
        self.caps = econ["lantern_caps"]
        self.steps = econ["lantern_steps"]
        self.catch_up = econ.get("catch_up_rings", [])
        self.hero_costs = [round(c * knobs["hero"]) for c in econ["hero_level_costs"]]
        # The Long Night's levels past 15 (none before 0.7.0).
        self.night_costs = [round(c * knobs["night"]) for c in econ.get("hero_night_costs", [])]
        self.night_ring = econ.get("hero_night_ring", 99)
        self.night_power = econ.get("hero_night_power", 1.0)
        self._caps_value = {}
        self._bcost = {}

    def hero_cost(self, ring, lvl):
        """Hero level lvl -> lvl + 1 in a ring (hero.N scales ring N), or
        None at the ring's top level."""
        costs = self.hero_costs + (self.night_costs if ring >= self.night_ring else [])
        return round(costs[lvl] * self.k.get("hero.%d" % ring, 1.0)) if lvl < len(costs) else None

    def hero_steps(self, lvl):
        first = len(self.hero_costs)
        return min(lvl, first) + self.night_power * max(0, lvl - first)

    def cap(self, ring):
        return min(self.caps[ring - 1], self.e["lantern_max"])

    def step(self, lantern, ring=1):
        """The step past this Lantern level in a ring (TownS.next_step)."""
        if lantern >= self.e["lantern_max"] or lantern - 1 >= len(self.steps):
            return None
        s = self.steps[lantern - 1]
        mult = self.k["lantern"] * self.k.get("lantern.%d" % (lantern + 1), 1.0)
        sh = self.k["shards"] * self.k.get("shards.%d" % (lantern + 1), 1.0)
        # Halves round up, as GDScript's roundi does (Python's round() goes to even).
        step = {"gold": round(s["gold"] * mult), "shards": int(s["shards"] * sh + 0.5),
                "needs": s["needs"]}
        if self.catch_up and self.catch_up[ring - 1]:
            step["shards"] = 0
            step["needs"] = [n for n in s["needs"] if n[0] != "wins"]
        return step

    def glow_price(self, kind, bought):
        return round(kind["gold"] * self.e["ornament_growth"] ** bought)

    def star_cap(self, forge):
        return max(1, min(self.e["star_max"], 1 + forge // self.e["forge_per_star"]))

    def bcost(self, bid, lvl):
        if (bid, lvl) not in self._bcost:
            u = self.ups[bid]
            self._bcost[(bid, lvl)] = round(
                u["base_cost"] * self.k["building"] * (u["growth"] + self.k["growth"]) ** lvl)
        return self._bcost[(bid, lvl)]

    def bcap(self, bid, lantern):
        if lantern < self.unlock_at[bid]:
            return 0
        return min(lantern, self.ups[bid]["max"])

    def town_value(self, lantern, levels):
        v = sum(self.step(lv)["gold"] for lv in range(1, lantern))
        for bid, lvl in levels.items():
            v += sum(self.bcost(bid, i) for i in range(lvl))
        return v

    def caps_value(self, ring):
        """Town value with the Lantern and every building at a ring's caps."""
        if ring <= 0:
            return 0
        if ring not in self._caps_value:
            lan = self.cap(ring)
            self._caps_value[ring] = self.town_value(lan, {b: self.bcap(b, lan) for b in self.ups})
        return self._caps_value[ring]

    def f(self, ring, lantern, levels, hero):
        """0 at the last ring's caps with no hero levels, 1 at this ring's
        caps with hero level 15. Below 0 the shortfall is the last ring's
        unbought sink, so it is measured against that ring's sink (ring 6
        adds no Town, and its own sink is hero levels alone: with the night
        levels, f is their power's share of level 30's)."""
        base = self.caps_value(ring - 1)
        own = self.town_value(lantern, levels) + sum(self.hero_costs[:hero])
        if own < base:
            return (own - base) / max(1, base - self.caps_value(ring - 2) + sum(self.hero_costs))
        if ring >= self.night_ring and self.night_costs:
            top = len(self.hero_costs) + len(self.night_costs)
            return self.hero_steps(hero) / self.hero_steps(top)
        top = self.caps_value(ring) + sum(self.hero_costs)
        return (own - base) / max(1, top - base)


def reference(eco):
    """The prices f is measured at, with the hero levels eco has."""
    ref = Economy(json.load(open(REFERENCE)), TODAY)
    ref.night_costs, ref.night_ring = eco.night_costs, eco.night_ring
    ref.night_power = eco.night_power
    return ref


class Curve:
    def __init__(self, spec):
        self.pts = {}
        for kind in ("normal", "mega"):
            have = {int(r): sorted(p) for r, p in spec.get(kind, {}).items()}
            for ring in range(1, 7):
                if ring in have:
                    self.pts[(kind, ring)] = have[ring]
                    continue
                lo = max([r for r in have if r < ring], default=None)
                hi = min([r for r in have if r > ring], default=None)
                near = have.get(lo if lo is not None else hi) or have.get(hi) or [[0, 0.5]]
                self.pts[(kind, ring)] = near

    def p(self, kind, ring, f):
        pts = self.pts[(kind, ring)]
        f = max(pts[0][0], min(pts[-1][0], f))
        for (f0, p0), (f1, p1) in zip(pts, pts[1:]):
            if f <= f1:
                return p0 + (p1 - p0) * (f - f0) / max(1e-9, f1 - f0)
        return pts[-1][1]


def shifted(p, logit):
    """The chance p with its odds times e^logit."""
    if logit == 0 or not 0 < p < 1:
        return p
    odds = p / (1 - p) * math.exp(logit)
    return odds / (1 + odds)


def load_rows(dirs):
    careers = {}
    for d in dirs:
        for path in sorted(glob.glob(os.path.join(d, "*.jsonl"))):
            rows = [json.loads(x) for x in open(path) if x.strip()]
            if rows:
                careers[os.path.basename(path)[:-6]] = rows
    return careers


def replay_f(eco, rows):
    """f for every row of a real career, rebuilt from its purchases."""
    levels = {b: 0 for b in eco.ups}
    out = []
    for r in rows:
        for bid in str(r.get("bought", "")).split(";"):
            for b in eco.ups:
                if bid.startswith(b) and bid[len(b):].isdigit():
                    levels[b] = int(bid[len(b):])
        out.append(eco.f(int(r["ring"]), int(r["lantern"]), levels, int(r.get("hero_lvl", 0))))
    return out


def loss_raw(econ, r):
    """What the lost run r pays by econ's rule, before the multipliers. Until
    0.6.0: 12 a wave and 14 x the root of all its balls (no "loss_pay" in the
    dump). Since then as RunPay.fall_gold in src/run_pay.gd, on the balls won."""
    wave, balls = int(r.get("wave", 0)), float(r.get("balls", 0))
    p = econ.get("loss_pay")
    if not p:
        return 12 * wave + 14 * math.sqrt(balls)
    root = p["root_early"] + (p["root"] - p["root_early"]) * min(
        1.0, max(0, wave - 1) / p["full_waves"])
    left = r.get("boss_left", "")
    hurt = 0.0 if left in ("", None) else 1.0 - min(1.0, max(0.0, float(left)))
    won = max(0.0, balls - float(r.get("start_balls", START_BALLS)))
    return p["per_wave"] * wave + root * math.sqrt(won) + p["boss_hurt"] * hurt


def treasures(econ, ring, mega, cleared):
    """The Sieves a run poured, and the chance that one held a treasure ball."""
    t = econ.get("found")
    if not t:
        return 0, 0.0
    none = 1.0 - t["treasure_chance"]
    if ring >= t["thief_ring"]:
        none *= 1.0 - t["thief_chance"] * THIEF_CAUGHT
    return sum(w <= cleared for w in t["sieves"]["mega" if mega else "normal"]), 1.0 - none


def income_table(careers, knobs, econ):
    """Real rows by (ring, mega, won): gold, play time and wave. A row's gold
    moves from the ring multiplier, the pay for lost runs and the treasure
    balls of the build it was played on (its "v", if tools/curves keeps that
    version's dump) to econ's, then takes the gold knobs."""
    paid = {}
    for path in glob.glob(os.path.join(CURVES, "economy_*.json")):
        paid[os.path.basename(path)[len("economy_"):-len(".json")]] = json.load(open(path))
    table = {}
    for rows in careers.values():
        for r in rows:
            ring = int(r["ring"])
            won = r.get("result") in ("win", "ring clear")
            then = paid.get(r.get("v"), econ)
            g = float(r.get("gold", 0))
            g *= econ["area_gold_mult"][ring - 1] / then["area_gold_mult"][ring - 1]
            if not won and "balls" in r:
                g *= loss_raw(econ, r) / max(1.0, loss_raw(then, r))
            if "found" in econ and "found" not in then:
                wave = int(r.get("wave", 0))
                n, p = treasures(econ, ring, int(r.get("mega", 0)), wave if won else wave - 1)
                each = econ["found"]["treasure_gold"] * TREASURE_GATES
                g += n * p * each * econ["area_gold_mult"][ring - 1]
            g *= knobs["win_gold"] if won else knobs["loss_gold"]
            g *= knobs["ring_gold"] * knobs.get("ring_gold.%d" % ring, 1.0)
            table.setdefault((ring, int(r.get("mega", 0)), won), []).append(
                (g, float(r.get("play_s", 0)), int(r.get("wave", 0))))
    return table


class Career:
    def __init__(self, eco, curve, table, rng, advance, ref, policy="guided"):
        self.eco, self.curve, self.table, self.rng = eco, curve, table, rng
        # f (power) is measured at the reference prices; eco's prices and
        # knobs drive spending only.
        self.ref = ref
        self.advance = advance
        self.policy = policy
        self.ring, self.gold, self.shards, self.wins = 1, 0, 0, 0
        self.lantern, self.hero = 1, 0
        self.levels = {b: 0 for b in eco.ups}
        self.unlocks = 0
        self.log = []  # see play()
        self.lost_last_mega = False
        self.lights = 0  # Dawnlight in this ring
        self.quiet = 0
        self.share = 0  # gold left free this run while saving
        self.carry = 0  # its unspent part, kept while saving goes on
        # What f leaves out. All of it outlives a ring clear.
        self.deeds = {"waves": 0, "crits": 0.0, "elites": 0.0, "wardens": 0}
        self.statues = {}  # id: level
        self.glow = {}  # ornament id: copies
        self.gear = {(0, 0, 1): 1, (0, 1, 1): 1}  # (set, piece, star): copies
        self.extra_gold = 0  # spent on these this run
        self.extra_bought = False
        self.worn = {}  # ring: the worn set's mean star on entry; "win": at the end

    # -- the run
    def next_step(self):
        if self.lantern >= self.eco.cap(self.ring):
            return None
        return self.eco.step(self.lantern, self.ring)

    def short_of_shards(self):
        s = self.next_step()
        return s is not None and self.shards < s["shards"]

    def at_caps(self):
        if self.lantern < self.eco.cap(self.ring):
            return False
        return all(self.levels[b] >= self.eco.bcap(b, self.lantern) for b in self.levels)

    def pick_mega(self):
        if self.ring >= 6 or self.wins < 3 or self.short_of_shards():
            return False
        if self.advance == "eager":
            return True
        return self.at_caps() or self.quiet >= PATIENT_QUIET

    def eclipse_saving(self):
        """Save for the whole next Lantern step (the bot's _eclipse_saving)."""
        return self.wins >= 3 and (self.lost_last_mega or self.short_of_shards())

    def income(self):
        last = [x[3] for x in self.log[-3:]]
        return sum(last) / len(last) if last else 300.0

    # -- spending (the guided bot)
    def need_unmet(self, need):
        kind = need[0]
        if kind == "level":
            return self.levels[need[1]] < need[2]
        if kind == "many":
            return sum(lv >= need[2] for lv in self.levels.values()) < need[1]
        return self.wins < need[1]

    def building_option(self, ids):
        """The cheapest building level of ids it can pay for: (gold, buy)."""
        best = None
        for b in ids:
            lvl = self.levels[b]
            if lvl >= self.eco.bcap(b, self.lantern):
                continue
            c = self.eco.bcost(b, lvl)
            if c <= self.gold and (best is None or c < best[0]):
                best = (c, b)
        if best is None:
            return None

        def buy():
            self.levels[best[1]] += 1
        return best[0], buy

    def buy_building(self, ids):
        return self.take(self.building_option(ids))

    def take(self, option):
        if option is None:
            return False
        self.gold -= option[0]
        option[1]()
        return True

    def raise_lantern(self):
        s = self.next_step()
        if s is None or self.gold < s["gold"] or self.shards < s["shards"] or any(
                self.need_unmet(n) for n in s["needs"]):
            return False
        self.gold -= s["gold"]
        self.shards -= s["shards"]
        self.lantern += 1
        return True

    def needed_ids(self, step):
        ids = []
        for need in step["needs"]:
            if not self.need_unmet(need) or need[0] == "wins":
                continue
            if need[0] == "level":
                ids.append(need[1])
            else:
                ids += [b for b in self.levels if self.levels[b] < need[2]]
        return [b for b in ids if self.levels[b] < self.eco.bcap(b, self.lantern)]

    def buy_one(self, may_save):
        if self.policy == "cheapest":
            return self.buy_cheapest()
        if self.policy == "herolevel" and self.take(self.hero_option()):
            return "hero"
        if self.raise_lantern():
            return "perm"
        s = self.next_step()
        if s is not None:
            blocked = [n for n in s["needs"] if self.need_unmet(n)]
            if blocked:
                ids = self.needed_ids(s)
                if ids and self.buy_building(ids):
                    return "perm"
                costs = [self.eco.bcost(b, self.levels[b]) for b in ids]
                near = costs and min(costs) - self.gold <= SAVE_RUNS * self.income()
                if may_save and costs and (near or self.eclipse_saving()):
                    return self.buy_from_share()
            elif may_save and self.eclipse_saving():
                return self.buy_from_share()
            elif may_save and self.shards >= s["shards"]:
                if s["gold"] - self.gold <= SAVE_RUNS * self.income():
                    return self.buy_from_share()
        return self.buy_list()

    def buy_from_share(self):
        """Saving: buy only with what is left of this run's free share."""
        budget = min(self.share, self.gold)
        if budget <= 0:
            return "save"
        held = self.gold - budget
        self.gold = budget
        got = self.buy_list()
        self.share -= budget - self.gold
        self.gold += held
        return got or "save"

    def buy_list(self):
        for ids in (COMBAT, RUN_BALLS):
            if self.buy_building(ids):
                return "perm"
        if self.take(self.hero_option()):
            return "hero"
        for option in (self.statue_option(), self.glow_option(), self.merge_option()):
            if option is not None:
                return self.take_extra(option)
        return None

    def buy_cheapest(self):
        """The careless spender: the Lantern when it can rise (the menus name
        the next step), else the cheapest thing of any kind. Never saves."""
        if self.raise_lantern():
            return "perm"
        options = [("perm", self.building_option(COMBAT + RUN_BALLS)), ("hero", self.hero_option()),
                   ("extra", self.statue_option()), ("extra", self.glow_option()),
                   ("extra", self.merge_option())]
        options = [(o[0], kind, o) for kind, o in options if o is not None]
        if not options:
            return None
        _, kind, option = min(options, key=lambda x: x[0])
        if kind == "extra":
            return self.take_extra(option)
        self.take(option)
        return kind

    def take_extra(self, option):
        self.extra_gold += option[0]
        self.take(option)
        return "extra"

    def hero_option(self):
        cost = self.eco.hero_cost(self.ring, self.hero)
        if cost is None or self.gold < cost:
            return None

        def buy():
            self.hero += 1
        return cost, buy

    # -- statues, Glow and merges
    def deed_level(self, m):
        return sum(self.deeds[m["deed"]] >= mark for mark in m["marks"])

    def place_statues(self):
        """Every earned statue stands first, free (the bot's _place_statue)."""
        for m in self.eco.e["monuments"]:
            if m["id"] not in self.statues and self.lantern >= m["lantern"] and self.deed_level(m):
                self.statues[m["id"]] = 1
                self.extra_bought = True

    def statue_option(self):
        costs = []
        for m in self.eco.e["monuments"]:
            lvl = self.statues.get(m["id"], 0)
            if 0 < lvl < min(self.eco.e["monument_max"], self.lantern) and self.deed_level(m) > lvl:
                costs.append((self.eco.e["monument_raise"][lvl - 1], m["id"]))
        costs = [c for c in costs if c[0] <= self.gold]
        if not costs:
            return None
        cost, sid = min(costs)

        def buy():
            self.statues[sid] += 1
        return cost, buy

    def glow_option(self):
        e = self.eco.e
        points = sum(o["glow"] * self.glow.get(o["id"], 0) for o in e["ornaments"])
        if points >= e["glow_per_lantern"] * self.lantern:
            return None
        best = None
        for o in e["ornaments"]:
            n = self.glow.get(o["id"], 0)
            price = self.eco.glow_price(o, n)
            if n >= e["glow_copies"] or self.lantern < o["lantern"] or price > self.gold:
                continue
            if best is None or o["glow"] / price > best[0]:
                best = (o["glow"] / price, o["id"], price)
        if best is None:
            return None

        def buy():
            self.glow[best[1]] = self.glow.get(best[1], 0) + 1
        return best[2], buy

    def merge_option(self):
        cap = self.eco.star_cap(self.levels["power"])
        for (sid, piece, star), n in sorted(self.gear.items()):  # the worn set first
            cost = self.eco.e["merge_cost"][star] if star < cap else None
            if cost is None or cost > self.gold:
                continue
            # From ring 6 on Shards stand in for the worn set's second copy.
            shards = 0
            if n == 1 and sid == 0 and self.shards_merge(piece, star):
                shards = 2 ** (star - 1)
            if n >= 2 or shards:
                here, up = (sid, piece, star), (sid, piece, star + 1)

                def buy():
                    self.gear[here] -= 1 if shards else 2
                    self.shards -= shards
                    self.gear[up] = self.gear.get(up, 0) + 1
                return cost, buy
        return None

    def shards_merge(self, piece, star):
        """The game's rule (src/shard_merge.gd): only this piece's best copy,
        and not while its lower copies come to as much."""
        if "found" not in self.eco.e or not self.eco.catch_up[self.ring - 1]:
            return False
        same = {s: n for (sid, p, s), n in self.gear.items() if (sid, p) == (0, piece) and n}
        lower = sum(n * 2 ** (s - 1) for s, n in same.items() if s < star)
        price = 2 ** (star - 1)
        return star == max(same) and lower < price <= self.shards

    def worn_stars(self):
        best = [0] * PIECES
        for (sid, piece, star), n in self.gear.items():
            if sid == 0 and n:
                best[piece] = max(best[piece], star)
        return sum(best) / PIECES

    def drop(self, star):
        owned = {p for (sid, p, _), n in self.gear.items() if sid == 0 and n}
        if self.rng.random() < DROP_SET_BIAS:
            sid, pieces = 0, [p for p in range(PIECES) if p not in owned] or list(range(PIECES))
        else:
            sid, pieces = self.rng.randrange(SETS), list(range(PIECES))
        key = (sid, self.rng.choice(pieces), star)
        self.gear[key] = self.gear.get(key, 0) + 1

    def after_run(self, mega, won, wave):
        """Deeds and gear drops, as main.gd grants them at the end of a run.
        (A ring clear drops no gear; it is called before the ring's wins
        go up, so the first three Warden wins are self.wins 0-2.)"""
        cleared = wave if won else max(0, wave - 1)
        self.deeds["waves"] += max(0, cleared - 3)
        self.deeds["crits"] += min(CRITS_PER_RUN_MAX, CRITS_PER_WAVE * cleared)
        self.deeds["elites"] += ELITES_PER_WAVE * cleared
        self.deeds["wardens"] += won
        if won and mega:
            return
        t = self.eco.e.get("found")
        night = t is not None and self.ring >= t["night_ring"]
        if won or wave >= DROP_MIN_WAVE:
            self.drop(t["win_star"] if won and night else 1)
        if won and self.wins < 3:
            self.drop(min(self.ring + 1, self.eco.e["star_max"]))

    def find(self, ring, mega, won, wave):
        """The Shards and gear found on the way, which a ring clear doesn't
        wipe: treasure balls' Shards and ring 6's Night Caches."""
        t = self.eco.e.get("found")
        if not t:
            return
        cleared = wave if won else max(0, wave - 1)
        n, p = treasures(self.eco.e, ring, mega, cleared)
        self.shards += sum(self.rng.random() < p * t["treasure_shard"] for _ in range(n))
        if ring < t["night_ring"]:
            return
        # Each block from there on may hide one corrupted wave.
        blocks = sum(t["corrupt_from"] <= w <= cleared for w in t["sieves"]["normal"])
        clean = sum(self.rng.random() < t["corrupt_chance"] * CACHE_IN_TIME for _ in range(blocks))
        for _ in range(min(clean, t["caches"])):
            self.shards += t["cache_shards"]
            self.drop(t["cache_star"])
        if won:
            self.shards += t["win_shards"]

    def spend(self, may_save):
        reserve = sum(self.eco.step(lv, self.ring)["shards"]
                      for lv in range(self.lantern, self.eco.cap(self.ring)))
        while self.unlocks < len(UNLOCKS) and self.shards - UNLOCKS[self.unlocks] >= reserve:
            self.shards -= UNLOCKS[self.unlocks]
            self.unlocks += 1
        self.place_statues()
        perm = saved = False
        for _ in range(400):
            got = self.buy_one(may_save)
            if got in (None, "save"):
                saved = got == "save"
                break
            perm = perm or got == "perm"
            self.hero_bought = self.hero_bought or got == "hero"
            self.extra_bought = self.extra_bought or got == "extra"
        return perm, saved

    def play(self, max_runs=400):
        while len(self.log) < max_runs:
            mega = self.pick_mega()
            self.hero_bought = self.extra_bought = False
            self.extra_gold = 0
            self.share = int(SAVE_SHARE * (self.log[-1][3] if self.log else 0)) + self.carry
            perm, saved = self.spend(not mega or self.lost_last_mega)
            if not mega and self.advance == "patient" and self.pick_mega():
                mega = True
                p2, saved = self.spend(self.lost_last_mega)
                perm = perm or p2
            # An unspent share carries over while the saving goes on, so a
            # hero level dearer than one run's share is bought in the end.
            self.carry = self.share if saved else 0
            # Saving on purpose is not a quiet run: the patient bot waits.
            self.quiet = 0 if perm or saved else self.quiet + 1
            f = self.ref.f(self.ring, self.lantern, self.levels, self.hero)
            chance = self.curve.p("mega" if mega else "normal", self.ring, f)
            if mega:
                chance = shifted(chance, self.eco.k["dawn"] * self.lights)
            won = self.rng.random() < chance
            pool = self.table.get((self.ring, int(mega), won)) or self.table.get(
                (min(self.ring, 5), int(mega), won)) or [(0.0, 400.0, 0)]
            gold, play_s, wave = self.rng.choice(pool)
            # 0 ring, 1 mega, 2 won, 3 gold, 4 play_s, 5 f, 6 Town bought
            # before the run, 7 hero level bought before it, 8 Lantern,
            # 9 statue, Glow or merge bought before it, 10 their gold,
            # 11 statue levels owned.
            self.log.append((self.ring, mega, won, gold, play_s, f, perm, self.hero_bought,
                             self.lantern, self.extra_bought, self.extra_gold,
                             sum(self.statues.values())))
            self.after_run(mega, won, wave)
            here = self.ring
            if mega:
                self.lost_last_mega = not won
                if not won and wave >= DAWN_FROM_WAVE:
                    self.lights = min(DAWN_MOST, self.lights + 1)
                if won:
                    self.ring += 1
                    self.gold = self.shards = self.wins = self.hero = self.unlocks = 0
                    self.lights = 0
                    self.lost_last_mega = False
                    self.carry = 0
                    self.find(here, mega, won, wave)
                    self.worn[self.ring] = self.worn_stars()
                    continue
            self.find(here, mega, won, wave)
            self.gold += int(gold)
            if won and not mega:
                self.wins += 1
                self.shards += 4 if self.rng.random() < FLAWLESS else 3
                if self.ring == 6:
                    self.worn["win"] = self.worn_stars()
                    return


def summarize(careers, overhead):
    a, b = overhead
    runs = {r: [] for r in range(1, 7)}
    megas = {r: [] for r in range(1, 6)}
    capped = {r: [] for r in range(1, 6)}
    dry = {k: [] for k in ("all", "all45", "town", "town45")}
    first, town3, early = [], [], []
    total, hours, done = [], [], 0
    # Rings 4-6 by how they were entered: the Lantern at the last ring's cap
    # or below it (cleared early). (runs in the ring, its longest dry streak)
    split = {(r, g): [] for r in (4, 5, 6) for g in ("cap", "below")}
    for c in careers:
        # A dry run neither wins nor pays for anything bought before the
        # next run (as tools/career_report.py counts it). "all": any
        # purchase; "town": Lantern steps and building levels only, a guide
        # to step size.
        best = {k: 0 for k in dry}
        cur = {k: 0 for k in dry}
        for x, nxt in zip(c.log, c.log[1:]):
            for k, bought in (("all", nxt[6] or nxt[7] or nxt[9]), ("town", nxt[6])):
                idle = not (x[2] or bought)
                cur[k] = cur[k] + 1 if idle else 0
                best[k] = max(best[k], cur[k])
                cur[k + "45"] = cur[k + "45"] + 1 if idle and x[0] in (4, 5) else 0
                best[k + "45"] = max(best[k + "45"], cur[k + "45"])
        for k in dry:
            dry[k].append(best[k])
        # Early measures: runs played before the first Town purchase and
        # before Lantern 3; the longest early streak with nothing bought.
        i = next((i for i, x in enumerate(c.log) if x[6]), None)
        first.append(len(c.log) if i is None else i)
        i = next((i for i, x in enumerate(c.log) if x[8] >= 3), None)
        town3.append(len(c.log) if i is None else i)
        run = e = 0
        for x in c.log[1:15]:
            run = run + 1 if not (x[6] or x[7] or x[9]) else 0
            e = max(e, run)
        early.append(e)
        for r in range(1, 7):
            n = sum(1 for x in c.log if x[0] == r)
            if r < 6 and any(x[0] == r + 1 for x in c.log) or r == 6 and c.ring == 6 and n:
                runs[r].append(n)
            if r >= 4 and n and (r < 6 and any(x[0] == r + 1 for x in c.log) or r == 6):
                streak = longest = 0
                for x, nxt in zip(c.log, c.log[1:] + [None]):
                    if x[0] != r:
                        continue
                    idle = nxt is not None and not (x[2] or nxt[6] or nxt[7] or nxt[9])
                    streak = streak + 1 if idle else 0
                    longest = max(longest, streak)
                entry = next(x[8] for x in c.log if x[0] == r)
                group = "cap" if entry >= c.eco.cap(r - 1) else "below"
                split[(r, group)].append((n, longest))
            if r < 6 and any(x[0] == r + 1 for x in c.log):
                megas[r].append(sum(1 for x in c.log if x[0] == r and x[1]))
                at = [x for x in c.log if x[0] == r and x[1] and x[5] >= AT_CAPS]
                if at:
                    capped[r].append((len(at), sum(1 for x in at if x[2])))
        if c.log and c.log[-1][0] == 6 and c.log[-1][2] and not c.log[-1][1]:
            done += 1
            total.append(len(c.log))
            hours.append(sum(a * x[4] + b for x in c.log) / 3600.0)
    return {"runs": runs, "megas": megas, "capped": capped, "dry": dry, "first": first,
            "town3": town3, "early": early, "total": total, "hours": hours, "done": done,
            "split": split}


def pct(xs, q):
    xs = sorted(xs)
    return xs[max(0, min(len(xs) - 1, int(round(q * (len(xs) - 1)))))] if xs else None


def show(label, xs, spec="%.0f"):
    if not xs:
        print("  %-34s -" % label)
        return
    print("  %-34s p10 %s  median %s  p90 %s" % (
        label, spec % pct(xs, 0.1), spec % statistics.median(xs), spec % pct(xs, 0.9)))


def fit(eco, careers, out=None, min_n=20, bins=(0, 0.25, 0.5, 0.75, 1.01)):
    """Real careers' win rate by ring, run type and f band. With out, write
    a curve file: a point (mean f, win rate) for each band with at least
    min_n runs (thinner bands are left for slope cells to fill)."""
    print("Win rate the careers saw, by ring and f (wins/runs):")
    cells = {}
    for rows in careers.values():
        for r, f in zip(rows, replay_f(eco, rows)):
            kind = "mega" if int(r.get("mega", 0)) else "normal"
            band = next((i for i in range(len(bins) - 1) if f < bins[i + 1]), len(bins) - 2)
            band = max(0, band) if f >= bins[0] else -1
            c = cells.setdefault((kind, int(r["ring"]), band), [0, 0, 0.0])
            c[0] += r.get("result") in ("win", "ring clear")
            c[1] += 1
            c[2] += f
    if out:
        curve = {"normal": {}, "mega": {}}
        for (kind, ring, band), (w, n, fsum) in sorted(cells.items()):
            if n >= min_n:
                curve[kind].setdefault(str(ring), []).append([round(fsum / n, 3), round(w / n, 3)])
        with open(out, "w") as fh:
            json.dump(curve, fh, indent=1)
        print("wrote %s (bands with at least %d runs)" % (out, min_n))
    for kind in ("normal", "mega"):
        for ring in range(1, 7):
            line = []
            for band in range(-1, len(bins) - 1):
                w, n, _ = cells.get((kind, ring, band), [0, 0, 0.0])
                if n:
                    lo = "<0" if band < 0 else "%.2f" % bins[band]
                    line.append("f%s: %d/%d (%.0f%%)" % (lo, w, n, 100.0 * w / n))
            if line:
                print("  %-6s r%d  %s" % (kind, ring, "  ".join(line)))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--econ", required=True, help="tools/dump_economy.gd JSON: the prices to play")
    p.add_argument("--rows", nargs="+", required=True, help="career dirs (income, play time)")
    p.add_argument("--curve", default="target", help="'target' or a curve JSON file")
    p.add_argument("--knob", action="append", default=[], help="name=value")
    p.add_argument("--careers", type=int, default=1000)
    p.add_argument("--advance", default="eager", choices=["eager", "patient"])
    p.add_argument("--policy", default="guided", choices=["guided", "cheapest", "herolevel"])
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--overhead", default="1.15,45")
    p.add_argument("--fit", action="store_true", help="print the real careers' win rates by f")
    p.add_argument("--fit-out", help="with --fit: write those rates as a curve file")
    args = p.parse_args()
    knobs = dict(TODAY)
    base = set(knobs)
    for kv in args.knob:
        k, v = kv.split("=")
        # ring_gold.N: ring N's gold; lantern.N: the step to Lantern level N.
        if k.split(".")[0] not in base or "." in k and k.split(".")[0] not in (
                "ring_gold", "lantern", "shards", "hero"):
            raise SystemExit("unknown knob %s (have %s, ring_gold.N, lantern.N, shards.N, hero.N)" % (
                k, ", ".join(base)))
        knobs[k] = float(v)
    econ = json.load(open(args.econ))
    eco = Economy(econ, knobs)
    ref = reference(eco)
    careers = load_rows(args.rows)
    if args.fit:
        fit(ref, careers, args.fit_out)
        return
    curve = Curve(TARGET if args.curve == "target" else json.load(open(args.curve)))
    table = income_table(careers, knobs, econ)
    rng = random.Random(args.seed)
    sims = []
    for _ in range(args.careers):
        c = Career(eco, curve, table, rng, args.advance, ref, args.policy)
        c.play()
        sims.append(c)
    m = summarize(sims, tuple(float(x) for x in args.overhead.split(",")))
    print("Model: %d careers, %s, %s, curve %s, knobs %s" % (
        args.careers, args.policy, args.advance, args.curve,
        ", ".join("%s=%g" % kv for kv in knobs.items() if kv[1] != TODAY.get(kv[0], 1.0))
        or "today's"))
    print("Finished (first ring 6 win within 400 runs): %d of %d" % (m["done"], args.careers))
    targets = {1: "15-20", 2: "20-25", 3: "25-35", 4: "35-45", 5: "45-60", 6: "15-25"}
    for r in range(1, 7):
        show("ring %d runs (target %s)" % (r, targets[r]), m["runs"][r])
    for r in range(1, 6):
        show("ring %d Eclipse tries, all" % r, m["megas"][r])
    print("  Eclipse at the caps (f >= %.1f): tries p90 <= 6 over careers that tried there;"
          " pooled win rate 35-50%%:" % AT_CAPS)
    for r in range(1, 6):
        cap = m["capped"][r]
        tries = [t for t, _ in cap]
        won = sum(w for _, w in cap)
        print("    ring %d: %d careers tried there, tries p90 %s, won %s" % (
            r, len(cap), "-" if not tries else pct(tries, 0.9),
            "-" if not tries else "%d/%d (%.0f%%)" % (won, sum(tries), 100.0 * won / sum(tries))))
    for r in range(1, 6):
        fs = [x[5] for c in sims for x in c.log if x[0] == r and x[1]]
        show("ring %d f at Eclipse tries" % r, fs, "%.2f")
    print("  rings 4-6 by entry (the Lantern at the last ring's cap, or below it):")
    for (r, g), xs in sorted(m["split"].items(), key=lambda kv: (kv[0][0], kv[0][1] != "cap")):
        if xs:
            print("    ring %d, %-5s %4d careers: runs median %g p90 %d; longest dry p90 %d" % (
                r, g, len(xs), statistics.median([n for n, _ in xs]), pct([n for n, _ in xs], 0.9),
                pct([d for _, d in xs], 0.9)))
    show("early runs in a row, nothing bought (<= 2)", m["early"])
    show("runs before the first Town buy (<= 2)", m["first"])
    show("runs before Lantern 3 (6-10)", m["town3"])
    show("dry: no win, nothing bought (p90 <= 5)", m["dry"]["all"])
    show("  the same in rings 4-5", m["dry"]["all45"])
    show("  no win, no Town buy (a guide)", m["dry"]["town"])
    show("  the same in rings 4-5", m["dry"]["town45"])
    show("runs to the first ring 6 win (155-210)", m["total"])
    show("hours (provisional overhead)", m["hours"], "%.1f")
    for at, name in ((6, "on entering ring 6"), ("win", "at the first ring 6 win")):
        show("worn set's stars " + name, [c.worn[at] for c in sims if at in c.worn], "%.2f")


if __name__ == "__main__":
    main()
