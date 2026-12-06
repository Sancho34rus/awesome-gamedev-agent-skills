extends WildRegion
## Region 4 — «Ледяные горы» (levels 25–38). Snowy pine valleys behind the
## northern fang outpost: the wolf pass, the frozen Still Lake with ice
## slimes, the witches' abbey in the middle, the barrow of the frost dead, the
## troll lair and the Giant's Throne where the Ice Giant rules.

const CAMP := Vector2(0, 72)


func _init() -> void:
	region_id = &"ice_mountains"
	music = &"music_forest"


func _region_config() -> Dictionary:
	return {
		"size": 320.0, "seed": 50505, "glitter": 1.2, "hill": 9.5, "border_height": 36.0,
		"water": true, "water_level": -0.9,
		"colors": {
			"grass_a": Color(0.84, 0.88, 0.95), "grass_b": Color(0.95, 0.97, 1.0), "dry_col": Color(0.80, 0.85, 0.92),
			"path_col": Color(0.58, 0.60, 0.66), "rock_col": Color(0.44, 0.49, 0.57), "sand_col": Color(0.72, 0.84, 0.95),
			"flower_col": Color(0.86, 0.93, 1.0),
		},
		"map_colors": {"low": Color(0.84, 0.89, 0.96), "high": Color(0.97, 0.98, 1.0), "flower": Color(0.9, 0.95, 1.0),
			"sand": Color(0.7, 0.82, 0.95), "rock": Color(0.5, 0.55, 0.62), "path": Color(0.6, 0.62, 0.68),
			"water": Color(0.62, 0.82, 0.96), "deep": Color(0.46, 0.66, 0.86)},
		"water_colors": {"deep_color": Color(0.50, 0.72, 0.88, 1.0), "shallow_color": Color(0.80, 0.92, 1.0, 1.0),
			"wave_height": 0.0, "refraction": 0.004, "clarity": 0.5},
		"env": {"fog": Color(0.82, 0.88, 0.98), "fog_density": 0.0075, "fog_sky": 0.45, "ambient": Color(0.8, 0.88, 1.0), "ambient_energy": 0.95,
			"sun": Color(0.92, 0.96, 1.0), "sun_energy": 1.2, "sun_rot": Vector3(-34, 40, 0), "sunset": 0.05, "clouds": 0.65,
			"saturation": 0.96, "contrast": 1.06, "vol_fog": Color(0.9, 0.95, 1.0), "vol_fog_density": 0.015, "exposure": 0.98},
		"glow": Color(0.55, 0.85, 1.0),
		"camp": {"pos": CAMP, "name": "Застава Северный Клык", "sub": "торговец, кузнец, жрица, склад", "accent": Color(0.6, 0.85, 1.0), "xp": 120},
		"npcs": [
			[&"ice_captain", "Капитан Ингвар", "Командир заставы", &"knight",
				{"gender": "male", "hair_style": 2, "hair_color": "d9c38a", "skin_color": "f1c7a4", "eye_color": "4a7fd0", "body": "sturdy"},
				Vector2(-7, -6), 49.0, [], "Горы не прощают ошибок. А Великан не прощает никого."],
			[&"ice_trader", "Торговка Сигрид", "Снаряжение", &"archer",
				{"gender": "female", "hair_style": 1, "hair_color": "e8dcc0", "skin_color": "f6d2b8", "eye_color": "4a7fd0"},
				Vector2(8, 4), -117.0, ["shop_gear"], "Меха, сталь и луки, что не трескаются на морозе."],
			[&"ice_smith", "Кузнец Бьорн", "Кузница заставы", &"berserker",
				{"gender": "male", "hair_style": 0, "hair_color": "8a3b1e", "skin_color": "f1c7a4", "body": "sturdy"},
				Vector2(-10, 2), 101.0, ["forge"], "Холодная ковка — самая крепкая. Давай посмотрим твоё железо."],
			[&"ice_alchemist", "Травница Ауса", "Зелья и травы", &"druid",
				{"gender": "female", "hair_style": 3, "hair_color": "f2ead8", "skin_color": "f6d2b8", "eye_color": "6aa84f", "accessory": 3},
				Vector2(5, -8), -32.0, ["shop_potions", "alchemy"], "Горные травы горьки, но согревают лучше вина."],
			[&"ice_priest", "Жрец Сольвейг", "Благословения", &"mage",
				{"gender": "female", "hair_style": 2, "hair_color": "c8d8f0", "skin_color": "f6d2b8", "eye_color": "7fb0e0", "accessory": 1},
				Vector2(3, -2), -56.0, ["blessings"], "Пусть северное сияние хранит тебя в пути."],
		],
		"places": [
			{"id": &"wolf_pass", "name": "Волчий перевал", "pos": Vector2(-74, 42), "radius": 14.0, "style": "rocks", "kind": &"danger", "height": 3.0, "xp": 140, "rock": true},
			{"id": &"still_lake", "name": "Озеро Тихий Лёд", "pos": Vector2(72, 46), "radius": 18.0, "style": "pools", "kind": &"poi", "height": 1.0, "xp": 150, "sand": true},
			{"id": &"witch_abbey", "name": "Обитель колдунов", "pos": Vector2(0, -2), "radius": 16.0, "style": "ruins", "kind": &"dungeon", "height": 3.0, "xp": 160, "bend": -1, "chest": [&"chest_crypt", 31, true]},
			{"id": &"barrow", "name": "Курган мертвецов", "pos": Vector2(-64, -40), "radius": 16.0, "style": "boneyard", "kind": &"danger", "height": 3.5, "xp": 170, "rock": true, "chest": [&"chest_crypt", 33]},
			{"id": &"troll_lair", "name": "Логово троллей", "pos": Vector2(70, -38), "radius": 15.0, "style": "camp", "kind": &"danger", "height": 4.0, "xp": 180, "rock": true, "chest": [&"chest_common", 35]},
			{"id": &"giant_throne", "name": "Трон Великана", "pos": Vector2(0, -96), "radius": 24.0, "style": "obelisks", "kind": &"boss", "height": 4.5, "xp": 200, "rock": true},
		],
		"spawns": [
			[["frost_wolf"], 42, 104, 4, 9.0, 25, 26],
			[["ice_slime"], -42, 104, 4, 9.0, 25, 26],
			[["frost_wolf"], -74, 42, 6, 12.0, 25, 27, {"strong_chance": 0.2}],
			[["ice_slime"], 72, 46, 6, 13.0, 26, 29],
			[["frost_witch", "frost_dead"], 0, -2, 6, 11.0, 28, 31, {"elite_chance": 0.08}],
			[["frost_witch"], 0, -8, 1, 1.0, 31, 31, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["frost_dead", "frost_dead", "frost_witch"], -64, -40, 7, 13.0, 30, 33],
			[["snow_troll", "frost_wolf"], 70, -38, 6, 11.0, 32, 35],
			[["snow_troll"], 74, -42, 1, 1.0, 35, 35, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["frost_wolf", "snow_troll"], -105, 0, 5, 10.0, 29, 31],
			[["ice_slime", "frost_dead"], 105, 5, 5, 10.0, 29, 31],
			[["frost_dead", "frost_witch"], -100, -90, 5, 10.0, 34, 36],
			[["snow_troll", "frost_witch"], 100, -90, 5, 10.0, 34, 36],
			[["frost_wolf", "frost_dead"], -36, -76, 4, 8.0, 35, 37],
			[["snow_troll"], 36, -76, 3, 8.0, 36, 37],
			[["frost_dead"], -28, -100, 3, 5.0, 36, 37],
			[["frost_dead"], 28, -100, 3, 5.0, 36, 37],
		],
		"boss": {"id": &"ice_giant", "place": &"giant_throne", "level": 39},
		"herbs": [Vector2(-30, 40), Vector2(30, 30), Vector2(-90, 60), Vector2(96, 70), Vector2(-40, -10), Vector2(40, -10),
			Vector2(-96, -40), Vector2(96, -50), Vector2(-20, -60), Vector2(20, -120), Vector2(-60, 90), Vector2(60, 95)],
		"flora": {"trees": {"Pine_1": 3.0, "Pine_2": 3.0, "DeadTree_1": 0.5}, "tree_density": 0.15, "edge_trees": 0.6,
			"tree_scale": Vector2(0.9, 1.6), "rocks": 0.14,
			"cover": {"Pebble_Round_1": 2.0, "RockPath_Round_Small_1": 1.0}, "cover_chance": 0.1, "cover_step": 3.5},
		"ambient": {"color": Color(1.0, 1.0, 1.0), "count": 30, "size": 0.07, "life": 7.0, "velocity": Vector3(0.2, -0.8, 0.1),
			"gravity": Vector3(0.25, -0.6, 0.1), "height": 9.0},
	}
