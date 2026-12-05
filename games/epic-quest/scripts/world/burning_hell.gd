extends WildRegion
## Region 5 — «Пылающая преисподняя» (levels 38–50). Ash plains under a red
## sky around the Last Bastion: the ash wastes with hellhounds, lava lakes,
## the titan bones in the middle, the executioners' citadel, the ash altars
## and the Flame Throne of the Lord of Ash.

const CAMP := Vector2(0, 72)


func _init() -> void:
	region_id = &"burning_hell"
	music = &"music_boss"


func _region_config() -> Dictionary:
	return {
		"size": 320.0, "seed": 66613, "hill": 8.0, "border_height": 34.0,
		"water": true, "water_level": -0.9,
		"extra_flats": [{"pos": Vector2(-104, 92), "radius": 9.0, "height": -1.9, "blend": 5.0},
			{"pos": Vector2(108, -4), "radius": 8.0, "height": -1.9, "blend": 5.0},
			{"pos": Vector2(-30, -60), "radius": 6.0, "height": -1.9, "blend": 4.0}],
		"colors": {
			"grass_a": Color(0.22, 0.14, 0.12), "grass_b": Color(0.32, 0.19, 0.14), "dry_col": Color(0.36, 0.20, 0.12),
			"path_col": Color(0.17, 0.12, 0.10), "rock_col": Color(0.26, 0.22, 0.22), "sand_col": Color(0.58, 0.22, 0.08),
			"flower_col": Color(1.0, 0.42, 0.1),
		},
		"map_colors": {"low": Color(0.26, 0.16, 0.13), "high": Color(0.38, 0.23, 0.16), "flower": Color(0.8, 0.3, 0.1),
			"sand": Color(0.6, 0.22, 0.08), "rock": Color(0.3, 0.26, 0.26), "path": Color(0.2, 0.14, 0.12),
			"water": Color(1.0, 0.48, 0.1), "deep": Color(0.85, 0.22, 0.05)},
		"water_colors": {"deep_color": Color(0.9, 0.24, 0.03, 1.0), "shallow_color": Color(1.0, 0.62, 0.12, 1.0),
			"foam_color": Color(1.0, 0.86, 0.4, 1.0), "wave_height": 0.03, "refraction": 0.0, "clarity": 0.25},
		"env": {"fog": Color(0.55, 0.2, 0.12), "fog_density": 0.011, "fog_sky": 0.5, "ambient": Color(1.0, 0.55, 0.42), "ambient_energy": 0.85,
			"sun": Color(1.0, 0.55, 0.35), "sun_energy": 1.15, "sun_rot": Vector3(-28, 10, 0), "sunset": 0.95, "clouds": 0.8,
			"saturation": 1.15, "contrast": 1.12, "vol_fog": Color(1.0, 0.45, 0.3), "vol_fog_density": 0.02, "glow": 1.0, "day": 0.55},
		"glow": Color(1.0, 0.45, 0.15),
		"camp": {"pos": CAMP, "name": "Последний оплот", "sub": "торговец, кузнец, жрица, склад", "accent": Color(1.0, 0.5, 0.3), "xp": 160},
		"npcs": [
			[&"hell_paladin", "Паладин Аурелий", "Защитник оплота", &"knight",
				{"gender": "male", "hair_style": 0, "hair_color": "f2ead8", "skin_color": "e8b48e", "eye_color": "d0a040", "body": "athletic"},
				Vector2(-7, -6), 49.0, [], "Здесь кончается мир живых. Дальше — только пепел и его Владыка."],
			[&"hell_trader", "Торговец Мортис", "Снаряжение", &"assassin",
				{"gender": "male", "hair_style": 1, "hair_color": "1f1a17", "skin_color": "d9a07a", "body": "athletic"},
				Vector2(8, 4), -117.0, ["shop_gear"], "Огнеупорные доспехи и клинки из звёздной стали. Недёшево — но и смерть дорога."],
			[&"hell_smith", "Кузнец Вулкан", "Кузница оплота", &"berserker",
				{"gender": "male", "hair_style": 2, "hair_color": "3b2a1a", "skin_color": "c48b62", "body": "sturdy"},
				Vector2(-10, 2), 101.0, ["forge"], "Лава греет горн лучше любого угля. Давай улучшим твоё оружие."],
			[&"hell_alchemist", "Алхимик Пиро", "Зелья и травы", &"mage",
				{"gender": "female", "hair_style": 3, "hair_color": "c03a1a", "skin_color": "f1c7a4", "eye_color": "e07a20", "accessory": 2},
				Vector2(5, -8), -32.0, ["shop_potions", "alchemy"], "Без моих зелий здесь не продержаться и часа."],
			[&"hell_priest", "Жрица Света Элиана", "Благословения", &"mage",
				{"gender": "female", "hair_style": 1, "hair_color": "f2d27a", "skin_color": "f6d2b8", "eye_color": "4a7fd0", "accessory": 1},
				Vector2(3, -2), -56.0, ["blessings"], "Даже во тьме преисподней свет не угасает. Прими его."],
		],
		"places": [
			{"id": &"ash_waste", "name": "Пепельные пустоши", "pos": Vector2(-74, 42), "radius": 15.0, "style": "boneyard", "kind": &"danger", "height": 2.5, "xp": 200, "sand": true},
			{"id": &"lava_lakes", "name": "Лавовые озёра", "pos": Vector2(72, 46), "radius": 18.0, "style": "pools", "kind": &"poi", "height": 1.0, "xp": 210, "rock": true},
			{"id": &"titan_bones", "name": "Кости титанов", "pos": Vector2(0, -2), "radius": 15.0, "style": "rocks", "kind": &"danger", "height": 2.5, "xp": 220, "bend": -1, "chest": [&"chest_common", 44]},
			{"id": &"citadel", "name": "Цитадель палачей", "pos": Vector2(-64, -40), "radius": 18.0, "style": "ruins", "kind": &"dungeon", "height": 4.0, "xp": 240, "rock": true, "chest": [&"chest_crypt", 46, true]},
			{"id": &"altars", "name": "Алтари пепла", "pos": Vector2(68, -40), "radius": 15.0, "style": "obelisks", "kind": &"poi", "height": 3.5, "xp": 240, "sand": true, "chest": [&"chest_crypt", 47]},
			{"id": &"flame_throne", "name": "Пламенный трон", "pos": Vector2(0, -96), "radius": 24.0, "style": "obelisks", "kind": &"boss", "height": 4.0, "xp": 260, "rock": true},
		],
		"spawns": [
			[["hellhound"], 42, 104, 4, 9.0, 38, 39],
			[["magma_slime"], -42, 104, 4, 9.0, 38, 39],
			[["hellhound"], -74, 42, 6, 12.0, 38, 40, {"strong_chance": 0.2}],
			[["magma_slime"], 72, 46, 6, 13.0, 39, 42],
			[["infernal_knight", "hellhound"], 0, -2, 6, 11.0, 41, 44],
			[["demon_brute", "infernal_knight", "demon_brute"], -64, -40, 7, 13.0, 43, 46, {"elite_chance": 0.08}],
			[["demon_brute"], -64, -46, 1, 1.0, 46, 46, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["ash_warlock", "magma_slime"], 68, -40, 6, 12.0, 44, 47],
			[["ash_warlock"], 72, -44, 1, 1.0, 47, 47, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["hellhound", "demon_brute"], -105, 0, 5, 10.0, 41, 43],
			[["magma_slime", "ash_warlock"], 100, 20, 5, 10.0, 41, 43],
			[["infernal_knight", "ash_warlock"], -100, -90, 5, 10.0, 46, 48],
			[["demon_brute", "hellhound"], 100, -90, 5, 10.0, 46, 48],
			[["infernal_knight"], -40, -80, 4, 8.0, 47, 49],
			[["ash_warlock"], 36, -76, 4, 8.0, 47, 49],
			[["infernal_knight"], -28, -100, 3, 5.0, 47, 48],
			[["infernal_knight"], 28, -100, 3, 5.0, 47, 48],
		],
		"boss": {"id": &"ash_lord", "place": &"flame_throne", "level": 50},
		"herbs": [Vector2(-30, 40), Vector2(30, 30), Vector2(-90, 60), Vector2(96, 70), Vector2(-40, -10), Vector2(40, -10),
			Vector2(-96, -40), Vector2(96, -50), Vector2(-20, -60), Vector2(20, -120), Vector2(-60, 96), Vector2(60, 95)],
		"flora": {"trees": {"DeadTree_1": 3.0, "TwistedTree_1": 2.0}, "tree_density": 0.06, "edge_trees": 0.35,
			"tree_scale": Vector2(0.9, 1.4), "rocks": 0.16,
			"cover": {"Pebble_Round_1": 3.0, "RockPath_Round_Small_1": 1.0}, "cover_chance": 0.12, "cover_step": 3.5},
		"ambient": {"color": Color(1.0, 0.45, 0.1), "count": 26, "size": 0.08, "life": 5.0, "velocity": Vector3(0.2, 1.0, 0.1),
			"gravity": Vector3(0.1, 0.4, 0.0), "height": 1.0},
	}
