#!/usr/bin/env python3
"""Contact sheet of the Sieve's boards, for review (docs/SIEVE_PLAN.md).

    python3 tools/board_sheet.py src/dropper/boards.json STATS.json OUT.png

One column per family, one board per cell (mirrors left out). Each board
shows its pegs, bumpers, rails, gate slots (with the share of balls that
pass each one; a moving slot shows its track), moving parts (orange, with
their sweep), jump pads and teleport pairs (linked by a dashed line).
STATS.json is the stats file tools/make_boards.gd writes on --merge.
"""
import json
import math
import sys

from PIL import Image, ImageDraw, ImageFont

SCALE = 0.6
L, R, TOP, EXIT = 16, 464, 100, 812
CELL_W = int((R - L + 24) * SCALE)
CELL_H = int((EXIT - TOP + 70) * SCALE) + 34
BG = (14, 16, 28)
PANEL = (22, 26, 44)
WALL = (90, 140, 220)
PEG = (180, 200, 250)
BUMPER = (220, 160, 70)
RAIL = (150, 200, 255)
SLOT = (120, 230, 150)
PAD = (190, 130, 255)
PORTAL = [(90, 240, 255), (255, 115, 215)]
TEXT = (230, 230, 240)
MOVER = (255, 150, 60)
TRACK = (120, 90, 60)


