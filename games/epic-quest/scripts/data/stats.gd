class_name Stats
extends RefCounted
## Stat keys, Russian display names and helpers shared by every system.

const MAX_HP := &"max_hp"
const MAX_MP := &"max_mp"
const ATTACK := &"attack"
const SPELL_POWER := &"spell_power"
const ARMOR := &"armor"
const CRIT_CHANCE := &"crit_chance"
const CRIT_DAMAGE := &"crit_damage"
const ATTACK_SPEED := &"attack_speed"
const MOVE_SPEED := &"move_speed"
const HP_REGEN := &"hp_regen"
const MP_REGEN := &"mp_regen"
const DODGE := &"dodge"
const LIFESTEAL := &"lifesteal"
const CDR := &"cooldown_reduction"
const FIRE_RES := &"fire_res"
const ICE_RES := &"ice_res"
const LIGHTNING_RES := &"lightning_res"
const POISON_RES := &"poison_res"
const GOLD_FIND := &"gold_find"
const MAGIC_FIND := &"magic_find"
const STRENGTH := &"strength"
const AGILITY := &"agility"
const INTELLECT := &"intellect"
const VITALITY := &"vitality"

const NAMES := {
	&"max_hp": "Здоровье", &"max_mp": "Мана", &"attack": "Сила атаки", &"spell_power": "Сила магии",
	&"armor": "Броня", &"crit_chance": "Шанс крит. удара", &"crit_damage": "Крит. урон",
	&"attack_speed": "Скорость атаки", &"move_speed": "Скорость бега", &"hp_regen": "Восст. здоровья",
	&"mp_regen": "Восст. маны", &"dodge": "Уклонение", &"lifesteal": "Вампиризм",
	&"cooldown_reduction": "Сокращение перезарядки", &"fire_res": "Сопр. огню", &"ice_res": "Сопр. холоду",
	&"lightning_res": "Сопр. молниям", &"poison_res": "Сопр. яду", &"gold_find": "Найденное золото",
	&"magic_find": "Шанс редких предметов", &"strength": "Сила", &"agility": "Ловкость",
	&"intellect": "Интеллект", &"vitality": "Выносливость",
}

## Stats stored as fractions (0.05 = 5%) are shown with a percent sign.
const PERCENT := [&"crit_chance", &"crit_damage", &"attack_speed", &"move_speed", &"dodge", &"lifesteal",
	&"cooldown_reduction", &"fire_res", &"ice_res", &"lightning_res", &"poison_res", &"gold_find", &"magic_find"]

## Display order in the character sheet.
const ORDER := [&"strength", &"agility", &"intellect", &"vitality", &"max_hp", &"max_mp", &"attack",
	&"spell_power", &"armor", &"crit_chance", &"crit_damage", &"attack_speed", &"move_speed", &"dodge",
	&"hp_regen", &"mp_regen", &"lifesteal", &"cooldown_reduction", &"fire_res", &"ice_res",
	&"lightning_res", &"poison_res", &"gold_find", &"magic_find"]

## Value of one point of stat for item power scoring.
const WEIGHT := {
	&"max_hp": 0.12, &"max_mp": 0.1, &"attack": 1.0, &"spell_power": 1.0, &"armor": 0.45,
	&"crit_chance": 120.0, &"crit_damage": 45.0, &"attack_speed": 90.0, &"move_speed": 60.0,
	&"hp_regen": 1.2, &"mp_regen": 1.2, &"dodge": 90.0, &"lifesteal": 110.0, &"cooldown_reduction": 110.0,
	&"fire_res": 25.0, &"ice_res": 25.0, &"lightning_res": 25.0, &"poison_res": 25.0,
	&"gold_find": 20.0, &"magic_find": 30.0, &"strength": 1.4, &"agility": 1.4, &"intellect": 1.4,
	&"vitality": 1.3,
}


static func display_name(key: StringName) -> String:
	return NAMES.get(key, String(key))


static func format_value(key: StringName, value: float, signed := true) -> String:
	var prefix := "+" if signed and value >= 0.0 else ""
	if key in PERCENT:
		return "%s%.1f%%" % [prefix, value * 100.0]
	if absf(value - roundf(value)) < 0.05:
		return "%s%d" % [prefix, int(roundf(value))]
	return "%s%.1f" % [prefix, value]


static func line(key: StringName, value: float) -> String:
	return "%s %s" % [format_value(key, value), display_name(key)]


static func add_into(target: Dictionary, source: Dictionary, mult := 1.0) -> void:
	for k in source:
		target[k] = float(target.get(k, 0.0)) + float(source[k]) * mult
