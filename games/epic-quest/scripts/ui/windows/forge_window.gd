extends UiWindow
## Blacksmith forge (upgrade +1…+10, salvage into materials, craft gear) and
## the alchemist's table (brew potions / trinkets). Rules: RecipeBook.

var station: StringName = &"forge"
var _tabs: TabBar
var picked: Array[ItemInstance] = []   ## salvage tab: every ticked item
var _mode := 0                 ## forge: 0 upgrade, 1 salvage, 2 craft; alchemy: 2 craft
var _grid: GridContainer
var _slots: Array[ItemSlot] = []
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _grid_scroll: ScrollContainer
var _details: RichTextLabel
var _actions: VBoxContainer
var _selected: ItemInstance
var _recipe: Dictionary = {}
var _gold: Label


func _init() -> void:
	super._init()
	panel_size = Vector2(1380, 820)


func _build(ctx: Variant) -> void:
	var d: Dictionary = ctx if ctx is Dictionary else {}
	station = d.get("station", &"forge")
	var npc := d.get("npc") as Npc
	title_label.text = ("Кузница" if station == &"forge" else "Алхимический стол") + ((" — " + npc.display_name) if npc else "")
	var top := UiTheme.hbox(10)
	body.add_child(top)
	_tabs = TabBar.new()
	_tabs.add_theme_font_size_override("font_size", UiTheme.fs(20))
	if station == &"forge":
		_tabs.add_tab("Улучшение")
		_tabs.add_tab("Разбор")
		_tabs.add_tab("Ковка")
	else:
		_tabs.add_tab("Рецепты")
		_mode = 2
	_tabs.tab_changed.connect(func(i: int) -> void:
		_mode = i if station == &"forge" else 2
		_selected = null
		picked.clear()
		_recipe = {}
		refresh())
	top.add_child(_tabs)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_gold = UiTheme.label("", 22, UiTheme.GOLD, &"bold")
	top.add_child(_gold)
	var h := UiTheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var gl: Array = UiWindow.item_grid(grid_columns(9, 480.0 + 110.0))
	_grid_scroll = gl[0]
	_grid = gl[1]
	h.add_child(_grid_scroll)
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(_list_scroll)
	_list_box = UiTheme.vbox(6)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_list_box)
	var det := PanelContainer.new()
	det.custom_minimum_size.x = 480
	det.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT, UiTheme.GOLD_DIM, 2, 10, 2, 12))
	h.add_child(det)
	var dv := UiTheme.vbox(8)
	det.add_child(dv)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dv.add_child(ds)
	_details = UiTheme.rich()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_details)
	_actions = UiTheme.vbox(8)
	dv.add_child(_actions)
	refresh()


func _equipment_list(include_worn: bool) -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	if include_worn:
		for s in GameState.SLOTS:
			var w: ItemInstance = GameState.equipment.get(s)
			if w:
				out.append(w)
	for it in GameState.inventory.items:
		if it.data() and it.data().is_equipment():
			out.append(it)
	return out


func refresh() -> void:
	_gold.text = "Золото: %d" % GameState.gold
	var craft := _mode == 2
	_grid_scroll.visible = not craft
	_list_scroll.visible = craft
	if craft:
		_fill_recipes()
	else:
		var items := _equipment_list(_mode == 0)
		var cells := maxi(items.size(), 36)
		while _slots.size() < cells:
			var s := ItemSlot.new(80.0)
			s.slot_pressed.connect(func(sl: ItemSlot) -> void:
				if sl.item:
					toggle_pick(sl.item)
					Audio.play(&"click", 0.05, -10.0)
					refresh())
			_grid.add_child(s)
			_slots.append(s)
		for i in _slots.size():
			var it: ItemInstance = items[i] if i < items.size() else null
			_slots[i].visible = i < cells
			_slots[i].set_item(it)
			_slots[i].selected = it != null and (picked.has(it) if _mode == 1 else it == _selected)
		if _selected and not items.has(_selected):
			_selected = null
		for p in picked.duplicate():
			if not items.has(p):
				picked.erase(p)
	_show_details()


