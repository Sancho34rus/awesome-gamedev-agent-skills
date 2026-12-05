class_name ItemTooltip
extends RefCounted
## Builds the BBCode description of an item, including a stat comparison
## against what is currently equipped (green = better, red = worse).

const CATEGORY_NAMES := ["Оружие", "Доспех", "Украшение", "Расходник", "Материал", "Квестовый предмет"]
const WEAPON_NAMES := {&"sword": "Меч", &"greatsword": "Двуручный меч", &"axe": "Топор", &"greataxe": "Двуручный топор",
	&"dagger": "Кинжал", &"bow": "Лук", &"crossbow": "Арбалет", &"staff": "Посох", &"wand": "Жезл", &"shield": "Щит", &"tome": "Фолиант"}


static func describe(it: ItemInstance, compare := true) -> String:
	var d := it.data()
	if d == null:
		return "???"
	var col := UiTheme.color_hex(Rarity.color(it.rarity))
	var s := "[font_size=24][b][color=#%s]%s[/color][/b][/font_size]\n" % [col, it.display_name()]
	var kind := String(CATEGORY_NAMES[d.category])
	if d.weapon_type != &"":
		kind = WEAPON_NAMES.get(d.weapon_type, kind)
		if d.two_handed and d.weapon_type != &"bow" and d.weapon_type != &"crossbow" and d.weapon_type != &"staff":
			kind += " (двуручное)"
		elif d.weapon_type == &"staff":
			kind += " (маг и друид держат одной рукой)"
	elif d.slot != &"":
		kind = String(GameState.SLOT_NAMES.get(d.slot, kind)) if d.slot != &"ring" else "Кольцо"
	s += "[color=#%s]%s[/color]  [color=#b0a890]%s[/color]\n" % [col, Rarity.display_name(it.rarity), kind]
	if d.is_equipment():
		s += "[color=#b0a890]Уровень предмета %d[/color]" % it.item_level
		if d.rank > 1:
			s += "   [color=#ffd36a]Ранг %s[/color]" % ["I", "II", "III", "IV", "V", "VI", "VII"][clampi(d.rank - 1, 0, 6)]
		if d.required_level > 1:
			var req_col := "e8e0d0" if GameState.level >= d.required_level else "ff6a60"
			s += "   [color=#%s]Треб. уровень %d[/color]" % [req_col, d.required_level]
		s += "\n"
		var mine := it.total_stats()
		var other: ItemInstance = GameState.compare_target(it) if compare else null
		if other == it:
			other = null
		var theirs: Dictionary = other.total_stats() if other else {}
		var keys: Array = []
		for k in Stats.ORDER:
			if mine.has(k) or (compare and theirs.has(k)):
				keys.append(k)
		var base_keys := it.stats.keys()
		for k: StringName in keys:
			var v := float(mine.get(k, 0.0))
			var line := ""
			if v != 0.0:
				var is_affix := not base_keys.has(k)
				line = ("[color=#8fb8ff]%s[/color]" if is_affix else "%s") % Stats.line(k, v)
			if other:
				var diff := v - float(theirs.get(k, 0.0))
				if absf(diff) > 0.001:
					var dc := "6fe86f" if diff > 0 else "ff6a60"
					line += "  [color=#%s](%s)[/color]" % [dc, Stats.format_value(k, diff)]
			if line != "":
				s += line + "\n"
		if other:
			var dp := it.power() - other.power()
			var verdict := "[color=#6fe86f]▲ Лучше надетого[/color]" if dp > 0.5 else ("[color=#ff6a60]▼ Хуже надетого[/color]" if dp < -0.5 else "[color=#b0a890]≈ Равноценно[/color]")
			s += "%s  [color=#b0a890](сила %d / %d)[/color]\n" % [verdict, int(it.power()), int(other.power())]
		elif compare and d.is_equipment():
			s += "[color=#6fe86f]Слот свободен[/color]  [color=#b0a890](сила %d)[/color]\n" % int(it.power())
		if d.set_id != &"" and GameDB.sets.has(d.set_id):
			var st: Dictionary = GameDB.sets[d.set_id]
			var have := GameState.set_bonus_count(d.set_id)
			s += "\n[color=#6fe86f]Комплект: %s (%d)[/color]\n" % [st["name"], have]
			var bonus: Dictionary = st["bonus"]
			for n: int in bonus:
				var active := have >= n
				var parts: Array[String] = []
				var bd: Dictionary = bonus[n]
				for k2: StringName in bd:
					parts.append(Stats.line(k2, float(bd[k2])))
				s += "[color=#%s](%d) %s[/color]\n" % ["6fe86f" if active else "7a7468", n, ", ".join(parts)]
		s += "[color=#b0a890]Для классов:[/color] %s\n" % Crafting.classes_bbcode(d)
		if not Crafting.classes_for(d).has(GameState.class_id):
			var cd := GameState.class_data()
			s += "[color=#ff6a60]%s не может это надеть[/color]\n" % (cd.display_name if cd else "Ваш класс")
	elif d.category == ItemData.Category.CONSUMABLE:
		if d.heal_amount > 0.0:
			s += "[color=#6fe86f]Восстанавливает %d%% здоровья[/color]\n" % int(d.heal_amount * 100)
		if d.mana_amount > 0.0:
			s += "[color=#8fb8ff]Восстанавливает %d%% маны[/color]\n" % int(d.mana_amount * 100)
	if d.description != "":
		s += "\n[i][color=#c8bfa8]%s[/color][/i]\n" % d.description
	if d.source_text != "":
		s += "[color=#8a8476]Источник: %s[/color]\n" % d.source_text
	s += "[color=#f5cc6a]Цена продажи: %d з.[/color]" % it.sell_price()
	return s
