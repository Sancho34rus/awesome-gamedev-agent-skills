class_name TalentExtra
extends RefCounted
## Talents added to every class tree in code (loaded once by GameDB):
## - two more rows in each class branch: a "master" talent (row 4, 9 points in
##   the branch, up to 5 ranks) and the branch peak (row 5, 12 points, 3 ranks);
## - a fourth branch, "Мастерство", shared by all classes and open from level
##   40: four talents of 15 ranks each, and next to each of them a legend
##   talent of 50 ranks open from level 100, so points earned up to level 300
##   always have somewhere to go (class trees 57 + mastery 60 + legend 200 =
##   317 ranks, 299 points earned).

const MASTERY_BRANCH := 3
const MASTERY_LEVEL := 40
const MASTERY_NAME := "Мастерство"
const LEGEND_LEVEL := 100
const LEGEND_RANKS := 50

## class -> [branch, tier, max_rank, id, name, icon, stats_per_rank, skill_bonus]
const CLASS_ROWS := {
	&"knight": [
		[0, 3, 5, "knight_iron_will", "Железная воля", &"shield", {&"armor": 10.0, &"max_hp": 30.0}, {}],
		[0, 4, 3, "knight_unbreakable", "Несокрушимый", &"holy", {&"armor": 25.0, &"hp_regen": 3.0}, {&"holy_bulwark": 0.3}],
		[1, 3, 5, "knight_duelist", "Дуэлянт", &"sword", {&"attack": 6.0, &"crit_damage": 0.05}, {}],
		[1, 4, 3, "knight_avenger", "Мститель", &"charge", {&"attack": 10.0}, {&"knight_charge": 0.3, &"blade_whirl": 0.15}],
		[2, 3, 5, "knight_zeal", "Рвение", &"heal", {&"max_mp": 15.0, &"hp_regen": 1.5}, {}],
		[2, 4, 3, "knight_crusader", "Крестоносец", &"holy", {&"cooldown_reduction": 0.03}, {&"heavenly_judgement": 0.3, &"shield_bash": 0.15}],
	],
	&"mage": [
		[0, 3, 5, "mage_firestorm", "Огненный шторм", &"fire", {&"spell_power": 7.0}, {&"fireball": 0.1}],
		[0, 4, 3, "mage_phoenix", "Сердце феникса", &"meteor", {&"crit_damage": 0.1}, {&"meteor_shower": 0.3, &"fireball": 0.15}],
		[1, 3, 5, "mage_permafrost", "Вечная мерзлота", &"ice", {&"armor": 8.0, &"max_hp": 25.0}, {}],
		[1, 4, 3, "mage_winter", "Вечная зима", &"ice", {&"ice_res": 0.05}, {&"frost_nova": 0.3}],
		[2, 3, 5, "mage_arcane_flow", "Тайный поток", &"arcane", {&"max_mp": 20.0, &"mp_regen": 0.6}, {}],
		[2, 4, 3, "mage_stormlord", "Повелитель молний", &"lightning", {&"cooldown_reduction": 0.03, &"crit_chance": 0.015}, {&"chain_lightning": 0.3}],
	],
	&"archer": [
		[0, 3, 5, "archer_sniper", "Снайпер", &"arrow", {&"crit_chance": 0.012, &"attack": 4.0}, {}],
		[0, 4, 3, "archer_hawkeye", "Соколиный взор", &"crit", {&"crit_damage": 0.12}, {&"storm_arrow": 0.3}],
		[1, 3, 5, "archer_hunter", "Охотник", &"trap", {&"attack": 6.0}, {}],
		[1, 4, 3, "archer_ranger", "Следопыт", &"rain", {&"magic_find": 0.04}, {&"arrow_rain": 0.25, &"volley": 0.2}],
		[2, 3, 5, "archer_gale", "Порыв ветра", &"roll", {&"attack_speed": 0.03, &"dodge": 0.008}, {}],
		[2, 4, 3, "archer_wind_spirit", "Дух ветра", &"volley", {&"agility": 6.0, &"move_speed": 0.02}, {&"hunter_roll": 0.2}],
	],
	&"berserker": [
		[0, 3, 5, "berserker_rampage", "Буйство", &"rage", {&"strength": 5.0}, {}],
		[0, 4, 3, "berserker_unchained", "Без оков", &"rage", {&"attack": 15.0}, {&"unbound_fury": 0.3, &"rage_leap": 0.15}],
		[1, 3, 5, "berserker_bloodlust", "Кровожадность", &"blood", {&"lifesteal": 0.008, &"max_hp": 35.0}, {}],
		[1, 4, 3, "berserker_blood_god", "Бог крови", &"blood", {&"hp_regen": 3.0}, {&"blood_cyclone": 0.3}],
		[2, 3, 5, "berserker_thunder", "Гром", &"quake", {&"attack_speed": 0.025, &"crit_damage": 0.05}, {}],
		[2, 4, 3, "berserker_worldbreaker", "Сокрушитель миров", &"roar", {&"cooldown_reduction": 0.03}, {&"earthshatter": 0.3, &"war_cry": 0.2}],
	],
	&"assassin": [
		[0, 3, 5, "assassin_nightblade", "Ночной клинок", &"shadow", {&"dodge": 0.008, &"crit_chance": 0.008}, {}],
		[0, 4, 3, "assassin_wraith", "Призрак", &"smoke", {&"move_speed": 0.03}, {&"death_dance": 0.3, &"smoke_veil": 0.2}],
		[1, 3, 5, "assassin_venom_lord", "Повелитель ядов", &"poison", {&"attack": 5.0, &"poison_res": 0.04}, {}],
		[1, 4, 3, "assassin_pandemic", "Пандемия", &"poison", {&"crit_chance": 0.015}, {&"venom_strike": 0.25, &"fan_of_knives": 0.25}],
		[2, 3, 5, "assassin_razor", "Бритва", &"dagger", {&"crit_damage": 0.07}, {}],
		[2, 4, 3, "assassin_deathmark", "Метка смерти", &"knives", {&"attack": 12.0, &"attack_speed": 0.03}, {&"shadow_step": 0.2}],
	],
	&"druid": [
		[0, 3, 5, "druid_wildwood", "Дикий лес", &"roots", {&"spell_power": 7.0}, {}],
		[0, 4, 3, "druid_heart_of_storm", "Сердце бури", &"lightning", {&"crit_chance": 0.015}, {&"storm_wrath": 0.3, &"entangling_roots": 0.15}],
		[1, 3, 5, "druid_ironbark", "Железная кора", &"leaf", {&"armor": 9.0, &"max_hp": 30.0}, {}],
		[1, 4, 3, "druid_alpha", "Вожак стаи", &"firefly", {&"vitality": 6.0}, {&"firefly_swarm": 0.3}],
		[2, 3, 5, "druid_lifebloom", "Цвет жизни", &"bloom", {&"hp_regen": 1.5, &"mp_regen": 0.4}, {}],
		[2, 4, 3, "druid_world_tree", "Мировое древо", &"heal", {&"cooldown_reduction": 0.03, &"max_mp": 30.0}, {&"eteria_bloom": 0.3, &"rejuvenation": 0.2}],
	],
}

