extends UiWindow
## Character & inventory (docs/ui_reference/inventory.png): hero plate in the
## header, painted full-body hero on a rune circle between the equipment
## slots (6 left, 5 right; a "3D" toggle shows the live model wearing the
## gear), the key stats block, and the bag with icon tabs, a 5-column grid of
## large cells, capacity counter and actions.
## "Персонаж" (window id `character`) = hero + bag; "Инвентарь" = the item
## details pane + a wider bag. The full stats sheet opens from the stats block.

const LEFT_SLOTS: Array[StringName] = [&"helmet", &"shoulders", &"chest", &"gloves", &"legs", &"boots"]
const RIGHT_SLOTS: Array[StringName] = [&"main_hand", &"off_hand", &"necklace", &"ring_1", &"ring_2"]
const PLACEHOLDERS := {&"helmet": &"helmet", &"shoulders": &"cape", &"chest": &"chest", &"gloves": &"gloves", &"legs": &"legs",
	&"boots": &"boots", &"necklace": &"amulet", &"ring_1": &"ring", &"ring_2": &"ring", &"main_hand": &"sword", &"off_hand": &"shield"}
const FILTERS := [["Все", "all", &"filter_all"], ["Оружие", "weapon", &"sword"], ["Броня", "armor", &"armor"],
	["Аксессуары", "accessory", &"ring"], ["Расходники", "consumable", &"potion"], ["Материалы", "material", &"material"]]

var start_tab := 0                 ## 1 = opened as the character sheet ("Персонаж")
var _preview: CharacterPreview
var _art: TextureRect
var _art_stack: Control
var _view_btn: Button
var _equip_slots: Dictionary = {}
var _grid: GridContainer
var _bag_slots: Array[ItemSlot] = []
var _cell := 110.0
var _filter := "all"
var _filter_buttons: Array[Button] = []
var _selected: ItemInstance
var _selected_slot: StringName = &""
var _details_card: PanelContainer
var _details: RichTextLabel
var _detail_icon: IconView
var _detail_name: Label
var _actions: HBoxContainer
var _capacity_label: Label
var _drop_btn: Button
var _power_label: Label
var _stat_values: Dictionary = {}
var _doll_page: Control
var _stats_page: ScrollContainer
var _stats_text: RichTextLabel
var _stats_btn: Button


func _init() -> void:
	super._init()
	window_title = "Инвентарь"
	full_screen = true
	uses_nav = true
	help_text = "[b]Касание[/b] по предмету — описание и сравнение с надетым.\n[b]Двойное касание[/b] — быстро надеть или использовать.\n[b]«Надеть лучшее»[/b] надевает самые сильные подходящие вещи.\nКнопка [b]3D[/b] над героем показывает живую модель в надетом снаряжении (её можно вращать)."


func _character_mode() -> bool:
	return start_tab == 1


## The character window shows the hero plate instead of a plain title.
func _build_header_plate() -> Control:
	var plate := PanelContainer.new()
	plate.name = "TitlePlate"
	plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var hp := HeroPlate.new(true, 72.0 if is_compact() else 84.0, 240.0 if is_compact() else 300.0)
	plate.add_child(hp)
	title_label = UiTheme.label(window_title, 1)   # kept for API compatibility, not shown
	title_label.visible = false
	plate.add_child(title_label)
	return plate


