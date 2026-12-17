class_name UiTheme
extends RefCounted
## "The Lantern at night": the menu theme, built in code from the art that
## tools/make_ui.py generates. Panels and buttons are FrameBox 9-slices;
## headings and buttons use Cinzel Bold, body text and numbers DM Sans Bold.

const CREAM := Color("fff1c8")
const AMBER := Color("ffc860")
const EMBER := Color("ff8a3d")
const BRASS := Color("b9873a")
const MUTED := Color("968aa8")
const SOFT := Color("dccdaa")
const SHARD := Color("cdb9ff")
const GOOD := Color("8ce68c")
const BAD := Color("ff7a66")
const INK := Color("08060c")
const NIGHT := Color("0b0a14")

const UI_DIR := "res://assets/ui/"
const HEADING_FONT := preload("res://assets/font/Cinzel-Bold.ttf")
const BODY_FONT := preload("res://assets/font/DMSans_700Bold.ttf")

static var _theme: Theme = null


static func tex(file: String) -> Texture2D:
	return load(UI_DIR + file + ".png")


static func icon_tex(icon_name: String) -> Texture2D:
	return load(UI_DIR + "icons/" + icon_name + ".png")


static func frame(file: String, border: float, pad := -1.0) -> FrameBox:
	return FrameBox.make(tex(file), border, pad)


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = BODY_FONT
	t.default_font_size = 15

	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 4)

	t.set_type_variation("Heading", "Label")
	t.set_font("font", "Heading", HEADING_FONT)
	t.set_font_size("font_size", "Heading", 22)

	_button_kind(t, "Button", "btn_secondary", "btn_secondary_pressed", CREAM)
	_button_kind(t, "PrimaryButton", "btn_primary", "btn_primary_pressed", Color("3a1806"))
	_button_kind(t, "MegaButton", "btn_mega", "btn_mega_pressed", CREAM)
	_button_kind(t, "DangerButton", "btn_danger", "btn_danger_pressed", CREAM)
	for kind in ["PrimaryButton", "MegaButton", "DangerButton"]:
		t.set_type_variation(kind, "Button")
	# Dark text on the amber button needs no outline.
	t.set_constant("outline_size", "PrimaryButton", 0)

	t.set_stylebox("panel", "PanelContainer", frame("panel", 16, 18))
	for v: Array in [
		["PlainPanel", "panel_plain", 12, 12],
		["ChipPanel", "panel_chip", 14, 8],
		["InsetPanel", "panel_inset", 10, 10],
		["BarPanel", "panel_bar", 10, 8],
		["WarmPanel", "panel_warm", 10, 10],
	]:
		t.set_type_variation(v[0], "PanelContainer")
		t.set_stylebox("panel", v[0], frame(v[1], v[2], v[3]))

	var empty := StyleBoxEmpty.new()
	t.set_stylebox("panel", "ScrollContainer", empty)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(AMBER, 0.55)
	grab.set_corner_radius_all(3)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.06)
	track.set_corner_radius_all(3)
	track.content_margin_left = 3
	track.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	_theme = t
	return t


static func _button_kind(
	t: Theme, kind: String, normal: String, pressed: String, ink: Color
) -> void:
	var n := frame(normal, 14).with_padding(14, 8)
	var p := frame(pressed, 14).with_padding(14, 8)
	var d := frame("btn_disabled", 14).with_padding(14, 8)
	t.set_stylebox("normal", kind, n)
	t.set_stylebox("hover", kind, n)
	t.set_stylebox("pressed", kind, p)
	t.set_stylebox("hover_pressed", kind, p)
	t.set_stylebox("disabled", kind, d)
	t.set_stylebox("focus", kind, StyleBoxEmpty.new())
	t.set_font("font", kind, HEADING_FONT)
	t.set_font_size("font_size", kind, 17)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(key, kind, ink)
	t.set_color("font_hover_pressed_color", kind, ink)
	t.set_color("font_disabled_color", kind, Color("8a8098"))
	t.set_color("font_outline_color", kind, INK)
	t.set_constant("outline_size", kind, 4)


# ---------------------------------------------------------------- builders


static func label(text: String, size := 15, color := CREAM, heading := false) -> Label:
	var l := Label.new()
	l.text = text
	if heading:
		l.theme_type_variation = "Heading"
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func center_label(text: String, size := 15, color := CREAM, heading := false) -> Label:
	var l := label(text, size, color, heading)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, kind := "", size := 17) -> Button:
	var b := Button.new()
	b.text = text
	if kind != "":
		b.theme_type_variation = kind
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: Sfx.play("button", 0.05, -8.0))
	return b


static func icon(icon_name: String, size: float, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon_tex(icon_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func panel(variation := "") -> PanelContainer:
	var p := PanelContainer.new()
	if variation != "":
		p.theme_type_variation = variation
	return p


static func spacer(h: float, w := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func hbox(sep := 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func vbox(sep := 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func badge() -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("badge")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size = Vector2(14, 14)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
