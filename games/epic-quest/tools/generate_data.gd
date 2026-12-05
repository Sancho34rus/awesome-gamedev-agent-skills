extends SceneTree
## Authoring tool: writes every data Resource (.tres) of the game.
## Run:  godot --headless --path . --script res://tools/generate_data.gd
## The game itself never runs this — it only loads the generated Resources,
## which can then be tuned by hand in the inspector. Class / skill / talent
## definitions live in generate_classes.gd.

const R := "res://resources/"
const ClassGen := preload("res://tools/generate_classes.gd")


func _initialize() -> void:
	for d in ["classes", "skills", "weapons", "armor", "items", "monsters", "loot_tables", "quests", "regions"]:
		DirAccess.make_dir_recursive_absolute(R + d)
	_affixes()
	_items()
	ClassGen.new().run()
	_monsters()
	_loot_tables()
	_quests()
	_regions()
	print("data generated")
	quit()


static func save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("cannot save %s (%d)" % [path, err])


static func sd(d: Dictionary) -> Dictionary:
	## converts String keys to StringName keys
	var out := {}
	for k in d:
		out[StringName(k)] = d[k]
	return out


# =================================================================== affixes
func _affixes() -> void:
	var p := AffixPool.new()
	var e: Array[Dictionary] = [
		{"stat": &"strength", "min": 2, "max": 5, "per_level": 0.5, "groups": "weapon,armor,accessory"},
		{"stat": &"agility", "min": 2, "max": 5, "per_level": 0.5, "groups": "weapon,armor,accessory"},
		{"stat": &"intellect", "min": 2, "max": 5, "per_level": 0.5, "groups": "weapon,armor,accessory"},
		{"stat": &"vitality", "min": 2, "max": 5, "per_level": 0.5, "groups": "armor,accessory"},
		{"stat": &"max_hp", "min": 15, "max": 35, "per_level": 4.0, "groups": "armor,accessory"},
		{"stat": &"max_mp", "min": 8, "max": 20, "per_level": 2.0, "groups": "armor,accessory,weapon"},
		{"stat": &"attack", "min": 2, "max": 6, "per_level": 0.8, "groups": "weapon,accessory"},
		{"stat": &"spell_power", "min": 2, "max": 6, "per_level": 0.8, "groups": "weapon,accessory"},
		{"stat": &"armor", "min": 4, "max": 10, "per_level": 1.2, "groups": "armor"},
		{"stat": &"crit_chance", "min": 0.01, "max": 0.03, "groups": "weapon,accessory,armor"},
		{"stat": &"crit_damage", "min": 0.05, "max": 0.15, "groups": "weapon,accessory"},
		{"stat": &"attack_speed", "min": 0.02, "max": 0.06, "groups": "weapon,accessory"},
		{"stat": &"move_speed", "min": 0.02, "max": 0.05, "groups": "armor"},
		{"stat": &"hp_regen", "min": 0.5, "max": 1.5, "per_level": 0.1, "groups": "armor,accessory"},
		{"stat": &"mp_regen", "min": 0.4, "max": 1.2, "per_level": 0.1, "groups": "armor,accessory"},
		{"stat": &"dodge", "min": 0.01, "max": 0.03, "groups": "armor"},
		{"stat": &"lifesteal", "min": 0.01, "max": 0.025, "groups": "weapon"},
		{"stat": &"cooldown_reduction", "min": 0.02, "max": 0.05, "groups": "accessory,armor"},
		{"stat": &"fire_res", "min": 0.04, "max": 0.1, "groups": "armor,accessory"},
		{"stat": &"ice_res", "min": 0.04, "max": 0.1, "groups": "armor,accessory"},
		{"stat": &"poison_res", "min": 0.04, "max": 0.1, "groups": "armor,accessory"},
		{"stat": &"gold_find", "min": 0.05, "max": 0.15, "groups": "accessory"},
		{"stat": &"magic_find", "min": 0.04, "max": 0.1, "groups": "accessory"},
	]
	p.entries = e
	save(p, R + "loot_tables/affixes.tres")


# =================================================================== items
func _item(dir: String, id: String, name: String, cat: int, fields: Dictionary) -> void:
	var it := ItemData.new()
	it.id = StringName(id)
	it.display_name = name
	it.category = cat as ItemData.Category
	for k in fields:
		var v: Variant = fields[k]
		if k == "base_stats":
			v = sd(v)
		elif k == "visual_parts" or k == "class_restriction":
			v = PackedStringArray(v)
		it.set(k, v)
	save(it, R + dir + "/" + id + ".tres")


