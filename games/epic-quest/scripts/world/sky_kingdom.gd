extends WildRegion
## Region 6 — «Небесное королевство» (levels 50–60). Floating meadows above a
## sea of clouds around the Sky Harbour: storm cliffs, the cloud lake, the
## golden ruins, the bastion of the guardians, the star observatory and the
## Star Temple of the Fallen God.
const CAMP := Vector2(0, 72)


func _init() -> void:
	region_id = &"sky_kingdom"
	music = &"music_meadow"


func _region_config() -> Dictionary:
	return {
		"size": 320.0, "seed": 51013, "grass": 0.8,
		"life": {"butterflies": 12, "butterfly_colors": [Color(1, 1, 1), Color(1.0, 0.9, 0.5), Color(0.6, 0.85, 1.0)], "motes": 24, "mote_color": Color(1.0, 0.95, 0.7)}, "hill": 8.0, "border_height": 34.0,
		"water": true, "water_level": -0.9,
		"extra_flats": [{"pos": Vector2(-104, 92), "radius": 9.0, "height": -1.9, "blend": 5.0},
			{"pos": Vector2(108, -4), "radius": 8.0, "height": -1.9, "blend": 5.0},
			{"pos": Vector2(-30, -60), "radius": 6.0, "height": -1.9, "blend": 4.0}],
		"colors": {
			"grass_a": Color(0.42, 0.62, 0.36), "grass_b": Color(0.56, 0.72, 0.42), "dry_col": Color(0.78, 0.74, 0.52),
			"path_col": Color(0.86, 0.82, 0.70), "rock_col": Color(0.86, 0.86, 0.90), "sand_col": Color(0.95, 0.90, 0.72),
			"flower_col": Color(1.0, 0.92, 0.55),
		},
		"map_colors": {"low": Color(0.46, 0.64, 0.40), "high": Color(0.62, 0.76, 0.48), "flower": Color(1.0, 0.9, 0.5),
			"sand": Color(0.95, 0.9, 0.72), "rock": Color(0.86, 0.86, 0.9), "path": Color(0.88, 0.84, 0.72),
			"water": Color(0.86, 0.92, 1.0), "deep": Color(0.70, 0.80, 0.98)},
		"water_colors": {"deep_color": Color(0.74, 0.84, 1.0, 1.0), "shallow_color": Color(0.95, 0.97, 1.0, 1.0),
			"foam_color": Color(1.0, 1.0, 1.0, 1.0), "wave_height": 0.12, "refraction": 0.0, "clarity": 0.15},
		"env": {"fog": Color(0.86, 0.9, 1.0), "fog_density": 0.006, "fog_sky": 0.6, "ambient": Color(0.95, 0.96, 1.0), "ambient_energy": 1.0,
			"sun": Color(1.0, 0.95, 0.82), "sun_energy": 1.35, "sun_rot": Vector3(-48, 30, 0), "sunset": 0.1, "clouds": 0.9,
			"saturation": 1.08, "contrast": 1.06, "vol_fog": Color(0.95, 0.97, 1.0), "vol_fog_density": 0.012, "glow": 0.8, "day": 1.0},
		"glow": Color(1.0, 0.92, 0.6),
		"camp": {"pos": CAMP, "name": "Небесная гавань", "sub": "торговец, кузнец, жрица, склад", "accent": Color(1.0, 0.9, 0.55), "xp": 200},
		"npcs": [
			[&"sky_keeper", "Хранительница Селеста", "Страж небес", &"knight",
				{"gender": "female", "hair_style": 1, "hair_color": "f6e7b0", "skin_color": "f6d2b8", "eye_color": "4a9fe0", "accessory": 1},
				Vector2(-7, -6), 49.0, [], "Бог, что хранил эти острова, пал. Его безумие расползается по небу."],
			[&"sky_trader", "Торговец Аэрон", "Снаряжение", &"archer",
				{"gender": "male", "hair_style": 0, "hair_color": "d8c08a", "skin_color": "e8b48e", "body": "athletic"},
				Vector2(8, 4), -117.0, ["shop_gear"], "Небесная сталь легка, как перо, и прочна, как скала."],
			[&"sky_smith", "Кузнец Гелиос", "Звёздная кузня", &"berserker",
				{"gender": "male", "hair_style": 2, "hair_color": "f0f0f0", "skin_color": "c48b62", "body": "sturdy"},
				Vector2(-10, 2), 101.0, ["forge"], "Мой горн питает звёздный свет. Неси оружие — сделаю лучше."],
			[&"sky_alchemist", "Алхимик Ирида", "Зелья и травы", &"mage",
				{"gender": "female", "hair_style": 3, "hair_color": "9fc8ff", "skin_color": "f1c7a4", "eye_color": "60a0ff", "accessory": 2},
				Vector2(5, -8), -32.0, ["shop_potions", "alchemy"], "Облачная роса — лучшая основа для зелий."],
			[&"sky_priest", "Жрец Солнца Аурин", "Благословения", &"mage",
				{"gender": "male", "hair_style": 1, "hair_color": "f2d27a", "skin_color": "f6d2b8", "eye_color": "d0a040"},
				Vector2(3, -2), -56.0, ["blessings"], "Солнце ещё светит над облаками. Возьми его силу."],
		],
		"places": [
			{"id": &"storm_cliffs", "name": "Грозовые утёсы", "pos": Vector2(-74, 42), "radius": 15.0, "style": "rocks", "kind": &"danger", "height": 3.0, "xp": 260},
			{"id": &"cloud_lake", "name": "Облачное озеро", "pos": Vector2(72, 46), "radius": 18.0, "style": "pools", "kind": &"poi", "height": 1.0, "xp": 270, "sand": true},
			{"id": &"golden_ruins", "name": "Золотые руины", "pos": Vector2(0, -2), "radius": 15.0, "style": "ruins", "kind": &"danger", "height": 2.5, "xp": 280, "bend": -1, "chest": [&"chest_common", 54]},
			{"id": &"guardian_bastion", "name": "Бастион стражей", "pos": Vector2(-64, -40), "radius": 18.0, "style": "ruins", "kind": &"dungeon", "height": 4.0, "xp": 300, "rock": true, "chest": [&"chest_crypt", 56, true]},
			{"id": &"observatory", "name": "Звёздная обсерватория", "pos": Vector2(68, -40), "radius": 15.0, "style": "obelisks", "kind": &"poi", "height": 3.5, "xp": 300, "chest": [&"chest_crypt", 57]},
			{"id": &"star_temple", "name": "Звёздный храм", "pos": Vector2(0, -96), "radius": 24.0, "style": "obelisks", "kind": &"boss", "height": 4.0, "xp": 320, "sand": true},
		],
		"spawns": [
			[["cloud_wolf"], 42, 104, 4, 9.0, 50, 51],
			[["storm_wisp"], -42, 104, 4, 9.0, 50, 51],
			[["cloud_wolf", "storm_wisp"], -74, 42, 6, 12.0, 50, 52, {"strong_chance": 0.2}],
			[["storm_wisp"], 72, 46, 6, 13.0, 51, 53],
			[["sky_guardian", "cloud_wolf"], 0, -2, 6, 11.0, 52, 55],
			[["sky_guardian", "fallen_seraph", "sky_guardian"], -64, -40, 7, 13.0, 54, 57, {"elite_chance": 0.08}],
			[["fallen_seraph"], -64, -46, 1, 1.0, 57, 57, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["star_mage", "storm_wisp"], 68, -40, 6, 12.0, 55, 58],
			[["star_mage"], 72, -44, 1, 1.0, 58, 58, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true}],
			[["cloud_wolf", "fallen_seraph"], -105, 0, 5, 10.0, 52, 54],
			[["storm_wisp", "star_mage"], 100, 20, 5, 10.0, 52, 54],
			[["sky_guardian", "star_mage"], -100, -90, 5, 10.0, 56, 58],
			[["fallen_seraph", "cloud_wolf"], 100, -90, 5, 10.0, 56, 58],
			[["fallen_seraph"], -40, -80, 4, 8.0, 57, 59],
			[["star_mage"], 36, -76, 4, 8.0, 57, 59],
			[["sky_guardian"], -28, -100, 3, 5.0, 58, 59],
			[["sky_guardian"], 28, -100, 3, 5.0, 58, 59],
		],
		"boss": {"id": &"fallen_god", "place": &"star_temple", "level": 60},
		"herbs": [Vector2(-30, 40), Vector2(30, 30), Vector2(-90, 60), Vector2(96, 70), Vector2(-40, -10), Vector2(40, -10),
			Vector2(-96, -40), Vector2(96, -50), Vector2(-20, -60), Vector2(20, -120), Vector2(-60, 96), Vector2(60, 95)],
		"flora": {"trees": {"CherryBlossom_1": 3.0, "Birch_2": 2.0, "CommonTree_1": 1.0}, "tree_density": 0.08, "edge_trees": 0.4,
			"tree_scale": Vector2(0.9, 1.3), "rocks": 0.1,
			"cover": {"Flower_3_Group": 2.0, "Grass_Common_Short": 3.0}, "cover_chance": 0.18, "cover_step": 3.0},
		"ambient": {"color": Color(1.0, 0.95, 0.7), "count": 30, "size": 0.07, "life": 6.0, "velocity": Vector3(0.3, 0.4, 0.1),
			"gravity": Vector3(0.1, 0.1, 0.0), "height": 1.5},
	}