func _build(_ctx: Variant) -> void:
	window_title = "Персонаж" if _character_mode() else "Инвентарь"
	title_label.text = window_title
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var main := UiTheme.hbox(14)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(main)
	var avail_w := available_width()
	var avail_h := available_height()
	# ------------------------------------------------------------ left panel
	var left := UiWindow.glass_panel(14)
	left.name = "CharacterPanel"
	main.add_child(left)
	var lv := UiTheme.vbox(10)
	left.add_child(lv)
	var stats_block := _build_stats_block()
	lv.add_child(stats_block)   # measured with the real theme / text scale
	var stats_h := maxf(stats_block.get_combined_minimum_size().y, 3.0 * (UiTheme.fs(19) + 10.0) + UiTheme.fs(17) + 40.0)
	lv.remove_child(stats_block)
	var eq_h := avail_h - 28.0 - stats_h - 10.0
	var slot := clampf(floorf((eq_h - 5.0 * 6.0) / 6.0), 54.0, 88.0)
	var art_w := clampf(avail_w * 0.24, 200.0, 380.0)
	var left_w := slot * 2.0 + 16.0 + art_w + 28.0
	_build_details_card()
	if _character_mode():
		left.custom_minimum_size.x = left_w
		_doll_page = _build_doll(slot, art_w)
		_doll_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lv.add_child(_doll_page)
		_stats_page = _build_stats_page()
		_stats_page.visible = false
		lv.add_child(_stats_page)
		lv.add_child(stats_block)
	else:
		# inventory mode: the item details are the left pane
		left.custom_minimum_size.x = clampf(avail_w * 0.34, 330.0, 520.0)
		left_w = left.custom_minimum_size.x
		_details_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lv.add_child(_details_card)
		_stats_page = _build_stats_page()
		_stats_page.visible = false
		lv.add_child(_stats_page)
		lv.add_child(stats_block)
	# ------------------------------------------------------------ right panel: bag
	var right := UiWindow.glass_panel(12)
	right.name = "BagPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(right)
	var right_stack := Control.new()   # bag + floating details card (character mode)
	right_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(right_stack)
	var rv := UiTheme.vbox(10)
	rv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right_stack.add_child(rv)
	var right_inner := avail_w - left_w - 14.0 - 24.0
	rv.add_child(_build_tabs())
	var cols := 5
	_cell = floorf((right_inner - 16.0 - (cols - 1) * 8.0) / cols)
	if _cell > 150.0:
		cols = clampi(int((right_inner - 16.0 + 8.0) / 138.0), 5, 12)
		_cell = floorf((right_inner - 16.0 - (cols - 1) * 8.0) / cols)
	_cell = clampf(_cell, 76.0, 150.0)
	var gl: Array = UiWindow.item_grid(cols)
	rv.add_child(gl[0])
	_grid = gl[1]
	rv.add_child(_build_footer())
	right_stack.custom_minimum_size = rv.get_combined_minimum_size()
	if _character_mode():
		_details_card.visible = false
		_details_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_details_card.offset_left = 4
		_details_card.offset_right = -4
		_details_card.offset_bottom = -64
		_details_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		right_stack.add_child(_details_card)
	GameState.inventory.changed.connect(refresh)
	EventBus.equipment_changed.connect(_on_equipment_changed)
	refresh()


func _exit_tree() -> void:
	if GameState.inventory.changed.is_connected(refresh):
		GameState.inventory.changed.disconnect(refresh)
	if EventBus.equipment_changed.is_connected(_on_equipment_changed):
		EventBus.equipment_changed.disconnect(_on_equipment_changed)
	for it in GameState.inventory.items:
		it.is_new = false


# =================================================================== building
func _build_doll(slot: float, art_w: float) -> Control:
	var eq := UiTheme.hbox(8)
	var lcol := UiTheme.vbox(6)
	lcol.alignment = BoxContainer.ALIGNMENT_CENTER
	eq.add_child(lcol)
	for s in LEFT_SLOTS:
		lcol.add_child(_make_equip_slot(s, slot))
	_art_stack = Control.new()
	_art_stack.name = "HeroStage"
	_art_stack.custom_minimum_size = Vector2(art_w, slot * 6.0 + 30.0)
	_art_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art_stack.clip_contents = true
	eq.add_child(_art_stack)
	var stage_bg := Panel.new()
	stage_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_bg.add_theme_stylebox_override("panel", UiTheme.inset(16, 0))
	stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_stack.add_child(stage_bg)
	var circle := RuneCircle.new()
	circle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art_stack.add_child(circle)
	var gender := String(GameState.appearance.get("gender", "female"))
	_art = Portraits.art_view(GameState.class_id, gender)
	if _art:
		_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art.offset_top = 6
		_art.offset_bottom = -4
		_art_stack.add_child(_art)
	_view_btn = UiTheme.icon_button(&"cube", "3D", _toggle_3d, Vector2(76, 40), 15, false, 20.0)
	_view_btn.name = "View3D"
	_view_btn.tooltip_text = "Показать 3D-модель в надетом снаряжении"
	_view_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_view_btn.offset_left = -84
	_view_btn.offset_top = 8
	_view_btn.offset_right = -8
	_view_btn.offset_bottom = 48
	_view_btn.toggle_mode = true
	_art_stack.add_child(_view_btn)
	if _art == null:
		_toggle_3d.call_deferred()
	var rcol := UiTheme.vbox(6)
	rcol.alignment = BoxContainer.ALIGNMENT_CENTER
	eq.add_child(rcol)
	for s in RIGHT_SLOTS:
		rcol.add_child(_make_equip_slot(s, slot))
	return eq


