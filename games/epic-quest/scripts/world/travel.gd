class_name Travel
extends RefCounted
## Teleport network. Every playable region lists its waystones here; the
## first one is the region hub (always available once the region is open).
## Moving inside a region repositions the hero, other regions load their scene.

const STONES := {
	&"emerald_meadows": [
		{"id": &"dubrava", "name": "Дубрава", "pos": Vector2(-6, 10), "arrive": Vector2(0, 3)},
		{"id": &"sunny", "name": "Солнечные поляны", "pos": Vector2(15, -62)},
		{"id": &"orc_road", "name": "Восточный тракт", "pos": Vector2(50, 4)},
		{"id": &"crypt", "name": "Старый склеп", "pos": Vector2(-54, -66)},
		{"id": &"wolf_den", "name": "Волчья чаща", "pos": Vector2(93, -72)},
		{"id": &"bandit_camp", "name": "Разбойничий брод", "pos": Vector2(78, 72)},
		{"id": &"arena", "name": "Древняя арена", "pos": Vector2(7, 70)},
		{"id": &"graveyard", "name": "Заброшенный погост", "pos": Vector2(-104, -26)},
		{"id": &"swamp", "name": "Туманная топь", "pos": Vector2(-82, 84)},
		{"id": &"outpost", "name": "Северная застава", "pos": Vector2(39, -100)},
		{"id": &"troll_ford", "name": "Тролличий брод", "pos": Vector2(-164, 6)},
		{"id": &"bone_barrow", "name": "Курган костей", "pos": Vector2(140, -160)},
		{"id": &"nomad_camp", "name": "Стоянка кочевников", "pos": Vector2(150, 162)},
		{"id": &"crystal_ridge", "name": "Хрустальный гребень", "pos": Vector2(168, -4)},
	],
	&"enchanted_forest": [
		{"id": &"ranger_camp", "name": "Лагерь лесничих", "pos": Vector2(3, 13)},
		{"id": &"mushroom_glade", "name": "Грибная поляна", "pos": Vector2(-42, -40)},
		{"id": &"elven_ruins", "name": "Эльфийские руины", "pos": Vector2(45, -49)},
		{"id": &"gloom_marsh", "name": "Гнилые топи", "pos": Vector2(-12.5, 64)},
		{"id": &"bandit_hideout", "name": "Логово контрабандистов", "pos": Vector2(74, 37)},
	],
	&"desert_sun": [
		{"id": &"oasis", "name": "Оазис Кара-Су", "pos": Vector2(6, 85)},
		{"id": &"dunes", "name": "Барханы шакалов", "pos": Vector2(-51, 42)},
		{"id": &"nomads", "name": "Лагерь кочевников", "pos": Vector2(58, 57)},
		{"id": &"caravans", "name": "Кладбище караванов", "pos": Vector2(8, 17)},
		{"id": &"tomb", "name": "Гробница фараона", "pos": Vector2(-45, -26)},
		{"id": &"obelisks", "name": "Обелиски солнца", "pos": Vector2(60, -19)},
		{"id": &"colossus", "name": "Храм Колосса", "pos": Vector2(6, -66)},
	],
	&"ice_mountains": [
		{"id": &"fang_post", "name": "Застава Северный Клык", "pos": Vector2(6, 87)},
		{"id": &"wolf_pass", "name": "Волчий перевал", "pos": Vector2(-53, 43)},
		{"id": &"still_lake", "name": "Озеро Тихий Лёд", "pos": Vector2(51, 60)},
		{"id": &"witch_abbey", "name": "Обитель колдунов", "pos": Vector2(9, 17)},
		{"id": &"barrow", "name": "Курган мертвецов", "pos": Vector2(-48, -24)},
		{"id": &"troll_lair", "name": "Логово троллей", "pos": Vector2(64, -17)},
		{"id": &"giant_throne", "name": "Трон Великана", "pos": Vector2(6, -66)},
	],
	&"burning_hell": [
		{"id": &"last_bastion", "name": "Последний оплот", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"ash_waste", "name": "Пепельные пустоши", "pos": Vector2(-52, 44)},
		{"id": &"lava_lakes", "name": "Лавовые озёра", "pos": Vector2(51, 60)},
		{"id": &"titan_bones", "name": "Кости титанов", "pos": Vector2(9, 16)},
		{"id": &"citadel", "name": "Цитадель палачей", "pos": Vector2(-47, -22)},
		{"id": &"altars", "name": "Алтари пепла", "pos": Vector2(62, -19)},
		{"id": &"flame_throne", "name": "Пламенный трон", "pos": Vector2(6, -66)},
	],
	&"sky_kingdom": [
		{"id": &"sky_harbour", "name": "Небесная гавань", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"storm_cliffs", "name": "Грозовые утёсы", "pos": Vector2(-52, 44)},
		{"id": &"cloud_lake", "name": "Облачное озеро", "pos": Vector2(51, 60)},
		{"id": &"golden_ruins", "name": "Золотые руины", "pos": Vector2(9, 16)},
		{"id": &"guardian_bastion", "name": "Бастион стражей", "pos": Vector2(-47, -22)},
		{"id": &"observatory", "name": "Звёздная обсерватория", "pos": Vector2(62, -19)},
		{"id": &"star_temple", "name": "Звёздный храм", "pos": Vector2(6, -66)},
	],
	&"chaos_abyss": [
		{"id": &"rift_camp", "name": "Лагерь у разлома", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"void_wastes", "name": "Пустоши пустоты", "pos": Vector2(-52, 44)},
		{"id": &"poison_pools", "name": "Ядовитые озёра", "pos": Vector2(51, 60)},
		{"id": &"broken_spire", "name": "Расколотый шпиль", "pos": Vector2(9, 16)},
		{"id": &"void_fortress", "name": "Крепость пустоты", "pos": Vector2(-47, -22)},
		{"id": &"chaos_altars", "name": "Алтари хаоса", "pos": Vector2(62, -19), "arrive": Vector2(3, 0)},
		{"id": &"abyss_heart", "name": "Сердце Бездны", "pos": Vector2(6, -66)},
	],
	&"twilight_marsh": [
		{"id": &"stilt_village", "name": "Деревня на сваях", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"rot_bog", "name": "Гнилая трясина", "pos": Vector2(-52, 44)},
		{"id": &"misty_pools", "name": "Туманные заводи", "pos": Vector2(51, 60)},
		{"id": &"sunken_temple", "name": "Затонувший храм", "pos": Vector2(9, 16)},
		{"id": &"troll_lair", "name": "Логово троллей", "pos": Vector2(-47, -22)},
		{"id": &"witch_circle", "name": "Ведьмин круг", "pos": Vector2(62, -19)},
		{"id": &"marsh_heart", "name": "Сердце топей", "pos": Vector2(6, -66)},
	],
	&"crystal_peaks": [
		{"id": &"seekers_post", "name": "Застава искателей", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"shard_fields", "name": "Поля осколков", "pos": Vector2(-52, 44)},
		{"id": &"mirror_lake", "name": "Зеркальное озеро", "pos": Vector2(51, 60)},
		{"id": &"prism_ruins", "name": "Призматические руины", "pos": Vector2(9, 16)},
		{"id": &"golem_forge", "name": "Кузня големов", "pos": Vector2(-47, -22)},
		{"id": &"singing_spires", "name": "Поющие шпили", "pos": Vector2(62, -19)},
		{"id": &"dragon_crown", "name": "Корона дракона", "pos": Vector2(6, -66)},
	],
	&"necropolis": [
		{"id": &"last_chapel", "name": "Последняя часовня", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"bone_fields", "name": "Костяные поля", "pos": Vector2(-52, 44)},
		{"id": &"plague_pools", "name": "Чумные пруды", "pos": Vector2(51, 60)},
		{"id": &"mausoleum_row", "name": "Аллея мавзолеев", "pos": Vector2(9, 16)},
		{"id": &"death_citadel", "name": "Цитадель смерти", "pos": Vector2(-47, -22)},
		{"id": &"lich_obelisks", "name": "Обелиски лича", "pos": Vector2(62, -19)},
		{"id": &"bone_throne", "name": "Трон костей", "pos": Vector2(6, -66)},
	],
	&"astral_wastes": [
		{"id": &"star_haven", "name": "Звёздный приют", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"comet_craters", "name": "Кометные кратеры", "pos": Vector2(-52, 44)},
		{"id": &"nebula_lake", "name": "Озеро туманности", "pos": Vector2(51, 60)},
		{"id": &"observers_ruins", "name": "Руины звездочётов", "pos": Vector2(9, 16)},
		{"id": &"titan_vault", "name": "Хранилище титанов", "pos": Vector2(-47, -22)},
		{"id": &"astral_gates", "name": "Астральные врата", "pos": Vector2(62, -19)},
		{"id": &"leviathan_reach", "name": "Предел левиафана", "pos": Vector2(6, -66)},
	],
	&"eternity_throne": [
		{"id": &"eternity_gate", "name": "Врата Вечности", "pos": Vector2(6, 87), "arrive": Vector2(-3, 0)},
		{"id": &"golden_steppe", "name": "Золотая степь", "pos": Vector2(-52, 44)},
		{"id": &"time_pools", "name": "Озёра времени", "pos": Vector2(51, 60)},
		{"id": &"hall_of_ages", "name": "Зал эпох", "pos": Vector2(9, 16)},
		{"id": &"titan_sanctum", "name": "Святилище титанов", "pos": Vector2(-47, -22)},
		{"id": &"chrono_spires", "name": "Шпили времени", "pos": Vector2(62, -19)},
		{"id": &"throne_summit", "name": "Вершина Престола", "pos": Vector2(6, -66)},
	],
}

