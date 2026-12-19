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
levels, at the knobbed prices. Statues, Glow and merges are left out.

Each modelled run:
  - picks the run like tools/career_bot.gd (eager or patient; a normal run
    while the next Lantern step lacks Shards);
  - wins with the curve's chance at (ring, run type, f);
  - takes its gold and play time from a real career row of the same ring,
    run type and result, scaled by the gold knobs; a normal win also pays
    3 Shards (4 when flawless) and a Warden win;
  - then spends like the guided bot: the Lantern, the levels it needs (or
    saves for them, spending at most a third of the last run's gold
    meanwhile, plus what earlier saving runs left of theirs), combat buildings, run-ball buildings, hero levels.
An Eclipse win wipes gold, Shards and hero levels and opens the next ring.
A career ends at its first ring 6 Warden win.

Knobs (TODAY): win_gold, loss_gold (run gold by result), ring_gold (every
ring's gold; ring_gold.N for ring N), lantern (Lantern step gold; lantern.N
for the step to level N), building (building level gold), growth (added to
every building's cost growth, e.g. 0.05), hero (hero level gold; hero.N for ring N), shards
(Lantern step Shards; shards.N), boss_loss_shards (Shards for a loss that
reached its boss, 0 today). f is always measured at today's prices. A curve file is JSON: {"normal": {"2": [[f, p], ...]},
"mega": {...}}; rings it leaves out are filled from their neighbours.
"""

import argparse
import glob
import json
import os
import random
import statistics

COMBAT = ["power", "vital", "rapid", "swift"]
RUN_BALLS = ["headstart", "bounty"]
SAVE_RUNS = 2.0
SAVE_SHARE = 1 / 3  # of the last run's gold, free to spend while saving
PATIENT_QUIET = 3
FLAWLESS = 0.25
UNLOCKS = [5, 3]  # Wider Choice, Mystery Magnet: rebought each ring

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
         "growth": 0.0, "hero": 1.0, "shards": 1.0, "boss_loss_shards": 0.0}


class Economy:
    def __init__(self, econ, knobs):
        self.e = econ
        self.k = knobs
        self.ups = {u["id"]: u for u in econ["upgrades"]}
        self.unlock_at = {b["id"]: int(b["lantern"]) for b in econ["buildings"]}
        self.caps = econ["lantern_caps"]
        self.steps = econ["lantern_steps"]
        self.hero_costs = [round(c * knobs["hero"]) for c in econ["hero_level_costs"]]

    def hero_cost(self, ring, lvl):
        """Hero level lvl -> lvl + 1 in a ring (hero.N scales ring N)."""
        return round(self.hero_costs[lvl] * self.k.get("hero.%d" % ring, 1.0))

    def cap(self, ring):
        return min(self.caps[ring - 1], self.e["lantern_max"])

    def step(self, lantern):
        if lantern >= self.e["lantern_max"] or lantern - 1 >= len(self.steps):
            return None
        s = self.steps[lantern - 1]
        mult = self.k["lantern"] * self.k.get("lantern.%d" % (lantern + 1), 1.0)
        sh = self.k["shards"] * self.k.get("shards.%d" % (lantern + 1), 1.0)
        # Halves round up, as GDScript's roundi does (Python's round() goes to even).
        return {"gold": round(s["gold"] * mult), "shards": int(s["shards"] * sh + 0.5),
                "needs": s["needs"]}

    def bcost(self, bid, lvl):
        u = self.ups[bid]
        return round(u["base_cost"] * self.k["building"] * (u["growth"] + self.k["growth"]) ** lvl)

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
        lan = self.cap(ring)
        return self.town_value(lan, {b: self.bcap(b, lan) for b in self.ups})

    def f(self, ring, lantern, levels, hero):
        """0 at the last ring's caps with no hero levels, 1 at this ring's
        caps with hero level 15. Below 0 the shortfall is the last ring's
        unbought sink, so it is measured against that ring's sink (ring 6
        adds no Town, and its own sink is hero levels alone)."""
        base = self.caps_value(ring - 1)
        own = self.town_value(lantern, levels) + sum(self.hero_costs[:hero])
        if own < base:
            return (own - base) / max(1, base - self.caps_value(ring - 2) + sum(self.hero_costs))
        top = self.caps_value(ring) + sum(self.hero_costs)
        return (own - base) / max(1, top - base)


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


def income_table(careers, knobs):
    """Real rows by (ring, mega, won): gold (scaled by the gold knobs) and play time."""
    table = {}
    for rows in careers.values():
        for r in rows:
            ring = int(r["ring"])
            won = r.get("result") in ("win", "ring clear")
            g = float(r.get("gold", 0)) * (knobs["win_gold"] if won else knobs["loss_gold"])
            g *= knobs["ring_gold"] * knobs.get("ring_gold.%d" % ring, 1.0)
            table.setdefault((ring, int(r.get("mega", 0)), won), []).append(
                (g, float(r.get("play_s", 0)), int(r.get("wave", 0))))
    return table


class Career:
    def __init__(self, eco, curve, table, rng, advance="eager", ref=None):
        self.eco, self.curve, self.table, self.rng = eco, curve, table, rng
        # f (power) is measured at today's prices, whatever the knobs: the
        # knobbed prices drive spending only.
        self.ref = ref or Economy(eco.e, TODAY)
        self.advance = advance
        self.ring, self.gold, self.shards, self.wins = 1, 0, 0, 0
        self.lantern, self.hero = 1, 0
        self.levels = {b: 0 for b in eco.ups}
        self.unlocks = 0
        self.log = []  # see play()
        self.lost_last_mega = False
        self.quiet = 0
        self.share = 0  # gold left free this run while saving
        self.carry = 0  # its unspent part, kept while saving goes on

    # -- the run
    def next_step(self):
        if self.lantern >= self.eco.cap(self.ring):
            return None
        return self.eco.step(self.lantern)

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

    def buy_building(self, ids):
        best = None
        for b in ids:
            lvl = self.levels[b]
            if lvl >= self.eco.bcap(b, self.lantern):
                continue
            c = self.eco.bcost(b, lvl)
            if c <= self.gold and (best is None or c < best[1]):
                best = (b, c)
        if best is None:
            return False
        self.gold -= best[1]
        self.levels[best[0]] += 1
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
        s = self.next_step()
        if s is not None:
            blocked = [n for n in s["needs"] if self.need_unmet(n)]
            if not blocked and self.gold >= s["gold"] and self.shards >= s["shards"]:
                self.gold -= s["gold"]
                self.shards -= s["shards"]
                self.lantern += 1
                return "perm"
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
        cost = None if self.hero >= len(self.eco.hero_costs) else self.eco.hero_cost(self.ring, self.hero)
        if cost is not None and self.gold >= cost:
            self.gold -= cost
            self.hero += 1
            return "hero"
        return None

    def spend(self, may_save):
        reserve = sum(self.eco.step(lv)["shards"] for lv in range(self.lantern, self.eco.cap(self.ring))
                      if self.eco.step(lv))
        while self.unlocks < len(UNLOCKS) and self.shards - UNLOCKS[self.unlocks] >= reserve:
            self.shards -= UNLOCKS[self.unlocks]
            self.unlocks += 1
        perm = saved = False
        for _ in range(400):
            got = self.buy_one(may_save)
            if got in (None, "save"):
                saved = got == "save"
                break
            perm = perm or got == "perm"
            self.hero_bought = self.hero_bought or got == "hero"
        return perm, saved

    def play(self, max_runs=400):
        while len(self.log) < max_runs:
            mega = self.pick_mega()
            self.hero_bought = False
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
            won = self.rng.random() < self.curve.p("mega" if mega else "normal", self.ring, f)
            pool = self.table.get((self.ring, int(mega), won)) or self.table.get(
                (min(self.ring, 5), int(mega), won)) or [(0.0, 400.0, 0)]
            gold, play_s, wave = self.rng.choice(pool)
            # 0 ring, 1 mega, 2 won, 3 gold, 4 play_s, 5 f, 6 Town bought
            # before the run, 7 hero level bought before it, 8 Lantern.
            self.log.append((self.ring, mega, won, gold, play_s, f, perm, self.hero_bought,
                             self.lantern))
            if mega:
                self.lost_last_mega = not won
                if won:
                    self.ring += 1
                    self.gold = self.shards = self.wins = self.hero = self.unlocks = 0
                    self.lost_last_mega = False
                    self.carry = 0
                    continue
            self.gold += int(gold)
            if not won and wave >= (20 if mega else 15):
                # A loss that reached its boss (the held owner question);
                # a fraction is a chance of one more.
                k = self.eco.k["boss_loss_shards"]
                self.shards += int(k) + (self.rng.random() < k - int(k))
            if won and not mega:
                self.wins += 1
                self.shards += 4 if self.rng.random() < FLAWLESS else 3
                if self.ring == 6:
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
        # purchase the model knows (Town or hero level; Glow, statues and
        # merges are left out, so it overstates); "town": Lantern steps and
        # building levels only, a guide to step size.
        best = {k: 0 for k in dry}
        cur = {k: 0 for k in dry}
        for x, nxt in zip(c.log, c.log[1:]):
            for k, bought in (("all", nxt[6] or nxt[7]), ("town", nxt[6])):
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
            run = run + 1 if not (x[6] or x[7]) else 0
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
                    idle = nxt is not None and not (x[2] or nxt[6] or nxt[7])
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
    p.add_argument("--econ", required=True)
    p.add_argument("--rows", nargs="+", required=True, help="career dirs (income, play time)")
    p.add_argument("--curve", default="target", help="'target' or a curve JSON file")
    p.add_argument("--knob", action="append", default=[], help="name=value")
    p.add_argument("--careers", type=int, default=1000)
    p.add_argument("--advance", default="eager", choices=["eager", "patient"])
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
    careers = load_rows(args.rows)
    if args.fit:
        fit(Economy(econ, TODAY), careers, args.fit_out)
        return
    curve = Curve(TARGET if args.curve == "target" else json.load(open(args.curve)))
    table = income_table(careers, knobs)
    rng = random.Random(args.seed)
    sims = []
    ref = Economy(econ, TODAY)
    for _ in range(args.careers):
        c = Career(eco, curve, table, rng, args.advance, ref)
        c.play()
        sims.append(c)
    m = summarize(sims, tuple(float(x) for x in args.overhead.split(",")))
    print("Model: %d careers, %s, curve %s, knobs %s" % (
        args.careers, args.advance, args.curve,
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


if __name__ == "__main__":
    main()