func _fill_recipes() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	for r in RecipeBook.for_station(station):
		var d := GameDB.get_item(r["id"])
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 76)
		row.focus_mode = Control.FOCUS_NONE
		row.toggle_mode = true
		row.button_pressed = not _recipe.is_empty() and _recipe["id"] == r["id"]
		var hb := UiTheme.hbox(10)
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(hb)
		var icon := IconView.new()
		icon.custom_minimum_size = Vector2(60, 60)
		icon.icon_id = d.icon
		icon.tint = d.tint
		var rr: Vector2i = r.get("rarity", Vector2i(d.min_rarity, d.min_rarity))
		icon.rarity = rr.x
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(icon)
		var lv := UiTheme.vbox(2)
		lv.alignment = BoxContainer.ALIGNMENT_CENTER
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lv)
		var qty := int(r.get("qty", 1))
		lv.add_child(UiTheme.label(d.display_name + ((" ×%d" % qty) if qty > 1 else ""), 20, Rarity.color(rr.x), &"bold"))
		var ok := RecipeBook.can_afford(r["mats"], int(r["gold"]))
		lv.add_child(UiTheme.label("Можно создать" if ok else "Не хватает материалов", 15, UiTheme.GOOD if ok else UiTheme.TEXT_DIM))
		var rec: Dictionary = r
		row.pressed.connect(func() -> void:
			_recipe = rec
			Audio.play(&"click", 0.05, -10.0)
			refresh())
		_list_box.add_child(row)


func _show_details() -> void:
	for c in _actions.get_children():
		c.queue_free()
	match _mode:
		0:
			if _selected == null:
				_details.text = "[color=#b0a890]Выберите надетый предмет или вещь из сумки. Каждое улучшение усиливает базовые характеристики на 8%%. Максимум: +%d.[/color]" % RecipeBook.MAX_UPGRADE
				return
			var s := ItemTooltip.describe(_selected, false)
			if _selected.upgrade >= RecipeBook.MAX_UPGRADE:
				_details.text = s + "\n\n[color=#f5cc6a]Предмет улучшен до предела.[/color]"
				return
			var cost := RecipeBook.upgrade_cost(_selected)
			s += "\n\n[b]Улучшение до +%d[/b]\n%s" % [_selected.upgrade + 1, RecipeBook.mats_text(cost["mats"], int(cost["gold"]))]
			_details.text = s
			var b := UiTheme.button("Улучшить до +%d" % (_selected.upgrade + 1), _upgrade, Vector2(0, 54))
			b.disabled = not RecipeBook.can_afford(cost["mats"], int(cost["gold"]))
			_actions.add_child(b)
		1:
			if picked.is_empty():
				_details.text = "[color=#b0a890]Разберите ненужное снаряжение на материалы для улучшений и ковки. Нажимайте на предметы, чтобы отметить сразу несколько. Надетые предметы разобрать нельзя.[/color]"
				var bu := UiTheme.button("Отметить ненужное", func() -> void:
					for it: ItemInstance in GameState.inventory.items:
						if GameState.is_unneeded(it) and not picked.has(it):
							picked.append(it)
					if picked.is_empty():
						notify("Ненужного снаряжения нет", UiTheme.TEXT_DIM)
					refresh(), Vector2(0, 48), 17)
				_actions.add_child(bu)
				return
			var res := {}
			for it in picked:
				var r1 := RecipeBook.salvage_result(it)
				for m: StringName in r1:
					res[m] = int(res.get(m, 0)) + int(r1[m])
			if picked.size() == 1:
				_details.text = ItemTooltip.describe(picked[0], false) + "\n\n[b]Вы получите:[/b]\n" + _mats_plain(res)
			else:
				var names: Array[String] = []
				for it in picked:
					names.append("[color=#%s]%s[/color]" % [Rarity.color(it.rarity).to_html(false), it.display_name()])
				_details.text = "[b]Отмечено предметов: %d[/b]\n%s\n\n[b]Вы получите:[/b]\n%s" % [picked.size(), "\n".join(names), _mats_plain(res)]
			var bs := UiTheme.button("Разобрать (%d шт.)" % picked.size() if picked.size() > 1 else "Разобрать", _salvage, Vector2(0, 54))
			bs.name = "SalvagePicked"
			_actions.add_child(bs)
			var row := UiTheme.hbox(8)
			_actions.add_child(row)
			var ball := UiTheme.button("Отметить всё", func() -> void:
				for it: ItemInstance in GameState.inventory.items:
					if it.data() and it.data().is_equipment() and not picked.has(it):
						picked.append(it)
				refresh(), Vector2(0, 46), 16)
			ball.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(ball)
			var bclr := UiTheme.button("Снять отметки", func() -> void:
				picked.clear()
				_selected = null
				refresh(), Vector2(0, 46), 16)
			bclr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(bclr)
		2:
			if _recipe.is_empty():
				_details.text = "[color=#b0a890]Выберите рецепт слева. Качество созданного снаряжения определяется случайно в пределах указанной редкости.[/color]"
				return
			var d := GameDB.get_item(_recipe["id"])
			var preview := ItemInstance.make(d.id, int(_recipe.get("qty", 1)))
			var rr: Vector2i = _recipe.get("rarity", Vector2i(d.min_rarity, d.min_rarity))
			preview.rarity = rr.x
			var s2 := ItemTooltip.describe(preview, false)
			if d.is_equipment():
				s2 += "\n[color=#b0a890]Редкость: %s – %s, характеристики случайны.[/color]" % [Rarity.display_name(rr.x), Rarity.display_name(rr.y)]
			s2 += "\n\n[b]Нужно:[/b]\n" + RecipeBook.mats_text(_recipe["mats"], int(_recipe["gold"]))
			_details.text = s2
			var b2 := UiTheme.button("Создать", _craft, Vector2(0, 54))
			b2.disabled = not RecipeBook.can_afford(_recipe["mats"], int(_recipe["gold"]))
			_actions.add_child(b2)


