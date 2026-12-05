extends UiWindow
## Bestiary: monster families on the left, the chosen family's lore rank
## (bonus, progress to the next rank) and its monsters on the right. Monsters
## the hero has not defeated yet are shown as "???" silhouettes.

const DMG_NAMES := {&"physical": "физический", &"fire": "огонь", &"ice": "лёд", &"lightning": "молния", &"poison": "яд",
	&"arcane": "тайная магия", &"nature": "природа", &"holy": "свет"}

var _family: StringName = &""
var _list: VBoxContainer
var _detail: VBoxContainer


func _init() -> void:
	super._init()
	window_title = "Бестиарий"
	panel_size = Vector2(1240, 780)
	help_text = "Каждая победа записывается в бестиарий. Победы над монстрами одного рода повышают ранг знатока: %s побед. Каждый ранг навсегда даёт +3%% урона по этому роду и −3%% получаемого от него урона, а также награду золотом." % "/".join(Bestiary.THRESHOLDS.map(func(t: int) -> String: return str(t)))


func _build(_ctx: Variant) -> void:
	var row := UiTheme.hbox(14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left_sc := ScrollContainer.new()
	left_sc.custom_minimum_size = Vector2(330, 0)
	left_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(left_sc)
	_list = UiTheme.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sc.add_child(_list)
	var right_sc := ScrollContainer.new()
	right_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(right_sc)
	_detail = UiTheme.vbox(12)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sc.add_child(_detail)
	var fams := Bestiary.families()
	if not fams.is_empty():
		_family = fams[0]
	refresh()


func refresh() -> void:
	for c in _list.get_children():
		c.name = "_old_" + str(c.get_instance_id())
		c.queue_free()
	var total := GameDB.monsters.size()
	var sum := UiTheme.label("Открыто записей: %d из %d" % [Bestiary.discovered_count(), total], 17, UiTheme.TEXT_DIM)
	sum.name = "Summary"
	_list.add_child(sum)
	for f in Bestiary.families():
		_list.add_child(_family_button(f))
	_build_detail()


func _family_button(f: StringName) -> Button:
	var b := Button.new()
	b.name = "Fam_" + String(f)
	b.set_meta(&"label", Bestiary.family_name(f))
	b.custom_minimum_size = Vector2(0, 74)
	b.toggle_mode = true
	b.button_pressed = f == _family
	b.focus_mode = Control.FOCUS_NONE
	var col := Bestiary.family_color(f)
	b.add_theme_stylebox_override("normal", UiTheme.box(Color(0.08, 0.07, 0.16, 0.9), Color(col, 0.45), 2, 12, 0, 8))
	b.add_theme_stylebox_override("hover", UiTheme.box(Color(0.12, 0.1, 0.22, 0.95), Color(col, 0.8), 2, 12, 0, 8))
	b.add_theme_stylebox_override("pressed", UiTheme.box(Color(col.darkened(0.7), 0.95), col, 3, 12, 0, 8))
	b.pressed.connect(func() -> void:
		_family = f
		refresh())
	var h := UiTheme.hbox(10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := IconView.new()
	ic.custom_minimum_size = Vector2(58, 58)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.icon_id = Bestiary.family_icon(f)
	ic.rarity = clampi(Bestiary.rank(f), 0, 4)
	h.add_child(ic)
	var v := UiTheme.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var nm := UiTheme.label(Bestiary.family_name(f), 20, col.lerp(Color.WHITE, 0.3), &"bold")
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	var r := Bestiary.rank(f)
	var sub := UiTheme.label("%s · побед: %d" % [Bestiary.RANK_NAMES[r], Bestiary.family_kills(f)], 16, UiTheme.TEXT_DIM)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.clip_text = true
	v.add_child(sub)
	return b


func _build_detail() -> void:
	for c in _detail.get_children():
		c.name = "_old_" + str(c.get_instance_id())
		c.queue_free()
	if _family == &"":
		return
	var col := Bestiary.family_color(_family)
	var head := UiTheme.hbox(14)
	_detail.add_child(head)
	var ic := IconView.new()
	ic.custom_minimum_size = Vector2(96, 96)
	ic.icon_id = Bestiary.family_icon(_family)
	ic.rarity = clampi(Bestiary.rank(_family), 0, 4)
	head.add_child(ic)
	var hv := UiTheme.vbox(6)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var r := Bestiary.rank(_family)
	var kills := Bestiary.family_kills(_family)
	var title := UiTheme.rich()
	title.name = "FamilyTitle"
	title.text = "[font_size=%d][b][color=#%s]%s[/color][/b][/font_size]   [color=#ffd36a]ранг «%s»[/color]" % [
		UiTheme.fs(28), UiTheme.color_hex(col.lerp(Color.WHITE, 0.3)), Bestiary.family_name(_family), Bestiary.RANK_NAMES[r]]
	hv.add_child(title)
	var bonus := UiTheme.label("Бонус знатока: +%d%% урона по роду, −%d%% получаемого урона" % [roundi(Bestiary.BONUS_PER_RANK * r * 100.0),
		roundi(Bestiary.BONUS_PER_RANK * r * 100.0)] if r > 0 else "Бонуса пока нет — победите %d монстров этого рода." % Bestiary.THRESHOLDS[0], 17,
		UiTheme.GOOD if r > 0 else UiTheme.TEXT_DIM)
	bonus.name = "FamilyBonus"
	bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(bonus)
	var bar := UiTheme.bar(col, 16.0)
	bar.name = "RankBar"
	var lo := 0 if r == 0 else Bestiary.THRESHOLDS[r - 1]
	var hi := Bestiary.THRESHOLDS[mini(r, Bestiary.THRESHOLDS.size() - 1)]
	bar.min_value = lo
	bar.max_value = hi
	bar.value = clampi(kills, lo, hi) if r < Bestiary.THRESHOLDS.size() else hi
	hv.add_child(bar)
	var nxt := "Высший ранг достигнут!" if r >= Bestiary.THRESHOLDS.size() else \
		"До ранга «%s»: ещё %d побед (награда %d золота)" % [Bestiary.RANK_NAMES[r + 1], Bestiary.to_next(_family), Bestiary.reward_gold(r + 1, GameState.level)]
	var nl := UiTheme.label(nxt, 16, UiTheme.TEXT_DIM)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(nl)
	_detail.add_child(UiTheme.hsep())
	var flow := HFlowContainer.new()
	flow.name = "Monsters"
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	_detail.add_child(flow)
	for m in Bestiary.monsters_of(_family):
		flow.add_child(_monster_card(m, col))


func _monster_card(m: MonsterData, col: Color) -> PanelContainer:
	var known := Bestiary.discovered(m.id)
	var p := PanelContainer.new()
	p.name = "Mon_" + String(m.id)
	p.custom_minimum_size = Vector2(268, 0)
	var border := Color(1.0, 0.75, 0.25) if m.is_boss else Color(col, 0.6)
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.06, 0.13, 0.92), border if known else Color(0.3, 0.3, 0.36), 2, 10, 0, 10))
	var v := UiTheme.vbox(4)
	p.add_child(v)
	var nm := UiTheme.label((m.display_name if known else "???") + ("  · босс" if m.is_boss else ""), 19,
		(Color(1.0, 0.82, 0.4) if m.is_boss else col.lerp(Color.WHITE, 0.4)) if known else UiTheme.TEXT_DIM, &"bold")
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	if not known:
		var hint := UiTheme.label("Победите этого монстра, чтобы узнать о нём больше.", 15, UiTheme.TEXT_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(hint)
		return p
	var info := UiTheme.rich()
	var res: Array[String] = []
	for k in m.resistances:
		var val := float(m.resistances[k])
		if absf(val) >= 0.05:
			res.append("%s %+d%%" % [DMG_NAMES.get(StringName(str(k)), str(k)), roundi(val * 100.0)])
	info.text = "[color=#b0a890]Побед:[/color] [b]%d[/b]\n[color=#b0a890]Урон:[/color] %s\n[color=#b0a890]Здоровье:[/color] %d (+%d за уровень)%s" % [
		Bestiary.kills_of(m.id), DMG_NAMES.get(m.damage_type, String(m.damage_type)), roundi(m.base_hp), roundi(m.hp_per_level),
		("\n[color=#b0a890]Сопротивления:[/color] " + ", ".join(res)) if not res.is_empty() else ""]
	v.add_child(info)
	return p