func _items() -> void:
	var W := ItemData.Category.WEAPON
	var A := ItemData.Category.ARMOR
	var ACC := ItemData.Category.ACCESSORY
	var C := ItemData.Category.CONSUMABLE
	var M := ItemData.Category.MATERIAL
	var Q := ItemData.Category.QUEST
	var bone_grip := {"grip_rotation": Vector3(0, 180, 0), "grip_offset": Vector3(0, 0.033, 0)}

	# ---------------- weapons
	_item("weapons", "iron_sword", "Железный меч", W, {"slot": &"main_hand", "weapon_type": &"sword", "item_level": 1, "max_rarity": 2,
		"base_stats": {"attack": Vector2(8, 11)}, "visual_parts": ["Knight:1H_Sword"], "icon": &"sword", "base_price": 20,
		"description": "Надёжный клинок новобранца из кузницы Дубравы.", "source_text": "Стартовое снаряжение, торговцы"})
	_item("weapons", "guardian_blade", "Клинок стража", W, {"slot": &"main_hand", "weapon_type": &"sword", "item_level": 4,
		"base_stats": {"attack": Vector2(13, 17), "strength": Vector2(2, 4)}, "visual_parts": ["Knight:1H_Sword"],
		"tint": Color(0.55, 0.7, 1.0), "tint_strength": 0.45, "icon": &"sword", "base_price": 60,
		"description": "Клинок с синей эмалью — такими владеют стражи Изумрудных лугов.", "source_text": "Орки, сундуки"})
	_item("weapons", "bone_blade", "Костяной клинок", W, {"slot": &"main_hand", "weapon_type": &"sword", "item_level": 5,
		"base_stats": {"attack": Vector2(14, 19), "lifesteal": Vector2(0.01, 0.02)}, "model_path": "res://assets/models/weapons/Skeleton_Blade.glb",
		"set_id": &"bone_lord", "icon": &"sword", "base_price": 90, "min_rarity": 2,
		"description": "Зазубренный клинок из склепа. Шепчет о старых битвах.", "source_text": "Комплект «Регалии Костяного Владыки», склеп"}.merged(bone_grip))
	_item("weapons", "dragon_fury", "Драконья ярость", W, {"slot": &"main_hand", "weapon_type": &"greatsword", "two_handed": true, "item_level": 8,
		"min_rarity": 4, "base_stats": {"attack": Vector2(34, 42), "strength": Vector2(6, 9), "crit_damage": Vector2(0.15, 0.25), "fire_res": Vector2(0.08, 0.12)},
		"visual_parts": ["Knight:2H_Sword"], "tint": Color(1.0, 0.35, 0.12), "tint_strength": 0.6, "icon": &"greatsword", "base_price": 900,
		"damage_type": &"fire", "can_drop": false, "description": "Легендарный двуручный меч, выкованный в пламени Дракона-Властелина. Клинок тлеет вечным жаром.",
		"source_text": "Дракон-Властелин"})
	_item("weapons", "steel_greatsword", "Стальной двуручник", W, {"slot": &"main_hand", "weapon_type": &"greatsword", "two_handed": true, "item_level": 3,
		"base_stats": {"attack": Vector2(15, 20)}, "visual_parts": ["Knight:2H_Sword"], "icon": &"greatsword", "base_price": 55,
		"description": "Тяжёлый клинок для тех, кто не прячется за щитом.", "source_text": "Кузнец, монстры"})
	_item("weapons", "woodcutter_axe", "Топор лесоруба", W, {"slot": &"main_hand", "weapon_type": &"axe", "item_level": 1, "max_rarity": 2,
		"base_stats": {"attack": Vector2(9, 12)}, "visual_parts": ["Barbarian:1H_Axe"], "icon": &"axe", "base_price": 18,
		"description": "Им рубили дрова, теперь рубят слизней.", "source_text": "Торговцы, монстры"})
	_item("weapons", "northern_greataxe", "Секира северян", W, {"slot": &"main_hand", "weapon_type": &"greataxe", "two_handed": true, "item_level": 1,
		"base_stats": {"attack": Vector2(13, 16), "strength": Vector2(1, 3)}, "visual_parts": ["Barbarian:2H_Axe"], "icon": &"greataxe", "base_price": 30,
		"description": "Двуручная секира с рунами на обухе.", "source_text": "Стартовое снаряжение берсерка"})
	_item("weapons", "ravager_axe", "Топор опустошителя", W, {"slot": &"main_hand", "weapon_type": &"greataxe", "two_handed": true, "item_level": 5,
		"base_stats": {"attack": Vector2(22, 28), "crit_chance": Vector2(0.01, 0.03)}, "visual_parts": ["Barbarian:2H_Axe"],
		"tint": Color(0.75, 0.2, 0.2), "tint_strength": 0.5, "icon": &"greataxe", "base_price": 110,
		"description": "Тяжёлая секира вожака орков.", "source_text": "Орк-вожак"})
	_item("weapons", "rogue_dagger", "Кинжал странника", W, {"slot": &"main_hand", "weapon_type": &"dagger", "item_level": 1,
		"base_stats": {"attack": Vector2(6, 8), "crit_chance": Vector2(0.02, 0.03)}, "visual_parts": ["Rogue:Knife"], "icon": &"dagger", "base_price": 20,
		"description": "Лёгкий и острый — идеален для быстрых ударов.", "source_text": "Стартовое снаряжение ассасина"})
	_item("weapons", "viper_fang", "Клык гадюки", W, {"slot": &"main_hand", "weapon_type": &"dagger", "item_level": 4,
		"base_stats": {"attack": Vector2(10, 13), "agility": Vector2(2, 4), "crit_chance": Vector2(0.03, 0.05)}, "visual_parts": ["Rogue:Knife"],
		"tint": Color(0.35, 0.95, 0.4), "tint_strength": 0.5, "icon": &"dagger", "base_price": 70, "damage_type": &"poison",
		"description": "Лезвие покрыто тонким слоем яда.", "source_text": "Слизни, сундуки"})
	_item("weapons", "offhand_dagger", "Парный кинжал", W, {"slot": &"off_hand", "weapon_type": &"dagger", "item_level": 1,
		"base_stats": {"attack": Vector2(3, 5), "agility": Vector2(1, 2)}, "visual_parts": ["Rogue:Knife_Offhand"], "icon": &"dagger", "base_price": 16,
		"description": "Второй клинок для левой руки.", "source_text": "Стартовое снаряжение ассасина"})
	_item("weapons", "hunting_bow", "Охотничий лук", W, {"slot": &"main_hand", "weapon_type": &"bow", "two_handed": true, "item_level": 1,
		"base_stats": {"attack": Vector2(9, 12)}, "extra_visual": &"bow", "icon": &"bow", "base_price": 22,
		"description": "Гибкий тисовый лук.", "source_text": "Стартовое снаряжение лучника"})
	_item("weapons", "sylvan_bow", "Лук лесной стражи", W, {"slot": &"main_hand", "weapon_type": &"bow", "two_handed": true, "item_level": 5,
		"base_stats": {"attack": Vector2(18, 23), "agility": Vector2(3, 5)}, "extra_visual": &"bow", "tint": Color(0.3, 0.75, 0.35), "tint_strength": 1.0,
		"icon": &"bow", "base_price": 100, "description": "Лук эльфийской работы, тетива поёт при выстреле.", "source_text": "Сундуки, редкие монстры"})
	_item("weapons", "heavy_crossbow", "Тяжёлый арбалет", W, {"slot": &"main_hand", "weapon_type": &"crossbow", "two_handed": true, "item_level": 3,
		"base_stats": {"attack": Vector2(15, 19), "crit_damage": Vector2(0.05, 0.1)}, "visual_parts": ["Rogue:2H_Crossbow"], "icon": &"crossbow", "base_price": 60,
		"description": "Бьёт медленно, но насквозь.", "source_text": "Кузнец, скелеты"})
	_item("weapons", "apprentice_staff", "Посох ученика", W, {"slot": &"main_hand", "weapon_type": &"staff", "two_handed": true, "item_level": 1,
		"base_stats": {"spell_power": Vector2(10, 13), "max_mp": Vector2(10, 20)}, "visual_parts": ["Mage:2H_Staff"], "icon": &"staff", "base_price": 22,
		"description": "Посох из ясеня с кристаллом-фокусом.", "source_text": "Стартовое снаряжение мага"})
	_item("weapons", "root_staff", "Посох корней", W, {"slot": &"main_hand", "weapon_type": &"staff", "two_handed": true, "item_level": 1,
		"base_stats": {"spell_power": Vector2(9, 12), "hp_regen": Vector2(0.5, 1.0)}, "model_path": "res://assets/models/weapons/Skeleton_Staff.glb",
		"tint": Color(0.45, 0.8, 0.35), "tint_strength": 0.55, "icon": &"staff", "base_price": 22,
		"description": "Живой посох — на нём до сих пор распускаются листья.", "source_text": "Стартовое снаряжение друида"}.merged(bone_grip))
	_item("weapons", "ember_wand", "Жезл искр", W, {"slot": &"main_hand", "weapon_type": &"wand", "item_level": 3,
		"base_stats": {"spell_power": Vector2(12, 16), "crit_chance": Vector2(0.01, 0.03)}, "visual_parts": ["Mage:1H_Wand"],
		"tint": Color(1.0, 0.5, 0.2), "tint_strength": 0.4, "icon": &"wand", "base_price": 60, "damage_type": &"fire",
		"description": "Короткий жезл, на конце которого пляшет огонёк.", "source_text": "Сундуки, торговцы"})
	_item("weapons", "thorn_wand", "Жезл шипов", W, {"slot": &"main_hand", "weapon_type": &"wand", "item_level": 2,
		"base_stats": {"spell_power": Vector2(10, 13), "hp_regen": Vector2(0.3, 0.8)}, "visual_parts": ["Mage:1H_Wand"],
		"tint": Color(0.4, 0.85, 0.35), "tint_strength": 0.55, "icon": &"wand", "base_price": 40, "damage_type": &"nature",
		"description": "Ветвь терновника, послушная воле друида.", "source_text": "Слизни, торговцы"})
	_item("weapons", "moon_wand", "Лунный жезл", W, {"slot": &"main_hand", "weapon_type": &"wand", "item_level": 5,
		"base_stats": {"spell_power": Vector2(17, 22), "max_mp": Vector2(15, 25)}, "visual_parts": ["Mage:1H_Wand"],
		"tint": Color(0.7, 0.8, 1.0), "tint_strength": 0.6, "icon": &"wand", "base_price": 95, "damage_type": &"arcane",
		"description": "Серебряный жезл, светящийся в темноте.", "source_text": "Скелеты, сундуки"})
	_item("weapons", "oak_staff", "Дубовый посох", W, {"slot": &"main_hand", "weapon_type": &"staff", "two_handed": true, "item_level": 4,
		"base_stats": {"spell_power": Vector2(18, 23), "vitality": Vector2(2, 4), "hp_regen": Vector2(0.6, 1.2)}, "model_path": "res://assets/models/weapons/Skeleton_Staff.glb",
		"tint": Color(0.55, 0.4, 0.2), "tint_strength": 0.6, "icon": &"staff", "base_price": 85,
		"description": "Вырезан из ветви дуба, пережившего тысячу зим.", "source_text": "Орки, сундуки"}.merged(bone_grip))
	_item("weapons", "storm_staff", "Посох грозы", W, {"slot": &"main_hand", "weapon_type": &"staff", "two_handed": true, "item_level": 6,
		"base_stats": {"spell_power": Vector2(24, 30), "crit_chance": Vector2(0.02, 0.04)}, "visual_parts": ["Mage:2H_Staff"],
		"tint": Color(0.45, 0.85, 1.0), "tint_strength": 0.55, "icon": &"staff", "base_price": 130, "damage_type": &"lightning",
		"description": "В навершии бьётся пойманная молния.", "source_text": "Редкие монстры"})
	# ---------------- off-hands
	_item("weapons", "grove_totem", "Тотем рощи", A, {"slot": &"off_hand", "weapon_type": &"tome", "item_level": 3,
		"base_stats": {"spell_power": Vector2(6, 9), "hp_regen": Vector2(0.5, 1.0), "max_hp": Vector2(15, 25)}, "visual_parts": ["Mage:Spellbook"],
		"tint": Color(0.4, 0.8, 0.35), "tint_strength": 0.7, "icon": &"tome", "base_price": 55,
		"description": "Резной оберег из коры и перьев, шепчущий голосами леса.", "source_text": "Торговцы, монстры"})
	_item("weapons", "warden_buckler", "Щит стража рощи", A, {"slot": &"off_hand", "weapon_type": &"shield", "item_level": 3,
		"base_stats": {"armor": Vector2(12, 16), "spell_power": Vector2(3, 6), "max_hp": Vector2(15, 25)}, "visual_parts": ["Knight:Round_Shield"],
		"tint": Color(0.35, 0.7, 0.3), "tint_strength": 0.6, "icon": &"shield", "base_price": 50,
		"description": "Лёгкий щит, обвитый живым плющом.", "source_text": "Торговцы, монстры"})
	_item("weapons", "round_shield", "Круглый щит", A, {"slot": &"off_hand", "weapon_type": &"shield", "item_level": 1,
		"base_stats": {"armor": Vector2(10, 14), "max_hp": Vector2(10, 20)}, "visual_parts": ["Knight:Round_Shield"], "icon": &"shield", "base_price": 20,
		"description": "Дубовый щит с железным умбоном.", "source_text": "Стартовое снаряжение рыцаря"})
	_item("weapons", "bastion_shield", "Щит бастиона", A, {"slot": &"off_hand", "weapon_type": &"shield", "item_level": 4,
		"base_stats": {"armor": Vector2(20, 26), "max_hp": Vector2(30, 45), "vitality": Vector2(2, 4)}, "visual_parts": ["Knight:Rectangle_Shield"],
		"icon": &"shield", "base_price": 80, "description": "Ростовой щит, о который ломаются клыки.", "source_text": "Кузнец, орки"})
	_item("weapons", "spiked_shield", "Шипастый щит", A, {"slot": &"off_hand", "weapon_type": &"shield", "item_level": 6,
		"base_stats": {"armor": Vector2(18, 22), "attack": Vector2(4, 7)}, "visual_parts": ["Knight:Spike_Shield"],
		"icon": &"shield", "base_price": 120, "description": "Лучшая защита — нападение.", "source_text": "Редкие монстры"})
	_item("weapons", "grimoire", "Гримуар стихий", A, {"slot": &"off_hand", "weapon_type": &"tome", "item_level": 2,
		"base_stats": {"spell_power": Vector2(5, 8), "max_mp": Vector2(15, 25)}, "visual_parts": ["Mage:Spellbook"], "icon": &"tome", "base_price": 45,
		"description": "Книга заклинаний в кожаном переплёте.", "source_text": "Торговцы, скелеты-колдуны"})

	# ---------------- armour
	var plate := Color(0.78, 0.82, 0.9)
	_item("armor", "knight_helmet", "Шлем рыцаря", A, {"slot": &"helmet", "item_level": 1, "base_stats": {"armor": Vector2(8, 11), "max_hp": Vector2(10, 20)},
		"visual_parts": ["Knight:Knight_Helmet"], "icon": &"helmet", "base_price": 25, "description": "Закрытый шлем с плюмажем.", "source_text": "Торговцы, монстры"})
	_item("armor", "wizard_hat", "Шляпа волшебника", A, {"slot": &"helmet", "item_level": 1, "base_stats": {"armor": Vector2(3, 5), "intellect": Vector2(2, 3), "max_mp": Vector2(10, 15)},
		"visual_parts": ["Mage:Mage_Hat"], "icon": &"hat", "base_price": 25, "description": "Остроконечная шляпа с широкими полями.", "source_text": "Торговцы, монстры"})
	_item("armor", "bear_hood", "Медвежья шапка", A, {"slot": &"helmet", "item_level": 2, "base_stats": {"armor": Vector2(6, 9), "strength": Vector2(2, 3), "vitality": Vector2(1, 2)},
		"visual_parts": ["Barbarian:Barbarian_Hat"], "icon": &"hood", "base_price": 30, "description": "Тёплая шапка из шкуры бурого медведя.", "source_text": "Монстры"})
	_item("armor", "ranger_hood", "Капюшон следопыта", A, {"slot": &"helmet", "item_level": 2, "base_stats": {"armor": Vector2(4, 6), "agility": Vector2(2, 3), "dodge": Vector2(0.01, 0.02)},
		"visual_parts": ["Rogue_Hooded:Rogue_Head_Hooded"], "icon": &"hood", "base_price": 30, "description": "Глубокий капюшон скрывает лицо в тени.", "source_text": "Монстры"})
	_item("armor", "plate_chest", "Латный нагрудник", A, {"slot": &"chest", "item_level": 1, "base_stats": {"armor": Vector2(16, 20), "max_hp": Vector2(20, 30)},
		"visual_parts": ["Knight:Knight_Body"], "tint": plate, "tint_strength": 0.25, "icon": &"chest", "base_price": 35, "description": "Кираса из полированной стали.", "source_text": "Торговцы, монстры"})
	_item("armor", "leather_jerkin", "Кожаная куртка", A, {"slot": &"chest", "item_level": 1, "base_stats": {"armor": Vector2(9, 12), "agility": Vector2(1, 3)},
		"visual_parts": ["Rogue:Rogue_Body"], "tint": Color(0.55, 0.36, 0.22), "tint_strength": 0.4, "icon": &"chest", "base_price": 28, "description": "Мягкая куртка с ремнями — не стесняет движений.", "source_text": "Торговцы, монстры"})
	_item("armor", "sorcerer_robe", "Мантия чародея", A, {"slot": &"chest", "item_level": 1, "base_stats": {"armor": Vector2(5, 7), "intellect": Vector2(2, 3), "max_mp": Vector2(15, 25)},
		"visual_parts": ["Mage:Mage_Body"], "icon": &"robe", "base_price": 28, "description": "Расшитая звёздами мантия.", "source_text": "Торговцы, монстры"})
	_item("armor", "fur_armor", "Меховой доспех", A, {"slot": &"chest", "item_level": 2, "base_stats": {"armor": Vector2(12, 15), "strength": Vector2(2, 3), "max_hp": Vector2(15, 25)},
		"visual_parts": ["Barbarian:Barbarian_Body"], "icon": &"chest", "base_price": 32, "description": "Кожаный доспех, подбитый волчьим мехом.", "source_text": "Монстры"})
	_item("armor", "plate_gauntlets", "Латные рукавицы", A, {"slot": &"gloves", "item_level": 2, "base_stats": {"armor": Vector2(6, 8), "attack": Vector2(1, 3)},
		"visual_parts": ["Knight:Knight_ArmLeft", "Knight:Knight_ArmRight"], "tint": plate, "tint_strength": 0.25, "icon": &"gloves", "base_price": 22, "description": "Стальные рукавицы с наручами.", "source_text": "Монстры"})
	_item("armor", "leather_bracers", "Кожаные наручи", A, {"slot": &"gloves", "item_level": 1, "base_stats": {"armor": Vector2(3, 5), "agility": Vector2(1, 2), "attack_speed": Vector2(0.01, 0.03)},
		"visual_parts": ["Rogue:Rogue_ArmLeft", "Rogue:Rogue_ArmRight"], "icon": &"gloves", "base_price": 18, "description": "Наручи лучника с защитой запястья.", "source_text": "Монстры"})
	_item("armor", "fur_bracers", "Меховые наручи", A, {"slot": &"gloves", "item_level": 3, "base_stats": {"armor": Vector2(5, 7), "strength": Vector2(1, 3)},
		"visual_parts": ["Barbarian:Barbarian_ArmLeft", "Barbarian:Barbarian_ArmRight"], "icon": &"gloves", "base_price": 22, "description": "Тёплые и прочные наручи северян.", "source_text": "Монстры"})
	_item("armor", "plate_greaves", "Латные поножи", A, {"slot": &"legs", "item_level": 2, "base_stats": {"armor": Vector2(10, 13), "max_hp": Vector2(10, 20)},
		"visual_parts": ["Knight:Knight_LegLeft", "Knight:Knight_LegRight"], "tint": plate, "tint_strength": 0.25, "icon": &"legs", "base_price": 26, "description": "Поножи с наколенниками.", "source_text": "Монстры"})
	_item("armor", "tracker_pants", "Штаны следопыта", A, {"slot": &"legs", "item_level": 1, "base_stats": {"armor": Vector2(5, 7), "move_speed": Vector2(0.02, 0.04)},
		"visual_parts": ["Rogue:Rogue_LegLeft", "Rogue:Rogue_LegRight"], "icon": &"legs", "base_price": 20, "description": "Штаны с множеством карманов и мягкими сапогами.", "source_text": "Монстры"})
	_item("armor", "mystic_leggings", "Одеяния мистика", A, {"slot": &"legs", "item_level": 2, "base_stats": {"armor": Vector2(4, 6), "intellect": Vector2(1, 3), "mp_regen": Vector2(0.5, 1.0)},
		"visual_parts": ["Mage:Mage_LegLeft", "Mage:Mage_LegRight"], "icon": &"legs", "base_price": 20, "description": "Длинные одеяния до пят.", "source_text": "Монстры"})
	_item("armor", "travel_boots", "Походные сапоги", A, {"slot": &"boots", "item_level": 1, "base_stats": {"armor": Vector2(3, 5), "move_speed": Vector2(0.03, 0.05)},
		"extra_visual": &"boot_cuffs", "tint": Color(0.5, 0.33, 0.2), "tint_strength": 1.0, "icon": &"boots", "base_price": 15, "description": "Разношенные, удобные, проверенные дорогой.", "source_text": "Торговцы, монстры"})
	_item("armor", "iron_boots", "Железные сапоги", A, {"slot": &"boots", "item_level": 3, "base_stats": {"armor": Vector2(7, 9), "max_hp": Vector2(10, 15)},
		"extra_visual": &"boot_cuffs", "tint": plate, "tint_strength": 1.0, "icon": &"boots", "base_price": 24, "description": "Тяжёлые сапоги с железными оковками.", "source_text": "Монстры"})
	_item("armor", "knight_cloak", "Плащ рыцаря", A, {"slot": &"shoulders", "item_level": 1, "base_stats": {"armor": Vector2(4, 6), "vitality": Vector2(1, 3)},
		"visual_parts": ["Knight:Knight_Cape"], "extra_visual": &"pauldrons", "tint": plate, "icon": &"cape", "base_price": 22,
		"description": "Алый плащ с латными наплечниками.", "source_text": "Монстры"})
	_item("armor", "wanderer_cape", "Плащ странника", A, {"slot": &"shoulders", "item_level": 1, "base_stats": {"armor": Vector2(2, 4), "agility": Vector2(1, 3), "dodge": Vector2(0.01, 0.02)},
		"visual_parts": ["Rogue:Rogue_Cape"], "icon": &"cape", "base_price": 18, "description": "Короткий зелёный плащ с капюшоном за спиной.", "source_text": "Монстры"})
	_item("armor", "arcane_mantle", "Мантия-наплечье чародея", A, {"slot": &"shoulders", "item_level": 2, "base_stats": {"armor": Vector2(2, 3), "intellect": Vector2(2, 3), "max_mp": Vector2(10, 15)},
		"visual_parts": ["Mage:Mage_Cape"], "icon": &"cape", "base_price": 20, "description": "Длинная мантия с вышитыми рунами.", "source_text": "Монстры"})
	_item("armor", "fur_mantle", "Меховая накидка", A, {"slot": &"shoulders", "item_level": 2, "base_stats": {"armor": Vector2(4, 6), "strength": Vector2(1, 3)},
		"visual_parts": ["Barbarian:Barbarian_Cape"], "icon": &"cape", "base_price": 20, "description": "Накидка из целой волчьей шкуры.", "source_text": "Монстры"})
	# ---------------- sets
	var dragon := Color(0.95, 0.3, 0.12)
	_item("armor", "dragonslayer_helm", "Шлем Драконоборца", A, {"slot": &"helmet", "item_level": 7, "min_rarity": 3, "set_id": &"dragonslayer",
		"base_stats": {"armor": Vector2(18, 22), "max_hp": Vector2(40, 55), "fire_res": Vector2(0.05, 0.08)}, "visual_parts": ["Knight:Knight_Helmet"],
		"tint": dragon, "tint_strength": 0.55, "icon": &"helmet", "base_price": 300, "description": "Часть легендарного комплекта. Опалён драконьим огнём.", "source_text": "Дракон-Властелин"})
	_item("armor", "dragonslayer_chest", "Кираса Драконоборца", A, {"slot": &"chest", "item_level": 7, "min_rarity": 3, "set_id": &"dragonslayer",
		"base_stats": {"armor": Vector2(30, 36), "max_hp": Vector2(60, 80), "strength": Vector2(4, 6)}, "visual_parts": ["Knight:Knight_Body"],
		"tint": dragon, "tint_strength": 0.55, "icon": &"chest", "base_price": 400, "description": "Часть легендарного комплекта.", "source_text": "Дракон-Властелин"})
	_item("armor", "dragonslayer_gauntlets", "Рукавицы Драконоборца", A, {"slot": &"gloves", "item_level": 7, "min_rarity": 3, "set_id": &"dragonslayer",
		"base_stats": {"armor": Vector2(12, 15), "attack": Vector2(6, 9), "spell_power": Vector2(6, 9)}, "visual_parts": ["Knight:Knight_ArmLeft", "Knight:Knight_ArmRight"],
		"tint": dragon, "tint_strength": 0.55, "icon": &"gloves", "base_price": 300, "description": "Часть легендарного комплекта.", "source_text": "Дракон-Властелин"})
	_item("armor", "dragonslayer_greaves", "Поножи Драконоборца", A, {"slot": &"legs", "item_level": 7, "min_rarity": 3, "set_id": &"dragonslayer",
		"base_stats": {"armor": Vector2(18, 22), "max_hp": Vector2(30, 45), "move_speed": Vector2(0.03, 0.05)}, "visual_parts": ["Knight:Knight_LegLeft", "Knight:Knight_LegRight"],
		"tint": dragon, "tint_strength": 0.55, "icon": &"legs", "base_price": 300, "description": "Часть легендарного комплекта.", "source_text": "Дракон-Властелин"})
	var meadow := Color(0.35, 0.8, 0.4)
	_item("armor", "warden_jerkin", "Куртка Стража Лугов", A, {"slot": &"chest", "item_level": 3, "min_rarity": 2, "set_id": &"meadow_warden",
		"base_stats": {"armor": Vector2(14, 18), "agility": Vector2(3, 5), "max_hp": Vector2(25, 35)}, "visual_parts": ["Rogue:Rogue_Body"],
		"tint": meadow, "tint_strength": 0.5, "icon": &"chest", "base_price": 120, "description": "Комплект стражей, хранящих покой Этерии.", "source_text": "Элитные монстры лугов"})
	_item("armor", "warden_pants", "Штаны Стража Лугов", A, {"slot": &"legs", "item_level": 3, "min_rarity": 2, "set_id": &"meadow_warden",
		"base_stats": {"armor": Vector2(8, 11), "move_speed": Vector2(0.03, 0.05)}, "visual_parts": ["Rogue:Rogue_LegLeft", "Rogue:Rogue_LegRight"],
		"tint": meadow, "tint_strength": 0.5, "icon": &"legs", "base_price": 100, "description": "Комплект стражей, хранящих покой Этерии.", "source_text": "Элитные монстры лугов"})
	_item("armor", "warden_cape", "Плащ Стража Лугов", A, {"slot": &"shoulders", "item_level": 3, "min_rarity": 2, "set_id": &"meadow_warden",
		"base_stats": {"armor": Vector2(5, 7), "hp_regen": Vector2(1, 2)}, "visual_parts": ["Rogue:Rogue_Cape"], "extra_visual": &"pauldrons",
		"tint": meadow, "tint_strength": 0.5, "icon": &"cape", "base_price": 100, "description": "Комплект стражей, хранящих покой Этерии.", "source_text": "Элитные монстры лугов"})
	var bone := Color(0.85, 0.82, 0.7)
	_item("armor", "bonelord_mantle", "Наплечье Костяного Владыки", A, {"slot": &"shoulders", "item_level": 5, "min_rarity": 2, "set_id": &"bone_lord",
		"base_stats": {"armor": Vector2(8, 10), "crit_chance": Vector2(0.01, 0.02)}, "visual_parts": ["Barbarian:Barbarian_Cape"], "extra_visual": &"pauldrons",
		"tint": bone, "tint_strength": 0.6, "icon": &"cape", "base_price": 130, "description": "Сшито из истлевших знамён склепа.", "source_text": "Склеп, скелеты"})
	_item("armor", "bonelord_bracers", "Наручи Костяного Владыки", A, {"slot": &"gloves", "item_level": 5, "min_rarity": 2, "set_id": &"bone_lord",
		"base_stats": {"armor": Vector2(7, 9), "attack": Vector2(3, 5)}, "visual_parts": ["Barbarian:Barbarian_ArmLeft", "Barbarian:Barbarian_ArmRight"],
		"tint": bone, "tint_strength": 0.6, "icon": &"gloves", "base_price": 120, "description": "Холодны на ощупь даже в зной.", "source_text": "Склеп, скелеты"})
	# ---------------- accessories
	_item("armor", "meadow_amulet", "Амулет лугов", ACC, {"slot": &"necklace", "item_level": 1, "base_stats": {"max_hp": Vector2(20, 30), "hp_regen": Vector2(0.5, 1.0)},
		"extra_visual": &"amulet", "icon": &"amulet", "base_price": 40, "description": "Подвеска с засушенным клевером.", "source_text": "Монстры, сундуки"})
	_item("armor", "dragon_tooth", "Клык дракона", ACC, {"slot": &"necklace", "item_level": 7, "min_rarity": 3, "base_stats": {"attack": Vector2(10, 14), "spell_power": Vector2(10, 14), "crit_chance": Vector2(0.02, 0.04)},
		"extra_visual": &"amulet", "icon": &"amulet", "base_price": 350, "can_drop": false, "description": "Клык Дракона-Властелина на кожаном шнурке.", "source_text": "Дракон-Властелин"})
	_item("armor", "copper_ring", "Медное кольцо", ACC, {"slot": &"ring", "item_level": 1, "base_stats": {"attack": Vector2(2, 4), "spell_power": Vector2(2, 4)},
		"icon": &"ring", "base_price": 25, "description": "Простое кольцо с гравировкой.", "source_text": "Монстры"})
	_item("armor", "sage_ring", "Кольцо мудреца", ACC, {"slot": &"ring", "item_level": 3, "base_stats": {"intellect": Vector2(3, 5), "mp_regen": Vector2(0.5, 1.0), "cooldown_reduction": Vector2(0.02, 0.04)},
		"icon": &"ring", "base_price": 60, "description": "Сапфир внутри мерцает в такт мыслям.", "source_text": "Сундуки, скелеты-колдуны"})
	_item("armor", "brawler_ring", "Кольцо драчуна", ACC, {"slot": &"ring", "item_level": 3, "base_stats": {"strength": Vector2(3, 5), "crit_damage": Vector2(0.05, 0.1)},
		"icon": &"ring", "base_price": 60, "description": "Тяжёлое кольцо, которое удобно сжимать в кулаке.", "source_text": "Орки"})

	# ---------------- consumables
	_item("items", "potion_health_small", "Малое зелье здоровья", C, {"stack_max": 9999, "heal_amount": 0.35, "icon": &"potion_red", "base_price": 12,
		"model_path": "res://assets/models/dungeon/bottle_A_brown.glb", "description": "Восстанавливает 35% здоровья.", "source_text": "Алхимик, монстры"})
	_item("items", "potion_health", "Зелье здоровья", C, {"stack_max": 9999, "heal_amount": 0.6, "icon": &"potion_red", "base_price": 30, "item_level": 5,
		"model_path": "res://assets/models/dungeon/bottle_A_brown.glb", "description": "Восстанавливает 60% здоровья.", "source_text": "Алхимик"})
	_item("items", "potion_mana_small", "Малое зелье маны", C, {"stack_max": 9999, "mana_amount": 0.4, "icon": &"potion_blue", "base_price": 12,
		"model_path": "res://assets/models/dungeon/bottle_A_green.glb", "description": "Восстанавливает 40% маны.", "source_text": "Алхимик, монстры"})
	_item("items", "elixir_power", "Эликсир мощи", C, {"stack_max": 999, "icon": &"potion_gold", "base_price": 60, "min_rarity": 2,
		"model_path": "res://assets/models/dungeon/bottle_B_green.glb", "description": "На 60 секунд увеличивает силу атаки и магии на 20.", "source_text": "Алхимик"})
	# ---------------- materials
	_item("items", "slime_gel", "Изумрудная слизь", M, {"stack_max": 9999, "icon": &"gel", "base_price": 3, "description": "Липкая и светится в темноте. Нужна алхимикам.", "source_text": "Слизни"})
	_item("items", "wolf_pelt", "Волчья шкура", M, {"stack_max": 9999, "icon": &"tusk", "base_price": 7, "tint": Color(0.6, 0.6, 0.62), "description": "Тёплый густой мех. Охотно берут торговцы и кожевники.", "source_text": "Волки"})
	_item("items", "bandit_badge", "Знак разбойника", M, {"stack_max": 9999, "icon": &"tusk", "base_price": 10, "tint": Color(0.85, 0.3, 0.25), "description": "Медная бляха лесной шайки. Стража платит за каждую.", "source_text": "Разбойники"})
	_item("items", "orc_tusk", "Клык орка", M, {"stack_max": 9999, "icon": &"tusk", "base_price": 6, "description": "Крепче железа. Ценится кузнецами.", "source_text": "Орки"})
	_item("items", "bone_dust", "Костяная пыль", M, {"stack_max": 9999, "icon": &"dust", "base_price": 5, "description": "Остатки древней магии некромантов.", "source_text": "Скелеты"})
	_item("items", "iron_ore", "Железная руда", M, {"stack_max": 9999, "icon": &"ore", "base_price": 4, "description": "Основной материал для улучшения снаряжения.", "source_text": "Разбор предметов, монстры"})
	_item("items", "arcane_essence", "Магическая эссенция", M, {"stack_max": 9999, "icon": &"essence", "base_price": 10, "min_rarity": 2, "description": "Выделяется при разборе редких предметов.", "source_text": "Разбор предметов"})
	_item("items", "dragon_scale", "Драконья чешуя", M, {"stack_max": 9999, "icon": &"scale", "base_price": 50, "min_rarity": 4, "description": "Пылающая чешуя Дракона-Властелина.", "source_text": "Дракон-Властелин"})
	_item("items", "meadow_herb", "Луговой зверобой", M, {"stack_max": 9999, "icon": &"herb", "base_price": 2, "description": "Целебная трава. Растёт на солнечных полянах.", "source_text": "Сбор на лугах"})
	_item("items", "crypt_key", "Ключ от склепа", Q, {"stack_max": 1, "icon": &"key", "base_price": 0, "model_path": "res://assets/models/dungeon/key.glb",
		"description": "Тяжёлый бронзовый ключ.", "source_text": "Задание"})