## Painted art <-> live 3D model (created on first use: it costs a viewport).
func _toggle_3d() -> void:
	if _preview == null:
		_preview = CharacterPreview.new()
		_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art_stack.add_child(_preview)
		_art_stack.move_child(_preview, _view_btn.get_index())
		_preview.show_hero(GameState.appearance, GameState.class_id, GameState.equipment)
		_preview.visible = false
	var show3d := not _preview.visible
	_preview.visible = show3d
	if _art:
		_art.visible = not show3d
	_view_btn.set_pressed_no_signal(show3d)
	var l := _view_btn.find_children("*", "Label", true, false)
	if not l.is_empty():
		(l[0] as Label).text = "Арт" if show3d else "3D"


func _build_stats_block() -> Control:
	var p := PanelContainer.new()
	p.name = "StatsBlock"
	p.add_theme_stylebox_override("panel", UiTheme.inset(14, 10))
	var v := UiTheme.vbox(6)
	p.add_child(v)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var cd := GameState.class_data()
	var magic := cd != null and cd.primary_attribute == Stats.INTELLECT
	var rows := [[&"sword", "МАГ" if magic else "АТК", Stats.SPELL_POWER if magic else Stats.ATTACK], [&"crit", "КРИТ.Ш", Stats.CRIT_CHANCE],
		[&"shield", "ЗАЩ", Stats.ARMOR], [&"burst", "КРИТ.УР", Stats.CRIT_DAMAGE],
		[&"boot", "СКР", Stats.MOVE_SPEED], [&"regen", "РЕГЕН", Stats.HP_REGEN]]
	for r: Array in rows:
		var h := UiTheme.hbox(8)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(UiIcon.make(r[0], 24, Color(0.86, 0.80, 1.0)))
		var n := UiTheme.label(String(r[1]), 17, UiTheme.TEXT_DIM, &"bold")
		n.custom_minimum_size.x = 78
		h.add_child(n)
		var val := UiTheme.label("", 19, UiTheme.TEXT, &"bold")
		h.add_child(val)
		_stat_values[r[2]] = val
		grid.add_child(h)
	var foot := UiTheme.hbox(8)
	v.add_child(foot)
	_power_label = UiTheme.label("", 17, UiTheme.GOLD, &"bold")
	_power_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_power_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(_power_label)
	_stats_btn = UiTheme.button("Все характеристики", _toggle_stats, Vector2(0, 38), 15)
	_stats_btn.name = "AllStats"
	_stats_btn.toggle_mode = true
	foot.add_child(_stats_btn)
	return p


func _build_stats_page() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = "StatsSheet"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 120
	_stats_text = UiTheme.rich()
	_stats_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_text.add_theme_font_size_override("normal_font_size", UiTheme.fs(18))
	sc.add_child(_stats_text)
	return sc


