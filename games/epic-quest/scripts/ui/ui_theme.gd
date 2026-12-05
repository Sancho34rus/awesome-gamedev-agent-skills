class_name UiTheme
extends RefCounted
## Fantasy UI theme built in code: violet "glass" panels with a light violet
## glowing frame, bright violet active pills and gold accents (see
## docs/ui_reference), plus
## small widget factories so windows stay short and consistent.
## Fonts: Philosopher (headings), PT Sans (body), Ruslan Display (logo) — all OFL.

const GOLD := Color(0.98, 0.80, 0.36)
const GOLD_DIM := Color(0.66, 0.52, 0.30)
const FRAME := Color(0.74, 0.60, 1.0)        ## glowing window frame (light violet)
const FRAME_DIM := Color(0.44, 0.34, 0.72)
const ARCANE := Color(0.64, 0.44, 1.0)       ## violet highlight
const ACCENT := Color(0.52, 0.34, 0.94)      ## active nav pill / selected tab
const GLOW := Color(0.58, 0.38, 1.0, 0.40)   ## outer glow (box shadows)
const TEXT := Color(0.97, 0.95, 1.0)
const TEXT_DIM := Color(0.76, 0.72, 0.90)
const PANEL := Color(0.12, 0.085, 0.25, 0.88)
const PANEL_LIGHT := Color(0.19, 0.14, 0.36, 0.90)
const PANEL_DEEP := Color(0.07, 0.05, 0.16, 0.92)
const GOOD := Color(0.45, 0.95, 0.45)
const BAD := Color(1.0, 0.42, 0.42)
const HP := Color(0.90, 0.20, 0.36)
const MP := Color(0.22, 0.56, 1.0)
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
	var normal := box(Color(0.22, 0.15, 0.44, 0.95), Color(0.56, 0.44, 0.90), 2, 12, 4, 10)
	normal.border_blend = true
	var hover := box(Color(0.31, 0.21, 0.58, 0.97), Color(0.84, 0.72, 1.0), 2, 12, 8, 10)
	var pressed := box(Color(0.44, 0.29, 0.84), Color(0.92, 0.86, 1.0), 2, 12, 10, 10)
	var disabled := box(Color(0.12, 0.10, 0.20, 0.85), Color(0.28, 0.24, 0.40), 2, 12, 0, 10)
	disabled.shadow_size = 0
	var focus := box(Color(0, 0, 0, 0), FRAME, 2, 12, 0, 10)
	focus.draw_center = false
	for type_name: String in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type_name, normal)
		t.set_stylebox("hover", type_name, hover)
		t.set_stylebox("pressed", type_name, pressed)
		t.set_stylebox("disabled", type_name, disabled)
		t.set_stylebox("focus", type_name, focus)
		t.set_color("font_color", type_name, Color(0.97, 0.95, 1.0))
		t.set_color("font_hover_color", type_name, Color(1.0, 1.0, 1.0))
		t.set_color("font_pressed_color", type_name, Color(1.0, 1.0, 1.0))
		t.set_color("font_hover_pressed_color", type_name, Color(1.0, 1.0, 1.0))
		t.set_color("font_disabled_color", type_name, Color(0.50, 0.46, 0.62))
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
	var le := box(Color(0.07, 0.05, 0.15, 0.95), FRAME_DIM, 2, 10, 0, 10)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", box(Color(0.07, 0.05, 0.15, 0.95), FRAME, 2, 10, 4, 10))
	t.set_color("font_color", "LineEdit", TEXT)
	# progress bars
	t.set_stylebox("background", "ProgressBar", box(Color(0.05, 0.03, 0.10, 0.9), Color(0.34, 0.26, 0.55), 2, 8, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, Color(0, 0, 0, 0), 0, 6, 0, 0))
	# sliders
	var groove := box(Color(0.06, 0.04, 0.12), Color(0.30, 0.22, 0.50), 1, 6, 0, 5)
	groove.shadow_size = 0
	t.set_stylebox("slider", "HSlider", groove)
	var fill := box(Color(0.56, 0.36, 1.0), Color(0, 0, 0, 0), 0, 6, 0, 5)
	fill.shadow_size = 0
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", box(Color(0.70, 0.52, 1.0), Color(0, 0, 0, 0), 0, 6, 0, 5))
	t.set_icon("grabber", "HSlider", _knob_tex(30, Color(0.98, 0.97, 1.0)))
	t.set_icon("grabber_highlight", "HSlider", _knob_tex(30, Color(1, 1, 1)))
	# tabs
	var tab_sel := box(ACCENT, Color(0.86, 0.76, 1.0), 2, 12, 8, 12)
	t.set_stylebox("tab_selected", "TabBar", tab_sel)
	t.set_stylebox("tab_unselected", "TabBar", box(Color(0.14, 0.10, 0.28, 0.9), Color(0.36, 0.28, 0.60), 1, 12, 0, 12))
	t.set_stylebox("tab_hovered", "TabBar", box(Color(0.24, 0.17, 0.46), FRAME, 1, 12, 3, 12))
	t.set_color("font_selected_color", "TabBar", Color(1, 1, 1))
	t.set_color("font_hovered_color", "TabBar", Color(1.0, 1.0, 1.0))
	t.set_color("font_unselected_color", "TabBar", TEXT_DIM)
	t.set_font("font", "TabBar", font(&"bold"))
	# scroll bars (slim, touch friendly)
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0.05, 0.03, 0.12, 0.45)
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
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.10, 0.07, 0.22, 0.97), FRAME, 2, 10, 6, 10))
	t.set_color("font_color", "TooltipLabel", TEXT)
	# check button / box
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", Color.WHITE)
	t.set_color("font_pressed_color", "CheckButton", Color.WHITE)
	t.set_color("font_hover_pressed_color", "CheckButton", Color.WHITE)
	t.set_icon("checked", "CheckButton", _switch_tex(true, false))
	t.set_icon("unchecked", "CheckButton", _switch_tex(false, false))
	t.set_icon("checked_disabled", "CheckButton", _switch_tex(true, true))
	t.set_icon("unchecked_disabled", "CheckButton", _switch_tex(false, true))
	t.set_icon("checked", "CheckBox", _check_tex(true))
	t.set_icon("unchecked", "CheckBox", _check_tex(false))
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", Color.WHITE)
	var empty := StyleBoxEmpty.new()
	for tn: String in ["CheckButton", "CheckBox"]:
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			t.set_stylebox(st, tn, empty)
	# popup menus (OptionButton lists)
	t.set_stylebox("panel", "PopupMenu", box(Color(0.12, 0.08, 0.25, 0.98), FRAME, 2, 12, 8, 8))
	t.set_stylebox("hover", "PopupMenu", box(ACCENT, Color(0, 0, 0, 0), 0, 8, 0, 6))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_font("font", "PopupMenu", font(&"bold"))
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
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.04, 0.18, 0.9))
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
	sb.color = Color(FRAME, 0.35)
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


