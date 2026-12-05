class_name UiWindow
extends Control
## Base for full-screen game windows in the violet "glass" style of the
## reference art (docs/ui_reference): the game behind is blurred and tinted,
## the header sits top-left (round emblem, title, "?" help), gold and a square
## close button top-right, the shared left navigation (Персонаж, Инвентарь,
## Умения, Задания, Карта, Настройки) switches between the main menus, and the
## content lives in glass panels. Subclasses fill `body` in `_build(context)`
## and re-sync in `refresh()`. The GameUI pauses the world while a window is open.

signal closed

## Shared left navigation: window id, caption, icon.
const NAV := [
	[&"character", "Персонаж", &"person"], [&"inventory", "Инвентарь", &"bag"], [&"skills", "Умения", &"sparkle"],
	[&"quests", "Задания", &"scroll"], [&"map", "Карта", &"pin"], [&"settings", "Настройки", &"gear"],
]
const EMBLEMS := {&"character": &"person", &"inventory": &"bag", &"skills": &"sparkle", &"quests": &"scroll",
	&"map": &"pin", &"settings": &"gear", &"pause": &"gear", &"shop": &"coin", &"forge": &"gear", &"stash": &"bag",
	&"teleport": &"teleport", &"dungeons": &"teleport", &"dialogue": &"chat", &"victory": &"events"}
const HEADER_H := 64.0

var game_ui: Node
var context: Variant
var window_id: StringName = &""
var panel: PanelContainer
var body: VBoxContainer
var title_label: Label
var window_title := ""
var panel_size := Vector2(1380, 800)
## The content panel fills the screen next to the navigation instead of
## being a centred box of `panel_size`.
var full_screen := false
## Show the shared left navigation (only inside the game).
var uses_nav := false
var emblem: StringName = &""
var help_text := ""
var show_gold := true
var header: HBoxContainer
var nav_column: Control
var _nav_buttons: Dictionary = {}
var _gold_label: Label
var _help_popup: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(ui: Node, ctx: Variant) -> void:
	game_ui = ui
	context = ctx
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.10, 0.05, 0.22, 0.62)
	var sh := load("res://assets/shaders/ui_backdrop.gdshader") as Shader
	if sh and RenderingServer.get_current_rendering_method() != "dummy":
		var m := ShaderMaterial.new()
		m.shader = sh
		backdrop.material = m
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and close_on_backdrop():
			close())
	add_child(backdrop)
	var root := MarginContainer.new()
	root.name = "Layout"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := outer_margin()
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, int(m))
	add_child(root)
	var col := UiTheme.vbox(10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)
	# ------------------------------------------------ header
	header = UiTheme.hbox(12)
	header.custom_minimum_size.y = HEADER_H
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header)
	header.add_child(_build_header_plate())
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)
	if show_gold and in_game():
		var gp := UiTheme.gold_pill(GameState.gold, 22)
		gp.name = "GoldPill"
		gp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_gold_label = gp.find_child("Amount", true, false) as Label
		header.add_child(gp)
		EventBus.gold_changed.connect(_on_gold)
	var close_btn := UiTheme.button("", close, Vector2(64, 58), 24)
	close_btn.name = "CloseButton"
	close_btn.tooltip_text = "Закрыть (Esc)"
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var x := UiIcon.make(&"close", 30)
	x.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	x.offset_left = -15
	x.offset_top = -15
	x.offset_right = 15
	x.offset_bottom = 15
	close_btn.add_child(x)
	close_btn.add_theme_stylebox_override("normal", UiTheme.box(Color(0.20, 0.14, 0.40, 0.92), Color(0.70, 0.58, 1.0, 0.85), 2, 14, 8, 6))
	header.add_child(close_btn)
	# ------------------------------------------------ navigation + content
	var row := UiTheme.hbox(14)
	row.name = "MainRow"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	nav_column = _build_nav_column()
	if nav_column:
		row.add_child(nav_column)
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UiTheme.glass(20, 16))
	if full_screen:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(panel)
	else:
		var center := CenterContainer.new()
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(center)
		center.add_child(panel)
		panel.custom_minimum_size = Vector2(minf(panel_size.x, available_width()), minf(panel_size.y, available_height()))
	body = UiTheme.vbox(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(body)
	_build(ctx)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	if not full_screen:
		panel.scale = Vector2(0.96, 0.96)
		panel.pivot_offset = panel.custom_minimum_size * 0.5
		tw.tween_property(panel, "scale", Vector2.ONE, 0.2)
	Audio.play(&"ui_open", 0.05, -8.0)


func _build(_ctx: Variant) -> void:
	pass


func refresh() -> void:
	pass


func close_on_backdrop() -> bool:
	return not full_screen


func close() -> void:
	Audio.play(&"ui_close", 0.05, -8.0)
	closed.emit()


## True inside the game world (GameUI), false in the main menu.
func in_game() -> bool:
	return game_ui != null and game_ui.has_method("replace_window")


func notify(text: String, col := UiTheme.BAD) -> void:
	EventBus.notify.emit(text, col)


func _on_gold(g: int) -> void:
	if is_instance_valid(_gold_label):
		_gold_label.text = UiTheme.group_digits(g)


# =================================================================== header
## Top-left plate: round emblem, the window title and an optional "?" button.
## Windows may return their own plate (the character sheet shows the hero).
func _build_header_plate() -> Control:
	var plate := PanelContainer.new()
	plate.name = "TitlePlate"
	var sb := UiTheme.box(Color(0.12, 0.08, 0.26, 0.90), Color(0.70, 0.58, 1.0, 0.8), 2, 32, 10, 0)
	sb.content_margin_left = 4
	sb.content_margin_right = 22
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	plate.add_theme_stylebox_override("panel", sb)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := UiTheme.hbox(12)
	plate.add_child(h)
	h.add_child(emblem_badge(_emblem_id(), 56.0))
	title_label = UiTheme.label(window_title, 30, UiTheme.TEXT, &"title")
	title_label.add_theme_constant_override("outline_size", 6)
	title_label.add_theme_color_override("font_outline_color", Color(0.10, 0.04, 0.20, 0.9))
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(title_label)
	if help_text != "":
		var hb := UiTheme.button("", show_help, Vector2(40, 40), 18)
		hb.name = "HelpButton"
		hb.tooltip_text = "Подсказка"
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_theme_stylebox_override("normal", UiTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 20, 0, 0))
		var hi := UiIcon.make(&"help", 30, Color(0.86, 0.80, 1.0))
		hi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hi.offset_left = 5
		hi.offset_top = 5
		hi.offset_right = -5
		hi.offset_bottom = -5
		hb.add_child(hi)
		h.add_child(hb)
	return plate