## [id, name, icon, stats_per_rank, description]
const MASTERY := [
	["mastery_might", "Мощь", &"rage", {&"attack": 5.0, &"spell_power": 5.0}, "Сила атаки и сила магии растут с каждым рангом."],
	["mastery_guard", "Стойкость", &"shield", {&"armor": 12.0, &"fire_res": 0.004, &"ice_res": 0.004, &"lightning_res": 0.004, &"poison_res": 0.004}, "Броня и сопротивление стихиям."],
	["mastery_life", "Живучесть", &"heart", {&"max_hp": 45.0, &"hp_regen": 0.6}, "Запас здоровья и его восстановление."],
	["mastery_fortune", "Удача", &"crit", {&"crit_chance": 0.003, &"magic_find": 0.015, &"gold_find": 0.015}, "Шанс крита, редкая добыча и золото."],
]

## Legend talents: second node of each mastery row, level 100, 50 ranks.
const LEGEND := [
	["legend_might", "Великая мощь", &"meteor", {&"attack": 8.0, &"spell_power": 8.0}, "Легенда: сила атаки и сила магии."],
	["legend_guard", "Несокрушимость", &"holy", {&"armor": 18.0, &"fire_res": 0.002, &"ice_res": 0.002, &"lightning_res": 0.002, &"poison_res": 0.002}, "Легенда: броня и сопротивление стихиям."],
	["legend_life", "Бессмертие", &"bloom", {&"max_hp": 80.0, &"hp_regen": 1.0, &"max_mp": 6.0}, "Легенда: здоровье, его восстановление и мана."],
	["legend_fortune", "Фортуна", &"essence", {&"crit_damage": 0.01, &"magic_find": 0.01, &"gold_find": 0.01}, "Легенда: урон крита, редкая добыча и золото."],
]


