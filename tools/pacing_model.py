#!/usr/bin/env python3
"""Meta pacing model: how many runs a player needs to fill the Town and a
hero's level track in each ring, given the gate's gold per win and per
loss (docs/PLAYTEST2_PLAN.md, section 3b; Fable's review).

The costs come straight from the game's data (src/balance.gd, src/town.gd,
src/gear.gd), so the model follows any change to them. Gold per run and
win rates come from a gate folder of AUTOPLAY_RESULT logs (one cell per
ring), or from --gold flags.

    python3 tools/pacing_model.py --gate DIR --cells r1,r2
    python3 tools/pacing_model.py --gold 1:0.66:2600:700 --gold 2:0.66:3600:900

The player:
- plays the ring's cell: wins at the gate's rate, earns that cell's median
  gold for a win or a loss (times the Lantern's ring bonus);
- spends gold as it comes. The main model ("cheapest", Fable's review) buys
  whatever Town step or hero level is cheapest next, the way a player takes
  the early hero levels at once; "town" fills the Town first (it is kept)
  and only then levels the hero (wiped at a ring clear), the slow bound for
  the hero;
- merges gear: each run drops a 1-star copy (on a win, or a loss that
  reached wave 10) and every pair of the same copy is merged as soon as it
  can be paid for.

It reports, per ring: the runs and wins until the Town reaches the ring's
cap, the hero's level at the ring's third win (when the mega run opens),
and the runs until the hero's track is full.
"""

import argparse
import glob
import json
import math
import os
import random
import re
import statistics

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def _read(path):
    with open(os.path.join(ROOT, path)) as f:
        return f.read()


def load_costs():
    bal = _read("src/balance.gd")
    town = _read("src/town.gd")
    gear = _read("src/gear.gd")
    ups = {}
    block = bal[bal.index("const META_UPGRADES") : bal.index("const META_UNLOCKS")]
    for m in re.finditer(
        r'"id": "(\w+)".*?"max": (\d+),\s*"base_cost": (\d+),\s*"growth": ([\d.]+)', block, re.S
    ):
        ups[m.group(1)] = (int(m.group(2)), int(m.group(3)), float(m.group(4)))
    unlock = {m.group(1): int(m.group(2)) for m in re.finditer(
        r'\{"id": "(\w+)", "name": "[^"]+", "lantern": (\d+)', town)}
    steps = []
    sblock = town[town.index("const LANTERN_STEPS") :]
    sblock = sblock[: sblock.index("]\n\n\n")]
    for m in re.finditer(r'"gold": (\d+),\s*"shards": \d+,\s*"needs": (\[.*?\]\])', sblock, re.S):
        steps.append((int(m.group(1)), m.group(2)))
    hero_base = float(re.search(r"HERO_LEVEL_BASE_COST := (\d+)", bal).group(1))
    hero_growth = float(re.search(r"HERO_LEVEL_GROWTH := ([\d.]+)", bal).group(1))
    hero_max = int(re.search(r"HERO_LEVEL_MAX := (\d+)", bal).group(1))
    merge = [int(x) for x in re.search(r"MERGE_COST := \[([^\]]*)\]", gear).group(1).split(",")]
    gold_bonus = float(re.search(r"AREA_GOLD_BONUS := ([\d.]+)", bal).group(1))
    return {
        "ups": ups,
        "unlock": unlock,
        "steps": steps,
        "hero": [round(hero_base * hero_growth**lvl) for lvl in range(hero_max)],
        "merge": merge,
        "gold_bonus": gold_bonus,
    }


def lantern_cap(area):
    return min(10, 3 + 2 * max(0, area - 1))


def needs_met(needs, levels, wins):
    for need in json.loads(needs.replace("'", '"')):
        if need[0] == "level" and levels.get(need[1], 0) < need[2]:
            return False
        if need[0] == "many" and sum(1 for v in levels.values() if v >= need[2]) < need[1]:
            return False
        if need[0] == "wins" and wins < need[1]:
            return False
    return True


def town_options(c, lantern, levels, area, wins):
    """(cost, kind, id) of every Town purchase open now."""
    out = []
    if lantern < lantern_cap(area) and lantern - 1 < len(c["steps"]):
        gold, needs = c["steps"][lantern - 1]
        if needs_met(needs, levels, wins):
            out.append((gold, "lantern", ""))
    for bid, (mx, base, growth) in c["ups"].items():
        lvl = levels.get(bid, 0)
        if c["unlock"].get(bid, 99) <= lantern and lvl < min(lantern, mx):
            out.append((round(base * growth**lvl), "building", bid))
    return sorted(out)


