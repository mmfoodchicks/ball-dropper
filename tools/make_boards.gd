extends SceneTree
## Builds the Sieve's fixed boards (docs/SIEVE_PLAN.md, section 2):
##
##     godot --headless --path . --script res://tools/make_boards.gd -- \
##         --families=classic,lanes [--per=5] [--tries=80] --parts=DIR
##     godot --headless --path . --script res://tools/make_boards.gd -- \
##         --merge=DIR [--out=res://src/dropper/boards.json] [--drop=ID,ID]
##
## The first form shapes candidate boards for each family from fixed seeds
## and keeps `per` that pass every check, each with its mirror, in
## DIR/<family>.json (families can build in parallel processes). The second
## merges the parts into the game's board file and DIR/stats.json (for the
## contact sheet, tools/board_sheet.py).
##
## Boards are route maps of bars (the owner: "most of the obstacles should
## be bars that lead somewhere with the player being able to pick their own
## path"): an open top field with moving gates, then two or three levels of
## lanes under hoppers, each lane with one gate slot, joined by peaks,
## deflectors and moving bars; few pegs.
##
## A board is kept only if it passes:
## - the geometry rules (Fable): fixed bars at least 20 degrees from flat;
##   solid parts at least 14 px apart surface to surface, unless two bars
##   join, and then never in a cup (both rising from the joint) or a sharp
##   wedge; a bar joins a wall only at its high end; parts clear of the
##   walls, the drop zone, gate slots, jump pads and portals; every moving
##   part's whole sweep keeps the same clearance;
## - the simulation check, with the game's own physics and no anti-stuck
##   help: 12 aims x 17 balls all drain within 12 s, and again under Heavy
##   Balls, Rubber Balls and Magnet Gates; every slot is reached by 5% of
##   some aim's balls and from at least two aims; every pad and portal is
##   used and a pad's throw meets a gate; every lane gate sees 15-70% of
##   all balls (a moving gate at least 5%; a level of one lane is exempt);
##   aim matters; the stream is quick; and a rough estimate of the best
##   aim's payout over sample gate rolls stays under --best (a sanity cap:
##   it tracks tests/payouts.gd only loosely).
##
## Then tests/payouts.gd measures every board at best and random aim, and
## any base whose best-aim median is over x4.5 (BOARD_OUTLIER) is left out
## at merge with --drop (Fable: no board a good player farms).

const BalanceS := preload("res://src/balance.gd")
const BoardGenS := preload("res://src/dropper/board_gen.gd")

const FAMILIES := [
	"ladder", "split", "merge", "crossfire", "loop", "gauntlet", "mixer", "drift", "lopsided"
]
const L := 16.0
const R := 464.0
const MID := 240.0
## Nothing solid above TOP_CLEAR (the drop zone) or below LOW.
const TOP_CLEAR := 185.0
const LOW := 796.0
## Free space between two solid parts, and between a part and a wall.
const GAP := 14.0
const PEG_R := 4.0
const HALF := 3.0
## Free space around a gate slot.
const SLOT_KEEP := 12.0
const AIMS := 12
const PER_AIM := 17
const VARIANT_PER_AIM := 5
## Physics variants the boards must also drain under.
const VARIANTS := {
	"heavy": {"g": 1875.0, "bounce": 0.7},
	"rubber": {"bounce": 1.35},
	"magnet": {"magnet": 280.0},
}

var rng := RandomNumberGenerator.new()
var args := {}
var min_spread := 0.25
var max_p95 := 8.0
var max_gates := 3.6
var max_best := 6.0


func _init() -> void:
	for raw: String in OS.get_cmdline_user_args():
		var parts := raw.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else "1"
	min_spread = float(args.get("spread", str(min_spread)))
	max_p95 = float(args.get("p95", str(max_p95)))
	max_gates = float(args.get("gates", str(max_gates)))
	max_best = float(args.get("best", str(max_best)))
	if args.has("merge"):
		_merge(str(args["merge"]), str(args.get("out", "res://src/dropper/boards.json")))
	elif args.has("parts"):
		var fams: PackedStringArray = str(args.get("families", ",".join(FAMILIES))).split(",")
		for fam in fams:
			_build_family(fam, int(args.get("per", "5")), int(args.get("tries", "80")))
	else:
		print("usage: see the header of tools/make_boards.gd")
	quit()


# ---------------------------------------------------------------- driver


func _build_family(fam: String, per: int, tries: int) -> void:
	var kept: Array = []
	var stats: Array = []
	var rejects := {}
	var attempt := 0
	var t0 := Time.get_ticks_msec()
	while stats.size() < per and attempt < tries:
		var seed_v := absi(hash(fam)) % 100000 + 7919 * attempt
		attempt += 1
		rng.seed = seed_v
		var c := _blank()
		call("_fam_" + fam, c)
		var why := _geometry(c)
		var base := "%s_%d" % [fam, stats.size() + 1]
		var def := _to_def(c, base, fam, "")
		var res := {}
		if why == "":
			res = _simulate(def)
			why = str(res["why"])
		var mir := {}
		if why == "":
			mir = _mirror(def)
			var res_m := _simulate(mir)
			if str(res_m["why"]) != "":
				why = "mirror: " + str(res_m["why"])
		if why != "":
			var key := why.split(" (")[0]
			rejects[key] = int(rejects.get(key, 0)) + 1
			if args.has("verbose"):
				print("  reject %s seed %d: %s" % [fam, seed_v, why])
			continue
		kept.append(def)
		kept.append(mir)
		res.erase("why")
		res["id"] = base
		res["seed"] = seed_v
		stats.append(res)
		print(
			(
				(
					"KEPT %s (seed %d): slots %d pegs %d rails %d pads %d portals %d"
					+ " spread %.2f p95 %.1fs best ~x%.2f"
				)
				% [
					base,
					seed_v,
					def["slots"].size(),
					def["pegs"].size(),
					def["rails"].size(),
					def["jumps"].size(),
					def["portals"].size(),
					res["spread"],
					res["p95"],
					res["best_est"],
				]
			)
		)
	print(
		(
			"FAMILY %s: kept %d in %d tries (%.0fs); rejects %s"
			% [fam, stats.size(), attempt, (Time.get_ticks_msec() - t0) / 1000.0, rejects]
		)
	)
	var dir := str(args["parts"])
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(fam + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"family": fam, "boards": kept, "stats": stats}))
	f.close()


