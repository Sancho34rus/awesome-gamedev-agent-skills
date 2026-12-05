class_name Crafting
extends RefCounted
## Professions, dismantling and crafting gear to order (balance lives here).
##
## Three professions can be learned:
##   Оружейник — weapons (swords, axes, bows, staves, wands, daggers);
##   Бронник   — armour pieces and shields;
##   Ювелир    — rings, necklaces, tomes and totems.
## Anyone can dismantle gear into materials. Crafting a piece needs the
## matching profession; its level (1–10) decides the best quality available
## and adds a small stat bonus. Crafting and dismantling give profession XP.

const PROFESSIONS := {
	&"weaponsmith": {"name": "Оружейник", "icon": &"sword", "color": Color(1.0, 0.62, 0.35),
		"desc": "Куёт любое оружие: мечи, топоры, луки, арбалеты, посохи, жезлы и кинжалы."},
	&"armorsmith": {"name": "Бронник", "icon": &"shield", "color": Color(0.55, 0.78, 1.0),
		"desc": "Шьёт и куёт доспехи: шлемы, наплечники, нагрудники, перчатки, поножи, сапоги и щиты."},
	&"jeweler": {"name": "Ювелир", "icon": &"ring", "color": Color(0.85, 0.6, 1.0),
		"desc": "Создаёт кольца, амулеты, магические книги и тотемы."},
}
const ORDER: Array[StringName] = [&"weaponsmith", &"armorsmith", &"jeweler"]
const LEARN_COST := 50
const MAX_LEVEL := 10
const MAX_XP := 99999
## Best quality a profession level can make: levels 1–2 green, 3–4 blue,
## 5–7 purple, 8+ orange (legendary).
const RARITY_BY_LEVEL := [0, 1, 1, 2, 2, 3, 3, 3, 4, 4, 4]
const LEVEL_NEEDED := {0: 1, 1: 1, 2: 3, 3: 5, 4: 8}
const CASTER_WEAPONS: Array[StringName] = [&"staff", &"wand"]
const RANGED_WEAPONS: Array[StringName] = [&"bow", &"crossbow"]
const JEWEL_OFFHANDS: Array[StringName] = [&"tome"]


# ------------------------------------------------------------------ professions
static func is_learned(id: StringName) -> bool:
	return GameState.professions.has(id)


static func xp_of(id: StringName) -> int:
	return int(GameState.professions.get(id, 0))


## XP needed to go from level n to n+1.
static func xp_to_next(n: int) -> int:
	return 40 + 30 * n


static func level_of(id: StringName) -> int:
	if not is_learned(id):
		return 0
	var xp := xp_of(id)
	var lvl := 1
	while lvl < MAX_LEVEL and xp >= xp_to_next(lvl):
		xp -= xp_to_next(lvl)
		lvl += 1
	return lvl


## [xp into the current level, xp needed for the next one] (0, 0 at max level).
static func level_progress(id: StringName) -> Vector2i:
	var xp := xp_of(id)
	var lvl := 1
	while lvl < MAX_LEVEL and xp >= xp_to_next(lvl):
		xp -= xp_to_next(lvl)
		lvl += 1
	if lvl >= MAX_LEVEL:
		return Vector2i.ZERO
	return Vector2i(xp, xp_to_next(lvl))


static func max_rarity(id: StringName) -> int:
	return RARITY_BY_LEVEL[clampi(level_of(id), 0, MAX_LEVEL)] if is_learned(id) else -1


static func prof_name(id: StringName) -> String:
	return String((PROFESSIONS.get(id, {}) as Dictionary).get("name", String(id)))


## Learns a profession for LEARN_COST gold. Returns "" or an error message.
static func learn(id: StringName) -> String:
	if not PROFESSIONS.has(id):
		return "Неизвестная профессия"
	if is_learned(id):
		return "Профессия уже изучена"
	if GameState.gold < LEARN_COST:
		return "Нужно %d золота" % LEARN_COST
	GameState.add_gold(-LEARN_COST)
	GameState.professions[id] = 0
	GameState.mark_dirty()
	EventBus.notify.emit("Изучена профессия: %s" % prof_name(id), UiTheme.GOLD)
	return ""