static func apply() -> void:
	for cid: StringName in GameDB.classes:
		var cd: CharacterClassData = GameDB.classes[cid]
		var have := {}
		for t: TalentData in cd.talents:
			have[t.id] = true
		for row: Array in CLASS_ROWS.get(cid, []):
			if have.has(StringName(row[3])):
				continue
			var t := TalentData.new()
			t.branch = row[0]
			t.tier = row[1]
			t.max_rank = row[2]
			t.id = StringName(row[3])
			t.display_name = row[4]
			t.icon = row[5]
			t.stats_per_rank = row[6]
			t.skill_bonus = row[7]
			t.description = ("Вершина ветки: " if t.tier == 4 else "Мастер ветки: ") + _describe(t, cd)
			cd.talents.append(t)
		for mi in MASTERY.size():
			var row: Array = MASTERY[mi]
			if have.has(StringName(row[0])):
				continue
			var m := TalentData.new()
			m.branch = MASTERY_BRANCH
			m.tier = mi   # one per row, all open together at level 40
			m.max_rank = 15
			m.id = StringName(row[0])
			m.display_name = row[1]
			m.icon = row[2]
			m.stats_per_rank = row[3]
			m.min_level = MASTERY_LEVEL
			m.description = "%s Открывается на %d уровне, для всех классов." % [row[4], MASTERY_LEVEL]
			cd.talents.append(m)
		for li in LEGEND.size():
			var lrow: Array = LEGEND[li]
			if have.has(StringName(lrow[0])):
				continue
			var lg := TalentData.new()
			lg.branch = MASTERY_BRANCH
			lg.tier = li   # beside the mastery talent of the same row
			lg.max_rank = LEGEND_RANKS
			lg.id = StringName(lrow[0])
			lg.display_name = lrow[1]
			lg.icon = lrow[2]
			lg.stats_per_rank = lrow[3]
			lg.min_level = LEGEND_LEVEL
			lg.description = "%s %s Открывается на %d уровне, для всех классов." % [lrow[4], _describe(lg, cd), LEGEND_LEVEL]
			cd.talents.append(lg)
		if cd.branch_names.size() < 4:
			var names := cd.branch_names.duplicate()
			names.append(MASTERY_NAME)
			cd.branch_names = names


static func _describe(t: TalentData, cd: CharacterClassData) -> String:
	var parts: Array[String] = []
	for k: StringName in t.stats_per_rank:
		parts.append(Stats.line(k, float(t.stats_per_rank[k])))
	for sid: StringName in t.skill_bonus:
		var sname := String(sid)
		for sk: SkillData in cd.skills:
			if sk.id == sid:
				sname = sk.display_name
		parts.append("+%d%% урона: %s" % [int(float(t.skill_bonus[sid]) * 100.0), sname])
	return ", ".join(parts) + " за ранг."
