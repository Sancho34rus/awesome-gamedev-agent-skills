extends UiWindow
## Teleport list: every region of Eteria with its waystones. Attuned stones
## (and the hub of each open region) can be travelled to; the rest show how
## to unlock them. Opened from a waystone or from the map.

var _list: VBoxContainer
var _from: Waystone


func _init() -> void:
	super._init()
	window_title = "Телепортация"
	panel_size = Vector2(1060, 760)


func _build(ctx: Variant) -> void:
	_from = ctx as Waystone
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
	var hint := UiTheme.label("Подойдите к камню телепортации, чтобы активировать его. Центр каждого открытого региона доступен всегда.", 17, UiTheme.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(hint)
	var dg := UiTheme.button("⚔  Подземелья для прокачки…", func() -> void: EventBus.open_ui.emit(&"dungeons", null), Vector2(420, 56), 19)
	dg.name = "OpenDungeons"
	dg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_list.add_child(dg)
	for r in GameDB.regions_sorted():
		var open := GameState.unlocked_regions.has(r.id)
		var playable := r.scene_path != ""
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiTheme.box(Color(r.color.darkened(0.8), 0.92) if open else Color(0.07, 0.07, 0.09, 0.9),
			r.color if open else Color(0.3, 0.3, 0.34), 2, 10, 0, 12))
		_list.add_child(panel)
		var v := UiTheme.vbox(8)
		panel.add_child(v)
		var head := UiTheme.rich()
		var status := ""
		if r.id == GameState.current_region:
			status = "  [color=#6fe86f]· вы здесь[/color]"
		elif not playable:
			status = "  [color=#8a8476]· появится в следующих обновлениях[/color]"
		elif not open:
			status = "  [color=#ff8a70]· откроется на %d уровне или после победы над боссом предыдущего региона[/color]" % r.min_level
		head.text = "[font_size=%d][b][color=#%s]%s[/color][/b][/font_size]  [color=#b0a890]ур. %d–%d[/color]%s\n[color=#8a8476]%s[/color]" % [
			UiTheme.fs(24), UiTheme.color_hex(r.color.lerp(Color.WHITE, 0.35)) if open else "8a8a8a", r.display_name, r.min_level, r.max_level, status, r.description]
		v.add_child(head)
		if not open or not playable:
			continue
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		v.add_child(flow)
		for st: Dictionary in Travel.stones(r.id):
			var known := Travel.is_known(r.id, st["id"])
			var here: bool = _from != null and _from.region_id == r.id and _from.stone_id == st["id"]
			var label: String = ("◆ " if known else "◇ ") + String(st["name"]) + ("  (здесь)" if here else "")
			var rid: StringName = r.id
			var sid: StringName = st["id"]
			var b := UiTheme.button(label, func() -> void: _travel(rid, sid), Vector2(310, 54), 18)
			b.name = "TP_%s_%s" % [rid, sid]
			b.disabled = not known or here
			if not known:
				b.tooltip_text = "Камень ещё не активирован — найдите его в мире"
			flow.add_child(b)


func _travel(region: StringName, id: StringName) -> void:
	var err := Travel.go(region, id)
	if err != "":
		notify(err)
		return
	close()
