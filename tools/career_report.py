#!/usr/bin/env python3
"""The phase F career measures (docs/PHASE_F_PLAN.md, Measures).

    tools/career_report.py DIR [DIR ...]   # every <name>.jsonl in each DIR

Reads career rows written by tools/career.py and prints one line per career,
then the owner's frustration measures across careers. Hours use the
provisional human overhead (1.15 x play time + 45 s a run) until the owner's
run logs give a measured one (--overhead=A,B).
"""

import argparse
import glob
import json
import os
import statistics
import sys

WINS = ("win", "ring clear")
# Eclipse tries "at the caps": f at least this (tools/career_model.py).
AT_CAPS = 0.9
PACTS = ("ember_pact", "blood_oath", "debt_pact")


def load(dirs):
    careers = {}
    for d in dirs:
        for path in sorted(glob.glob(os.path.join(d, "*.jsonl"))):
            rows = [json.loads(line) for line in open(path) if line.strip()]
            if rows:
                careers[os.path.basename(path)[:-6]] = rows
    return careers


def first(rows, pred):
    """1-based index of the first row matching, or None."""
    for i, r in enumerate(rows):
        if pred(r):
            return i + 1
    return None


def longest(flags):
    best = cur = 0
    for f in flags:
        cur = cur + 1 if f else 0
        best = max(best, cur)
    return best


def measure(rows, overhead):
    a, b = overhead
    out = {"runs": len(rows), "bot": rows[0].get("bot"), "policy": rows[0].get("policy"),
           "hero": rows[0].get("hero"), "advance": rows[0].get("advance")}
    hours = []
    t = 0.0
    for r in rows:
        t += (a * float(r.get("play_s", 0)) + b) / 3600.0
        hours.append(t)
    out["hours"] = t
    # Purchases are made before a run: row i's buys were paid for by runs 1..i-1.
    i = first(rows, lambda r: int(r.get("buys", 0)) > 0)
    out["first_buy_after"] = None if i is None else i - 1
    early = rows[:15]
    out["early_dry"] = longest([int(r.get("buys_all", 0)) == 0 for r in early[1:]])
    i = first(rows, lambda r: int(r.get("lantern", 1)) >= 3)
    out["town3_after"] = None if i is None else i - 1
    ring1 = [r for r in rows if int(r.get("ring", 1)) == 1 and int(r.get("lantern", 1)) == 1]
    out["fresh_w10"] = (sum(int(r.get("wave", 0)) >= 10 for r in ring1), len(ring1))
    # A dry run: no win, and the next spend bought nothing of any kind (row
    # k+1's purchases were paid for by run k). Gear drops don't count: nearly
    # every loss drops a 1-star piece. A second count, a guide to step size,
    # uses only permanent purchases (Lantern, buildings, statues, merges).
    flags = []
    strict = []
    for k, r in enumerate(rows[:-1]):
        nxt = rows[k + 1]
        lost = r.get("result") not in WINS
        flags.append(lost and int(nxt.get("buys_all", 0)) == 0)
        strict.append(lost and int(nxt.get("buys", 0)) == 0)
    out["dry_streak"] = longest(flags)
    out["dry_runs"] = sum(flags)
    out["dry_streak_perm"] = longest(strict)
    per_ring = {}
    for k, r in enumerate(rows):
        ring = int(r.get("ring", 1))
        p = per_ring.setdefault(ring, {"runs": 0, "wins": 0, "megas": 0, "first_win": None,
                                       "first_win_h": None, "enter": k + 1,
                                       "enter_h": hours[k - 1] if k else 0.0, "gold": 0})
        p["runs"] += 1
        p["gold"] += int(r.get("gold", 0))
        if int(r.get("mega", 0)):
            p["megas"] += 1
            if r.get("_f", -9) >= AT_CAPS:
                p["capped"] = p.get("capped", 0) + 1
                p["capped_won"] = p.get("capped_won", 0) + (r.get("result") == "ring clear")
        if r.get("result") == "win":
            p["wins"] += 1
            if p["first_win"] is None:
                p["first_win"] = k + 1
                p["first_win_h"] = hours[k]
    # Eclipse (mega) tries. A try is idle when no Lantern step or building
    # level was bought since this ring's last try (row k's spend came
    # before run k); the streak of idle tries resets at a new ring. The
    # gold (and Shards) a ring clear wipes is what the clearing run held.
    streak = best = 0
    since = False
    ring_now = None
    for r in rows:
        ring = int(r.get("ring", 1))
        if ring != ring_now:
            ring_now, streak, since = ring, 0, False
        spent = r.get("spent") or {}
        if "lantern" in spent or "building" in spent:
            since = True
        if int(r.get("mega", 0)):
            streak = 0 if since else streak + 1
            best = max(best, streak)
            since = False
        if r.get("result") == "ring clear":
            per_ring[ring]["wiped"] = (int(r.get("gold_bank", 0)), int(r.get("mats", 0)))
    out["idle_megas"] = best
    out["rings"] = per_ring
    out["pact_runs"] = sum(any(x in str(r.get("items", "")) for x in PACTS) for r in rows)
    return out


