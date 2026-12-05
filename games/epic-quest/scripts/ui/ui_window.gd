class_name UiWindow
extends Control
## Base for full-screen game windows: dimmed backdrop, framed panel with a
## title and close button. Subclasses fill `body` in `_build(context)` and
## re-sync in `refresh()`. The GameUI pauses the world while a window is open.

signal closed

var game_ui: Node
var context: Variant
var panel: PanelContainer
var body: VBoxContainer
var title_label: Label
var window_title := ""
var panel_size := Vector2(1380, 800)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(ui: Node, ctx: Variant) -> void:
	game_ui = ui
	context = ctx
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and close_on_backdrop():
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	panel = PanelContainer.new()
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(1600, 900)
	panel.custom_minimum_size = Vector2(minf(panel_size.x, vp.x - 40), minf(panel_size.y, vp.y - 30))
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD_DIM, 3, 14, 12, 16))
	center.add_child(panel)
	var outer := UiTheme.vbox(10)
	panel.add_child(outer)
	var header := UiTheme.hbox(10)
	outer.add_child(header)
	var spacer_l := Control.new()
	spacer_l.custom_minimum_size.x = 52
	header.add_child(spacer_l)
	title_label = UiTheme.title(window_title, 32)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_btn := UiTheme.button("✕", close, Vector2(52, 48), 24)
	close_btn.tooltip_text = "Закрыть (Esc)"
	header.add_child(close_btn)
	outer.add_child(UiTheme.hsep())
	body = UiTheme.vbox(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	_build(ctx)
	modulate.a = 0.0
	panel.scale = Vector2(0.96, 0.96)
	panel.pivot_offset = panel.custom_minimum_size * 0.5
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.2)
	Audio.play(&"ui_open", 0.05, -8.0)


func _build(_ctx: Variant) -> void:
	pass


func refresh() -> void:
	pass


func close_on_backdrop() -> bool:
	return true


func close() -> void:
	Audio.play(&"ui_close", 0.05, -8.0)
	closed.emit()


func notify(text: String, col := UiTheme.BAD) -> void:
	EventBus.notify.emit(text, col)


## Width the panel really gets on this screen (UI scale shrinks the canvas).
func available_width() -> float:
	var vp := get_viewport_rect().size.x if is_inside_tree() else 1600.0
	return minf(panel_size.x, vp - 40.0)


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
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	return [scroll, grid]
