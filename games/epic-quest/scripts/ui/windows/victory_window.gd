extends UiWindow
## Boss victory screen: rewards summary with rarity frames and "collect all".

var _boss_id: StringName
var _rewards: Array = []


func _init() -> void:
	super._init()
	panel_size = Vector2(1100, 700)


func close_on_backdrop() -> bool:
	return false


func _build(ctx: Variant) -> void:
	var arr: Array = ctx if ctx is Array else []
	_boss_id = arr[0] if arr.size() > 0 else &""
	_rewards = arr[1] if arr.size() > 1 else []
	var md := GameDB.get_monster(_boss_id)
	title_label.text = "ПОБЕДА!"
	title_label.add_theme_font_size_override("font_size", mini(UiTheme.fs(44), 46))
	title_label.add_theme_color_override("font_color", UiTheme.GOLD)
	var v := UiTheme.vbox(14)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(v)
	var sub := UiTheme.title("%s повержен!" % (md.display_name if md else "Босс"), 30)
	sub.add_theme_color_override("font_color", Color(1, 0.6, 0.35))
	v.add_child(sub)
	var lore_text := "Над Изумрудными лугами снова светит солнце. Жители Дубравы будут слагать о вас песни. Камень телепортации теперь откроет путь в Зачарованный лес."
	match _boss_id:
		&"gloomwing":
			lore_text = "Яд уходит из Зачарованного леса, светлячки снова кружат над тропами. Камень телепортации откроет путь в Пустыню забытого солнца."
		&"sand_colossus":
			lore_text = "Колосс рассыпался в песок, и караваны снова идут через барханы. Впереди — Ледяные горы."
		&"ice_giant":
			lore_text = "Трон Великана пуст, метель стихает над перевалами. Путь в Пылающую преисподнюю открыт."
		&"ash_lord":
			lore_text = "Владыка Пепла низвергнут, и над преисподней впервые за века показалось солнце. Но высоко в облаках безумствует павший бог — путь в Небесное королевство открыт."
		&"fallen_god":
			lore_text = "Падший бог Этерии обрёл покой, и небесные острова снова сияют. Но его смерть разорвала ткань мира — открыт разлом в Бездну Хаоса."
		&"world_eater":
			lore_text = "Пожиратель Миров уничтожен, и Бездна смыкается навсегда. Вы спасли не только Этерию, но и все миры. Легенда завершена!"
	var lore := UiTheme.label(lore_text, 19, UiTheme.TEXT, &"title")
	lore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(lore)
	var gold := 0
	var xp := 0
	var items: Array[ItemInstance] = []
	for r: Variant in _rewards:
		if r is Dictionary:
			gold += int((r as Dictionary).get("gold", 0))
			xp += int((r as Dictionary).get("xp", 0))
		elif r is ItemInstance:
			items.append(r)
	var stats := UiTheme.label("+%d опыта   ·   +%d золота" % [xp, gold], 24, UiTheme.GOLD, &"bold")
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stats)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grid)
	for it in items:
		var card := UiTheme.vbox(4)
		card.custom_minimum_size.x = 150
		var slot := ItemSlot.new(110.0)
		slot.set_item(it)
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.tooltip_text = it.display_name()
		card.add_child(slot)
		var l := UiTheme.label(it.display_name(), 16, Rarity.color(it.rarity), &"bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(l)
		grid.add_child(card)
	var hint := UiTheme.label("Трофеи лежат на арене рядом с вами.", 16, UiTheme.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	var row := UiTheme.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UiTheme.button("Забрать всё", _collect, Vector2(280, 60), 22))
	row.add_child(UiTheme.button("Позже", close, Vector2(180, 60), 20))
	Audio.play(&"quest_done")


func _collect() -> void:
	var p: Player = game_ui.get("world").get("player")
	var n := 0
	for d in get_tree().get_nodes_in_group(&"loot"):
		if d is LootDrop and p and (d as LootDrop).global_position.distance_to(p.global_position) < 45.0:
			if (d as LootDrop).item and GameState.inventory.is_full():
				continue
			(d as LootDrop).interact(p)
			n += 1
	if n == 0:
		notify("Рядом нет трофеев", UiTheme.TEXT_DIM)
	close()
