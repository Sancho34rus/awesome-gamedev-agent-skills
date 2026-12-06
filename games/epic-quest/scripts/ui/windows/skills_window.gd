extends UiWindow
## Skills (docs/ui_reference/skills.png): class art with the hero level and
## talent points on the left, tabs Активные / Пассивные / Особые with skill
## and talent trees in the centre, and the detail pane on the right (big
## icon, level n/m, description, damage / radius / cooldown, next rank and
## the gold "Изучить" button).
## Активные = class skills (attacks, 6 skills, ultimate); Пассивные = the
## 3-branch talent tree; Особые = auto-battle and its per-skill switches.

var _tabs: TabBar
var _active_page: ScrollContainer
var _talent_page: VBoxContainer
var _special_page: ScrollContainer
var _skill_tree: SkillTreeCanvas
var _talent_tree: SkillTreeCanvas
var _special_box: VBoxContainer
var _points: Label
var _side_points: Label
var _side_level: Label
var _reset_btn: Button
var _sel_skill: SkillData
var _sel_talent: TalentData
var _detail_box: VBoxContainer
var _nodes: Dictionary = {}          ## id -> TreeNodeButton


func _init() -> void:
	super._init()
	window_title = "Умения"
	full_screen = true
	uses_nav = true
	help_text = "[b]Активные[/b] — навыки класса: касание по навыку показывает урон, радиус и перезарядку. Новые навыки открываются с уровнем героя.\n[b]Пассивные[/b] — дерево талантов: каждый уровень героя даёт очко таланта. Чтобы открыть следующий ярус ветки, вложите в неё больше очков.\n[b]Особые[/b] — автобой и выбор навыков, которые он применяет сам."


func _build(_ctx: Variant) -> void:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var main := UiTheme.hbox(14)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(main)
	var avail := available_width()
	var detail_w := clampf(avail * 0.27, 300.0, 420.0)
	var show_art := avail - detail_w - 14.0 > 1000.0
	if show_art:
		main.add_child(_build_art_panel(clampf(avail * 0.19, 240.0, 340.0)))
	# ------------------------------------------------ centre: tabs + trees
	var center := UiWindow.glass_panel(14)
	center.name = "TreePanel"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(center)
	var cv := UiTheme.vbox(10)
	center.add_child(cv)
	var top := UiTheme.hbox(12)
	cv.add_child(top)
	_tabs = TabBar.new()
	_tabs.add_tab("Активные")
	_tabs.add_tab("Пассивные")
	_tabs.add_tab("Особые")
	_tabs.add_theme_font_size_override("font_size", UiTheme.fs(19))
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.tab_alignment = TabBar.ALIGNMENT_LEFT
	_tabs.tab_changed.connect(func(_i: int) -> void: refresh())
	top.add_child(_tabs)
	_points = UiTheme.label("", 18, UiTheme.GOLD, &"bold")
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_points)
	cv.add_child(UiTheme.hsep())
	# active skills
	_active_page = _scroll()
	cv.add_child(_active_page)
	_skill_tree = SkillTreeCanvas.new()
	_active_page.add_child(_skill_tree)
	# talents
	_talent_page = UiTheme.vbox(8)
	_talent_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_child(_talent_page)
	var heads := UiTheme.hbox(0)
	heads.name = "BranchHeads"
	_talent_page.add_child(heads)
	var ts := _scroll()
	_talent_page.add_child(ts)
	_talent_tree = SkillTreeCanvas.new()
	_talent_tree.row_height = 132.0
	ts.add_child(_talent_tree)
	var tb := UiTheme.hbox(10)
	tb.alignment = BoxContainer.ALIGNMENT_END
	_talent_page.add_child(tb)
	_reset_btn = UiTheme.button("", _reset, Vector2(0, 46), 16)
	_reset_btn.name = "ResetTalents"
	tb.add_child(_reset_btn)
	# special: auto-battle
	_special_page = _scroll()
	cv.add_child(_special_page)
	_special_box = UiTheme.vbox(10)
	_special_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_special_page.add_child(_special_box)
	_fill_special()
	# ------------------------------------------------ right: details
	var right := UiWindow.glass_panel(16)
	right.name = "DetailPanel"
	right.custom_minimum_size.x = detail_w
	main.add_child(right)
	var ds := _scroll()
	right.add_child(ds)
	_detail_box = UiTheme.vbox(10)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_detail_box)
	var cd := GameState.class_data()
	if cd:
		_sel_skill = cd.skills[0] if not cd.skills.is_empty() else cd.basic_attack
	if GameState.talent_points > 0:
		_tabs.current_tab = 1
	refresh()


