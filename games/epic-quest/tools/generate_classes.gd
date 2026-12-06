extends RefCounted
## Authoring data for the six classes: skills (saved as separate Resources so
## they can be shared and tuned), talents (embedded) and class definitions.
## Used by generate_data.gd.

const R := "res://resources/"


func run() -> void:
	_knight()
	_mage()
	_archer()
	_berserker()
	_assassin()
	_druid()


static func sd(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[StringName(k)] = d[k]
	return out


func _skill(id: String, name: String, kind: int, f: Dictionary) -> SkillData:
	var s := SkillData.new()
	s.id = StringName(id)
	s.display_name = name
	s.kind = kind as SkillData.Kind
	for k in f:
		var v: Variant = f[k]
		if k == "buff_stats":
			v = sd(v)
		s.set(k, v)
	var path := R + "skills/" + id + ".tres"
	var err := ResourceSaver.save(s, path)
	if err != OK:
		push_error("cannot save " + path)
	return load(path) as SkillData


func _talents(cls: String, spec: Array) -> Array[TalentData]:
	var out: Array[TalentData] = []
	for t: Array in spec:
		var td := TalentData.new()
		td.id = StringName(cls + "_" + String(t[0]))
		td.display_name = t[1]
		td.branch = t[2]
		td.tier = t[3]
		td.max_rank = t[4]
		td.stats_per_rank = sd(t[5])
		td.skill_bonus = sd(t[6])
		td.icon = StringName(t[7])
		td.description = t[8]
		out.append(td)
	return out


func _class(id: String, f: Dictionary, skills: Array, talents: Array[TalentData]) -> void:
	var c := CharacterClassData.new()
	c.id = StringName(id)
	for k in f:
		var v: Variant = f[k]
		if k in ["base_stats", "growth_per_level"]:
			v = sd(v)
		elif k in ["allowed_weapons", "allowed_offhands", "starting_items", "branch_names", "basic_combo"]:
			v = PackedStringArray(v)
		c.set(k, v)
	var arr: Array[SkillData] = []
	for s: SkillData in skills:
		arr.append(s)
	c.skills = arr
	c.talents = talents
	var err := ResourceSaver.save(c, R + "classes/" + id + ".tres")
	if err != OK:
		push_error("cannot save class " + id)


const MA := SkillData.Kind.MELEE_ARC
const AS := SkillData.Kind.AOE_SELF
const AT := SkillData.Kind.AOE_TARGET
const PR := SkillData.Kind.PROJECTILE
const MP := SkillData.Kind.MULTI_PROJECTILE
const CH := SkillData.Kind.CHAIN
const DA := SkillData.Kind.DASH
const BU := SkillData.Kind.BUFF
const HE := SkillData.Kind.HEAL
const TR := SkillData.Kind.TRAP
const LE := SkillData.Kind.LEAP


func _knight() -> void:
	var basic := _skill("knight_basic", "Удар мечом", MA, {"cooldown": 0.0, "cost": 0.0, "damage_mult": 1.2, "reach": 2.6, "angle_deg": 120.0,
		"animation": &"1H_Melee_Attack_Slice_Diagonal", "impact_delay": 0.3, "vfx": &"slash", "sound": &"swing", "icon": &"sword"})
	var heavy := _skill("knight_heavy", "Сокрушающий удар", MA, {"cooldown": 1.2, "cost": 0.0, "damage_mult": 2.3, "reach": 2.9, "angle_deg": 160.0, "knockback": 5.0,
		"status": &"stun", "status_chance": 0.3, "status_duration": 1.0, "animation": &"1H_Melee_Attack_Jump_Chop", "impact_delay": 0.55, "vfx": &"slash_heavy",
		"sound": &"swing_heavy", "camera_shake": 0.25, "icon": &"sword", "color": Color(1, 0.9, 0.6)})
	var s1 := _skill("shield_bash", "Удар щитом", MA, {"unlock_level": 1, "cooldown": 7.0, "cost": 12.0, "damage_mult": 1.5, "reach": 2.6, "angle_deg": 90.0,
		"knockback": 6.0, "status": &"stun", "status_chance": 1.0, "status_duration": 1.6, "animation": &"Block_Attack", "impact_delay": 0.25, "vfx": &"impact",
		"sound": &"shield_hit", "camera_shake": 0.3, "icon": &"shield", "color": Color(0.7, 0.85, 1.0),
		"description": "Бьёт щитом перед собой: {dmg} урона и оглушение на 1.6 с."})
	var s2 := _skill("blade_whirl", "Вихрь клинка", AS, {"unlock_level": 2, "cooldown": 9.0, "cost": 18.0, "damage_mult": 1.9, "radius": 3.6, "knockback": 3.0,
		"animation": &"2H_Melee_Attack_Spin", "impact_delay": 0.35, "vfx": &"whirl", "sound": &"swing_heavy", "icon": &"whirl", "color": Color(1.0, 0.95, 0.7),
		"description": "Круговой удар по всем врагам рядом: {dmg} урона."})
	var s3 := _skill("holy_bulwark", "Святой оплот", BU, {"unlock_level": 4, "cooldown": 20.0, "cost": 20.0, "duration": 8.0, "damage_mult": 0.0,
		"buff_stats": {"armor": 60.0, "hp_regen": 10.0}, "animation": &"Cheer", "impact_delay": 0.2, "vfx": &"holy", "sound": &"buff", "icon": &"holy", "color": Color(1.0, 0.9, 0.4),
		"description": "Окружает святым светом: +60 брони и +10 восстановления здоровья на {dur} с."})
	var s4 := _skill("knight_charge", "Натиск", DA, {"unlock_level": 6, "cooldown": 11.0, "cost": 15.0, "damage_mult": 1.6, "reach": 9.0, "radius": 2.0,
		"status": &"stun", "status_chance": 1.0, "status_duration": 1.0, "animation": &"1H_Melee_Attack_Stab", "impact_delay": 0.1, "vfx": &"dash", "sound": &"dash",
		"icon": &"charge", "color": Color(0.8, 0.9, 1.0), "description": "Рывок вперёд, сбивающий врагов: {dmg} урона и оглушение."})
	var ult := _skill("heavenly_judgement", "Небесный приговор", AT, {"unlock_level": 8, "is_ultimate": true, "cooldown": 45.0, "cost": 40.0, "damage_mult": 5.0,
		"radius": 6.0, "reach": 10.0, "status": &"stun", "status_chance": 1.0, "status_duration": 2.0, "animation": &"1H_Melee_Attack_Jump_Chop", "impact_delay": 0.6,
		"vfx": &"pillar", "sound": &"thunder", "camera_shake": 0.8, "icon": &"holy", "color": Color(1.0, 0.85, 0.3), "damage_type": &"holy",
		"description": "Столп небесного света обрушивается на область: {dmg} урона и оглушение всех врагов."})
	_class("knight", {"display_name": "Рыцарь", "tagline": "Несокрушимый щит Этерии", "icon": &"shield", "color": Color(0.45, 0.65, 1.0),
		"description": "Закованный в сталь защитник. Держит удар, оглушает щитом и обрушивает на врагов небесный свет.",
		"primary_attribute": &"strength", "resource_label": "Мана",
		"base_stats": {"strength": 12.0, "agility": 6.0, "intellect": 4.0, "vitality": 12.0, "max_hp": 120.0, "max_mp": 60.0, "armor": 15.0},
		"growth_per_level": {"strength": 2.0, "agility": 0.8, "intellect": 0.5, "vitality": 2.2, "max_hp": 18.0, "max_mp": 4.0, "armor": 2.0},
		"allowed_weapons": ["sword", "greatsword", "axe"], "allowed_offhands": ["shield"],
		"starting_items": ["iron_sword", "round_shield", "knight_helmet"],
		"default_outfit": {"chest": ["Knight:Knight_Body"], "gloves": ["Knight:Knight_ArmLeft", "Knight:Knight_ArmRight"], "legs": ["Knight:Knight_LegLeft", "Knight:Knight_LegRight"], "tint": Color(0.72, 0.68, 0.62), "tint_strength": 0.55},
		"branch_names": ["Защитник", "Мститель", "Паладин"], "basic_attack": basic, "heavy_attack": heavy,
		"basic_combo": ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"]},
		[s1, s2, s3, s4, ult], _talents("knight", [
			["toughness", "Закалка", 0, 0, 5, {"armor": 6.0}, {}, "shield", "+6 брони за ранг"],
			["vigor", "Живучесть", 0, 1, 3, {"max_hp": 40.0}, {}, "heart", "+40 здоровья за ранг"],
			["bastion", "Бастион", 0, 2, 3, {"armor": 15.0, "hp_regen": 2.0}, {}, "shield", "+15 брони и +2 восст. здоровья за ранг"],
			["edge", "Острота клинка", 1, 0, 5, {"attack": 3.0}, {}, "sword", "+3 силы атаки за ранг"],
			["precision", "Точность", 1, 1, 3, {"crit_chance": 0.02}, {}, "crit", "+2% шанса крит. удара за ранг"],
			["whirl_master", "Мастер вихря", 1, 2, 3, {}, {"blade_whirl": 0.2}, "whirl", "Вихрь клинка: +20% урона за ранг"],
			["devotion", "Преданность", 2, 0, 5, {"max_mp": 10.0, "mp_regen": 0.4}, {}, "holy", "+10 маны и +0.4 восст. маны за ранг"],
			["shield_wall", "Карающий щит", 2, 1, 3, {}, {"shield_bash": 0.25}, "shield", "Удар щитом: +25% урона за ранг"],
			["judgement", "Длань небес", 2, 2, 3, {"cooldown_reduction": 0.03}, {"heavenly_judgement": 0.2}, "holy", "Небесный приговор +20% урона, −3% перезарядки"],
		]))


func _mage() -> void:
	var basic := _skill("mage_basic", "Чародейская стрела", PR, {"cooldown": 0.0, "cost": 0.0, "damage_mult": 0.95, "uses_spell_power": true, "projectile_speed": 26.0, "reach": 22.0,
		"damage_type": &"arcane", "animation": &"Spellcast_Shoot", "anim_speed": 1.4, "impact_delay": 0.25, "vfx": &"arcane_bolt", "sound": &"cast", "icon": &"arcane", "color": Color(0.7, 0.5, 1.0)})
	var heavy := _skill("mage_heavy", "Сфера силы", PR, {"cooldown": 1.5, "cost": 6.0, "damage_mult": 2.0, "uses_spell_power": true, "projectile_speed": 18.0, "radius": 2.5, "reach": 22.0,
		"damage_type": &"arcane", "animation": &"Spellcast_Long", "anim_speed": 1.6, "impact_delay": 0.5, "vfx": &"arcane_orb", "sound": &"cast_heavy", "icon": &"arcane", "color": Color(0.8, 0.5, 1.0)})
	var s1 := _skill("fireball", "Огненный шар", PR, {"unlock_level": 1, "cooldown": 5.0, "cost": 15.0, "damage_mult": 2.2, "uses_spell_power": true, "projectile_speed": 22.0,
		"radius": 3.2, "reach": 24.0, "damage_type": &"fire", "status": &"burn", "status_chance": 0.6, "status_duration": 3.0, "status_power": 0.15,
		"animation": &"Spellcast_Shoot", "impact_delay": 0.3, "vfx": &"fireball", "sound": &"fire", "camera_shake": 0.2, "icon": &"fire", "color": Color(1.0, 0.45, 0.1),
		"description": "Взрывающийся шар пламени: {dmg} урона по области, может поджечь."})
	var s2 := _skill("frost_nova", "Ледяная нова", AS, {"unlock_level": 2, "cooldown": 10.0, "cost": 20.0, "damage_mult": 1.3, "uses_spell_power": true, "radius": 5.0,
		"damage_type": &"ice", "status": &"freeze", "status_chance": 1.0, "status_duration": 2.2, "animation": &"Spellcast_Raise", "impact_delay": 0.3,
		"vfx": &"frost_nova", "sound": &"ice", "icon": &"ice", "color": Color(0.5, 0.85, 1.0), "description": "Волна холода вокруг мага: {dmg} урона и заморозка."})
	var s3 := _skill("chain_lightning", "Цепная молния", CH, {"unlock_level": 4, "cooldown": 7.0, "cost": 22.0, "damage_mult": 1.7, "uses_spell_power": true, "count": 4,
		"reach": 16.0, "radius": 7.0, "damage_type": &"lightning", "status": &"stun", "status_chance": 0.2, "status_duration": 0.6,
		"animation": &"Spellcast_Shoot", "impact_delay": 0.25, "vfx": &"lightning", "sound": &"thunder", "icon": &"lightning", "color": Color(0.6, 0.8, 1.0),
		"description": "Молния перескакивает между {cnt} врагами: {dmg} урона каждому."})
	var s4 := _skill("blink", "Мерцание", DA, {"unlock_level": 6, "cooldown": 8.0, "cost": 12.0, "damage_mult": 0.0, "reach": 8.0, "animation": &"Spellcast_Raise",
		"anim_speed": 2.0, "impact_delay": 0.05, "vfx": &"blink", "sound": &"blink", "icon": &"blink", "color": Color(0.7, 0.6, 1.0), "description": "Мгновенный перенос на 8 метров вперёд."})
	var ult := _skill("meteor_shower", "Метеоритный дождь", AT, {"unlock_level": 8, "is_ultimate": true, "cooldown": 50.0, "cost": 50.0, "damage_mult": 1.6, "uses_spell_power": true,
		"radius": 7.0, "reach": 14.0, "count": 8, "duration": 3.0, "damage_type": &"fire", "status": &"burn", "status_chance": 0.5, "status_duration": 3.0, "status_power": 0.2,
		"animation": &"Spellcast_Summon", "impact_delay": 0.6, "vfx": &"meteor", "sound": &"fire", "camera_shake": 0.5, "icon": &"meteor", "color": Color(1.0, 0.5, 0.15),
		"description": "{cnt} метеоров падают на область, каждый наносит {dmg} урона."})
	_class("mage", {"display_name": "Маг", "tagline": "Повелитель стихий", "icon": &"fire", "color": Color(0.75, 0.45, 1.0),
		"description": "Учёный чародей, повелевающий огнём, льдом и молниями. Хрупок, но разрушителен.",
		"primary_attribute": &"intellect", "resource_label": "Мана", "ranged": true,
		"base_stats": {"strength": 4.0, "agility": 6.0, "intellect": 14.0, "vitality": 7.0, "max_hp": 85.0, "max_mp": 120.0, "armor": 5.0, "mp_regen": 2.0},
		"growth_per_level": {"strength": 0.5, "agility": 0.8, "intellect": 2.6, "vitality": 1.2, "max_hp": 11.0, "max_mp": 10.0, "armor": 0.8},
		"allowed_weapons": ["staff", "wand"], "allowed_offhands": ["tome"],
		"starting_items": ["apprentice_staff", "wizard_hat", "sorcerer_robe"],
		"default_outfit": {"chest": ["Mage:Mage_Body"], "gloves": ["Mage:Mage_ArmLeft", "Mage:Mage_ArmRight"], "legs": ["Mage:Mage_LegLeft", "Mage:Mage_LegRight"], "tint": Color(0.55, 0.5, 0.75), "tint_strength": 0.45},
		"branch_names": ["Огонь", "Лёд", "Тайная магия"], "basic_attack": basic, "heavy_attack": heavy, "basic_combo": ["Spellcast_Shoot"]},
		[s1, s2, s3, s4, ult], _talents("mage", [
			["ignite", "Воспламенение", 0, 0, 5, {"spell_power": 3.0}, {}, "fire", "+3 силы магии за ранг"],
			["pyro", "Пиромания", 0, 1, 3, {"fire_res": 0.05}, {"fireball": 0.2}, "fire", "Огненный шар: +20% урона за ранг"],
			["inferno", "Инферно", 0, 2, 3, {}, {"meteor_shower": 0.2}, "meteor", "Метеоритный дождь: +20% урона за ранг"],
			["frost_armor", "Ледяная броня", 1, 0, 5, {"armor": 4.0, "ice_res": 0.03}, {}, "ice", "+4 брони, +3% сопр. холоду за ранг"],
			["deep_freeze", "Глубокая заморозка", 1, 1, 3, {}, {"frost_nova": 0.25}, "ice", "Ледяная нова: +25% урона за ранг"],
			["glacier", "Сердце ледника", 1, 2, 3, {"max_hp": 35.0}, {}, "heart", "+35 здоровья за ранг"],
			["focus", "Сосредоточенность", 2, 0, 5, {"max_mp": 15.0, "mp_regen": 0.5}, {}, "arcane", "+15 маны, +0.5 восст. маны за ранг"],
			["conduit", "Проводник", 2, 1, 3, {}, {"chain_lightning": 0.2}, "lightning", "Цепная молния: +20% урона за ранг"],
			["archmage", "Архимаг", 2, 2, 3, {"cooldown_reduction": 0.04, "crit_chance": 0.02}, {}, "arcane", "−4% перезарядки, +2% крита за ранг"],
		]))


func _archer() -> void:
	var basic := _skill("archer_basic", "Выстрел", PR, {"cooldown": 0.0, "cost": 0.0, "damage_mult": 1.0, "projectile_speed": 40.0, "reach": 28.0,
		"animation": &"1H_Ranged_Shoot", "anim_speed": 1.3, "impact_delay": 0.2, "vfx": &"arrow", "sound": &"bow", "icon": &"arrow", "color": Color(0.95, 0.9, 0.7)})
	var heavy := _skill("archer_heavy", "Пробивающая стрела", PR, {"cooldown": 1.4, "cost": 0.0, "damage_mult": 2.2, "projectile_speed": 50.0, "reach": 32.0, "count": 4,
		"animation": &"2H_Ranged_Shoot", "impact_delay": 0.45, "vfx": &"arrow_pierce", "sound": &"bow_heavy", "icon": &"arrow", "color": Color(1.0, 0.95, 0.6)})
	var s1 := _skill("volley", "Залп", MP, {"unlock_level": 1, "cooldown": 6.0, "cost": 14.0, "damage_mult": 0.9, "count": 5, "angle_deg": 50.0, "projectile_speed": 36.0, "reach": 24.0,
		"animation": &"1H_Ranged_Shoot", "impact_delay": 0.2, "vfx": &"arrow", "sound": &"bow", "icon": &"volley", "color": Color(1.0, 0.9, 0.6),
		"description": "Веер из {cnt} стрел, каждая наносит {dmg} урона."})
	var s2 := _skill("snare_trap", "Капкан", TR, {"unlock_level": 2, "cooldown": 12.0, "cost": 15.0, "damage_mult": 1.5, "radius": 2.2, "duration": 20.0,
		"status": &"stun", "status_chance": 1.0, "status_duration": 2.5, "animation": &"Use_Item", "impact_delay": 0.4, "vfx": &"trap", "sound": &"trap",
		"icon": &"trap", "color": Color(0.8, 0.7, 0.5), "description": "Ставит капкан: {dmg} урона и обездвиживание на 2.5 с."})
	var s3 := _skill("arrow_rain", "Ливень стрел", AT, {"unlock_level": 4, "cooldown": 12.0, "cost": 25.0, "damage_mult": 0.7, "radius": 4.5, "reach": 18.0, "duration": 3.0, "tick_interval": 0.5,
		"status": &"slow", "status_chance": 1.0, "status_duration": 1.0, "animation": &"2H_Ranged_Shoot", "impact_delay": 0.4, "vfx": &"arrow_rain", "sound": &"bow_heavy",
		"icon": &"rain", "color": Color(1.0, 0.9, 0.6), "description": "Стрелы сыплются с неба {dur} с, по {dmg} урона каждые полсекунды."})
	var s4 := _skill("hunter_roll", "Кувырок охотника", DA, {"unlock_level": 6, "cooldown": 9.0, "cost": 10.0, "damage_mult": 0.0, "reach": -6.0, "duration": 5.0,
		"buff_stats": {"attack_speed": 0.35}, "animation": &"Dodge_Backward", "impact_delay": 0.05, "vfx": &"dash", "sound": &"dash", "icon": &"roll", "color": Color(0.7, 1.0, 0.7),
		"description": "Отскок назад и +35% скорости атаки на {dur} с."})
	var ult := _skill("storm_arrow", "Стрела бури", PR, {"unlock_level": 8, "is_ultimate": true, "cooldown": 40.0, "cost": 35.0, "damage_mult": 6.0, "projectile_speed": 34.0, "reach": 40.0,
		"radius": 3.0, "count": 99, "damage_type": &"lightning", "status": &"stun", "status_chance": 1.0, "status_duration": 1.5,
		"animation": &"2H_Ranged_Shoot", "impact_delay": 0.55, "vfx": &"storm_arrow", "sound": &"thunder", "camera_shake": 0.6, "icon": &"lightning", "color": Color(0.5, 0.8, 1.0),
		"description": "Громовая стрела пронзает всех на пути: {dmg} урона и оглушение."})
	_class("archer", {"display_name": "Лучник", "tagline": "Глаз бури", "icon": &"bow", "color": Color(0.45, 0.85, 0.4),
		"description": "Следопыт, разящий без промаха. Держит врагов на расстоянии ловушками и ливнем стрел.",
		"primary_attribute": &"agility", "resource_label": "Концентрация", "ranged": true,
		"base_stats": {"strength": 6.0, "agility": 14.0, "intellect": 5.0, "vitality": 8.0, "max_hp": 95.0, "max_mp": 80.0, "armor": 8.0, "crit_chance": 0.03},
		"growth_per_level": {"strength": 0.8, "agility": 2.5, "intellect": 0.6, "vitality": 1.4, "max_hp": 13.0, "max_mp": 5.0, "armor": 1.2},
		"allowed_weapons": ["bow", "crossbow"], "allowed_offhands": [],
		"starting_items": ["hunting_bow", "wanderer_cape", "tracker_pants"],
		"default_outfit": {"chest": ["Rogue:Rogue_Body"], "gloves": ["Rogue:Rogue_ArmLeft", "Rogue:Rogue_ArmRight"], "legs": ["Rogue:Rogue_LegLeft", "Rogue:Rogue_LegRight"], "tint": Color(0.5, 0.62, 0.38), "tint_strength": 0.45},
		"branch_names": ["Меткость", "Ловушки", "Ветер"], "basic_attack": basic, "heavy_attack": heavy, "basic_combo": ["1H_Ranged_Shoot"]},
		[s1, s2, s3, s4, ult], _talents("archer", [
			["eagle_eye", "Орлиный глаз", 0, 0, 5, {"crit_chance": 0.015}, {}, "crit", "+1.5% крита за ранг"],
			["deadly", "Смертельный выстрел", 0, 1, 3, {"crit_damage": 0.1}, {}, "arrow", "+10% крит. урона за ранг"],
			["tempest", "Повелитель бури", 0, 2, 3, {}, {"storm_arrow": 0.25}, "lightning", "Стрела бури: +25% урона за ранг"],
			["trapper", "Звероловство", 1, 0, 5, {"attack": 2.5}, {}, "trap", "+2.5 силы атаки за ранг"],
			["jaws", "Стальные челюсти", 1, 1, 3, {}, {"snare_trap": 0.3}, "trap", "Капкан: +30% урона за ранг"],
			["hail", "Град стрел", 1, 2, 3, {}, {"arrow_rain": 0.2, "volley": 0.15}, "rain", "Ливень стрел +20%, Залп +15% за ранг"],
			["swift", "Лёгкая поступь", 2, 0, 5, {"move_speed": 0.02, "dodge": 0.01}, {}, "roll", "+2% скорости, +1% уклонения за ранг"],
			["quickdraw", "Быстрая рука", 2, 1, 3, {"attack_speed": 0.04}, {}, "arrow", "+4% скорости атаки за ранг"],
			["windrunner", "Бегущая с ветром", 2, 2, 3, {"cooldown_reduction": 0.03, "agility": 3.0}, {}, "roll", "−3% перезарядки, +3 ловкости за ранг"],
		]))


func _berserker() -> void:
	var basic := _skill("berserker_basic", "Рубящий удар", MA, {"cooldown": 0.0, "cost": 0.0, "damage_mult": 1.3, "reach": 2.9, "angle_deg": 140.0,
		"animation": &"2H_Melee_Attack_Chop", "impact_delay": 0.4, "vfx": &"slash_heavy", "sound": &"swing_heavy", "icon": &"greataxe", "color": Color(1.0, 0.6, 0.4)})
	var heavy := _skill("berserker_heavy", "Раскол", MA, {"cooldown": 1.5, "cost": 0.0, "damage_mult": 2.8, "reach": 3.2, "angle_deg": 180.0, "knockback": 6.0,
		"animation": &"2H_Melee_Attack_Slice", "impact_delay": 0.45, "vfx": &"slash_heavy", "sound": &"swing_heavy", "camera_shake": 0.35, "icon": &"greataxe", "color": Color(1, 0.5, 0.3)})
	var s1 := _skill("rage_leap", "Прыжок ярости", LE, {"unlock_level": 1, "cooldown": 8.0, "cost": 15.0, "damage_mult": 2.0, "reach": 9.0, "radius": 3.6, "knockback": 5.0,
		"status": &"stun", "status_chance": 0.7, "status_duration": 1.2, "animation": &"Jump_Full_Short", "impact_delay": 0.6, "vfx": &"ground_slam", "sound": &"slam",
		"camera_shake": 0.5, "icon": &"leap", "color": Color(1.0, 0.55, 0.3), "description": "Прыжок к цели с ударом о землю: {dmg} урона вокруг."})
	var s2 := _skill("blood_cyclone", "Кровавый вихрь", AS, {"unlock_level": 2, "cooldown": 11.0, "cost": 25.0, "damage_mult": 0.8, "radius": 3.8, "duration": 3.0, "tick_interval": 0.4,
		"animation": &"2H_Melee_Attack_Spinning", "impact_delay": 0.1, "vfx": &"whirl", "sound": &"swing_heavy", "icon": &"whirl", "color": Color(1.0, 0.3, 0.25),
		"description": "Вращение с секирой {dur} с: {dmg} урона за каждый оборот."})
	var s3 := _skill("war_cry", "Боевой клич", BU, {"unlock_level": 4, "cooldown": 22.0, "cost": 10.0, "duration": 10.0, "damage_mult": 0.0,
		"buff_stats": {"attack": 30.0, "lifesteal": 0.06}, "animation": &"Taunt", "impact_delay": 0.3, "vfx": &"roar", "sound": &"roar", "icon": &"roar", "color": Color(1.0, 0.4, 0.2),
		"description": "Клич ярости: +30 к атаке и 6% вампиризма на {dur} с."})
	var s4 := _skill("earthshatter", "Сотрясение земли", MA, {"unlock_level": 6, "cooldown": 10.0, "cost": 20.0, "damage_mult": 2.4, "reach": 7.0, "angle_deg": 50.0,
		"status": &"stun", "status_chance": 1.0, "status_duration": 1.5, "animation": &"2H_Melee_Attack_Chop", "impact_delay": 0.45, "vfx": &"shockwave", "sound": &"slam",
		"camera_shake": 0.5, "icon": &"quake", "color": Color(0.9, 0.7, 0.4), "description": "Разлом земли перед собой: {dmg} урона и оглушение."})
	var ult := _skill("unbound_fury", "Неукротимая ярость", BU, {"unlock_level": 8, "is_ultimate": true, "cooldown": 45.0, "cost": 30.0, "duration": 12.0, "damage_mult": 0.0,
		"heal_percent": 0.3, "buff_stats": {"attack": 60.0, "attack_speed": 0.4, "lifesteal": 0.1, "move_speed": 0.15}, "animation": &"Taunt_Longer", "impact_delay": 0.4,
		"vfx": &"rage", "sound": &"roar", "camera_shake": 0.5, "icon": &"rage", "color": Color(1.0, 0.25, 0.15),
		"description": "Исцеляет {pct}% здоровья и даёт огромную мощь на {dur} с."})
	_class("berserker", {"display_name": "Берсерк", "tagline": "Ярость северных ветров", "icon": &"greataxe", "color": Color(0.95, 0.35, 0.25),
		"description": "Неистовый воин с двуручной секирой. Чем жарче бой, тем он сильнее.",
		"primary_attribute": &"strength", "resource_label": "Ярость",
		"base_stats": {"strength": 15.0, "agility": 8.0, "intellect": 3.0, "vitality": 11.0, "max_hp": 115.0, "max_mp": 70.0, "armor": 10.0},
		"growth_per_level": {"strength": 2.6, "agility": 1.0, "intellect": 0.3, "vitality": 1.9, "max_hp": 16.0, "max_mp": 4.0, "armor": 1.4},
		"allowed_weapons": ["greataxe", "axe", "greatsword"], "allowed_offhands": [],
		"starting_items": ["northern_greataxe", "bear_hood", "fur_mantle"],
		"default_outfit": {"chest": ["Barbarian:Barbarian_Body"], "gloves": ["Barbarian:Barbarian_ArmLeft", "Barbarian:Barbarian_ArmRight"], "legs": ["Barbarian:Barbarian_LegLeft", "Barbarian:Barbarian_LegRight"], "tint": Color(0.6, 0.45, 0.35), "tint_strength": 0.3},
		"branch_names": ["Ярость", "Кровь", "Буря"], "basic_attack": basic, "heavy_attack": heavy,
		"basic_combo": ["2H_Melee_Attack_Chop", "2H_Melee_Attack_Slice", "2H_Melee_Attack_Stab"], "combat_idle_anim": &"2H_Melee_Idle"},
		[s1, s2, s3, s4, ult], _talents("berserker", [
			["brute", "Грубая сила", 0, 0, 5, {"strength": 3.0}, {}, "greataxe", "+3 силы за ранг"],
			["leap_master", "Сокрушитель", 0, 1, 3, {}, {"rage_leap": 0.25}, "leap", "Прыжок ярости: +25% урона за ранг"],
			["fury", "Неистовство", 0, 2, 3, {"attack": 12.0}, {}, "rage", "+12 силы атаки за ранг"],
			["thirst", "Жажда крови", 1, 0, 5, {"lifesteal": 0.01}, {}, "blood", "+1% вампиризма за ранг"],
			["thick_skin", "Толстая шкура", 1, 1, 3, {"max_hp": 45.0, "armor": 5.0}, {}, "heart", "+45 здоровья, +5 брони за ранг"],
			["red_storm", "Багровая буря", 1, 2, 3, {}, {"blood_cyclone": 0.25}, "whirl", "Кровавый вихрь: +25% урона за ранг"],
			["momentum", "Напор", 2, 0, 5, {"attack_speed": 0.03}, {}, "whirl", "+3% скорости атаки за ранг"],
			["quake", "Землетряс", 2, 1, 3, {}, {"earthshatter": 0.25}, "quake", "Сотрясение земли: +25% урона за ранг"],
			["warlord", "Военачальник", 2, 2, 3, {"crit_damage": 0.15, "cooldown_reduction": 0.02}, {}, "roar", "+15% крит. урона, −2% перезарядки за ранг"],
		]))


func _assassin() -> void:
	var basic := _skill("assassin_basic", "Удар кинжалами", MA, {"cooldown": 0.0, "cost": 0.0, "damage_mult": 0.8, "reach": 2.3, "angle_deg": 100.0,
		"animation": &"Dualwield_Melee_Attack_Chop", "anim_speed": 1.3, "impact_delay": 0.2, "vfx": &"slash_dual", "sound": &"swing", "icon": &"dagger", "color": Color(0.8, 0.7, 1.0)})
	var heavy := _skill("assassin_heavy", "Двойной укол", MA, {"cooldown": 1.0, "cost": 0.0, "damage_mult": 2.1, "reach": 2.5, "angle_deg": 70.0,
		"animation": &"Dualwield_Melee_Attack_Stab", "impact_delay": 0.3, "vfx": &"slash_dual", "sound": &"stab", "icon": &"dagger", "color": Color(0.9, 0.6, 1.0)})
	var s1 := _skill("shadow_step", "Шаг в тень", DA, {"unlock_level": 1, "cooldown": 7.0, "cost": 12.0, "damage_mult": 1.8, "reach": 9.0, "radius": 1.8,
		"animation": &"Dualwield_Melee_Attack_Slice", "impact_delay": 0.05, "vfx": &"shadow", "sound": &"blink", "icon": &"shadow", "color": Color(0.55, 0.3, 0.85),
		"description": "Мгновенный рывок сквозь тени к врагу: {dmg} урона."})
	var s2 := _skill("venom_strike", "Отравленный удар", MA, {"unlock_level": 2, "cooldown": 6.0, "cost": 14.0, "damage_mult": 1.4, "reach": 2.5, "angle_deg": 110.0,
		"damage_type": &"poison", "status": &"poison", "status_chance": 1.0, "status_duration": 5.0, "status_power": 0.35,
		"animation": &"Dualwield_Melee_Attack_Slice", "impact_delay": 0.25, "vfx": &"poison_slash", "sound": &"stab", "icon": &"poison", "color": Color(0.4, 1.0, 0.35),
		"description": "Удар отравленными клинками: {dmg} урона и сильный яд на 5 с."})
	var s3 := _skill("smoke_veil", "Дымовая завеса", AS, {"unlock_level": 4, "cooldown": 18.0, "cost": 20.0, "damage_mult": 0.0, "radius": 4.5, "duration": 4.0, "stealth": true,
		"status": &"slow", "status_chance": 1.0, "status_duration": 3.0, "buff_stats": {"crit_chance": 0.5, "move_speed": 0.2},
		"animation": &"Throw", "impact_delay": 0.3, "vfx": &"smoke", "sound": &"smoke", "icon": &"smoke", "color": Color(0.6, 0.6, 0.7),
		"description": "Исчезает в дыму на {dur} с: враги теряют цель и замедляются, удары почти наверняка критические."})
	var s4 := _skill("fan_of_knives", "Веер ножей", MP, {"unlock_level": 6, "cooldown": 9.0, "cost": 18.0, "damage_mult": 1.1, "count": 10, "angle_deg": 360.0, "projectile_speed": 26.0, "reach": 12.0,
		"animation": &"Throw", "impact_delay": 0.25, "vfx": &"knife", "sound": &"throw", "icon": &"knives", "color": Color(0.85, 0.85, 0.95),
		"description": "Метает {cnt} ножей во все стороны: {dmg} урона каждый."})
	var ult := _skill("death_dance", "Танец смерти", CH, {"unlock_level": 8, "is_ultimate": true, "cooldown": 40.0, "cost": 30.0, "damage_mult": 3.2, "count": 6, "reach": 14.0, "radius": 10.0,
		"animation": &"Dualwield_Melee_Attack_Chop", "impact_delay": 0.1, "vfx": &"shadow_dance", "sound": &"blink", "camera_shake": 0.4, "icon": &"shadow", "color": Color(0.7, 0.3, 1.0),
		"description": "Мелькает между {cnt} врагами, нанося каждому {dmg} урона."})
	_class("assassin", {"display_name": "Ассасин", "tagline": "Тень, которой не видно", "icon": &"dagger", "color": Color(0.6, 0.35, 0.9),
		"description": "Мастер двух клинков и ядов. Появляется из ниоткуда и исчезает в дыму.",
		"primary_attribute": &"agility", "resource_label": "Энергия",
		"base_stats": {"strength": 7.0, "agility": 15.0, "intellect": 4.0, "vitality": 8.0, "max_hp": 95.0, "max_mp": 80.0, "armor": 8.0, "crit_chance": 0.08, "attack_speed": 0.1},
		"growth_per_level": {"strength": 1.0, "agility": 2.6, "intellect": 0.4, "vitality": 1.4, "max_hp": 13.0, "max_mp": 4.0, "armor": 1.1},
		"allowed_weapons": ["dagger", "sword"], "allowed_offhands": ["dagger"],
		"starting_items": ["rogue_dagger", "offhand_dagger", "leather_jerkin"],
		"default_outfit": {"chest": ["Rogue_Hooded:Rogue_Body"], "gloves": ["Rogue:Rogue_ArmLeft", "Rogue:Rogue_ArmRight"], "legs": ["Rogue:Rogue_LegLeft", "Rogue:Rogue_LegRight"], "tint": Color(0.32, 0.3, 0.42), "tint_strength": 0.6},
		"branch_names": ["Тени", "Яды", "Клинки"], "basic_attack": basic, "heavy_attack": heavy,
		"basic_combo": ["Dualwield_Melee_Attack_Chop", "Dualwield_Melee_Attack_Slice", "Dualwield_Melee_Attack_Stab"], "run_anim": &"Running_B"},
		[s1, s2, s3, s4, ult], _talents("assassin", [
			["shadows", "Дитя теней", 0, 0, 5, {"dodge": 0.012}, {}, "shadow", "+1.2% уклонения за ранг"],
			["ambush", "Засада", 0, 1, 3, {}, {"shadow_step": 0.3}, "shadow", "Шаг в тень: +30% урона за ранг"],
			["phantom", "Фантом", 0, 2, 3, {"move_speed": 0.03}, {"death_dance": 0.2}, "shadow", "Танец смерти +20% урона, +3% скорости за ранг"],
			["toxin", "Токсины", 1, 0, 5, {"poison_res": 0.04, "attack": 2.0}, {}, "poison", "+2 атаки, +4% сопр. яду за ранг"],
			["virulence", "Вирулентность", 1, 1, 3, {}, {"venom_strike": 0.3}, "poison", "Отравленный удар: +30% урона за ранг"],
			["plague", "Мор", 1, 2, 3, {"crit_chance": 0.02}, {"fan_of_knives": 0.2}, "knives", "Веер ножей +20%, +2% крита за ранг"],
			["sharpen", "Заточка", 2, 0, 5, {"crit_damage": 0.08}, {}, "dagger", "+8% крит. урона за ранг"],
			["flurry", "Шквал", 2, 1, 3, {"attack_speed": 0.04}, {}, "dagger", "+4% скорости атаки за ранг"],
			["executioner", "Палач", 2, 2, 3, {"crit_chance": 0.03, "attack": 5.0}, {}, "crit", "+3% крита, +5 атаки за ранг"],
		]))


func _druid() -> void:
	var basic := _skill("druid_basic", "Шип терновника", PR, {"cooldown": 0.0, "cost": 0.0, "damage_mult": 0.95, "uses_spell_power": true, "projectile_speed": 28.0, "reach": 22.0,
		"damage_type": &"nature", "animation": &"Spellcast_Shoot", "anim_speed": 1.4, "impact_delay": 0.25, "vfx": &"thorn", "sound": &"cast", "icon": &"leaf", "color": Color(0.5, 1.0, 0.4)})
	var heavy := _skill("druid_heavy", "Сгусток лозы", PR, {"cooldown": 1.5, "cost": 6.0, "damage_mult": 1.9, "uses_spell_power": true, "projectile_speed": 20.0, "radius": 2.5, "reach": 22.0,
		"damage_type": &"poison", "status": &"poison", "status_chance": 0.6, "status_duration": 4.0, "status_power": 0.15,
		"animation": &"Spellcast_Long", "anim_speed": 1.6, "impact_delay": 0.5, "vfx": &"vine_orb", "sound": &"cast_heavy", "icon": &"leaf", "color": Color(0.4, 0.9, 0.3)})
	var s1 := _skill("entangling_roots", "Хватка корней", AT, {"unlock_level": 1, "cooldown": 9.0, "cost": 16.0, "damage_mult": 1.4, "uses_spell_power": true, "radius": 3.8, "reach": 16.0,
		"damage_type": &"nature", "status": &"stun", "status_chance": 1.0, "status_duration": 2.4, "animation": &"Spellcast_Raise", "impact_delay": 0.35,
		"vfx": &"roots", "sound": &"roots", "icon": &"roots", "color": Color(0.55, 0.85, 0.3), "description": "Корни опутывают врагов в области: {dmg} урона и обездвиживание."})
	var s2 := _skill("rejuvenation", "Омоложение", HE, {"unlock_level": 2, "cooldown": 14.0, "cost": 22.0, "heal_percent": 0.3, "duration": 8.0, "buff_stats": {"hp_regen": 10.0},
		"animation": &"Spellcast_Raise", "impact_delay": 0.3, "vfx": &"heal", "sound": &"heal", "icon": &"heal", "color": Color(0.5, 1.0, 0.6),
		"description": "Мгновенно лечит {pct}% здоровья и восстанавливает ещё 10 ед./с в течение {dur} с."})
	var s3 := _skill("firefly_swarm", "Рой светлячков", MP, {"unlock_level": 4, "cooldown": 8.0, "cost": 20.0, "damage_mult": 0.9, "uses_spell_power": true, "count": 6, "angle_deg": 70.0,
		"projectile_speed": 16.0, "reach": 20.0, "damage_type": &"nature", "animation": &"Spellcast_Shoot", "impact_delay": 0.3, "vfx": &"firefly", "sound": &"cast",
		"icon": &"firefly", "color": Color(1.0, 0.95, 0.4), "description": "{cnt} самонаводящихся светлячков, по {dmg} урона каждый."})
	var s4 := _skill("storm_wrath", "Гнев бури", CH, {"unlock_level": 6, "cooldown": 9.0, "cost": 24.0, "damage_mult": 1.9, "uses_spell_power": true, "count": 3, "reach": 16.0, "radius": 7.0,
		"damage_type": &"lightning", "status": &"stun", "status_chance": 0.35, "status_duration": 0.8, "animation": &"Spellcast_Shoot", "impact_delay": 0.25,
		"vfx": &"lightning", "sound": &"thunder", "icon": &"lightning", "color": Color(0.6, 0.9, 1.0), "description": "Молния природы поражает {cnt} врагов: {dmg} урона."})
	var ult := _skill("eteria_bloom", "Цветение Этерии", AS, {"unlock_level": 8, "is_ultimate": true, "cooldown": 50.0, "cost": 40.0, "damage_mult": 3.5, "uses_spell_power": true,
		"radius": 8.0, "heal_percent": 0.45, "damage_type": &"nature", "status": &"stun", "status_chance": 1.0, "status_duration": 2.0,
		"animation": &"Spellcast_Summon", "impact_delay": 0.6, "vfx": &"bloom", "sound": &"heal", "camera_shake": 0.4, "icon": &"bloom", "color": Color(0.6, 1.0, 0.5),
		"description": "Взрыв жизненной силы: лечит {pct}% здоровья, наносит {dmg} урона и опутывает врагов вокруг."})
	_class("druid", {"display_name": "Друид", "tagline": "Голос древнего леса", "icon": &"leaf", "color": Color(0.4, 0.85, 0.45),
		"description": "Хранитель природы. Лечит себя, опутывает врагов корнями и призывает гнев бури.",
		"primary_attribute": &"intellect", "resource_label": "Мана", "ranged": true,
		"base_stats": {"strength": 6.0, "agility": 7.0, "intellect": 12.0, "vitality": 10.0, "max_hp": 100.0, "max_mp": 105.0, "armor": 8.0, "hp_regen": 2.0, "mp_regen": 1.5},
		"growth_per_level": {"strength": 0.7, "agility": 0.9, "intellect": 2.2, "vitality": 1.7, "max_hp": 14.0, "max_mp": 8.0, "armor": 1.1},
		"allowed_weapons": ["staff", "wand"], "allowed_offhands": ["tome", "shield"],
		"starting_items": ["root_staff", "wanderer_cape", "mystic_leggings"],
		"default_outfit": {"chest": ["Mage:Mage_Body"], "gloves": ["Rogue:Rogue_ArmLeft", "Rogue:Rogue_ArmRight"], "legs": ["Rogue:Rogue_LegLeft", "Rogue:Rogue_LegRight"], "tint": Color(0.45, 0.6, 0.32), "tint_strength": 0.55},
		"branch_names": ["Природа", "Звери", "Исцеление"], "basic_attack": basic, "heavy_attack": heavy, "basic_combo": ["Spellcast_Shoot"]},
		[s1, s2, s3, s4, ult], _talents("druid", [
			["growth", "Рост", 0, 0, 5, {"spell_power": 3.0}, {}, "leaf", "+3 силы магии за ранг"],
			["thorns", "Терновник", 0, 1, 3, {}, {"entangling_roots": 0.3}, "roots", "Хватка корней: +30% урона за ранг"],
			["wild_storm", "Дикая буря", 0, 2, 3, {}, {"storm_wrath": 0.25}, "lightning", "Гнев бури: +25% урона за ранг"],
			["bark", "Дубовая кора", 1, 0, 5, {"armor": 5.0}, {}, "shield", "+5 брони за ранг"],
			["swarm", "Рой", 1, 1, 3, {}, {"firefly_swarm": 0.25}, "firefly", "Рой светлячков: +25% урона за ранг"],
			["primal", "Первобытная мощь", 1, 2, 3, {"max_hp": 40.0, "vitality": 3.0}, {}, "heart", "+40 здоровья, +3 выносливости за ранг"],
			["sap", "Живой сок", 2, 0, 5, {"hp_regen": 1.0}, {}, "heal", "+1 восст. здоровья за ранг"],
			["bloom_t", "Пышное цветение", 2, 1, 3, {"max_mp": 15.0}, {"eteria_bloom": 0.2}, "bloom", "Цветение Этерии +20%, +15 маны за ранг"],
			["harmony", "Гармония", 2, 2, 3, {"cooldown_reduction": 0.04, "mp_regen": 0.6}, {}, "heal", "−4% перезарядки, +0.6 восст. маны за ранг"],
		]))