# =================================================================== monsters
func _monster(id: String, f: Dictionary) -> void:
	var m := MonsterData.new()
	m.id = StringName(id)
	for k in f:
		var v: Variant = f[k]
		if k == "attacks":
			var arr: Array[Dictionary] = []
			for a: Dictionary in v:
				arr.append(a)
			v = arr
		elif k == "anims" or k == "resistances":
			v = sd(v)
		elif k == "hide_meshes":
			v = PackedStringArray(v)
		m.set(k, v)
	save(m, R + "monsters/" + id + ".tres")


func _monsters() -> void:
	var blob_anims := {"idle": "Idle", "walk": "Walk", "run": "Walk", "hit": "HitRecieve", "death": "Death", "taunt": "Yes", "spawn": "Jump"}
	_monster("emerald_slime", {"display_name": "Изумрудный слизень", "family": &"slime", "model_path": "res://assets/models/monsters/GreenBlob.glb", "model_scale": 0.85,
		"anims": blob_anims, "base_hp": 45.0, "hp_per_level": 16.0, "base_damage": 6.0, "damage_per_level": 1.8, "armor": 2.0, "move_speed": 1.6, "run_speed": 3.6,
		"aggro_range": 9.0, "collision_radius": 0.6, "collision_height": 1.3, "xp": 14, "gold": Vector2i(1, 4), "loot_table": &"slime", "hit_sound": &"hit_slime",
		"resistances": {"poison": 0.5, "fire": -0.25}, "health_bar_height": 1.8,
		"attacks": [
			{"name": "Укус", "anim": "Bite_Front", "mult": 1.0, "range": 1.7, "radius": 1.4, "windup": 0.45, "cooldown": 1.6, "kind": "melee"},
			{"name": "Прыжок-шлепок", "anim": "Jump", "mult": 1.6, "range": 5.0, "radius": 2.4, "windup": 0.7, "cooldown": 6.0, "kind": "leap", "telegraph": true},
		]})
	_monster("berry_slime", {"display_name": "Ягодный слизень", "family": &"slime", "model_path": "res://assets/models/monsters/PinkBlob.glb", "model_scale": 0.95,
		"anims": blob_anims, "base_hp": 60.0, "hp_per_level": 19.0, "base_damage": 7.0, "damage_per_level": 2.0, "armor": 3.0, "move_speed": 1.8, "run_speed": 4.0,
		"aggro_range": 10.0, "collision_radius": 0.65, "collision_height": 1.4, "xp": 18, "gold": Vector2i(2, 5), "loot_table": &"slime", "hit_sound": &"hit_slime",
		"resistances": {"poison": 0.5}, "health_bar_height": 1.9,
		"attacks": [
			{"name": "Укус", "anim": "Bite_Front", "mult": 1.0, "range": 1.8, "radius": 1.5, "windup": 0.4, "cooldown": 1.5, "kind": "melee"},
			{"name": "Липкий плевок", "anim": "No", "mult": 0.9, "range": 9.0, "radius": 1.6, "windup": 0.6, "cooldown": 4.0, "kind": "projectile", "speed": 12.0, "status": "slow", "color": Color(1, 0.4, 0.7)},
		]})
	_monster("spiky_slime", {"display_name": "Шипастый слизень", "family": &"slime", "model_path": "res://assets/models/monsters/GreenSpikyBlob.glb", "model_scale": 1.1,
		"anims": blob_anims, "base_hp": 90.0, "hp_per_level": 24.0, "base_damage": 9.0, "damage_per_level": 2.4, "armor": 8.0, "move_speed": 1.8, "run_speed": 4.2,
		"aggro_range": 11.0, "collision_radius": 0.75, "collision_height": 1.6, "xp": 30, "gold": Vector2i(3, 8), "loot_table": &"slime_elite", "hit_sound": &"hit_slime",
		"damage_type": &"poison", "resistances": {"poison": 0.8}, "health_bar_height": 2.2,
		"attacks": [
			{"name": "Ядовитый укус", "anim": "Bite_Front", "mult": 1.0, "range": 1.9, "radius": 1.6, "windup": 0.4, "cooldown": 1.5, "kind": "melee", "status": "poison"},
			{"name": "Шипастый взрыв", "anim": "Yes", "mult": 1.5, "range": 3.0, "radius": 3.6, "windup": 0.9, "cooldown": 7.0, "kind": "aoe", "telegraph": true, "status": "poison"},
		]})
	var orc_anims := {"idle": "Idle", "walk": "Walk", "run": "Run", "hit": "HitReact", "death": "Death", "taunt": "Wave", "spawn": "Yes"}
	_monster("orc_raider", {"display_name": "Орк-налётчик", "family": &"orc", "model_path": "res://assets/models/monsters/Orc.glb", "model_scale": 0.7,
		"anims": orc_anims, "base_hp": 85.0, "hp_per_level": 24.0, "base_damage": 10.0, "damage_per_level": 2.6, "armor": 10.0, "move_speed": 2.0, "run_speed": 5.0,
		"aggro_range": 12.0, "collision_radius": 0.6, "collision_height": 2.0, "xp": 26, "gold": Vector2i(3, 9), "loot_table": &"orc", "hit_sound": &"hit_flesh",
		"health_bar_height": 2.7,
		"attacks": [
			{"name": "Удар кулаком", "anim": "Punch", "mult": 0.9, "range": 2.0, "radius": 1.6, "windup": 0.35, "cooldown": 1.4, "kind": "melee"},
			{"name": "Удар дубиной", "anim": "Weapon", "mult": 1.8, "range": 2.6, "radius": 2.4, "windup": 0.8, "cooldown": 4.5, "kind": "melee", "telegraph": true, "status": "stun"},
			{"name": "Боевой клич", "anim": "Wave", "mult": 0.0, "range": 12.0, "radius": 10.0, "windup": 0.6, "cooldown": 15.0, "kind": "buff"},
		]})
	_monster("orc_warlord", {"display_name": "Орк-вожак", "family": &"orc", "model_path": "res://assets/models/monsters/Orc_Skull.glb", "model_scale": 0.9,
		"anims": orc_anims, "base_hp": 160.0, "hp_per_level": 40.0, "base_damage": 14.0, "damage_per_level": 3.2, "armor": 18.0, "move_speed": 2.1, "run_speed": 5.2,
		"aggro_range": 13.0, "collision_radius": 0.75, "collision_height": 2.5, "xp": 60, "gold": Vector2i(10, 25), "loot_table": &"orc_elite", "hit_sound": &"hit_flesh",
		"health_bar_height": 3.4,
		"attacks": [
			{"name": "Сокрушительный удар", "anim": "Weapon", "mult": 1.6, "range": 2.8, "radius": 2.6, "windup": 0.7, "cooldown": 2.6, "kind": "melee", "telegraph": true},
			{"name": "Прыжок вожака", "anim": "Jump", "mult": 2.0, "range": 9.0, "radius": 3.5, "windup": 0.8, "cooldown": 8.0, "kind": "leap", "telegraph": true, "status": "stun"},
			{"name": "Удар кулаком", "anim": "Punch", "mult": 1.0, "range": 2.2, "radius": 1.8, "windup": 0.3, "cooldown": 1.3, "kind": "melee"},
		]})
	var skel_anims := {"idle": "Idle_Combat", "walk": "Walking_D_Skeletons", "run": "Running_C", "hit": "Hit_A", "death": "Death_C_Skeletons", "taunt": "Taunt", "spawn": "Skeletons_Awaken_Floor"}
	_monster("skeleton_warrior", {"display_name": "Скелет-воин", "family": &"skeleton", "model_path": "res://assets/models/characters/Skeleton_Warrior.glb", "model_scale": 0.85,
		"uses_rig_library": true, "weapon_model": "res://assets/models/weapons/Skeleton_Blade.glb", "offhand_model": "res://assets/models/weapons/Skeleton_Shield_Small_A.glb",
		"anims": skel_anims, "base_hp": 70.0, "hp_per_level": 21.0, "base_damage": 9.0, "damage_per_level": 2.4, "armor": 12.0, "move_speed": 1.7, "run_speed": 4.4,
		"aggro_range": 11.0, "collision_radius": 0.5, "collision_height": 1.9, "xp": 22, "gold": Vector2i(2, 7), "loot_table": &"skeleton", "hit_sound": &"hit_bone",
		"resistances": {"poison": 0.9, "ice": 0.3, "holy": -0.5, "fire": -0.2}, "health_bar_height": 2.4,
		"attacks": [
			{"name": "Рубящий удар", "anim": "1H_Melee_Attack_Chop", "mult": 1.0, "range": 2.0, "radius": 1.6, "windup": 0.45, "cooldown": 1.6, "kind": "melee"},
			{"name": "Выпад", "anim": "1H_Melee_Attack_Stab", "mult": 1.4, "range": 2.6, "radius": 1.4, "windup": 0.5, "cooldown": 3.5, "kind": "melee"},
			{"name": "Блок щитом", "anim": "Blocking", "mult": 0.0, "range": 3.0, "radius": 0.0, "windup": 0.1, "cooldown": 7.0, "kind": "block", "duration": 1.6},
		]})
	_monster("skeleton_mage", {"display_name": "Скелет-колдун", "family": &"skeleton", "model_path": "res://assets/models/characters/Skeleton_Mage.glb", "model_scale": 0.85,
		"uses_rig_library": true, "weapon_model": "res://assets/models/weapons/Skeleton_Staff.glb",
		"anims": skel_anims, "base_hp": 55.0, "hp_per_level": 16.0, "base_damage": 10.0, "damage_per_level": 2.6, "armor": 6.0, "move_speed": 1.6, "run_speed": 3.8,
		"aggro_range": 14.0, "collision_radius": 0.5, "collision_height": 1.9, "xp": 26, "gold": Vector2i(3, 8), "loot_table": &"skeleton", "hit_sound": &"hit_bone",
		"damage_type": &"arcane", "resistances": {"poison": 0.9, "holy": -0.5}, "health_bar_height": 2.4,
		"attacks": [
			{"name": "Теневой снаряд", "anim": "Spellcast_Shoot", "mult": 1.1, "range": 13.0, "radius": 1.2, "windup": 0.55, "cooldown": 2.4, "kind": "projectile", "speed": 14.0, "color": Color(0.6, 0.3, 1.0), "keep_distance": 7.0},
			{"name": "Костяной круг", "anim": "Spellcast_Summon", "mult": 1.5, "range": 10.0, "radius": 2.8, "windup": 1.2, "cooldown": 8.0, "kind": "aoe_target", "telegraph": true, "status": "slow"},
		]})
	# ---- forest & wilds (wolves, bandits, more undead)
	var wolf_anims := {"idle": "Idle", "walk": "Walking", "run": "Walking", "hit": "", "death": "", "taunt": "Idle", "spawn": "Idle"}
	_monster("wolf", {"display_name": "Серый волк", "family": &"wolf", "model_path": "res://assets/models/monsters/Wolf.glb", "model_scale": 0.42, "model_rotation_y": -90.0,
		"anims": wolf_anims, "base_hp": 55.0, "hp_per_level": 17.0, "base_damage": 8.0, "damage_per_level": 2.2, "armor": 4.0, "move_speed": 2.6, "run_speed": 6.2,
		"aggro_range": 13.0, "collision_radius": 0.55, "collision_height": 1.1, "xp": 20, "gold": Vector2i(1, 4), "loot_table": &"wolf", "hit_sound": &"hit_flesh",
		"resistances": {"ice": 0.3, "fire": -0.2}, "health_bar_height": 1.6,
		"attacks": [
			{"name": "Укус", "anim": "", "mult": 1.0, "range": 1.8, "radius": 1.4, "windup": 0.3, "cooldown": 1.2, "kind": "melee"},
			{"name": "Прыжок на жертву", "anim": "", "mult": 1.5, "range": 7.0, "radius": 2.0, "windup": 0.55, "cooldown": 6.0, "kind": "leap", "telegraph": true},
		]})
	_monster("alpha_wolf", {"display_name": "Вожак стаи", "family": &"wolf", "model_path": "res://assets/models/monsters/Wolf.glb", "model_scale": 0.6, "model_rotation_y": -90.0,
		"tint": Color(0.25, 0.22, 0.28), "tint_strength": 0.55,
		"anims": wolf_anims, "base_hp": 150.0, "hp_per_level": 38.0, "base_damage": 12.0, "damage_per_level": 3.0, "armor": 10.0, "move_speed": 2.8, "run_speed": 6.6,
		"aggro_range": 15.0, "collision_radius": 0.8, "collision_height": 1.5, "xp": 70, "gold": Vector2i(8, 20), "loot_table": &"wolf_alpha", "hit_sound": &"hit_flesh",
		"resistances": {"ice": 0.4}, "health_bar_height": 2.2,
		"attacks": [
			{"name": "Рвущий укус", "anim": "", "mult": 1.2, "range": 2.2, "radius": 1.8, "windup": 0.3, "cooldown": 1.2, "kind": "melee", "status": "slow"},
			{"name": "Бросок вожака", "anim": "", "mult": 1.9, "range": 9.0, "radius": 2.8, "windup": 0.6, "cooldown": 6.0, "kind": "leap", "telegraph": true, "status": "stun"},
			{"name": "Вой стаи", "anim": "", "mult": 0.0, "range": 14.0, "radius": 12.0, "windup": 0.8, "cooldown": 16.0, "kind": "buff"},
		]})
	var rig_anims := {"idle": "Idle_Combat", "walk": "Walking_A", "run": "Running_A", "hit": "Hit_A", "death": "Death_A", "taunt": "Cheer", "spawn": "Spawn_Ground"}
	_monster("bandit_rogue", {"display_name": "Лесной разбойник", "family": &"bandit", "model_path": "res://assets/models/characters/Rogue_Hooded.glb", "model_scale": 0.85,
		"uses_rig_library": true, "hide_meshes": ["1H_Crossbow", "2H_Crossbow", "Throwable"],
		"anims": rig_anims, "base_hp": 75.0, "hp_per_level": 20.0, "base_damage": 10.0, "damage_per_level": 2.6, "armor": 7.0, "move_speed": 2.0, "run_speed": 5.2,
		"aggro_range": 13.0, "collision_radius": 0.45, "collision_height": 1.8, "xp": 26, "gold": Vector2i(5, 14), "loot_table": &"bandit", "hit_sound": &"hit_flesh",
		"health_bar_height": 2.3,
		"attacks": [
			{"name": "Удар кинжалами", "anim": "Dualwield_Melee_Attack_Stab", "mult": 1.0, "range": 1.9, "radius": 1.5, "windup": 0.35, "cooldown": 1.3, "kind": "melee"},
			{"name": "Метательный нож", "anim": "Throw", "mult": 1.0, "range": 12.0, "radius": 1.0, "windup": 0.5, "cooldown": 4.0, "kind": "projectile", "speed": 18.0, "color": Color(0.85, 0.85, 0.9), "status": "poison"},
			{"name": "Подлый выпад", "anim": "1H_Melee_Attack_Stab", "mult": 1.6, "range": 6.0, "radius": 1.8, "windup": 0.45, "cooldown": 7.0, "kind": "leap"},
		]})
	_monster("bandit_brute", {"display_name": "Головорез", "family": &"bandit", "model_path": "res://assets/models/characters/Barbarian.glb", "model_scale": 0.95,
		"uses_rig_library": true, "hide_meshes": ["1H_Axe_Offhand", "Barbarian_Round_Shield", "2H_Axe", "Mug"],
		"anims": rig_anims, "base_hp": 120.0, "hp_per_level": 30.0, "base_damage": 13.0, "damage_per_level": 3.0, "armor": 14.0, "move_speed": 1.8, "run_speed": 4.6,
		"aggro_range": 12.0, "collision_radius": 0.55, "collision_height": 2.0, "xp": 36, "gold": Vector2i(6, 16), "loot_table": &"bandit", "hit_sound": &"hit_flesh",
		"health_bar_height": 2.6,
		"attacks": [
			{"name": "Удар топором", "anim": "1H_Melee_Attack_Chop", "mult": 1.1, "range": 2.2, "radius": 1.8, "windup": 0.45, "cooldown": 1.6, "kind": "melee"},
			{"name": "Вихрь", "anim": "2H_Melee_Attack_Spin", "mult": 1.6, "range": 3.0, "radius": 3.4, "windup": 0.8, "cooldown": 7.0, "kind": "aoe", "telegraph": true},
			{"name": "Рёв головореза", "anim": "Cheer", "mult": 0.0, "range": 12.0, "radius": 10.0, "windup": 0.6, "cooldown": 16.0, "kind": "buff"},
		]})
	_monster("bandit_chief", {"display_name": "Атаман Чёрный Клык", "family": &"bandit", "model_path": "res://assets/models/characters/Barbarian.glb", "model_scale": 1.15,
		"uses_rig_library": true, "hide_meshes": ["1H_Axe_Offhand", "1H_Axe", "Mug"], "tint": Color(0.3, 0.25, 0.3), "tint_strength": 0.3,
		"anims": rig_anims, "base_hp": 260.0, "hp_per_level": 55.0, "base_damage": 16.0, "damage_per_level": 3.4, "armor": 22.0, "move_speed": 2.0, "run_speed": 5.0,
		"aggro_range": 14.0, "collision_radius": 0.7, "collision_height": 2.4, "xp": 140, "gold": Vector2i(30, 60), "loot_table": &"bandit_chief", "hit_sound": &"hit_flesh",
		"health_bar_height": 3.0,
		"attacks": [
			{"name": "Удар секирой", "anim": "2H_Melee_Attack_Chop", "mult": 1.5, "range": 2.6, "radius": 2.4, "windup": 0.6, "cooldown": 2.2, "kind": "melee", "telegraph": true},
			{"name": "Вихрь атамана", "anim": "2H_Melee_Attack_Spinning", "mult": 1.8, "range": 3.5, "radius": 4.2, "windup": 0.9, "cooldown": 7.0, "kind": "aoe", "telegraph": true, "status": "poison"},
			{"name": "Прыжок с секирой", "anim": "1H_Melee_Attack_Jump_Chop", "mult": 2.0, "range": 9.0, "radius": 3.2, "windup": 0.8, "cooldown": 9.0, "kind": "leap", "telegraph": true, "status": "stun"},
		]})
	_monster("skeleton_rogue", {"display_name": "Скелет-лазутчик", "family": &"skeleton", "model_path": "res://assets/models/characters/Skeleton_Rogue.glb", "model_scale": 0.85,
		"uses_rig_library": true, "weapon_model": "res://assets/models/weapons/dagger.glb", "offhand_model": "res://assets/models/weapons/dagger.glb",
		"anims": skel_anims, "base_hp": 60.0, "hp_per_level": 18.0, "base_damage": 10.0, "damage_per_level": 2.6, "armor": 7.0, "move_speed": 2.2, "run_speed": 5.4,
		"aggro_range": 12.0, "collision_radius": 0.45, "collision_height": 1.9, "xp": 24, "gold": Vector2i(2, 7), "loot_table": &"skeleton", "hit_sound": &"hit_bone",
		"resistances": {"poison": 0.9, "holy": -0.5, "fire": -0.2}, "health_bar_height": 2.4,
		"attacks": [
			{"name": "Двойной удар", "anim": "Dualwield_Melee_Attack_Slice", "mult": 1.0, "range": 1.9, "radius": 1.5, "windup": 0.35, "cooldown": 1.2, "kind": "melee", "status": "poison"},
			{"name": "Теневой рывок", "anim": "Dualwield_Melee_Attack_Stab", "mult": 1.5, "range": 7.0, "radius": 1.8, "windup": 0.5, "cooldown": 6.0, "kind": "leap"},
		]})
	_monster("skeleton_minion", {"display_name": "Костяной прислужник", "family": &"skeleton", "model_path": "res://assets/models/characters/Skeleton_Minion.glb", "model_scale": 0.8,
		"uses_rig_library": true, "weapon_model": "res://assets/models/weapons/Skeleton_Axe.glb",
		"anims": skel_anims, "base_hp": 45.0, "hp_per_level": 14.0, "base_damage": 7.0, "damage_per_level": 2.0, "armor": 5.0, "move_speed": 1.9, "run_speed": 4.6,
		"aggro_range": 11.0, "collision_radius": 0.45, "collision_height": 1.8, "xp": 16, "gold": Vector2i(1, 5), "loot_table": &"skeleton", "hit_sound": &"hit_bone",
		"resistances": {"poison": 0.9, "holy": -0.5}, "health_bar_height": 2.3,
		"attacks": [
			{"name": "Удар топориком", "anim": "1H_Melee_Attack_Slice_Diagonal", "mult": 1.0, "range": 2.0, "radius": 1.6, "windup": 0.45, "cooldown": 1.5, "kind": "melee"},
		]})
	_monster("gloomwing", {"display_name": "Мрачнокрыл", "family": &"dragon", "model_path": "res://assets/models/monsters/Dragon.glb", "model_scale": 1.9,
		"is_boss": true, "tint": Color(0.35, 0.75, 0.4), "tint_strength": 0.35,
		"anims": {"idle": "Flying_Idle", "walk": "Flying_Idle", "run": "Fast_Flying", "hit": "HitReact", "death": "Death", "taunt": "Yes", "spawn": "Fast_Flying"},
		"base_hp": 2600.0, "hp_per_level": 320.0, "base_damage": 20.0, "damage_per_level": 3.6, "armor": 28.0, "move_speed": 2.8, "run_speed": 6.2,
		"aggro_range": 22.0, "leash_range": 60.0, "collision_radius": 1.6, "collision_height": 3.4, "xp": 1400, "gold": Vector2i(220, 360), "loot_table": &"gloomwing",
		"damage_type": &"poison", "resistances": {"poison": 0.75, "fire": -0.3}, "hit_sound": &"hit_heavy", "health_bar_height": 6.0,
		"attacks": [
			{"name": "Удар головой", "anim": "Headbutt", "mult": 1.3, "range": 4.5, "radius": 3.2, "windup": 0.65, "cooldown": 2.4, "kind": "melee", "phase": 1},
			{"name": "Удар когтями", "anim": "Punch", "mult": 1.1, "range": 4.0, "radius": 3.5, "windup": 0.5, "cooldown": 2.0, "kind": "melee", "phase": 1},
			{"name": "Ядовитое дыхание", "anim": "Headbutt", "mult": 0.45, "range": 12.0, "radius": 1.4, "windup": 1.0, "cooldown": 7.0, "kind": "breath", "status": "poison", "phase": 1, "count": 9, "color": Color(0.45, 1.0, 0.3)},
			{"name": "Ядовитый дождь", "anim": "Yes", "mult": 1.4, "range": 18.0, "radius": 3.0, "windup": 1.4, "cooldown": 9.0, "kind": "meteor", "status": "poison", "phase": 2, "count": 6, "telegraph": true, "color": Color(0.45, 1.0, 0.3)},
			{"name": "Призыв волков", "anim": "No", "mult": 0.0, "range": 25.0, "radius": 0.0, "windup": 1.0, "cooldown": 22.0, "kind": "summon", "summon": "wolf", "count": 3, "phase": 2},
			{"name": "Кольцо гнили", "anim": "Fast_Flying", "mult": 2.0, "range": 8.0, "radius": 8.0, "windup": 1.8, "cooldown": 12.0, "kind": "nova", "status": "poison", "phase": 3, "telegraph": true, "color": Color(0.45, 1.0, 0.3)},
		]})
	_monster("dragon_lord", {"display_name": "Дракон-Властелин", "family": &"dragon", "model_path": "res://assets/models/monsters/Dragon_Evolved.glb", "model_scale": 1.6,
		"is_boss": true, "anims": {"idle": "Flying_Idle", "walk": "Flying_Idle", "run": "Fast_Flying", "hit": "HitReact", "death": "Death", "taunt": "Yes", "spawn": "Fast_Flying"},
		"base_hp": 2400.0, "hp_per_level": 300.0, "base_damage": 18.0, "damage_per_level": 3.5, "armor": 25.0, "move_speed": 2.8, "run_speed": 6.0,
		"aggro_range": 22.0, "leash_range": 60.0, "collision_radius": 1.6, "collision_height": 3.4, "xp": 900, "gold": Vector2i(150, 250), "loot_table": &"dragon_lord",
		"damage_type": &"fire", "resistances": {"fire": 0.75, "ice": -0.3}, "hit_sound": &"hit_heavy", "health_bar_height": 6.0,
		"attacks": [
			{"name": "Удар головой", "anim": "Headbutt", "mult": 1.3, "range": 4.5, "radius": 3.2, "windup": 0.65, "cooldown": 2.4, "kind": "melee", "phase": 1},
			{"name": "Удар когтями", "anim": "Punch", "mult": 1.1, "range": 4.0, "radius": 3.5, "windup": 0.5, "cooldown": 2.0, "kind": "melee", "phase": 1},
			{"name": "Огненное дыхание", "anim": "Headbutt", "mult": 0.45, "range": 12.0, "radius": 1.4, "windup": 1.0, "cooldown": 7.0, "kind": "breath", "status": "burn", "phase": 1, "count": 9, "color": Color(1, 0.45, 0.1)},
			{"name": "Огненный дождь", "anim": "Yes", "mult": 1.4, "range": 18.0, "radius": 3.0, "windup": 1.4, "cooldown": 9.0, "kind": "meteor", "status": "burn", "phase": 2, "count": 6, "telegraph": true},
			{"name": "Призыв слизней", "anim": "No", "mult": 0.0, "range": 25.0, "radius": 0.0, "windup": 1.0, "cooldown": 22.0, "kind": "summon", "summon": "emerald_slime", "count": 3, "phase": 2},
			{"name": "Огненное кольцо", "anim": "Fast_Flying", "mult": 2.0, "range": 8.0, "radius": 8.0, "windup": 1.8, "cooldown": 12.0, "kind": "nova", "status": "burn", "phase": 3, "telegraph": true},
		]})