func _toggle_stats() -> void:
	var on := not _stats_page.visible
	_stats_page.visible = on
	if _doll_page:
		_doll_page.visible = not on
	elif _details_card:
		_details_card.visible = not on
	_stats_btn.set_pressed_no_signal(on)
	_stats_btn.text = "Скрыть" if on else "Все характеристики"
	if on:
		_refresh_stats()


func _build_tabs() -> Control:
	var tabs := PanelContainer.new()
	tabs.add_theme_stylebox_override("panel", UiTheme.inset(16, 6))
	var h := UiTheme.hbox(6)
	tabs.add_child(h)
	for f: Array in FILTERS:
		var fid := String(f[1])
		var b := Button.new()
		b.name = "Filter_" + fid
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = fid == _filter
		b.tooltip_text = String(f[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 74 if not is_compact() else 66)
		UiTheme.style_nav(b, 12)
		var v := UiTheme.vbox(2)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var ic := UiIcon.make(f[2], 28)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := UiTheme.label(String(f[0]), 15, UiTheme.TEXT, &"bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.pressed.connect(func() -> void:
			Audio.play(&"ui_click", 0.04, -6.0)
			_set_filter(fid))
		h.add_child(b)
		_filter_buttons.append(b)
	return tabs


func _build_footer() -> Control:
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", UiTheme.inset(14, 6))
	var h := HFlowContainer.new()   # wraps onto a second row on narrow screens
	h.add_theme_constant_override("h_separation", 8)
	h.add_theme_constant_override("v_separation", 6)
	foot.add_child(h)
	var bag := UiIcon.make(&"bag", 28)
	bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bag)
	_capacity_label = UiTheme.label("", 19, UiTheme.TEXT, &"bold")
	_capacity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_capacity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_capacity_label.clip_text = true
	_capacity_label.custom_minimum_size.x = 120
	h.add_child(_capacity_label)
	var sort := OptionButton.new()
	sort.name = "Sort"
	sort.focus_mode = Control.FOCUS_NONE
	sort.add_theme_font_size_override("font_size", UiTheme.fs(15))
	sort.add_item("Сортировка")
	for n: String in Inventory.SORT_NAMES:
		sort.add_item(n)
	sort.item_selected.connect(func(i: int) -> void:
		if i > 0:
			GameState.inventory.sort(i - 1)
			sort.select(0)
			_refresh_bag())
	h.add_child(sort)
	h.add_child(UiTheme.button("Надеть лучшее", _equip_best, Vector2(0, 42), 15))
	var ws := UiTheme.icon_button(&"material", "Мастерская", open_workshop, Vector2(0, 42), 15, false, 22.0)
	ws.name = "WorkshopButton"
	ws.tooltip_text = "Разбор вещей на материалы, создание оружия и доспехов, профессии"
	h.add_child(ws)
	_drop_btn = UiTheme.icon_button(&"trash", "Выбросить", _drop_selected, Vector2(0, 42), 15, false, 22.0)
	_drop_btn.name = "DropButton"
	h.add_child(_drop_btn)
	return foot


func _build_details_card() -> void:
	_details_card = PanelContainer.new()
	_details_card.name = "ItemDetails"
	_details_card.add_theme_stylebox_override("panel", UiTheme.glass(16, 14, 0.97))
	var v := UiTheme.vbox(8)
	_details_card.add_child(v)
	var head := UiTheme.hbox(12)
	v.add_child(head)
	_detail_icon = IconView.new()
	_detail_icon.custom_minimum_size = Vector2(72, 72)
	head.add_child(_detail_icon)
	_detail_name = UiTheme.label("", 22, UiTheme.TEXT, &"title")
	_detail_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_detail_name)
	if _character_mode():
		var x := UiTheme.button("", func() -> void:
			_selected = null
			refresh(), Vector2(44, 44), 16)
		x.name = "CloseDetails"
		x.tooltip_text = "Скрыть описание"
		var xi := UiIcon.make(&"close", 20)
		xi.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		xi.offset_left = -10
		xi.offset_top = -10
		xi.offset_right = 10
		xi.offset_bottom = 10
		x.add_child(xi)
		x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		head.add_child(x)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ds.custom_minimum_size.y = 150 if _character_mode() else 120
	v.add_child(ds)
	_details = UiTheme.rich()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_details)
	_actions = UiTheme.hbox(8)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(_actions)


