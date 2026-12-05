extends UiWindow
## Farm dungeon list: six level tiers. Monsters keep coming to the hero, so he
## can stand in one spot (auto-battle) and level up. Opened from the dungeon
## gates in town, from the teleport list, or from the exit inside a dungeon.

var _list: VBoxContainer


func _init() -> void:
	super._init()
	window_title = "Подземелья"
	panel_size = Vector2(1100, 800)


func _in_dungeon() -> bool:
	var w: Node = game_ui.get("world") if game_ui else null
	return w != null and w.get("is_dungeon") == true


func _build(_ctx: Variant) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_list = UiTheme.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	refresh()


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var in_dungeon := _in_dungeon()
	if in_dungeon:
		var w: Node = game_ui.get("world")
		var t := FarmDungeons.get_tier(GameState.farm_tier)
		var stat := UiTheme.rich()
		stat.text = "[font_size=%d][b][color=#ffe7a0]Вы в подземелье: %s[/color][/b][/font_size]\nУбито за этот заход: [color=#ff9a80]%d[/color]   Получено опыта: [color=#9ae0ff]%d[/color]" % [
			UiTheme.fs(22), FarmDungeons.title(t) if not t.is_empty() else "?", int(w.get("run_kills")), int(w.get("run_xp"))]
		_list.add_child(stat)
		var leave := UiTheme.button("Вернуться в город", _leave, Vector2(380, 60), 21)
		leave.name = "LeaveDungeon"
		leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_list.add_child(leave)
		_list.add_child(UiTheme.hsep())
	var hint := UiTheme.label("Монстры выходят из врат сами и идут прямо к вам, а после гибели возвращаются через пару секунд. Встаньте в центре, включите автобой и качайтесь! Новые уровни подземелий открываются по мере роста героя.", 17, UiTheme.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(hint)
	for t2: Dictionary in FarmDungeons.TIERS:
		var open := FarmDungeons.is_open(t2)
		var here: bool = in_dungeon and GameState.farm_tier == t2["id"]
		var col: Color = t2["color"]
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiTheme.box(Color(col.darkened(0.82), 0.93) if open else Color(0.07, 0.07, 0.09, 0.9),
			col if open else Color(0.3, 0.3, 0.34), 2, 10, 0, 12))
		_list.add_child(panel)
		var h := UiTheme.hbox(14)
		panel.add_child(h)
		var info := UiTheme.rich()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lv: Vector2i = t2["levels"]
		var status := ""
		if here:
			status = "  [color=#6fe86f]· вы здесь[/color]"
		elif not open:
			status = "  [color=#ff8a70]· откроется на %d уровне[/color]" % int(t2["min_level"])
		info.text = "[font_size=%d][b][color=#%s]%s[/color][/b][/font_size]%s\n[color=#b0a890]Монстры ур. %d–%d · вход с %d ур.[/color]   [color=#8a8476]%s[/color]" % [
			UiTheme.fs(23), UiTheme.color_hex(col.lerp(Color.WHITE, 0.35)) if open else "8a8a8a", FarmDungeons.title(t2), status,
			lv.x, lv.y, int(t2["min_level"]), t2["desc"]]
		h.add_child(info)
		var id: StringName = t2["id"]
		var b := UiTheme.button("Войти" if not here else "Здесь", func() -> void: _enter(id), Vector2(170, 58), 20)
		b.name = "Dungeon_%s" % id
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = not open or here
		if not open:
			b.tooltip_text = "Нужен %d уровень" % int(t2["min_level"])
		h.add_child(b)


func _enter(id: StringName) -> void:
	var err := FarmDungeons.enter(id)
	if err != "":
		notify(err)
		return
	close()


func _leave() -> void:
	var err := FarmDungeons.leave()
	if err != "":
		notify(err)
		return
	close()
