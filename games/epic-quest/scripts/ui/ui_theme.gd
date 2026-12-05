class_name UiTheme
extends RefCounted
## Fantasy UI theme built in code (deep-blue arcane panels with a glowing
## blue-violet frame and gold accents) plus
## small widget factories so windows stay short and consistent.
## Fonts: Philosopher (headings), PT Sans (body), Ruslan Display (logo) — all OFL.

const GOLD := Color(0.96, 0.80, 0.42)
const GOLD_DIM := Color(0.62, 0.50, 0.28)
const FRAME := Color(0.42, 0.58, 1.0)        ## glowing window frame
const FRAME_DIM := Color(0.26, 0.34, 0.62)
const ARCANE := Color(0.66, 0.46, 1.0)       ## violet highlight
const GLOW := Color(0.30, 0.45, 1.0, 0.38)   ## outer glow (box shadows)
const TEXT := Color(0.94, 0.91, 0.84)
const TEXT_DIM := Color(0.66, 0.70, 0.80)
const PANEL := Color(0.040, 0.055, 0.125, 0.94)
const PANEL_LIGHT := Color(0.075, 0.10, 0.21, 0.95)
const GOOD := Color(0.45, 0.95, 0.45)
const BAD := Color(1.0, 0.42, 0.38)
const HP := Color(0.86, 0.16, 0.18)
const MP := Color(0.22, 0.48, 1.0)
const XP := Color(0.95, 0.75, 0.25)

static var _theme: Theme
static var _fonts: Dictionary = {}


static func font(kind: StringName) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var files: Array = []
	match kind:
		&"title":
			files = ["philosopher-cyrillic-700-normal", "philosopher-latin-700-normal", "dejavu-sans-symbols-bold"]
		&"logo":
			files = ["ruslan-display-cyrillic-400-normal", "ruslan-display-latin-400-normal", "dejavu-sans-symbols-bold"]
		&"bold":
			files = ["pt-sans-cyrillic-700-normal", "pt-sans-latin-700-normal", "dejavu-sans-symbols-bold"]
		_:
			files = ["pt-sans-cyrillic-400-normal", "pt-sans-latin-400-normal", "dejavu-sans-symbols"]
	var primary: FontFile = null
	var fallbacks: Array[Font] = []
	for f: String in files:
		var ff := load("res://assets/fonts/%s.woff2" % f) as FontFile
		if ff == null:
			continue
		if primary == null:
			primary = ff.duplicate() as FontFile
		else:
			fallbacks.append(ff)
	var result: Font = primary if primary else ThemeDB.fallback_font
	if primary:
		primary.fallbacks = fallbacks
	_fonts[kind] = result
	return result