# ------------------------------------------------------------------ violet "glass" kit
## Translucent violet panel with a light glowing frame (the reference look).
static func glass(radius := 18, margin := 14, alpha := 0.82) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.09, 0.27, alpha)
	sb.border_color = Color(0.70, 0.58, 1.0, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.50, 0.32, 1.0, 0.30)
	sb.shadow_size = 10
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


## Darker inset box inside a glass panel (stat blocks, slots, rows).
static func inset(radius := 12, margin := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.05, 0.16, 0.72)
	sb.border_color = Color(0.46, 0.36, 0.76, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


## Rounded "pill" (currency counters, dropdown-like chips).
static func pill(bg := Color(0.10, 0.07, 0.22, 0.88), border := Color(0.52, 0.42, 0.86, 0.8)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(40)
	sb.content_margin_left = 10
	sb.content_margin_right = 16
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.anti_aliasing = true
	return sb


## Button styles for a flat, transparent row that lights up when active
## (left navigation, category lists, icon tabs).
static func style_nav(b: BaseButton, radius := 14) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.set_corner_radius_all(radius)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.40, 0.28, 0.75, 0.35)
	var active := StyleBoxFlat.new()
	active.bg_color = ACCENT
	active.border_color = Color(0.88, 0.80, 1.0)
	active.set_border_width_all(2)
	active.set_corner_radius_all(radius)
	active.shadow_color = Color(0.62, 0.42, 1.0, 0.6)
	active.shadow_size = 12
	active.set_content_margin_all(8)
	active.anti_aliasing = true
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", active)
	b.add_theme_stylebox_override("hover_pressed", active)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", normal)


## Big gold call-to-action button ("Применить", "Изучить").
static func gold_button(text: String, cb: Callable = Callable(), min_size := Vector2(0, 56), font_size := 20) -> Button:
	var b := button(text, cb, min_size, font_size)
	var n := box(Color(0.98, 0.76, 0.28), Color(1.0, 0.92, 0.62), 2, 14, 8, 12)
	n.shadow_color = Color(1.0, 0.75, 0.2, 0.45)
	var h := box(Color(1.0, 0.84, 0.40), Color(1.0, 0.97, 0.80), 2, 14, 12, 12)
	h.shadow_color = Color(1.0, 0.8, 0.3, 0.55)
	var p := box(Color(0.88, 0.64, 0.20), Color(1.0, 0.92, 0.62), 2, 14, 4, 12)
	p.shadow_color = Color(1.0, 0.75, 0.2, 0.4)
	var d := box(Color(0.42, 0.36, 0.26, 0.9), Color(0.55, 0.48, 0.34), 2, 14, 0, 12)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(0.24, 0.12, 0.04))
	b.add_theme_color_override("font_disabled_color", Color(0.78, 0.72, 0.62))
	return b