func _make_equip_slot(s: StringName, px: float) -> ItemSlot:
	var slot := ItemSlot.new(px)
	slot.slot_id = s
	slot.placeholder = PLACEHOLDERS.get(s, &"")
	slot.slot_pressed.connect(_on_slot_pressed)
	_equip_slots[s] = slot
	return slot


# =================================================================== state
func _set_filter(f: String) -> void:
	_filter = f
	for i in _filter_buttons.size():
		_filter_buttons[i].set_pressed_no_signal(String(FILTERS[i][1]) == f)
	_refresh_bag()


func refresh() -> void:
	if not is_inside_tree():
		return
	for s: StringName in _equip_slots:
		(_equip_slots[s] as ItemSlot).set_item(GameState.equipment.get(s))
	_refresh_bag()
	var st := GameState.get_stats()
	for k: StringName in _stat_values:
		(_stat_values[k] as Label).text = Stats.format_value(k, float(st.get(k, 0.0)), false) if k != Stats.ATTACK and k != Stats.SPELL_POWER and k != Stats.ARMOR else str(int(st.get(k, 0.0)))
	var power := 0.0
	for s2: StringName in GameState.equipment:
		var eqi: ItemInstance = GameState.equipment[s2]
		if eqi:
			power += eqi.power()
	_power_label.text = "Сила снаряжения: %d" % int(power)
	if _selected and not _item_exists(_selected):
		_selected = null
	_show_details()
	if _stats_page and _stats_page.visible:
		_refresh_stats()


func _item_exists(it: ItemInstance) -> bool:
	return GameState.inventory.items.has(it) or GameState.equipment.values().has(it)


func _refresh_bag() -> void:
	var items := GameState.inventory.filtered(_filter)
	var cols := _grid.columns
	var min_cells := cols * 5
	var cells := maxi(GameState.inventory.capacity if _filter == "all" else ceili(items.size() / float(cols)) * cols, min_cells)
	while _bag_slots.size() < cells:
		var s := ItemSlot.new(_cell)
		s.slot_pressed.connect(_on_slot_pressed)
		_grid.add_child(s)
		_bag_slots.append(s)
	for i in _bag_slots.size():
		var slot := _bag_slots[i]
		slot.visible = i < cells
		slot.set_item(items[i] if i < items.size() else null)
		slot.selected = slot.item != null and slot.item == _selected
	_capacity_label.text = "%d / %d" % [GameState.inventory.items.size(), GameState.inventory.capacity]
	_capacity_label.add_theme_color_override("font_color", UiTheme.BAD if GameState.inventory.is_full() else UiTheme.TEXT)


func _on_slot_pressed(slot: ItemSlot) -> void:
	if slot.item == null:
		return
	if _selected == slot.item and slot.slot_id == &"":
		_primary_action()   # second tap = quick equip / use
		return
	_selected = slot.item
	_selected_slot = slot.slot_id
	slot.item.is_new = false
	if _stats_page.visible:
		_toggle_stats()
	Audio.play(&"click", 0.05, -10.0)
	_refresh_bag()
	_show_details()