func _emblem_id() -> StringName:
	if emblem != &"":
		return emblem
	return EMBLEMS.get(window_id, &"sparkle")


## Round violet badge with a glyph (window emblem, stat icons).
static func emblem_badge(id: StringName, px: float) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(px, px)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.30, 0.20, 0.58)
	sb.border_color = Color(0.86, 0.78, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(px))
	sb.shadow_color = Color(0.6, 0.4, 1.0, 0.5)
	sb.shadow_size = 8
	sb.anti_aliasing = true
	sb.set_content_margin_all(px * 0.2)
	badge.add_theme_stylebox_override("panel", sb)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(UiIcon.make(id, px * 0.6))
	return badge


func show_help() -> void:
	if _help_popup and is_instance_valid(_help_popup):
		_help_popup.queue_free()
		_help_popup = null
		return
	var layer := Control.new()
	layer.name = "HelpPopup"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)
	_help_popup = layer
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.10, 0.5)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			show_help())
	layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.glass(20, 22, 0.96))
	p.custom_minimum_size.x = minf(720.0, _vp_size().x - 80.0)
	center.add_child(p)
	var v := UiTheme.vbox(14)
	p.add_child(v)
	v.add_child(UiTheme.section_title(window_title, 26))
	var r := UiTheme.rich()
	r.text = help_text
	v.add_child(r)
	var ok := UiTheme.gold_button("Понятно", show_help, Vector2(220, 52), 20)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)


# =================================================================== navigation
## Left column. Default: the shared navigation between the main menus.
func _build_nav_column() -> Control:
	if not uses_nav or not in_game():
		return null
	var items: Array = []
	for e: Array in NAV:
		items.append([e[0], e[1], e[2]])
	var col := nav_list(items, window_id, func(id: StringName) -> void:
		if id != window_id and game_ui:
			game_ui.call("replace_window", id, null))
	col.name = "Nav"
	_refresh_nav_dots()
	return col