def simulate(c, rings, seed, farm_wins=3, policy="cheapest"):
    """rings: {area: (win_rate, gold_win, gold_loss)}. The player moves on
    after farm_wins wins in a ring (the mega run opens at 3)."""
    rng = random.Random(seed)
    lantern, levels, report = 1, {}, {}
    for area in sorted(rings):
        p, g_win, g_loss = rings[area]
        mult = 1.0 + c["gold_bonus"] * (area - 1)
        gold, hero, wins, runs = 0, 0, 0, 0
        copies = {}
        town_done = hero_done = hero_at_third = None
        while wins < farm_wins or town_done is None or hero_done is None:
            runs += 1
            won = rng.random() < p
            wins += won
            gold += int((g_win if won else g_loss) * mult)
            if won or rng.random() < 0.5:
                # A 1-star copy of one of the hero's 16 pieces; pairs merge.
                piece = rng.randrange(16)
                copies[piece] = copies.get(piece, 0) + 1
                if copies[piece] >= 2 and gold >= c["merge"][1]:
                    copies[piece] -= 2
                    gold -= c["merge"][1]
            while True:
                opts = town_options(c, lantern, levels, area, wins)
                if policy == "cheapest" and hero < len(c["hero"]):
                    opts = sorted(opts + [(c["hero"][hero], "hero", "")])
                if opts and gold >= opts[0][0]:
                    cost, kind, bid = opts[0]
                    gold -= cost
                    if kind == "lantern":
                        lantern += 1
                    elif kind == "hero":
                        hero += 1
                    else:
                        levels[bid] = levels.get(bid, 0) + 1
                    continue
                if policy == "town" and not opts and hero < len(c["hero"]) and gold >= c["hero"][hero]:
                    gold -= c["hero"][hero]
                    hero += 1
                    continue
                break
            if town_done is None and not town_options(c, lantern, levels, area, 99):
                town_done = (runs, wins)
            if wins == 3 and hero_at_third is None:
                hero_at_third = hero
            if hero_done is None and hero >= len(c["hero"]):
                hero_done = runs
            if runs > 400:
                break
        report[area] = {
            "town_runs": town_done[0] if town_done else None,
            "town_wins": town_done[1] if town_done else None,
            "hero_at_third_win": hero_at_third,
            "hero_track_runs": hero_done,
        }
    return report


def gate_rings(gate, cells):
    rings = {}
    for i, cell in enumerate(cells):
        wins, gw, gl = 0, [], []
        files = glob.glob(os.path.join(gate, "out", "%s_*.txt" % cell))
        for f in files:
            m = re.search(r"AUTOPLAY_RESULT (\{.*\})", open(f).read())
            if not m:
                continue
            r = json.loads(m.group(1))
            mult = 1.0 + 0.25 * (int(r["area"]) - 1)
            # Back to ring-1 gold: the model applies the ring bonus itself.
            (gw if r["won"] else gl).append(r["gold"] / mult)
            wins += r["won"]
        n = len(gw) + len(gl)
        if n:
            area = i + 1
            m = re.match(r"r(\d+)", cell)
            if m:
                area = int(m.group(1))
            rings[area] = (
                wins / n,
                statistics.median(gw) if gw else 0,
                statistics.median(gl) if gl else 0,
            )
    return rings


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--gate")
    ap.add_argument("--cells", default="r1,r2")
    ap.add_argument("--gold", action="append", default=[], help="area:win_rate:gold_win:gold_loss")
    ap.add_argument("--farm", type=int, default=3)
    ap.add_argument("--seeds", type=int, default=200)
    ap.add_argument("--policy", choices=["cheapest", "town"], default="cheapest")
    a = ap.parse_args()
    c = load_costs()
    rings = gate_rings(a.gate, a.cells.split(",")) if a.gate else {}
    for g in a.gold:
        area, p, gw, gl = g.split(":")
        rings[int(area)] = (float(p), float(gw), float(gl))
    print("ring-1 gold (no ring bonus):", {k: tuple(round(x, 2) for x in v) for k, v in rings.items()})
    print("hero track: %d gold; level 10: %d" % (sum(c["hero"]), sum(c["hero"][:10])))
    out = [simulate(c, rings, s, a.farm, a.policy) for s in range(a.seeds)]
    for area in sorted(rings):
        rows = [o[area] for o in out]

        def med(key):
            vals = [r[key] for r in rows if r[key] is not None]
            return statistics.median(vals) if vals else None

        print(
            "ring %d: Town to cap in %s runs (%s wins); hero level %s at the 3rd win; "
            "hero track full after %s runs"
            % (area, med("town_runs"), med("town_wins"), med("hero_at_third_win"), med("hero_track_runs"))
        )


if __name__ == "__main__":
    main()