func _scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return s


func _build_art_panel(w: float) -> Control:
	var p := UiWindow.glass_panel(12)
	p.name = "ClassPanel"
	p.custom_minimum_size.x = w
	var v := UiTheme.vbox(8)
	p.add_child(v)
	var cd := GameState.class_data()
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = 240
	stage.clip_contents = true
	v.add_child(stage)
	var rc := RuneCircle.new()
	rc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(rc)
	var art := Portraits.art_view(GameState.class_id, String(GameState.appearance.get("gender", "female")))
	if art:
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(art)
	elif cd:   # no painted art for this class / gender: the class emblem
		var ic := IconView.new()
		ic.icon_id = cd.icon
		ic.tint = cd.color
		ic.rarity = 4
		ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ic.offset_left = -70
		ic.offset_right = 70
		ic.offset_top = -80
		ic.offset_bottom = 60
		stage.add_child(ic)
	var cname := UiTheme.label(cd.display_name if cd else "", 24, UiTheme.TEXT, &"title")
	cname.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cname)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.inset(14, 10))
	v.add_child(box)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	box.add_child(g)
	var l1 := UiTheme.label("Уровень героя", 17, UiTheme.TEXT_DIM)
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(l1)
	_side_level = UiTheme.label("", 19, UiTheme.TEXT, &"bold")
	g.add_child(_side_level)
	g.add_child(UiTheme.label("Очки талантов", 17, UiTheme.TEXT_DIM))
	var ph := UiTheme.hbox(6)
	g.add_child(ph)
	_side_points = UiTheme.label("", 19, UiTheme.GOLD, &"bold")
	ph.add_child(_side_points)
	var plus := UiTheme.button("", func() -> void: _tabs.current_tab = 1, Vector2(32, 30), 14)
	plus.name = "GoTalents"
	plus.tooltip_text = "Распределить очки талантов"
	var pi := UiIcon.make(&"plus", 16)
	pi.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pi.offset_left = -8
	pi.offset_top = -8
	pi.offset_right = 8
	pi.offset_bottom = 8
	plus.add_child(pi)
	ph.add_child(plus)
	return p


func refresh() -> void:
	_active_page.visible = _tabs.current_tab == 0
	_talent_page.visible = _tabs.current_tab == 1
	_special_page.visible = _tabs.current_tab == 2
	_points.text = "Очки талантов: %d" % GameState.talent_points
	if _side_level:
		_side_level.text = str(GameState.level)
		_side_points.text = str(GameState.talent_points)
	_reset_btn.text = "Сбросить таланты (%d з.)" % (GameState.level * 25)
	_reset_btn.disabled = GameState.talents.is_empty()
	match _tabs.current_tab:
		0:
			_fill_skills()
			_show_skill(_sel_skill)
		1:
			_fill_talents()
			if _sel_talent == null:
				var cd := GameState.class_data()
				if cd and not cd.talents.is_empty():
					_sel_talent = cd.talents[0]
			_show_talent(_sel_talent)
		2:
			_show_special_help()
	_refresh_nav_dots()


# =================================================================== active skills
func _skill_list() -> Array[SkillData]:
	var cd := GameState.class_data()
	var list: Array[SkillData] = []
	if cd == null:
		return list
	if cd.basic_attack:
		list.append(cd.basic_attack)
	if cd.heavy_attack:
		list.append(cd.heavy_attack)
	list.append_array(cd.skills)
	return list


