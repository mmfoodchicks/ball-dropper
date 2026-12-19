#!/usr/bin/env python3
"""Play one career with the real game, one run per process (docs/PHASE_F_PLAN.md, F2a).

Each run loads the career's save, spends by the policy, plays, and prints a
CAREER_ROW line, which is appended to <dir>/<name>.jsonl. Running it again
resumes where the file stops. The career ends at its first ring 6 boss win
or after --max-runs runs.

    tools/career.py --godot GODOT --project DIR --dir OUT --name c01 \
        --hero ranger --policy guided --bot average --advance eager --index 1

Run several side by side with xargs -P (one career per core).
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
import time

BOTS = {
    "novice": ["--reaction=0.45", "--aim=careless", "--shop=careless"],
    "average": ["--reaction=0.25", "--shop=greedy"],
    "experienced": ["--reaction=0.15", "--aim=skilled", "--shop=expert"],
}


def rows_of(path):
    if not os.path.exists(path):
        return []
    with open(path) as f:
        return [json.loads(line) for line in f if line.strip()]


def finished(rows, max_runs):
    if len(rows) >= max_runs:
        return "max runs"
    for r in rows:
        if int(r.get("ring", 0)) >= 6 and r.get("result") == "win":
            return "first ring 6 win"
    return ""


def files_of(save):
    """The save and its run log: the career's whole state."""
    return [save, save[:-5] + "_runs.json"]


def runs_played(path):
    try:
        with open(path) as f:
            return int(json.load(f).get("runs_played", 0))
    except (OSError, ValueError):
        return -1


def keep(save):
    """Copy the state before an attempt to .good files."""
    for path in files_of(save):
        if os.path.exists(path):
            shutil.copyfile(path, path + ".good")
        elif os.path.exists(path + ".good"):
            os.remove(path + ".good")


def restore(save):
    """Put the state back as it was before the last attempt (a fresh career
    has no .good files: its attempt's files are removed)."""
    for path in files_of(save):
        if os.path.exists(path + ".good"):
            shutil.copyfile(path + ".good", path)
        elif os.path.exists(path):
            os.remove(path)


def play(args, save, seed):
    cmd = [
        args.godot, "--headless", "--fixed-fps", "60", "--path", args.project,
        "res://main.tscn", "--", "--autoplay", "--turbo", "--quit-on-end",
        "--career=" + save, "--policy=" + args.policy, "--advance=" + args.advance,
        "--bot=" + args.bot, "--hero=" + args.hero, "--seed=%d" % seed,
    ] + BOTS[args.bot]
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=args.timeout).stdout
    except subprocess.TimeoutExpired as e:
        out = (e.stdout or b"").decode(errors="replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
        out += "\nCAREER: timed out"
    for line in out.splitlines():
        if line.startswith("CAREER_ROW "):
            return json.loads(line.split(" ", 1)[1]), out
    return None, out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--godot", required=True)
    p.add_argument("--project", required=True, help="a frozen copy of the repo")
    p.add_argument("--dir", required=True)
    p.add_argument("--name", required=True)
    p.add_argument("--hero", default="ranger")
    p.add_argument("--policy", default="guided", choices=["guided", "cheapest", "herolevel"])
    p.add_argument("--bot", default="average", choices=list(BOTS))
    p.add_argument("--advance", default="eager", choices=["eager", "patient"])
    p.add_argument("--index", type=int, required=True, help="career number, for seeds")
    p.add_argument("--max-runs", type=int, default=400)
    p.add_argument("--timeout", type=int, default=1800, help="seconds per run")
    args = p.parse_args()

    os.makedirs(args.dir, exist_ok=True)
    rows_path = os.path.join(args.dir, args.name + ".jsonl")
    save = os.path.join(os.path.abspath(args.dir), args.name + ".json")
    rows = rows_of(rows_path)
    # An attempt spends before it plays, so one that was killed (or whose row
    # was never written) leaves the save ahead of the rows: put it back.
    good = save + ".good"
    if os.path.exists(good) and runs_played(good) == len(rows):
        restore(save)
    elif os.path.exists(save) and runs_played(save) != len(rows):
        print("%s: save holds %d runs but %d rows; stopping" % (
            args.name, runs_played(save), len(rows)), file=sys.stderr)
        return 1
    while not finished(rows, args.max_runs):
        run = len(rows) + 1
        seed = args.index * 1000 + run
        started = time.time()
        keep(save)
        row, out = play(args, save, seed)
        if row is None:
            # One retry on another seed from the same state; a second
            # failure stops the career.
            with open(os.path.join(args.dir, "%s_fail_%d.log" % (args.name, run)), "w") as f:
                f.write(out)
            restore(save)
            row, out = play(args, save, seed + 500)
            if row is None:
                restore(save)
                print("%s: run %d failed twice, stopping" % (args.name, run), file=sys.stderr)
                return 1
            seed += 500
        row["seed"] = seed
        row["run"] = run
        row["proc_s"] = round(time.time() - started, 1)
        with open(rows_path, "a") as f:
            f.write(json.dumps(row) + "\n")
        rows.append(row)
        print("%s run %d: ring %s %s%s wave %s, gold %s, buys %s" % (
            args.name, run, row.get("ring"), row.get("result"),
            " (mega)" if row.get("mega") else "", row.get("wave"), row.get("gold"),
            row.get("buys")), flush=True)
    print("%s: done (%s) after %d runs" % (args.name, finished(rows, args.max_runs), len(rows)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
