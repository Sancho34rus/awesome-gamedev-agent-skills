extends UiWindow
## Inventory & character sheet: live 3D hero in the centre surrounded by the
## 11 equipment slots, bag grid with filters/sorting, item details with
## comparison and actions (equip/unequip/use/drop), and a full stats tab.

const LEFT_SLOTS: Array[StringName] = [&"helmet", &"shoulders", &"chest", &"gloves", &"legs", &"boots"]
const RIGHT_SLOTS: Array[StringName] = [&"necklace", &"ring_1", &"ring_2", &"main_hand", &"off_hand"]
const PLACEHOLDERS := {&"helmet": &"helmet", &"shoulders": &"cape", &"chest": &"chest", &"gloves": &"gloves", &"legs": &"legs",
	&"boots": &"boots", &"necklace": &"amulet", &"ring_1": &"ring", &"ring_2": &"ring", &"main_hand": &"sword", &"off_hand": &"shield"}
const FILTERS := [["Все", "all"], ["Оружие", "weapon"], ["Броня", "armor"], ["Украшения", "accessory"], ["Зелья", "consumable"], ["Материалы", "material"]]

var start_tab := 0
var _preview: CharacterPreview
var _equip_slots: Dictionary = {}
var _grid: GridContainer
var _bag_slots: Array[ItemSlot] = []
var _filter := "all"
var _filter_buttons: Array[Button] = []
var _selected: ItemInstance
var _selected_slot: StringName = &""
var _details: RichTextLabel
var _actions: HBoxContainer
var _capacity_label: Label
var _power_label: Label
var _tabs: TabBar
var _bag_page: Control
var _stats_page: Control
var _stats_text: RichTextLabel


func _init() -> void:
	super._init()
	window_title = "Инвентарь"
	panel_size = Vector2(1500, 860)


func _build(_ctx: Variant) -> void:
	var main := UiTheme.hbox(14)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(main)
	# ---------------------------------------------------- left: hero + equipment
	var left := UiTheme.vbox(8)
	left.custom_minimum_size.x = 610
	main.add_child(left)
	var eq := UiTheme.hbox(8)
	eq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(eq)
	var lcol := UiTheme.vbox(8)
	lcol.alignment = BoxContainer.ALIGNMENT_CENTER
	eq.add_child(lcol)
	for s in LEFT_SLOTS:
		lcol.add_child(_make_equip_slot(s))
	var preview_frame := PanelContainer.new()
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pf := UiTheme.box(Color(0.06, 0.09, 0.2, 0.9), UiTheme.FRAME_DIM, 2, 12, 8, 0)
	preview_frame.add_theme_stylebox_override("panel", pf)
	eq.add_child(preview_frame)
	var bg := TextureRect.new()
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.28, 0.22, 0.16))
	g.set_color(1, Color(0.06, 0.05, 0.06))
	grad.gradient = g
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.45)
	grad.fill_to = Vector2(1.0, 1.0)
	bg.texture = grad
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(bg)
	_preview = CharacterPreview.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_child(_preview)
	_preview.show_hero(GameState.appearance, GameState.class_id, GameState.equipment)
	var rcol := UiTheme.vbox(8)
	rcol.alignment = BoxContainer.ALIGNMENT_CENTER
	eq.add_child(rcol)
	for s in RIGHT_SLOTS:
		rcol.add_child(_make_equip_slot(s))
	_power_label = UiTheme.label("", 20, UiTheme.GOLD, &"title")
	_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # large text: wrap instead of widening the window
	_power_label.custom_minimum_size.x = 300
	left.add_child(_power_label)
	# ---------------------------------------------------- right: tabs
	var right := UiTheme.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(right)
	_tabs = TabBar.new()
	_tabs.add_tab("Сумка")
	_tabs.add_tab("Характеристики")
	_tabs.add_theme_font_size_override("font_size", UiTheme.fs(20))
	_tabs.tab_changed.connect(_on_tab)
	right.add_child(_tabs)
	_bag_page = UiTheme.vbox(8)
	_bag_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_bag_page)
	# wraps onto a second line on narrow (phone / large UI scale) screens
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation", 6)
	filters.add_theme_constant_override("v_separation", 6)
	_bag_page.add_child(filters)
	for f: Array in FILTERS:
		var fid := String(f[1])
		var b := UiTheme.button(String(f[0]), func() -> void: _set_filter(fid), Vector2(0, 40), 16)
		b.toggle_mode = true
		b.button_pressed = fid == _filter
		filters.add_child(b)
		_filter_buttons.append(b)
	var sort := OptionButton.new()
	sort.focus_mode = Control.FOCUS_NONE
	sort.add_theme_font_size_override("font_size", UiTheme.fs(16))
	sort.add_item("Сортировка…")
	for n: String in Inventory.SORT_NAMES:
		sort.add_item(n)
	sort.item_selected.connect(func(i: int) -> void:
		if i > 0:
			GameState.inventory.sort(i - 1)
			sort.select(0)
			_refresh_bag())
	filters.add_child(sort)
	var gl: Array = UiWindow.item_grid(grid_columns(9, 610.0 + 150.0))
	_bag_page.add_child(gl[0])
	_grid = gl[1]
	var foot := UiTheme.hbox(8)
	_bag_page.add_child(foot)
	_capacity_label = UiTheme.label("", 17, UiTheme.TEXT_DIM)
	_capacity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_capacity_label)
	foot.add_child(UiTheme.button("Надеть лучшее", _equip_best, Vector2(0, 40), 16))
	# details
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT, UiTheme.GOLD_DIM, 2, 10, 2, 12))
	det.custom_minimum_size.y = 250
	_bag_page.add_child(det)
	var dv := UiTheme.vbox(8)
	det.add_child(dv)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dv.add_child(ds)
	_details = UiTheme.rich()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_details)
	_actions = UiTheme.hbox(8)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	dv.add_child(_actions)
	# stats page
	_stats_page = ScrollContainer.new()
	_stats_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(_stats_page as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_stats_page)
	_stats_text = UiTheme.rich()
	_stats_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_text.add_theme_font_size_override("normal_font_size", UiTheme.fs(19))
	_stats_page.add_child(_stats_text)
	GameState.inventory.changed.connect(refresh)
	EventBus.equipment_changed.connect(_on_equipment_changed)
	_tabs.current_tab = start_tab
	_on_tab(start_tab)
	refresh()