func _mats_plain(mats: Dictionary) -> String:
	var parts: Array[String] = []
	for m: StringName in mats:
		var d := GameDB.get_item(m)
		parts.append("%s ×%d" % [d.display_name if d else String(m), int(mats[m])])
	return "[color=#6fe86f]%s[/color]" % ", ".join(parts)


func _upgrade() -> void:
	var cost := RecipeBook.upgrade_cost(_selected)
	if not RecipeBook.can_afford(cost["mats"], int(cost["gold"])):
		return
	RecipeBook.pay(cost["mats"], int(cost["gold"]))
	_selected.upgrade += 1
	GameState.mark_dirty()
	if GameState.equipment.values().has(_selected):
		EventBus.equipment_changed.emit()
	GameState.inventory.changed.emit()
	Audio.play(&"forge")
	notify("%s улучшен до +%d!" % [_selected.data().display_name, _selected.upgrade], UiTheme.GOLD)
	SaveManager.save_game()
	refresh()


## Salvage tab: a tap ticks / unticks the item; other tabs select one item.
func toggle_pick(it: ItemInstance) -> void:
	if _mode != 1:
		_selected = it
		return
	if picked.has(it):
		picked.erase(it)
		_selected = picked.back() if picked.size() > 0 else null
	else:
		picked.append(it)
		_selected = it


func _salvage() -> void:
	if picked.is_empty() and _selected:
		picked.append(_selected)
	var items := picked.duplicate()
	if items.is_empty():
		return
	var res := {}
	for it: ItemInstance in items:
		var r1 := RecipeBook.salvage_result(it)
		GameState.inventory.remove(it)
		for m: StringName in r1:
			res[m] = int(res.get(m, 0)) + int(r1[m])
	for m: StringName in res:
		var mi := ItemInstance.make(m, int(res[m]))
		if mi and not GameState.inventory.add(mi):
			GameState.stash.add(mi)
	Audio.play(&"chop")
	if items.size() == 1:
		notify("Разобрано: %s" % (items[0] as ItemInstance).display_name(), UiTheme.TEXT)
	else:
		notify("Разобрано предметов: %d" % items.size(), UiTheme.TEXT)
	picked.clear()
	_selected = null
	refresh()


func _craft() -> void:
	var r := _recipe
	if not RecipeBook.can_afford(r["mats"], int(r["gold"])):
		return
	if GameState.inventory.is_full():
		notify("Инвентарь переполнен")
		return
	RecipeBook.pay(r["mats"], int(r["gold"]))
	var d := GameDB.get_item(r["id"])
	var it: ItemInstance
	if d.is_equipment():
		var rr: Vector2i = r.get("rarity", Vector2i(d.min_rarity, d.min_rarity))
		var rarity := rr.x
		for i in rr.y - rr.x:
			if randf() < 0.3:
				rarity += 1
		it = LootGenerator.create(d.id, GameState.level, rarity)
	else:
		it = ItemInstance.make(d.id, int(r.get("qty", 1)))
	if it and GameState.inventory.add(it):
		EventBus.item_looted.emit(it)
	Audio.play(&"forge" if station == &"forge" else &"potion")
	refresh()
