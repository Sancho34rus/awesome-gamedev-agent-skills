extends Node
## The hero's persistent state: profile, progression, inventory and equipment.

const SLOTS: Array[StringName] = [&"helmet", &"shoulders", &"chest", &"gloves", &"legs", &"boots",
	&"necklace", &"ring_1", &"ring_2", &"main_hand", &"off_hand"]
const SLOT_NAMES := {&"helmet": "Шлем", &"shoulders": "Наплечники", &"chest": "Нагрудник", &"gloves": "Перчатки",
	&"legs": "Поножи", &"boots": "Сапоги", &"necklace": "Ожерелье", &"ring_1": "Кольцо", &"ring_2": "Кольцо",
	&"main_hand": "Оружие", &"off_hand": "Левая рука"}

var has_character := false
var hero_name := "Герой"
var class_id: StringName = &"knight"
var appearance: Dictionary = {}
var level := 1
var xp := 0
var gold := 0
var talent_points := 0
var talents: Dictionary = {}          ## talent id -> rank
var inventory := Inventory.new()
var stash := Inventory.new()
var equipment: Dictionary = {}        ## slot -> ItemInstance
var unlocked_regions: Array[StringName] = [&"emerald_meadows"]
var defeated_bosses: Array[StringName] = []
var discovered_areas: Array[StringName] = []
var opened_chests: Array[StringName] = []
var current_region: StringName = &"emerald_meadows"
var position := Vector3.INF
var hp := -1.0
var mp := -1.0
var play_time := 0.0
var kills := 0
var bestiary: Dictionary = {}         ## monster id -> kills (saved), see Bestiary
var auto_skills: Dictionary = {}      ## skill id -> bool (auto-hunt may cast it); missing = default
var auto_hunt := false                ## runtime only: the hero fights on his own
var buffs: Dictionary = {}            ## runtime only: stat -> value (from skills)
var blessings: Dictionary = {}        ## town blessing id -> seconds left (saved)
var waystones: Array[StringName] = [] ## attuned teleport stones "region/stone" (saved)
var professions: Dictionary = {}      ## learned profession id -> experience points (saved)
var pending_waystone: StringName = &"" ## runtime: arrive at this stone after a region change
var farm_tier: StringName = &""        ## runtime: farm dungeon tier being entered / played
var dungeon_return: StringName = &""   ## runtime: region to go back to from a farm dungeon

var _stats_cache: Dictionary = {}
var _dirty := true


func _ready() -> void:
	stash.capacity = 160
	inventory.changed.connect(func() -> void: EventBus.inventory_changed.emit())
	EventBus.boss_defeated.connect(func(_id: StringName, _r: Array) -> void: refresh_region_unlocks(true))
	reset_new_game()


func _process(delta: float) -> void:
	if has_character:
		play_time += delta


static func default_appearance() -> Dictionary:
	return {"gender": "female", "body": "athletic", "face": 1, "hair_style": 0,
		"hair_color": "6b3a1e", "eye_color": "2b7bd6", "skin_color": "f4c8b0", "accessory": 0,
		"brows": 0, "ears": 0, "beard": 0, "paint": 0, "lip_color": "c76a6a", "eye_glow": false,
		"height": 1, "outfit": 0, "show_helmet": true, "lisa": true}


## Bumped whenever a different journey starts or loads, so per-session caches
## (merchant stock, buyback) never leak from one character to another.
var session_id := 0


func reset_new_game() -> void:
	session_id += 1
	has_character = false
	hero_name = "Герой"
	class_id = &"knight"
	appearance = default_appearance()
	level = 1
	xp = 0
	gold = 25
	talent_points = 0
	talents.clear()
	auto_skills.clear()
	auto_hunt = false
	inventory.items.clear()
	stash.items.clear()
	equipment.clear()
	unlocked_regions = [&"emerald_meadows"]
	defeated_bosses.clear()
	discovered_areas.clear()
	opened_chests.clear()
	current_region = &"emerald_meadows"
	position = Vector3.INF
	hp = -1.0
	mp = -1.0
	play_time = 0.0
	kills = 0
	bestiary.clear()
	Bestiary.invalidate()
	buffs.clear()
	blessings.clear()
	waystones.clear()
	professions.clear()
	pending_waystone = &""
	farm_tier = &""
	dungeon_return = &""
	mark_dirty()
	EventBus.gold_changed.emit(gold)