def fmt(v, spec="%d"):
    return "-" if v is None else spec % v


def median(xs):
    xs = [x for x in xs if x is not None]
    return statistics.median(xs) if xs else None


def main():
    p = argparse.ArgumentParser()
    p.add_argument("dirs", nargs="+")
    p.add_argument("--overhead", default="1.15,45", help="hours = A x play_s + B s a run")
    p.add_argument("--econ", help="tools/dump_economy.gd JSON: adds f and the Eclipse at the caps")
    args = p.parse_args()
    overhead = tuple(float(x) for x in args.overhead.split(","))
    careers = load(args.dirs)
    if not careers:
        print("no careers")
        return
    if args.econ:
        # f per row, rebuilt from each career's purchases at today's prices.
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import career_model
        eco = career_model.Economy(json.load(open(args.econ)), career_model.TODAY)
        for rows in careers.values():
            for r, f in zip(rows, career_model.replay_f(eco, rows)):
                r["_f"] = f
    m = {name: measure(rows, overhead) for name, rows in careers.items()}

    print("Hours are provisional: %.2f x play time + %.0f s a run.\n" % overhead)
    head = "%-5s %-7s %-11s %-9s %-7s %5s %6s | %s" % (
        "name", "hero", "bot", "policy", "advance", "runs", "hours",
        "r1..r6: first boss win at run (hours) / runs in ring / mega tries")
    print(head)
    for name, x in m.items():
        cells = []
        for ring in range(1, 7):
            p_ = x["rings"].get(ring)
            if p_ is None:
                cells.append("     -     ")
                continue
            cells.append("%s (%s) /%d /%d" % (fmt(p_["first_win"]), fmt(p_["first_win_h"], "%.1f"),
                                               p_["runs"], p_["megas"]))
        print("%-5s %-7s %-11s %-9s %-7s %5d %6.1f | %s" % (
            name, x["hero"], x["bot"], x["policy"], x["advance"], x["runs"], x["hours"],
            "  ".join(cells)))

    print("\nThe owner's frustration measures (experimental targets):")
    rows = [
        ("Early runs in a row with nothing bought (target <= 2)", "early_dry"),
        ("Runs before the first meaningful purchase (target <= 2)", "first_buy_after"),
        ("Runs before Town 3 (target 6-10)", "town3_after"),
        ("Longest dry streak: no win, nothing bought (p90 <= 5)", "dry_streak"),
        ("Dry runs", "dry_runs"),
        ("Guide: no win, no Lantern/building/statue/merge bought", "dry_streak_perm"),
        ("Eclipse tries in a row with no Lantern or building bought", "idle_megas"),
    ]
    for label, key in rows:
        vals = [m[n][key] for n in m]
        print("  %-58s median %s   per career: %s" % (
            label, fmt(median(vals), "%.1f"), " ".join(fmt(v) for v in vals)))
    w10 = [m[n]["fresh_w10"] for n in m]
    hit = sum(a for a, _ in w10)
    tot = sum(b for _, b in w10)
    print("  %-58s %s of %d runs" % ("Fresh (Lantern 1, ring 1) runs reaching wave 10 (70-85%)",
                                     fmt(100.0 * hit / tot if tot else None, "%.0f%%"), tot))
    r1 = [m[n]["rings"].get(1, {}).get("first_win") for n in m]
    print("  %-58s median %s   per career: %s" % ("First ring 1 boss win at run (8-15)",
                                                   fmt(median(r1), "%.1f"),
                                                   " ".join(fmt(v) for v in r1)))
    r6 = [m[n]["rings"].get(6, {}).get("first_win") for n in m]
    print("  %-58s median %s   per career: %s" % ("First ring 6 boss win at run (150-250)",
                                                   fmt(median(r6), "%.1f"),
                                                   " ".join(fmt(v) for v in r6)))
    done = sorted(v for v in r6 if v is not None)
    if done:
        k = max(0, int(round(0.9 * (len(done) - 1))))
        print("  %-58s %d" % ("Slowest 10% of careers: first ring 6 win at run", done[k]))

    print("\nHours to reach each ring (GPT: ring 2 at 4-7, 3 at 8-13, 4 at 15-22, 5 at 25-35,"
          " 6 at 40-60):")
    for ring in range(2, 7):
        hs = [m[n]["rings"].get(ring, {}).get("enter_h") for n in m]
        print("  ring %d: median %s   per career: %s" % (
            ring, fmt(median(hs), "%.1f"), " ".join(fmt(v, "%.1f") for v in hs)))
    print("\nHours to each ring's first boss win (GPT: ring 1 at 1-3):")
    for ring in range(1, 7):
        hs = [m[n]["rings"].get(ring, {}).get("first_win_h") for n in m]
        print("  ring %d: median %s   per career: %s" % (
            ring, fmt(median(hs), "%.1f"), " ".join(fmt(v, "%.1f") for v in hs)))

    print("\nEclipse tries per ring, and gold wiped at the clear:")
    for ring in range(1, 6):
        done = [n for n in m if ring in m[n]["rings"] and ring + 1 in m[n]["rings"]]
        tries = [m[n]["rings"][ring]["megas"] for n in done]
        wiped = [m[n]["rings"][ring]["wiped"][0] for n in m
                 if "wiped" in m[n]["rings"].get(ring, {})]
        if not tries:
            continue
        srt = sorted(tries)
        p90 = srt[max(0, int(round(0.9 * (len(srt) - 1))))]
        print("  ring %d: tries median %s p90 %d (%s); gold wiped median %s (%s)" % (
            ring, fmt(median(tries), "%.1f"), p90, " ".join(str(t) for t in tries),
            fmt(median(wiped), "%d"), " ".join(format(w, ",") for w in wiped)))
    if args.econ:
        print("\nEclipse at the caps (f >= %.1f): tries p90 <= 6 over careers that tried there;"
              " pooled win rate 35-50%%:" % AT_CAPS)
        for ring in range(1, 6):
            cap = [(m[n]["rings"][ring]["capped"], m[n]["rings"][ring].get("capped_won", 0))
                   for n in m if m[n]["rings"].get(ring, {}).get("capped")]
            tries = sorted(t for t, _ in cap)
            won = sum(w for _, w in cap)
            print("  ring %d: %d careers tried there, tries p90 %s, won %s" % (
                ring, len(cap), "-" if not tries else tries[int(round(0.9 * (len(tries) - 1)))],
                "-" if not tries else "%d/%d (%.0f%%)" % (won, sum(tries), 100.0 * won / sum(tries))))

    print("\nEclipse (mega) tries: ring, result, wave, Lantern, Shards, hero level at the try:")
    for name, rows in careers.items():
        tries = ["r%s %s w%s L%s S%s h%s" % (
            r.get("ring"), "WON" if r.get("result") == "ring clear" else "lost", r.get("wave"),
            r.get("lantern"), r.get("mats"), r.get("hero_lvl")) for r in rows if int(r.get("mega", 0))]
        if tries:
            print("  %-5s %s" % (name, ", ".join(tries)))

    print("\nGold per hour of play time by ring (all careers):")
    for ring in range(1, 7):
        gold = sum(m[n]["rings"].get(ring, {}).get("gold", 0) for n in m)
        play = sum(float(r.get("play_s", 0)) for rows in careers.values() for r in rows
                   if int(r.get("ring", 1)) == ring) / 3600.0
        if play > 0:
            print("  ring %d: %s gold an hour" % (ring, format(int(gold / play), ",")))

    pacts = {n: m[n]["pact_runs"] for n in m if m[n]["pact_runs"]}
    if pacts:
        print("\nRuns with a pact taken: %s" % ", ".join("%s %d" % kv for kv in pacts.items()))


if __name__ == "__main__":
    main()