static func add_xp(id: StringName, amount: int) -> void:
	if not is_learned(id) or amount <= 0:
		return
	var before := level_of(id)
	GameState.professions[id] = mini(MAX_XP, xp_of(id) + amount)
	var after := level_of(id)
	if after > before:
		EventBus.notify.emit("%s: уровень %d!" % [prof_name(id), after], UiTheme.GOLD)


## Which profession makes / benefits from this item ("" for non-gear).
static func profession_for(d: ItemData) -> StringName:
	if d == null or not d.is_equipment():
		return &""
	if d.slot == &"main_hand":
		return &"weaponsmith"
	if d.slot == &"off_hand":
		if d.weapon_type == &"dagger":
			return &"weaponsmith"
		if JEWEL_OFFHANDS.has(d.weapon_type):
			return &"jeweler"
		return &"armorsmith"
	if d.category == ItemData.Category.ACCESSORY or d.slot in [&"ring", &"necklace", &"ring_1", &"ring_2"]:
		return &"jeweler"
	return &"armorsmith"


# ------------------------------------------------------------------ who can use it
## Classes that can use this piece of gear.
static func classes_for(d: ItemData) -> Array[StringName]:
	var out: Array[StringName] = []
	for cid: StringName in GameDB.class_order:
		var cd := GameDB.get_class_data(cid)
		if cd == null:
			continue
		if d.class_restriction.size() > 0 and not d.class_restriction.has(String(cid)):
			continue
		if d.slot == &"main_hand" and not cd.allowed_weapons.has(String(d.weapon_type)):
			continue
		if d.slot == &"off_hand" and not cd.allowed_offhands.has(String(d.weapon_type)):
			continue
		out.append(cid)
	return out


## "Рыцарь, Берсерк" with the hero's own class highlighted (BBCode).
static func classes_bbcode(d: ItemData) -> String:
	var list := classes_for(d)
	if list.size() == GameDB.class_order.size():
		return "[color=#6fe86f]все классы[/color]"
	if list.is_empty():
		return "[color=#ff6a60]никому[/color]"
	var parts: Array[String] = []
	for cid in list:
		var cd := GameDB.get_class_data(cid)
		var n := cd.display_name if cd else String(cid)
		parts.append(("[color=#6fe86f][b]%s[/b][/color]" if cid == GameState.class_id else "[color=#e8e0d0]%s[/color]") % n)
	return ", ".join(parts)


# ------------------------------------------------------------------ dismantling
## Materials returned when an item is dismantled (profession level adds a little).
static func salvage_result(it: ItemInstance) -> Dictionary:
	var d := it.data()
	var out := {}
	if d == null or not d.is_equipment():
		return out
	var r := it.rarity
	var prof := profession_for(d)
	var extra := level_of(prof) / 3
	match prof:
		&"weaponsmith":
			out[&"iron_ore"] = 2 + r + it.upgrade / 2 + extra + (1 if d.two_handed else 0)
			if CASTER_WEAPONS.has(d.weapon_type):
				out[&"arcane_essence"] = 1
			elif RANGED_WEAPONS.has(d.weapon_type):
				out[&"wolf_pelt"] = 1 + extra
		&"armorsmith":
			out[&"wolf_pelt"] = 1 + r / 2 + extra
			out[&"iron_ore"] = 1 + r + it.upgrade / 2
		&"jeweler":
			out[&"orc_tusk"] = 1 + r / 2 + extra
			out[&"arcane_essence"] = 1
	if r >= 2:
		out[&"arcane_essence"] = int(out.get(&"arcane_essence", 0)) + r - 1
	if r >= 4:
		out[&"dragon_scale"] = 1
	return out


## Can this item be dismantled from the bag? (Not worn, not a quest item.)
static func can_salvage(it: ItemInstance) -> bool:
	var d := it.data() if it else null
	return d != null and d.is_equipment() and not GameState.equipment.values().has(it)