const COMBAT_BLOCK := "Нельзя телепортироваться во время боя"


static func stones(region: StringName) -> Array:
	return STONES.get(region, [])


static func hub_key(region: StringName) -> StringName:
	var list := stones(region)
	return StringName("%s/%s" % [region, list[0]["id"]]) if list.size() > 0 else &""


static func stone(region: StringName, id: StringName) -> Dictionary:
	for s: Dictionary in stones(region):
		if s["id"] == id:
			return s
	return {}


## Where the hero appears next to a stone (an optional "arrive" offset keeps
## it clear of nearby houses and props).
static func arrival(st: Dictionary) -> Vector2:
	var p: Vector2 = st["pos"]
	var off: Vector2 = st.get("arrive", Vector2(2.4, 2.4))
	return p + off


static func is_known(region: StringName, id: StringName) -> bool:
	var list := stones(region)
	if list.size() > 0 and list[0]["id"] == id and GameState.unlocked_regions.has(region):
		return true   # region hubs are always reachable
	return GameState.waystones.has(StringName("%s/%s" % [region, id]))


## Moves the hero to a waystone. Returns an error text or "" on success.
static func go(region: StringName, id: StringName) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var world := tree.current_scene
	var pl := tree.get_first_node_in_group(&"player") as Player
	if pl and pl.is_in_combat():
		return COMBAT_BLOCK
	if not GameState.unlocked_regions.has(region):
		return "Регион ещё закрыт"
	if not is_known(region, id):
		return "Этот камень ещё не активирован"
	var st := stone(region, id)
	if st.is_empty():
		return "Камень не найден"
	if world and world.get("region_id") == region and world.has_method("teleport_player"):
		world.call("teleport_player", arrival(st))
		return ""
	var rd := GameDB.get_region(region)
	if rd == null or rd.scene_path == "":
		return "Регион недоступен в этой версии"
	GameState.pending_waystone = StringName("%s/%s" % [region, id])
	GameState.current_region = region
	GameState.position = Vector3.INF
	SaveManager.position_provider = Callable()
	SaveManager.save_game()
	Audio.play(&"blink")
	(tree.root.get_node(^"/root/SceneRouter")).call("goto", rd.scene_path, "Телепортация: %s…" % rd.display_name)
	return ""


## Scene of the region the save is in (falls back to the meadows).
static func region_scene(region: StringName) -> String:
	var rd := GameDB.get_region(region)
	if rd and rd.scene_path != "" and ResourceLoader.exists(rd.scene_path):
		return rd.scene_path
	return "res://scenes/worlds/emerald_meadows.tscn"
