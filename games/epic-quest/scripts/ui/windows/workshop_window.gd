extends UiWindow
## Мастерская: opened from the bag. Dismantle gear into materials, craft the
## weapon or armour piece you want from them, learn the three professions.
## Rules and balance: Crafting.

const TAB_SALVAGE := 0
const TAB_CRAFT := 1
const TAB_PROFESSIONS := 2

var _tabs: TabBar
var mode := TAB_SALVAGE
var picked: Array[ItemInstance] = []
var prof: StringName = &"weaponsmith"   ## craft tab: selected profession
var only_my_class := true
var craft_item: ItemData
var craft_rarity := 1
var _gold: Label
var _grid_scroll: ScrollContainer
var _grid: GridContainer
var _slots: Array[ItemSlot] = []
var _list_scroll: ScrollContainer
var _list_box: VBoxContainer
var _details: RichTextLabel
var _actions: VBoxContainer
var _det_panel: PanelContainer


func _init() -> void:
	super._init()
	panel_size = Vector2(1380, 820)
	window_title = "Мастерская"


func _build(ctx: Variant) -> void:
	var d: Dictionary = ctx if ctx is Dictionary else {}
	mode = clampi(int(d.get("tab", TAB_SALVAGE)), 0, 2)
	title_label.text = "Мастерская"
	# start the craft tab on the profession that makes the hero's weapon
	prof = &"weaponsmith"
	var top := UiTheme.hbox(10)
	body.add_child(top)
	_tabs = TabBar.new()
	_tabs.name = "WorkshopTabs"
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.add_theme_font_size_override("font_size", UiTheme.fs(20))
	_tabs.add_tab("Разбор")
	_tabs.add_tab("Создание")
	_tabs.add_tab("Профессии")
	_tabs.current_tab = mode
	_tabs.tab_changed.connect(set_mode)
	top.add_child(_tabs)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_gold = UiTheme.label("", 22, UiTheme.GOLD, &"bold")
	top.add_child(_gold)
	var h := UiTheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var det_w := clampf(available_width() * 0.36, 330.0, 480.0)
	var gl: Array = UiWindow.item_grid(grid_columns(9, det_w + 70.0, 90.0))
	_grid_scroll = gl[0]
	_grid = gl[1]
	h.add_child(_grid_scroll)
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(_list_scroll)
	_list_box = UiTheme.vbox(6)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.add_child(_list_box)
	_det_panel = PanelContainer.new()
	_det_panel.custom_minimum_size.x = det_w
	_det_panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT, UiTheme.GOLD_DIM, 2, 10, 2, 12))
	h.add_child(_det_panel)
	var dv := UiTheme.vbox(8)
	_det_panel.add_child(dv)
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


func set_mode(i: int) -> void:
	mode = clampi(i, 0, 2)
	if _tabs.current_tab != mode:
		_tabs.current_tab = mode
	picked.clear()
	craft_item = null
	refresh()


func refresh() -> void:
	_gold.text = "Золото: %s" % UiTheme.group_digits(GameState.gold)
	_grid_scroll.visible = mode == TAB_SALVAGE
	_list_scroll.visible = mode != TAB_SALVAGE
	_det_panel.visible = true
	match mode:
		TAB_SALVAGE:
			_fill_salvage()
		TAB_CRAFT:
			_fill_craft_list()
		TAB_PROFESSIONS:
			_fill_professions()
	_show_details()


# ------------------------------------------------------------------ salvage
func salvage_items() -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for it in GameState.inventory.items:
		if Crafting.can_salvage(it):
			out.append(it)
	return out


func _fill_salvage() -> void:
	var items := salvage_items()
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
		_slots[i].selected = it != null and picked.has(it)
	for p in picked.duplicate():
		if not items.has(p):
			picked.erase(p)


func toggle_pick(it: ItemInstance) -> void:
	if picked.has(it):
		picked.erase(it)
	elif Crafting.can_salvage(it):
		picked.append(it)


func salvage_picked() -> void:
	if picked.is_empty():
		return
	var n := picked.size()
	var res := Crafting.salvage(picked)
	picked.clear()
	Audio.play(&"chop")
	notify("Разобрано предметов: %d. Получено: %s" % [n, _mats_list(res)], UiTheme.TEXT)
	SaveManager.save_game()
	refresh()


