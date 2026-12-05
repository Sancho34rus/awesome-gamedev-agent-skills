extends UiWindow
## Class skills overview and the 3-branch talent tree.

var _tabs: TabBar
var _skills_page: ScrollContainer
var _talent_page: VBoxContainer
var _skills_box: VBoxContainer
var _branches: HBoxContainer
var _points: Label
var _reset_btn: Button


func _init() -> void:
	super._init()
	window_title = "Навыки и таланты"
	panel_size = Vector2(1400, 820)


func _build(_ctx: Variant) -> void:
	_tabs = TabBar.new()
	_tabs.add_tab("Навыки")
	_tabs.add_tab("Таланты")
	_tabs.add_theme_font_size_override("font_size", UiTheme.fs(20))
	_tabs.tab_changed.connect(func(_i: int) -> void: refresh())
	body.add_child(_tabs)
	_skills_page = ScrollContainer.new()
	_skills_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_skills_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_skills_page)
	_skills_box = UiTheme.vbox(8)
	_skills_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_page.add_child(_skills_box)
	_talent_page = UiTheme.vbox(10)
	_talent_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_talent_page)
	var top := UiTheme.hbox(12)
	_talent_page.add_child(top)
	_points = UiTheme.label("", 24, UiTheme.GOLD, &"title")
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_points)
	_reset_btn = UiTheme.button("", _reset, Vector2(0, 46), 17)
	top.add_child(_reset_btn)
	_branches = UiTheme.hbox(14)
	_branches.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_talent_page.add_child(_branches)
	if GameState.talent_points > 0:
		_tabs.current_tab = 1
	refresh()


func refresh() -> void:
	_skills_page.visible = _tabs.current_tab == 0
	_talent_page.visible = _tabs.current_tab == 1
	if _tabs.current_tab == 0:
		_fill_skills()
	else:
		_fill_talents()


func _fill_skills() -> void:
	for c in _skills_box.get_children():
		c.queue_free()
	var cd := GameState.class_data()
	if cd == null:
		return
	var list: Array[SkillData] = []
	if cd.basic_attack:
		list.append(cd.basic_attack)
	if cd.heavy_attack:
		list.append(cd.heavy_attack)
	list.append_array(cd.skills)
	var keys := {}
	var slots: Array[SkillData] = []
	var p: Player = game_ui.get("world").get("player")
	if p:
		var head := PanelContainer.new()
		head.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.12, 0.08, 0.9), Color(0.4, 0.8, 0.45), 2, 10, 2, 10))
		_skills_box.add_child(head)
		var hh := UiTheme.hbox(14)
		head.add_child(hh)
		var info := UiTheme.rich()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text = "[b][color=#8cf09a]Автоохота[/color][/b]  [color=#b0a890](клавиша %s)[/color]\nГерой сам ищет монстров рядом, атакует, пьёт зелья и применяет навыки с отметкой «Авто». Движение стиком или клавишами сразу перехватывает управление." % Settings.key_label(&"auto_hunt")
		hh.add_child(info)
		var ah := CheckButton.new()
		ah.name = "AutoHuntToggle"
		ah.text = "Вкл"
		ah.focus_mode = Control.FOCUS_NONE
		ah.add_theme_font_size_override("font_size", UiTheme.fs(18))
		ah.button_pressed = GameState.auto_hunt
		ah.toggled.connect(func(on: bool) -> void:
			if is_instance_valid(p):
				p.auto_hunt.set_active(on))
		hh.add_child(ah)
	if p:
		slots = p.combat.skill_slots()
	var hk: Array[String] = []
	for a: StringName in PlayerCombat.SKILL_INPUTS:
		hk.append(Settings.key_label(a))
	for i in slots.size():
		if slots[i]:
			keys[slots[i].id] = hk[i]
	for sk in list:
		var row := PanelContainer.new()
		var unlocked := GameState.is_skill_unlocked(sk)
		row.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT if unlocked else Color(0.08, 0.08, 0.09, 0.9), sk.color if sk.is_ultimate else UiTheme.GOLD_DIM, 2, 10, 2, 10))
		_skills_box.add_child(row)
		var h := UiTheme.hbox(14)
		row.add_child(h)
		var icon := IconView.new()
		icon.custom_minimum_size = Vector2(76, 76)
		icon.icon_id = sk.icon
		icon.tint = sk.color
		icon.rarity = 4 if sk.is_ultimate else 2
		icon.dim = not unlocked
		h.add_child(icon)
		var v := UiTheme.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var role := "Обычная атака" if sk == cd.basic_attack else ("Сильная атака" if sk == cd.heavy_attack else ("Ультимейт" if sk.is_ultimate else "Навык"))
		var key: String = keys.get(sk.id, "ЛКМ" if sk == cd.basic_attack else ("ПКМ" if sk == cd.heavy_attack else ""))
		var r := UiTheme.rich()
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := "[font_size=22][b][color=#%s]%s[/color][/b][/font_size]  [color=#b0a890]%s%s[/color]\n" % [UiTheme.color_hex(sk.color.lerp(Color.WHITE, 0.3)), sk.display_name, role, ("  ·  клавиша " + key) if key != "" else ""]
		t += sk.description + "\n"
		var info: Array[String] = []
		if sk.damage_mult > 0.0:
			info.append("Урон: %d%% %s" % [int(sk.damage_mult * 100), "силы магии" if sk.uses_spell_power else "атаки"])
		if sk.cooldown > 0.0:
			info.append("Перезарядка: %.1f с" % sk.cooldown)
		if sk.cost > 0.0:
			info.append("Стоимость: %d %s" % [int(sk.cost), cd.resource_label.to_lower()])
		var bonus := GameState.skill_damage_bonus(sk.id)
		if bonus > 0.0:
			info.append("[color=#6fe86f]Таланты: +%d%%[/color]" % int(bonus * 100))
		t += "[color=#c8bfa8]%s[/color]" % "  ·  ".join(info)
		if not unlocked:
			t += "\n[color=#ff6a60]Откроется на уровне %d[/color]" % sk.unlock_level
		r.text = t
		v.add_child(r)
		if sk != cd.basic_attack and sk != cd.heavy_attack:
			h.add_child(_auto_toggle(sk, cd))


