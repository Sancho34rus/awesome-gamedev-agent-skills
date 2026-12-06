class_name FarmDungeons
extends RefCounted
## Farming dungeons: closed arenas where monsters of one level band keep
## coming from four gates towards the hero standing in the middle. They come
## back a few seconds after each kill, so you can stand still (auto-battle)
## and level up. Each tier opens at its minimum hero level.

const SCENE := "res://scenes/worlds/farm_dungeon.tscn"

const TIERS: Array[Dictionary] = [
	{"id": &"d1", "roman": "I", "name": "Затопленные катакомбы", "min_level": 1, "levels": Vector2i(2, 3),
		"monsters": ["emerald_slime", "berry_slime", "emerald_slime", "spiky_slime"], "count": 7, "respawn": 2.5,
		"color": Color(0.35, 0.85, 0.55), "desc": "Слизни. Для новичков."},
	{"id": &"d2", "roman": "II", "name": "Склеп костей", "min_level": 3, "levels": Vector2i(4, 5),
		"monsters": ["skeleton_minion", "skeleton_warrior", "skeleton_rogue", "skeleton_minion", "skeleton_mage"], "count": 7, "respawn": 2.5,
		"color": Color(0.7, 0.8, 1.0), "desc": "Нежить и скелеты-маги."},
	{"id": &"d3", "roman": "III", "name": "Волчьи норы", "min_level": 5, "levels": Vector2i(6, 7),
		"monsters": ["wolf", "wolf", "wolf", "alpha_wolf"], "count": 8, "respawn": 2.5,
		"color": Color(0.95, 0.75, 0.4), "desc": "Стаи волков, вожаки отравляют."},
	{"id": &"d4", "roman": "IV", "name": "Казармы налётчиков", "min_level": 7, "levels": Vector2i(8, 10),
		"monsters": ["orc_raider", "bandit_rogue", "bandit_brute", "orc_raider"], "count": 8, "respawn": 3.0,
		"color": Color(1.0, 0.5, 0.35), "desc": "Орки и разбойники."},
	{"id": &"d5", "roman": "V", "name": "Чертог теней", "min_level": 10, "levels": Vector2i(11, 14),
		"monsters": ["skeleton_warrior", "skeleton_mage", "bandit_brute", "alpha_wolf", "skeleton_rogue"], "count": 9, "respawn": 3.0,
		"color": Color(0.75, 0.5, 1.0), "desc": "Смешанные отряды, чаще элита."},
	{"id": &"d6", "roman": "VI", "name": "Бездна", "min_level": 14, "levels": Vector2i(15, 20),
		"monsters": ["orc_raider", "skeleton_mage", "alpha_wolf", "bandit_brute", "skeleton_warrior", "spiky_slime"], "count": 10, "respawn": 3.0,
		"color": Color(1.0, 0.3, 0.45), "desc": "Сильнейшие монстры лугов и леса."},
	{"id": &"d7", "roman": "VII", "name": "Песчаные гробницы", "min_level": 20, "levels": Vector2i(21, 25),
		"monsters": ["sand_mummy", "tomb_priest", "desert_jackal", "nomad_raider", "dune_slime"], "count": 10, "respawn": 3.0,
		"color": Color(0.95, 0.78, 0.4), "desc": "Мумии, жрецы и кочевники пустыни."},
	{"id": &"d8", "roman": "VIII", "name": "Ледяные копи", "min_level": 25, "levels": Vector2i(26, 31),
		"monsters": ["frost_wolf", "ice_slime", "frost_dead", "frost_witch", "frost_wolf"], "count": 10, "respawn": 3.0,
		"color": Color(0.6, 0.85, 1.0), "desc": "Снежные волки и ледяная нежить."},
	{"id": &"d9", "roman": "IX", "name": "Чертоги троллей", "min_level": 31, "levels": Vector2i(32, 37),
		"monsters": ["snow_troll", "frost_dead", "frost_witch", "snow_troll", "frost_wolf"], "count": 10, "respawn": 3.0,
		"color": Color(0.75, 0.9, 1.0), "desc": "Тролли и колдуны вечной зимы."},
	{"id": &"d10", "roman": "X", "name": "Огненные недра", "min_level": 37, "levels": Vector2i(38, 44),
		"monsters": ["hellhound", "magma_slime", "infernal_knight", "hellhound", "ash_warlock"], "count": 11, "respawn": 3.0,
		"color": Color(1.0, 0.5, 0.2), "desc": "Адские гончие и магмовые слизни."},
	{"id": &"d11", "roman": "XI", "name": "Бездна Пепла", "min_level": 44, "levels": Vector2i(45, 50),
		"monsters": ["demon_brute", "infernal_knight", "ash_warlock", "hellhound", "magma_slime", "demon_brute"], "count": 12, "respawn": 3.0,
		"color": Color(1.0, 0.25, 0.2), "desc": "Самые опасные демоны Этерии."},
	{"id": &"d12", "roman": "XII", "name": "Небесная цитадель", "min_level": 50, "levels": Vector2i(51, 60),
		"monsters": ["cloud_wolf", "storm_wisp", "sky_guardian", "star_mage", "fallen_seraph"], "count": 12, "respawn": 3.0,
		"color": Color(1.0, 0.92, 0.55), "desc": "Стражи и серафимы небесных островов."},
	{"id": &"d13", "roman": "XIII", "name": "Разлом Хаоса", "min_level": 60, "levels": Vector2i(61, 70),
		"monsters": ["void_hound", "chaos_slime", "void_knight", "chaos_warlock", "abyss_brute"], "count": 12, "respawn": 3.0,
		"color": Color(0.75, 0.4, 1.0), "desc": "Порождения Бездны Хаоса."},
	{"id": &"d14", "roman": "XIV", "name": "Чертог вечности", "min_level": 70, "levels": Vector2i(71, 85),
		"monsters": ["void_knight", "fallen_seraph", "abyss_brute", "star_mage", "chaos_warlock", "demon_brute"], "count": 13, "respawn": 3.0,
		"color": Color(0.45, 0.95, 0.9), "desc": "Испытание для героев после Бездны."},
	{"id": &"d15", "roman": "XV", "name": "Престол богов", "min_level": 85, "levels": Vector2i(86, 100),
		"monsters": ["abyss_brute", "void_knight", "fallen_seraph", "chaos_warlock", "sky_guardian", "void_hound"], "count": 14, "respawn": 3.0,
		"color": Color(1.0, 0.75, 0.25), "desc": "Сильнейшие враги прежних миров."},
	{"id": &"d16", "roman": "XVI", "name": "Гнилые затоны", "min_level": 100, "levels": Vector2i(101, 130),
		"monsters": ["bog_wolf", "mire_slime", "drowned_knight", "swamp_troll", "bog_witch", "crystal_wolf"], "count": 14, "respawn": 3.0,
		"color": Color(0.5, 0.9, 0.55), "desc": "Твари Сумрачных топей и первые хрустальные звери. Ранги VII."},
	{"id": &"d17", "roman": "XVII", "name": "Хрустальные копи", "min_level": 130, "levels": Vector2i(131, 165),
		"monsters": ["crystal_wolf", "shard_slime", "crystal_sentinel", "quartz_brute", "prism_mage"], "count": 14, "respawn": 3.0,
		"color": Color(0.6, 0.9, 1.0), "desc": "Живой хрусталь и его стражи. Ранги VII–VIII."},
	{"id": &"d18", "roman": "XVIII", "name": "Склепы Некрополя", "min_level": 165, "levels": Vector2i(166, 205),
		"monsters": ["ghoul_hound", "plague_ooze", "death_knight", "bone_ogre", "lich_adept"], "count": 15, "respawn": 3.0,
		"color": Color(0.55, 0.95, 0.6), "desc": "Нежить Великого Некрополя. Ранги VIII–IX."},
	{"id": &"d19", "roman": "XIX", "name": "Звёздная бездна", "min_level": 205, "levels": Vector2i(206, 250),
		"monsters": ["astral_stalker", "nebula_ooze", "star_sentinel", "comet_titan", "astromancer", "death_knight"], "count": 15, "respawn": 3.0,
		"color": Color(0.6, 0.6, 1.0), "desc": "Порождения Астральных пустошей. Ранги IX."},
	{"id": &"d20", "roman": "XX", "name": "Сердце Вечности", "min_level": 250, "levels": Vector2i(251, 300),
		"monsters": ["eternal_hound", "time_slime", "eternal_guard", "titan_of_ages", "chronomancer", "comet_titan"], "count": 16, "respawn": 3.0,
		"color": Color(1.0, 0.88, 0.5), "desc": "Последнее испытание: стражи Вечности. До 300 уровня, ранги X."},
]


