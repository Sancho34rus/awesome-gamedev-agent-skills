extends WildRegion
## Region 7 — «Бездна Хаоса» (levels 60–70). A torn world of violet stone
## under a black sky, opened by the Fallen God's death: the void wastes,
## poison pools, the shattered spire, the void knights' fortress, the chaos
## altars and the Heart of the Abyss where the World Eater wakes.
const CAMP := Vector2(0, 72)


func _init() -> void:
	region_id = &"chaos_abyss"
	music = &"music_boss"


func _region_config() -> Dictionary:
	return {
		"size": 320.0, "seed": 60617,
		"life": {"fireflies": 26, "firefly_color": Color(0.8, 0.4, 1.0)}, "hill": 8.0, "border_height": 34.0,
		"water": true, "water_level": -0.9,
		"extra_flats": [{"pos": Vector2(-104, 92), "radius": 9.0, "height": -1.9, "blend": 5.0},
			{"pos": Vector2(108, -4), "radius": 8.0, "height": -1.9, "blend": 5.0},
			{"pos": Vector2(-30, -60), "radius": 6.0, "height": -1.9, "blend": 4.0}],
		"colors": {
			"grass_a": Color(0.16, 0.10, 0.22), "grass_b": Color(0.24, 0.14, 0.32), "dry_col": Color(0.30, 0.16, 0.36),
			"path_col": Color(0.12, 0.09, 0.16), "rock_col": Color(0.22, 0.18, 0.28), "sand_col": Color(0.42, 0.14, 0.52),
			"flower_col": Color(0.85, 0.3, 1.0),
		},
		"map_colors": {"low": Color(0.2, 0.12, 0.26), "high": Color(0.3, 0.18, 0.38), "flower": Color(0.8, 0.3, 1.0),
			"sand": Color(0.45, 0.15, 0.55), "rock": Color(0.26, 0.2, 0.32), "path": Color(0.15, 0.1, 0.2),
			"water": Color(0.45, 0.9, 0.35), "deep": Color(0.2, 0.6, 0.2)},
		"water_colors": {"deep_color": Color(0.12, 0.55, 0.15, 1.0), "shallow_color": Color(0.5, 1.0, 0.3, 1.0),
			"foam_color": Color(0.8, 1.0, 0.6, 1.0), "wave_height": 0.04, "refraction": 0.0, "clarity": 0.2},
		"env": {"fog": Color(0.3, 0.14, 0.42), "fog_density": 0.012, "fog_sky": 0.55, "ambient": Color(0.7, 0.5, 1.0), "ambient_energy": 0.9,
			"sun": Color(0.85, 0.6, 1.0), "sun_energy": 1.05, "sun_rot": Vector3(-34, -20, 0), "sunset": 0.6, "clouds": 0.85,
			"saturation": 1.15, "contrast": 1.14, "vol_fog": Color(0.6, 0.3, 0.9), "vol_fog_density": 0.022, "glow": 1.1, "day": 0.45},
		"glow": Color(0.75, 0.35, 1.0),
		"camp": {"pos": CAMP, "name": "Лагерь у разлома", "sub": "торговец, кузнец, жрица, склад", "accent": Color(0.8, 0.5, 1.0), "xp": 240},
		"npcs": [
			[&"abyss_hunter", "Охотник Мор", "Страж разлома", &"assassin",
				{"gender": "male", "hair_style": 1, "hair_color": "1f1a17", "skin_color": "d9a07a", "eye_color": "a060e0", "body": "athletic"},
				Vector2(-7, -6), 49.0, [], "Отсюда пути назад нет. В сердце Бездны просыпается то, что пожирает миры."],
			[&"abyss_trader", "Торговка Вейла", "Снаряжение", &"archer",
				{"gender": "female", "hair_style": 2, "hair_color": "5a2a7a", "skin_color": "e8b48e", "eye_color": "c070ff"},
				Vector2(8, 4), -117.0, ["shop_gear"], "Всё, что пережило Бездну, стоит дорого. Но жизнь — дороже."],
			[&"abyss_smith", "Кузнец Торн", "Кузня разлома", &"berserker",
				{"gender": "male", "hair_style": 2, "hair_color": "2a2a2a", "skin_color": "b07a55", "body": "sturdy"},
				Vector2(-10, 2), 101.0, ["forge"], "Металл Бездны не любит молот. Но я его уговорю."],
			[&"abyss_alchemist", "Алхимик Нокс", "Зелья и травы", &"mage",
				{"gender": "male", "hair_style": 0, "hair_color": "e0e0e0", "skin_color": "f1c7a4", "eye_color": "80ff80"},
				Vector2(5, -8), -32.0, ["shop_potions", "alchemy"], "Ядовитые озёра — отличный источник реагентов. Если не дышать."],
			[&"abyss_priest", "Жрица Луны Иветта", "Благословения", &"druid",
				{"gender": "female", "hair_style": 3, "hair_color": "c8c8ff", "skin_color": "f6d2b8", "eye_color": "9090ff", "accessory": 1},
				Vector2(3, -2), -56.0, ["blessings"], "Даже в Бездне светит луна. Пусть она хранит тебя."],
		],
		"places": [
			{"id": &"void_wastes", "name": "Пустоши пустоты", "pos": Vector2(-74, 42), "radius": 15.0, "style": "boneyard", "kind": &"danger", "height": 2.5, "xp": 320, "sand": true},
			{"id": &"poison_pools", "name": "Ядовитые озёра", "pos": Vector2(72, 46), "radius": 18.0, "style": "pools", "kind": &"poi", "height": 1.0, "xp": 330, "rock": true},
			{"id": &"broken_spire", "name": "Расколотый шпиль", "pos": Vector2(0, -2), "radius": 15.0, "style": "obelisks", "kind": &"danger", "height": 2.5, "xp": 340, "bend": -1, "chest": [&"chest_common", 64]},
			{"id": &"void_fortress", "name": "Крепость пустоты", "pos": Vector2(-64, -40), "radius": 18.0, "style": "ruins", "kind": &"dungeon", "height": 4.0, "xp": 360, "rock": true, "chest": [&"chest_crypt", 66, true]},
			{"id": &"chaos_altars", "name": "Алтари хаоса", "pos": Vector2(68, -40), "radius": 15.0, "style": "obelisks", "kind": &"poi", "height": 3.5, "xp": 360, "sand": true, "chest": [&"chest_crypt", 67]},
			{"id": &"abyss_heart", "name": "Сердце Бездны", "pos": Vector2(0, -96), "radius": 24.0, "style": "rocks", "kind": &"boss", "height": 4.0, "xp": 400, "rock": true},
		],
		"spawns": [
			[["void_hound"], 42, 104, 4, 9.0, 60, 61],
			[["chaos_slime"], -42, 104, 4, 9.0, 60, 61],
			[["void_hound"], -74, 42, 6, 12.0, 60, 62, {"strong_chance": 0.2}],
			[["chaos_slime"], 72, 46, 6, 13.0, 61, 63],
			[["void_knight", "void_hound"], 0, -2, 6, 11.0, 62, 65],
			[["void_knight", "abyss_brute", "void_knight"], -64, -40, 7, 13.0, 64, 67, {"elite_chance": 0.08}],
			[["abyss_brute"], -64, -46, 1, 1.0, 67, 67, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["chaos_warlock", "chaos_slime"], 68, -40, 6, 12.0, 65, 68],
			[["chaos_warlock"], 72, -44, 1, 1.0, 68, 68, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["void_hound", "abyss_brute"], -105, 0, 5, 10.0, 62, 64],
			[["chaos_slime", "chaos_warlock"], 100, 20, 5, 10.0, 62, 64],
			[["void_knight", "chaos_warlock"], -100, -90, 5, 10.0, 66, 68],
			[["abyss_brute", "void_hound"], 100, -90, 5, 10.0, 66, 68],
			[["void_knight"], -40, -80, 4, 8.0, 67, 69],
			[["chaos_warlock"], 36, -76, 4, 8.0, 67, 69],
			[["abyss_brute"], -28, -100, 3, 5.0, 68, 69],
			[["abyss_brute"], 28, -100, 3, 5.0, 68, 69],
		],
		"boss": {"id": &"world_eater", "place": &"abyss_heart", "level": 70},
		"herbs": [Vector2(-30, 40), Vector2(30, 30), Vector2(-90, 60), Vector2(96, 70), Vector2(-40, -10), Vector2(40, -10),
			Vector2(-96, -40), Vector2(96, -50), Vector2(-20, -60), Vector2(20, -120), Vector2(-60, 96), Vector2(60, 95)],
		"flora": {"trees": {"TwistedTree_1": 3.0, "DeadTree_1": 2.0}, "tree_density": 0.06, "edge_trees": 0.35,
			"tree_scale": Vector2(1.0, 1.5), "rocks": 0.18,
			"cover": {"Pebble_Round_1": 3.0, "Mushroom_Common": 1.0}, "cover_chance": 0.12, "cover_step": 3.5},
		"ambient": {"color": Color(0.75, 0.35, 1.0), "count": 30, "size": 0.08, "life": 5.0, "velocity": Vector3(0.1, 0.8, 0.1),
			"gravity": Vector3(0.0, 0.3, 0.0), "height": 1.0},
	}