## "Авто" switch: may auto-hunt cast this skill?
func _auto_toggle(sk: SkillData, cd: CharacterClassData) -> Control:
	var box := UiTheme.vbox(2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = 96
	var cb := CheckButton.new()
	cb.name = "Auto_" + String(sk.id)
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_font_size_override("font_size", UiTheme.fs(16))
	cb.text = "Авто"
	var ok := AutoHunt.supports(sk, cd)
	cb.button_pressed = ok and GameState.is_auto_skill(sk)
	cb.disabled = not ok
	cb.tooltip_text = "Использовать навык в автоохоте" if ok else "Этот навык в автоохоте не используется — только вручную"
	cb.toggled.connect(func(on: bool) -> void:
		GameState.set_auto_skill(sk, on)
		Audio.play(&"click", 0.05, -10.0))
	box.add_child(cb)
	var hint := UiTheme.label("в автоохоте" if ok else "только вручную", 13, UiTheme.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	return box


func _fill_talents() -> void:
	for c in _branches.get_children():
		c.queue_free()
	var cd := GameState.class_data()
	if cd == null:
		return
	_points.text = "Очки талантов: %d" % GameState.talent_points
	_reset_btn.text = "Сбросить таланты (%d з.)" % (GameState.level * 25)
	_reset_btn.disabled = GameState.talents.is_empty()
	for b in 3:
		var col := PanelContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT, UiTheme.GOLD_DIM, 2, 12, 2, 12))
		_branches.add_child(col)
		var v := UiTheme.vbox(8)
		col.add_child(v)
		var bname := cd.branch_names[b] if b < cd.branch_names.size() else "Ветка %d" % (b + 1)
		var head := UiTheme.title("%s  (%d)" % [bname, GameState.points_in_branch(b)], 24)
		v.add_child(head)
		var talents: Array[TalentData] = []
		for t in cd.talents:
			if t.branch == b:
				talents.append(t)
		talents.sort_custom(func(x: TalentData, y: TalentData) -> bool: return x.tier < y.tier)
		var tier_shown := -1
		for t in talents:
			if t.tier != tier_shown:
				tier_shown = t.tier
				var need := t.points_required()
				var tl := UiTheme.label("Ярус %d%s" % [t.tier + 1, (" — нужно %d очк. в ветке" % need) if need > 0 else ""], 15, UiTheme.TEXT_DIM)
				v.add_child(tl)
			v.add_child(_talent_button(t))


func _talent_button(t: TalentData) -> Control:
	var rank := int(GameState.talents.get(t.id, 0))
	var can := GameState.can_rank_talent(t)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 84)
	var border := UiTheme.GOLD if rank > 0 else (UiTheme.GOOD if can else Color(0.3, 0.28, 0.26))
	b.add_theme_stylebox_override("normal", UiTheme.box(Color(0.1, 0.085, 0.08), border, 2, 10, 2, 6))
	b.add_theme_stylebox_override("hover", UiTheme.box(Color(0.16, 0.12, 0.09), border.lightened(0.2), 2, 10, 3, 6))
	b.add_theme_stylebox_override("pressed", UiTheme.box(Color(0.06, 0.05, 0.05), border, 2, 10, 1, 6))
	var h := UiTheme.hbox(10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var icon := IconView.new()
	icon.custom_minimum_size = Vector2(60, 60)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.icon_id = t.icon
	icon.tint = UiTheme.GOLD if rank > 0 else Color(0.8, 0.8, 0.8)
	icon.dim = rank == 0 and not can
	h.add_child(icon)
	var r := UiTheme.rich()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", UiTheme.fs(15))
	r.add_theme_font_size_override("bold_font_size", UiTheme.fs(17))
	r.text = "[b]%s[/b]  [color=#f5cc6a]%d/%d[/color]\n[color=#c8bfa8]%s[/color]" % [t.display_name, rank, t.max_rank, t.description]
	h.add_child(r)
	b.tooltip_text = t.description
	b.pressed.connect(func() -> void:
		if GameState.rank_talent(t):
			Audio.play(&"buff", 0.05, -4.0)
			EventBus.stats_changed.emit()
			refresh()
		elif GameState.talent_points <= 0:
			notify("Нет свободных очков талантов")
		elif rank >= t.max_rank:
			notify("Талант изучен полностью", UiTheme.TEXT_DIM)
		else:
			notify("Вложите больше очков в эту ветку"))
	return b


func _reset() -> void:
	var r := GameState.reset_talents()
	if r < 0:
		notify("Недостаточно золота")
	else:
		notify("Таланты сброшены, возвращено очков: %d" % r, UiTheme.GOLD)
		EventBus.stats_changed.emit()
	refresh()