func _fill_skills() -> void:
	_skill_tree.clear()
	_nodes.clear()
	var cd := GameState.class_data()
	if cd == null:
		return
	var px := 70.0 if is_compact() else 80.0
	_skill_tree.row_height = px + 66.0
	var basic: TreeNodeButton = null
	var heavy: TreeNodeButton = null
	var normal: Array[TreeNodeButton] = []
	var ult: TreeNodeButton = null
	var extra: Array[TreeNodeButton] = []
	var regular: Array[SkillData] = []
	for sk in cd.skills:
		if not sk.is_ultimate:
			regular.append(sk)
	for sk in _skill_list():
		var n := TreeNodeButton.new(px)
		n.name = "Skill_" + String(sk.id)
		n.icon_id = sk.icon
		n.tint = sk.color
		n.accent = sk.color.lerp(Color(0.74, 0.58, 1.0), 0.5)
		n.locked = not GameState.is_skill_unlocked(sk)
		n.selected = sk == _sel_skill
		n.badge = ("ур.%d" % sk.unlock_level) if n.locked else ""
		n.pressed.connect(func() -> void:
			_sel_skill = sk
			Audio.play(&"click", 0.05, -10.0)
			for k: StringName in _nodes:
				(_nodes[k] as TreeNodeButton).selected = k == sk.id
			_show_skill(sk))
		_nodes[sk.id] = n
		if sk == cd.basic_attack:
			_skill_tree.add_node(n, 0.3, 0, sk.display_name)
			basic = n
		elif sk == cd.heavy_attack:
			_skill_tree.add_node(n, 0.7, 0, sk.display_name)
			heavy = n
		elif sk.is_ultimate:
			_skill_tree.add_node(n, 0.5, 2, sk.display_name)
			ult = n
		else:
			var i := regular.find(sk)
			if i >= 4:   # skills 5 and 6 flank the ultimate on the row below
				_skill_tree.add_node(n, 0.17 if i == 4 else 0.83, 2, sk.display_name)
				extra.append(n)
				continue
			var cnt := clampi(regular.size(), 1, 4)
			_skill_tree.add_node(n, (float(i) + 0.5) / cnt, 1, sk.display_name)
			normal.append(n)
	for j in extra.size():
		if not normal.is_empty():
			_skill_tree.link(normal[0] if j == 0 else normal[normal.size() - 1], extra[j])
	for i in normal.size():
		var parent := basic if i < normal.size() / 2.0 else heavy
		if parent == null:
			parent = basic if basic else heavy
		if parent:
			_skill_tree.link(parent, normal[i])
		if ult and (normal.size() <= 2 or (i > 0 and i < normal.size() - 1)):
			_skill_tree.link(normal[i], ult)


func _role(sk: SkillData) -> String:
	var cd := GameState.class_data()
	if cd and sk == cd.basic_attack:
		return "Обычная атака"
	if cd and sk == cd.heavy_attack:
		return "Сильная атака"
	if sk.is_ultimate:
		return "Ультимейт"
	match sk.kind:
		SkillData.Kind.BUFF:
			return "Усиление"
		SkillData.Kind.HEAL:
			return "Лечение"
		SkillData.Kind.SUMMON:
			return "Призыв"
	return "Активный навык"


func _key_of(sk: SkillData) -> String:
	var cd := GameState.class_data()
	if cd and sk == cd.basic_attack:
		return Settings.key_label(&"attack") if InputState.click_mode else "ЛКМ"
	if cd and sk == cd.heavy_attack:
		return Settings.key_label(&"heavy_attack") if InputState.click_mode else "ПКМ"
	var p: Player = _player()
	if p:
		var slots := p.combat.skill_slots()
		for i in slots.size():
			if slots[i] == sk and i < PlayerCombat.SKILL_INPUTS.size():
				return Settings.key_label(PlayerCombat.SKILL_INPUTS[i])
	return ""


func _player() -> Player:
	if game_ui == null or game_ui.get("world") == null:
		return null
	return game_ui.get("world").get("player") as Player