## Button with a vector icon left of (or above) the text.
static func icon_button(icon_id: StringName, text: String, cb: Callable = Callable(), min_size := Vector2(0, 52), font_size := 18, vertical := false, icon_px := 28.0) -> Button:
	var b := button("", cb, min_size, font_size)
	b.set_meta(&"label", text)
	b.tooltip_text = text
	var box_c: BoxContainer = vbox(2) if vertical else hbox(10)
	box_c.alignment = BoxContainer.ALIGNMENT_CENTER
	box_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box_c.offset_left = 8
	box_c.offset_right = -8
	box_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box_c)
	var ic := UiIcon.make(icon_id, icon_px)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box_c.add_child(ic)
	if text != "":
		var l := label(text, font_size, TEXT, &"bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box_c.add_child(l)
		# the button must be at least as big as its icon + caption
		var est := Vector2(icon_px + 26.0 + l.get_minimum_size().x, maxf(icon_px, l.get_minimum_size().y) + 14.0) if not vertical \
			else Vector2(maxf(icon_px, l.get_minimum_size().x) + 16.0, icon_px + l.get_minimum_size().y + 14.0)
		b.custom_minimum_size = b.custom_minimum_size.max(est)
	return b


## Panel heading: violet sparkle + white title, as in the settings reference.
static func section_title(text: String, size := 22) -> HBoxContainer:
	var h := hbox(8)
	h.add_child(UiIcon.make(&"sparkle", float(fs(size)) + 4.0, Color(0.80, 0.66, 1.0)))
	var l := label(text, size, TEXT, &"title")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


## Currency pill: coin + formatted amount.
static func gold_pill(amount: int, size := 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pill())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := hbox(10)
	p.add_child(h)
	h.add_child(UiIcon.make(&"coin", float(fs(size)) + 12.0))
	var l := label(group_digits(amount), size, TEXT, &"bold")
	l.name = "Amount"
	l.custom_minimum_size.x = 72
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(l)
	return p


static func group_digits(g: int) -> String:
	var s := str(absi(g))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = " " + out
	return ("-" if g < 0 else "") + out


## Small red notification dot (unspent points, finished quests).
static func red_dot(px := 14.0) -> Panel:
	var d := Panel.new()
	d.custom_minimum_size = Vector2(px, px)
	d.size = Vector2(px, px)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.25, 0.3)
	sb.border_color = Color(1, 1, 1, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(px))
	sb.anti_aliasing = true
	d.add_theme_stylebox_override("panel", sb)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


# ------------------------------------------------------------------ generated widget textures
static func _knob_tex(px: int, col: Color) -> ImageTexture:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var c := Vector2(px, px) * 0.5
	for y in px:
		for x in px:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var r := px * 0.5 - 2.0
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var shadow := clampf((r + 2.0 - d) * 0.5, 0.0, 1.0) * 0.35
			var px_col := Color(col.r, col.g, col.b, a) if a > 0.0 else Color(0.35, 0.2, 0.7, shadow)
			img.set_pixel(x, y, px_col)
	return ImageTexture.create_from_image(img)


static func _switch_tex(on: bool, disabled: bool) -> ImageTexture:
	var w := 68
	var h := 36
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var track := Color(0.58, 0.40, 1.0) if on else Color(0.16, 0.12, 0.28)
	var border := Color(0.84, 0.74, 1.0) if on else Color(0.42, 0.34, 0.62)
	if disabled:
		track = track.darkened(0.45)
		border = border.darkened(0.45)
	var r := h * 0.5 - 1.0
	var knob_c := Vector2(w - h * 0.5, h * 0.5) if on else Vector2(h * 0.5, h * 0.5)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := Vector2(clampf(p.x, h * 0.5, w - h * 0.5), h * 0.5)
			var d := p.distance_to(q)
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var col := track
			if d > r - 2.0:
				col = border
			var kd := p.distance_to(knob_c)
			var ka := clampf(r - 4.0 - kd + 0.5, 0.0, 1.0)
			col = col.lerp(Color(0.97, 0.96, 1.0) if not disabled else Color(0.6, 0.58, 0.66), ka)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)


static func _check_tex(on: bool) -> ImageTexture:
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var bg := Color(0.56, 0.38, 1.0) if on else Color(0.10, 0.07, 0.22)
	var border := Color(0.86, 0.78, 1.0) if on else Color(0.50, 0.40, 0.80)
	var a1 := Vector2(8, 16.5)
	var a2 := Vector2(13.5, 22)
	var a3 := Vector2(24, 10)
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := Vector2(clampf(p.x, 8.0, s - 8.0), clampf(p.y, 8.0, s - 8.0))
			var d := p.distance_to(q)
			var a := clampf(7.0 - d + 0.5, 0.0, 1.0)
			var col := border if d > 5.0 else bg
			if on:
				var dl := minf(Geometry2D.get_closest_point_to_segment(p, a1, a2).distance_to(p), Geometry2D.get_closest_point_to_segment(p, a2, a3).distance_to(p))
				col = col.lerp(Color.WHITE, clampf(2.4 - dl, 0.0, 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)