# =================================================================== loot
func _table(id: String, rolls: Vector2i, entries: Array, guaranteed: Array = [], extra: Dictionary = {}) -> void:
	var t := LootTable.new()
	t.id = StringName(id)
	t.rolls = rolls
	var e: Array[Dictionary] = []
	for x: Dictionary in entries:
		e.append(x)
	t.entries = e
	var g: Array[Dictionary] = []
	for x: Dictionary in guaranteed:
		g.append(x)
	t.guaranteed = g
	for k in extra:
		t.set(k, extra[k])
	save(t, R + "loot_tables/" + id + ".tres")


func _loot_tables() -> void:
	_table("slime", Vector2i(0, 2), [
		{"item": "slime_gel", "weight": 5.0, "min": 1, "max": 2}, {"item": "@equipment", "weight": 2.6}, {"item": "potion_health_small", "weight": 1.2},
		{"item": "potion_mana_small", "weight": 0.8}, {"item": "@nothing", "weight": 3.0}])
	_table("slime_elite", Vector2i(2, 3), [
		{"item": "slime_gel", "weight": 3.0, "min": 2, "max": 4}, {"item": "@equipment", "weight": 4.0}, {"item": "@set:meadow_warden", "weight": 1.2},
		{"item": "viper_fang", "weight": 0.6}, {"item": "potion_health_small", "weight": 1.0}], [], {"rarity_bonus": 0.4, "gold_mult": 1.5})
	_table("orc", Vector2i(1, 2), [
		{"item": "orc_tusk", "weight": 4.0, "min": 1, "max": 2}, {"item": "@equipment", "weight": 3.5}, {"item": "iron_ore", "weight": 1.5, "min": 1, "max": 2},
		{"item": "guardian_blade", "weight": 0.5}, {"item": "brawler_ring", "weight": 0.4}, {"item": "potion_health_small", "weight": 1.2}, {"item": "@nothing", "weight": 2.0}])
	_table("orc_elite", Vector2i(2, 4), [
		{"item": "orc_tusk", "weight": 3.0, "min": 2, "max": 4}, {"item": "@equipment", "weight": 4.0}, {"item": "ravager_axe", "weight": 1.0},
		{"item": "@set:meadow_warden", "weight": 1.0}, {"item": "bastion_shield", "weight": 0.8}], [{"item": "@equipment"}], {"rarity_bonus": 0.6, "gold_mult": 2.0, "min_rarity": 1})
	_table("skeleton", Vector2i(1, 2), [
		{"item": "bone_dust", "weight": 4.0, "min": 1, "max": 2}, {"item": "@equipment", "weight": 3.2}, {"item": "@set:bone_lord", "weight": 0.5},
		{"item": "grimoire", "weight": 0.4}, {"item": "sage_ring", "weight": 0.4}, {"item": "heavy_crossbow", "weight": 0.4}, {"item": "potion_mana_small", "weight": 1.0}, {"item": "@nothing", "weight": 2.0}])
	_table("wolf", Vector2i(0, 2), [
		{"item": "wolf_pelt", "weight": 5.0, "min": 1, "max": 2}, {"item": "@equipment", "weight": 2.8}, {"item": "potion_health_small", "weight": 1.0},
		{"item": "thorn_wand", "weight": 0.25}, {"item": "@nothing", "weight": 2.5}])
	_table("wolf_alpha", Vector2i(2, 3), [
		{"item": "wolf_pelt", "weight": 3.0, "min": 2, "max": 4}, {"item": "@equipment", "weight": 4.0}, {"item": "grove_totem", "weight": 0.8},
		{"item": "oak_staff", "weight": 0.6}, {"item": "warden_buckler", "weight": 0.6}], [{"item": "@equipment"}], {"rarity_bonus": 0.6, "gold_mult": 2.0, "min_rarity": 1})
	_table("bandit", Vector2i(1, 2), [
		{"item": "bandit_badge", "weight": 3.5, "min": 1, "max": 2}, {"item": "@equipment", "weight": 3.6}, {"item": "iron_ore", "weight": 1.0, "min": 1, "max": 2},
		{"item": "moon_wand", "weight": 0.3}, {"item": "potion_health_small", "weight": 1.4}, {"item": "potion_mana_small", "weight": 1.0}, {"item": "@nothing", "weight": 1.6}], [], {"gold_mult": 1.5})
	_table("bandit_chief", Vector2i(3, 4), [
		{"item": "bandit_badge", "weight": 2.0, "min": 3, "max": 5}, {"item": "@equipment", "weight": 4.0}, {"item": "storm_staff", "weight": 0.8},
		{"item": "@set:meadow_warden", "weight": 1.0}, {"item": "elixir_power", "weight": 0.8}], [{"item": "@equipment"}], {"rarity_bonus": 0.9, "gold_mult": 3.0, "min_rarity": 1})
	_table("gloomwing", Vector2i(3, 4), [
		{"item": "@equipment", "weight": 4.0}, {"item": "@set:dragonslayer", "weight": 2.0}, {"item": "dragon_scale", "weight": 2.0, "min": 1, "max": 3},
		{"item": "storm_staff", "weight": 1.0}, {"item": "elixir_power", "weight": 1.0}], [
		{"item": "@equipment"}, {"item": "@equipment"}, {"item": "dragon_scale", "min": 2, "max": 4}], {"rarity_bonus": 2.2, "gold_mult": 5.0, "min_rarity": 2})
	_table("chest_common", Vector2i(2, 3), [
		{"item": "@equipment", "weight": 4.0}, {"item": "potion_health_small", "weight": 2.0, "min": 1, "max": 2}, {"item": "iron_ore", "weight": 2.0, "min": 1, "max": 3},
		{"item": "meadow_amulet", "weight": 0.6}, {"item": "ember_wand", "weight": 0.4}, {"item": "sylvan_bow", "weight": 0.3}], [], {"rarity_bonus": 0.3, "gold_mult": 2.5})
	_table("chest_crypt", Vector2i(2, 4), [
		{"item": "@equipment", "weight": 4.0}, {"item": "@set:bone_lord", "weight": 2.0}, {"item": "bone_dust", "weight": 1.5, "min": 2, "max": 4},
		{"item": "spiked_shield", "weight": 0.6}, {"item": "elixir_power", "weight": 0.8}], [{"item": "@equipment"}], {"rarity_bonus": 0.7, "gold_mult": 3.0, "min_rarity": 1})
	_table("dragon_lord", Vector2i(3, 4), [
		{"item": "@set:dragonslayer", "weight": 3.0}, {"item": "@equipment", "weight": 3.0}, {"item": "dragon_scale", "weight": 2.0, "min": 1, "max": 3},
		{"item": "elixir_power", "weight": 1.0}], [
		{"item": "dragon_fury"}, {"item": "@set:dragonslayer"}, {"item": "dragon_tooth"}, {"item": "dragon_scale", "min": 2, "max": 3}], {"rarity_bonus": 2.0, "gold_mult": 5.0, "min_rarity": 2})


