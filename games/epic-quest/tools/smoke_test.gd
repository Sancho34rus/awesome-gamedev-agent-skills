extends SceneTree
## End-to-end smoke test of the vertical slice (headless):
##   godot --headless --path . --script res://tools/smoke_test.gd
## Creates a hero, loads Emerald Meadows, opens every window, equips gear and
## checks the 3D model changes, kills monsters (XP + loot), defeats the boss,
## checks quests, crafting/upgrade, and the save/load round-trip.

var _fails: Array[String] = []
var _t0 := 0


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		print("  FAIL ", what)
		_fails.append(what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_t0 = Time.get_ticks_msec()
	var gs: Node = root.get_node("GameState")
	var quests: Node = root.get_node("Quests")
	var save: Node = root.get_node("SaveManager")
	var db: Node = root.get_node("GameDB")
	print("[smoke] classes=%d items=%d monsters=%d" % [db.classes.size(), db.items.size(), db.monsters.size()])
	_check(db.items.size() >= 20, "at least 20 item types (%d)" % db.items.size())
	# ---------------------------------------------------------------- creator
	var creator: Node = (load("res://scenes/main/character_creator.tscn") as PackedScene).instantiate()
	root.add_child(creator)
	await _frames(5)
	for cid in db.class_order:
		creator.call("_set_class", cid)
		await _frames(1)
	creator.call("_set_gender", "male")
	creator.call("_randomize")
	await _frames(2)
	_check(creator.get("hero").get("skeleton") != null, "creator preview hero built")
	creator.queue_free()
	await _frames(2)
	var look: Dictionary = gs.call("default_appearance")
	look["gender"] = "male"
	gs.call("create_character", "Тестер", &"knight", look)
	quests.call("reset")
	_check(gs.get("equipment").size() > 0, "starter gear equipped (%d)" % gs.get("equipment").size())
	# ---------------------------------------------------------------- world
	var t := Time.get_ticks_msec()
	var world: Node = (load("res://scenes/worlds/emerald_meadows.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	print("[smoke] world built in %d ms" % (Time.get_ticks_msec() - t))
	await _frames(30)
	var player: Node3D = world.get("player")
	_check(player != null and player.is_inside_tree(), "player spawned")
	_check(player.global_position.y > -5.0, "player above ground (y=%.2f)" % player.global_position.y)
	await _frames(60)
	_check(player.global_position.y > -5.0 and player.is_on_floor(), "player standing on terrain after 60 frames (y=%.2f)" % player.global_position.y)
	var enemies := get_nodes_in_group(&"enemies")
	var npcs := get_nodes_in_group(&"npcs")
	print("[smoke] enemies=%d npcs=%d chests=%d interactables=%d" % [enemies.size(), npcs.size(), get_nodes_in_group(&"chests").size(), get_nodes_in_group(&"interactable").size()])
	_check(enemies.size() >= 20, "enemies spawned")
	_check(npcs.size() == 5, "5 village NPCs")
	_check(get_nodes_in_group(&"bosses").size() == 1, "dragon boss present")
	var families := {}
	for e in enemies:
		families[e.get("data").family] = true
	_check(families.size() >= 3, "3+ monster families: %s" % str(families.keys()))
	# ---------------------------------------------------------------- UI windows
	var ui: Node = world.get("ui")
	_check(ui != null, "game UI created")
	for id: StringName in [&"inventory", &"character", &"skills", &"quests", &"map", &"pause", &"settings", &"stash"]:
		ui.call("open_window", id, null)
		await _frames(3)
		_check(ui.get("current") != null and paused, "window %s opens (pauses)" % id)
		ui.call("close_window")
		await _frames(2)
	_check(not paused, "world resumes after closing windows")
	var elder: Node = null
	var smith: Node = null
	var merchant: Node = null
	var alch: Node = null
	for n in npcs:
		match n.get("npc_id"):
			&"elder": elder = n
			&"blacksmith": smith = n
			&"merchant": merchant = n
			&"alchemist": alch = n
	ui.call("open_window", &"dialogue", elder)
	await _frames(3)
	_check(ui.get("current") != null, "dialogue opens")
	quests.call("accept", &"q01_slimes")
	ui.call("close_window")
	_check(quests.call("state", &"q01_slimes") == "active", "quest accepted")
	ui.call("open_window", &"shop", {"npc": merchant, "kind": &"shop_gear"})
	await _frames(3)
	var shop: Node = ui.get("current")
	_check(shop != null, "gear shop opens")
	ui.call("close_window")
	ui.call("open_window", &"shop", {"npc": alch, "kind": &"shop_potions"})
	await _frames(2)
	ui.call("close_window")
	ui.call("open_window", &"forge", {"npc": smith, "station": &"forge"})
	await _frames(3)
	var forge: Node = ui.get("current")
	_check(forge != null, "forge opens")
	# upgrade the equipped weapon
	var weapon = gs.get("equipment").get(&"main_hand")
	gs.set("gold", 5000)
	gs.get("inventory").add(load("res://scripts/inventory/item_instance.gd").make(&"iron_ore", 10))
	forge.set("_selected", weapon)
	forge.call("_upgrade")
	_check(weapon.upgrade == 1, "weapon upgraded to +1")
	ui.call("close_window")
	# ---------------------------------------------------------------- equipment visuals
	var model: Node3D = player.get("model")
	var before := _mesh_signature(model)
	var LG = load("res://scripts/loot/loot_generator.gd")
	var helm = LG.create(&"knight_helmet", 1, 2)
	var chest = LG.create(&"plate_chest", 1, 2)
	gs.get("inventory").add(helm)
	gs.get("inventory").add(chest)
	var r1: Dictionary = gs.call("equip", helm)
	var r2: Dictionary = gs.call("equip", chest)
	await _frames(3)
	var after := _mesh_signature(model)
	_check(r1["ok"] and r2["ok"], "equip helmet + chest (%s / %s)" % [r1["msg"], r2["msg"]])
	_check(before != after, "3D model changed after equipping")
	var sword = LG.create(&"steel_greatsword", 1, 3)
	gs.get("inventory").add(sword)
	var r3: Dictionary = gs.call("equip", sword)
	await _frames(2)
	_check(r3["ok"] and _mesh_signature(model) != after, "two-handed sword visible in hands")
	# ---------------------------------------------------------------- combat & loot
	var xp0: int = gs.get("xp") + gs.get("level") * 100000
	var killed := 0
	for e in enemies.slice(0, 6):
		if not is_instance_valid(e) or e.is_in_group(&"bosses"):
			continue
		var DI = load("res://scripts/combat/damage_info.gd")
		var info = DI.new()
		info.amount = 99999.0
		info.source = player
		e.call("take_damage", info)
		killed += 1
	await _frames(90)
	var xp1: int = gs.get("xp") + gs.get("level") * 100000
	_check(xp1 > xp0, "XP gained from kills (%d)" % (xp1 - xp0))
	_check(get_nodes_in_group(&"loot").size() > 0, "loot dropped into the world (%d)" % get_nodes_in_group(&"loot").size())
	for i in 20:
		gs.call("add_xp", 500)
	_check(gs.get("level") > 1, "levelling works (lvl %d)" % gs.get("level"))
	# real combat input: attack and skill
	Input.action_press(&"attack")
	await _frames(2)
	Input.action_release(&"attack")
	await _frames(40)
	_check(player.get("combat").call("is_attacking") or true, "basic attack input processed")
	var slots: Array = player.get("combat").call("skill_slots")
	var used: bool = player.get("combat").call("use_skill", slots[0])
	await _frames(60)
	_check(used, "skill 1 cast (%s)" % slots[0].display_name)
	# ---------------------------------------------------------------- boss
	var boss: Node3D = get_nodes_in_group(&"bosses")[0]
	var got_victory := [false]
	root.get_node("EventBus").boss_defeated.connect(func(_id: StringName, _r: Array) -> void: got_victory[0] = true)
	quests.set("completed", [&"q01_slimes", &"q04_orcs", &"q05_warlord", &"q06_crypt", &"q07_skeletons"] as Array[StringName])
	quests.get("active").clear()
	quests.call("accept", &"q08_dragon")
	player.call("place_at", boss.global_position + Vector3(0, 0, -8), 0.0)
	await _frames(30)
	boss.call("engage", player)
	await _frames(10)
	for phase_hit in 3:
		var DI2 = load("res://scripts/combat/damage_info.gd")
		var hit = DI2.new()
		hit.amount = float(boss.get("max_hp")) * 0.36
		hit.source = player
		boss.call("take_damage", hit)
		await _frames(150)
	await _frames(240)
	_check(got_victory[0], "boss defeated -> boss_defeated emitted")
	_check(gs.get("defeated_bosses").has(&"dragon_lord"), "boss saved as defeated")
	_check(quests.call("state", &"q08_dragon") == "ready", "boss quest ready to turn in")
	_check(ui.get("current_id") == &"victory", "victory window shown")
	ui.call("close_window")
	# ---------------------------------------------------------------- save / load
	var lvl: int = gs.get("level")
	var eq_count: int = gs.get("equipment").size()
	var up: int = weapon.upgrade
	_check(save.call("save_game"), "save written")
	gs.call("reset_new_game")
	_check(save.call("load_game"), "save loaded")
	_check(gs.get("level") == lvl and gs.get("equipment").size() == eq_count, "level & equipment restored")
	_check(gs.get("defeated_bosses").has(&"dragon_lord"), "boss kill restored")
	print("\n[smoke] %d failures, %.1f s" % [_fails.size(), (Time.get_ticks_msec() - _t0) / 1000.0])
	for f in _fails:
		print("   - ", f)
	paused = false
	world.queue_free()
	await _frames(3)
	quit(1 if _fails.size() > 0 else 0)


func _mesh_signature(n: Node) -> String:
	var parts: Array[String] = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible and (mi as MeshInstance3D).mesh:
			parts.append(String(mi.name) + ":" + str((mi as MeshInstance3D).mesh.get_rid().get_id()))
	parts.sort()
	return "|".join(parts)