func _exit_tree() -> void:
	if GameState.inventory.changed.is_connected(refresh):
		GameState.inventory.changed.disconnect(refresh)
	if EventBus.equipment_changed.is_connected(_on_equipment_changed):
		EventBus.equipment_changed.disconnect(_on_equipment_changed)
	for it in GameState.inventory.items:
		it.is_new = false


func _make_equip_slot(s: StringName) -> ItemSlot:
	var slot := ItemSlot.new(80.0)
	slot.slot_id = s
	slot.placeholder = PLACEHOLDERS.get(s, &"")
	slot.slot_pressed.connect(_on_slot_pressed)
	_equip_slots[s] = slot
	return slot


func _on_tab(i: int) -> void:
	_bag_page.visible = i == 0
	_stats_page.visible = i == 1
	title_label.text = "Инвентарь" if i == 0 else "Характеристики героя"
	if i == 1:
		_refresh_stats()


func _set_filter(f: String) -> void:
	_filter = f
	for i in _filter_buttons.size():
		_filter_buttons[i].button_pressed = String(FILTERS[i][1]) == f
	_refresh_bag()


func refresh() -> void:
	if not is_inside_tree():
		return
	for s: StringName in _equip_slots:
		(_equip_slots[s] as ItemSlot).set_item(GameState.equipment.get(s))
	_refresh_bag()
	var st := GameState.get_stats()
	var power := 0.0
	for s2: StringName in GameState.equipment:
		var eqi: ItemInstance = GameState.equipment[s2]
		if eqi:
			power += eqi.power()
	_power_label.text = "Сила снаряжения: %d\nАтака %d   ·   Броня %d   ·   Здоровье %d" % [int(power), int(st.get(Stats.ATTACK, 0.0)), int(st.get(Stats.ARMOR, 0.0)), int(st.get(Stats.MAX_HP, 0.0))]
	if _selected and not _item_exists(_selected):
		_selected = null
	_show_details()
	if _stats_page.visible:
		_refresh_stats()


func _item_exists(it: ItemInstance) -> bool:
	return GameState.inventory.items.has(it) or GameState.equipment.values().has(it)


func _refresh_bag() -> void:
	var items := GameState.inventory.filtered(_filter)
	var cells := maxi(GameState.inventory.capacity if _filter == "all" else items.size(), 36)
	while _bag_slots.size() < cells:
		var s := ItemSlot.new(76.0)
		s.slot_pressed.connect(_on_slot_pressed)
		_grid.add_child(s)
		_bag_slots.append(s)
	for i in _bag_slots.size():
		var slot := _bag_slots[i]
		slot.visible = i < cells
		slot.set_item(items[i] if i < items.size() else null)
		slot.selected = slot.item != null and slot.item == _selected
	_capacity_label.text = "Занято %d / %d   ·   Золото: %d" % [GameState.inventory.items.size(), GameState.inventory.capacity, GameState.gold]