# =================================================================== quests
func _quest(id: String, f: Dictionary) -> void:
	var q := QuestData.new()
	q.id = StringName(id)
	for k in f:
		var v: Variant = f[k]
		if k in ["requires", "item_rewards"]:
			v = PackedStringArray(v)
		q.set(k, v)
	save(q, R + "quests/" + id + ".tres")


func _quests() -> void:
	_quest("q01_slimes", {"title": "Слизь на полях", "story": true, "kind": &"kill", "target": &"slime", "count": 6, "giver": &"elder", "min_level": 1,
		"description": "Изумрудные слизни расползлись по полям и портят урожай. Староста Мирон просит прогнать их.",
		"objective": "Уничтожить слизней", "xp_reward": 220, "gold_reward": 40, "item_rewards": ["travel_boots"], "reward_rarity": 1,
		"completion_text": "Вот это я понимаю — подмога! Держи сапоги, они тебе пригодятся в дороге."})
	_quest("q02_herbs", {"title": "Целебный зверобой", "kind": &"collect", "target": &"meadow_herb", "count": 5, "giver": &"alchemist", "min_level": 1,
		"description": "Алхимику Лире нужен свежий зверобой для зелий. Он растёт на солнечных полянах за деревней.",
		"objective": "Собрать зверобой", "xp_reward": 160, "gold_reward": 30, "item_rewards": ["potion_health_small", "potion_health_small", "potion_mana_small"], "reward_rarity": 0,
		"completion_text": "Чудесно! Из этого выйдут отличные зелья. Возьми несколько в дорогу."})
	_quest("q03_smith", {"title": "Знакомство с кузнецом", "kind": &"talk", "target": &"blacksmith", "count": 1, "giver": &"elder", "min_level": 1, "requires": ["q01_slimes"],
		"description": "Мирон советует заглянуть к кузнецу Горану — он умеет улучшать и разбирать снаряжение.",
		"objective": "Поговорить с кузнецом Гораном", "turn_in": &"blacksmith", "xp_reward": 80, "gold_reward": 20, "item_rewards": ["iron_ore", "iron_ore", "iron_ore"], "reward_rarity": 0,
		"completion_text": "Мирон прислал? Держи руду — с ней я улучшу твоё оружие."})
	_quest("q04_orcs", {"title": "Лагерь налётчиков", "story": true, "kind": &"kill", "target": &"orc", "count": 6, "giver": &"captain", "min_level": 2, "requires": ["q01_slimes"],
		"description": "На восточных холмах обосновались орки-налётчики. Капитан Борис просит разгромить их лагерь.",
		"objective": "Победить орков", "xp_reward": 450, "gold_reward": 90, "item_rewards": ["@equipment"], "reward_rarity": 2,
		"completion_text": "Отличная работа! Эти зелёные долго не сунутся к Дубраве."})
	_quest("q05_warlord", {"title": "Голова вожака", "kind": &"kill", "target": &"orc_warlord", "count": 1, "giver": &"captain", "min_level": 3, "requires": ["q04_orcs"],
		"description": "Орками командует вожак в черепе. Пока он жив, набеги не прекратятся.",
		"objective": "Победить Орка-вожака", "xp_reward": 400, "gold_reward": 120, "item_rewards": ["bastion_shield"], "reward_rarity": 2,
		"completion_text": "Вожак повержен! Вот щит из нашей оружейной."})
	_quest("q06_crypt", {"title": "Шёпот из склепа", "story": true, "kind": &"explore", "target": &"old_crypt", "count": 1, "giver": &"elder", "min_level": 3, "requires": ["q04_orcs"],
		"description": "По ночам у старого склепа видят огни. Найди склеп у северного леса.",
		"objective": "Найти старый склеп", "xp_reward": 200, "gold_reward": 40, "reward_rarity": 1,
		"completion_text": "Значит, мёртвые восстали… Это дело рук чего-то гораздо древнее."})
	_quest("q07_skeletons", {"title": "Беспокойные мертвецы", "story": true, "kind": &"kill", "target": &"skeleton", "count": 8, "giver": &"elder", "min_level": 3, "requires": ["q06_crypt"],
		"description": "Скелеты выходят из склепа. Упокой их, пока они не дошли до деревни.",
		"objective": "Упокоить скелетов", "xp_reward": 600, "gold_reward": 120, "item_rewards": ["@equipment"], "reward_rarity": 2,
		"completion_text": "Ты спас Дубраву. Но кости говорят о драконе, пробудившемся на руинах…"})
	_quest("q08_dragon", {"title": "Дракон-Властелин", "story": true, "kind": &"boss", "target": &"dragon_lord", "count": 1, "giver": &"elder", "min_level": 5, "requires": ["q07_skeletons", "q05_warlord"],
		"description": "Дракон-Властелин пробудился на древней арене к югу. Его пламя угрожает всей Этерии. Только ты можешь его остановить.",
		"objective": "Победить Дракона-Властелина", "xp_reward": 1500, "gold_reward": 500, "item_rewards": ["@equipment"], "reward_rarity": 3,
		"completion_text": "Легенды будут слагать о тебе, герой! Путь в Зачарованный лес теперь открыт."})
	# ---- meadow side quests for the new wilds
	_quest("q09_wolves", {"title": "Волчья напасть", "kind": &"kill", "target": &"wolf", "count": 8, "giver": &"captain", "min_level": 2, "requires": ["q01_slimes"],
		"description": "В северо-восточной чаще расплодились волки. Они режут скот и нападают на путников.",
		"objective": "Убить волков", "xp_reward": 380, "gold_reward": 80, "item_rewards": ["@equipment"], "reward_rarity": 1,
		"completion_text": "Ну и шкуры! Пастухи будут тебе благодарны."})
	_quest("q10_bandits", {"title": "Разбойники на тракте", "kind": &"kill", "target": &"bandit", "count": 8, "giver": &"captain", "min_level": 3, "requires": ["q04_orcs"],
		"description": "За рекой на юго-востоке обосновалась шайка Чёрного Клыка. Караваны боятся выходить из Дубравы.",
		"objective": "Разогнать разбойников", "xp_reward": 520, "gold_reward": 120, "item_rewards": ["@equipment"], "reward_rarity": 2,
		"completion_text": "Тракт снова свободен! Держи награду от торговой гильдии."})
	_quest("q11_chief", {"title": "Атаман Чёрный Клык", "kind": &"kill", "target": &"bandit_chief", "count": 1, "giver": &"captain", "min_level": 4, "requires": ["q10_bandits"],
		"description": "Пока атаман жив, шайка соберётся снова. Найди его в разбойничьем лагере.",
		"objective": "Победить атамана", "xp_reward": 600, "gold_reward": 180, "item_rewards": ["@equipment"], "reward_rarity": 3,
		"completion_text": "Чёрный Клык повержен! Вся Дубрава говорит о тебе."})
	# ---- Зачарованный лес
	_quest("q12_forest_wolves", {"title": "Стая Сумрачной чащи", "kind": &"kill", "target": &"wolf", "count": 12, "giver": &"ranger", "min_level": 5,
		"description": "Лесничая Велена просит проредить волчьи стаи у лагеря — звери совсем осмелели.",
		"objective": "Убить волков в лесу", "xp_reward": 900, "gold_reward": 160, "item_rewards": ["@equipment"], "reward_rarity": 2,
		"completion_text": "Теперь можно спокойно ходить за водой. Спасибо, странник."})
	_quest("q13_ruins", {"title": "Мертвецы эльфийских руин", "kind": &"kill", "target": &"skeleton", "count": 12, "giver": &"ranger", "min_level": 6, "requires": ["q12_forest_wolves"],
		"description": "В древних руинах эльфов бродит нежить. Кто-то тревожит сон мёртвых.",
		"objective": "Упокоить нежить руин", "xp_reward": 1200, "gold_reward": 220, "item_rewards": ["@equipment"], "reward_rarity": 2,
		"completion_text": "Нежить отступила… но с болот тянет ядом. Там гнездится Мрачнокрыл."})
	_quest("q14_gloomwing", {"title": "Мрачнокрыл", "kind": &"boss", "target": &"gloomwing", "count": 1, "giver": &"ranger", "min_level": 8, "requires": ["q13_ruins"],
		"description": "Ядовитый дракон Мрачнокрыл отравляет лес из своего логова на болотах. Останови его.",
		"objective": "Победить Мрачнокрыла", "xp_reward": 2500, "gold_reward": 700, "item_rewards": ["@equipment"], "reward_rarity": 3,
		"completion_text": "Лес вздохнул свободно. Ты — настоящая легенда Этерии!"})