func _merge(dir: String, out_path: String) -> void:
	var boards: Array = []
	var stats: Array = []
	var drop: PackedStringArray = str(args.get("drop", "")).split(",", false)
	for fam: String in FAMILIES:
		var path := dir.path_join(fam + ".json")
		if not FileAccess.file_exists(path):
			print("merge: no part for %s" % fam)
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		for b: Dictionary in data["boards"]:
			var base := str(b["mirror"]) if str(b["mirror"]) != "" else str(b["id"])
			if not drop.has(base):
				boards.append(b)
		for st: Dictionary in data["stats"]:
			if not drop.has(str(st["id"])):
				stats.append(st)
	var lines: PackedStringArray = []
	for b: Dictionary in boards:
		lines.append(JSON.stringify(_ints(b)))
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string('{"boards": [\n' + ",\n".join(lines) + "\n]}\n")
	f.close()
	var s := FileAccess.open(dir.path_join("stats.json"), FileAccess.WRITE)
	s.store_string(JSON.stringify(stats))
	s.close()
	print("merged %d boards (%d bases) into %s" % [boards.size(), stats.size(), out_path])


func _ints(v: Variant) -> Variant:
	## JSON numbers come back as floats; write whole numbers as ints.
	if v is float and is_equal_approx(v, round(v)):
		return int(v)
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(_ints(x))
		return out
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ints(v[k])
		return d
	return v


# ---------------------------------------------------------------- candidates


func _blank() -> Dictionary:
	return {"pegs": [], "rails": [], "jumps": [], "portals": [], "slots": [], "movers": []}