func _mats_list(mats: Dictionary) -> String:
	var parts: Array[String] = []
	for m: StringName in mats:
		var d := GameDB.get_item(m)
		parts.append("%s ×%d" % [d.display_name if d else String(m), int(mats[m])])
	return ", ".join(parts)


func _show_salvage_details() -> void:
	if picked.is_empty():
		_details.text = "[b]Разбор снаряжения[/b]\n[color=#c4b8e6]Нажимайте на вещи слева, чтобы отметить сразу несколько. Разобранные вещи превращаются в материалы, из которых во вкладке «Создание» можно сделать нужное оружие или доспех.\n\nНадетые вещи здесь не показываются. Профессия того же типа даёт больше материалов.[/color]\n\n" + _my_mats_text()
		_actions.add_child(UiTheme.button("Отметить ненужное", func() -> void:
			for it in salvage_items():
				if GameState.is_unneeded(it) and not picked.has(it):
					picked.append(it)
			if picked.is_empty():
				notify("Ненужного снаряжения нет", UiTheme.TEXT_DIM)
			refresh(), Vector2(0, 48), 17))
		_actions.add_child(UiTheme.button("Отметить всё", func() -> void:
			picked = salvage_items()
			refresh(), Vector2(0, 46), 16))
		return
	var res := {}
	for it in picked:
		var r1 := Crafting.salvage_result(it)
		for m: StringName in r1:
			res[m] = int(res.get(m, 0)) + int(r1[m])
	if picked.size() == 1:
		_details.text = ItemTooltip.describe(picked[0], false) + "\n\n[b]Вы получите:[/b]\n[color=#6fe86f]%s[/color]" % _mats_list(res)
	else:
		var names: Array[String] = []
		for it in picked:
			names.append("[color=#%s]%s[/color]" % [Rarity.color(it.rarity).to_html(false), it.display_name()])
		_details.text = "[b]Отмечено предметов: %d[/b]\n%s\n\n[b]Вы получите:[/b]\n[color=#6fe86f]%s[/color]" % [picked.size(), "\n".join(names), _mats_list(res)]
	var bs := UiTheme.gold_button("Разобрать (%d шт.)" % picked.size(), salvage_picked, Vector2(0, 54))
	bs.name = "SalvagePicked"
	_actions.add_child(bs)
	_actions.add_child(UiTheme.button("Снять отметки", func() -> void:
		picked.clear()
		refresh(), Vector2(0, 46), 16))


func _my_mats_text() -> String:
	var parts: Array[String] = []
	for m: StringName in [&"iron_ore", &"wolf_pelt", &"orc_tusk", &"arcane_essence", &"dragon_scale"]:
		var d := GameDB.get_item(m)
		if d:
			parts.append("%s: [b]%d[/b]" % [d.display_name, GameState.inventory.count(m)])
	return "[b]Ваши материалы[/b]\n[color=#e8e0d0]%s[/color]" % "\n".join(parts)


# ------------------------------------------------------------------ crafting
func _fill_craft_list() -> void:
	_clear(_list_box)
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 6)
	_list_box.add_child(bar)
	for id: StringName in Crafting.ORDER:
		var info: Dictionary = Crafting.PROFESSIONS[id]
		var lvl := Crafting.level_of(id)
		var b := UiTheme.button("%s%s" % [info["name"], (" (%d)" % lvl) if lvl > 0 else ""], Callable(), Vector2(0, 46), 17)
		b.name = "Prof_" + String(id)
		b.toggle_mode = true
		b.button_pressed = prof == id
		var pid := id
		b.pressed.connect(func() -> void:
			prof = pid
			craft_item = null
			Audio.play(&"click", 0.05, -10.0)
			refresh())
		bar.add_child(b)
	var only := CheckButton.new()
	only.name = "OnlyMyClass"
	only.focus_mode = Control.FOCUS_NONE
	only.text = "Только для моего класса"
	only.add_theme_font_size_override("font_size", UiTheme.fs(16))
	only.button_pressed = only_my_class
	only.toggled.connect(func(on: bool) -> void:
		only_my_class = on
		craft_item = null
		refresh())
	bar.add_child(only)
	if not Crafting.is_learned(prof):
		var warn := UiTheme.label("Профессия «%s» не изучена — откройте вкладку «Профессии»." % Crafting.prof_name(prof), 17, UiTheme.TEXT_DIM)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list_box.add_child(warn)
	var list := Crafting.craftable(prof, only_my_class)
	if list.is_empty():
		_list_box.add_child(UiTheme.label("Нет подходящих предметов", 18, UiTheme.TEXT_DIM))
	for d in list:
		_list_box.add_child(_craft_row(d))


