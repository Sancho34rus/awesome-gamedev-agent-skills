class_name LootGenerator
extends RefCounted
## Rolls rarity, random stats and loot tables.

const AFFIX_POOL_PATH := "res://resources/loot_tables/affixes.tres"
static var _affixes: AffixPool


static func affix_pool() -> AffixPool:
	if _affixes == null:
		_affixes = load(AFFIX_POOL_PATH) as AffixPool
	return _affixes


static func roll_rarity(magic_find := 0.0, bonus := 0.0, min_r := 0, max_r := 5) -> int:
	var weights: Array[float] = []
	var total := 0.0
	for r in range(6):
		var w: float = Rarity.WEIGHTS[r]
		if r >= Rarity.RARE:
			w *= (1.0 + magic_find) * (1.0 + bonus * float(r - 1))
		elif r == Rarity.UNCOMMON:
			w *= 1.0 + magic_find * 0.5 + bonus
		if r < min_r or r > max_r:
			w = 0.0
		weights.append(w)
		total += w
	var pick := randf() * total
	for r in range(6):
		pick -= weights[r]
		if pick <= 0.0:
			return r
	return clampi(min_r, 0, 5)


## Creates a ready instance of a template at the given level and rarity (-1 = roll).
static func create(base_id: StringName, level: int, rarity := -1, magic_find := 0.0) -> ItemInstance:
	var d := GameDB.get_item(base_id)
	if d == null:
		push_warning("LootGenerator: unknown item " + String(base_id))
		return null
	var it := ItemInstance.make(base_id)
	if not d.is_equipment():
		it.rarity = d.min_rarity
		it.item_level = d.item_level
		return it
	if rarity < 0:
		rarity = roll_rarity(magic_find, 0.0, d.min_rarity, d.max_rarity)
	it.rarity = clampi(rarity, d.min_rarity, d.max_rarity)
	it.item_level = maxi(d.item_level, level)
	var scale := level_scale(d, it.item_level)
	var mult: float = Rarity.STAT_MULT[it.rarity]
	for k in d.base_stats:
		var rng: Vector2 = d.base_stats[k]
		var v := randf_range(rng.x, rng.y) * mult
		if not (k in Stats.PERCENT):
			v *= scale
			v = roundf(v)
		it.stats[k] = v
	_roll_affixes(it, d)
	return it


static func _roll_affixes(it: ItemInstance, d: ItemData) -> void:
	var group := "armor"
	if d.category == ItemData.Category.WEAPON:
		group = "weapon"
	elif d.category == ItemData.Category.ACCESSORY:
		group = "accessory"
	var pool := affix_pool().for_group(group) if affix_pool() else ([] as Array[Dictionary])
	pool.shuffle()
	var n: int = mini(Rarity.AFFIXES[it.rarity], pool.size())
	var mult: float = 0.8 + 0.15 * it.rarity
	for i in range(n):
		var e: Dictionary = pool[i]
		var stat := StringName(e["stat"])
		var v := randf_range(float(e["min"]), float(e["max"])) * mult
		if not (stat in Stats.PERCENT):
			v = roundf(v + float(e.get("per_level", 0.0)) * it.item_level * mult)
		else:
			v = snappedf(v, 0.001)
		it.affixes.append({"stat": stat, "value": v})


## Share of random equipment drops picked from what the hero can actually use.
const SMART_LOOT := 0.55


## Flat-stat multiplier of a template dropped at `item_level`. Ordinary
## templates grow 11% per level above their own. Rank items (II–X) already
## carry the growth from their base item's level up to the rank's level, so
## they keep growing on the same straight line from the base item instead of
## compounding — a fresh rank-VII item always beats a rank-VI one dropped at
## the same level.
static func level_scale(d: ItemData, item_level: int) -> float:
	var src := d.item_level
	if d.rank > 1:
		var base := GameDB.get_item(StringName(String(d.id).trim_suffix("_r%d" % d.rank)))
		if base and base != d:
			src = base.item_level
	var here := 1.0 + 0.11 * float(d.item_level - src)
	var there := 1.0 + 0.11 * float(item_level - src)
	return maxf(0.6, there / maxf(here, 0.01))


## Can the current hero's class wear this item at all (ignoring level)?
static func usable_by_hero(d: ItemData) -> bool:
	var cd := GameState.class_data()
	if cd == null:
		return true
	if d.class_restriction.size() > 0 and not d.class_restriction.has(String(GameState.class_id)):
		return false
	if d.slot == &"main_hand":
		return cd.allowed_weapons.has(String(d.weapon_type))
	if d.slot == &"off_hand":
		return cd.allowed_offhands.has(String(d.weapon_type))
	return true


## Of the "smart" drops, this share is a weapon for the hero's class. Without
## it a hero with few weapon types (druid: staff / wand only) got mostly armour,
## because armour pieces outnumber his weapons by about five to one.
const SMART_WEAPON := 0.4
## A weapon for the hero's class is guaranteed after this many equipment drops
## without one.
const WEAPON_PITY := 5
static var drops_since_weapon := 0