func _rf(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func _to_def(c: Dictionary, id: String, fam: String, mirror: String) -> Dictionary:
	var pegs: Array = []
	for p: Vector3 in c["pegs"]:
		pegs.append([int(p.x), int(p.y)] if p.z <= PEG_R else [int(p.x), int(p.y), int(p.z)])
	var rails: Array = []
	for r: Array in c["rails"]:
		rails.append([int(r[0].x), int(r[0].y), int(r[1].x), int(r[1].y)])
	var jumps: Array = []
	for j: Vector2 in c["jumps"]:
		jumps.append([int(j.x), int(j.y)])
	var portals: Array = []
	for t: Array in c["portals"]:
		portals.append([int(t[0].x), int(t[0].y), int(t[1].x), int(t[1].y)])
	var slots: Array = []
	var tiers: Array = []
	for sl: Dictionary in c["slots"]:
		tiers.append(int(sl["tier"]))
		var p: Vector2 = sl["p"]
		var row: Array = [int(p.x), int(p.y), int(sl["w"])]
		if sl["amp"] > 0.0:
			row.append_array(
				[int(sl["amp"]), snappedf(sl["period"], 0.01), snappedf(sl["phase"], 0.01)]
			)
		slots.append(row)
	var movers: Array = []
	for m: Dictionary in c["movers"]:
		var out := {"kind": m["kind"]}
		for key in ["a", "b", "c"]:
			if m.has(key):
				out[key] = [int(m[key].x), int(m[key].y)]
		for key in ["amp", "len", "r"]:
			if m.has(key):
				out[key] = int(m[key])
		for key in ["period", "phase", "speed"]:
			if m.has(key):
				out[key] = snappedf(m[key], 0.01)
		movers.append(out)
	return {
		"id": id,
		"family": fam,
		"mirror": mirror,
		"pegs": pegs,
		"rails": rails,
		"jumps": jumps,
		"portals": portals,
		"slots": slots,
		"tiers": tiers,
		"movers": movers,
	}


func _mirror(def: Dictionary) -> Dictionary:
	## Left for right: x -> L + R - x, and motions run the other way.
	## Counts as the same board in a run.
	var m := def.duplicate(true)
	m["id"] = str(def["id"]) + "m"
	m["mirror"] = def["id"]
	var flip := int(L + R)
	for key in ["pegs", "jumps"]:
		for p: Array in m[key]:
			p[0] = flip - int(p[0])
	for key in ["rails", "portals"]:
		for p: Array in m[key]:
			p[0] = flip - int(p[0])
			p[2] = flip - int(p[2])
	for sl: Array in m["slots"]:
		sl[0] = flip - int(sl[0])
		if sl.size() >= 6:
			sl[5] = snappedf(fposmod(float(sl[5]) + PI, TAU), 0.01)
	for mv: Dictionary in m["movers"]:
		for key in ["a", "b", "c"]:
			if mv.has(key):
				mv[key][0] = flip - int(mv[key][0])
		if mv["kind"] == "spin":
			mv["phase"] = snappedf(fposmod(PI - float(mv["phase"]), TAU), 0.01)
			mv["speed"] = -float(mv["speed"])
		else:
			mv["phase"] = snappedf(fposmod(float(mv["phase"]) + PI, TAU), 0.01)
	return m


# ---------------------------------------------------------------- geometry


func _pt_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(BoardGenS.closest_point_on_segment(p, a, b))


func _seg_seg(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	return minf(minf(_pt_seg(a, c, d), _pt_seg(b, c, d)), minf(_pt_seg(c, a, b), _pt_seg(d, a, b)))


func _pt_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return sqrt(dx * dx + dy * dy)


func _seg_rect(a: Vector2, b: Vector2, r: Rect2) -> float:
	if r.has_point(a) or r.has_point(b):
		return 0.0
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var best := INF
	for i in 4:
		best = minf(best, _seg_seg(a, b, c[i], c[(i + 1) % 4]))
	return best


func _slot_sweep(sl: Dictionary) -> Rect2:
	## Everywhere the slot's gate can be: a moving gate sweeps sideways.
	var p: Vector2 = sl["p"]
	var w: float = sl["w"]
	var amp: float = sl["amp"]
	return Rect2(p.x - w * 0.5 - amp, p.y - BoardGenS.GATE_H * 0.5, w + 2.0 * amp, BoardGenS.GATE_H)


func _jump_rect(j: Vector2) -> Rect2:
	return Rect2(
		j.x - BoardGenS.JUMP_W * 0.5,
		j.y - BoardGenS.JUMP_H * 0.5,
		BoardGenS.JUMP_W,
		BoardGenS.JUMP_H
	)


func _keeps(c: Dictionary) -> Array:
	## Where no fixed part may be: above and below gate slots (a lane's own
	## walls may run beside its gate), above pads (so a throw has room) and
	## around portals and their exits.
	var out: Array = []
	for sl: Dictionary in c["slots"]:
		out.append(_slot_sweep(sl).grow_individual(2.0, SLOT_KEEP, 2.0, SLOT_KEEP))
	for j: Vector2 in c["jumps"]:
		out.append(Rect2(j.x - 32.0, j.y - 72.0, 64.0, 86.0))
	for t: Array in c["portals"]:
		for p: Vector2 in t:
			out.append(Rect2(p.x - 30.0, p.y - 30.0, 60.0, 76.0))
	return out


func _peg_ok(c: Dictionary, p: Vector2, r: float) -> bool:
	if p.x - r < L + GAP or p.x + r > R - GAP or p.y < TOP_CLEAR or p.y > LOW:
		return false
	for q: Vector3 in c["pegs"]:
		if p.distance_to(Vector2(q.x, q.y)) < r + q.z + GAP:
			return false
	for rail: Array in c["rails"]:
		if _pt_seg(p, rail[0], rail[1]) < r + HALF + GAP:
			return false
	for k: Rect2 in _keeps(c):
		if _pt_rect(p, k) < r:
			return false
	for m: Dictionary in c["movers"]:
		for sh: Array in _mover_shapes(m):
			if _shape_pt(sh, p, r) < GAP:
				return false
	return true


func _add_peg(c: Dictionary, p: Vector2, r := PEG_R) -> bool:
	p = p.round()
	if not _peg_ok(c, p, r):
		return false
	c["pegs"].append(Vector3(p.x, p.y, roundf(r)))
	return true


func _join_ok(a: Vector2, b: Vector2, o: Array) -> String:
	## Two bars sharing an end: fine as a peak or a bend, never a cup (both
	## rising from the joint) or a wedge sharper than 60 degrees. Returns ""
	## when they do not share an end.
	var joint := Vector2.INF
	for p: Vector2 in [a, b]:
		for q: Vector2 in o:
			if p == q:
				joint = p
	if joint == Vector2.INF:
		return "-"
	var mine: Vector2 = b if a == joint else a
	var theirs: Vector2 = o[1] if o[0] == joint else o[0]
	if mine.y < joint.y and theirs.y < joint.y:
		return "rail cup"
	if absf(rad_to_deg((mine - joint).angle_to(theirs - joint))) < 60.0:
		return "sharp join"
	return ""


func _rail_ok(c: Dictionary, a: Vector2, b: Vector2) -> String:
	if a.distance_to(b) < 16.0:
		return "short rail"
	var d := b - a
	if rad_to_deg(atan2(absf(d.y), absf(d.x))) < 20.0:
		return "flat rail"
	var high := a if a.y <= b.y else b
	for p: Vector2 in [a, b]:
		if p.y < TOP_CLEAR or p.y > LOW:
			return "rail out of bounds"
		var on_wall := is_equal_approx(p.x, L) or is_equal_approx(p.x, R)
		if on_wall:
			# Joined to a wall only at its high end: no cup at the joint.
			if p != high:
				return "rail cup at wall"
		elif p.x - HALF < L + GAP or p.x + HALF > R - GAP:
			return "rail near wall"
	for rail: Array in c["rails"]:
		var join := _join_ok(a, b, rail)
		if join == "-":
			if _seg_seg(a, b, rail[0], rail[1]) < 2.0 * HALF + GAP:
				return "rails too close"
		elif join != "":
			return join
	for q: Vector3 in c["pegs"]:
		if _pt_seg(Vector2(q.x, q.y), a, b) < q.z + HALF + GAP:
			return "rail near peg"
	for k: Rect2 in _keeps(c):
		if _seg_rect(a, b, k) < HALF:
			return "rail in keep-out"
	for m: Dictionary in c["movers"]:
		for sh: Array in _mover_shapes(m):
			if _shape_seg(sh, a, b) < GAP:
				return "rail near mover"
	return ""


func _add_rail(c: Dictionary, a: Vector2, b: Vector2) -> bool:
	a = a.round()
	b = b.round()
	if _rail_ok(c, a, b) != "":
		return false
	c["rails"].append([a, b])
	return true


func _clear_of_solids(c: Dictionary, keep: Rect2) -> bool:
	for q: Vector3 in c["pegs"]:
		if _pt_rect(Vector2(q.x, q.y), keep) < q.z:
			return false
	for rail: Array in c["rails"]:
		if _seg_rect(rail[0], rail[1], keep) < HALF:
			return false
	for m: Dictionary in c["movers"]:
		for sh: Array in _mover_shapes(m):
			if _shape_rect(sh, keep) < 0.0:
				return false
	return true


func _add_slot(c: Dictionary, p: Vector2, w: float, amp: float, tier: int) -> bool:
	## A gate slot; `amp` > 0 makes it a moving gate sliding side to side.
	## `tier` is its level (0: the top field), for placing gates by level.
	p = p.round()
	var sl := {
		"p": p, "w": roundf(w), "amp": roundf(amp), "period": 0.0, "phase": 0.0, "tier": tier
	}
	if amp > 0.0:
		sl["period"] = _rf(2.6, 4.2)
		sl["phase"] = _rf(0.0, TAU)
	var rect := _slot_sweep(sl)
	if rect.position.x < L + 6.0 or rect.end.x > R - 6.0 or p.y < 195.0 or p.y > 770.0:
		return false
	if c["slots"].size() >= 12:
		return false
	for o: Dictionary in c["slots"]:
		if rect.grow(14.0).intersects(_slot_sweep(o)):
			return false
	for j: Vector2 in c["jumps"]:
		if rect.grow(8.0).intersects(_jump_rect(j)):
			return false
	for t: Array in c["portals"]:
		for q: Vector2 in t:
			if _pt_rect(q, rect) < BoardGenS.PORTAL_R + 8.0:
				return false
	if not _clear_of_solids(c, rect.grow_individual(2.0, SLOT_KEEP, 2.0, SLOT_KEEP)):
		return false
	c["slots"].append(sl)
	return true


func _add_jump(c: Dictionary, j: Vector2) -> bool:
	j = j.round()
	var rect := _jump_rect(j)
	if rect.position.x < L + 8.0 or rect.end.x > R - 8.0 or j.y < 480.0 or j.y > 786.0:
		return false
	if c["jumps"].size() >= 2:
		return false
	for sl: Dictionary in c["slots"]:
		if rect.intersects(_slot_sweep(sl).grow(8.0)):
			return false
	for o: Vector2 in c["jumps"]:
		if rect.grow(20.0).intersects(_jump_rect(o)):
			return false
	for t: Array in c["portals"]:
		for p: Vector2 in t:
			if _pt_rect(p, rect) < BoardGenS.PORTAL_R + 10.0:
				return false
	if not _clear_of_solids(c, Rect2(j.x - 32.0, j.y - 72.0, 64.0, 86.0)):
		return false
	c["jumps"].append(j)
	return true


func _add_portal(c: Dictionary, a: Vector2, b: Vector2) -> bool:
	a = a.round()
	b = b.round()
	if c["portals"].size() >= 2 or a.distance_to(b) < 140.0:
		return false
	var margin := BoardGenS.PORTAL_R + 12.0
	for p: Vector2 in [a, b]:
		if p.x < L + margin or p.x > R - margin or p.y < TOP_CLEAR + 15.0 or p.y > 770.0:
			return false
		for sl: Dictionary in c["slots"]:
			if _pt_rect(p, _slot_sweep(sl)) < BoardGenS.PORTAL_R + 8.0:
				return false
		for j: Vector2 in c["jumps"]:
			if _pt_rect(p, _jump_rect(j)) < BoardGenS.PORTAL_R + 10.0:
				return false
		for t: Array in c["portals"]:
			for o: Vector2 in t:
				if p.distance_to(o) < 70.0:
					return false
		if not _clear_of_solids(c, Rect2(p.x - 30.0, p.y - 30.0, 60.0, 76.0)):
			return false
	c["portals"].append([a, b])
	return true


# ---------------------------------------------------------------- movers


func _mover_shapes(m: Dictionary) -> Array:
	## The mover sampled over its whole cycle: ["seg", a, b] or
	## ["circle", c, r] shapes (16 poses; a spinner sweeps a disc).
	var out: Array = []
	match str(m["kind"]):
		"spin":
			out.append(["circle", m["c"], float(m["len"]) + HALF])
		"bumper":
			for i in 17:
				var off: float = m["amp"] * (-1.0 + i / 8.0)
				out.append(["circle", m["c"] + Vector2(off, 0.0), float(m["r"])])
		_:
			for i in 17:
				var off: float = m["amp"] * (-1.0 + i / 8.0)
				out.append(["seg", m["a"] + Vector2(off, 0.0), m["b"] + Vector2(off, 0.0)])
	return out


func _shape_rect(sh: Array, r: Rect2) -> float:
	## Free space between a mover shape and a rectangle (negative: overlap).
	if sh[0] == "seg":
		return _seg_rect(sh[1], sh[2], r) - HALF
	return _pt_rect(sh[1], r) - float(sh[2])


func _shape_seg(sh: Array, a: Vector2, b: Vector2) -> float:
	## Free space between a mover shape and a fixed bar's surface.
	if sh[0] == "seg":
		return _seg_seg(sh[1], sh[2], a, b) - 2.0 * HALF
	return _pt_seg(sh[1], a, b) - float(sh[2]) - HALF


func _shape_pt(sh: Array, p: Vector2, r: float) -> float:
	if sh[0] == "seg":
		return _pt_seg(p, sh[1], sh[2]) - HALF - r
	return p.distance_to(sh[1]) - float(sh[2]) - r


func _shape_shape(s1: Array, s2: Array) -> float:
	if s1[0] == "seg" and s2[0] == "seg":
		return _seg_seg(s1[1], s1[2], s2[1], s2[2]) - 2.0 * HALF
	if s1[0] == "seg":
		return _shape_pt(s1, s2[1], float(s2[2]))
	return _shape_pt(s2, s1[1], float(s1[2]))


func _mover_ok(c: Dictionary, m: Dictionary) -> String:
	## A mover's whole sweep keeps GAP from every other part and the walls
	## (Fable: nothing can pinch a ball), stays off slots, pads and portals,
	## and moves no faster than 200 px/s.
	var top_speed := 0.0
	if m["kind"] == "spin":
		top_speed = absf(m["speed"]) * float(m["len"])
	else:
		top_speed = float(m["amp"]) * TAU / float(m["period"])
	if top_speed > 200.0:
		return "mover too fast"
	if m["kind"] == "slide":
		var d: Vector2 = m["b"] - m["a"]
		if rad_to_deg(atan2(absf(d.y), absf(d.x))) < 20.0:
			return "flat slide bar"
	var shapes := _mover_shapes(m)
	var keeps := _keeps(c)
	for sh: Array in shapes:
		var box: Rect2
		if sh[0] == "seg":
			box = Rect2(sh[1], Vector2.ZERO).expand(sh[2]).grow(HALF)
		else:
			box = Rect2(sh[1], Vector2.ZERO).grow(float(sh[2]))
		if box.position.x < L + GAP or box.end.x > R - GAP:
			return "mover near wall"
		if box.position.y < TOP_CLEAR or box.end.y > LOW:
			return "mover out of bounds"
		for rail: Array in c["rails"]:
			if _shape_seg(sh, rail[0], rail[1]) < GAP:
				return "mover near rail"
		for q: Vector3 in c["pegs"]:
			if _shape_pt(sh, Vector2(q.x, q.y), q.z) < GAP:
				return "mover near peg"
		for k: Rect2 in keeps:
			if _shape_rect(sh, k) < 0.0:
				return "mover in keep-out"
		for o: Dictionary in c["movers"]:
			for sh2: Array in _mover_shapes(o):
				if _shape_shape(sh, sh2) < GAP:
					return "movers too close"
	return ""


func _add_mover(c: Dictionary, m: Dictionary) -> bool:
	for key in ["a", "b", "c"]:
		if m.has(key):
			m[key] = (m[key] as Vector2).round()
	for key in ["amp", "len", "r"]:
		if m.has(key):
			m[key] = roundf(m[key])
	if not m.has("phase"):
		m["phase"] = _rf(0.0, TAU)
	if _mover_ok(c, m) != "":
		return false
	c["movers"].append(m)
	return true


func _geometry(c: Dictionary) -> String:
	## The final check on a finished candidate (the add functions enforce the
	## same rules as parts go in; this guards against order mistakes).
	if c.has("bad"):
		return str(c["bad"])
	var n: int = c["slots"].size()
	if n < 6 or n > 12:
		return "slots %d" % n
	var rails: Array = c["rails"]
	var pegs: Array = c["pegs"]
	var movers: Array = c["movers"]
	c["rails"] = []
	c["pegs"] = []
	c["movers"] = []
	var why := ""
	for rail: Array in rails:
		why = _rail_ok(c, rail[0], rail[1])
		if why != "":
			break
		c["rails"].append(rail)
	if why == "":
		for q: Vector3 in pegs:
			if not _peg_ok(c, Vector2(q.x, q.y), q.z):
				why = "peg rule"
				break
			c["pegs"].append(q)
	if why == "":
		for m: Dictionary in movers:
			why = _mover_ok(c, m)
			if why != "":
				break
			c["movers"].append(m)
	c["rails"] = rails
	c["pegs"] = pegs
	c["movers"] = movers
	return why


# ---------------------------------------------------------------- simulation


func _simulate(def: Dictionary) -> Dictionary:
	var board := BoardGenS.build(def)
	var prng := RandomNumberGenerator.new()
	prng.seed = 4242
	var n_slots: int = board["slots"].size()
	var n_jumps: int = board["jumps"].size()
	var n_ports: int = board["portals"].size()
	var counts: Array = []
	var times: Array = []
	var pad_hits: Array = []
	pad_hits.resize(n_jumps)
	pad_hits.fill(0)
	var port_hits: Array = []
	port_hits.resize(n_ports)
	port_hits.fill(0)
	var thrown := 0
	var thrown_gate := 0
	var traces: Array = []
	board["phys"] = {}
	for ai in AIMS:
		var x := 40.0 + 400.0 * ai / (AIMS - 1)
		var row: Array = []
		row.resize(n_slots)
		row.fill(0)
		var runs: Array = []
		for k in PER_AIM:
			var r := BoardGenS.phantom_run(board, x, prng, 12.0)
			if r["end"] != "exit":
				return {"why": "%s (aim %d)" % [r["end"], int(x)]}
			runs.append(r["passed"])
			times.append(r["t"])
			var uniq := {}
			var after_throw := false
			var gate_after := false
			for idx: int in r["passed"]:
				if idx < 0:
					after_throw = true
					continue
				uniq[idx] = true
				gate_after = gate_after or after_throw
			for idx: int in uniq:
				row[idx] += 1
			for j in n_jumps:
				if int(r["pad_mask"]) & (1 << j):
					pad_hits[j] += 1
			for t in n_ports:
				if int(r["port_mask"]) & (1 << t):
					port_hits[t] += 1
			if int(r["pads"]) > 0:
				thrown += 1
				thrown_gate += int(gate_after)
		counts.append(row)
		traces.append(runs)
	for vname: String in VARIANTS:
		board["phys"] = VARIANTS[vname]
		for ai in AIMS:
			var x := 40.0 + 400.0 * ai / (AIMS - 1)
			for k in VARIANT_PER_AIM:
				var r := BoardGenS.phantom_run(board, x, prng, 12.0)
				if r["end"] != "exit":
					return {"why": "%s %s (aim %d)" % [vname, r["end"], int(x)]}
	board["phys"] = {}
	var total := AIMS * PER_AIM
	var tiers: Array = def["tiers"]
	var share: Array = []
	var spread := 0.0
	for s in n_slots:
		var best := 0.0
		var worst := 1.0
		var aims_hit := 0
		var sum := 0
		for ai in AIMS:
			var f: float = counts[ai][s] / float(PER_AIM)
			best = maxf(best, f)
			worst = minf(worst, f)
			aims_hit += int(counts[ai][s] > 0)
			sum += counts[ai][s]
		if best < 0.05:
			return {"why": "slot unreached (slot %d)" % s}
		if aims_hit < 2:
			return {"why": "slot from one aim (slot %d)" % s}
		# No near-dead gate (a lane gate needs 15%, Fable: a level's only
		# multiplier there would be wasted), and no gate that decides every
		# ball, except a level of one lane.
		var overall := sum / float(total)
		var floor_share := 0.15 if int(tiers[s]) > 0 else 0.05
		if overall < floor_share:
			return {"why": "slot rarely used (slot %d, %.0f%%)" % [s, overall * 100.0]}
		if overall > 0.7 and tiers.count(tiers[s]) > 1:
			return {"why": "slot takes most balls (slot %d, %.0f%%)" % [s, overall * 100.0]}
		spread += best - worst
		share.append(snappedf(overall, 0.001))
	spread /= n_slots
	# Gates a ball meets on average: more stacks multipliers into outsized
	# payouts (the payout test found boards above 2.3 paying x5-x6).
	var per_ball := 0.0
	for f: float in share:
		per_ball += f
	if per_ball > max_gates:
		return {"why": "too many gates per ball (%.2f)" % per_ball}
	for j in n_jumps:
		if pad_hits[j] < total * 0.01:
			return {"why": "pad unused (pad %d)" % j}
	for t in n_ports:
		if port_hits[t] < total * 0.01:
			return {"why": "portal unused (pair %d)" % t}
	if thrown > 0 and thrown_gate < thrown * 0.25:
		return {"why": "pad throws miss gates (%d/%d)" % [thrown_gate, thrown]}
	if spread < min_spread:
		return {"why": "aim barely matters (%.2f)" % spread}
	times.sort()
	var p95: float = times[int(times.size() * 0.95)]
	if p95 > max_p95:
		return {"why": "slow stream (%.1fs)" % p95}
	var pads_rate: Array = []
	for j in n_jumps:
		pads_rate.append(snappedf(pad_hits[j] / float(total), 0.001))
	var ports_rate: Array = []
	for t in n_ports:
		ports_rate.append(snappedf(port_hits[t] / float(total), 0.001))
	var best_est := _best_estimate(board, traces)
	if best_est > max_best:
		return {"why": "best aim too rich (x%.2f)" % best_est}
	return {
		"best_est": snappedf(best_est, 0.01),
		"why": "",
		"spread": snappedf(spread, 0.001),
		"gates": snappedf(per_ball, 0.01),
		"p95": snappedf(p95, 0.01),
		"share": share,
		"pads": pads_rate,
		"portals": ports_rate,
	}


func _best_estimate(board: Dictionary, traces: Array) -> float:
	## A rough stand-in for tests/payouts.gd at best aim: over 24 sample gate
	## rolls, the best aim's mean payout along the phantom paths; returns the
	## median. A pad's throw lets multipliers count again, as in the game.
	var bests: Array = []
	var grng := RandomNumberGenerator.new()
	for g in 24:
		grng.seed = 9100 + g
		BoardGenS.place_gates(grng, board, {"sieve": 1, "area": 1})
		var by_slot := {}
		for gate: Dictionary in board["gates"]:
			by_slot[int(gate["slot"])] = gate
		var best := 0.0
		for runs: Array in traces:
			var total := 0.0
			for passed: Array in runs:
				var v := 1.0
				var used_mult := {}
				var used := {}
				for idx: int in passed:
					if idx < 0:
						used_mult = {}
						continue
					var gate: Dictionary = by_slot.get(idx, {})
					if gate.is_empty():
						continue
					if gate["type"] == "mult":
						if not used_mult.has(idx):
							used_mult[idx] = true
							v *= float(gate["value"])
					elif not used.has(idx):
						used[idx] = true
						v = v + 0.1 if gate["type"] == "add" else v * 0.95
				total += v
			best = maxf(best, total / runs.size())
		bests.append(best)
	bests.sort()
	return bests[bests.size() / 2]


# ---------------------------------------------------------------- building blocks


func _shuffled(arr: Array) -> Array:
	## A shuffled copy, from the seeded generator (boards rebuild exactly).
	var out := arr.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


func _xs(k: int, jitter := 8.0) -> Array:
	## Cell edges for k lanes across the board, interior edges jittered.
	var xs: Array = [L]
	for i in range(1, k):
		xs.append(roundf(L + (R - L) * i / k + _rf(-jitter, jitter)))
	xs.append(R)
	return xs


func _level(c: Dictionary, xs: Array, y_top: float, last: bool, tier: int, extra := 0.0) -> Array:
	## One level of lanes: a hopper over each cell (two hoppers meet in a
	## peak at an interior edge, and the outer ones lean on the walls), then
	## a lane with straight walls and one gate slot spanning it. The last
	## level's lanes run down to the bottom. Returns the lanes.
	var lanes: Array = []
	# `extra` makes the lanes longer, the gate sitting lower in them.
	var off := _rf(28.0, 40.0) + extra * 0.5
	var lowest := 0.0
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		var cw := x1 - x0
		# Hopper sides at least 18 px wide: an outer lane's wall keeps its
		# gap from the board's wall, and two hoppers never meet in a wedge.
		var hw := minf(52.0, minf(cw * 0.36, cw * 0.5 - 18.0))
		if hw < 34.0:
			c["bad"] = "narrow cell"
		var depth := clampf((cw * 0.5 - hw) * tan(deg_to_rad(38.0)), 16.0, 110.0)
		var lane := {
			"x0": x0,
			"x1": x1,
			"cx": roundf((x0 + x1) * 0.5),
			"hw": roundf(hw),
			"y_top": y_top,
			"y_m": roundf(y_top + depth),
			"slot_y": roundf(y_top + depth + off + _rf(-3.0, 3.0)),
		}
		lowest = maxf(lowest, lane["slot_y"])
		lanes.append(lane)
	var y_bot := LOW
	if not last:
		y_bot = roundf(lowest + BoardGenS.GATE_H * 0.5 + SLOT_KEEP + _rf(14.0, 30.0) + extra * 0.5)
	for lane: Dictionary in lanes:
		lane["y_bot"] = y_bot
		var cx: float = lane["cx"]
		var hw: float = lane["hw"]
		var y_m: float = lane["y_m"]
		var ml := Vector2(cx - hw, y_m)
		var mr := Vector2(cx + hw, y_m)
		var ok := _add_rail(c, Vector2(lane["x0"], y_top), ml)
		ok = _add_rail(c, Vector2(lane["x1"], y_top), mr) and ok
		ok = _add_rail(c, ml, Vector2(ml.x, y_bot)) and ok
		ok = _add_rail(c, mr, Vector2(mr.x, y_bot)) and ok
		ok = _add_slot(c, Vector2(cx, lane["slot_y"]), 2.0 * hw - 14.0, 0.0, tier) and ok
		if not ok:
			c["bad"] = "level parts"
	return lanes


func _top_gates(c: Dictionary, rows: int) -> float:
	## Moving gates just under the pour line, to chase or to dodge. Returns
	## the lowest y the field below may start at.
	var y := 205.0
	for r in rows:
		var amp := _rf(62.0, 100.0)
		var x := clampf(MID + _rf(-50.0, 50.0), L + 40.0 + amp, R - 40.0 - amp)
		if not _add_slot(c, Vector2(x, y + _rf(-3.0, 3.0)), BoardGenS.GATE_W, amp, 0):
			c["bad"] = "moving gate"
		y += _rf(58.0, 64.0)
	return y - 40.0 + SLOT_KEEP + 12.0


func _deflect(c: Dictionary, lane: Dictionary, dir: float) -> bool:
	## The lane's wall bends under it: its stream slides off to one side.
	var cx: float = lane["cx"]
	var hw: float = lane["hw"]
	var start := Vector2(cx - dir * hw, lane["y_bot"])
	var run := 2.0 * hw + _rf(10.0, 26.0)
	var end := start + Vector2(dir * run, run * tan(deg_to_rad(_rf(24.0, 32.0))))
	return _add_rail(c, start, end)


func _ramp(c: Dictionary, lane: Dictionary, dir: float) -> bool:
	## A long bar from under a lane's exit carrying its stream, and any it
	## catches on the way, across the board. Unused for now: on a lane
	## board a long ramp also catches the lanes it passes under and starves
	## the lane below its start (no family passed the share checks with it).
	var cx: float = lane["cx"]
	var hw: float = lane["hw"]
	var start := Vector2(cx - dir * hw, lane["y_bot"])
	var end_x := clampf(start.x + dir * _rf(170.0, 240.0), L + 34.0, R - 34.0)
	var run := absf(end_x - start.x)
	if run < 130.0:
		return false
	var end := start + Vector2(dir * run, run * tan(deg_to_rad(_rf(21.0, 25.0))))
	return _add_rail(c, start, end)


func _splitter(c: Dictionary, x: float, y: float) -> bool:
	## A free-standing peak that splits a stream in two.
	var s := _rf(22.0, 30.0)
	var drop := s * tan(deg_to_rad(_rf(36.0, 44.0)))
	var apex := Vector2(x, y)
	if not _add_rail(c, apex, apex + Vector2(-s, drop)):
		return false
	if not _add_rail(c, apex, apex + Vector2(s, drop)):
		c["rails"].pop_back()
		return false
	return true


func _slide(c: Dictionary, p: Vector2, dir: float) -> bool:
	## A slanted bar sliding side to side: when it is under a stream it
	## sends the stream its way, when it is away the stream drops straight.
	var half := _rf(22.0, 30.0)
	var ang := deg_to_rad(_rf(24.0, 32.0))
	var d := Vector2(cos(ang) * dir, sin(ang)) * half
	var amp := _rf(34.0, 56.0)
	var m := {
		"kind": "slide",
		"a": p - d,
		"b": p + d,
		"amp": amp,
		"period": maxf(_rf(2.4, 3.6), amp * TAU / 170.0),
	}
	return _add_mover(c, m)


func _spinner(c: Dictionary, p: Vector2) -> bool:
	var arm := _rf(22.0, 32.0)
	var speed := _rf(1.6, minf(3.2, 170.0 / arm))
	var m := {
		"kind": "spin",
		"c": p,
		"len": arm,
		"speed": speed if rng.randf() < 0.5 else -speed,
	}
	return _add_mover(c, m)


func _bumper(c: Dictionary, p: Vector2, amp_max := 100.0) -> bool:
	var amp := _rf(40.0, amp_max)
	var m := {
		"kind": "bumper",
		"c": p,
		"r": _rf(11.0, 14.0),
		"amp": amp,
		"period": maxf(_rf(2.4, 4.0), amp * TAU / 170.0),
	}
	return _add_mover(c, m)


func _top_extra(c: Dictionary, kind: String, y0: float, y1: float) -> bool:
	## One moving part (or a few pegs) in the open field above the lanes.
	for attempt in 12:
		var y := _rf(y0, y1)
		var ok := false
		match kind:
			"bumper":
				ok = _bumper(c, Vector2(MID + _rf(-70.0, 70.0), y))
			"spinner":
				ok = _spinner(c, Vector2(_rf(110.0, 370.0), y))
			"slide":
				ok = _slide(c, Vector2(_rf(130.0, 350.0), y), 1.0 if rng.randf() < 0.5 else -1.0)
			"pegs":
				var n := rng.randi_range(3, 5)
				var dx := _rf(52.0, 72.0)
				var x0 := MID - dx * (n - 1) * 0.5 + _rf(-20.0, 20.0)
				for i in n:
					ok = _add_peg(c, Vector2(x0 + dx * i, y + _rf(-3.0, 3.0))) or ok
		if ok:
			return true
	return false


func _transfer(c: Dictionary, kind: String, lane: Dictionary, gap: float) -> bool:
	## A part under one lane's exit, in the gap above the next level.
	var cx: float = lane["cx"]
	var y_bot: float = lane["y_bot"]
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	if cx < MID - 80.0:
		dir = 1.0
	elif cx > MID + 80.0:
		dir = -1.0
	for attempt in 8:
		var ok := false
		match kind:
			"deflect":
				ok = _deflect(c, lane, dir)
			"ramp":
				ok = _ramp(c, lane, dir)
			"splitter":
				ok = _splitter(c, cx + _rf(-10.0, 10.0), y_bot + _rf(24.0, 32.0))
			"slide":
				ok = _slide(c, Vector2(cx + _rf(-12.0, 12.0), y_bot + gap * _rf(0.42, 0.56)), dir)
			"spinner":
				ok = _spinner(c, Vector2(cx + _rf(-14.0, 14.0), y_bot + gap * _rf(0.4, 0.55)))
			"bumper":
				ok = _bumper(c, Vector2(cx + _rf(-10.0, 10.0), y_bot + gap * _rf(0.35, 0.5)), 70.0)
		if ok:
			return true
	return false


func _pad(c: Dictionary, lanes: Array) -> bool:
	## A jump pad low in a bottom lane, its gate above: a thrown ball goes
	## back up through the gate (a multiplier counts again).
	for lane: Dictionary in _shuffled(lanes):
		var y: float = lane["slot_y"] + _rf(100.0, 112.0)
		if y > 786.0 or _lane_used(c, lane):
			continue
		var jitter := clampf(float(lane["hw"]) - 36.0, 0.0, 6.0)
		if _add_jump(c, Vector2(float(lane["cx"]) + _rf(-jitter, jitter), y)):
			return true
	return false


func _lane_used(c: Dictionary, lane: Dictionary) -> bool:
	## A pad or portal already sits in this lane.
	var cx: float = lane["cx"]
	var hw: float = lane["hw"]
	for j: Vector2 in c["jumps"]:
		if absf(j.x - cx) < hw and j.y > lane["slot_y"]:
			return true
	for t: Array in c["portals"]:
		for p: Vector2 in t:
			if absf(p.x - cx) < hw and p.y > lane["slot_y"]:
				return true
	return false


func _loop(c: Dictionary, tops: Array, bottoms: Array) -> bool:
	## A teleport pair: in a bottom lane under its gate, and above a top
	## lane on the far side. A lucky ball goes round again for more gates.
	for low: Dictionary in _shuffled(bottoms):
		if _lane_used(c, low):
			continue
		var jit := clampf(float(low["hw"]) - 34.0, 0.0, 8.0)
		var a := Vector2(float(low["cx"]) + _rf(-jit, jit), float(low["slot_y"]) + _rf(56.0, 72.0))
		if a.y > 770.0:
			continue
		var far: Array = []
		for top: Dictionary in tops:
			if (float(top["cx"]) > MID) != (a.x > MID):
				far.append(top)
		if far.is_empty():
			far = tops
		var top: Dictionary = far[rng.randi_range(0, far.size() - 1)]
		var b := Vector2(float(top["cx"]) + _rf(-6.0, 6.0), float(top["y_top"]) - _rf(34.0, 44.0))
		if _add_portal(c, a, b):
			return true
	return false


func _depth_est(k: int) -> float:
	## Rough hopper depth of a level of k lanes (see _level).
	return float({1: 110.0, 2: 47.0, 3: 18.0}.get(k, 16.0))


func _route(c: Dictionary, spec: Dictionary) -> void:
	## A route board: moving gates and loose parts over two or three levels
	## of lanes, with parts in the gaps between levels. The levels spread
	## down the whole board (Fable: no empty bottom third): the last level
	## starts near y 570-600, and the slack goes to the open field, longer
	## lanes and wider gaps.
	var rows := int(spec.get("rows", 1))
	var y := _top_gates(c, rows)
	var extras: Array = spec.get("top", [])
	var top_h := float(spec.get("field", 0.0 if extras.is_empty() else 100.0))
	var ks: Array = spec["levels"]
	var n := ks.size()
	var gaps: Array = spec.get("gaps", [])
	var gap_min: Array = []
	for i in n - 1:
		gap_min.append(float(gaps[i]) if i < gaps.size() else _rf(52.0, 70.0))
	var last_top := _rf(570.0, 600.0) if int(ks[-1]) >= 2 else _rf(545.0, 565.0)
	var natural := y + top_h + 12.0
	for i in n - 1:
		natural += _depth_est(ks[i]) + 79.0 + float(gap_min[i])
	var slack := maxf(0.0, last_top - natural)
	var field_extra := slack * (0.3 if not extras.is_empty() or rows > 1 else 0.12)
	top_h += field_extra
	for kind: String in extras:
		if not _top_extra(c, kind, y + 36.0, y + top_h - 40.0):
			c["bad"] = "top " + kind
	y += top_h + _rf(6.0, 18.0)
	var share := (slack - field_extra) * 0.5 / maxf(1.0, n - 1.0)
	var levels: Array = []
	for i in n:
		var xs: Array = spec["xs"][i] if spec.has("xs") and spec["xs"][i] != null else _xs(ks[i])
		var last := i == n - 1
		var lanes := _level(c, xs, y, last, i + 1, 0.0 if last else share)
		levels.append(lanes)
		if not last:
			var y_bot := float(lanes[0]["y_bot"])
			var gap: float = gap_min[i] + share
			if i == n - 2:
				gap = maxf(gap_min[i], last_top - y_bot)
			y = y_bot + roundf(gap)
	var parts: Array = spec.get("transfer", [])
	for p: Array in parts:
		# [level index, kind, how many lanes]
		var lanes := _shuffled(levels[p[0]])
		var gap: float = levels[p[0] + 1][0]["y_top"] - float(lanes[0]["y_bot"])
		var placed := 0
		for lane: Dictionary in lanes:
			if placed >= int(p[2]):
				break
			if _transfer(c, p[1], lane, gap):
				placed += 1
		if placed == 0:
			c["bad"] = "transfer " + str(p[1])
	if rng.randf() < float(spec.get("pad", 0.0)):
		_pad(c, levels[-1])
		if rng.randf() < 0.1:
			_pad(c, levels[-1])
	if rng.randf() < float(spec.get("portal", 0.0)):
		if not _loop(c, levels[0], levels[-1]) and float(spec.get("portal", 0.0)) >= 1.0:
			c["bad"] = "loop"


func _fam_ladder(c: Dictionary) -> void:
	## Four lanes over three: each outer lane feeds one lane below, each
	## middle lane splits on a peak.
	_route(
		c,
		{
			"rows": 1,
			"levels": [4, 3],
			"gaps": [_rf(44.0, 70.0)],
			"pad": 0.4,
			"portal": 0.2,
		}
	)


func _fam_split(c: Dictionary) -> void:
	## Two lanes over three, the lower peaks right under the upper lanes:
	## each upper lane splits, the middle lane below takes from both.
	var a := roundf(_rf(122.0, 134.0))
	var b := roundf(_rf(346.0, 358.0))
	var top := [L, roundf(MID + _rf(-8.0, 8.0)), R]
	var low := [L, a, b, R]
	var extra := ["pegs"] if rng.randf() < 0.5 else []
	_route(
		c,
		{
			"rows": 1,
			"top": extra,
			"levels": [2, 3],
			"xs": [top, low],
			"gaps": [_rf(40.0, 60.0)],
			"pad": 0.4,
			"portal": 0.3,
		}
	)


func _fam_merge(c: Dictionary) -> void:
	## Four lanes over two, outer lanes bending inward, then everything
	## into one big final gate (Fable).
	_route(
		c,
		{
			"rows": 1,
			"levels": [4, 2, 1],
			"gaps": [_rf(70.0, 90.0), _rf(36.0, 48.0)],
			"transfer": [[0, "deflect", 2]],
			"pad": 0.0,
			"portal": 0.3,
		}
	)


func _fam_crossfire(c: Dictionary) -> void:
	## Three over three with bent lanes meeting in the middle, and a bumper
	## kicking across the open field.
	_route(
		c,
		{
			"rows": 1,
			"top": ["bumper"],
			"levels": [3, 3],
			"gaps": [_rf(84.0, 100.0)],
			"transfer": [[0, "deflect", 2]],
			"pad": 0.3,
			"portal": 0.2,
		}
	)


func _fam_loop(c: Dictionary) -> void:
	## A teleport loop from a bottom lane back to the top, and a pad.
	_route(
		c,
		{
			"rows": 1,
			"levels": [3 if rng.randf() < 0.5 else 4, 3],
			"field": 40.0,
			"gaps": [_rf(60.0, 80.0)],
			"transfer": [[0, "splitter", 1]] if rng.randf() < 0.5 else [],
			"pad": 0.5,
			"portal": 1.0,
		}
	)


func _fam_gauntlet(c: Dictionary) -> void:
	## Three levels with sliding bars between them: time the pour.
	_route(
		c,
		{
			"rows": 1,
			"levels": [3, 2, 3],
			"gaps": [_rf(78.0, 90.0), _rf(40.0, 56.0)],
			"transfer": [[0, "slide", 1]],
			"pad": 0.0,
			"portal": 0.0,
		}
	)


func _fam_mixer(c: Dictionary) -> void:
	## Spinners: one in the open field, one between the levels.
	_route(
		c,
		{
			"rows": 1 if rng.randf() < 0.6 else 0,
			"top": ["spinner"],
			"levels": [4, 3],
			"gaps": [_rf(84.0, 100.0)],
			"transfer": [[0, "spinner", 1]],
			"pad": 0.3,
			"portal": 0.2,
		}
	)


func _fam_drift(c: Dictionary) -> void:
	## Two moving gates and a drifting bumper over three lanes and a slide.
	_route(
		c,
		{
			"rows": 2,
			"top": ["bumper"] if rng.randf() < 0.5 else [],
			"levels": [3, 3],
			"gaps": [_rf(76.0, 92.0)],
			"transfer": [[0, "slide", 1]],
			"pad": 0.3,
			"portal": 0.2,
		}
	)


func _fam_lopsided(c: Dictionary) -> void:
	## Unequal lanes: two narrow lanes on one side, one wide lane on the
	## other that splits below.
	var top := [L, roundf(_rf(132.0, 146.0)), roundf(_rf(244.0, 258.0)), R]
	var low := [L, roundf(_rf(196.0, 214.0)), roundf(_rf(330.0, 344.0)), R]
	_route(
		c,
		{
			"rows": 1,
			"top": ["bumper"] if rng.randf() < 0.5 else [],
			"levels": [3, 3],
			"xs": [top, low],
			"gaps": [_rf(64.0, 84.0)],
			"transfer": [[0, "splitter", 1]],
			"pad": 0.4,
			"portal": 0.2,
		}
	)