func _craft_row(d: ItemData) -> Button:
	var row := Button.new()
	row.name = "Craft_" + String(d.id)
	row.custom_minimum_size = Vector2(0, 74)
	row.focus_mode = Control.FOCUS_NONE
	row.toggle_mode = true
	row.button_pressed = craft_item == d
	var hb := UiTheme.hbox(10)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)
	var icon := IconView.new()
	icon.custom_minimum_size = Vector2(58, 58)
	icon.icon_id = d.icon
	icon.tint = d.tint
	icon.rarity = maxi(d.min_rarity, 1)
	icon.rank = d.rank
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(icon)
	var lv := UiTheme.vbox(2)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lv)
	var name_l := UiTheme.label(d.display_name, 19, UiTheme.TEXT, &"bold")
	name_l.clip_text = true
	lv.add_child(name_l)
	var who := Crafting.classes_for(d)
	var names: Array[String] = []
	for cid in who:
		var cd := GameDB.get_class_data(cid)
		names.append(cd.display_name if cd else String(cid))
	var sub := UiTheme.label("%s · ур. %d · для: %s" % [_kind(d), Crafting.craft_level(d), ", ".join(names) if who.size() < GameDB.class_order.size() else "всех"], 14, UiTheme.TEXT_DIM)
	sub.clip_text = true
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.add_child(sub)
	var dd := d
	row.pressed.connect(func() -> void:
		select_craft(dd)
		Audio.play(&"click", 0.05, -10.0))
	return row


func _kind(d: ItemData) -> String:
	if d.weapon_type != &"":
		return String(ItemTooltip.WEAPON_NAMES.get(d.weapon_type, "Оружие"))
	if d.slot == &"ring":
		return "Кольцо"
	return String(GameState.SLOT_NAMES.get(d.slot, "Снаряжение"))


## Picks an item to craft and the best quality the profession allows.
func select_craft(d: ItemData) -> void:
	craft_item = d
	var best := Crafting.max_rarity(Crafting.profession_for(d))
	craft_rarity = clampi(best, d.min_rarity, mini(d.max_rarity, Rarity.LEGENDARY))
	refresh()


func _show_craft_details() -> void:
	if craft_item == null:
		_details.text = "[b]Создание снаряжения[/b]\n[color=#c4b8e6]Выберите профессию и предмет слева. Предмет создаётся под ваш уровень; качество выбираете сами — чем оно выше, тем больше нужно материалов. Высокое качество открывается с уровнем профессии.\n\nОружейник — оружие, Бронник — доспехи и щиты, Ювелир — кольца, амулеты, книги и тотемы.[/color]\n\n" + _my_mats_text()
		return
	var d := craft_item
	var preview := ItemInstance.make(d.id)
	preview.rarity = craft_rarity
	preview.item_level = Crafting.craft_level(d)
	var c := Crafting.cost(d, craft_rarity)
	var s := ItemTooltip.describe(preview, false)
	s += "\n[color=#b0a890]Характеристики и свойства выпадают случайно в пределах качества.[/color]"
	s += "\n\n[b]Нужно:[/b]\n" + RecipeBook.mats_text(c["mats"], int(c["gold"]))
	_details.text = s
	var rr := OptionButton.new()
	rr.name = "CraftRarity"
	rr.focus_mode = Control.FOCUS_NONE
	rr.add_theme_font_size_override("font_size", UiTheme.fs(17))
	rr.custom_minimum_size = Vector2(0, 46)
	var ids: Array[int] = []
	for r in range(d.min_rarity, mini(d.max_rarity, Rarity.LEGENDARY) + 1):
		var lock := r > Crafting.max_rarity(Crafting.profession_for(d))
		rr.add_item("Качество: %s%s" % [Rarity.display_name(r), "  (закрыто)" if lock else ""], r)
		ids.append(r)
	rr.select(maxi(0, ids.find(craft_rarity)))
	rr.item_selected.connect(func(i: int) -> void:
		craft_rarity = rr.get_item_id(i)
		refresh())
	_actions.add_child(rr)
	var why := Crafting.check(d, craft_rarity)
	var b := UiTheme.gold_button("Создать", craft_selected, Vector2(0, 54))
	b.name = "CraftItem"
	b.disabled = why != ""
	_actions.add_child(b)
	if why != "":
		var l := UiTheme.label(why, 16, Color(1.0, 0.5, 0.45))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_actions.add_child(l)