# =================================================================== regions
func _regions() -> void:
	var data := [
		["emerald_meadows", "Изумрудные луга", 1, 6, Color(0.45, 0.85, 0.35), "Дракон-Властелин", "res://scenes/worlds/emerald_meadows.tscn", "Холмистые луга, ветряные мельницы и деревня Дубрава."],
		["enchanted_forest", "Зачарованный лес", 5, 12, Color(0.3, 0.6, 0.85), "Мрачнокрыл", "res://scenes/worlds/enchanted_forest.tscn", "Светящиеся грибы и древние руины эльфов."],
		["desert_sun", "Пустыня забытого солнца", 12, 25, Color(0.95, 0.75, 0.35), "Песчаный Колосс", "res://scenes/worlds/desert_sun.tscn", "Барханы, лагерь кочевников, гробница фараона и храм Песчаного Колосса. Оазис Кара-Су — лагерь с торговцами и кузнецом."],
		["ice_mountains", "Ледяные горы", 25, 38, Color(0.6, 0.85, 1), "Ледяной Великан", "res://scenes/worlds/ice_mountains.tscn", "Заснеженные перевалы, замёрзшее озеро, курганы ледяных мертвецов и трон Ледяного Великана."],
		["burning_hell", "Пылающий ад", 38, 50, Color(1, 0.35, 0.15), "Владыка Пепла", "res://scenes/worlds/burning_hell.tscn", "Пепельные пустоши, лавовые озёра, цитадель палачей и Пламенный трон Владыки Пепла."],
		["sky_kingdom", "Небесное королевство", 50, 60, Color(0.95, 0.9, 0.55), "Падший бог Этерии", "res://scenes/worlds/sky_kingdom.tscn", "Парящие острова над облаками: грозовые утёсы, золотые руины, бастион стражей и Звёздный храм Падшего бога."],
		["chaos_abyss", "Бездна Хаоса", 60, 70, Color(0.7, 0.35, 1), "Пожиратель Миров", "res://scenes/worlds/chaos_abyss.tscn", "Разорванный мир под чёрным небом: пустоши пустоты, ядовитые озёра, крепость рыцарей и Сердце Бездны, где пробуждается Пожиратель Миров."],
	]
	var i := 0
	for r: Array in data:
		var rd := RegionData.new()
		rd.id = StringName(r[0])
		rd.display_name = r[1]
		rd.min_level = r[2]
		rd.max_level = r[3]
		rd.color = r[4]
		rd.boss_name = r[5]
		rd.scene_path = r[6]
		rd.description = r[7]
		rd.order = i
		i += 1
		save(rd, R + "regions/" + String(r[0]) + ".tres")