func _on_slot_pressed(slot: ItemSlot) -> void:
	if slot.item == null:
		return
	if _selected == slot.item and slot.slot_id == &"":
		_primary_action()   # second tap = quick equip / use
		return
	_selected = slot.item
	_selected_slot = slot.slot_id
	slot.item.is_new = false
	if _tabs.current_tab != 0:
		_tabs.current_tab = 0
		_on_tab(0)
	Audio.play(&"click", 0.05, -10.0)
	_refresh_bag()
	_show_details()


func _show_details() -> void:
	for c in _actions.get_children():
		c.queue_free()
	if _selected == null:
		_details.text = "[color=#b0a890]Выберите предмет, чтобы увидеть характеристики и сравнение с надетым снаряжением.\nДвойное касание по предмету — быстро надеть или использовать.\nПеретаскивайте героя, чтобы вращать: надетые вещи сразу видны на модели.[/color]"
		return
	var equipped := GameState.equipment.values().has(_selected)
	_details.text = ItemTooltip.describe(_selected, not equipped)
	var d := _selected.data()
	if equipped:
		_actions.add_child(UiTheme.button("Снять", func() -> void: _unequip(_selected), Vector2(150, 48)))
	elif d.is_equipment():
		var chk := GameState.can_equip(_selected)
		var b := UiTheme.button("Надеть", _primary_action, Vector2(150, 48))
		b.disabled = not chk["ok"]
		if not chk["ok"]:
			b.tooltip_text = String(chk["msg"])
		_actions.add_child(b)
	elif d.category == ItemData.Category.CONSUMABLE:
		_actions.add_child(UiTheme.button("Использовать", _primary_action, Vector2(170, 48)))
	if not equipped and d.category != ItemData.Category.QUEST:
		_actions.add_child(UiTheme.button("Выбросить", _drop_selected, Vector2(150, 48)))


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
			_preview.play(&"Interact")
	elif d.category == ItemData.Category.CONSUMABLE:
		var p: Player = game_ui.get("world").get("player")
		if p and p.combat.consume_item(_selected):
			if not GameState.inventory.items.has(_selected):
				_selected = null
		else:
			notify("Пока нельзя использовать", UiTheme.TEXT_DIM)
	refresh()


func _unequip(it: ItemInstance) -> void:
	for s: StringName in GameState.equipment:
		if GameState.equipment[s] == it:
			if GameState.unequip(s):
				Audio.play(&"equip", 0.05, -4.0)
			break
	refresh()


func _drop_selected() -> void:
	if _selected == null:
		return
	var it := _selected
	GameState.inventory.remove(it)
	var p: Player = game_ui.get("world").get("player")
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
	_preview.refresh_equipment(GameState.equipment)
	refresh()


func _refresh_stats() -> void:
	var st := GameState.get_stats()
	var cd := GameState.class_data()
	var s := "[font_size=26][b][color=#f5cc6a]%s[/color][/b][/font_size]\n" % GameState.hero_name
	s += "[color=#c8bfa8]%s · уровень %d · опыт %d / %d[/color]\n\n" % [cd.display_name if cd else "", GameState.level, GameState.xp, Progression.xp_to_next(GameState.level)]
	s += "[b][color=#f5cc6a]Атрибуты[/color][/b]\n"
	for k: StringName in [Stats.STRENGTH, Stats.AGILITY, Stats.INTELLECT, Stats.VITALITY]:
		var primary := cd and cd.primary_attribute == k
		s += "%s: [b]%d[/b]%s\n" % [Stats.display_name(k), int(st.get(k, 0.0)), "  [color=#f5cc6a](основной)[/color]" if primary else ""]
	s += "\n[b][color=#f5cc6a]Бой[/color][/b]\n"
	for k2: StringName in [Stats.ATTACK, Stats.SPELL_POWER, Stats.CRIT_CHANCE, Stats.CRIT_DAMAGE, Stats.ATTACK_SPEED, Stats.CDR, Stats.LIFESTEAL]:
		s += "%s: [b]%s[/b]\n" % [Stats.display_name(k2), Stats.format_value(k2, float(st.get(k2, 0.0)), false)]
	s += "\n[b][color=#f5cc6a]Защита[/color][/b]\n"
	for k3: StringName in [Stats.MAX_HP, Stats.MAX_MP, Stats.ARMOR, Stats.DODGE, Stats.HP_REGEN, Stats.MP_REGEN, Stats.FIRE_RES, Stats.ICE_RES, Stats.LIGHTNING_RES, Stats.POISON_RES]:
		s += "%s: [b]%s[/b]\n" % [Stats.display_name(k3), Stats.format_value(k3, float(st.get(k3, 0.0)), false)]
	s += "\n[b][color=#f5cc6a]Прочее[/color][/b]\n"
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
	s += "\n[color=#b0a890]Время в игре: %d ч %02d мин · Побеждено врагов: %d · Боссов: %d[/color]" % [mins / 60, mins % 60, GameState.kills, GameState.defeated_bosses.size()]
	_stats_text.text = s