func _show_details() -> void:
	for c in _actions.get_children():
		c.queue_free()
	_drop_btn.disabled = _selected == null or GameState.equipment.values().has(_selected) or _selected.data().category == ItemData.Category.QUEST
	if _selected == null:
		if _character_mode():
			_details_card.visible = false
		_detail_icon.icon_id = &"filter_all"
		_detail_icon.rarity = -1
		_detail_icon.tint = Color(1, 1, 1, 0.25)
		_detail_name.text = "Предмет не выбран"
		_details.text = "[color=#c4b8e6]Выберите предмет, чтобы увидеть характеристики и сравнение с надетым снаряжением.\nДвойное касание по предмету — быстро надеть или использовать.[/color]"
		return
	if _character_mode():
		_details_card.visible = true
	var d := _selected.data()
	var equipped := GameState.equipment.values().has(_selected)
	_detail_icon.icon_id = d.icon
	_detail_icon.tint = d.tint if d.tint != Color.WHITE else Rarity.color(_selected.rarity).lerp(Color.WHITE, 0.5)
	_detail_icon.rarity = _selected.rarity
	_detail_name.text = _selected.display_name()
	_detail_name.add_theme_color_override("font_color", Rarity.color(_selected.rarity).lerp(Color.WHITE, 0.2))
	_details.text = ItemTooltip.describe(_selected, not equipped)
	if equipped:
		_actions.add_child(UiTheme.button("Снять", func() -> void: _unequip(_selected), Vector2(150, 48)))
	elif d.is_equipment():
		var chk := GameState.can_equip(_selected)
		var b := UiTheme.gold_button("Надеть", _primary_action, Vector2(160, 48))
		b.disabled = not chk["ok"]
		if not chk["ok"]:
			b.tooltip_text = String(chk["msg"])
		_actions.add_child(b)
		var sv := UiTheme.button("Разобрать", salvage_selected, Vector2(150, 48))
		sv.name = "SalvageSelected"
		var mats := Crafting.salvage_result(_selected)
		var parts: Array[String] = []
		for m: StringName in mats:
			var md := GameDB.get_item(m)
			parts.append("%s ×%d" % [md.display_name if md else String(m), int(mats[m])])
		sv.tooltip_text = "Разобрать на материалы: " + ", ".join(parts)
		_actions.add_child(sv)
	elif d.category == ItemData.Category.CONSUMABLE:
		_actions.add_child(UiTheme.gold_button("Использовать", _primary_action, Vector2(180, 48)))


func _primary_action() -> void:
	if _selected == null:
		return
	var d := _selected.data()
	if d.is_equipment():
		var res := GameState.equip(_selected)
		if not res["ok"]:
			notify(String(res["msg"]))
		else:
			Audio.play(&"equip", 0.05, -4.0)
			if _preview:
				_preview.play(&"Interact")
	elif d.category == ItemData.Category.CONSUMABLE:
		var p: Player = game_ui.get("world").get("player") if game_ui else null
		if p and p.combat.consume_item(_selected):
			if not GameState.inventory.items.has(_selected):
				_selected = null
		else:
			notify("Пока нельзя использовать", UiTheme.TEXT_DIM)
	refresh()


## Dismantles the selected bag item into materials (Crafting rules).
func salvage_selected() -> void:
	if _selected == null or not Crafting.can_salvage(_selected):
		return
	var it := _selected
	var res := Crafting.salvage([it])
	var parts: Array[String] = []
	for m: StringName in res:
		var md := GameDB.get_item(m)
		parts.append("%s ×%d" % [md.display_name if md else String(m), int(res[m])])
	Audio.play(&"chop")
	notify("Разобрано: %s → %s" % [it.display_name(), ", ".join(parts)], UiTheme.TEXT)
	_selected = null
	refresh()


func open_workshop() -> void:
	if game_ui:
		game_ui.call("open_window", &"workshop", {"tab": 0})


func _unequip(it: ItemInstance) -> void:
	for s: StringName in GameState.equipment:
		if GameState.equipment[s] == it:
			if GameState.unequip(s):
				Audio.play(&"equip", 0.05, -4.0)
			break
	refresh()


func _drop_selected() -> void:
	if _selected == null or GameState.equipment.values().has(_selected):
		return
	var it := _selected
	if it.data().category == ItemData.Category.QUEST:
		notify("Предмет задания выбросить нельзя", UiTheme.TEXT_DIM)
		return
	GameState.inventory.remove(it)
	var p: Player = game_ui.get("world").get("player") if game_ui else null
	if p:
		var drop := LootDrop.spawn_item(p.global_position + p.facing() * 0.8, it)
		if drop:
			drop.no_auto_pickup = true
	notify("Выброшено: " + it.display_name(), UiTheme.TEXT_DIM)
	_selected = null
	refresh()