func _show_skill(sk: SkillData) -> void:
	_clear_detail()
	if sk == null:
		return
	var cd := GameState.class_data()
	var unlocked := GameState.is_skill_unlocked(sk)
	_detail_head(sk.icon, sk.color, sk.display_name, _role(sk), not unlocked)
	_detail_row(&"sparkle", "Статус", "Открыт" if unlocked else "Откроется на уровне %d" % sk.unlock_level, UiTheme.GOOD if unlocked else UiTheme.BAD)
	var desc := UiTheme.rich()
	desc.text = sk.description
	_detail_box.add_child(desc)
	var stats := UiTheme.vbox(6)
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", UiTheme.inset(12, 10))
	sp.add_child(stats)
	_detail_box.add_child(sp)
	if sk.damage_mult > 0.0:
		_detail_row(&"sword", "Урон", "%d%% %s" % [int(sk.damage_mult * 100), "от силы магии" if sk.uses_spell_power else "от атаки"], UiTheme.TEXT, stats)
	if sk.kind in [SkillData.Kind.AOE_SELF, SkillData.Kind.AOE_TARGET, SkillData.Kind.TRAP, SkillData.Kind.LEAP, SkillData.Kind.HEAL]:
		_detail_row(&"crosshair", "Радиус", "%.1f м" % sk.radius, UiTheme.TEXT, stats)
	elif sk.kind == SkillData.Kind.MELEE_ARC or sk.kind == SkillData.Kind.DASH:
		_detail_row(&"crosshair", "Дальность", "%.1f м" % sk.reach, UiTheme.TEXT, stats)
	if sk.count > 1 and sk.kind in [SkillData.Kind.MULTI_PROJECTILE, SkillData.Kind.CHAIN, SkillData.Kind.AOE_TARGET]:
		_detail_row(&"burst", "Количество", str(sk.count), UiTheme.TEXT, stats)
	if sk.duration > 0.0:
		_detail_row(&"refresh", "Длительность", "%.0f сек" % sk.duration, UiTheme.TEXT, stats)
	if sk.cooldown > 0.0:
		_detail_row(&"refresh", "Перезарядка", "%s сек" % (str(int(sk.cooldown)) if is_equal_approx(sk.cooldown, roundf(sk.cooldown)) else "%.1f" % sk.cooldown), UiTheme.TEXT, stats)
	if sk.cost > 0.0 and cd:
		_detail_row(&"drop", "Стоимость", "%d (%s)" % [int(sk.cost), cd.resource_label.to_lower()], UiTheme.TEXT, stats)
	var bonus := GameState.skill_damage_bonus(sk.id)
	if bonus > 0.0:
		_detail_row(&"events", "Таланты", "+%d%% урона" % int(bonus * 100), UiTheme.GOOD, stats)
	var key := _key_of(sk)
	if key != "":
		_detail_row(&"keyboard", "Клавиша", key, UiTheme.TEXT, stats)
	if cd and sk != cd.basic_attack and sk != cd.heavy_attack:
		var ok := AutoHunt.supports(sk, cd)
		var auto := CheckButton.new()
		auto.name = "AutoDetail"
		auto.focus_mode = Control.FOCUS_NONE
		auto.text = "Применять в автобое" if ok else "В автобое не используется"
		auto.add_theme_font_size_override("font_size", UiTheme.fs(17))
		auto.disabled = not ok
		auto.button_pressed = ok and GameState.is_auto_skill(sk)
		auto.toggled.connect(func(on: bool) -> void:
			GameState.set_auto_skill(sk, on)
			_sync_auto_toggles())
		_detail_box.add_child(auto)
	var btn := UiTheme.gold_button("Изучено" if unlocked else "Откроется на ур. %d" % sk.unlock_level, Callable(), Vector2(0, 54), 19)
	btn.name = "SkillAction"
	btn.disabled = true
	_detail_box.add_child(btn)


func _sync_auto_toggles() -> void:
	var cd := GameState.class_data()
	for cb in find_children("Auto_*", "CheckButton", true, false):
		var id := StringName(String(cb.name).trim_prefix("Auto_"))
		for sk in _skill_list():
			if sk.id == id:
				(cb as CheckButton).set_pressed_no_signal(AutoHunt.supports(sk, cd) and GameState.is_auto_skill(sk))