static func box(bg: Color, border := GOLD_DIM, width := 2, radius := 10, shadow := 6, margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = GLOW if border.b > border.r else Color(0, 0, 0, 0.45)
	sb.shadow_size = shadow
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


static func get_theme() -> Theme:
	if _theme:
		_theme.default_font_size = fs(20)   # follows the text size setting
		return _theme
	var t := Theme.new()
	t.default_font = font(&"body")
	t.default_font_size = fs(20)
	# panels
	t.set_stylebox("panel", "Panel", box(PANEL))
	t.set_stylebox("panel", "PanelContainer", box(PANEL))
	# buttons
	var normal := box(Color(0.10, 0.19, 0.44), FRAME, 2, 9, 4, 10)
	normal.border_blend = true
	var hover := box(Color(0.16, 0.28, 0.62), Color(0.65, 0.78, 1.0), 2, 9, 7, 10)
	var pressed := box(Color(0.07, 0.12, 0.30), GOLD, 2, 9, 2, 10)
	var disabled := box(Color(0.08, 0.09, 0.15, 0.85), Color(0.22, 0.25, 0.36), 2, 9, 0, 10)
	disabled.shadow_size = 0
	var focus := box(Color(0, 0, 0, 0), GOLD, 2, 9, 0, 10)
	focus.draw_center = false
	for type_name: String in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type_name, normal)
		t.set_stylebox("hover", type_name, hover)
		t.set_stylebox("pressed", type_name, pressed)
		t.set_stylebox("disabled", type_name, disabled)
		t.set_stylebox("focus", type_name, focus)
		t.set_color("font_color", type_name, Color(0.95, 0.96, 1.0))
		t.set_color("font_hover_color", type_name, Color(1.0, 0.93, 0.72))
		t.set_color("font_pressed_color", type_name, GOLD)
		t.set_color("font_disabled_color", type_name, Color(0.45, 0.48, 0.58))
		t.set_font("font", type_name, font(&"bold"))
	# labels
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", font(&"bold"))
	t.set_font("normal_font", "RichTextLabel", font(&"body"))
	# line edit
	var le := box(Color(0.03, 0.04, 0.10, 0.95), FRAME_DIM, 2, 8, 0, 10)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", box(Color(0.03, 0.04, 0.10, 0.95), FRAME, 2, 8, 4, 10))
	t.set_color("font_color", "LineEdit", TEXT)
	# progress bars
	t.set_stylebox("background", "ProgressBar", box(Color(0.03, 0.035, 0.08, 0.9), Color(0.2, 0.26, 0.45), 2, 6, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, Color(0, 0, 0, 0), 0, 6, 0, 0))
	# sliders
	var groove := box(Color(0.03, 0.04, 0.10), FRAME_DIM, 1, 4, 0, 4)
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", box(Color(0.35, 0.5, 1.0), Color(0, 0, 0, 0), 0, 4, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ARCANE, Color(0, 0, 0, 0), 0, 4, 0, 4))
	# tabs
	var tab_sel := box(Color(0.14, 0.30, 0.70), Color(0.6, 0.75, 1.0), 2, 8, 6, 10)
	t.set_stylebox("tab_selected", "TabBar", tab_sel)
	t.set_stylebox("tab_unselected", "TabBar", box(Color(0.06, 0.08, 0.18), FRAME_DIM, 1, 8, 0, 10))
	t.set_stylebox("tab_hovered", "TabBar", box(Color(0.10, 0.17, 0.40), FRAME, 1, 8, 3, 10))
	t.set_color("font_selected_color", "TabBar", Color(1, 1, 1))
	t.set_color("font_hovered_color", "TabBar", Color(1.0, 0.93, 0.72))
	t.set_color("font_unselected_color", "TabBar", TEXT_DIM)
	t.set_font("font", "TabBar", font(&"bold"))
	# scroll bars (slim, touch friendly)
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0, 0, 0, 0.25)
	sc.set_corner_radius_all(4)
	sc.content_margin_left = 6
	sc.content_margin_right = 6
	var grab := StyleBoxFlat.new()
	grab.bg_color = FRAME_DIM
	grab.set_corner_radius_all(4)
	t.set_stylebox("scroll", "VScrollBar", sc)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	# tooltips
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.03, 0.045, 0.11, 0.97), FRAME, 2, 8, 6, 10))
	t.set_color("font_color", "TooltipLabel", TEXT)
	# check button / box
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_color", "CheckButton", TEXT)
	_theme = t
	return t


# ------------------------------------------------------------------ factories
## Font size scaled by the player's "text size" setting.
static func fs(size: int) -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var st: Node = tree.root.get_node_or_null(^"Settings") if tree else null
	if st == null:   # tools running without autoloads
		return size
	return roundi(size * clampf(float(st.get(&"text_scale")), 0.9, 1.4))


static func label(text: String, size := 20, color := TEXT, kind: StringName = &"body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	if kind != &"body":
		l.add_theme_font_override("font", font(kind))
	return l


static func title(text: String, size := 30) -> Label:
	var l := label(text, size, GOLD, &"title")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.9))
	return l


static func button(text: String, cb: Callable = Callable(), min_size := Vector2(0, 52), font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs(font_size))
	b.focus_mode = Control.FOCUS_NONE
	if cb.is_valid():
		b.pressed.connect(cb)
	b.pressed.connect(func() -> void: Audio.play(&"ui_click", 0.04, -6.0))
	return b


static func rich(min_w := 0.0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size.x = min_w
	r.add_theme_font_size_override("normal_font_size", fs(18))
	r.add_theme_font_size_override("bold_font_size", fs(18))
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


static func bar(fill: Color, h := 18.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size.y = h
	var sb := box(fill, Color(1, 1, 1, 0.08), 1, 6, 0, 0)
	p.add_theme_stylebox_override("fill", sb)
	return p


static func hsep() -> HSeparator:
	var s := HSeparator.new()
	var sb := StyleBoxLine.new()
	sb.color = Color(GOLD_DIM, 0.6)
	sb.thickness = 2
	s.add_theme_stylebox_override("separator", sb)
	return s


static func margin(child: Control, m := 12) -> MarginContainer:
	var mc := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.add_child(child)
	return mc


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func color_hex(c: Color) -> String:
	return c.to_html(false)