func create_character(p_name: String, p_class: StringName, p_appearance: Dictionary) -> void:
	reset_new_game()
	has_character = true
	hero_name = p_name if p_name.strip_edges() != "" else "Герой"
	class_id = p_class
	appearance = p_appearance.duplicate()
	var cd := class_data()
	if cd:
		for id in cd.starting_items:
			var it := LootGenerator.create(StringName(id), 1, 0)
			if it == null:
				continue
			it.is_new = false
			if it.data().is_equipment():
				var res := equip(it, false)
				if not res["ok"]:
					inventory.add(it)
			else:
				inventory.add(it)
	for i in 3:
		inventory.add(ItemInstance.make(&"potion_health_small", 1))
	inventory.add(ItemInstance.make(&"potion_mana_small", 2))
	mark_dirty()
	hp = get_stat(Stats.MAX_HP)
	mp = get_stat(Stats.MAX_MP)


func class_data() -> CharacterClassData:
	return GameDB.get_class_data(class_id)


# ------------------------------------------------------------------ stats
func mark_dirty() -> void:
	_dirty = true
	EventBus.stats_changed.emit()


func get_stats() -> Dictionary:
	if _dirty:
		_stats_cache = compute_stats(true)
		_dirty = false
	return _stats_cache


func get_stat(key: StringName) -> float:
	return float(get_stats().get(key, 0.0))


## Pure stat calculation, optionally ignoring temporary buffs (used for item comparison).
func compute_stats(include_buffs: bool, equipment_override: Dictionary = {}) -> Dictionary:
	var cd := class_data()
	var s: Dictionary = {&"max_hp": 100.0, &"max_mp": 50.0, &"attack": 10.0, &"spell_power": 10.0,
		&"crit_chance": 0.05, &"crit_damage": 0.5, &"move_speed": 0.0, &"attack_speed": 0.0, &"hp_regen": 1.0, &"mp_regen": 1.0}
	if cd:
		Stats.add_into(s, cd.base_stats)
		Stats.add_into(s, cd.growth_per_level, float(level - 1))
	var eq := equipment if equipment_override.is_empty() else equipment_override
	var set_counts := {}
	for slot in eq:
		var it: ItemInstance = eq[slot]
		if it == null:
			continue
		Stats.add_into(s, it.total_stats())
		var d := it.data()
		if d and d.set_id != &"":
			set_counts[d.set_id] = int(set_counts.get(d.set_id, 0)) + 1
	for set_id in set_counts:
		var info: Dictionary = GameDB.sets.get(set_id, {})
		var bonus: Dictionary = info.get("bonus", {})
		for need in bonus:
			if int(set_counts[set_id]) >= int(need):
				Stats.add_into(s, bonus[need])
	if cd:
		for t: TalentData in cd.talents:
			var rank := int(talents.get(t.id, 0))
			if rank > 0:
				Stats.add_into(s, t.stats_per_rank, float(rank))
	if include_buffs:
		Stats.add_into(s, buffs)
	return Progression.finalize(s, cd.primary_attribute if cd else &"strength")


func set_bonus_count(set_id: StringName) -> int:
	var n := 0
	for slot in equipment:
		var it: ItemInstance = equipment[slot]
		if it and it.data() and it.data().set_id == set_id:
			n += 1
	return n


func skill_damage_bonus(skill_id: StringName) -> float:
	var cd := class_data()
	var b := 0.0
	if cd:
		for t: TalentData in cd.talents:
			var rank := int(talents.get(t.id, 0))
			if rank > 0 and t.skill_bonus.has(skill_id):
				b += float(t.skill_bonus[skill_id]) * rank
	return b


# ------------------------------------------------------------------ progression
func add_xp(amount: int) -> void:
	if level >= Progression.MAX_LEVEL or amount <= 0:
		return
	amount = roundi(amount * Settings.xp_mult())
	xp += amount
	while level < Progression.MAX_LEVEL and xp >= Progression.xp_to_next(level):
		xp -= Progression.xp_to_next(level)
		level += 1
		talent_points += Progression.TALENT_POINTS_PER_LEVEL
		mark_dirty()
		hp = get_stat(Stats.MAX_HP)
		mp = get_stat(Stats.MAX_MP)
		EventBus.level_up.emit(level)
		_check_new_skills()
	if level >= Progression.MAX_LEVEL:
		xp = 0
	EventBus.xp_changed.emit(xp, Progression.xp_to_next(level))