## Is this a main-hand weapon the current hero can wield?
static func is_hero_weapon(d: ItemData) -> bool:
	return d != null and d.slot == &"main_hand" and usable_by_hero(d)


static func pick_equipment(level: int, set_id := &"", smart := -1) -> ItemData:
	var only_usable := randf() < SMART_LOOT if smart < 0 else smart == 1
	var weapon_only := false
	if set_id == &"" and smart < 0:
		if drops_since_weapon >= WEAPON_PITY or (only_usable and randf() < SMART_WEAPON):
			only_usable = true
			weapon_only = true
	var picked := _pick_from_pool(level, set_id, only_usable, weapon_only)
	if picked == null and weapon_only:
		picked = _pick_from_pool(level, set_id, true, false)
	if picked == null and only_usable:
		# nothing usable at this level (e.g. very early): fall back to the full pool
		picked = _pick_from_pool(level, set_id, false, false)
	if set_id == &"" and smart < 0 and picked:
		drops_since_weapon = 0 if is_hero_weapon(picked) else drops_since_weapon + 1
	return picked


static func _pick_from_pool(level: int, set_id: StringName, only_usable: bool, weapon_only: bool) -> ItemData:
	var candidates: Array[ItemData] = []
	var weights: Array[float] = []
	var total := 0.0
	for d in GameDB.equipment_pool():
		if only_usable and set_id == &"" and not usable_by_hero(d):
			continue
		if weapon_only and not is_hero_weapon(d):
			continue
		if set_id != &"" and d.set_id != set_id:
			continue
		if set_id == &"" and d.set_id != &"":
			continue   # set pieces only come from their specific sources
		if set_id == &"" and d.item_level > level + 2:
			continue
		var w := d.drop_weight / (1.0 + absf(float(level - d.item_level)) * 0.25)
		candidates.append(d)
		weights.append(w)
		total += w
	if candidates.is_empty():
		return null
	var pick := randf() * total
	for i in candidates.size():
		pick -= weights[i]
		if pick <= 0.0:
			return candidates[i]
	return candidates.back()


## Returns {"items": Array[ItemInstance], "gold": int}
static func roll_table(table_id: StringName, level: int, tier := 0, magic_find := 0.0, gold_find := 0.0, gold_range := Vector2i(1, 5)) -> Dictionary:
	var result := {"items": [] as Array[ItemInstance], "gold": 0}
	var table := GameDB.get_loot_table(table_id)
	var tier_mults: Array[float] = [1.0, 1.4, 2.2, 3.5]
	var tier_mult := tier_mults[clampi(tier, 0, 3)]
	result["gold"] = int(randi_range(gold_range.x, gold_range.y) * (1.0 + level * 0.15) * tier_mult * (1.0 + gold_find) * (table.gold_mult if table else 1.0))
	if table == null:
		return result
	var tier_bonus: Array[float] = [0.0, 0.3, 0.8, 1.6]
	var bonus := table.rarity_bonus + tier_bonus[clampi(tier, 0, 3)]
	for g in table.guaranteed:
		_add_entry(result["items"], g, level, magic_find, bonus, table.min_rarity)
	var rolls := randi_range(table.rolls.x, table.rolls.y) + (tier if tier >= 2 else 0)
	var total := 0.0
	for e in table.entries:
		total += float(e.get("weight", 1.0))
	for i in range(rolls):
		var pick := randf() * total
		for e in table.entries:
			pick -= float(e.get("weight", 1.0))
			if pick <= 0.0:
				if randf() <= float(e.get("chance", 1.0)):
					_add_entry(result["items"], e, level, magic_find, bonus, table.min_rarity)
				break
	return result


static func _add_entry(out: Array[ItemInstance], e: Dictionary, level: int, mf: float, bonus: float, min_r: int) -> void:
	var id := String(e.get("item", ""))
	if id == "" or id == "@nothing":
		return
	var qty := randi_range(int(e.get("min", 1)), int(e.get("max", 1)))
	if id.begins_with("@"):
		var set_id := &""
		if id.begins_with("@set:"):
			set_id = StringName(id.substr(5))
		var d := pick_equipment(level, set_id)
		if d == null:
			return
		var r := roll_rarity(mf, bonus, maxi(min_r, d.min_rarity), d.max_rarity)
		var it := create(d.id, level, r, mf)
		if it:
			out.append(it)
		return
	var base := GameDB.get_item(StringName(id))
	if base == null:
		return
	if base.is_equipment():
		var r2 := roll_rarity(mf, bonus, maxi(min_r, base.min_rarity), base.max_rarity)
		var it2 := create(base.id, level, r2, mf)
		if is_hero_weapon(base):
			drops_since_weapon = 0
		if it2:
			out.append(it2)
	else:
		var it3 := ItemInstance.make(base.id, qty)
		out.append(it3)