static func get_tier(id: StringName) -> Dictionary:
	for t: Dictionary in TIERS:
		if t["id"] == id:
			return t
	return {}


static func is_open(t: Dictionary) -> bool:
	return GameState.level >= int(t["min_level"])


static func title(t: Dictionary) -> String:
	return "%s · %s" % [t["roman"], t["name"]]


## Enters a dungeon tier. Returns an error text or "" on success.
static func enter(id: StringName) -> String:
	var t := get_tier(id)
	if t.is_empty():
		return "Подземелье не найдено"
	if not is_open(t):
		return "Откроется на %d уровне" % int(t["min_level"])
	var tree := Engine.get_main_loop() as SceneTree
	var world := tree.current_scene
	var in_dungeon: bool = world != null and world.get("is_dungeon") == true
	var pl := tree.get_first_node_in_group(&"player") as Player
	if pl and pl.is_in_combat() and not in_dungeon:
		return Travel.COMBAT_BLOCK
	if not in_dungeon:
		GameState.dungeon_return = GameState.current_region
	GameState.farm_tier = id
	# the save keeps the spot outside: loading a game never starts in a dungeon
	SaveManager.save_game()
	SaveManager.position_provider = Callable()
	Audio.play(&"blink")
	(tree.root.get_node(^"/root/SceneRouter")).call("goto", SCENE, "Подземелье: %s…" % t["name"])
	return ""


## Leaves the dungeon to the spot the hero entered from.
static func leave() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var world := tree.current_scene
	if world == null or world.get("is_dungeon") != true:
		return "Вы не в подземелье"
	var region := GameState.dungeon_return
	if region == &"" or GameDB.get_region(region) == null:
		region = GameState.current_region
	GameState.current_region = region
	GameState.farm_tier = &""
	GameState.dungeon_return = &""
	SaveManager.save_game()
	SaveManager.position_provider = Callable()
	Audio.play(&"blink")
	var rd := GameDB.get_region(region)
	(tree.root.get_node(^"/root/SceneRouter")).call("goto", Travel.region_scene(region), "Возвращение: %s…" % (rd.display_name if rd else "Этерия"))
	return ""
