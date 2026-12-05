extends UiWindow
## Quest log: active, available (known givers) and completed quests.

var _list: VBoxContainer
var _details: RichTextLabel
var _selected: QuestData

const NPC_NAMES := {&"elder": "Староста Мирон", &"alchemist": "Алхимик Лира", &"blacksmith": "Кузнец Горан", &"merchant": "Торговка Марфа", &"captain": "Капитан Борис"}
const KIND_NAMES := {&"kill": "Охота", &"boss": "Босс", &"explore": "Исследование", &"escort": "Сопровождение", &"dungeon": "Подземелье", &"collect": "Сбор", &"talk": "Поручение"}


func _init() -> void:
	super._init()
	window_title = "Журнал заданий"
	panel_size = Vector2(1300, 780)
	full_screen = true
	uses_nav = true


func _build(_ctx: Variant) -> void:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var h := UiTheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var lp := UiWindow.glass_panel(12)
	lp.custom_minimum_size.x = clampf(available_width() * 0.34, 340.0, 500.0)
	h.add_child(lp)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(sc)
	_list = UiTheme.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var det := PanelContainer.new()
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.add_theme_stylebox_override("panel", UiTheme.glass(18, 18))
	h.add_child(det)
	var ds := ScrollContainer.new()
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	det.add_child(ds)
	_details = UiTheme.rich()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_font_size_override("normal_font_size", UiTheme.fs(20))
	ds.add_child(_details)
	var act := Quests.active_quests()
	if not act.is_empty():
		_selected = act[0]
	refresh()


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var groups := {"active": [], "ready": [], "available": [], "done": []}
	for q: QuestData in GameDB.quests.values():
		var st := Quests.state(q.id)
		if groups.has(st):
			(groups[st] as Array).append(q)
	_section("Готовы к сдаче", groups["ready"], UiTheme.GOOD)
	_section("Активные", groups["active"], UiTheme.GOLD)
	_section("Доступные", groups["available"], Color(0.6, 0.85, 1.0))
	_section("Выполненные", groups["done"], UiTheme.TEXT_DIM)
	_show()


func _section(title: String, qs: Array, col: Color) -> void:
	if qs.is_empty():
		return
	_list.add_child(UiTheme.label(title, 22, col, &"title"))
	for q: QuestData in qs:
		var b := UiTheme.button(("★ " if q.story else "") + q.title, func() -> void:
			_selected = q
			_show(), Vector2(0, 46), 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = q == _selected
		_list.add_child(b)


func _show() -> void:
	if _selected == null:
		_details.text = "[color=#b0a890]Нет активных заданий. Поговорите с жителями Дубравы — у кого есть работа, над головой горит «!».[/color]"
		return
	var q := _selected
	var st := Quests.state(q.id)
	var s := "[font_size=28][b][color=#f5cc6a]%s[/color][/b][/font_size]\n" % q.title
	s += "[color=#b0a890]%s · %s%s[/color]\n\n" % [KIND_NAMES.get(q.kind, "Задание"), "Сюжетное" if q.story else "Побочное", " · с уровня %d" % q.min_level if q.min_level > 1 else ""]
	s += q.description + "\n\n"
	s += "[b]Цель:[/b] %s" % q.objective
	if q.count > 1 and (st == "active" or st == "ready"):
		s += "  [color=#f5cc6a](%d/%d)[/color]" % [mini(Quests.progress(q.id), q.count), q.count]
	var who: StringName = q.turn_in if q.turn_in != &"" else q.giver
	s += "\n[b]Выдаёт:[/b] %s   [b]Сдать:[/b] %s\n" % [NPC_NAMES.get(q.giver, String(q.giver)), NPC_NAMES.get(who, String(who))]
	s += "\n[b]Награда:[/b] [color=#f5cc6a]%d опыта, %d золота[/color]" % [q.xp_reward, q.gold_reward]
	if q.item_rewards.size() > 0:
		s += "[color=#8fb8ff] + предметы[/color]"
	match st:
		"ready":
			s += "\n\n[color=#6fe86f]✔ Выполнено — вернитесь к %s.[/color]" % NPC_NAMES.get(who, String(who))
		"done":
			s += "\n\n[color=#8a8476]Задание завершено.[/color]"
		"available":
			s += "\n\n[color=#8fb8ff]Можно взять у %s.[/color]" % NPC_NAMES.get(q.giver, String(q.giver))
	_details.text = s