## Glass column of icon rows; the active row is a bright violet pill.
## `items`: [[id, caption, icon], ...]. Buttons are named "Nav_<id>".
func nav_list(items: Array, active: StringName, on_pick: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.glass(20, 10))
	var compact := is_compact()
	p.custom_minimum_size.x = nav_width()
	var v := UiTheme.vbox(6 if compact else 8)
	p.add_child(v)
	for e: Array in items:
		var id: StringName = e[0]
		var b := UiTheme.icon_button(e[2], String(e[1]), Callable(), Vector2(0, 74 if compact else 64), 14 if compact else 19, compact, 28.0 if compact else 34.0)
		b.name = "Nav_" + String(id)
		b.toggle_mode = true
		b.button_pressed = id == active
		UiTheme.style_nav(b)
		if not compact:   # caption left-aligned next to the icon
			var bx := b.get_child(0) as BoxContainer
			bx.alignment = BoxContainer.ALIGNMENT_BEGIN
			bx.offset_left = 14
		b.pressed.connect(func() -> void:
			for other: Button in _nav_buttons.values():
				other.set_pressed_no_signal(other == b)
			on_pick.call(id))
		_nav_buttons[id] = b
		v.add_child(b)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(fill)
	var orn := UiIcon.make(&"sparkle", 26, Color(0.74, 0.62, 1.0, 0.8))
	orn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(orn)
	return p


## Marks a navigation entry as active without triggering it.
func set_nav_active(id: StringName) -> void:
	for k: StringName in _nav_buttons:
		(_nav_buttons[k] as Button).set_pressed_no_signal(k == id)


## Red dots: unspent talent points (Умения), quests ready to hand in (Задания).
func _refresh_nav_dots() -> void:
	var want := {&"skills": GameState.talent_points > 0, &"quests": _any_quest_ready()}
	for id: StringName in want:
		var b: Button = _nav_buttons.get(id)
		if b == null:
			continue
		var dot := b.get_node_or_null("Dot")
		if want[id] and dot == null:
			dot = UiTheme.red_dot(14)
			dot.name = "Dot"
			(dot as Control).set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			(dot as Control).offset_left = -20
			(dot as Control).offset_top = 6
			(dot as Control).offset_right = -6
			(dot as Control).offset_bottom = 20
			b.add_child(dot)
		elif not want[id] and dot:
			dot.queue_free()


static func _any_quest_ready() -> bool:
	for q in Quests.active_quests():
		if Quests.state(q.id) == "ready":
			return true
	return false


# =================================================================== sizes
func _vp_size() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)


## Narrow canvases (large UI scale, small windows): icon-over-caption nav,
## tighter margins, fewer side panels.
func is_compact() -> bool:
	return _vp_size().x < 1500.0


func outer_margin() -> float:
	return 12.0 if is_compact() else 20.0


func nav_width() -> float:
	return 104.0 if is_compact() else 236.0


func _has_nav_column() -> bool:
	return (uses_nav and in_game()) or _custom_nav()


## Windows with their own left column (settings categories) return true.
func _custom_nav() -> bool:
	return false


## Width the content panel really gets on this screen (UI scale shrinks the canvas).
func available_width() -> float:
	var w := _vp_size().x - outer_margin() * 2.0
	if _has_nav_column():
		w -= nav_width() + 14.0
	return w if full_screen else minf(panel_size.x, w)


func available_height() -> float:
	var head := HEADER_H
	if header != null and header.is_inside_tree():   # a hero plate can be taller at big text sizes
		head = maxf(head, header.get_combined_minimum_size().y)
	var h := _vp_size().y - outer_margin() * 2.0 - head - 10.0
	return h if full_screen else minf(panel_size.y, h)


## Number of item-grid columns that fit next to `reserved` pixels of other
## content (detail panes, paper doll). Keeps windows on screen on phones.
func grid_columns(max_cols: int, reserved: float, cell := 82.0, min_cols := 4) -> int:
	return clampi(int((available_width() - reserved) / cell), min_cols, max_cols)


## Scrollable grid of ItemSlots for a list of items.
static func item_grid(columns: int) -> Array:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	return [scroll, grid]


## A glass sub-panel (for windows built from several panels).
static func glass_panel(margin := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.glass(18, margin))
	return p
