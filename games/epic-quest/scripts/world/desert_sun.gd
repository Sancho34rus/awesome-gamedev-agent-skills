extends WildRegion
## Region 3 — «Пустыня забытого солнца» (levels 12–25). Golden dunes around the
## oasis of Kara-Su: jackal dunes, a nomad camp, the caravan graveyard in the
## middle, the pharaoh's tomb with mummies and tomb priests, the sun obelisks
## and, far to the north, the Temple of the Colossus where the Sand Colossus
## waits.

const CAMP := Vector2(0, 70)


func _init() -> void:
	region_id = &"desert_sun"
	music = &"music_meadow"


func _region_config() -> Dictionary:
	return {
		"size": 320.0, "seed": 31337, "glitter": 0.9, "hill": 7.5, "border_height": 30.0,
		"water": true, "water_level": -0.9,
		"extra_flats": [{"pos": Vector2(33, 66), "radius": 7.0, "height": -1.9, "blend": 4.0}],
		"colors": {
			"grass_a": Color(0.80, 0.64, 0.38), "grass_b": Color(0.90, 0.76, 0.48), "dry_col": Color(0.82, 0.64, 0.36),
			"path_col": Color(0.64, 0.48, 0.30), "rock_col": Color(0.62, 0.50, 0.38), "sand_col": Color(0.94, 0.83, 0.58),
			"flower_col": Color(0.96, 0.80, 0.50),
		},
		"map_colors": {"low": Color(0.84, 0.68, 0.42), "high": Color(0.93, 0.80, 0.52), "flower": Color(0.9, 0.75, 0.45),
			"sand": Color(0.95, 0.85, 0.6), "rock": Color(0.62, 0.5, 0.38), "path": Color(0.6, 0.45, 0.3),
			"water": Color(0.2, 0.6, 0.62), "deep": Color(0.1, 0.4, 0.48)},
		"water_colors": {"deep_color": Color(0.05, 0.36, 0.40, 1.0), "shallow_color": Color(0.25, 0.70, 0.66, 1.0)},
		"env": {"fog": Color(0.96, 0.84, 0.62), "fog_density": 0.004, "ambient": Color(1.0, 0.9, 0.76), "ambient_energy": 0.9,
			"sun": Color(1.0, 0.9, 0.72), "sun_energy": 1.55, "sun_rot": Vector3(-56, -20, 0), "sunset": 0.28, "clouds": 0.12,
			"saturation": 1.08, "contrast": 1.06, "vol_fog": Color(1.0, 0.9, 0.7), "vol_fog_density": 0.006},
		"glow": Color(1.0, 0.8, 0.4),
		"camp": {"pos": CAMP, "name": "Оазис Кара-Су", "sub": "торговец, кузнец, жрица, склад", "accent": Color(1.0, 0.82, 0.45), "xp": 80},
		"npcs": [
			[&"desert_elder", "Старейшина Хасан", "Хранитель оазиса", &"mage",
				{"gender": "male", "hair_style": 2, "hair_color": "e8e2d4", "skin_color": "b07a52", "eye_color": "3a2a1a", "body": "athletic"},
				Vector2(-7, -6), 49.0, [], "Пески помнят всё, путник. И гробницы фараонов снова не спят."],
			[&"desert_trader", "Купец Рашид", "Снаряжение", &"assassin",
				{"gender": "male", "hair_style": 1, "hair_color": "1f1a17", "skin_color": "b07a52", "body": "athletic"},
				Vector2(8, 4), -117.0, ["shop_gear"], "Шёлк, сталь, амулеты — всё, что пережило караванные тропы."],
			[&"desert_smith", "Кузнец Тимур", "Кузница оазиса", &"berserker",
				{"gender": "male", "hair_style": 0, "hair_color": "3b2a1a", "skin_color": "a8714c", "body": "sturdy"},
				Vector2(-10, 2), 101.0, ["forge"], "Жара здесь такая, что горн почти не нужен. Что ковать?"],
			[&"desert_alchemist", "Знахарка Лейла", "Зелья и травы", &"druid",
				{"gender": "female", "hair_style": 3, "hair_color": "2b1d14", "skin_color": "c48b62", "eye_color": "4a8f6a", "accessory": 2},
				Vector2(5, -8), -32.0, ["shop_potions", "alchemy"], "Вода оазиса целебна. Мои зелья — тем более."],
			[&"desert_priest", "Жрица Солнца Амира", "Благословения", &"mage",
				{"gender": "female", "hair_style": 1, "hair_color": "f2d27a", "skin_color": "c48b62", "eye_color": "d0a040", "accessory": 1},
				Vector2(3, -2), -56.0, ["blessings"], "Солнце видит тебя. Прими его благословение."],
		],
		"places": [
			{"id": &"dunes", "name": "Барханы шакалов", "pos": Vector2(-72, 40), "radius": 14.0, "style": "rocks", "kind": &"danger", "height": 2.5, "xp": 90, "sand": true},
			{"id": &"nomads", "name": "Лагерь кочевников", "pos": Vector2(76, 44), "radius": 15.0, "style": "camp", "kind": &"danger", "height": 2.0, "xp": 100, "sand": true, "chest": [&"chest_common", 16]},
			{"id": &"caravans", "name": "Кладбище караванов", "pos": Vector2(0, 0), "radius": 14.0, "style": "boneyard", "kind": &"poi", "height": 2.0, "xp": 100, "bend": -1},
			{"id": &"tomb", "name": "Гробница фараона", "pos": Vector2(-62, -44), "radius": 18.0, "style": "ruins", "kind": &"dungeon", "height": 3.5, "xp": 140, "rock": true, "chest": [&"chest_crypt", 21, true]},
			{"id": &"obelisks", "name": "Обелиски солнца", "pos": Vector2(66, -40), "radius": 15.0, "style": "obelisks", "kind": &"poi", "height": 3.0, "xp": 130, "sand": true, "chest": [&"chest_common", 21]},
			{"id": &"colossus", "name": "Храм Колосса", "pos": Vector2(0, -96), "radius": 24.0, "style": "ruins", "kind": &"boss", "height": 3.0, "xp": 160, "rock": true},
		],
		"decor": [["res://assets/models/nature/CommonTree_2.gltf", 25.0, 60.0, 1.3], ["res://assets/models/nature/CommonTree_1.gltf", 41.0, 61.0, 1.2],
			["res://assets/models/nature/CommonTree_3.gltf", 39.0, 74.0, 1.3], ["res://assets/models/nature/Bush_Large_Flowers.gltf", 27.0, 74.0, 1.4]],
		"spawns": [
			[["desert_jackal"], 40, 104, 4, 9.0, 12, 13],
			[["dune_slime"], -40, 104, 4, 9.0, 12, 13],
			[["desert_jackal"], -72, 40, 6, 12.0, 12, 14, {"strong_chance": 0.2}],
			[["nomad_raider", "nomad_raider", "dune_slime"], 76, 44, 6, 11.0, 14, 17],
			[["nomad_raider"], 80, 40, 1, 1.0, 17, 17, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["desert_jackal", "sand_mummy"], 0, 0, 6, 11.0, 15, 18],
			[["sand_mummy", "tomb_priest", "sand_mummy"], -62, -44, 7, 13.0, 18, 21, {"elite_chance": 0.08}],
			[["tomb_priest"], -62, -50, 1, 1.0, 21, 21, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["dune_slime", "tomb_priest"], 66, -40, 6, 12.0, 18, 22],
			[["desert_jackal", "nomad_raider"], -105, 0, 5, 10.0, 15, 17],
			[["dune_slime", "desert_jackal"], 105, 5, 5, 10.0, 15, 17],
			[["sand_mummy", "tomb_priest"], -100, -90, 5, 10.0, 21, 23],
			[["nomad_raider", "tomb_priest"], 100, -90, 5, 10.0, 21, 23],
			[["sand_mummy", "dune_slime"], -36, -76, 4, 8.0, 22, 24],
			[["tomb_priest", "sand_mummy"], 36, -76, 4, 8.0, 22, 24],
			[["sand_mummy"], -28, -100, 3, 5.0, 23, 24],
			[["sand_mummy"], 28, -100, 3, 5.0, 23, 24],
		],
		"boss": {"id": &"sand_colossus", "place": &"colossus", "level": 26},
		"herbs": [Vector2(30, 58), Vector2(44, 70), Vector2(-30, 40), Vector2(30, 30), Vector2(-90, 60), Vector2(96, 70),
			Vector2(-40, -10), Vector2(40, -10), Vector2(-96, -40), Vector2(96, -50), Vector2(-20, -60), Vector2(20, -120)],
		"flora": {"trees": {"DeadTree_1": 3.0, "TwistedTree_1": 1.0}, "tree_density": 0.035, "edge_trees": 0.25,
			"tree_scale": Vector2(0.8, 1.2), "rocks": 0.13,
			"cover": {"Pebble_Round_1": 3.0, "RockPath_Round_Small_1": 1.0, "Bush_Common": 0.25}, "cover_chance": 0.12, "cover_step": 3.5},
		"ambient": {"color": Color(0.95, 0.8, 0.55), "count": 16, "size": 0.12, "life": 7.0, "velocity": Vector3(1.4, 0.05, 0.4),
			"gravity": Vector3(0.6, -0.05, 0.2), "height": 2.0},
	}
