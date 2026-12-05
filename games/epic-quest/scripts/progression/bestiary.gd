class_name Bestiary
extends RefCounted
## Bestiary: every kill is counted per monster type (GameState.bestiary).
## Kills of one family add up to "lore" ranks; each rank permanently gives
## +3 % damage to that family and -3 % damage taken from it, and pays a
## one-time gold reward scaled to the hero's level and the rank. Shown in the bestiary window (pause menu -> «Бестиарий»).

const THRESHOLDS: Array[int] = [20, 75, 250, 800]
const RANK_NAMES: Array[String] = ["Новичок", "Охотник", "Следопыт", "Истребитель", "Гроза рода"]
const BONUS_PER_RANK := 0.03
const FAMILY_NAMES := {&"wolf": "Звери", &"orc": "Орки", &"slime": "Слизни", &"skeleton": "Нежить",
	&"dragon": "Драконы", &"bandit": "Разбойники", &"beast": "Звери"}
const FAMILY_ICONS := {&"wolf": &"fam_wolf", &"orc": &"fam_orc", &"slime": &"fam_slime", &"skeleton": &"fam_skeleton",
	&"dragon": &"fam_dragon", &"bandit": &"fam_bandit", &"beast": &"fam_wolf"}
const FAMILY_COLORS := {&"wolf": Color(0.85, 0.7, 0.5), &"orc": Color(0.55, 0.85, 0.35), &"slime": Color(0.45, 0.95, 0.6),
	&"skeleton": Color(0.85, 0.85, 0.95), &"dragon": Color(1.0, 0.5, 0.2), &"bandit": Color(0.9, 0.4, 0.4)}


static func family_name(family: StringName) -> String:
	return FAMILY_NAMES.get(family, String(family).capitalize())


static func family_icon(family: StringName) -> StringName:
	return FAMILY_ICONS.get(family, &"fam_wolf")


static func family_color(family: StringName) -> Color:
	return FAMILY_COLORS.get(family, Color(0.85, 0.8, 0.7))


## Families in a stable order (by the weakest member's base HP, so the list
## runs from meadow wolves to dragons).
static func families() -> Array[StringName]:
	var first_hp := {}
	for m: MonsterData in GameDB.monsters.values():
		if not first_hp.has(m.family) or m.base_hp < float(first_hp[m.family]):
			first_hp[m.family] = m.base_hp
	var out: Array[StringName] = []
	for f: StringName in first_hp:
		out.append(f)
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return float(first_hp[a]) < float(first_hp[b]))
	return out


static func monsters_of(family: StringName) -> Array[MonsterData]:
	var out: Array[MonsterData] = []
	for m: MonsterData in GameDB.monsters.values():
		if m.family == family:
			out.append(m)
	out.sort_custom(func(a: MonsterData, b: MonsterData) -> bool:
		if a.is_boss != b.is_boss:
			return b.is_boss
		return a.base_hp < b.base_hp)
	return out


static func kills_of(monster_id: StringName) -> int:
	return int(GameState.bestiary.get(monster_id, 0))


static func family_kills(family: StringName) -> int:
	var n := 0
	for m: MonsterData in GameDB.monsters.values():
		if m.family == family:
			n += kills_of(m.id)
	return n


static func rank_for_kills(kills: int) -> int:
	var r := 0
	for t in THRESHOLDS:
		if kills >= t:
			r += 1
	return r


static var _rank_cache := {}   ## family -> rank; plain ints, cleared on every kill and on load


static func rank(family: StringName) -> int:
	if not _rank_cache.has(family):
		_rank_cache[family] = rank_for_kills(family_kills(family))
	return int(_rank_cache[family])


## Call after GameState.bestiary changed wholesale (load, new game).
static func invalidate() -> void:
	_rank_cache.clear()


## Kills still needed for the next rank (0 when maxed).
static func to_next(family: StringName) -> int:
	var r := rank(family)
	if r >= THRESHOLDS.size():
		return 0
	return THRESHOLDS[r] - family_kills(family)


static func damage_bonus(family: StringName) -> float:
	return 1.0 + BONUS_PER_RANK * rank(family)


static func defense_mult(family: StringName) -> float:
	return 1.0 - BONUS_PER_RANK * rank(family)


static func reward_gold(new_rank: int, hero_level: int) -> int:
	return (80 + hero_level * 25) * new_rank * new_rank


static func discovered(monster_id: StringName) -> bool:
	return kills_of(monster_id) > 0


static func discovered_count() -> int:
	var n := 0
	for m: MonsterData in GameDB.monsters.values():
		if discovered(m.id):
			n += 1
	return n


## Called on every kill. Returns the new family rank when it just went up
## (and pays the reward), otherwise 0.
static func record_kill(monster_id: StringName, family: StringName) -> int:
	var before := rank(family)
	var first := not discovered(monster_id)
	GameState.bestiary[monster_id] = kills_of(monster_id) + 1
	_rank_cache.erase(family)
	if first:
		var md := GameDB.get_monster(monster_id)
		var nm: String = md.display_name if md else String(monster_id)
		EventBus.notify.emit("Бестиарий: новая запись — %s" % nm, Color(0.8, 0.75, 1.0))
	var after := rank(family)
	if after > before:
		var gold := reward_gold(after, GameState.level)
		GameState.add_gold(gold)
		EventBus.notify.emit("Бестиарий: %s — ранг «%s»! +%d%% урона и защиты, +%d золота" % [
			family_name(family), RANK_NAMES[after], roundi(BONUS_PER_RANK * after * 100.0), gold], Color(1.0, 0.85, 0.35))
		GameState.mark_dirty()
		return after
	return 0