# =================================================================== talents
func _fill_talents() -> void:
	_talent_tree.clear()
	var cd := GameState.class_data()
	if cd == null:
		return
	var heads := _talent_page.get_node("BranchHeads") as HBoxContainer
	for c in heads.get_children():
		c.queue_free()
	var nb := maxi(3, cd.branch_names.size())
	for b in nb:
		var bname := cd.branch_names[b] if b < cd.branch_names.size() else "Ветка %d" % (b + 1)
		var l := UiTheme.label("%s  ·  %d" % [bname, GameState.points_in_branch(b)], 19, UiTheme.GOLD, &"title")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		heads.add_child(l)
	var px := 64.0 if is_compact() else 72.0
	_talent_tree.row_height = px + 62.0
	for b in nb:
		var talents: Array[TalentData] = []
		for t in cd.talents:
			if t.branch == b:
				talents.append(t)
		talents.sort_custom(func(x: TalentData, y: TalentData) -> bool: return x.tier < y.tier)
		var prev: Array[TreeNodeButton] = []
		var tier_nodes: Dictionary = {}
		for t in talents:
			var list: Array = tier_nodes.get(t.tier, [])
			list.append(t)
			tier_nodes[t.tier] = list
		var tiers := tier_nodes.keys()
		tiers.sort()
		for tier: int in tiers:
			var row_list: Array = tier_nodes[tier]
			var cur: Array[TreeNodeButton] = []
			for i in row_list.size():
				var t: TalentData = row_list[i]
				var rank := int(GameState.talents.get(t.id, 0))
				var n := TreeNodeButton.new(px)
				n.name = "Talent_" + String(t.id)
				n.icon_id = t.icon
				n.tint = UiTheme.GOLD if rank > 0 else Color(0.86, 0.84, 0.95)
				n.locked = rank == 0 and not GameState.can_rank_talent(t) and (t.points_required() > GameState.points_in_branch(t.branch) or GameState.level < t.min_level)
				n.maxed = rank >= t.max_rank
				n.badge = "%d/%d" % [rank, t.max_rank]
				n.selected = t == _sel_talent
				n.tooltip_text = t.description
				n.pressed.connect(func() -> void:
					_sel_talent = t
					Audio.play(&"click", 0.05, -10.0)
					refresh())
				var x := (float(b) + (float(i) + 0.5) / row_list.size()) / float(nb)
				_talent_tree.add_node(n, x, tier, t.display_name)
				if t.min_level == 0:   # mastery talents are independent
					for p in prev:
						_talent_tree.link(p, n)
				cur.append(n)
			prev = cur


func _show_talent(t: TalentData) -> void:
	_clear_detail()
	if t == null:
		return
	var rank := int(GameState.talents.get(t.id, 0))
	var can := GameState.can_rank_talent(t)
	var cd := GameState.class_data()
	var bname: String = cd.branch_names[t.branch] if cd and t.branch < cd.branch_names.size() else ""
	_detail_head(t.icon, UiTheme.GOLD if rank > 0 else Color(0.86, 0.84, 0.95), t.display_name, "Пассивный талант" + ((" · " + bname) if bname != "" else ""), rank == 0 and not can)
	_detail_row(&"chart", "Уровень", "%d / %d" % [rank, t.max_rank], UiTheme.GOLD if rank >= t.max_rank else UiTheme.TEXT)
	var desc := UiTheme.rich()
	desc.text = t.description
	_detail_box.add_child(desc)
	var cur := _talent_lines(t, rank)
	if not cur.is_empty():
		_detail_box.add_child(UiTheme.label("Сейчас", 17, UiTheme.TEXT_DIM, &"bold"))
		var r1 := UiTheme.rich()
		r1.text = "\n".join(cur)
		_detail_box.add_child(r1)
	if rank < t.max_rank:
		var nxt := _talent_lines(t, rank + 1)
		var np := PanelContainer.new()
		np.add_theme_stylebox_override("panel", UiTheme.inset(12, 10))
		var nv := UiTheme.vbox(4)
		np.add_child(nv)
		nv.add_child(UiTheme.label("Следующий уровень", 18, UiTheme.FRAME, &"bold"))
		var r2 := UiTheme.rich()
		r2.text = "\n".join(nxt) if not nxt.is_empty() else t.description
		nv.add_child(r2)
		_detail_box.add_child(np)
	var need := t.points_required()
	if need > GameState.points_in_branch(t.branch):
		_detail_row(&"lock", "Требуется", "%d очк. в ветке (сейчас %d)" % [need, GameState.points_in_branch(t.branch)], UiTheme.BAD)
	if GameState.level < t.min_level:
		_detail_row(&"lock", "Требуется", "%d уровень героя" % t.min_level, UiTheme.BAD)
	var label := "Максимальный уровень"
	if rank < t.max_rank:
		label = "Изучить (1 очко)" if can else ("Нет очков талантов" if GameState.talent_points <= 0 else "Недоступно")
	var btn := UiTheme.gold_button(label, func() -> void: _try_rank(t), Vector2(0, 56), 19)
	btn.name = "LearnTalent"
	btn.disabled = not can
	_detail_box.add_child(btn)


