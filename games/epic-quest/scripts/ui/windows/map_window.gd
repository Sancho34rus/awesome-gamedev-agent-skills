extends UiWindow
## Region map (painted from the terrain, with POIs, NPC quest markers,
## enemies and the hero) plus the world map of Eteria's six regions.

var _map: Minimap
var _regions: VBoxContainer


func _init() -> void:
	super._init()
	window_title = "Карта"
	panel_size = Vector2(1440, 840)
	full_screen = true
	uses_nav = true


func _build(_ctx: Variant) -> void:
	var rd := GameDB.get_region(GameState.current_region)
	title_label.text = "Карта: " + (rd.display_name if rd else "Этерия")
	var w: Node = game_ui.get("world")
	if w and w.get("map_title") != null:
		title_label.text = "Карта: " + str(w.get("map_title"))
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var h := UiTheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiTheme.box(Color(0.04, 0.03, 0.10), UiTheme.FRAME, 2, 16, 6, 6))
	h.add_child(frame)
	_map = Minimap.new()
	_map.full_map = true
	_map.world = game_ui.get("world")
	_map.process_mode = Node.PROCESS_MODE_ALWAYS
	frame.add_child(_map)
	# side column scrolls so the window fits short (phone) screens
	var side_panel := UiWindow.glass_panel(14)
	h.add_child(side_panel)
	var side_outer := UiTheme.vbox(8)
	side_outer.custom_minimum_size.x = 380
	side_panel.add_child(side_outer)
	var side_sc := ScrollContainer.new()
	side_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_outer.add_child(side_sc)
	var side := UiTheme.vbox(8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_sc.add_child(side)
	side.add_child(UiTheme.label("Легенда", 22, UiTheme.GOLD, &"title"))
	var legend := UiTheme.rich()
	legend.text = "[color=#fff2c0]▲[/color] Вы   [color=#ff4030]●[/color] Враги   [color=#ff8c1a]●[/color] Элита\n[color=#4ce666]●[/color] Жители ([color=#ffd633]![/color] задание, [color=#80e6ff]?[/color] сдать)\n[color=#ffbf33]■[/color] Сундуки   [color=#b399ff]●[/color] Подземелье   [color=#ff4d33]●[/color] Босс   [color=#73ccff]◆[/color] Телепорт"
	side.add_child(legend)
	side.add_child(UiTheme.hsep())
	side.add_child(UiTheme.label("Этерия", 24, UiTheme.GOLD, &"title"))
	_regions = UiTheme.vbox(6)
	side.add_child(_regions)
	for r in GameDB.regions_sorted():
		var unlocked := GameState.unlocked_regions.has(r.id)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiTheme.box(Color(r.color.darkened(0.75), 0.9) if unlocked else Color(0.08, 0.08, 0.08, 0.9), r.color if unlocked else Color(0.3, 0.3, 0.3), 2, 8, 0, 8))
		var l := UiTheme.rich()
		var here := r.id == GameState.current_region
		l.text = "[b][color=#%s]%s[/color][/b]  [color=#b0a890]ур. %d–%d[/color]%s\n[color=#8a8476]%s[/color]" % [
			UiTheme.color_hex(r.color.lerp(Color.WHITE, 0.3)) if unlocked else "777777", r.display_name, r.min_level, r.max_level,
			"  [color=#6fe86f]· вы здесь[/color]" if here else ("" if unlocked else "  [color=#ff6a60]· закрыто[/color]"),
			("Босс: " + r.boss_name) if r.boss_name != "" else ""]
		p.add_child(l)
		_regions.add_child(p)
	var tp := UiTheme.button("Телепортация…", func() -> void:
		var pl := game_ui.get("world").get("player") as Player if game_ui.get("world") else null
		if pl and pl.is_in_combat():
			notify(Travel.COMBAT_BLOCK)
			return
		game_ui.call("replace_window", &"teleport", null), Vector2(0, 52), 19)
	tp.name = "TeleportButton"
	side_outer.add_child(tp)
	var zoom_row := UiTheme.hbox(8)
	side_outer.add_child(zoom_row)
	zoom_row.add_child(UiTheme.button("−", func() -> void: _map.zoom = clampf(_map.zoom - 0.25, 1.0, 3.0), Vector2(60, 46)))
	zoom_row.add_child(UiTheme.button("+", func() -> void: _map.zoom = clampf(_map.zoom + 0.25, 1.0, 3.0), Vector2(60, 46)))
	zoom_row.add_child(UiTheme.label("Масштаб", 18, UiTheme.TEXT_DIM))
