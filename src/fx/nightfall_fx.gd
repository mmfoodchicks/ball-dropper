extends RefCounted
## Drawing for the boss's fourth phase (src/combat/nightfall.gd has the
## rules, and nothing here changes them): the ring's line, the way out and
## the spot it closes on. The shots draw themselves (bullet.gd), faint while
## they wait.

const ThreatsS := preload("res://src/threats.gd")

## The night's own colour, unlike any shot's: the boss's glow, the way out.
const MOON := Color("a9c7ff")
const LINE := Color(1.0, 0.42, 0.55)
## The boss's body at Nightfall, until its sheet has rows for it: dark
## against its own light.
const DUSK := Color(0.52, 0.54, 0.86)


static func corona(c: CanvasItem, r: float, clock: float) -> void:
	## Light round the boss's edge, as in an eclipse.
	c.draw_circle(Vector2.ZERO, r + 14.0, Color(MOON, 0.1))
	c.draw_arc(Vector2.ZERO, r + 4.0, 0, TAU, 56, Color(MOON, 0.85), 2.5)
	for i in 12:
		var ray := Vector2.from_angle(TAU * i / 12.0 + clock * 0.25)
		var length := 8.0 + 4.0 * sin(clock * 2.0 + i * 2.4)
		c.draw_line(ray * (r + 7.0), ray * (r + 7.0 + length), Color(MOON, 0.5), 2.0)


static func ring(c: CanvasItem, night, at: Vector2) -> void:
	## The ring that is out; `at` is its centre in c's own space.
	if not night.out():
		return
	var r: float = night.radius_now()
	var half: float = night.half_opening()
	var hangs: bool = night.age < ThreatsS.NIGHTFALL_WAIT
	c.draw_arc(
		at,
		r,
		night.way + half,
		night.way + TAU - half,
		72,
		Color(LINE, 0.16 if hangs else 0.34),
		1.5
	)
	c.draw_arc(at, 5.0, 0, TAU, 16, Color(LINE, 0.55), 1.5)
	# The opening: a post on each side and arrows that run out through it.
	for side: float in [-half, half]:
		var post := Vector2.from_angle(night.way + side)
		c.draw_line(at + post * (r - 9.0), at + post * (r + 9.0), Color(MOON, 0.8), 2.0)
	var dir := Vector2.from_angle(night.way)
	for i in 3:
		var along := fmod(night.age * 0.9 + i / 3.0, 1.0)
		var tip := at + dir * (26.0 + (r - 20.0) * along)
		var glow := Color(MOON, 0.75 * sin(along * PI))
		for side: float in [-1.0, 1.0]:
			c.draw_line(tip, tip + dir.rotated(PI - 0.7 * side) * 11.0, glow, 2.5)