func craft_selected() -> void:
	if craft_item == null:
		return
	var why := Crafting.check(craft_item, craft_rarity)
	if why != "":
		notify(why)
		return
	var it := Crafting.craft(craft_item, craft_rarity)
	if it:
		Audio.play(&"forge")
		notify("Создано: %s" % it.display_name(), Rarity.color(it.rarity))
		SaveManager.save_game()
	refresh()


# ------------------------------------------------------------------ professions
func _fill_professions() -> void:
	_clear(_list_box)
	var intro := UiTheme.label("Изучите профессии, чтобы создавать снаряжение. Можно изучить все три. Опыт профессии растёт при создании и разборе вещей.", 17, UiTheme.TEXT_DIM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_box.add_child(intro)
	for id: StringName in Crafting.ORDER:
		_list_box.add_child(_prof_card(id))


func _prof_card(id: StringName) -> PanelContainer:
	var info: Dictionary = Crafting.PROFESSIONS[id]
	var card := PanelContainer.new()
	card.name = "Card_" + String(id)
	card.add_theme_stylebox_override("panel", UiTheme.inset(12, 12))
	var h := UiTheme.hbox(12)
	card.add_child(h)
	var ic := UiIcon.make(info["icon"], 54, info["color"])
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := UiTheme.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var learned := Crafting.is_learned(id)
	var lvl := Crafting.level_of(id)
	v.add_child(UiTheme.label("%s%s" % [info["name"], ("  — уровень %d / %d" % [lvl, Crafting.MAX_LEVEL]) if learned else ""], 21, info["color"], &"bold"))
	var desc := UiTheme.label(String(info["desc"]), 15, UiTheme.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	if learned:
		var pr := Crafting.level_progress(id)
		var pb := UiTheme.bar(info["color"], 14.0)
		pb.max_value = maxi(1, pr.y)
		pb.value = pr.x if pr.y > 0 else pb.max_value
		v.add_child(pb)
		var top_r := Crafting.max_rarity(id)
		v.add_child(UiTheme.label("Лучшее качество: %s%s" % [Rarity.display_name(top_r), ("   ·   до след. уровня: %d" % (pr.y - pr.x)) if pr.y > 0 else "   ·   мастер"], 14, UiTheme.TEXT))
	else:
		var b := UiTheme.gold_button("Изучить (%d з.)" % Crafting.LEARN_COST, Callable(), Vector2(190, 50), 17)
		b.name = "Learn_" + String(id)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pid := id
		b.pressed.connect(func() -> void: learn(pid))
		h.add_child(b)
	return card


func learn(id: StringName) -> void:
	var err := Crafting.learn(id)
	if err != "":
		notify(err)
		return
	Audio.play(&"forge")
	prof = id
	SaveManager.save_game()
	refresh()


func _show_prof_details() -> void:
	var parts: Array[String] = ["[b]Профессии[/b]"]
	for id: StringName in Crafting.ORDER:
		var lv := Crafting.level_of(id)
		parts.append("%s: %s" % [Crafting.prof_name(id), ("[color=#6fe86f]уровень %d[/color]" % lv) if lv > 0 else "[color=#8a8476]не изучена[/color]"])
	parts.append("\n[color=#c4b8e6]Качество по уровню профессии:\n1–2 — зелёное, 3–4 — синее, 5–7 — фиолетовое, 8–10 — оранжевое.\nКаждый уровень добавляет +2% к характеристикам созданных вещей и даёт больше материалов при разборе.[/color]")
	_details.text = "\n".join(parts)


## Removes old rows at once, so rebuilt controls keep their names (tests and
## shortcuts look them up by name).
static func _clear(box: Node) -> void:
	for c in box.get_children():
		if not c.is_queued_for_deletion():
			c.name = "_old_%d" % c.get_instance_id()   # frees the name; the node may be mid-signal
			c.queue_free()


# ------------------------------------------------------------------ details pane
func _show_details() -> void:
	_clear(_actions)
	match mode:
		TAB_SALVAGE:
			_show_salvage_details()
		TAB_CRAFT:
			_show_craft_details()
		TAB_PROFESSIONS:
			_show_prof_details()