func _equip_best() -> void:
	var changed := 0
	for it: ItemInstance in GameState.inventory.items.duplicate():
		var d := it.data()
		if d == null or not d.is_equipment() or not GameState.can_equip(it)["ok"]:
			continue
		var cur := GameState.compare_target(it)
		var target_slot := GameState.slot_for(it)
		if GameState.equipment.get(target_slot) == null or (cur and it.power() > cur.power() + 0.5):
			if GameState.equip(it)["ok"]:
				changed += 1
	notify("Надето предметов: %d" % changed if changed > 0 else "Лучшее уже надето", UiTheme.GOOD if changed > 0 else UiTheme.TEXT_DIM)
	if changed > 0:
		Audio.play(&"equip")
	refresh()


func _on_equipment_changed() -> void:
	if _preview:
		_preview.refresh_equipment(GameState.equipment)
	refresh()


func _refresh_stats() -> void:
	var st := GameState.get_stats()
	var cd := GameState.class_data()
	var s := "[font_size=24][b][color=#f7cf62]%s[/color][/b][/font_size]\n" % GameState.hero_name
	s += "[color=#c4b8e6]%s · уровень %d · опыт %d / %d[/color]\n\n" % [cd.display_name if cd else "", GameState.level, GameState.xp, Progression.xp_to_next(GameState.level)]
	s += "[b][color=#cdb6ff]Атрибуты[/color][/b]\n"
	for k: StringName in [Stats.STRENGTH, Stats.AGILITY, Stats.INTELLECT, Stats.VITALITY]:
		var primary := cd and cd.primary_attribute == k
		s += "%s: [b]%d[/b]%s\n" % [Stats.display_name(k), int(st.get(k, 0.0)), "  [color=#f7cf62](основной)[/color]" if primary else ""]
	s += "\n[b][color=#cdb6ff]Бой[/color][/b]\n"
	for k2: StringName in [Stats.ATTACK, Stats.SPELL_POWER, Stats.CRIT_CHANCE, Stats.CRIT_DAMAGE, Stats.ATTACK_SPEED, Stats.CDR, Stats.LIFESTEAL]:
		s += "%s: [b]%s[/b]\n" % [Stats.display_name(k2), Stats.format_value(k2, float(st.get(k2, 0.0)), false)]
	s += "\n[b][color=#cdb6ff]Защита[/color][/b]\n"
	for k3: StringName in [Stats.MAX_HP, Stats.MAX_MP, Stats.ARMOR, Stats.DODGE, Stats.HP_REGEN, Stats.MP_REGEN, Stats.FIRE_RES, Stats.ICE_RES, Stats.LIGHTNING_RES, Stats.POISON_RES]:
		s += "%s: [b]%s[/b]\n" % [Stats.display_name(k3), Stats.format_value(k3, float(st.get(k3, 0.0)), false)]
	s += "\n[b][color=#cdb6ff]Прочее[/color][/b]\n"
	for k4: StringName in [Stats.MOVE_SPEED, Stats.MAGIC_FIND, Stats.GOLD_FIND]:
		s += "%s: [b]%s[/b]\n" % [Stats.display_name(k4), Stats.format_value(k4, float(st.get(k4, 0.0)), false)]
	var any_set := false
	for set_id: StringName in GameDB.sets:
		var n := GameState.set_bonus_count(set_id)
		if n > 0:
			if not any_set:
				s += "\n[b][color=#6fe86f]Комплекты[/color][/b]\n"
				any_set = true
			s += "%s: %d предм.\n" % [GameDB.sets[set_id]["name"], n]
	var mins := int(GameState.play_time / 60.0)
	s += "\n[color=#c4b8e6]Время в игре: %d ч %02d мин · Побеждено врагов: %d · Боссов: %d[/color]" % [mins / 60, mins % 60, GameState.kills, GameState.defeated_bosses.size()]
	_stats_text.text = s