def font(size):
    for path in (
        "assets/font/DMSans_700Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            continue
    return ImageFont.load_default()


def draw_board(img, ox, oy, board, stats, f_small, f_title):
    d = ImageDraw.Draw(img)

    def p(x, y):
        return (ox + (x - L + 12) * SCALE, oy + 30 + (y - TOP + 30) * SCALE)

    d.rectangle([ox, oy, ox + CELL_W - 6, oy + CELL_H - 6], fill=PANEL)
    title = board["id"]
    if stats:
        title += "  spread %.2f  p95 %.1fs" % (stats["spread"], stats["p95"])
        if "best_est" in stats:
            title += "  ~x%.1f" % stats["best_est"]
    d.text((ox + 6, oy + 6), title, fill=TEXT, font=f_title)
    d.line([p(L, TOP - 20), p(L, EXIT)], fill=WALL, width=2)
    d.line([p(R, TOP - 20), p(R, EXIT)], fill=WALL, width=2)
    d.line([p(L, EXIT), p(R, EXIT)], fill=(200, 170, 60), width=2)
    for i, s in enumerate(board["slots"]):
        hw = (s[2] if len(s) > 2 else 58) / 2
        if len(s) >= 6:
            d.line([p(s[0] - s[3] - hw, s[1]), p(s[0] + s[3] + hw, s[1])], fill=TRACK, width=3)
        a = p(s[0] - hw, s[1] - 11)
        b = p(s[0] + hw, s[1] + 11)
        d.rectangle([a, b], outline=SLOT, width=2)
        if stats and i < len(stats["share"]):
            label = "%d%%" % round(stats["share"][i] * 100)
            w = d.textlength(label, font=f_small)
            c = p(s[0], s[1])
            d.text((c[0] - w / 2, c[1] - 6), label, fill=SLOT, font=f_small)
    for r in board["rails"]:
        d.line([p(r[0], r[1]), p(r[2], r[3])], fill=RAIL, width=3)
    for q in board["pegs"]:
        rad = (q[2] if len(q) > 2 else 4) * SCALE
        c = p(q[0], q[1])
        col = BUMPER if len(q) > 2 else PEG
        d.ellipse([c[0] - rad, c[1] - rad, c[0] + rad, c[1] + rad], fill=col)
    for m in board.get("movers", []):
        kind = m["kind"]
        if kind == "spin":
            c = p(*m["c"])
            rad = (m["len"] + 3) * SCALE
            d.ellipse([c[0] - rad, c[1] - rad, c[0] + rad, c[1] + rad], outline=TRACK, width=1)
            ang = m["phase"]
            dx, dy = math.cos(ang) * m["len"], math.sin(ang) * m["len"]
            d.line([p(m["c"][0] - dx, m["c"][1] - dy), p(m["c"][0] + dx, m["c"][1] + dy)], fill=MOVER, width=3)
            d.ellipse([c[0] - 2, c[1] - 2, c[0] + 2, c[1] + 2], fill=MOVER)
        elif kind == "bumper":
            cx, cy = m["c"]
            d.line([p(cx - m["amp"], cy), p(cx + m["amp"], cy)], fill=TRACK, width=2)
            c = p(cx, cy)
            rad = m["r"] * SCALE
            d.ellipse([c[0] - rad, c[1] - rad, c[0] + rad, c[1] + rad], fill=MOVER)
        else:
            a, b = m["a"], m["b"]
            for off in (-m["amp"], m["amp"]):
                d.line([p(a[0] + off, a[1]), p(b[0] + off, b[1])], fill=TRACK, width=1)
            d.line([p(*a), p(*b)], fill=MOVER, width=3)
    for j in board["jumps"]:
        a = p(j[0] - 27, j[1] - 5)
        b = p(j[0] + 27, j[1] + 5)
        d.rectangle([a, b], fill=PAD)
        for off in (-14, 0, 14):
            tip = p(j[0] + off, j[1] - 16)
            d.polygon(
                [tip, (tip[0] - 3, tip[1] + 5), (tip[0] + 3, tip[1] + 5)], fill=PAD
            )
    for k, t in enumerate(board["portals"]):
        col = PORTAL[k % 2]
        a = p(t[0], t[1])
        b = p(t[2], t[3])
        steps = int(math.dist(a, b) / 8)
        for i in range(0, steps, 2):
            u0, u1 = i / steps, min(1.0, (i + 1) / steps)
            d.line(
                [
                    (a[0] + (b[0] - a[0]) * u0, a[1] + (b[1] - a[1]) * u0),
                    (a[0] + (b[0] - a[0]) * u1, a[1] + (b[1] - a[1]) * u1),
                ],
                fill=col,
                width=1,
            )
        # One-way: the entry (a) is a ring, the exit (b) a ring with an arrow.
        rad = 13 * SCALE
        d.ellipse([a[0] - rad, a[1] - rad, a[0] + rad, a[1] + rad], outline=col, width=3)
        d.ellipse([b[0] - rad, b[1] - rad, b[0] + rad, b[1] + rad], outline=col, width=1)
        tip = (b[0], b[1] + rad + 6)
        d.line([b, tip], fill=col, width=1)
        d.polygon([tip, (tip[0] - 3, tip[1] - 4), (tip[0] + 3, tip[1] - 4)], fill=col)
        d.text((a[0] - 3, a[1] - 6), "AB"[k % 2], fill=col, font=f_small)


def main():
    boards = json.load(open(sys.argv[1]))["boards"]
    stats = {s["id"]: s for s in json.load(open(sys.argv[2]))}
    families = []
    by_family = {}
    for b in boards:
        if b.get("mirror"):
            continue
        fam = b.get("family", "")
        if fam not in by_family:
            families.append(fam)
            by_family[fam] = []
        by_family[fam].append(b)
    rows = max(len(v) for v in by_family.values())
    img = Image.new("RGB", (CELL_W * len(families) + 12, CELL_H * rows + 12), BG)
    f_small = font(10)
    f_title = font(12)
    for ci, fam in enumerate(families):
        for ri, b in enumerate(by_family[fam]):
            draw_board(
                img, 6 + ci * CELL_W, 6 + ri * CELL_H, b, stats.get(b["id"]), f_small, f_title
            )
    img.save(sys.argv[3])
    print("wrote %s (%d boards)" % (sys.argv[3], sum(len(v) for v in by_family.values())))


if __name__ == "__main__":
    main()
