extends UiWindow
## NPC conversation: greeting, quests (accept / progress / turn in with
## rewards) and the NPC's services (shop, forge, alchemy, stash).

var npc: Npc
var _text: RichTextLabel
var _options: VBoxContainer
var _portrait: CharacterPreview

const SERVICE_NAMES := {"shop_potions": "Купить зелья и травы", "shop_gear": "Торговать снаряжением", "forge": "Кузница: улучшение, разбор, ковка",
	"alchemy": "Алхимия: варить зелья", "stash": "Открыть склад", "blessings": "Получить благословения (на 1 час)"}


func _init() -> void:
	super._init()
	panel_size = Vector2(1180, 700)


func _build(ctx: Variant) -> void:
	npc = ctx as Npc
	if npc == null:
		return
	title_label.text = npc.display_name
	var h := UiTheme.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var left := UiTheme.vbox(6)
	left.custom_minimum_size.x = 340
	h.add_child(left)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiTheme.box(Color(0.07, 0.1, 0.22), UiTheme.FRAME, 2, 12, 6, 0))
	left.add_child(frame)
	_portrait = CharacterPreview.new()
	_portrait.zoom = 1.45
	frame.add_child(_portrait)
	_portrait.show_hero(npc.appearance_full(), npc.class_look, {})
	var role := UiTheme.label(npc.role, 20, UiTheme.GOLD, &"title")
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(role)
	var right := UiTheme.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	var ts := ScrollContainer.new()
	ts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ts.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(ts)
	_text = UiTheme.rich()
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", UiTheme.fs(21))
	_text.add_theme_font_size_override("italics_font_size", UiTheme.fs(21))
	ts.add_child(_text)
	right.add_child(UiTheme.hsep())
	_options = UiTheme.vbox(8)
	right.add_child(_options)
	_show_main()


func _option(text: String, cb: Callable, color := UiTheme.TEXT) -> void:
	var b := UiTheme.button(text, cb, Vector2(0, 52), 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_color_override("font_color", color)
	_options.add_child(b)


func _clear() -> void:
	for c in _options.get_children():
		c.queue_free()


func _show_main() -> void:
	_clear()
	_text.text = "[i]«%s»[/i]" % npc.greeting
	for q in Quests.quests_for_npc(npc.npc_id):
		var st := Quests.state(q.id)
		var mark := "[!] " if st == "available" else ("[?] " if st == "ready" else "[…] ")
		var col := UiTheme.GOLD if st == "available" else (UiTheme.GOOD if st == "ready" else UiTheme.TEXT_DIM)
		var qq := q
		_option(mark + q.title + ("  (сюжет)" if q.story else ""), func() -> void: _show_quest(qq), col)
	for s in npc.services:
		var sid := String(s)
		_option("➤ " + String(SERVICE_NAMES.get(sid, sid)), func() -> void: _open_service(sid))
	_option("До встречи.", close, UiTheme.TEXT_DIM)


func _show_quest(q: QuestData) -> void:
	_clear()
	var st := Quests.state(q.id)
	var s := "[font_size=26][b][color=#f5cc6a]%s[/color][/b][/font_size]\n\n" % q.title
	if st == "ready":
		s += "[i]«%s»[/i]\n\n" % (q.completion_text if q.completion_text != "" else "Отличная работа! Вот твоя награда.")
	else:
		s += "%s\n\n" % q.description
		s += "[b]Цель:[/b] %s" % q.objective
		if q.count > 1:
			s += "  (%d/%d)" % [mini(Quests.progress(q.id), q.count), q.count]
		s += "\n\n"
	s += "[b]Награда:[/b] [color=#f5cc6a]%d опыта · %d золота[/color]" % [q.xp_reward, q.gold_reward]
	if q.item_rewards.size() > 0:
		var names: Array[String] = []
		for r in q.item_rewards:
			if String(r).begins_with("@"):
				names.append("снаряжение (%s+)" % Rarity.display_name(q.reward_rarity).to_lower())
			else:
				var d := GameDB.get_item(StringName(r))
				names.append(d.display_name if d else String(r))
		s += "\n[color=#8fb8ff]Предметы: %s[/color]" % ", ".join(names)
	_text.text = s
	match st:
		"available":
			_option("Принять задание", func() -> void:
				Quests.accept(q.id)
				_after_change(), UiTheme.GOOD)
		"ready":
			_option("Сдать задание и получить награду", func() -> void:
				if Quests.turn_in(q.id):
					npc.play_happy()
				else:
					notify("Не хватает предметов для сдачи")
				_after_change(), UiTheme.GOOD)
		"active":
			_option("Я ещё работаю над этим.", _show_main, UiTheme.TEXT_DIM)
	_option("Назад", _show_main, UiTheme.TEXT_DIM)


func _after_change() -> void:
	npc.refresh_marker()
	_show_main()


func _open_service(sid: String) -> void:
	match sid:
		"shop_potions", "shop_gear":
			game_ui.call("replace_window", &"shop", {"npc": npc, "kind": StringName(sid)})
		"forge":
			game_ui.call("replace_window", &"forge", {"npc": npc, "station": &"forge"})
		"alchemy":
			game_ui.call("replace_window", &"forge", {"npc": npc, "station": &"alchemy"})
		"stash":
			game_ui.call("replace_window", &"stash", npc)
		"blessings":
			_show_blessings()


## The priestess: buy hour-long blessings one by one or all at once.
func _show_blessings() -> void:
	_clear()
	var pl := get_tree().get_first_node_in_group(&"player") as Player
	var lvl := GameState.level
	var s := "[i]«Свет храма укрепит тебя в пути. Каждое благословение длится час.»[/i]\n\n"
	for id: StringName in Blessings.DEFS:
		var def: Dictionary = Blessings.DEFS[id]
		var left := float(GameState.blessings.get(id, 0.0))
		s += "[color=#%s][b]%s[/b][/color] — %s" % [(def["color"] as Color).to_html(false), def["name"], def["desc"]]
		if left > 0.0:
			s += "  [color=#6fe86f](ещё %s)[/color]" % Blessings.format_time(left)
		s += "\n"
	s += "\n[color=#f5cc6a]Золото: %d[/color]" % GameState.gold
	_text.text = s
	var all_price := Blessings.price_all(lvl)
	_option("✦ Все благословения сразу — %d з. (скидка 20%%)" % all_price, func() -> void:
		_buy_blessings(Blessings.DEFS.keys(), all_price, pl), UiTheme.GOLD)
	for id: StringName in Blessings.DEFS:
		var bid := id
		var p := Blessings.price(id, lvl)
		_option("%s — %d з." % [Blessings.display_name(id), p], func() -> void:
			_buy_blessings([bid], p, pl), Blessings.DEFS[id]["color"])
	_option("Назад", _show_main, UiTheme.TEXT_DIM)


func _buy_blessings(ids: Array, cost: int, pl: Player) -> void:
	if GameState.gold < cost:
		notify("Недостаточно золота")
		return
	if pl == null:
		return
	GameState.add_gold(-cost)
	for id: StringName in ids:
		pl.bless(id)
	Audio.play(&"buff")
	npc.play_happy()
	SaveManager.save_game()
	_show_blessings()