func _check_new_skills() -> void:
	var cd := class_data()
	if cd == null:
		return
	for sk in cd.skills:
		if sk.unlock_level == level:
			EventBus.notify.emit("Новая способность: %s" % sk.display_name, Color(1, 0.85, 0.3))
	refresh_region_unlocks(true)


## A region opens at its minimum level, or once the previous region's boss
## falls (only regions that exist in this version).
func refresh_region_unlocks(announce := false) -> void:
	var prev_boss_down := true
	for r: RegionData in GameDB.regions_sorted():
		var playable := r.scene_path != ""
		var open := level >= r.min_level or prev_boss_down
		if playable and open and not unlocked_regions.has(r.id):
			unlocked_regions.append(r.id)
			if announce:
				EventBus.notify.emit("Открыт регион: %s — используйте камень телепортации" % r.display_name, Color(0.5, 0.9, 1.0))
		prev_boss_down = _region_boss_defeated(r)


func _region_boss_defeated(r: RegionData) -> bool:
	for m: MonsterData in GameDB.monsters.values():
		if m.is_boss and m.display_name == r.boss_name:
			return defeated_bosses.has(m.id)
	return false


## Whether auto-battle may cast this skill (every skill, the ultimate too, is
## on by default; the skills window has a switch per skill).
func is_auto_skill(sk: SkillData) -> bool:
	if sk == null:
		return false
	return bool(auto_skills.get(sk.id, true))


func set_auto_skill(sk: SkillData, on: bool) -> void:
	if sk:
		auto_skills[sk.id] = on


func is_skill_unlocked(sk: SkillData) -> bool:
	return sk != null and level >= sk.unlock_level


func can_rank_talent(t: TalentData) -> bool:
	if talent_points <= 0 or int(talents.get(t.id, 0)) >= t.max_rank or level < t.min_level:
		return false
	return points_in_branch(t.branch) >= t.points_required()


func points_in_branch(branch: int) -> int:
	var n := 0
	var cd := class_data()
	if cd:
		for t: TalentData in cd.talents:
			if t.branch == branch:
				n += int(talents.get(t.id, 0))
	return n


func rank_talent(t: TalentData) -> bool:
	if not can_rank_talent(t):
		return false
	talents[t.id] = int(talents.get(t.id, 0)) + 1
	talent_points -= 1
	mark_dirty()
	return true


func reset_talents() -> int:
	var cost := level * 25
	if gold < cost:
		return -1
	var refunded := 0
	for k in talents:
		refunded += int(talents[k])
	talents.clear()
	talent_points += refunded
	add_gold(-cost)
	mark_dirty()
	return refunded


func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	EventBus.gold_changed.emit(gold)


# ------------------------------------------------------------------ equipment
func slot_for(item: ItemInstance) -> StringName:
	var d := item.data()
	if d == null or not d.is_equipment():
		return &""
	if d.slot == &"ring":
		if equipment.get(&"ring_1") == null:
			return &"ring_1"
		if equipment.get(&"ring_2") == null:
			return &"ring_2"
		var r1: ItemInstance = equipment[&"ring_1"]
		var r2: ItemInstance = equipment[&"ring_2"]
		return &"ring_1" if r1.power() <= r2.power() else &"ring_2"
	return d.slot


## What equipping `item` would do: hero stats (without temporary buffs) now
## and after, plus the items that would go back to the bag.
## {before: Dictionary, after: Dictionary, removed: Array[ItemInstance], slot}
func equip_preview(item: ItemInstance) -> Dictionary:
	var slot := slot_for(item)
	var removed: Array[ItemInstance] = []
	if slot == &"":
		return {"before": {}, "after": {}, "removed": removed, "slot": slot}
	var eq := equipment.duplicate()
	if eq.get(slot) != null and eq[slot] != item:
		removed.append(eq[slot])
	var d := item.data()
	if d.slot == &"main_hand" and takes_both_hands(d) and eq.get(&"off_hand") != null:
		removed.append(eq[&"off_hand"])
		eq.erase(&"off_hand")
	eq[slot] = item
	return {"before": compute_stats(false), "after": compute_stats(false, eq), "removed": removed, "slot": slot}


