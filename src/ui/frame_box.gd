class_name FrameBox
extends StyleBox
## A 9-slice frame whose texture is authored at TEXEL x its on-screen size
## (tools/make_ui.py). StyleBoxTexture would draw the corners at texture
## size, so this draws the nine pieces itself, scaled down by `texel`. The
## result stays crisp on high-density phones at any frame size.

const TEXEL := 3.0

var texture: Texture2D
## Border width in on-screen units (corners are margin x margin).
var margin := 16.0
var texel := TEXEL
var modulate := Color.WHITE


static func make(tex: Texture2D, border: float, pad := -1.0) -> FrameBox:
	var box := FrameBox.new()
	box.texture = tex
	box.margin = border
	var inner := border if pad < 0.0 else pad
	box.content_margin_left = inner
	box.content_margin_right = inner
	box.content_margin_top = inner
	box.content_margin_bottom = inner
	return box


func with_padding(h: float, v: float) -> FrameBox:
	content_margin_left = h
	content_margin_right = h
	content_margin_top = v
	content_margin_bottom = v
	return self


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var tsize := texture.get_size()
	# Tiny frames shrink their corners so the pieces never overlap.
	var dm := minf(margin, minf(rect.size.x, rect.size.y) * 0.5)
	var sm := minf(dm * texel, minf(tsize.x, tsize.y) * 0.5)
	var dx := [rect.position.x, rect.position.x + dm, rect.end.x - dm, rect.end.x]
	var dy := [rect.position.y, rect.position.y + dm, rect.end.y - dm, rect.end.y]
	var sx := [0.0, sm, tsize.x - sm, tsize.x]
	var sy := [0.0, sm, tsize.y - sm, tsize.y]
	var rid := texture.get_rid()
	for j in 3:
		for i in 3:
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			var src := Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			RenderingServer.canvas_item_add_texture_rect_region(
				to_canvas_item, dst, rid, src, modulate, false, false
			)