func _talent_lines(t: TalentData, rank: int) -> Array[String]:
	var out: Array[String] = []
	if rank <= 0:
		return out
	for k: StringName in t.stats_per_rank:
		out.append("[color=#8cf09a]%s[/color]" % Stats.line(k, float(t.stats_per_rank[k]) * rank))
	for sid: StringName in t.skill_bonus:
		var sname := String(sid)
		for sk in _skill_list():
			if sk.id == sid:
				sname = sk.display_name
		out.append("[color=#8cf09a]+%d%% урона: %s[/color]" % [int(float(t.skill_bonus[sid]) * rank * 100.0), sname])
	return out


func _try_rank(t: TalentData) -> void:
	var rank := int(GameState.talents.get(t.id, 0))
	if GameState.rank_talent(t):
		Audio.play(&"buff", 0.05, -4.0)
		EventBus.stats_changed.emit()
		refresh()
	elif GameState.talent_points <= 0:
		notify("Нет свободных очков талантов")
	elif rank >= t.max_rank:
		notify("Талант изучен полностью", UiTheme.TEXT_DIM)
	elif GameState.level < t.min_level:
		notify("Откроется на %d уровне" % t.min_level)
	else:
		notify("Вложите больше очков в эту ветку")


func _reset() -> void:
	_tabs.current_tab = 1
	var bar := _reset_btn.get_parent()
	if bar.has_node("Confirm"):
		return
	var cost := GameState.level * 25
	if GameState.gold < cost:
		notify("Недостаточно золота: нужно %d" % cost)
		return
	_reset_btn.visible = false
	var box := UiTheme.hbox(10)
	box.name = "Confirm"
	bar.add_child(box)
	box.add_child(UiTheme.label("Сбросить все таланты за %d з.?" % cost, 18, UiTheme.GOLD, &"bold"))
	box.add_child(UiTheme.button("Отмена", func() -> void:
		box.queue_free()
		_reset_btn.visible = true, Vector2(130, 46), 17))
	box.add_child(UiTheme.gold_button("Сбросить", func() -> void:
		box.queue_free()
		_reset_btn.visible = true
		_do_reset(), Vector2(150, 46), 17))


func _do_reset() -> void:
	var r := GameState.reset_talents()
	if r < 0:
		notify("Недостаточно золота")
	else:
		notify("Таланты сброшены, возвращено очков: %d" % r, UiTheme.GOLD)
		EventBus.stats_changed.emit()
	refresh()