## Stats that changed between two stat sets, most important first:
## [{key, name, before, after, delta}] (only real changes).
const DIFF_ORDER: Array[StringName] = [&"attack", &"spell_power", &"max_hp", &"armor", &"max_mp", &"crit_chance", &"crit_damage",
	&"attack_speed", &"strength", &"agility", &"intellect", &"vitality", &"dodge", &"lifesteal", &"cooldown_reduction",
	&"hp_regen", &"mp_regen", &"move_speed", &"fire_res", &"ice_res", &"lightning_res", &"poison_res", &"magic_find", &"gold_find"]


static func stat_diff(before: Dictionary, after: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: StringName in DIFF_ORDER:
		var a := float(before.get(k, 0.0))
		var b := float(after.get(k, 0.0))
		var eps := 0.0005 if k in Stats.PERCENT else 0.05
		if absf(b - a) > eps:
			out.append({"key": k, "name": Stats.display_name(k), "before": a, "after": b, "delta": b - a})
	return out


## Does this main-hand weapon take both hands for the current class? Mages and
## druids hold a staff in one hand: a tome, a totem or a shield fits the other.
func takes_both_hands(d: ItemData) -> bool:
	if d == null or not d.two_handed:
		return false
	if d.weapon_type == &"staff" and class_id in [&"druid", &"mage"]:
		return false
	return true


func can_equip(item: ItemInstance) -> Dictionary:
	var d := item.data()
	if d == null or not d.is_equipment():
		return {"ok": false, "msg": "Этот предмет нельзя надеть"}
	if level < d.required_level:
		return {"ok": false, "msg": "Требуется уровень %d" % d.required_level}
	var cd := class_data()
	if d.class_restriction.size() > 0 and not d.class_restriction.has(String(class_id)):
		return {"ok": false, "msg": "Недоступно для класса %s" % cd.display_name}
	if cd and d.slot == &"main_hand" and not cd.allowed_weapons.has(String(d.weapon_type)):
		return {"ok": false, "msg": "%s не владеет этим оружием" % cd.display_name}
	if cd and d.slot == &"off_hand":
		if not cd.allowed_offhands.has(String(d.weapon_type)):
			return {"ok": false, "msg": "%s не может держать это в левой руке" % cd.display_name}
		var main: ItemInstance = equipment.get(&"main_hand")
		if main and takes_both_hands(main.data()):
			return {"ok": false, "msg": "Двуручное оружие занимает обе руки"}
	return {"ok": true, "msg": ""}


## Equips an item. The previously worn item goes to the bag.
func equip(item: ItemInstance, from_bag := true, forced_slot: StringName = &"") -> Dictionary:
	var check := can_equip(item)
	if not check["ok"]:
		return check
	var slot := forced_slot if forced_slot != &"" else slot_for(item)
	var d := item.data()
	var to_bag: Array[ItemInstance] = []
	if equipment.get(slot) != null:
		to_bag.append(equipment[slot])
	if d.slot == &"main_hand" and takes_both_hands(d) and equipment.get(&"off_hand") != null:
		to_bag.append(equipment[&"off_hand"])
	var needed := to_bag.size() - (1 if from_bag else 0)
	if needed > inventory.free_slots():
		return {"ok": false, "msg": "Инвентарь переполнен"}
	if from_bag:
		inventory.items.erase(item)
	if d.slot == &"main_hand" and takes_both_hands(d):
		equipment.erase(&"off_hand")
	equipment[slot] = item
	item.is_new = false
	for old in to_bag:
		inventory.items.append(old)
	inventory.changed.emit()
	mark_dirty()
	_clamp_resources()
	EventBus.equipment_changed.emit()
	return {"ok": true, "msg": ""}


func unequip(slot: StringName) -> bool:
	var it: ItemInstance = equipment.get(slot)
	if it == null:
		return false
	if inventory.is_full():
		EventBus.notify.emit("Инвентарь переполнен", Color(1, 0.4, 0.3))
		return false
	equipment.erase(slot)
	inventory.add(it)
	mark_dirty()
	_clamp_resources()
	EventBus.equipment_changed.emit()
	return true


func equipped_in(slot: StringName) -> ItemInstance:
	return equipment.get(slot)


## The item currently in the slot this item would go to (for comparison).
## Gear the hero has no use for: equipment his class cannot use at all, or
## that is not better than what he already wears in that slot. Legendary and
## better, set pieces and upgraded items are always kept.
func is_unneeded(item: ItemInstance) -> bool:
	var d := item.data() if item else null
	if d == null or not d.is_equipment() or d.category == ItemData.Category.QUEST:
		return false
	if item.rarity >= Rarity.LEGENDARY or d.set_id != &"" or item.upgrade > 0:
		return false
	var cd := class_data()
	if d.class_restriction.size() > 0 and not d.class_restriction.has(String(class_id)):
		return true
	if cd and d.slot == &"main_hand" and not cd.allowed_weapons.has(String(d.weapon_type)):
		return true
	if cd and d.slot == &"off_hand" and not cd.allowed_offhands.has(String(d.weapon_type)):
		return true
	var cur := compare_target(item)
	if cur == null:
		return false   # a free slot: it can still be worn
	return item.power() <= cur.power()


func compare_target(item: ItemInstance) -> ItemInstance:
	var d := item.data()
	if d == null or not d.is_equipment():
		return null
	if d.slot == &"ring":
		var r1: ItemInstance = equipment.get(&"ring_1")
		var r2: ItemInstance = equipment.get(&"ring_2")
		if r1 == null or r2 == null:
			return null
		return r1 if r1.power() <= r2.power() else r2
	return equipment.get(d.slot)


func _clamp_resources() -> void:
	hp = minf(hp, get_stat(Stats.MAX_HP))
	mp = minf(mp, get_stat(Stats.MAX_MP))


# ------------------------------------------------------------------ save data
func to_dict() -> Dictionary:
	var eq := {}
	for slot in equipment:
		if equipment[slot] != null:
			eq[String(slot)] = (equipment[slot] as ItemInstance).to_dict()
	return {
		"has_character": has_character, "name": hero_name, "class": String(class_id), "appearance": appearance,
		"level": level, "xp": xp, "gold": gold, "talent_points": talent_points, "talents": _sn_dict_to_str(talents),
		"inventory": inventory.to_array(), "stash": stash.to_array(), "equipment": eq,
		"regions": _sn_arr(unlocked_regions), "bosses": _sn_arr(defeated_bosses), "areas": _sn_arr(discovered_areas),
		"chests": _sn_arr(opened_chests), "region": String(current_region),
		"pos": [position.x, position.y, position.z] if position != Vector3.INF else [],
		"hp": hp, "mp": mp, "play_time": play_time, "kills": kills,
		"auto_skills": _sn_dict_to_str(auto_skills),
		"blessings": _blessings_out(),
		"waystones": _sn_arr(waystones),
		"professions": _sn_dict_to_str(professions),
		"bestiary": _sn_dict_to_str(bestiary),
	}


func _blessings_out() -> Dictionary:
	var out := {}
	for id: StringName in blessings:
		if float(blessings[id]) > 1.0:
			out[String(id)] = snappedf(float(blessings[id]), 0.1)
	return out


func from_dict(d: Dictionary) -> void:
	reset_new_game()
	has_character = SaveUtil.flag(d.get("has_character"))
	hero_name = SaveUtil.text(d.get("name"), "Герой").strip_edges().left(24)
	if hero_name == "":
		hero_name = "Герой"
	class_id = StringName(SaveUtil.text(d.get("class"), "knight"))
	if GameDB.get_class_data(class_id) == null:
		has_character = false   # unknown class: the save cannot be played
		class_id = &"knight"
	appearance = default_appearance()
	var look := SaveUtil.dict(d.get("appearance"))
	for k in look:
		if not appearance.has(k):
			continue
		var want := typeof(appearance[k])
		var v: Variant = look[k]
		if want == TYPE_INT and typeof(v) in [TYPE_INT, TYPE_FLOAT]:
			appearance[k] = clampi(int(v), 0, 99)
		elif want == TYPE_BOOL and typeof(v) == TYPE_BOOL:
			appearance[k] = v
		elif want == TYPE_STRING and typeof(v) == TYPE_STRING:
			var sv := String(v)
			if String(k).ends_with("_color") and not Color.html_is_valid(sv):
				continue
			appearance[k] = sv
	if not appearance["gender"] in ["female", "male"]:
		appearance["gender"] = "female"
	if not appearance["body"] in HeroModel.BODY_TYPES:
		appearance["body"] = "athletic"
	level = clampi(SaveUtil.integer(d.get("level"), 1), 1, Progression.MAX_LEVEL)
	xp = maxi(0, SaveUtil.integer(d.get("xp")))
	gold = maxi(0, SaveUtil.integer(d.get("gold")))
	talent_points = maxi(0, SaveUtil.integer(d.get("talent_points")))
	var t := SaveUtil.dict(d.get("talents"))
	for k in t:
		talents[StringName(str(k))] = maxi(0, SaveUtil.integer(t[k]))
	inventory.load_array(SaveUtil.arr(d.get("inventory")))
	stash.load_array(SaveUtil.arr(d.get("stash")))
	var eq := SaveUtil.dict(d.get("equipment"))
	for slot in eq:
		var it := ItemInstance.from_dict(SaveUtil.dict(eq[slot]))
		var data := it.data()
		if data != null and data.is_equipment():
			equipment[StringName(str(slot))] = it
	unlocked_regions = SaveUtil.names(d.get("regions", ["emerald_meadows"]))
	if unlocked_regions.is_empty():
		unlocked_regions = [&"emerald_meadows"]
	defeated_bosses = SaveUtil.names(d.get("bosses"))
	discovered_areas = SaveUtil.names(d.get("areas"))
	opened_chests = SaveUtil.names(d.get("chests"))
	current_region = StringName(SaveUtil.text(d.get("region"), "emerald_meadows"))
	var p := SaveUtil.arr(d.get("pos"))
	position = Vector3.INF
	if p.size() == 3:
		var v := Vector3(SaveUtil.num(p[0], INF), SaveUtil.num(p[1], INF), SaveUtil.num(p[2], INF))
		if v.is_finite():
			position = v
	play_time = maxf(0.0, SaveUtil.num(d.get("play_time")))
	kills = maxi(0, SaveUtil.integer(d.get("kills")))
	var au := SaveUtil.dict(d.get("auto_skills"))
	for k in au:
		auto_skills[StringName(str(k))] = SaveUtil.flag(au[k])
	waystones = SaveUtil.names(d.get("waystones"))
	var bs := SaveUtil.dict(d.get("bestiary"))
	for k in bs:
		var n := SaveUtil.integer(bs[k])
		if n > 0 and GameDB.get_monster(StringName(str(k))) != null:
			bestiary[StringName(str(k))] = mini(n, 100000000)
	Bestiary.invalidate()
	var pr := SaveUtil.dict(d.get("professions"))
	for k in pr:
		if Crafting.PROFESSIONS.has(StringName(str(k))):
			professions[StringName(str(k))] = clampi(SaveUtil.integer(pr[k]), 0, Crafting.MAX_XP)
	refresh_region_unlocks(false)
	var bl := SaveUtil.dict(d.get("blessings"))
	for k in bl:
		var id := StringName(str(k))
		if Blessings.is_blessing(id):
			blessings[id] = clampf(SaveUtil.num(bl[k]), 0.0, Blessings.DURATION)
	mark_dirty()
	EventBus.gold_changed.emit(gold)
	hp = SaveUtil.num(d.get("hp"), -1.0)
	mp = SaveUtil.num(d.get("mp"), -1.0)
	if hp <= 0.0:
		hp = get_stat(Stats.MAX_HP)
	if mp < 0.0:
		mp = get_stat(Stats.MAX_MP)
	_clamp_resources()


static func _sn_arr(a: Array) -> Array:
	var out: Array = []
	for v in a:
		out.append(String(v))
	return out


static func _str_arr(a: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for v in a:
		out.append(StringName(v))
	return out


static func _sn_dict_to_str(dct: Dictionary) -> Dictionary:
	var out := {}
	for k in dct:
		out[String(k)] = dct[k]
	return out