## Dismantles items from the bag. Returns the materials gained (summed).
static func salvage(items: Array) -> Dictionary:
	var res := {}
	for v: Variant in items:
		var it := v as ItemInstance
		if it == null or not can_salvage(it) or not GameState.inventory.items.has(it):
			continue
		var r1 := salvage_result(it)
		GameState.inventory.remove(it)
		for m: StringName in r1:
			res[m] = int(res.get(m, 0)) + int(r1[m])
		add_xp(profession_for(it.data()), 4 + it.rarity * 2)
	for m: StringName in res:
		var mi := ItemInstance.make(m, int(res[m]))
		if mi and not GameState.inventory.add(mi):
			GameState.stash.add(mi)   # a full bag never loses materials
	return res


# ------------------------------------------------------------------ crafting to order
## Gear that can be crafted by a profession (no set pieces or boss uniques).
static func craftable(prof: StringName, only_class := false) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for d in GameDB.equipment_pool():
		if d.set_id != &"" or profession_for(d) != prof:
			continue
		if only_class and not classes_for(d).has(GameState.class_id):
			continue
		if d.rank > 1 and d.required_level > GameState.level + 10:
			continue   # higher ranks show up as the hero approaches them
		out.append(d)
	out.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		return a.item_level < b.item_level if a.item_level != b.item_level else a.display_name < b.display_name)
	return out


## Item level a crafted piece gets: the hero's level (never below the base item).
static func craft_level(d: ItemData) -> int:
	return maxi(d.item_level, GameState.level)


## {"mats": {id: n}, "gold": n} for crafting `d` at rarity `r`.
static func cost(d: ItemData, r: int) -> Dictionary:
	var lvl := craft_level(d)
	var mats := {}
	match profession_for(d):
		&"weaponsmith":
			mats[&"iron_ore"] = 3 + lvl / 2 + (2 if d.two_handed else 0)
			if CASTER_WEAPONS.has(d.weapon_type):
				mats[&"arcane_essence"] = 1
			elif RANGED_WEAPONS.has(d.weapon_type):
				mats[&"wolf_pelt"] = 2
		&"armorsmith":
			mats[&"wolf_pelt"] = 2 + lvl / 4
			mats[&"iron_ore"] = 2 + lvl / 3
		&"jeweler":
			mats[&"orc_tusk"] = 2 + lvl / 4
			mats[&"arcane_essence"] = 1 + lvl / 5
	var mult := 1.0 + 0.5 * r
	for m: StringName in mats.keys():
		mats[m] = int(ceilf(float(mats[m]) * mult))
	if r >= 2:
		mats[&"arcane_essence"] = int(mats.get(&"arcane_essence", 0)) + 2 * (r - 1)
	if r >= 4:
		mats[&"dragon_scale"] = r - 3
	return {"mats": mats, "gold": int((20 + lvl * 10) * (1.0 + 0.8 * r))}


## "" when `d` can be crafted at rarity `r` now, otherwise the reason.
static func check(d: ItemData, r: int) -> String:
	var prof := profession_for(d)
	if not is_learned(prof):
		return "Изучите профессию «%s»" % prof_name(prof)
	if r > max_rarity(prof):
		return "Нужен %d уровень профессии «%s»" % [int(LEVEL_NEEDED.get(r, 10)), prof_name(prof)]
	if r < d.min_rarity or r > d.max_rarity:
		return "Этот предмет не бывает такого качества"
	if GameState.level < d.required_level:
		return "Нужен %d уровень героя" % d.required_level
	var c := cost(d, r)
	if not RecipeBook.can_afford(c["mats"], int(c["gold"])):
		return "Не хватает материалов или золота"
	if GameState.inventory.is_full():
		return "Сумка переполнена"
	return ""


## Crafts `d` at rarity `r`. Returns the new item or null (see check()).
static func craft(d: ItemData, r: int) -> ItemInstance:
	if check(d, r) != "":
		return null
	var c := cost(d, r)
	RecipeBook.pay(c["mats"], int(c["gold"]))
	var prof := profession_for(d)
	var it := LootGenerator.create(d.id, craft_level(d), r)
	if it == null:
		return null
	var bonus := 1.0 + 0.02 * level_of(prof)   # master craftsmen make slightly better gear
	for k: StringName in it.stats.keys():
		if not (k in Stats.PERCENT):
			it.stats[k] = roundf(float(it.stats[k]) * bonus)
	GameState.inventory.add(it)
	add_xp(prof, 15 * (1 + r))
	EventBus.item_looted.emit(it)
	return it