# =================================================================== special: auto-battle
func _fill_special() -> void:
	var cd := GameState.class_data()
	var p := _player()
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UiTheme.inset(14, 12))
	_special_box.add_child(head)
	var hh := UiTheme.hbox(14)
	head.add_child(hh)
	hh.add_child(UiWindow.emblem_badge(&"crit", 64))
	var info := UiTheme.rich()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.text = "[font_size=22][b]Автобой[/b][/font_size]  [color=#c4b8e6](клавиша %s или касание / щелчок по большой кнопке атаки)[/color]\nГерой сам ищет монстров рядом, атакует, пьёт зелья и по очереди применяет навыки и усиления с отметкой «Авто». В подземельях держит позицию. Движение стиком или клавишами сразу перехватывает управление." % Settings.key_label(&"auto_hunt")
	hh.add_child(info)
	var ah := CheckButton.new()
	ah.name = "AutoHuntToggle"
	ah.text = "Вкл"
	ah.focus_mode = Control.FOCUS_NONE
	ah.add_theme_font_size_override("font_size", UiTheme.fs(18))
	ah.button_pressed = GameState.auto_hunt
	ah.disabled = p == null
	ah.toggled.connect(func(on: bool) -> void:
		if is_instance_valid(p):
			p.auto_hunt.set_active(on))
	hh.add_child(ah)
	_special_box.add_child(UiTheme.section_title("Навыки в автобое", 21))
	if cd == null:
		return
	for sk in cd.skills:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiTheme.inset(12, 8))
		_special_box.add_child(row)
		var h := UiTheme.hbox(12)
		row.add_child(h)
		var icon := IconView.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.icon_id = sk.icon
		icon.tint = sk.color
		icon.rarity = 4 if sk.is_ultimate else 2
		icon.dim = not GameState.is_skill_unlocked(sk)
		h.add_child(icon)
		var v := UiTheme.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UiTheme.label(sk.display_name, 20, sk.color.lerp(Color.WHITE, 0.4), &"bold"))
		var ok := AutoHunt.supports(sk, cd)
		v.add_child(UiTheme.label(_role(sk) + ("" if ok else "  ·  только вручную"), 15, UiTheme.TEXT_DIM))
		var cb := CheckButton.new()
		cb.name = "Auto_" + String(sk.id)
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", UiTheme.fs(16))
		cb.text = "Авто"
		cb.button_pressed = ok and GameState.is_auto_skill(sk)
		cb.disabled = not ok
		cb.tooltip_text = "Использовать навык в автобое" if ok else "Этот навык в автобое не используется — только вручную"
		cb.toggled.connect(func(on: bool) -> void:
			GameState.set_auto_skill(sk, on)
			Audio.play(&"click", 0.05, -10.0))
		h.add_child(cb)


func _show_special_help() -> void:
	_clear_detail()
	_detail_head(&"crit", Color(0.6, 0.9, 0.65), "Автобой", "Особое умение", false)
	_detail_row(&"sparkle", "Состояние", "Включён" if GameState.auto_hunt else "Выключен", UiTheme.GOOD if GameState.auto_hunt else UiTheme.TEXT_DIM)
	var n := 0
	var cd := GameState.class_data()
	if cd:
		for sk in cd.skills:
			if AutoHunt.supports(sk, cd) and GameState.is_auto_skill(sk):
				n += 1
	_detail_row(&"skills", "Навыков в автобое", str(n), UiTheme.TEXT)
	var r := UiTheme.rich()
	r.text = "[color=#c4b8e6]Автобой применяет отмеченные навыки по очереди, когда хватает маны и монстр в зоне действия. Зелья пьются при низком здоровье. Выключите навык, чтобы приберечь его для ручного боя.[/color]"
	_detail_box.add_child(r)


# =================================================================== detail helpers
func _clear_detail() -> void:
	for c in _detail_box.get_children():
		_detail_box.remove_child(c)
		c.queue_free()


func _detail_head(icon: StringName, tint: Color, title: String, sub: String, locked: bool) -> void:
	var n := TreeNodeButton.new(104.0)
	n.icon_id = icon
	n.tint = tint
	n.locked = locked
	n.disabled = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detail_box.add_child(n)
	var t := UiTheme.label(title, 26, UiTheme.TEXT, &"title")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(t)
	var s := UiTheme.label(sub, 17, UiTheme.FRAME, &"bold")
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(s)
	_detail_box.add_child(UiTheme.hsep())


func _detail_row(icon: StringName, name_text: String, value: String, col: Color, parent: Control = null) -> void:
	var h := UiTheme.hbox(8)
	h.add_child(UiIcon.make(icon, 22, Color(0.82, 0.74, 1.0)))
	var n := UiTheme.label(name_text, 17, UiTheme.TEXT_DIM)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var v := UiTheme.label(value, 17, col, &"bold")
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.custom_minimum_size.x = 120
	h.add_child(v)
	(parent if parent else _detail_box).add_child(h)
