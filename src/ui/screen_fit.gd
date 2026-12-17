class_name ScreenFit
extends RefCounted
## Fitting the phone. The window uses the EXPAND aspect, so the viewport is
## 480 wide and as tall as the phone (or wider on tablets). Menus fill it;
## gameplay keeps its 480x854 design frame, centred, with themed bands
## covering the rest. Safe-area insets keep both clear of notches and the
## gesture bar.

const DESIGN := Vector2(480, 854)


static func view_size(vp: Viewport) -> Vector2:
	return vp.get_visible_rect().size


static func safe_insets(vp: Viewport) -> Rect2:
	## Returns insets in viewport units as Rect2(left, top, right, bottom).
	## DisplayServer reports screen pixels; only phones have a meaningful
	## safe area, so desktop and headless runs get none.
	if not OS.has_feature("mobile"):
		return Rect2()
	var safe := DisplayServer.get_display_safe_area()
	var win := vp.get_window()
	if safe.size.x <= 0 or safe.size.y <= 0 or win == null:
		return Rect2()
	var wpos := Vector2(win.position)
	var wsize := Vector2(win.size)
	if wsize.x <= 0.0 or wsize.y <= 0.0:
		return Rect2()
	var k := view_size(vp) / wsize
	var left := maxf(0.0, safe.position.x - wpos.x) * k.x
	var top := maxf(0.0, safe.position.y - wpos.y) * k.y
	var right := maxf(0.0, wpos.x + wsize.x - safe.end.x) * k.x
	var bottom := maxf(0.0, wpos.y + wsize.y - safe.end.y) * k.y
	return Rect2(left, top, right, bottom)


static func game_frame(view: Vector2, insets := Rect2()) -> Rect2:
	## Where the 480x854 gameplay frame sits: centred, nudged clear of the
	## safe-area insets when the screen has room for it.
	var x := floorf((view.x - DESIGN.x) * 0.5)
	var y := floorf((view.y - DESIGN.y) * 0.5)
	var min_y := insets.position.y
	var max_y := view.y - DESIGN.y - insets.size.y
	if max_y >= min_y:
		y = clampf(y, min_y, max_y)
	else:
		y = maxf(0.0, minf(y, min_y))
	return Rect2(Vector2(maxf(0.0, x), maxf(0.0, y)), DESIGN)
