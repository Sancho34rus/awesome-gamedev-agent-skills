extends Node
## Systems test (see systems_test.gd): every class in combat with every skill,
## every item, the whole quest chain through dialogue, talents, selling and
## buyback, salvage, crafting, alchemy, stash, chests, font glyph coverage,
## icons, and a combat soak against live monster AI.
## Any engine/script error logged during the run counts as a failure.

const WORLD := "res://scenes/worlds/emerald_meadows.tscn"

var _fails: Array[String] = []
var _checks := 0
var _t0 := 0
var _log: ErrLog


class ErrLog extends Logger:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var _m := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		var msg := "%s | %s:%d %s" % [rationale if rationale != "" else code, file.get_file(), line, function]
		# dummy (headless) renderer has no real materials; not a game bug
		if function == "material_get_instance_shader_parameters":
			return
		_m.lock()
		if error_type == ERROR_TYPE_WARNING:
			warnings.append(msg)
		else:
			errors.append(msg)
		_m.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take_errors() -> Array[String]:
		_m.lock()
		var e := errors.duplicate()
		errors.clear()
		_m.unlock()
		return e


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size = Vector2i(1600, 900)
	_log = ErrLog.new()
	OS.add_logger(_log)
	_run.call_deferred()


# ------------------------------------------------------------------ helpers
## `--only=a,b,c` runs several sections; an empty filter runs everything.
func _want(only: String, names: Array) -> bool:
	if only == "":
		return true
	for part in only.split(","):
		if part.strip_edges() in names:
			return true
	return false


func _check(cond: bool, what: String) -> void:
	_checks += 1
	if cond:
		print("  ok   ", what)
	else:
		print("  FAIL ", what)
		_fails.append(what)


func _no_errors(stage: String) -> void:
	var e := _log.take_errors()
	_check(e.is_empty(), "no engine/script errors during %s%s" % [stage, "" if e.is_empty() else ": " + str(e.size())])
	for m in e.slice(0, 8):
		print("       ! ", m)


func _section(t: String) -> void:
	print("\n== ", t)
	var scene := get_tree().current_scene
	var ui: Node = scene.get("ui") if scene != null and &"ui" in scene else null
	if get_tree().paused or (ui != null and ui.get("current") != null):
		print("       (tree paused=%s, open window=%s; closing)" % [get_tree().paused, ui.get("current_id") if ui else "?"])
		if ui != null and ui.get("current") != null:
			ui.call("close_window")
		get_tree().paused = false


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _button(text: String, from: Node) -> Button:
	for b in from.find_children("*", "Button", true, false):
		var btn := b as Button
		if (btn.text.begins_with(text) or String(btn.get_meta(&"label", "")).begins_with(text)) and btn.is_visible_in_tree() and not btn.disabled and not btn.is_queued_for_deletion():
			return btn
	return null


func _press(text: String, from: Node) -> bool:
	var b := _button(text, from)
	if b == null:
		print("       (button '%s' not found)" % text)
		return false
	b.pressed.emit()
	return true


func _slots_with_items(w: Node) -> Array:
	return w.find_children("*", "Control", true, false).filter(func(c: Node) -> bool:
		return c is ItemSlot and (c as ItemSlot).item != null and (c as Control).is_visible_in_tree())


func _hp_near(p: Node3D, r: float) -> float:
	var t := 0.0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var en := e as Enemy
		if en and not en.is_dead() and en.global_position.distance_to(p.global_position) < r:
			t += en.hp
	return t


func _npc(id: StringName) -> Npc:
	for n in get_tree().get_nodes_in_group(&"npcs"):
		if n.get("npc_id") == id:
			return n
	return null


func _load_world() -> Node:
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
		await _frames(2)
	get_tree().change_scene_to_file(WORLD)
	for i in 600:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs and cs.scene_file_path == WORLD and cs.get("player") != null:
			break
	await _frames(30)
	return get_tree().current_scene


func _new_hero(cid: StringName, lvl: int) -> void:
	var look := GameState.default_appearance()
	GameState.create_character("Тест", cid, look)
	Quests.reset()
	while GameState.level < lvl:
		GameState.add_xp(5000)


func _nearest_enemy(p: Node3D, exclude_boss := true) -> Enemy:
	var best: Enemy = null
	var bd := INF
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var en := e as Enemy
		if en == null or en.is_dead() or (exclude_boss and en.is_in_group(&"bosses")):
			continue
		var d := en.global_position.distance_to(p.global_position)
		if en.state == Enemy.State.RETURN:
			d += 1000.0   # leashed monsters evade hits; prefer ones that fight
		if d < bd:
			bd = d
			best = en
	return best


# ------------------------------------------------------------------ run
func _run() -> void:
	_t0 = Time.get_ticks_msec()
	SaveManager.save_path = "user://systems_save.json"
	SaveManager.backup_path = "user://systems_save.bak.json"
	SaveManager.delete_save()
	Settings.path = "user://systems_settings.cfg"
	# optional: `-- --only=soak` (or fonts, items, classes, quests, talents, trade, chests)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	if _want(only, ["", "fonts"]):
		var turned := CombatMath.turn_towards(Vector3(0, 0, 1), Vector3(0, 0, -1), 0.5)
		var turned2 := CombatMath.turn_towards(Vector3(0.0001, 0, 1), Vector3(-0.0001, 0, -1), 1.0)
		_check(is_equal_approx(turned.length(), 1.0) and absf(turned.z) < 0.01 and turned2.distance_to(Vector3(0, 0, -1)) < 0.01, "turning to the opposite direction is stable")
		_fonts_and_icons()
		_no_errors("font/icon checks")
	if _want(only, ["", "items"]):
		await _items()
		_no_errors("item checks")
	if _want(only, ["", "classes"]):
		for cid: StringName in GameDB.class_order:
			await _class_combat(cid)
	if _want(only, ["", "quests", "talents", "trade", "chests"]):
		await _quest_chain()
	if _want(only, ["", "talents"]):
		await _talents()
	if _want(only, ["", "trade"]):
		await _trade_and_craft()
	if _want(only, ["", "chests"]):
		await _chests()
	if _want(only, ["", "soak"]):
		await _soak()
	if _want(only, ["", "presets"]):
		await _preset_parity()
	if _want(only, ["", "keys"]):
		await _key_rebinding()
	if _want(only, ["", "saves"]):
		await _save_robustness()
	if _want(only, ["", "auto"]):
		await _auto_hunt_and_loot()
	if _want(only, ["", "auto", "detour"]):
		await _auto_detour()
	if _want(only, ["", "travel"]):
		await _travel_and_forest()
	if _want(only, ["", "regions"]):
		await _high_regions()
	if _want(only, ["", "round"]):
		await _feedback_round()
	if _want(only, ["", "farm"]):
		await _farm_dungeons()
	if _want(only, ["", "craft"]):
		await _workshop_and_professions()
	if _want(only, ["", "mouse"]):
		await _mouse_controls()
	if _want(only, ["", "gfx"]):
		await _gfx_round()
	if _want(only, ["", "art"]):
		await _art_round()
	if _want(only, ["", "v17", "balance"]):
		await _v17_round()
	if _want(only, ["", "heroes"]):
		await _heroes_round()
	if _want(only, ["", "spells"]):
		await _spells_round()
	_finish()


# ------------------------------------------------------------------ auto-hunt around a wall
func _auto_detour() -> void:
	_section("Auto-hunt walks around obstacles")
	_new_hero(&"knight", 12)
	var world := await _load_world()
	var player: Player = world.get("player")
	# out in the northern fields, away from the village fence
	player.place_at(Vector3(0, float(world.call("ground", 0.0, -52.0)) + 0.3, -52), 0.0)
	await _frames(4)
	var e := _nearest_enemy(player)
	_check(e != null, "a monster to walk to")
	if e == null:
		return
	e.process_mode = Node.PROCESS_MODE_DISABLED   # it waits behind the wall
	# the rest of the meadows sleeps, so the hero only has this one to go for
	var others: Array[Node] = []
	for o in get_tree().get_nodes_in_group(&"enemies"):
		if o != e:
			others.append(o)
			o.remove_from_group(&"enemies")
			o.process_mode = Node.PROCESS_MODE_DISABLED
	var fwd := (e.global_position - player.global_position) * Vector3(1, 0, 1)
	fwd = fwd.normalized()
	var start := e.global_position - fwd * 12.0
	start.y = float(world.call("ground", start.x, start.z)) + 0.3
	player.place_at(start, rad_to_deg(atan2(-fwd.x, -fwd.z)))
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 4.0, 9.0)
	cs.shape = box
	wall.add_child(cs)
	world.add_child(wall)
	var wp := e.global_position - fwd * 6.0
	wall.global_transform = Transform3D(Basis.looking_at(Vector3(-fwd.z, 0, fwd.x), Vector3.UP), Vector3(wp.x, float(world.call("ground", wp.x, wp.z)) + 1.5, wp.z))
	await _frames(4)
	await _key_tap(KEY_H)
	var passed := false
	for i in 900:
		await get_tree().process_frame
		player.heal(99999.0, false)
		if is_instance_valid(e) and (player.global_position - wp).dot(fwd) > 0.8 and player.global_position.distance_to(e.global_position) < 6.5:
			passed = true
			break
	if not passed:
		print("       (debug: start %s wall %s monster %s %s foe %s)" % [start, wp, e.global_position if is_instance_valid(e) else Vector3.ZERO,
			e.data.id if is_instance_valid(e) else "-", player.auto_hunt.foe])
	_check(passed, "auto-hunt walks around a wall to the monster behind it (hero at %s)" % player.global_position)
	if GameState.auto_hunt:
		await _key_tap(KEY_H)
	wall.queue_free()
	if is_instance_valid(e):
		e.process_mode = Node.PROCESS_MODE_INHERIT
	for o in others:
		if is_instance_valid(o):
			o.add_to_group(&"enemies")
			o.process_mode = Node.PROCESS_MODE_INHERIT
	_no_errors("auto-hunt detour")


# ------------------------------------------------------------------ waystones + the second region
func _wait_scene(path: String) -> Node:
	for i in 900:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs and cs.scene_file_path == path and cs.get("player") != null and cs.is_node_ready():
			break
	await _frames(30)
	return get_tree().current_scene


func _stones_valid(world: Node, region: StringName, edge: float) -> void:
	var bad: Array[String] = []
	var terrain: TerrainBuilder = world.get("terrain")
	for st: Dictionary in Travel.stones(region):
		var p: Vector2 = st["pos"]
		var g: float = world.call("ground", p.x, p.y)
		if absf(p.x) > edge or absf(p.y) > edge:
			bad.append("%s outside" % st["id"])
		elif g < terrain.water_level + 0.15:
			bad.append("%s under water" % st["id"])
		elif terrain.path_distance(p.x, p.y) < 2.6:
			bad.append("%s on the road" % st["id"])
		else:
			# the arrival spot next to the stone must be free of props and trees
			var q := PhysicsShapeQueryParameters3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 0.6
			q.shape = sph
			q.collision_mask = 1
			var arr := Travel.arrival(st)
			q.transform = Transform3D(Basis.IDENTITY, Vector3(arr.x, float(world.call("ground", arr.x, arr.y)) + 1.1, arr.y))
			var space := (world as Node3D).get_world_3d().direct_space_state
			if space.intersect_shape(q, 4).size() > 0:
				var free: Array[String] = []
				for k in 8:
					var off := Vector2.from_angle(TAU * k / 8.0) * 3.0
					var fp := p + off
					q.transform = Transform3D(Basis.IDENTITY, Vector3(fp.x, float(world.call("ground", fp.x, fp.y)) + 1.1, fp.y))
					if space.intersect_shape(q, 4).is_empty():
						free.append(str(off.snappedf(0.1)))
				bad.append("%s arrival blocked (free offsets: %s)" % [st["id"], " ".join(free)])
	_check(bad.is_empty(), "%s: %d waystones on dry land beside the roads%s" % [region, Travel.stones(region).size(), "" if bad.is_empty() else ": " + ", ".join(bad)])
	var nodes := get_tree().get_nodes_in_group(&"waystone")
	_check(nodes.size() == Travel.stones(region).size(), "%s: every waystone is built (%d)" % [region, nodes.size()])
	var pois := (world.get("map_pois") as Array).filter(func(d: Dictionary) -> bool: return d.get("kind") == &"waystone")
	_check(pois.size() == nodes.size(), "%s: waystones are on the map (%d)" % [region, pois.size()])


func _travel_and_forest() -> void:
	_section("Waystones, teleport and the Enchanted Forest")
	_new_hero(&"druid", 1)
	# druid loot: smart drops are always usable, and include weapons and off-hands
	var kinds := {}
	var unusable := 0
	for i in 400:
		var d := LootGenerator.pick_equipment(6, &"", 1)
		if d == null:
			continue
		if not LootGenerator.usable_by_hero(d):
			unusable += 1
		if d.slot == &"main_hand" or d.slot == &"off_hand":
			kinds[String(d.weapon_type)] = true
	_check(unusable == 0, "smart loot only rolls gear the druid can use (%d unusable)" % unusable)
	_check(kinds.has("staff") and kinds.has("wand") and kinds.has("shield") and kinds.has("tome"), "druids get staves, wands, shields and tomes (%s)" % ", ".join(kinds.keys()))
	_check(LootGenerator.pick_equipment(1, &"", 1) != null, "smart loot has a fallback at level 1")
	var world := await _load_world()
	var player: Player = world.get("player")
	var ui: Node = world.get("ui")
	_stones_valid(world, &"emerald_meadows", 210.0)
	var in_town := world.find_children("*", "EnemySpawner", true, false).filter(func(sp: Node) -> bool:
		var p3 := (sp as Node3D).global_position
		return Vector2(p3.x, p3.z).length() - float(sp.get("radius")) < 37.0)
	_check(in_town.is_empty(), "no monster pack spawns inside the village fence (%d)" % in_town.size())
	_check(Travel.is_known(&"emerald_meadows", &"dubrava") and not Travel.is_known(&"emerald_meadows", &"crypt"), "only the village stone is known at first")
	_check(Travel.go(&"emerald_meadows", &"crypt") != "", "an unknown stone refuses travel")
	# walking up to a stone attunes it
	var crypt := Travel.stone(&"emerald_meadows", &"crypt")
	var cp: Vector2 = crypt["pos"]
	player.place_at(Vector3(cp.x + 3.0, float(world.call("ground", cp.x + 3.0, cp.y + 3.0)) + 0.2, cp.y + 3.0), 0.0)
	await _secs(1.5)
	_check(Travel.is_known(&"emerald_meadows", &"crypt"), "walking up to a stone attunes it")
	_check(GameState.unlocked_regions.has(&"emerald_meadows") and not GameState.unlocked_regions.has(&"enchanted_forest"), "the forest is closed at level 1")
	_check(Travel.go(&"enchanted_forest", &"ranger_camp") != "", "a closed region refuses travel")
	# same-region teleport from the waystone UI
	var dub := Travel.stone(&"emerald_meadows", &"dubrava")
	var dp: Vector2 = dub["pos"]
	var stone_node: Node3D = null
	for w in get_tree().get_nodes_in_group(&"waystone"):
		if w.get("stone_id") == &"crypt":
			stone_node = w
	_check(stone_node != null, "crypt waystone node exists")
	if stone_node:
		(stone_node as Interactable).interact(player)
		await _frames(4)
		var tw: Node = ui.get("current")
		_check(tw != null and String(tw.get_script().resource_path).ends_with("teleport_window.gd"), "using a waystone opens the teleport window")
		var here: Button = tw.find_child("TP_emerald_meadows_crypt", true, false) as Button if tw else null
		_check(here != null and here.disabled and here.text.contains("(здесь)"), "the stone you stand at is marked and disabled")
		var locked: Button = tw.find_child("TP_emerald_meadows_outpost", true, false) as Button if tw else null
		_check(locked != null and locked.disabled and locked.text.begins_with("◇"), "unvisited stones are locked")
		_check(_press("◆ Дубрава", tw), "teleport window lists the village stone")
		await _secs(1.0)
		if ui.get("current"):
			ui.call("close_window")
	_check(Vector2(player.global_position.x, player.global_position.z).distance_to(dp) < 5.0, "teleported back to Дубрава (%.1f m)" % Vector2(player.global_position.x, player.global_position.z).distance_to(dp))
	# levelling up opens the forest; travel there
	while GameState.level < 8:
		GameState.add_xp(5000)
	GameState.refresh_region_unlocks()
	_check(GameState.unlocked_regions.has(&"enchanted_forest"), "the forest opens at level %d" % GameDB.get_region(&"enchanted_forest").min_level)
	_check(Travel.is_known(&"enchanted_forest", &"ranger_camp"), "the forest hub stone is known once the region opens")
	var err := Travel.go(&"enchanted_forest", &"ranger_camp")
	_check(err == "", "travel to the forest starts (%s)" % err)
	const FOREST := "res://scenes/worlds/enchanted_forest.tscn"
	world = await _wait_scene(FOREST)
	_check(world != null and world.scene_file_path == FOREST, "the Enchanted Forest scene loads")
	if world == null or world.scene_file_path != FOREST:
		return
	_no_errors("forest load")
	player = world.get("player")
	ui = world.get("ui")
	var hub: Vector2 = Travel.stone(&"enchanted_forest", &"ranger_camp")["pos"]
	var arrive := Vector2(player.global_position.x, player.global_position.z)
	_check(arrive.distance_to(hub) < 5.0, "arrived next to the ranger camp stone (%.1f m)" % arrive.distance_to(hub))
	_check(player.global_position.y > float(world.call("ground", arrive.x, arrive.y)) - 0.5, "the hero stands on the forest ground")
	_check(GameState.current_region == &"enchanted_forest" and world.get("region_id") == &"enchanted_forest", "current region is the forest")
	_stones_valid(world, &"enchanted_forest", 120.0)
	for id: StringName in [&"ranger", &"forest_trader", &"forest_druid"]:
		_check(_npc(id) != null, "forest NPC %s is in the camp" % id)
	var spawners := world.find_children("*", "EnemySpawner", true, false)
	_check(spawners.size() >= 14, "the forest has many monster packs (%d spawners)" % spawners.size())
	_check(spawners.any(func(sp: Node) -> bool: return sp.get("boss") == true and (sp.get("monsters") as PackedStringArray).has("gloomwing")), "Мрачнокрыл waits in the marsh")
	await _secs(2.0)
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	_check(enemies.size() >= 30, "forest monsters spawned (%d)" % enemies.size())
	var families := {}
	for e in enemies:
		var en := e as Enemy
		if en and en.data:
			families[en.data.family] = true
	_check(families.size() >= 4, "several monster families in the forest (%s)" % ", ".join(families.keys().map(func(k: Variant) -> String: return String(k))))
	# blessings from the grove druid
	var druid := _npc(&"forest_druid")
	if druid:
		GameState.add_gold(5000)
		player.place_at(druid.global_position + Vector3(0, 0, 2.0), PI)
		await _frames(3)
		druid.interact(player)
		await _frames(3)
		_check(_press("➤ Получить благословения", ui.get("current")), "the grove druid offers blessings")
		await _frames(3)
		var buy_all := _button("✦ Все благословения", ui.get("current"))
		_check(buy_all != null, "the grove druid sells blessings")
		if buy_all:
			buy_all.pressed.emit()
			await _frames(3)
		_check(GameState.blessings.size() == Blessings.DEFS.size(), "all blessings bought in the forest (%d)" % GameState.blessings.size())
		if ui.get("current"):
			ui.call("close_window")
	# the ranger's quests
	await _do_quests([&"q12_forest_wolves", &"q13_ruins", &"q14_gloomwing"] as Array[StringName], ui, player)
	_check(Quests.state(&"q14_gloomwing") == "done", "the forest quest line is finished")
	# teleport inside the forest to an attuned stone
	GameState.waystones.append(&"enchanted_forest/elven_ruins")
	err = Travel.go(&"enchanted_forest", &"elven_ruins")
	await _secs(1.0)
	var ruins: Vector2 = Travel.stone(&"enchanted_forest", &"elven_ruins")["pos"]
	_check(err == "" and Vector2(player.global_position.x, player.global_position.z).distance_to(ruins) < 5.0, "teleport inside the forest works")
	# the save remembers the region; Continue would load the forest
	SaveManager.save_game()
	GameState.current_region = &"emerald_meadows"
	_check(SaveManager.load_game() and GameState.current_region == &"enchanted_forest", "the save remembers the forest")
	_check(Travel.region_scene(GameState.current_region) == FOREST, "Continue loads the forest scene")
	# and back home
	err = Travel.go(&"emerald_meadows", &"dubrava")
	_check(err == "", "travel back to the meadows starts (%s)" % err)
	world = await _wait_scene(WORLD)
	_check(world != null and world.scene_file_path == WORLD, "back in Emerald Meadows")
	if world:
		player = world.get("player")
		_check(Vector2(player.global_position.x, player.global_position.z).distance_to(dp) < 5.0, "arrived at the Дубрава stone")
	_no_errors("travel")


# ------------------------------------------------------------------ smooth models, loot looks, druid shield
func _gfx_round() -> void:
	_section("Smooth models, item-shaped loot, staff + shield, graphics presets")
	# a druid (and a mage) holds a staff in one hand, so a shield or tome fits
	_new_hero(&"druid", 12)
	var staff := ItemInstance.make(&"ancient_oak_staff", 1)
	var shield := ItemInstance.make(&"bark_shield", 1)
	GameState.inventory.add(staff)
	GameState.inventory.add(shield)
	var r1: Dictionary = GameState.equip(staff)
	var r2: Dictionary = GameState.equip(shield)
	_check(bool(r1.get("ok", false)) and bool(r2.get("ok", false)) and GameState.equipped_in(&"off_hand") == shield and GameState.equipped_in(&"main_hand") == staff,
		"druid wears a staff and a bark shield together (%s / %s)" % [r1.get("msg", ""), r2.get("msg", "")])
	_new_hero(&"knight", 12)
	var gs := ItemInstance.make(&"steel_greatsword", 1)
	GameState.inventory.add(gs)
	GameState.equip(gs)
	var sh2 := ItemInstance.make(&"spiked_shield", 1)
	_check(not bool(GameState.can_equip(sh2).get("ok", true)), "a greatsword still takes both hands")
	# rank gear: the tooltip names the rank, high ranks need the level
	var r5 := ItemInstance.make(&"iron_sword_r5", 1)
	_check(r5 != null and r5.data().rank == 5 and not bool(GameState.can_equip(r5).get("ok", true)), "rank V sword exists and needs its level")
	if r5:
		_check(ItemTooltip.describe(r5, false).contains("Ранг V"), "tooltip shows the rank")
	# models: the wolf is subdivided and smooth-shaded
	var wolf := ModelLibrary.template("res://assets/models/monsters/Wolf.glb")
	var tris := 0
	for mi in ModelLibrary.meshes(wolf):
		for si in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_check(tris >= 2000, "monster models are smoothed at import (wolf %d triangles)" % tris)
	var knight := ModelLibrary.template("res://assets/models/characters/Knight.glb")
	var body := knight.find_child("Knight_Body", true, false) as MeshInstance3D
	_check(body != null and body.skin != null and (body.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES] as PackedInt32Array).size() > 0, "smoothed hero parts keep their skin weights")
	# in the world: monsters get the creature material and a contact shadow
	_new_hero(&"archer", 4)
	var world := await _load_world()
	var player: Player = world.get("player")
	await _secs(1.0)
	var en := _nearest_enemy(player)
	_check(en != null and en.find_child("ContactShadow", false, false) != null and player.find_child("ContactShadow", false, false) != null, "hero and monsters stand on a soft contact shadow")
	if en:
		var rim := false
		for mi2 in ModelLibrary.meshes(en):
			var m := mi2.get_active_material(0) as ShaderMaterial
			if m and m.shader and m.shader.resource_path == ModelLibrary.CREATURE_SHADER and _fparam(m, &"rim_amount") > 0.0:
				rim = true
		_check(rim, "monsters use the rim-lit creature material")
	# loot lies on the ground as the item itself, not a coloured ring
	var it := LootGenerator.create(&"iron_sword", 4, Rarity.EPIC)
	var drop := LootDrop.spawn_item(player.global_position + Vector3(2, 1, 0), it)
	await _secs(1.0)
	var meshes := ModelLibrary.meshes(drop)
	var beam_ok := false
	var model_ok := false
	for mi3 in meshes:
		if mi3.mesh is QuadMesh and mi3.material_override is ShaderMaterial:
			beam_ok = true
		if mi3.material_overlay != null and not (mi3.mesh is PrimitiveMesh):
			model_ok = true
	_check(model_ok, "a dropped sword shows the sword model with a rarity outline")
	_check(beam_ok and not meshes.any(func(x: MeshInstance3D) -> bool: return x.mesh is CylinderMesh), "the rarity ray is a camera-facing pillar, no cylinder ring")
	var b := ModelLibrary.bounds(drop)
	_check(b.size.length() > 0.9, "the dropped item is big enough to recognise (%.2f m)" % b.size.length())
	drop.queue_free()
	# graphics presets: smoothing and LOD keep characters round on phones
	var q0 := Settings.quality
	Settings.apply_preset(1)
	await _frames(2)
	var vp := get_viewport()
	_check(vp.msaa_3d == Viewport.MSAA_2X and vp.mesh_lod_threshold <= 1.5, "medium preset: MSAA x2 and fine mesh LOD")
	Settings.apply_preset(q0)
	_no_errors("gfx round")


# ------------------------------------------------------------------ art update: icons, AO, creature looks, ranks, bestiary
func _art_round() -> void:
	_section("Painted icons, baked AO, creature materials, rank finish, bestiary")
	# --- baked ambient occlusion in vertex colours (heroes, monsters, weapons)
	for path: String in ["res://assets/models/characters/Knight.glb", "res://assets/models/monsters/Dragon.glb", "res://assets/models/weapons/sword_1handed.glb"]:
		var tpl := ModelLibrary.template(path)
		var lo := 1.0
		var hi := 0.0
		var n := 0
		var vc := true
		for mi in ModelLibrary.meshes(tpl):
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				var cols: Variant = arr[Mesh.ARRAY_COLOR]
				if cols == null:
					continue
				for c: Color in (cols as PackedColorArray):
					lo = minf(lo, c.r)
					hi = maxf(hi, c.r)
					n += 1
				var sm := mi.mesh.surface_get_material(si) as StandardMaterial3D
				if sm and not sm.vertex_color_use_as_albedo:
					vc = false
		_check(n > 0 and lo < 0.85 and hi > 0.95, "%s: AO baked into vertex colours (%d verts, %.2f..%.2f)" % [path.get_file(), n, lo, hi])
		_check(vc, "%s: imported materials multiply albedo by the baked AO" % path.get_file())
	# --- shaders compile (the dummy renderer still parses them)
	var cs := load(ModelLibrary.CREATURE_SHADER) as Shader
	var hs := load("res://assets/shaders/hero_part.gdshader") as Shader
	var cu := cs.get_shader_uniform_list().map(func(u: Dictionary) -> String: return str(u["name"]))
	var hu := hs.get_shader_uniform_list().map(func(u: Dictionary) -> String: return str(u["name"]))
	_check(cu.has("kind") and cu.has("glow_strength") and cu.has("detail"), "creature shader compiles (%d uniforms)" % cu.size())
	_check(hu.has("rank") and hu.has("rank_color") and hu.has("ao_amount"), "hero shader compiles with the rank finish (%d uniforms)" % hu.size())
	# --- material kinds per surface and family
	var kinds := {}
	for pair: Array in [["res://assets/models/monsters/Wolf.glb", &"wolf"], ["res://assets/models/monsters/Dragon.glb", &"dragon"],
			["res://assets/models/monsters/GreenBlob.glb", &"slime"], ["res://assets/models/monsters/Orc.glb", &"orc"],
			["res://assets/models/characters/Skeleton_Warrior.glb", &"skeleton"]]:
		var tpl2 := ModelLibrary.template(pair[0])
		for mi in ModelLibrary.meshes(tpl2):
			for si in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(si) as StandardMaterial3D
				if sm:
					kinds["%s/%s" % [pair[1], sm.resource_name]] = ModelLibrary.creature_kind(sm, pair[1])
	_check(kinds.get("wolf/Wolf", -1) == ModelLibrary.Kind.FUR, "wolves get fur")
	_check(kinds.get("dragon/Dragon_Main", -1) == ModelLibrary.Kind.SCALES and kinds.get("dragon/Dragon_Horn", -1) == ModelLibrary.Kind.BONE, "dragons get scales and bone horns")
	_check(kinds.get("slime/Green_Main", -1) == ModelLibrary.Kind.SLIME and kinds.get("slime/Eye_White", -1) == ModelLibrary.Kind.EYE, "slimes get gel and glassy eyes")
	_check(kinds.get("orc/Orc_Main", -1) == ModelLibrary.Kind.SKIN and kinds.get("orc/Metal", -1) == ModelLibrary.Kind.METAL and kinds.get("orc/Gold", -1) == ModelLibrary.Kind.GOLD, "orcs get hide, steel and gold")
	_check(kinds.values().has(ModelLibrary.Kind.BONE_TEX), "skeletons get textured bone")
	# --- in the world: monster materials, glowing elite eyes, hero rank finish
	_new_hero(&"knight", 40)
	var r3 := ItemInstance.make(&"iron_sword_r3", 1)
	GameState.inventory.add(r3)
	var eq: Dictionary = GameState.equip(r3)
	_check(bool(eq.get("ok", false)), "a level-40 knight wears a rank III sword (%s)" % eq.get("msg", ""))
	var world := await _load_world()
	var player: Player = world.get("player")
	await _secs(1.0)
	var ranked := false
	for mi in ModelLibrary.meshes(player.model):
		for si in (mi.mesh.get_surface_count() if mi.mesh else 0):
			var m := mi.get_surface_override_material(si) as ShaderMaterial
			if m and _fparam(m, &"rank") == 3.0:
				ranked = true
	_check(ranked, "the rank III sword in the hero's hand carries the rune finish")
	# the same finish on a rank III sword lying on the ground; a plain one keeps its materials
	var drop := LootDrop.spawn_item(player.global_position + Vector3(1.5, 0.5, 0), ItemInstance.make(&"iron_sword_r3", 1))
	var plain_drop := LootDrop.spawn_item(player.global_position + Vector3(-1.5, 0.5, 0), ItemInstance.make(&"iron_sword", 1))
	await _frames(3)
	var drop_rank := 0.0
	for mi in ModelLibrary.meshes(drop):
		for si in (mi.mesh.get_surface_count() if mi.mesh else 0):
			var m := mi.get_surface_override_material(si) as ShaderMaterial
			if m:
				drop_rank = maxf(drop_rank, _fparam(m, &"rank"))
	var plain_shader := false
	for mi in ModelLibrary.meshes(plain_drop):
		for si in (mi.mesh.get_surface_count() if mi.mesh else 0):
			if mi.get_surface_override_material(si) is ShaderMaterial:
				plain_shader = true
	_check(drop_rank == 3.0 and not plain_shader, "a rank III sword on the ground shows its runes, a rank I one stays plain")
	drop.queue_free()
	plain_drop.queue_free()
	var en := _nearest_enemy(player)
	var creature := false
	var patterned := false
	if en:
		for mi in ModelLibrary.meshes(en):
			var m := mi.get_active_material(0) as ShaderMaterial
			if m and m.shader and m.shader.resource_path == ModelLibrary.CREATURE_SHADER:
				creature = true
			var ps: Variant = mi.get_instance_shader_parameter(&"pattern_scale")
			if ps != null and float(ps) > 0.0:
				patterned = true
	_check(creature and patterned, "monsters wear the procedural creature material with a per-mesh pattern scale")
	var eye_src: StandardMaterial3D = null
	for mi in ModelLibrary.meshes(ModelLibrary.template("res://assets/models/monsters/GreenBlob.glb")):
		for si in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(si) as StandardMaterial3D
			if sm and sm.resource_name.contains("Eye"):
				eye_src = sm
	if eye_src:
		var elite := ModelLibrary.creature_material(eye_src, Color.WHITE, 0.0, &"slime", Color(1, 0.7, 0.2), 1.4) as ShaderMaterial
		var plain := ModelLibrary.creature_material(eye_src, Color.WHITE, 0.0, &"slime") as ShaderMaterial
		_check(_fparam(elite, &"glow_strength") > 1.0 and _fparam(plain, &"glow_strength") == 0.0, "elite and boss eyes glow, ordinary ones do not")
	var q0 := Settings.quality
	Settings.quality = 0
	_check(ModelLibrary.creature_detail() == 0.0, "low graphics keep creatures flat (cheap on weak phones)")
	Settings.quality = q0
	# --- bestiary: kills, ranks, rewards, damage bonus, save round trip
	GameState.bestiary.clear()
	Bestiary.invalidate()
	var wolves := Bestiary.monsters_of(&"wolf")
	_check(wolves.size() >= 3 and Bestiary.families().size() >= 5, "bestiary knows %d families, %d wolves" % [Bestiary.families().size(), wolves.size()])
	var g0 := GameState.gold
	var ranks_up := 0
	for i in 20:
		if Bestiary.record_kill(wolves[i % wolves.size()].id, &"wolf") > 0:
			ranks_up += 1
	_check(ranks_up == 1 and Bestiary.rank(&"wolf") == 1 and GameState.gold == g0 + Bestiary.reward_gold(1, GameState.level), "20 wolf kills: rank «Охотник» and its gold reward (+%d)" % (GameState.gold - g0))
	_check(is_equal_approx(Bestiary.damage_bonus(&"wolf"), 1.03) and is_equal_approx(Bestiary.defense_mult(&"wolf"), 0.97) and Bestiary.rank(&"orc") == 0, "rank 1 gives +3% damage / -3% damage taken against that family only")
	var dump := GameState.to_dict()
	GameState.bestiary.clear()
	Bestiary.invalidate()
	GameState.from_dict(JSON.parse_string(JSON.stringify(dump)))
	_check(Bestiary.family_kills(&"wolf") == 20 and Bestiary.rank(&"wolf") == 1, "bestiary survives a save/load round trip")
	if en:
		var before := Bestiary.kills_of(en.data.id)
		en.take_damage(DamageInfo.make(999999.0, &"physical", player))
		await _secs(0.5)
		_check(Bestiary.kills_of(en.data.id) == before + 1, "killing %s writes it into the bestiary" % en.data.display_name)
	# --- windows: pause -> bestiary, family switch, monster cards; what's new
	var ui: Node = world.get("ui")
	ui.call("open_window", &"pause", null)
	await _frames(3)
	var bb := ui.get("current").find_child("OpenBestiary", true, false) as Button
	_check(bb != null, "pause menu has a «Бестиарий» button")
	if bb:
		bb.pressed.emit()
		await _frames(4)
	var win: Node = ui.get("current")
	_check(ui.get("current_id") == &"bestiary" and win.find_child("Fam_wolf", true, false) != null, "the bestiary window lists the families")
	if win:
		var cards := win.find_children("Mon_*", "", true, false)
		_check(cards.size() >= 3, "monster cards are shown (%d)" % cards.size())
		var fb := win.find_child("Fam_dragon", true, false) as Button
		if fb:
			fb.pressed.emit()
			await _frames(3)
			var title := win.find_child("FamilyTitle", true, false) as RichTextLabel
			_check(title != null and title.text.contains("Драконы"), "choosing a family shows its page")
		_check(_fits_screen(win), "bestiary window fits the screen")
	ui.call("close_window")
	await _frames(2)
	Settings.seen_update = ""
	ui.call("open_window", &"pause", null)
	await _frames(3)
	var nb := ui.get("current").find_child("OpenWhatsNew", true, false) as Button
	if nb:
		nb.pressed.emit()
		await _frames(4)
	_check(ui.get("current_id") == &"whats_new" and ui.get("current").find_child("UpdateTitle", true, false) != null and Settings.seen_update != "", "«Что нового» opens from the pause menu and is marked as read")
	ui.call("close_window")
	await _frames(2)
	# --- icon views with rank gems and dimmed skill buttons draw without errors
	var iv := IconView.new()
	iv.size = Vector2(80, 80)
	iv.icon_id = &"sword"
	iv.rarity = 4
	iv.rank = 6
	(ui as Node).add_child(iv)
	await _frames(3)
	iv.queue_free()
	_no_errors("art round")


## Shader parameter as float; unset parameters (null) count as 0.
static func _fparam(m: ShaderMaterial, pname: StringName) -> float:
	var v: Variant = m.get_shader_parameter(pname)
	return 0.0 if v == null else float(v)


## The window's panel lies inside the viewport.
func _fits_screen(win: Node) -> bool:
	var p := win.find_child("Panel", true, false) as Control
	if p == null:
		return true
	var vr := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var r := p.get_global_rect()
	return vr.grow(2.0).encloses(r)


# ------------------------------------------------------------------ talents up to level 100
## Every class has 4 branches: 3 class branches of 5 rows plus the shared
## "Мастерство" branch from level 40, and enough ranks for all points earned
## by level 100. The deep rows unlock by points in the branch.
func _talent_depth() -> void:
	_section("Talents up to level 300: deep rows, mastery and legend branches")
	# the next sections keep playing with the current hero: restore it after
	var saved := GameState.to_dict()
	var saved_q := Quests.to_dict()
	await _talent_depth_body()
	GameState.from_dict(saved)
	Quests.from_dict(saved_q)
	GameState.mark_dirty()
	_no_errors("talent depth")


func _talent_depth_body() -> void:
	_check(Progression.MAX_LEVEL == 300, "the level cap is 300 (%d)" % Progression.MAX_LEVEL)
	for cd: CharacterClassData in GameDB.classes.values():
		var total := 0
		var per_branch := {}
		var ids := {}
		var bad: Array[String] = []
		for t: TalentData in cd.talents:
			total += t.max_rank
			per_branch[t.branch] = int(per_branch.get(t.branch, 0)) + 1
			if ids.has(t.id):
				bad.append("duplicate " + String(t.id))
			ids[t.id] = true
			if t.display_name == "" or t.description == "":
				bad.append("empty " + String(t.id))
		var earned := (Progression.MAX_LEVEL - 1) * Progression.TALENT_POINTS_PER_LEVEL
		_check(cd.branch_names.size() == 4 and per_branch.size() == 4, "%s: 4 talent branches (%s)" % [cd.id, ", ".join(cd.branch_names)])
		_check(total >= earned, "%s: %d talent ranks for %d points earned by level 300" % [cd.id, total, earned])
		_check(bad.is_empty(), "%s: talents have unique ids and texts %s" % [cd.id, ", ".join(bad)])
	# rules: a peak talent needs 12 points in its branch, mastery needs level 40
	_new_hero(&"mage", 30)
	var cd2 := GameState.class_data()
	var peak: TalentData = null
	var mastery: TalentData = null
	for t: TalentData in cd2.talents:
		if t.branch == 0 and t.tier == 4:
			peak = t
		if t.branch == TalentExtra.MASTERY_BRANCH and mastery == null:
			mastery = t
	_check(peak != null and mastery != null, "mage has a branch peak and mastery talents")
	if peak == null or mastery == null:
		return
	GameState.talent_points = 200
	_check(not GameState.can_rank_talent(peak), "the peak is locked with an empty branch")
	_check(not GameState.can_rank_talent(mastery), "mastery is locked below level %d" % TalentExtra.MASTERY_LEVEL)
	var guard := 0
	while GameState.points_in_branch(0) < peak.points_required() and guard < 60:
		guard += 1
		for t: TalentData in cd2.talents:
			if t.branch == 0 and t != peak and GameState.can_rank_talent(t):
				GameState.rank_talent(t)
				break
	_check(GameState.points_in_branch(0) >= 12 and GameState.rank_talent(peak), "the peak opens after 12 points in the branch (%d)" % GameState.points_in_branch(0))
	while GameState.level < TalentExtra.MASTERY_LEVEL:
		GameState.add_xp(60000)
	var st0 := GameState.compute_stats(false)
	_check(GameState.rank_talent(mastery), "mastery opens at level %d" % TalentExtra.MASTERY_LEVEL)
	var st1 := GameState.compute_stats(false)
	var grew := false
	for k in mastery.stats_per_rank:
		if float(st1.get(k, 0.0)) > float(st0.get(k, 0.0)):
			grew = true
	_check(grew, "a mastery rank raises the hero's stats")
	# a level-300 hero can spend every point
	_new_hero(&"mage", 1)
	while GameState.level < Progression.MAX_LEVEL:
		GameState.add_xp(5000000)
	var pts := GameState.talent_points
	var spent := 0
	var progress := true
	while progress:
		progress = false
		for t: TalentData in cd2.talents:
			if GameState.can_rank_talent(t) and GameState.rank_talent(t):
				spent += 1
				progress = true
	_check(GameState.level == 300 and pts == 299 and GameState.talent_points == 0 and spent == pts, "a level-300 hero spends all %d points (%d spent)" % [pts, spent])


# ------------------------------------------------------------------ regions 12–50
const HIGH_REGIONS := [
	[&"desert_sun", &"oasis", &"desert_elder", &"sand_colossus", [&"q15_jackals", &"q16_tomb", &"q17_colossus"]],
	[&"ice_mountains", &"fang_post", &"ice_captain", &"ice_giant", [&"q18_frost_wolves", &"q19_barrow", &"q20_giant"]],
	[&"burning_hell", &"last_bastion", &"hell_paladin", &"ash_lord", [&"q21_hellhounds", &"q22_citadel", &"q23_ash_lord"]],
	[&"sky_kingdom", &"sky_harbour", &"sky_keeper", &"fallen_god", [&"q24_storm", &"q25_seraphs", &"q26_fallen_god"]],
	[&"chaos_abyss", &"rift_camp", &"abyss_hunter", &"world_eater", [&"q27_void_hounds", &"q28_void_knights", &"q29_world_eater"]],
	[&"twilight_marsh", &"stilt_village", &"marsh_warden", &"hydra_mother", [&"q30_bog_wolves", &"q31_sunken_temple", &"q32_hydra_mother"]],
	[&"crystal_peaks", &"seekers_post", &"crystal_seer", &"crystal_dragon", [&"q33_crystal_wolves", &"q34_sentinels", &"q35_crystal_dragon"]],
	[&"necropolis", &"last_chapel", &"grave_paladin", &"lich_dragon", [&"q36_ghoul_hounds", &"q37_death_knights", &"q38_lich_dragon"]],
	[&"astral_wastes", &"star_haven", &"star_wanderer", &"star_leviathan", [&"q39_stalkers", &"q40_sentinels", &"q41_star_leviathan"]],
	[&"eternity_throne", &"eternity_gate", &"eternal_herald", &"eternity_dragon", [&"q42_eternal_hounds", &"q43_eternal_guards", &"q44_eternity_dragon"]],
]


func _high_regions() -> void:
	_section("Regions up to level 300: desert, ice, hell, sky, chaos, marsh, crystal peaks, necropolis, astral wastes, eternity")
	# data: every region is playable, levels follow each other up to the cap
	var prev_max := 0
	var playable := 0
	for r: RegionData in GameDB.regions_sorted():
		_check(r.scene_path != "" and ResourceLoader.exists(r.scene_path), "%s has a scene" % r.id)
		_check(r.min_level <= prev_max + 1 or prev_max == 0, "%s starts where the previous region ends (%d → %d)" % [r.id, prev_max, r.min_level])
		prev_max = r.max_level
		playable += 1
	_check(playable >= 12 and prev_max == Progression.MAX_LEVEL, "twelve playable regions up to level %d (%d, max %d)" % [Progression.MAX_LEVEL, playable, prev_max])
	for row: Array in HIGH_REGIONS:
		var md := GameDB.get_monster(row[3])
		_check(md != null and md.is_boss and md.display_name == GameDB.get_region(row[0]).boss_name, "%s boss %s is a real boss" % [row[0], row[3]])
	var missing: Array[String] = []
	for m: MonsterData in GameDB.monsters.values():
		if not ResourceLoader.exists(m.model_path):
			missing.append("%s model" % m.id)
		if m.loot_table != &"" and GameDB.get_loot_table(m.loot_table) == null:
			missing.append("%s loot %s" % [m.id, m.loot_table])
		for a: Dictionary in m.attacks:
			if a.has("summon") and GameDB.get_monster(StringName(a["summon"])) == null:
				missing.append("%s summon %s" % [m.id, a["summon"]])
	_check(missing.is_empty(), "every monster has a model, a loot table and real summons%s" % ("" if missing.is_empty() else ": " + ", ".join(missing)))
	_check(GameDB.monsters.size() >= 76, "the bestiary grew (%d monsters)" % GameDB.monsters.size())
	# boss toughness: bosses get extra HP and damage, ordinary monsters do not
	var bd := GameDB.get_monster(&"sand_colossus")
	var b := Boss.new()
	b.setup(bd, 26, 0, Vector3.ZERO)
	b.compute_stats()
	var plain := Enemy.new()
	plain.setup(bd, 26, 0, Vector3.ZERO)
	plain.compute_stats()
	_check(is_equal_approx(b.max_hp, plain.max_hp * Boss.BOSS_HP_MULT) and is_equal_approx(b.damage, plain.damage * Boss.BOSS_DMG_MULT) and b.hp == b.max_hp,
		"bosses have x%.2f HP and x%.2f damage (%.0f HP, %.0f dmg)" % [Boss.BOSS_HP_MULT, Boss.BOSS_DMG_MULT, b.max_hp, b.damage])
	var guard := Enemy.new()
	guard.setup(GameDB.get_monster(&"sand_mummy"), 24, 0, Vector3.ZERO)
	guard.compute_stats()
	var md2 := GameDB.get_monster(&"sand_mummy")
	_check(is_equal_approx(guard.max_hp, (md2.base_hp + md2.hp_per_level * 23) * Settings.enemy_hp_mult() * Enemy.BASE_HP_MULT), "guards keep their normal HP")
	b.free()
	plain.free()
	guard.free()
	# dungeons go up to level 100
	var top := 0
	var bad_mobs: Array[String] = []
	for t: Dictionary in FarmDungeons.TIERS:
		top = maxi(top, (t["levels"] as Vector2i).y)
		for mid: String in t["monsters"]:
			if GameDB.get_monster(StringName(mid)) == null:
				bad_mobs.append("%s:%s" % [t["id"], mid])
	_check(bad_mobs.is_empty(), "every dungeon monster exists %s" % ", ".join(bad_mobs))
	_check(top >= Progression.MAX_LEVEL and FarmDungeons.TIERS.size() >= 15, "farm dungeons reach level %d (%d tiers, top %d)" % [Progression.MAX_LEVEL, FarmDungeons.TIERS.size(), top])
	# travel into each region and look around
	_new_hero(&"berserker", 12)
	for row: Array in HIGH_REGIONS:
		var rid: StringName = row[0]
		var rd := GameDB.get_region(rid)
		while GameState.level < rd.min_level:
			GameState.add_xp(maxi(60000, Progression.xp_to_next(GameState.level)))
		GameState.refresh_region_unlocks()
		_check(GameState.unlocked_regions.has(rid), "%s opens at level %d" % [rid, rd.min_level])
		var err := Travel.go(rid, row[1])
		_check(err == "", "travel to %s starts (%s)" % [rid, err])
		var world := await _wait_scene(rd.scene_path)
		_check(world != null and world.scene_file_path == rd.scene_path, "%s scene loads" % rid)
		if world == null or world.scene_file_path != rd.scene_path:
			continue
		_no_errors("%s load" % rid)
		var player: Player = world.get("player")
		var ui: Node = world.get("ui")
		var hub: Vector2 = Travel.stone(rid, row[1])["pos"]
		var arrive := Vector2(player.global_position.x, player.global_position.z)
		_check(arrive.distance_to(hub) < 5.0 and player.global_position.y > float(world.call("ground", arrive.x, arrive.y)) - 0.5, "%s: arrived on the ground by the camp stone (%.1f m)" % [rid, arrive.distance_to(hub)])
		_stones_valid(world, rid, 174.0)
		var npcs := get_tree().get_nodes_in_group(&"npcs")
		_check(npcs.size() >= 5 and _npc(row[2]) != null, "%s: camp with %d NPCs" % [rid, npcs.size()])
		var services := {}
		for n in npcs:
			for sv: String in (n.get("services") as PackedStringArray):
				services[sv] = true
		_check(services.has("shop_gear") and services.has("shop_potions") and services.has("forge") and services.has("blessings"), "%s: shop, potions, forge and blessings in the camp" % rid)
		_check(world.find_children("*", "DungeonPortal", true, false).size() == 1 and world.find_children("*", "StashChest", true, false).size() == 1, "%s: dungeon gate and stash in the camp" % rid)
		var spawners := world.find_children("*", "EnemySpawner", true, false)
		_check(spawners.size() >= 16, "%s: many monster packs (%d)" % [rid, spawners.size()])
		_check(spawners.any(func(sp: Node) -> bool: return sp.get("boss") == true and (sp.get("monsters") as PackedStringArray).has(String(row[3]))), "%s: the boss %s waits in its arena" % [rid, row[3]])
		var camp: Vector2 = (world as WildRegion).cfg["camp"]["pos"]
		var in_camp := spawners.filter(func(sp: Node) -> bool:
			var p3 := (sp as Node3D).global_position
			return Vector2(p3.x, p3.z).distance_to(camp) - float(sp.get("radius")) < 26.0)
		_check(in_camp.is_empty(), "%s: no monsters inside the camp" % rid)
		await _secs(2.0)
		var lo := 9999
		var hi := 0
		var count := 0
		for e in get_tree().get_nodes_in_group(&"enemies"):
			var en := e as Enemy
			if en and en.data and not en.data.is_boss:
				lo = mini(lo, en.level)
				hi = maxi(hi, en.level)
				count += 1
		_check(count >= 40 and lo >= rd.min_level and hi <= rd.max_level, "%s: %d monsters of levels %d–%d (region %d–%d)" % [rid, count, lo, hi, rd.min_level, rd.max_level])
		var tex: ImageTexture = world.call("map_texture")
		_check(tex != null and tex.get_width() > 0, "%s: the map is painted" % rid)
		var pois := (world.get("map_pois") as Array).filter(func(d: Dictionary) -> bool: return d.get("kind") != &"waystone")
		_check(pois.size() >= 7, "%s: %d places on the map" % [rid, pois.size()])
		_check(pois.filter(func(d: Dictionary) -> bool: return String(d["name"]).contains("ур.")).size() >= 6, "%s: map places show their monster levels" % rid)
		ui.call("open_window", &"map")
		await _frames(3)
		_check(ui.get("current") != null, "%s: the map window opens" % rid)
		ui.call("close_window")
		var qs: Array[StringName] = []
		qs.assign(row[4])
		await _do_quests(qs, ui, player)
		_check(Quests.state(qs[2]) == "done", "%s: the quest line is finished" % rid)
		if rid == &"desert_sun":
			# the camp's dungeon gate leads to a high tier and back to this camp
			while GameState.level < 21:
				GameState.add_xp(60000)
			var gate_pos := (world.find_children("*", "DungeonPortal", true, false)[0] as Node3D).global_position
			player.place_at(gate_pos + Vector3(0, 0, 2.5), PI)
			await _frames(5)
			var e1 := FarmDungeons.enter(&"d7")
			_check(e1 == "", "desert camp: tier VII opens at level 21 (%s)" % e1)
			var hall := await _wait_scene(FarmDungeons.SCENE)
			await _secs(4.0)
			var lv := 0
			for e in get_tree().get_nodes_in_group(&"enemies"):
				lv = maxi(lv, (e as Enemy).level)
			_check(hall != null and hall.get("is_dungeon") == true and lv >= 21, "tier VII hall with level 21+ monsters (%d)" % lv)
			var e2 := FarmDungeons.leave()
			_check(e2 == "", "leaving the hall starts (%s)" % e2)
			var back := await _wait_scene(rd.scene_path)
			var bp := (back.get("player") as Node3D).global_position
			_check(back.scene_file_path == rd.scene_path and bp.distance_to(gate_pos) < 8.0, "back in the desert by the gate (%.1f m)" % bp.distance_to(gate_pos))
			world = back
			player = back.get("player")
			ui = back.get("ui")
		_no_errors("%s" % rid)
	var err2 := Travel.go(&"emerald_meadows", &"dubrava")
	_check(err2 == "", "travel back home starts (%s)" % err2)
	await _wait_scene(WORLD)
	_no_errors("high regions")


# ------------------------------------------------------------------ this feedback round
func _feedback_round() -> void:
	_section("HUD buttons, buff icons, potion stacks, equip diff")
	_new_hero(&"knight", 10)
	var world := await _load_world()
	var player: Player = world.get("player")
	var ui: Node = world.get("ui")
	var hud: Control = ui.get("hud")
	InputState.touch_mode = false
	await _frames(4)
	var shown: Array[String] = []
	var potions: Array[Control] = []
	for c in hud.find_children("*", "Control", true, false):
		var ab := c as ActionButton
		if ab and ab.is_visible_in_tree():
			shown.append(String(ab.action))
			if ab.action == &"potion_hp" or ab.action == &"potion_mp":
				potions.append(ab)
	var gone := [&"auto_hunt", &"target_next", &"jump", &"dodge", &"ultimate", &"heavy_attack"].filter(func(a: StringName) -> bool: return shown.has(String(a)))
	_check(gone.is_empty() and shown.has("attack") and shown.has("skill_1") and shown.has("skill_4") and shown.has("skill_5") and shown.has("skill_6"), "PC HUD: only attack, 6 skills and potions (%s)" % ", ".join(shown))
	_check(potions.size() == 2 and absf(potions[0].get_global_rect().get_center().y - potions[1].get_global_rect().get_center().y) < 1.0, "PC HUD: potions sit in one row")
	if potions.size() == 2:
		_check(potions[0].get_global_rect().end.y > hud.size.y - 80.0, "PC HUD: the potion row is at the bottom")
	var rects: Array[Dictionary] = hud.call("tappable_rects")
	var overl: Array[String] = []
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var ra: Dictionary = rects[i]
			var rb: Dictionary = rects[j]
			if ra.has("radius") and rb.has("radius") and (ra["center"] as Vector2).distance_to(rb["center"]) < float(ra["radius"]) + float(rb["radius"]) + 4.0:
				overl.append("%s/%s" % [ra["name"], rb["name"]])
	_check(overl.is_empty(), "PC HUD: no overlapping buttons %s" % ", ".join(overl))
	# keys still work for hidden buttons: H toggles auto-battle
	var auto0 := GameState.auto_hunt
	await _key_tap(KEY_H)
	_check(GameState.auto_hunt != auto0, "the H key still toggles auto-battle")
	if GameState.auto_hunt != auto0:
		await _key_tap(KEY_H)
	# phones keep every button
	InputState.touch_mode = true
	await _frames(4)
	var touch_shown := hud.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is ActionButton and (c as Control).is_visible_in_tree())
	_check(touch_shown.size() >= 9, "phone HUD keeps dodge, ultimate and the other buttons (%d)" % touch_shown.size())
	InputState.touch_mode = false
	await _frames(4)
	# buffs are small icons with a timer
	for id: StringName in Blessings.DEFS:
		player.add_buff(id, Blessings.stats_for(id), Blessings.DURATION, Blessings.DEFS[id]["color"], false)
	await _frames(4)
	var buffs: HBoxContainer = hud.get("_buffs")
	var icons_ok := buffs.get_child_count() == Blessings.DEFS.size()
	var widest := 0.0
	for cell in buffs.get_children():
		var cc := cell as Control
		widest = maxf(widest, cc.size.x)
		var iv := cc.get_node_or_null(^"Icon") as IconView
		var tl := cc.get_node_or_null(^"Time") as Label
		icons_ok = icons_ok and iv != null and iv.icon_id != &"" and tl != null and tl.text.ends_with("м") and cc.tooltip_text.contains("Благословение")
	_check(icons_ok and widest <= 48.0, "buffs are small icons with a timer and a tooltip (%d, %.0f px wide)" % [buffs.get_child_count(), widest])
	# potions gather in one stack
	GameState.inventory.items.clear()
	for i in 6:
		GameState.inventory.add(ItemInstance.make(&"potion_health", 20))
		GameState.inventory.add(ItemInstance.make(&"potion_mana_small", 20))
	_check(GameState.inventory.items.size() == 2 and GameState.inventory.count(&"potion_health") == 120, "HP and MP potions share one stack each (%d cells)" % GameState.inventory.items.size())
	var old_save: Array = []
	for i in 5:
		old_save.append({"id": "potion_health", "qty": 20})
	GameState.inventory.load_array(old_save)
	_check(GameState.inventory.items.size() == 1 and GameState.inventory.count(&"potion_health") == 100, "old saves merge split potion stacks (%d cells)" % GameState.inventory.items.size())
	# equipping shows what came off, what went on and the stat change
	GameState.inventory.items.clear()
	var better := LootGenerator.create(&"iron_sword", 10, 3)
	var cur: ItemInstance = GameState.equipment.get(&"main_hand")
	GameState.inventory.add(better)
	ui.call("open_window", &"character")
	await _frames(4)
	var w: Node = ui.get("current")
	var pv := GameState.equip_preview(better)
	_check(not GameState.stat_diff(pv["before"], pv["after"]).is_empty(), "equip preview finds stat changes")
	w.set("_selected", better)
	w.call("_show_details")
	var det: RichTextLabel = w.get("_details")
	_check(det.get_parsed_text().contains("Если надеть"), "item details preview the stat change before equipping")
	w.call("_primary_action")
	await _frames(3)
	var diff: Control = w.find_child("EquipDiff", true, false) as Control
	var txt := (w.find_child("EquipDiffText", true, false) as RichTextLabel).get_parsed_text() if diff else ""
	_check(diff != null and diff.is_visible_in_tree() and txt.contains("Надето:") and txt.contains(better.display_name()), "the character panel shows what was put on")
	if cur:
		_check(txt.contains("Снято:") and txt.contains(cur.display_name()), "and what was taken off")
	var deltas := w.find_children("Delta_*", "Label", true, false).filter(func(l: Node) -> bool: return (l as Label).visible)
	_check(not deltas.is_empty(), "key stats show +/- next to their values (%d)" % deltas.size())
	_check(diff == null or diff.get_parent() is Control and (diff.get_global_rect().end.y <= (w as Control).get_viewport_rect().size.y + 1.0), "the change card stays on screen")
	ui.call("close_window")
	await _frames(2)
	ui.call("open_window", &"inventory")
	await _frames(4)
	var inv: Node = ui.get("current")
	var cell := float(inv.get("_cell"))
	_check(cell <= (92.0 if InputState.touch_mode else 84.0) and cell >= 64.0, "bag cells are compact (%.0f px)" % cell)
	ui.call("close_window")
	await _frames(2)
	# windows do not stop the fight
	var foe := _nearest_enemy(player)
	if foe:
		player.place_at(foe.global_position + Vector3(0, 0, 1.6), 0.0)
		await _frames(3)
		player.combat.set_target(foe)
		var hp0 := foe.hp
		ui.call("open_window", &"inventory")
		await _secs(2.5)
		_check(ui.get("current") != null and not get_tree().paused, "the bag is open and the world keeps running")
		_check(foe.is_dead() or foe.hp < hp0, "behind the bag the hero keeps hitting his target (%.0f -> %.0f HP)" % [hp0, foe.hp])
		ui.call("close_window")
		await _frames(3)
		var foe2 := _nearest_enemy(player)
		if foe2:
			player.place_at(foe2.global_position + Vector3(0, 0, 6.0), 0.0)
			await _frames(3)
			GameState.auto_hunt = true
			var hp2 := foe2.hp
			# auto-hunt may pick any monster of the pack: watch every foe nearby
			var near_hp := {}
			for e in get_tree().get_nodes_in_group(&"enemies"):
				var en := e as Enemy
				if en and not en.is_dead() and en.global_position.distance_to(player.global_position) < 30.0:
					near_hp[en] = en.hp
			ui.call("open_window", &"map")
			var hit_any := false
			# up to 9 s: in a long run the pack may first have to walk back from a leash
			for _w in 3:
				await _secs(3.0)
				for k in near_hp.keys():
					if not is_instance_valid(k) or (k as Enemy).is_dead() or (k as Enemy).hp < float(near_hp[k]):
						hit_any = true
				if hit_any or foe2.is_dead() or foe2.hp < hp2:
					break
			_check(hit_any or foe2.is_dead() or foe2.hp < hp2, "behind the map auto-battle walks up and fights (%.0f -> %.0f HP)" % [hp2, foe2.hp])
			ui.call("close_window")
			GameState.auto_hunt = false
	else:
		_check(false, "a monster to fight behind the menu")
	Settings.pause_in_menus = true
	ui.call("open_window", &"skills")
	await _frames(3)
	_check(get_tree().paused, "the \"Пауза при открытом окне\" setting pauses the world")
	ui.call("close_window")
	await _frames(2)
	Settings.pause_in_menus = false
	_check(not get_tree().paused, "closing resumes the world")
	_no_errors("feedback round")


# ------------------------------------------------------------------ farm dungeons
func _farm_dungeons() -> void:
	_section("Farm dungeons by level")
	const DUNGEON := "res://scenes/worlds/farm_dungeon.tscn"
	# tier data
	var bad: Array[String] = []
	var prev_min := 0
	for t: Dictionary in FarmDungeons.TIERS:
		for m: String in t["monsters"]:
			if GameDB.get_monster(StringName(m)) == null:
				bad.append("%s: unknown %s" % [t["id"], m])
		var lv: Vector2i = t["levels"]
		if int(t["min_level"]) <= prev_min or lv.x > lv.y or lv.x < int(t["min_level"]):
			bad.append("%s: levels" % t["id"])
		prev_min = int(t["min_level"])
	_check(FarmDungeons.TIERS.size() >= 5 and bad.is_empty(), "%d dungeon tiers with growing levels and known monsters %s" % [FarmDungeons.TIERS.size(), ", ".join(bad)])
	_new_hero(&"knight", 1)
	var world := await _load_world()
	var player: Player = world.get("player")
	var ui: Node = world.get("ui")
	var portal: DungeonPortal = null
	for n in world.find_children("*", "Node3D", true, false):
		if n is DungeonPortal:
			portal = n
	_check(portal != null and not portal.is_exit, "Дубрава has the dungeon gates")
	if portal == null:
		return
	var pp := Vector2(portal.global_position.x, portal.global_position.z)
	_check(pp.length() < 32.0, "the gates stand inside the village (%.1f m from the square)" % pp.length())
	_check((world.get("map_pois") as Array).any(func(d: Dictionary) -> bool: return d.get("kind") == &"dungeon" and d.get("name") == "Подземелья"), "the gates are on the map")
	# walk up and use the gates
	var front := portal.global_position + portal.global_transform.basis.z * 2.4
	player.place_at(Vector3(front.x, float(world.call("ground", front.x, front.z)) + 0.2, front.z), 0.0)
	await _frames(10)
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.5
	q.shape = sph
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, Vector3(front.x, float(world.call("ground", front.x, front.z)) + 1.0, front.z))
	_check((world as Node3D).get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty(), "the spot in front of the gates is free")
	portal.interact(player)
	await _frames(4)
	var dw: Node = ui.get("current")
	_check(dw != null and String(dw.get_script().resource_path).ends_with("dungeon_window.gd"), "the gates open the dungeon list")
	if dw == null:
		return
	var b1 := dw.find_child("Dungeon_d1", true, false) as Button
	var b2 := dw.find_child("Dungeon_d2", true, false) as Button
	_check(b1 != null and not b1.disabled, "tier I is open at level 1")
	_check(b2 != null and b2.disabled, "tier II is locked until level 3")
	_check(FarmDungeons.enter(&"d3").begins_with("Откроется"), "entering a locked tier is refused")
	var outside := player.global_position
	b1.pressed.emit()
	world = await _wait_scene(DUNGEON)
	_check(world != null and world.scene_file_path == DUNGEON, "the dungeon hall loads")
	if world == null or world.scene_file_path != DUNGEON:
		return
	_no_errors("dungeon load")
	player = world.get("player")
	ui = world.get("ui")
	_check(bool(world.get("is_dungeon")) and GameState.farm_tier == &"d1", "the hero is in tier I")
	_check(GameState.current_region == &"emerald_meadows", "the region in the save stays the meadows")
	var start := player.global_position
	_check(Vector2(start.x, start.z).distance_to(Vector2(0, 5)) < 2.0 and start.y > float(world.call("ground", start.x, start.z)) - 0.5, "the hero starts in the middle of the hall")
	# closed hall: every direction is walled in, the gates too
	var space := (world as Node3D).get_world_3d().direct_space_state
	var open_dirs := 0
	for k in 24:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0)
		var from := Vector3(0, float(world.call("ground", 0.0, 0.0)) + 1.2, 0)
		var rq := PhysicsRayQueryParameters3D.create(from, from + dir * 48.0, 1)
		if space.intersect_ray(rq).is_empty():
			open_dirs += 1
	_check(open_dirs == 0, "the hall is closed all around (%d open directions)" % open_dirs)
	var spawner: EnemySpawner = world.get("spawner")
	_check(spawner != null and spawner.farm and spawner.gates.size() == 4, "monsters come from four gates")
	# monsters walk in and go for the hero without being pulled
	player.invulnerable_until = 1e12
	await _secs(9.0)
	var foes := get_tree().get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return e is Enemy and not (e as Enemy).is_dead())
	_check(foes.size() >= 3, "the first wave walked in (%d monsters)" % foes.size())
	var lv1: Vector2i = FarmDungeons.get_tier(&"d1")["levels"]
	_check(foes.all(func(e: Enemy) -> bool: return e.level >= lv1.x and e.level <= lv1.y and e.hunt_radius > 30.0), "monsters have the tier's levels and hunt the hero")
	var close := foes.filter(func(e: Enemy) -> bool: return e.global_position.distance_to(player.global_position) < 5.0)
	_check(close.size() >= 2, "monsters came to the standing hero by themselves (%d close)" % close.size())
	if close.size() < 2:
		for e: Enemy in foes:
			print("       %s state=%d d=%.1f pos=%s" % [e.data.id, e.state, e.global_position.distance_to(player.global_position), e.global_position])
	# stand still with auto-battle: kills, xp and fast respawns
	var xp_before := GameState.xp + GameState.level * 100000
	player.auto_hunt.toggle()
	var max_off := 0.0
	for i in 50:
		await _secs(0.5)
		max_off = maxf(max_off, Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(start.x, start.z)))
	player.auto_hunt.toggle()
	var kills := int(world.get("run_kills"))
	_check(kills >= 4, "auto-battle in the hall kills monsters (%d)" % kills)
	_check(int(world.get("run_xp")) > 0 and GameState.xp + GameState.level * 100000 > xp_before, "standing in the hall gives experience (%d)" % int(world.get("run_xp")))
	_check(spawner.spawned > spawner.count, "killed monsters come back fast (%d spawned of %d)" % [spawner.spawned, spawner.count])
	_check(max_off < AutoHunt.HOLD_RADIUS + 2.0 and player.auto_hunt.hold, "auto-battle holds the spot in the hall (at most %.1f m away)" % max_off)
	player.invulnerable_until = 0.0
	# saving inside keeps the spot outside
	SaveManager.save_game()
	var saved := JSON.new()
	saved.parse(FileAccess.get_file_as_string(SaveManager.save_path))
	var st: Dictionary = (saved.data as Dictionary).get("state", {})
	var sp: Array = st.get("pos", [])
	var spv := Vector3(float(sp[0]), float(sp[1]), float(sp[2])) if sp.size() == 3 else Vector3.INF
	_check(String(st.get("region", "")) == "emerald_meadows", "a save made in the hall points to the meadows")
	_check(spv.distance_to(outside) < 1.0, "a save made in the hall keeps the spot by the gates (%s)" % str(sp))
	# map
	ui.call("open_window", &"map", null)
	await _frames(4)
	var mw: Node = ui.get("current")
	_check(mw != null and (mw.get("title_label") as Label).text.contains("Подземелье"), "the map shows the dungeon hall")
	ui.call("close_window")
	var tex: ImageTexture = world.call("map_texture")
	_check(tex != null and tex.get_width() == 256, "the hall has its own map picture")
	# leave through the exit
	var exitp: DungeonPortal = world.get("exit_portal")
	exitp.interact(player)
	await _frames(4)
	dw = ui.get("current")
	var leave := dw.find_child("LeaveDungeon", true, false) as Button if dw else null
	_check(leave != null and dw.find_child("Dungeon_d1", true, false).disabled, "the exit offers the way back (current tier marked)")
	if leave == null:
		return
	leave.pressed.emit()
	world = await _wait_scene(WORLD)
	_check(world != null and world.scene_file_path == WORLD, "back in the meadows")
	if world == null:
		return
	player = world.get("player")
	ui = world.get("ui")
	_check(player.global_position.distance_to(outside) < 2.5, "the hero is back by the gates (%.1f m)" % player.global_position.distance_to(outside))
	_check(GameState.farm_tier == &"" and GameState.current_region == &"emerald_meadows", "dungeon state is cleared")
	# the teleport list also leads to the dungeons
	ui.call("open_window", &"teleport", null)
	await _frames(4)
	_check(_press("⚔  Подземелья", ui.get("current")), "the teleport list has a dungeon button")
	await _frames(4)
	_check(ui.get("current") != null and String(ui.get("current").get_script().resource_path).ends_with("dungeon_window.gd"), "it opens the dungeon list")
	ui.call("close_window")
	# a strong hero: the hardest tier, then falling there sends him home
	while GameState.level < 15:
		GameState.add_xp(5000)
	_check(FarmDungeons.TIERS.all(func(t: Dictionary) -> bool: return FarmDungeons.is_open(t) == (int(t["min_level"]) <= 15)), "at level 15 tiers I–VI are open and the high tiers wait for their level")
	_check(FarmDungeons.enter(&"d6") == "", "tier VI can be entered")
	world = await _wait_scene(DUNGEON)
	_check(world != null and world.scene_file_path == DUNGEON and GameState.farm_tier == &"d6", "tier VI loads")
	if world == null or world.scene_file_path != DUNGEON:
		return
	await _secs(4.0)
	var lv6: Vector2i = FarmDungeons.get_tier(&"d6")["levels"]
	var foes6 := get_tree().get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return e is Enemy)
	_check(foes6.size() >= 2 and foes6.all(func(e: Enemy) -> bool: return e.level >= lv6.x and e.level <= lv6.y), "tier VI monsters are level %d–%d" % [lv6.x, lv6.y])
	world.call("respawn_player")
	world = await _wait_scene(WORLD)
	_check(world != null and world.scene_file_path == WORLD, "falling in a dungeon brings the hero back outside")
	_no_errors("farm dungeons")


# ------------------------------------------------------------------ auto-hunt + auto-loot
func _key_tap(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)

## A dry, open spot `gap` metres from the pack of `e` (no river, no fence,
## clear line of sight), so auto-hunt has to walk to the monsters.
func _hunt_spot(world: Node, e: Enemy, gap: float) -> Vector3:
	var terrain: TerrainBuilder = world.get("terrain")
	var space := (world as Node3D).get_world_3d().direct_space_state
	var out := Vector2(e.global_position.x, e.global_position.z).normalized()
	var best := Vector3.INF
	for k in 24:
		# try directions starting with "away from the village", alternating sides
		var ang := floorf((k + 1) * 0.5) * (TAU / 24.0) * (1.0 if k % 2 == 0 else -1.0)
		var d := out.rotated(ang)
		for extra in 6:
			var p := Vector2(e.global_position.x, e.global_position.z) + d * (gap + extra)
			var g := terrain.sample(p.x, p.y)
			if g < terrain.water_level + 0.6 or p.length() < 42.0 or absf(p.x) > 145.0 or absf(p.y) > 145.0:
				continue
			# the walk there must stay clear of the river channel and its steep banks
			var wet := false
			for t in 9:
				var m := p.lerp(Vector2(e.global_position.x, e.global_position.z), t / 8.0)
				if terrain.river_distance(m.x, m.y) < 14.0:
					wet = true
			if wet:
				continue
			var gap_ok := true
			for en in get_tree().get_nodes_in_group(&"enemies"):
				if en is Enemy and not (en as Enemy).is_dead() and Vector2((en as Enemy).global_position.x - p.x, (en as Enemy).global_position.z - p.y).length() < gap:
					gap_ok = false
					break
			if not gap_ok:
				continue
			var from := Vector3(p.x, g + 1.2, p.y)
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, e.global_position + Vector3.UP * 0.8, 1)).is_empty():
				continue
			best = Vector3(p.x, g, p.y)
			break
		if best != Vector3.INF:
			break
	return best


## The monster nearest to the village that has such a spot; returns [enemy, spot].
func _hunt_target(world: Node, gap: float) -> Array:
	var list: Array = get_tree().get_nodes_in_group(&"enemies").filter(func(n: Node) -> bool:
		return n is Enemy and not (n as Enemy).is_dead() and not n.is_in_group(&"bosses"))
	list.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.global_position.length() < b.global_position.length())
	for e: Enemy in list.slice(0, 40):
		var spot := _hunt_spot(world, e, gap)
		if spot != Vector3.INF:
			return [e, spot]
	return [null, Vector3.INF]


func _auto_hunt_and_loot() -> void:
	_section("Auto-hunt, per-skill auto toggles, auto-loot")
	for cid: StringName in [&"knight", &"mage"]:
		_new_hero(cid, 12)
		var world := await _load_world()
		var player: Player = world.get("player")
		var ui: Node = world.get("ui")
		var pick := _hunt_target(world, 24.0 if GameState.class_data().ranged else 17.0)
		var e: Enemy = pick[0]
		if e == null:
			_check(false, "%s: a monster to hunt" % cid)
			continue
		var at: Vector3 = pick[1]
		at.y = float(world.call("ground", at.x, at.z)) + 0.2
		var to := e.global_position - at
		to.y = 0.0
		player.place_at(at, atan2(to.x, to.z))
		await _frames(6)
		var casts: Array[StringName] = []
		var on_cast := func(id: StringName, _cd: float) -> void: casts.append(id)
		EventBus.skill_used.connect(on_cast)
		var start := player.global_position
		await _key_tap(KEY_H)
		_check(GameState.auto_hunt, "%s: H turns auto-hunt on" % cid)
		var kills0 := GameState.kills
		var hp_e0 := _hp_near(player, 40.0)
		var moved := 0.0
		for i in 1500:
			await get_tree().process_frame
			player.heal(99999.0, false)
			moved = maxf(moved, start.distance_to(player.global_position))
			var uniq := {}
			for c in casts:
				uniq[c] = true
			if GameState.kills >= kills0 + 2 and uniq.size() >= 3:
				break
		if moved <= 3.0:
			print("       (debug: enemy %s %s at %s, hero start %s now %s, foe %s, move %s, anchor %s)" % [e.data.id if is_instance_valid(e) else "-", Enemy.State.keys()[e.state] if is_instance_valid(e) else "-",
				e.global_position if is_instance_valid(e) else Vector3.ZERO, start, player.global_position, player.auto_hunt.foe, player.auto_hunt.move_dir, player.auto_hunt.anchor])
		_check(moved > 3.0, "%s: the hero walks to the monsters by himself (%.1f m)" % [cid, moved])
		_check(GameState.kills > kills0 or _hp_near(player, 40.0) < hp_e0, "%s: auto-hunt fights (kills +%d)" % [cid, GameState.kills - kills0])
		var ult := player.combat.skill_slots()[4]
		_check(casts.size() >= 1, "%s: auto-hunt casts skills (%s)" % [cid, ", ".join(casts.map(func(x: StringName) -> String: return String(x)))])
		var kinds := {}
		for c in casts:
			kinds[c] = true
		# ranged heroes keep their distance, so point-blank novas only fire when a monster closes in
		var at_range := 0
		for sk: SkillData in player.combat.skill_slots().slice(0, 4):
			if sk and AutoHunt.supports(sk, GameState.class_data()) and not (GameState.class_data().ranged and sk.kind == SkillData.Kind.AOE_SELF and not sk.stealth):
				at_range += 1
		var want := mini(3, at_range)
		_check(kinds.size() >= want and GameState.is_auto_skill(ult), "%s: skills and buffs are used in turn (%d different of %d usable, ultimate on by default)" % [cid, kinds.size(), want])
		if kinds.size() < want:
			print("       (debug: casts %s, mp %.0f/%.0f, level %d, hero %s, kills +%d)" % [", ".join(casts.map(func(x: StringName) -> String: return String(x))), GameState.mp, GameState.get_stat(Stats.MAX_MP), GameState.level, player.global_position, GameState.kills - kills0])
		# switch every skill off in the skills window: only basic attacks remain
		ui.call("open_window", &"skills", null)
		await _frames(3)
		var win: Node = ui.get("current")
		(win.get("_tabs") as TabBar).current_tab = 0   # spare talent points open the talents tab first
		await _frames(3)
		var toggles := win.find_children("Auto_*", "CheckButton", true, false)
		_check(toggles.size() == 7, "%s: 7 per-skill auto switches in the skills window (%d)" % [cid, toggles.size()])
		for t in toggles:
			(t as CheckButton).button_pressed = false
		var ah := win.find_child("AutoHuntToggle", true, false) as CheckButton
		_check(ah != null and ah.button_pressed, "%s: skills window shows auto-hunt as on" % cid)
		ui.call("close_window")
		await _frames(3)
		var slots := player.combat.skill_slots()
		_check(slots.all(func(sk: SkillData) -> bool: return sk == null or not GameState.is_auto_skill(sk) or not AutoHunt.supports(sk, GameState.class_data())), "%s: switches update the auto-skill list" % cid)
		player.combat.cooldowns.clear()
		casts.clear()
		var hits0 := _hp_near(player, 40.0)
		var k1 := GameState.kills
		for i in 900:
			await get_tree().process_frame
			player.heal(99999.0, false)
			player.restore_mana(99999.0)
			if i > 240 and (GameState.kills > k1 or _hp_near(player, 40.0) < hits0):
				break
		_check(casts.is_empty(), "%s: no skills cast when all auto switches are off (%d)" % [cid, casts.size()])
		var ah_foe := player.auto_hunt.foe
		_check(GameState.kills > k1 or _hp_near(player, 40.0) < hits0 or ah_foe == null, "%s: basic attacks keep hunting (kills +%d, foe %s at %.1f m)" % [cid, GameState.kills - k1,
			ah_foe.name if ah_foe else "-", ah_foe.global_position.distance_to(player.global_position) if ah_foe else 0.0])
		if ah_foe and GameState.kills == k1:
			print("       (debug: hero %s vel %s state %d, foe %s %s state %s, move %s, anchor %s, ground under foe %.2f)" % [player.global_position, player.velocity, player.state,
				(ah_foe as Enemy).data.id, ah_foe.global_position, Enemy.State.keys()[(ah_foe as Enemy).state], player.auto_hunt.move_dir, player.auto_hunt.anchor,
				float(world.call("ground", ah_foe.global_position.x, ah_foe.global_position.z))])
		# manual control takes over immediately
		Input.action_press(&"move_forward")
		await _frames(4)
		_check(player.auto_hunt.move_dir == Vector3.ZERO and player.auto_hunt.anchor.distance_to(player.global_position) < 1.0, "%s: manual movement overrides auto-hunt" % cid)
		Input.action_release(&"move_forward")
		await _key_tap(KEY_H)
		_check(not GameState.auto_hunt, "%s: H turns auto-hunt off" % cid)
		# the choice survives a save
		var saved := GameState.to_dict()
		GameState.from_dict(saved)
		_check(slots.all(func(sk: SkillData) -> bool: return sk == null or not GameState.is_auto_skill(sk) or not AutoHunt.supports(sk, GameState.class_data())) and not GameState.auto_hunt,
			"%s: auto switches saved, auto-hunt starts off after loading" % cid)
		EventBus.skill_used.disconnect(on_cast)
	# auto-loot: a drop 12 m away flies into the bag; a dropped-on-purpose one stays
	var world2 := get_tree().current_scene
	var p2: Player = world2.get("player")
	Settings.auto_pickup = true
	GameState.inventory.items.clear()   # the hunt above may have filled the bag
	GameState.inventory.changed.emit()
	var it := LootGenerator.create(&"iron_sword", 3, Rarity.RARE)
	var far := LootDrop.spawn_item(p2.global_position + Vector3(12, 1, 0), it)
	var kept := LootGenerator.create(&"iron_sword", 3, Rarity.RARE)
	var dropped := LootDrop.spawn_item(p2.global_position + Vector3(-6, 1, 0), kept)
	dropped.no_auto_pickup = true
	for i in 240:
		await get_tree().process_frame
		if GameState.inventory.items.has(it):
			break
	_check(GameState.inventory.items.has(it) and (not is_instance_valid(far) or bool(far.get("_picked"))), "auto-loot: the item 12 m away flew into the bag")
	if not GameState.inventory.items.has(it):
		print("       (debug: hero %s, drop %s, bag %d/%d)" % [p2.global_position, far.global_position if is_instance_valid(far) else Vector3.ZERO, GameState.inventory.items.size(), GameState.inventory.capacity])
	await _frames(30)
	_check(not GameState.inventory.items.has(kept) and is_instance_valid(dropped), "auto-loot ignores items the hero dropped himself")
	# full bag: the item stays on the ground with a warning
	var filler: Array[ItemInstance] = []
	while GameState.inventory.items.size() < GameState.inventory.capacity:
		var f := LootGenerator.create(&"leather_jerkin", 1, 0)
		GameState.inventory.add(f)
		filler.append(f)
	var notes: Array[String] = []
	var on_note := func(t: String, _c: Color) -> void: notes.append(t)
	EventBus.notify.connect(on_note)
	var last := LootGenerator.create(&"iron_sword", 3, Rarity.RARE)
	var stuck := LootDrop.spawn_item(p2.global_position + Vector3(8, 1, 0), last)
	await _frames(90)
	_check(is_instance_valid(stuck) and not GameState.inventory.items.has(last), "auto-loot: with a full bag the item stays on the ground")
	_check(notes.any(func(t: String) -> bool: return t.contains("Сумка переполнена")), "auto-loot warns about the full bag")
	EventBus.notify.disconnect(on_note)
	for f in filler:
		GameState.inventory.remove(f)
	_no_errors("auto-hunt")


# ------------------------------------------------------------------ fonts + icons
func _fonts_and_icons() -> void:
	_section("Font glyphs and icons")
	var chars := {}
	var files: Array[String] = []
	_collect_gd("res://scripts", files)
	_collect_gd("res://resources", files)
	files.append("res://CREDITS.md")
	for f in files:
		var src := FileAccess.get_file_as_string(f)
		for i in src.length():
			var c := src.unicode_at(i)
			if c > 127:
				chars[c] = f.get_file()
	for kind: StringName in [&"body", &"bold", &"title"]:
		var font := UiTheme.font(kind)
		var missing: Array[String] = []
		for c: int in chars:
			if not font.has_char(c):
				missing.append("%s U+%04X (%s)" % [String.chr(c), c, chars[c]])
		_check(missing.is_empty(), "font '%s' has every glyph used in the UI (%d chars)%s" % [kind, chars.size(), "" if missing.is_empty() else ", missing: " + ", ".join(missing.slice(0, 20))])
	# icons: every icon id referenced by data must be drawn by IconPainter
	var src2 := FileAccess.get_file_as_string("res://scripts/ui/icon_painter.gd")
	var known := {}
	var re := RegEx.create_from_string("&\"([a-z0-9_]+)\"")
	var in_match := false
	for line in src2.split("\n"):
		if line.begins_with("func _draw_icon"):
			in_match = true
		elif in_match and line.begins_with("func "):
			break
		if in_match and line.begins_with("\t\t&\""):
			for m in re.search_all(line):
				known[StringName(m.get_string(1))] = true
	var used := {}
	for d: ItemData in GameDB.items.values():
		used[d.icon] = "item " + String(d.id)
	for cd: CharacterClassData in GameDB.classes.values():
		used[cd.icon] = "class " + String(cd.id)
		for s in cd.skills:
			used[s.icon] = "skill " + String(s.id)
		for t in cd.talents:
			used[t.icon] = "talent " + String(t.id)
	var unknown: Array[String] = []
	for id: StringName in used:
		if not known.has(id):
			unknown.append("%s (%s)" % [id, used[id]])
	_check(unknown.is_empty(), "IconPainter draws all %d icon ids used by data%s" % [used.size(), "" if unknown.is_empty() else ", unknown: " + ", ".join(unknown)])
	# painted icons (tools/gen/icons.py) exist for every id, families included
	for f in Bestiary.families():
		used[Bestiary.family_icon(f)] = "bestiary " + String(f)
	var unpainted: Array[String] = []
	for id: StringName in used:
		if not IconPainter.has_texture(id):
			unpainted.append(String(id))
	_check(unpainted.is_empty(), "every icon id has a painted texture (%d ids)%s" % [used.size(), "" if unpainted.is_empty() else ", missing: " + ", ".join(unpainted)])


func _collect_gd(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tres") or f == "CREDITS.md":
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_collect_gd(dir.path_join(d), out)


# ------------------------------------------------------------------ items
func _items() -> void:
	_section("Every item")
	_new_hero(&"knight", 10)
	var bad: Array[String] = []
	var n := 0
	var model := HeroModel.new()
	add_child(model)
	for d: ItemData in GameDB.items.values():
		var rarities: Array[int] = [d.min_rarity]
		if d.is_equipment():
			rarities = []
			for r in range(d.min_rarity, d.max_rarity + 1):
				rarities.append(r)
		for r in rarities:
			var it := LootGenerator.create(d.id, 10, r) if d.is_equipment() else ItemInstance.make(d.id, 1)
			n += 1
			if it == null:
				bad.append("%s r%d: not created" % [d.id, r])
				continue
			if it.display_name() == "" or ItemTooltip.describe(it).length() < 10:
				bad.append("%s r%d: empty name/tooltip" % [d.id, r])
			if it.sell_price() <= 0 and d.category != ItemData.Category.QUEST:
				bad.append("%s r%d: sell price %d" % [d.id, r, it.sell_price()])
			if d.is_equipment() and it.rarity != r:
				bad.append("%s: asked rarity %d got %d" % [d.id, r, it.rarity])
			var vis := ItemVisuals.build(d, r, 1.0)
			if vis == null:
				bad.append("%s: no 3D loot visual" % d.id)
			else:
				vis.free()
			# dress a hero model with it (catches missing armour meshes)
			if d.is_equipment() and r == d.min_rarity:
				var eq := {}
				eq[GameState.slot_for(it)] = it
				model.build(GameState.default_appearance(), &"knight", eq)
	model.queue_free()
	await _frames(2)
	_check(bad.is_empty(), "%d item/rarity combinations valid%s" % [n, "" if bad.is_empty() else ": " + "; ".join(bad.slice(0, 10))])
	var w := _log.warnings.filter(func(m: String) -> bool: return m.contains("part not found") or m.contains("missing"))
	_check(w.is_empty(), "every armour piece has its meshes%s" % ("" if w.is_empty() else ": " + "; ".join(w.slice(0, 6))))


# ------------------------------------------------------------------ classes
func _class_combat(cid: StringName) -> void:
	_section("Class %s" % cid)
	_new_hero(cid, 24)
	var world := await _load_world()
	var player: Player = world.get("player")
	var combat: PlayerCombat = player.combat
	var slots := combat.skill_slots()
	_check(slots.filter(func(s: SkillData) -> bool: return s != null).size() == 7, "%s has 6 skills + ultimate" % cid)
	var target := _nearest_enemy(player)
	var casts := 0
	var damage := 0.0
	var killed0 := GameState.kills
	for round_i in 2:
		for s: SkillData in slots:
			if s == null:
				continue
			target = _nearest_enemy(player)
			if target == null:
				break
			# stand next to the target, facing it
			var to := (target.global_position - player.global_position)
			to.y = 0.0
			var spot := target.global_position - to.normalized() * (2.0 if not GameState.class_data().ranged else 7.0)
			player.place_at(spot, atan2(to.x, to.z))
			await _frames(4)
			combat.cooldowns.clear()
			player.restore_mana(99999.0)
			player.heal(99999.0, false)
			for i in 400:
				if not combat.is_attacking():
					break
				await get_tree().process_frame
			var hp0 := target.hp
			var ok := combat.use_skill(s)
			if ok:
				casts += 1
			else:
				print("       (could not cast %s)" % s.display_name)
			await _frames(70)
			if is_instance_valid(target):
				damage += maxf(0.0, hp0 - target.hp) if not target.is_dead() else hp0
	_check(casts == 14, "%s cast all skills twice (%d/14)" % [cid, casts])
	_check(damage > 0.0 or GameState.kills > killed0, "%s skills damaged monsters (%.0f dmg, %d kills)" % [cid, damage, GameState.kills - killed0])
	# basic + heavy attack with real keys (after the last skill animation ends)
	for i in 400:
		if not combat.is_attacking():
			break
		await get_tree().process_frame
	target = _nearest_enemy(player)
	if target:
		var to2 := target.global_position - player.global_position
		to2.y = 0.0
		player.place_at(target.global_position - to2.normalized() * (1.8 if not GameState.class_data().ranged else 6.0), atan2(to2.x, to2.z))
		combat.set_target(target)   # the lock-on from the skill phase may point elsewhere
		await _frames(4)
		var hp1 := _hp_near(player, 10.0)
		var k1 := GameState.kills
		var thp1 := target.hp
		for key: Key in [KEY_J, KEY_J, KEY_J, KEY_K]:
			var ev := InputEventKey.new()
			ev.keycode = key
			ev.physical_keycode = key
			ev.pressed = true
			Input.parse_input_event(ev)
			await _frames(3)
			var up := ev.duplicate() as InputEventKey
			up.pressed = false
			Input.parse_input_event(up)
			await _frames(35)
		var hp2 := _hp_near(player, 10.0)
		# respawns can raise the HP total nearby, so the target's own HP counts too
		var target_hit := not is_instance_valid(target) or target.is_dead() or target.hp < thp1
		_check(GameState.kills > k1 or hp2 < hp1 or target_hit, "%s basic/heavy attacks hit (enemy HP nearby %.0f -> %.0f, target hit %s, kills +%d)" % [cid, hp1, hp2, target_hit, GameState.kills - k1])
	_no_errors("%s combat" % cid)


# ------------------------------------------------------------------ quests
func _quest_chain() -> void:
	_section("Whole quest chain through dialogue")
	_new_hero(&"archer", 1)
	var world := await _load_world()
	var ui: Node = world.get("ui")
	var player: Player = world.get("player")
	var order: Array[StringName] = [&"q01_slimes", &"q02_herbs", &"q03_smith", &"q04_orcs", &"q09_wolves", &"q10_bandits", &"q11_chief",
		&"q05_warlord", &"q06_crypt", &"q07_skeletons", &"q08_dragon"]
	await _do_quests(order, ui, player)
	_check(Quests.completed.size() == order.size(), "all %d meadow quests completed (%d)" % [order.size(), Quests.completed.size()])
	_no_errors("quest chain")


## Takes, completes and turns in every quest in `order` through the dialogue UI.
func _do_quests(order: Array[StringName], ui: Node, player: Player) -> void:
	for qid in order:
		var q := GameDB.get_quest(qid)
		while GameState.level < q.min_level:
			GameState.add_xp(maxi(200, Progression.xp_to_next(GameState.level) / 4))
		_check(Quests.state(qid) == "available", "%s available (state %s)" % [qid, Quests.state(qid)])
		var giver := _npc(q.giver)
		player.place_at(giver.global_position + Vector3(0, 0, 2.0), PI)
		await _frames(3)
		giver.interact(player)
		await _frames(3)
		_press("[!] " + q.title, ui.get("current"))
		await _frames(2)
		_press("Принять задание", ui.get("current"))
		await _frames(2)
		ui.call("close_window")
		_check(Quests.state(qid) == "active", "%s accepted via dialogue" % qid)
		# do the objective the way the game reports it
		match q.kind:
			&"kill":
				var mid := q.target
				var fam := q.target
				if GameDB.get_monster(q.target):
					fam = GameDB.get_monster(q.target).family
				for i in q.count:
					EventBus.enemy_killed.emit(mid, fam, Vector3.ZERO, 3, 0)
			&"collect":
				var herbs := get_tree().get_nodes_in_group(&"interactable").filter(func(h: Node) -> bool: return h is HerbNode)
				_check(herbs.size() >= q.count, "enough herbs in the world (%d)" % herbs.size())
				for h in herbs.slice(0, q.count):
					(h as HerbNode).interact(player)
				await _frames(2)
			&"talk":
				var t := _npc(q.target)
				t.interact(player)
				await _frames(3)
				ui.call("close_window")
			&"explore":
				var area: Node3D = null
				for a in get_tree().get_nodes_in_group(&"areas"):
					if a.get("area_id") == q.target:
						area = a
				_check(area != null, "area %s exists" % q.target)
				if area:
					player.place_at(area.global_position, 0.0)
					await _frames(20)
			&"boss":
				EventBus.boss_defeated.emit(q.target, [{"gold": 0, "xp": 0}])
				await _frames(3)
				if ui.get("current"):
					ui.call("close_window")
		_check(Quests.state(qid) == "ready", "%s objective complete (%d/%d)" % [qid, Quests.progress(qid), q.count])
		var xp0 := GameState.xp + GameState.level * 1000000
		var gold0 := GameState.gold
		var items0 := GameState.inventory.items.size() + GameState.stash.items.size()
		var npc_id: StringName = q.turn_in if q.turn_in != &"" else q.giver
		var npc := _npc(npc_id)
		_check(Quests.npc_marker(npc_id) == "?", "%s shows '?' over %s" % [qid, npc_id])
		player.place_at(npc.global_position + Vector3(0, 0, 2.0), PI)
		await _frames(3)
		npc.interact(player)
		await _frames(3)
		_press("[?] " + q.title, ui.get("current"))
		await _frames(2)
		_press("Сдать задание", ui.get("current"))
		await _frames(3)
		ui.call("close_window")
		_check(Quests.state(qid) == "done", "%s turned in" % qid)
		_check(GameState.xp + GameState.level * 1000000 > xp0 and GameState.gold >= gold0 + q.gold_reward, "%s rewards XP + %d gold" % [qid, q.gold_reward])
		if q.item_rewards.size() > 0 and q.kind != &"collect":
			_check(GameState.inventory.items.size() + GameState.stash.items.size() > items0, "%s reward items received" % qid)


# ------------------------------------------------------------------ talents
func _talents() -> void:
	_section("Talents")
	var world := get_tree().current_scene
	var ui: Node = world.get("ui")
	GameState.talent_points = 40
	GameState.gold = 10000
	var cd := GameState.class_data()
	# the skills window: Активные / Пассивные / Особые, learning through the detail pane
	ui.call("open_window", &"skills", null)
	await _frames(3)
	var sw: Node = ui.get("current")
	var tabs := sw.get("_tabs") as TabBar
	_check(tabs.tab_count == 3 and tabs.current_tab == 1, "skills window: 3 tabs, opens on talents with spare points")
	var first: TalentData = cd.talents.filter(func(t: TalentData) -> bool: return t.tier == 0)[0]
	var node := sw.find_child("Talent_" + String(first.id), true, false) as Button
	_check(node != null, "talent tree node for %s" % first.id)
	if node:
		node.pressed.emit()
		await _frames(2)
		var learn := sw.find_child("LearnTalent", true, false) as Button
		var pts0 := GameState.talent_points
		_check(learn != null and not learn.disabled, "detail pane offers 'Изучить'")
		if learn:
			learn.pressed.emit()
			await _frames(2)
		_check(GameState.talent_points == pts0 - 1 and int(GameState.talents.get(first.id, 0)) == 1, "learning from the detail pane spends a point")
	tabs.current_tab = 0
	await _frames(2)
	var sk_nodes := sw.find_children("Skill_*", "Button", true, false)
	_check(sk_nodes.size() >= 7, "skill tree shows attacks + skills (%d)" % sk_nodes.size())
	if not sk_nodes.is_empty():
		(sk_nodes[sk_nodes.size() - 1] as Button).pressed.emit()
		await _frames(2)
		var rich := sw.find_child("DetailPanel", true, false).find_children("*", "Label", true, false)
		_check(rich.any(func(l: Node) -> bool: return (l as Label).text.begins_with("Перезарядка")), "skill details show the cooldown")
	ui.call("close_window")
	await _frames(2)
	GameState.reset_talents()
	GameState.talent_points = 40
	GameState.gold = 10000
	var ranked := 0
	for t in cd.talents:
		while GameState.can_rank_talent(t):
			if GameState.rank_talent(t):
				ranked += 1
			else:
				break
	_check(ranked >= 10, "spent %d talent points across branches" % ranked)
	var stats_before := GameState.compute_stats(false)
	ui.call("open_window", &"skills", null)
	await _frames(3)
	var w: Node = ui.get("current")
	var tb := w.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text.begins_with("Сбросить таланты"))
	_check(tb.size() == 1, "reset talents button")
	var gold0 := GameState.gold
	if tb.size() == 1:
		(tb[0] as Button).pressed.emit()
		await _frames(3)
		var confirm := _button("Да", get_tree().root)
		if confirm == null:
			confirm = _button("Сбросить", get_tree().root)
		if confirm and confirm != tb[0]:
			confirm.pressed.emit()
			await _frames(2)
	_check(GameState.talent_points == 40 and GameState.gold == gold0 - GameState.level * 25, "talents reset: points back, %d gold paid" % (gold0 - GameState.gold))
	_check(GameState.compute_stats(false) != stats_before or ranked == 0, "talents affected stats")
	ui.call("close_window")
	await _talent_depth()
	_no_errors("talents")


# ------------------------------------------------------------------ trade + craft
func _trade_and_craft() -> void:
	_section("Selling, buyback, salvage, crafting, alchemy, stash")
	var world := get_tree().current_scene
	var ui: Node = world.get("ui")
	GameState.gold = 5000
	var junk := LootGenerator.create(&"leather_jerkin", 3, 0)
	GameState.inventory.add(junk)
	ui.call("open_window", &"shop", {"npc": _npc(&"merchant"), "kind": &"shop_gear"})
	await _frames(3)
	var shop: Node = ui.get("current")
	(shop.get("_tabs") as TabBar).current_tab = 1
	await _frames(2)
	for s in _slots_with_items(shop):
		if (s as ItemSlot).item == junk:
			(s as ItemSlot).slot_pressed.emit(s)
	await _frames(2)
	var g0 := GameState.gold
	_check(_press("Продать отмеченное: 1", shop), "sell button for one ticked item")
	await _frames(2)
	_check(not GameState.inventory.items.has(junk) and GameState.gold > g0, "item sold (+%d gold)" % (GameState.gold - g0))
	# several at once: tick three, untick one, sell two
	var multi: Array[ItemInstance] = []
	for k in 3:
		var m := LootGenerator.create(&"iron_sword", 2, Rarity.UNCOMMON)
		GameState.inventory.add(m)
		multi.append(m)
	shop.call("refresh")
	await _frames(2)
	for s in _slots_with_items(shop):
		if multi.has((s as ItemSlot).item):
			(s as ItemSlot).slot_pressed.emit(s)
	await _frames(2)
	_check((shop.get("picked") as Array).size() == 3, "three items ticked in the Sell tab")
	for s in _slots_with_items(shop):
		if (s as ItemSlot).item == multi[2]:
			(s as ItemSlot).slot_pressed.emit(s)
			_check(not (s as ItemSlot).selected, "a second tap unticks the item")
	await _frames(2)
	var gm := GameState.gold
	var expect := multi[0].sell_price() + multi[1].sell_price()
	_check(_press("Продать отмеченное: 2", shop), "sell-ticked button shows the count")
	await _frames(2)
	var inv0 := GameState.inventory.items
	_check(not inv0.has(multi[0]) and not inv0.has(multi[1]) and inv0.has(multi[2]) and GameState.gold - gm == expect,
		"two ticked items sold in one go (+%d gold), the unticked one kept" % (GameState.gold - gm))
	GameState.inventory.remove(multi[2])
	(shop.get("_tabs") as TabBar).current_tab = 2
	await _frames(2)
	var bb := _slots_with_items(shop)
	_check(bb.size() >= 3, "sold items listed for buyback (%d)" % bb.size())
	var junk_slot: ItemSlot = null
	for sl in bb:
		if (sl as ItemSlot).item == junk:
			junk_slot = sl
	_check(junk_slot != null, "the first sold item is in the buyback list")
	if junk_slot:
		junk_slot.slot_pressed.emit(junk_slot)
		await _frames(2)
		_press("Выкупить за", shop)
		await _frames(2)
	_check(GameState.inventory.items.has(junk), "item bought back")
	(shop.get("_tabs") as TabBar).current_tab = 1
	await _frames(2)
	shop.set("_selected", null)
	shop.call("refresh")
	await _frames(2)
	var g1 := GameState.gold
	_check(_press("Продать хлам", shop), "sell-all-junk button shown on the Sell tab")
	await _frames(2)
	_check(not GameState.inventory.items.has(junk) and GameState.gold > g1, "junk sold in bulk (+%d gold)" % (GameState.gold - g1))
	# "sell unneeded": worse than worn or unusable goes, the rest stays
	var worn := LootGenerator.create(&"leather_jerkin", 12, Rarity.RARE)
	GameState.equip(worn, false)
	var worse := LootGenerator.create(&"leather_jerkin", 1, Rarity.UNCOMMON)
	var legend := LootGenerator.create(&"leather_jerkin", 1, Rarity.LEGENDARY)
	var upgraded := LootGenerator.create(&"leather_jerkin", 1, Rarity.UNCOMMON)
	upgraded.upgrade = 2
	var better := LootGenerator.create(&"leather_jerkin", 30, Rarity.EPIC)
	var foreign: ItemInstance = null
	var cdat := GameState.class_data()
	for d: ItemData in GameDB.items.values():
		if d.slot == &"main_hand" and not cdat.allowed_weapons.has(String(d.weapon_type)) and d.set_id == &"":
			foreign = LootGenerator.create(d.id, 3, Rarity.RARE)
			break
	for it: ItemInstance in [worse, legend, upgraded, better, foreign]:
		if it:
			GameState.inventory.add(it)
	shop.call("refresh")
	await _frames(2)
	var g3 := GameState.gold
	_check(_press("Продать ненужное", shop), "sell-unneeded button shown on the Sell tab")
	await _frames(2)
	var inv := GameState.inventory.items
	_check(not inv.has(worse) and (foreign == null or not inv.has(foreign)) and GameState.gold > g3,
		"unneeded gear sold: worse armour and a weapon the class cannot use (+%d gold)" % (GameState.gold - g3))
	_check(inv.has(legend) and inv.has(upgraded) and inv.has(better), "legendary, upgraded and better gear kept")
	for it: ItemInstance in [legend, upgraded, better]:
		GameState.inventory.remove(it)
	# buy something from the stock
	(shop.get("_tabs") as TabBar).current_tab = 0
	await _frames(2)
	var stock := _slots_with_items(shop)
	_check(stock.size() >= 4, "merchant has stock (%d)" % stock.size())
	if stock.size() > 0:
		var n_inv := GameState.inventory.items.size()
		var g2 := GameState.gold
		(stock[0] as ItemSlot).slot_pressed.emit(stock[0])
		await _frames(2)
		_check(_press("Купить за", shop), "buy button")
		await _frames(2)
		_check(GameState.inventory.items.size() > n_inv and GameState.gold < g2, "item bought (-%d gold)" % (g2 - GameState.gold))
	ui.call("close_window")
	# salvage
	var old := LootGenerator.create(&"iron_sword", 3, 1)
	GameState.inventory.add(old)
	var old2 := LootGenerator.create(&"leather_jerkin", 3, 1)
	GameState.inventory.add(old2)
	var old3 := LootGenerator.create(&"iron_sword", 3, 1)
	GameState.inventory.add(old3)
	var ore0 := GameState.inventory.count(&"iron_ore")
	ui.call("open_window", &"forge", {"npc": _npc(&"blacksmith"), "station": &"forge"})
	await _frames(3)
	var forge: Node = ui.get("current")
	(forge.get("_tabs") as TabBar).current_tab = 1
	await _frames(2)
	for s in _slots_with_items(forge):
		if [old, old2, old3].has((s as ItemSlot).item):
			(s as ItemSlot).slot_pressed.emit(s)
	await _frames(2)
	_check((forge.get("picked") as Array).size() == 3, "three items ticked for salvage")
	_check(_press("Разобрать (3 шт.)", forge), "salvage-ticked button")
	await _frames(2)
	_check(not GameState.inventory.items.has(old) and not GameState.inventory.items.has(old2) and not GameState.inventory.items.has(old3) and GameState.inventory.count(&"iron_ore") + GameState.stash.count(&"iron_ore") > ore0, "salvage gives materials")
	# craft every forge recipe
	for m: StringName in [&"iron_ore", &"orc_tusk", &"slime_gel", &"arcane_essence", &"bone_dust", &"dragon_scale", &"meadow_herb"]:
		GameState.inventory.add(ItemInstance.make(m, 40))
	(forge.get("_tabs") as TabBar).current_tab = 2
	await _frames(3)
	var crafted := 0
	var recipes := RecipeBook.for_station(&"forge")
	for i in recipes.size():
		var rows := (forge.get("_list_box") as Node).get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
		(rows[i] as Button).pressed.emit()
		await _frames(2)
		var n0 := GameState.inventory.count(recipes[i]["id"])
		if _press("Создать", forge):
			await _frames(2)
			if GameState.inventory.count(recipes[i]["id"]) > n0:
				crafted += 1
	_check(crafted == recipes.size(), "crafted every forge recipe (%d/%d)" % [crafted, recipes.size()])
	ui.call("close_window")
	# sell crafted gear so the bag does not overflow
	for it: ItemInstance in GameState.inventory.items.duplicate():
		if it.data().is_equipment() and not GameState.equipment.values().has(it):
			GameState.inventory.remove(it)
	ui.call("open_window", &"forge", {"npc": _npc(&"alchemist"), "station": &"alchemy"})
	await _frames(3)
	var alch: Node = ui.get("current")
	var ar := RecipeBook.for_station(&"alchemy")
	var brewed := 0
	for i in ar.size():
		var rows2 := (alch.get("_list_box") as Node).get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
		(rows2[i] as Button).pressed.emit()
		await _frames(2)
		var c0 := GameState.inventory.count(ar[i]["id"])
		if _press("Создать", alch):
			await _frames(2)
			if GameState.inventory.count(ar[i]["id"]) > c0:
				brewed += 1
	_check(brewed == ar.size(), "brewed every alchemy recipe (%d/%d)" % [brewed, ar.size()])
	ui.call("close_window")
	# stash
	ui.call("open_window", &"stash", null)
	await _frames(3)
	var st: Node = ui.get("current")
	var mats0 := GameState.stash.count(&"iron_ore")
	_check(_press("Сложить все материалы", st), "deposit materials button")
	await _frames(2)
	_check(GameState.stash.count(&"iron_ore") > mats0 and GameState.inventory.count(&"iron_ore") == 0, "materials moved to the stash")
	var bag := _slots_with_items(st)
	_check(bag.size() > 0, "stash shows items")
	ui.call("close_window")
	_no_errors("trade and craft")


# ------------------------------------------------------------------ chests
func _chests() -> void:
	_section("Chests and areas")
	var world := get_tree().current_scene
	var player: Player = world.get("player")
	var chests := get_tree().get_nodes_in_group(&"chests")
	_check(chests.size() == 12, "12 chests in the meadows (%d)" % chests.size())
	for c in chests:
		var ch := c as LootChest
		if GameState.opened_chests.has(ch.chest_id):
			GameState.opened_chests.erase(ch.chest_id)
		if ch.key_item != &"":
			ch.interact(player)
			_check(not GameState.opened_chests.has(ch.chest_id), "locked chest needs %s" % ch.key_item)
			GameState.inventory.add(ItemInstance.make(ch.key_item, 1))
		var loot0 := get_tree().get_nodes_in_group(&"loot").size()
		ch.interact(player)
		await _frames(5)
		_check(GameState.opened_chests.has(ch.chest_id) and get_tree().get_nodes_in_group(&"loot").size() > loot0, "chest %s opens and drops loot" % ch.chest_id)
	var areas := get_tree().get_nodes_in_group(&"areas")
	var disc0 := GameState.discovered_areas.size()
	var ui: Node = world.get("ui")
	await get_tree().create_timer(3.0, true).timeout   # let the delayed boss victory window from the quest chain appear
	for a in areas:
		while ui.get("current") != null:
			print("       (closing %s)" % ui.get("current_id"))
			ui.call("close_window")
			await _frames(2)
		player.place_at((a as Node3D).global_position, 0.0)
		await _frames(6)
	for a in areas:
		if not GameState.discovered_areas.has((a as AreaTrigger).area_id):
			print("       (area not discovered: %s)" % (a as AreaTrigger).area_id)
	var undiscovered := areas.filter(func(a: Node) -> bool: return not GameState.discovered_areas.has((a as AreaTrigger).area_id))
	_check(undiscovered.is_empty() and GameState.discovered_areas.size() > disc0, "all %d areas discoverable" % areas.size())
	_no_errors("chests and areas")


# ------------------------------------------------------------------ soak
func _soak() -> void:
	_section("Combat soak against live AI (orc camp, 25 s)")
	_new_hero(&"berserker", 6)
	var world := await _load_world()
	var player: Player = world.get("player")
	player.place_at(Vector3(70, world.call("ground", 70.0, -10.0), -10), 0.0)
	await _frames(10)
	var near := _nearest_enemy(player)
	print("       (paused=%s enemies=%d nearest=%s dist=%.1f)" % [get_tree().paused, get_tree().get_nodes_in_group(&"enemies").size(), near, near.global_position.distance_to(player.global_position) if near else -1.0])
	var min_hp := GameState.hp
	var kills0 := GameState.kills
	var hits := [0]
	var on_dmg := func(_p: Vector3, _a: int, _c: bool, _t: StringName, is_player: bool) -> void:
		if is_player:
			hits[0] += 1
	EventBus.damage_number.connect(on_dmg)
	var end := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < end:
		var t := _nearest_enemy(player)
		if t and (t.global_position.distance_to(Vector3(78, t.global_position.y, -10)) > 30.0 or t.state == Enemy.State.RETURN):
			t = null   # stay at the camp: do not chase leashed monsters across the map
			player.place_at(Vector3(70, world.call("ground", 70.0, -10.0), -10), 0.0)
		if t:
			var to := t.global_position - player.global_position
			to.y = 0.0
			if to.length() > 2.5:
				InputState.joy = Vector2.ZERO
				player.place_at(t.global_position - to.normalized() * 2.0, atan2(to.x, to.z))
			var ev := InputEventKey.new()
			ev.keycode = KEY_J
			ev.physical_keycode = KEY_J
			ev.pressed = true
			Input.parse_input_event(ev)
			await _frames(2)
			ev = ev.duplicate()
			ev.pressed = false
			Input.parse_input_event(ev)
		await _frames(10)
		min_hp = minf(min_hp, GameState.hp)
		if GameState.hp < GameState.get_stat(Stats.MAX_HP) * 0.35 and not player.is_dead():
			player.heal(99999.0, false)
		if player.is_dead():
			world.call("respawn_player")
			await _frames(5)
			player.place_at(Vector3(70, world.call("ground", 70.0, -10.0), -10), 0.0)
	EventBus.damage_number.disconnect(on_dmg)
	var states := {}
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if (e as Node3D).global_position.distance_to(player.global_position) < 20.0:
			var st: Variant = e.get("state")
			states[st] = int(states.get(st, 0)) + 1
	print("       (enemy states near hero: %s)" % states)
	_check(hits[0] > 0, "monsters attack the hero (%d hits, min HP %.0f / %.0f)" % [hits[0], min_hp, GameState.get_stat(Stats.MAX_HP)])
	_check(GameState.kills > kills0, "hero kills monsters in a real fight (%d)" % (GameState.kills - kills0))
	_check(Engine.get_frames_per_second() > 0, "game loop alive")
	_no_errors("combat soak")


# ------------------------------------------------------------------ key rebinding
func _tap_key(k: Key, frames := 3) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(frames)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


func _key_btn(w: Node, action: StringName) -> Button:
	for b in w.find_children("Key_" + String(action), "Button", true, false):
		if not b.is_queued_for_deletion():
			return b
	return null


func _key_rebinding() -> void:
	_section("Key rebinding and VSync")
	Settings.reset_defaults()
	_new_hero(&"knight", 20)
	var world := await _load_world()
	var ui: Node = world.get("ui")
	var player: Player = world.get("player")
	ui.call("open_window", &"settings", null)
	await _frames(3)
	var w: Node = ui.get("current")
	_check(_button("Вертикальная синхронизация", w) == null and w.find_children("*", "CheckButton", true, false).size() >= 7, "settings has toggles")
	var vs_found := false
	for l in w.find_children("*", "Label", true, false):
		if (l as Label).text.begins_with("Вертикальная синхронизация"):
			vs_found = true
	_check(vs_found, "VSync option shown on desktop")
	var all_keys := true
	for entry: Array in Settings.REBINDABLE:
		if _key_btn(w, entry[0]) == null:
			all_keys = false
	_check(all_keys, "a key button for each of %d actions" % Settings.REBINDABLE.size())
	_check(_key_btn(w, &"skill_1").text == "1" and _key_btn(w, &"move_forward").text == "W" and _key_btn(w, &"jump").text == "Пробел", "buttons show current keys (1, W, Пробел)")
	# rebind skill 1 -> G with a real key press
	_key_btn(w, &"skill_1").pressed.emit()
	await _frames(2)
	_check(_key_btn(w, &"skill_1").text == "Нажмите…", "waiting for a key")
	await _tap_key(KEY_G)
	w = ui.get("current")
	_check(ui.get("current_id") == &"settings", "settings window stays open")
	_check(Settings.key_of(&"skill_1") == KEY_G and _key_btn(w, &"skill_1").text == "G", "skill 1 rebound to G")
	# Esc cancels a capture without closing the window
	_key_btn(w, &"skill_2").pressed.emit()
	await _frames(2)
	await _tap_key(KEY_ESCAPE)
	w = ui.get("current")
	_check(ui.get("current_id") == &"settings" and Settings.key_of(&"skill_2") == KEY_2 and _key_btn(w, &"skill_2").text == "2", "Esc cancels capture, window stays")
	# reserved key
	_key_btn(w, &"skill_2").pressed.emit()
	await _frames(2)
	await _tap_key(KEY_ALT)
	_check(Settings.key_of(&"skill_2") == KEY_2, "Alt cannot be bound")
	await _tap_key(KEY_ESCAPE)
	# conflict: bind interact to Q (potion) -> they swap
	w = ui.get("current")
	_key_btn(w, &"interact").pressed.emit()
	await _frames(2)
	await _tap_key(KEY_Q)
	_check(Settings.key_of(&"interact") == KEY_Q and Settings.key_of(&"potion_hp") == KEY_E, "conflicting keys swap (interact Q, potion E)")
	var dup := {}
	var unique := true
	for entry: Array in Settings.REBINDABLE:
		var k := Settings.key_of(entry[0])
		if dup.has(k):
			unique = false
		dup[k] = true
	_check(unique, "no two actions share a key")
	# HUD follows
	var hud: Node = ui.get("hud")
	var hint_ok := false
	for b in hud.find_children("*", "Control", true, false):
		if b is ActionButton and (b as ActionButton).action == &"skill_1":
			hint_ok = (b as ActionButton).key_hint == "G"
	_check(hint_ok, "HUD skill button shows the new key")
	# persisted
	Settings.load_settings()
	_check(Settings.key_of(&"skill_1") == KEY_G and Settings.key_of(&"interact") == KEY_Q, "bindings saved and loaded")
	# the new key works in game, the old one does not
	ui.call("close_window")
	await _frames(3)
	var combat := player.combat
	var slots := combat.skill_slots()
	combat.cooldowns.clear()
	player.restore_mana(99999.0)
	await _tap_key(KEY_1)
	_check(not combat.cooldowns.has(slots[0].id), "old key 1 no longer casts skill 1")
	for i in 120:
		if not combat.is_attacking():
			break
		await get_tree().process_frame
	await _tap_key(KEY_G)
	_check(combat.cooldowns.has(slots[0].id), "new key G casts skill 1")
	# reset
	ui.call("open_window", &"settings", null)
	await _frames(3)
	w = ui.get("current")
	_check(_press("Вернуть клавиши по умолчанию", w), "reset keys button")
	await _frames(2)
	w = ui.get("current")
	_check(Settings.key_of(&"skill_1") == KEY_1 and Settings.key_of(&"interact") == KEY_E and Settings.key_binds.is_empty() and _key_btn(w, &"skill_1").text == "1", "keys back to defaults")
	ui.call("close_window")
	await _frames(3)
	# gamepad: LB = skill 1, RT = skill 4, Start = pause, B = close
	combat.cooldowns.clear()
	player.restore_mana(99999.0)
	for i in 200:
		if not combat.is_attacking():
			break
		await get_tree().process_frame
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_LEFT_SHOULDER
	jb.pressed = true
	Input.parse_input_event(jb)
	await _frames(3)
	jb = jb.duplicate()
	jb.pressed = false
	Input.parse_input_event(jb)
	await _frames(2)
	_check(combat.cooldowns.has(slots[0].id), "gamepad LB casts skill 1")
	for i in 200:
		if not combat.is_attacking():
			break
		await get_tree().process_frame
	var jm := InputEventJoypadMotion.new()
	jm.axis = JOY_AXIS_TRIGGER_RIGHT
	jm.axis_value = 1.0
	Input.parse_input_event(jm)
	await _frames(3)
	jm = jm.duplicate()
	jm.axis_value = 0.0
	Input.parse_input_event(jm)
	await _frames(2)
	_check(slots[3] == null or combat.cooldowns.has(slots[3].id) or not GameState.is_skill_unlocked(slots[3]), "gamepad RT casts skill 4")
	for b: JoyButton in [JOY_BUTTON_START]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = true
		Input.parse_input_event(e)
		await _frames(3)
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		await _frames(2)
	_check(ui.get("current_id") == &"pause", "gamepad Start opens pause")
	var eb := InputEventJoypadButton.new()
	eb.button_index = JOY_BUTTON_B
	eb.pressed = true
	Input.parse_input_event(eb)
	await _frames(3)
	eb = eb.duplicate()
	eb.pressed = false
	Input.parse_input_event(eb)
	await _frames(2)
	_check(ui.get("current") == null and not get_tree().paused, "gamepad B closes the window")
	_no_errors("key rebinding")


# ------------------------------------------------------------------ saves
func _write(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()


## Broken, truncated, hand-edited and foreign saves must never crash or error:
## the game falls back to the backup or treats the slot as empty.
func _save_robustness() -> void:
	_section("Damaged and edited save files")
	SaveManager.delete_save()
	_new_hero(&"mage", 7)
	GameState.gold = 1234
	GameState.position = Vector3.INF
	_check(SaveManager.save_game(), "good save written")
	var good := FileAccess.get_file_as_string(SaveManager.save_path)
	_check(SaveManager.save_game(), "second save (makes a backup)")
	_check(FileAccess.file_exists(SaveManager.backup_path), "backup file exists")
	# truncated main file -> backup is used
	_write(SaveManager.save_path, good.substr(0, good.length() / 2))
	GameState.reset_new_game()
	_check(SaveManager.load_game() and GameState.class_id == &"mage" and GameState.gold == 1234, "truncated save: restored from backup")
	_no_errors("truncated save")
	var cases := {
		"empty file": "",
		"not json": "привет мир",
		"json array": "[1, 2, 3]",
		"state is a string": "{\"version\": 1, \"state\": \"abc\", \"quests\": 5}",
		"wrong types everywhere": "{\"version\": 1, \"state\": {\"has_character\": true, \"name\": 5, \"class\": \"mage\", \"level\": \"x\", \"talents\": [1], \"inventory\": {\"a\": 1}, \"stash\": \"no\", \"equipment\": [1, 2], \"pos\": \"here\", \"appearance\": 7, \"areas\": 3, \"hp\": \"full\"}, \"quests\": {\"active\": [1], \"completed\": {\"a\": 1}}}",
		"bad items": "{\"version\": 1, \"state\": {\"has_character\": true, \"class\": \"mage\", \"inventory\": [5, \"x\", {\"id\": \"no_such_item\"}, {\"id\": \"iron_sword\", \"aff\": [5, {\"x\": 1}], \"stats\": [1]}], \"equipment\": {\"weapon\": 5, \"helmet\": {\"id\": \"potion_health\"}}}}",
		"unknown class": "{\"version\": 1, \"state\": {\"has_character\": true, \"class\": \"paladin\", \"level\": 99}}",
		"future version": "{\"version\": 99, \"state\": {\"has_character\": true, \"class\": \"archer\", \"level\": 3}}",
	}
	for name: String in cases:
		_write(SaveManager.save_path, cases[name])
		if FileAccess.file_exists(SaveManager.backup_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.backup_path))
		GameState.reset_new_game()
		var ok := SaveManager.load_game()
		var sane := not ok or (GameState.class_data() != null and GameState.level >= 1 and GameState.level <= Progression.MAX_LEVEL)
		_check(sane, "%s: loads safely (%s)" % [name, "loaded" if ok else "rejected"])
		if ok:
			GameState.compute_stats(false)
			for it in GameState.inventory.items:
				_check(it.data() != null, "%s: only valid items kept" % name)
				break
			for slot in GameState.equipment:
				var d: ItemData = (GameState.equipment[slot] as ItemInstance).data()
				if d == null or not d.is_equipment():
					_check(false, "%s: non-equipment in slot %s" % [name, slot])
		_no_errors("save case '%s'" % name)
	# the main menu must still open with a broken save
	_write(SaveManager.save_path, "{broken")
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	await _frames(30)
	_check(get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("main_menu.tscn"), "main menu opens with a broken save")
	_check(_button("Продолжить", get_tree().current_scene) == null, "no 'Continue' for an unreadable save")
	_no_errors("main menu with broken save")
	SaveManager.delete_save()


# ------------------------------------------------------------------ presets
## Graphics presets may thin out decoration, but the collision layout of the
## playable area (trees, rocks, buildings) must be identical on every preset.
func _preset_parity() -> void:
	_section("Graphics presets keep the same playable world")
	var q0 := Settings.quality
	var layouts: Array = []
	for q: int in [0, 3]:
		Settings.apply_preset(q)
		_new_hero(&"knight", 1)
		var world := await _load_world()
		var pts := {}
		for b in world.find_children("*", "StaticBody3D", true, false):
			var p := (b as Node3D).global_position
			if maxf(absf(p.x), absf(p.z)) < 110.0:
				pts[Vector3i(roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0))] = true
		layouts.append(pts)
		print("       (preset %d: %d static colliders in the playable area)" % [q, pts.size()])
	var diff := 0
	for k in layouts[0]:
		if not layouts[1].has(k):
			diff += 1
	for k in layouts[1]:
		if not layouts[0].has(k):
			diff += 1
	_check(diff == 0 and layouts[0].size() > 50, "same colliders on Low and Ultra (%d differ)" % diff)
	Settings.apply_preset(q0)
	_no_errors("preset parity")


func _workshop_and_professions() -> void:
	_section("Bag, workshop (salvage + craft to order), professions, pickup filter, druid drops")
	_new_hero(&"druid", 6)
	var world := await _load_world()
	var ui: Node = world.get("ui")
	var player: Player = world.get("player")
	_check(GameState.inventory.capacity >= 120 and GameState.stash.capacity >= 160, "bigger bag and stash (%d / %d)" % [GameState.inventory.capacity, GameState.stash.capacity])
	_check(Enemy.BASE_HP_MULT >= 1.2 and Enemy.BASE_DMG_MULT >= 1.15, "monsters are tougher (HP x%.2f, damage x%.2f)" % [Enemy.BASE_HP_MULT, Enemy.BASE_DMG_MULT])
	# every item says who it is for
	var staff := LootGenerator.create(&"oak_staff", 6, 1)
	var sword := LootGenerator.create(&"iron_sword", 6, 1)
	var helm := LootGenerator.create(&"knight_helmet", 6, 1)
	var tst := ItemTooltip.describe(staff, false)
	_check(tst.contains("Для классов") and tst.contains("Маг") and tst.contains("Друид") and not tst.contains("Рыцарь"), "staff tooltip: for mage and druid")
	var tsw := ItemTooltip.describe(sword, false)
	_check(tsw.contains("Рыцарь") and tsw.contains("Ассасин") and tsw.contains("не может это надеть"), "sword tooltip: for knight and assassin, druid can't wear it")
	_check(ItemTooltip.describe(helm, false).contains("все классы"), "armour tooltip: all classes")
	var only_druid := GameDB.get_item(&"ancient_oak_staff")
	_check(only_druid != null and Crafting.classes_for(only_druid) == ([&"druid"] as Array[StringName]), "druid-only staves exist")
	var bark := GameDB.get_item(&"bark_shield")
	var wand := LootGenerator.create(&"thorn_wand", 6, 1)
	GameState.equip(wand, false)
	_check(bark != null and Crafting.classes_for(bark) == ([&"druid"] as Array[StringName]) and GameState.can_equip(LootGenerator.create(&"bark_shield", 6, 1))["ok"], "the druid has his own shield and wears it with a wand")
	var shields := GameDB.items.values().filter(func(d: ItemData) -> bool: return d.slot == &"off_hand" and GameState.can_equip(LootGenerator.create(d.id, 6, 1))["ok"])
	_check(shields.size() >= 6, "the druid can wear %d off-hands (shields and totems)" % shields.size())
	var dp := DataCheck.problems()
	_check(dp.is_empty(), "data self-check: every weapon has its classes, every class its weapons %s" % ", ".join(dp))
	# druid weapon drops: a fair share and a guaranteed one at most every few drops
	LootGenerator.drops_since_weapon = 0
	var weapons := 0
	var streak := 0
	var worst := 0
	for i in 400:
		var d := LootGenerator.pick_equipment(6)
		if d == null:
			continue
		if LootGenerator.is_hero_weapon(d):
			weapons += 1
			streak = 0
		else:
			streak += 1
			worst = maxi(worst, streak)
	_check(weapons >= 100, "druid gets a staff or wand in %d of 400 equipment drops" % weapons)
	_check(worst <= LootGenerator.WEAPON_PITY, "never more than %d drops in a row without a druid weapon (worst %d)" % [LootGenerator.WEAPON_PITY, worst])
	var from_mobs := 0
	for i in 300:
		for it: ItemInstance in LootGenerator.roll_table(&"wolf", 6, 0)["items"]:
			if LootGenerator.is_hero_weapon(it.data()):
				from_mobs += 1
	_check(from_mobs >= 15, "wolves drop druid weapons (%d in 300 kills)" % from_mobs)
	# salvage straight from the bag
	GameState.inventory.items.clear()
	GameState.inventory.add(sword)
	GameState.inventory.add(helm)
	GameState.inventory.add(staff)
	ui.call("open_window", &"inventory", null)
	await _frames(3)
	var inv: Node = ui.get("current")
	for sl in _slots_with_items(inv):
		if (sl as ItemSlot).item == sword:
			(sl as ItemSlot).slot_pressed.emit(sl)
	await _frames(2)
	var sv := inv.find_child("SalvageSelected", true, false) as Button
	_check(sv != null and sv.is_visible_in_tree(), "bag details offer 'Разобрать'")
	var ore0 := GameState.inventory.count(&"iron_ore")
	if sv:
		sv.pressed.emit()
	await _frames(2)
	_check(not GameState.inventory.items.has(sword) and GameState.inventory.count(&"iron_ore") > ore0, "sword dismantled from the bag (+%d iron ore)" % (GameState.inventory.count(&"iron_ore") - ore0))
	var wb := inv.find_child("WorkshopButton", true, false) as Button
	_check(wb != null and wb.is_visible_in_tree(), "bag has a 'Мастерская' button")
	if wb:
		wb.pressed.emit()
	await _frames(4)
	var ws: Node = ui.get("current")
	_check(ws != null and ui.get("current_id") == &"workshop", "workshop opens from the bag")
	if ws == null:
		return
	var pr: Control = ws.get("panel")
	_check(pr.get_viewport_rect().grow(1.0).encloses(pr.get_global_rect()), "workshop fits on screen")
	# multi-salvage
	for k in 2:
		GameState.inventory.add(LootGenerator.create(&"leather_bracers", 4, 0))
	ws.call("refresh")
	await _frames(2)
	for sl in _slots_with_items(ws):
		(sl as ItemSlot).slot_pressed.emit(sl)
		await _frames(1)
	var n_picked := (ws.get("picked") as Array).size()
	_check(n_picked == 4, "four bag items ticked in the workshop (%d)" % n_picked)
	var pelt0 := GameState.inventory.count(&"wolf_pelt")
	_check(_press("Разобрать (%d шт.)" % n_picked, ws), "workshop salvage button")
	await _frames(2)
	_check((ws.call("salvage_items") as Array).is_empty() and GameState.inventory.count(&"wolf_pelt") > pelt0, "ticked items turned into materials")
	_no_errors("workshop salvage")
	# professions
	ws.call("set_mode", 2)
	await _frames(3)
	GameState.gold = 120
	var lw := ws.find_child("Learn_weaponsmith", true, false) as Button
	_check(lw != null and lw.is_visible_in_tree(), "three professions to learn (weaponsmith button)")
	_check(ws.find_child("Learn_armorsmith", true, false) != null and ws.find_child("Learn_jeweler", true, false) != null, "armorsmith and jeweler buttons")
	if lw:
		lw.pressed.emit()
	await _frames(3)
	_check(Crafting.is_learned(&"weaponsmith") and GameState.gold == 120 - Crafting.LEARN_COST, "weaponsmith learned for %d gold" % Crafting.LEARN_COST)
	(ws.find_child("Learn_armorsmith", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(Crafting.is_learned(&"armorsmith"), "armorsmith learned too")
	(ws.find_child("Learn_jeweler", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(not Crafting.is_learned(&"jeweler") and GameState.gold == 120 - 2 * Crafting.LEARN_COST, "jeweler refused without enough gold")
	GameState.gold = 5000
	(ws.find_child("Learn_jeweler", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(Crafting.is_learned(&"jeweler") and GameState.professions.size() == 3, "all three professions learned")
	# craft to order: a druid staff
	ws.call("set_mode", 1)
	ws.set("prof", &"weaponsmith")
	ws.call("refresh")
	await _frames(3)
	var rows := ws.find_children("Craft_*", "Button", true, false)
	var all_mine := rows.size() > 0
	for r in rows:
		var d := GameDB.get_item(StringName(String(r.name).trim_prefix("Craft_")))
		if d == null or not Crafting.classes_for(d).has(&"druid") or d.slot != &"main_hand":
			all_mine = false
	_check(all_mine and rows.size() >= 7, "weaponsmith list shows druid weapons only (%d)" % rows.size())
	var oak := ws.find_child("Craft_oak_staff", true, false) as Button
	_check(oak != null, "oak staff can be crafted")
	if oak:
		oak.pressed.emit()
	await _frames(3)
	_check(int(ws.get("craft_rarity")) == Rarity.UNCOMMON, "level 1 weaponsmith makes green gear")
	_check(Crafting.check(GameDB.get_item(&"oak_staff"), Rarity.RARE).contains("уровень"), "blue quality needs a higher profession level")
	var cb := ws.find_child("CraftItem", true, false) as Button
	_check(cb != null and cb.disabled, "craft button disabled without materials")
	GameState.inventory.add(ItemInstance.make(&"iron_ore", 60))
	GameState.inventory.add(ItemInstance.make(&"arcane_essence", 30))
	GameState.inventory.add(ItemInstance.make(&"wolf_pelt", 30))
	GameState.inventory.add(ItemInstance.make(&"orc_tusk", 30))
	ws.call("refresh")
	await _frames(3)
	cb = ws.find_child("CraftItem", true, false) as Button
	var xp0 := Crafting.xp_of(&"weaponsmith")
	var before := GameState.inventory.items.size()
	_check(cb != null and not cb.disabled, "craft button enabled with materials")
	if cb == null or cb.disabled:
		print("       (debug: %s, cost %s, ore %d)" % [Crafting.check(GameDB.get_item(&"oak_staff"), int(ws.get("craft_rarity"))), Crafting.cost(GameDB.get_item(&"oak_staff"), int(ws.get("craft_rarity"))), GameState.inventory.count(&"iron_ore")])
	if cb:
		cb.pressed.emit()
	await _frames(3)
	var made: ItemInstance = null
	for it in GameState.inventory.items:
		if it.base_id == &"oak_staff":
			made = it
	_check(made != null and made.rarity == Rarity.UNCOMMON and made.item_level == GameState.level, "crafted a green oak staff of the hero's level")
	_check(Crafting.xp_of(&"weaponsmith") > xp0 and GameState.inventory.items.size() >= before, "crafting gives profession experience")
	_check(made != null and GameState.can_equip(made)["ok"], "the druid can wear the crafted staff")
	# armour from the armorsmith
	ws.set("prof", &"armorsmith")
	ws.call("refresh")
	await _frames(3)
	var chest := ws.find_child("Craft_leather_jerkin", true, false) as Button
	_check(chest != null, "armorsmith list has chest armour")
	if chest:
		chest.pressed.emit()
		await _frames(3)
		_check(_press("Создать", ws), "armour crafted")
		await _frames(2)
	_check(GameState.inventory.items.any(func(it: ItemInstance) -> bool: return it.base_id == &"leather_jerkin"), "leather jerkin in the bag")
	# profession levels raise the quality cap
	GameState.professions[&"weaponsmith"] = 5000
	_check(Crafting.level_of(&"weaponsmith") == Crafting.MAX_LEVEL and Crafting.max_rarity(&"weaponsmith") == Rarity.LEGENDARY, "master weaponsmith makes orange gear")
	GameState.professions[&"weaponsmith"] = 75
	_check(Crafting.level_of(&"weaponsmith") == 2 and Crafting.max_rarity(&"weaponsmith") == Rarity.UNCOMMON, "profession level from experience")
	ui.call("close_window")
	await _frames(2)
	# save round trip
	var saved := GameState.to_dict()
	var js := JSON.new()
	js.parse(JSON.stringify(saved))
	GameState.from_dict(js.data)
	_check(GameState.professions.size() == 3 and Crafting.xp_of(&"weaponsmith") == 75, "professions survive save / load")
	_no_errors("crafting")
	# auto-pickup rarity filter
	var old_pick := Settings.pickup_min_rarity
	var old_auto := Settings.auto_pickup
	Settings.auto_pickup = true
	Settings.pickup_min_rarity = 2
	var green := LootGenerator.create(&"iron_boots", 6, Rarity.UNCOMMON)
	var blue := LootGenerator.create(&"iron_boots", 6, Rarity.RARE)
	_check(not LootDrop.passes_pickup_filter(green) and LootDrop.passes_pickup_filter(blue) and LootDrop.passes_pickup_filter(ItemInstance.make(&"iron_ore", 1)), "pickup filter: from blue, materials always")
	GameState.inventory.items.clear()
	var at := player.global_position + player.facing() * 2.5
	LootDrop.spawn_item(at, green)
	LootDrop.spawn_item(at, blue)
	await _secs(3.0)
	_check(GameState.inventory.items.has(blue) and not GameState.inventory.items.has(green), "auto-pickup took the blue boots and left the green ones")
	Settings.pickup_min_rarity = old_pick
	Settings.auto_pickup = old_auto
	# settings: the two new choices
	ui.call("open_window", &"settings", null)
	await _frames(3)
	var sw: Node = ui.get("current")
	var po := sw.find_child("PickupRarity", true, false) as OptionButton
	_check(po != null and po.item_count == 6, "settings: pickup quality choice (grey / green / blue / purple / gold / red)")
	if po:
		po.select(1)
		po.item_selected.emit(1)
		_check(Settings.pickup_min_rarity == 1, "choosing 'от зелёных' updates the setting")
		po.select(4)
		po.item_selected.emit(4)
		var purple := ItemInstance.make(&"iron_sword", 1)
		purple.rarity = Rarity.EPIC
		var gold_it := ItemInstance.make(&"iron_sword", 1)
		gold_it.rarity = Rarity.LEGENDARY
		_check(Settings.pickup_min_rarity == 4 and not LootDrop.passes_pickup_filter(purple) and LootDrop.passes_pickup_filter(gold_it),
			"'от золотых': purple gear stays, legendary gear is picked up")
		po.select(5)
		po.item_selected.emit(5)
		var red_it := ItemInstance.make(&"iron_sword", 1)
		red_it.rarity = Rarity.MYTHIC
		_check(Settings.pickup_min_rarity == 5 and not LootDrop.passes_pickup_filter(gold_it) and LootDrop.passes_pickup_filter(red_it)
			and LootDrop.passes_pickup_filter(ItemInstance.make(&"potion_health_small", 1)), "'только красные': only mythic gear, potions always")
		po.select(old_pick)
		po.item_selected.emit(old_pick)
	_check(sw.find_child("ControlMode", true, false) is OptionButton, "settings: control mode choice")
	ui.call("close_window")
	await _frames(2)
	_no_errors("pickup filter")


func _mouse_click(at: Vector2, button := MOUSE_BUTTON_LEFT, hold := 2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = at
	ev.global_position = at
	ev.pressed = true
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(ev)
	await _frames(hold)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	Input.parse_input_event(up)
	await _frames(2)


func _mouse_controls() -> void:
	_section("Mouse controls like Lineage 2 (click to move / attack / talk, RMB camera)")
	var old_mode := Settings.control_mode
	Settings.control_mode = 0
	_new_hero(&"knight", 10)
	var world := await _load_world()
	var ui: Node = world.get("ui")
	var player: Player = world.get("player")
	var cam: Camera3D = player.camera_rig.camera
	_check(InputState.clicking(), "mouse controls are on by default on PC")
	var mouse_attack := InputMap.action_get_events(&"attack").filter(func(e: InputEvent) -> bool: return e is InputEventMouseButton)
	_check(mouse_attack.is_empty(), "left mouse button is not an attack button in this mode")
	# walk: click on the ground ahead of the hero
	var pick := _hunt_target(world, 22.0)
	var e: Enemy = pick[0]
	var spot: Vector3 = pick[1]
	if e == null:
		_check(false, "a quiet spot to test the mouse")
		return
	spot.y = float(world.call("ground", spot.x, spot.z)) + 0.2
	var to_e := e.global_position - spot
	to_e.y = 0.0
	var yaw := rad_to_deg(atan2(-to_e.x, -to_e.z))
	player.place_at(spot, yaw)
	await _frames(20)
	# a target the camera actually sees (no tree / rock between the camera and the ground there)
	var dest := spot + to_e.normalized() * 6.0
	var space := (world as Node3D).get_world_3d().direct_space_state
	for dist: float in [6.0, 5.0, 7.0, 4.0, 8.0, 3.5]:
		var cand := spot + to_e.normalized() * dist
		cand.y = float(world.call("ground", cand.x, cand.z))
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cand + (cand - cam.global_position).normalized() * 0.5, 1)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(cand) < 1.0:
			dest = cand
			break
	dest.y = float(world.call("ground", dest.x, dest.z))
	var sp := cam.unproject_position(dest)
	await _mouse_click(sp)
	_check(player.click_mover.order == ClickMover.Order.MOVE, "left click on the ground orders a walk")
	var clicked: Variant = player.click_mover.dest
	for i in 240:
		await get_tree().process_frame
		if player.click_mover.order == ClickMover.Order.NONE:
			break
	var flat := Vector2(player.global_position.x - (clicked as Vector3).x, player.global_position.z - (clicked as Vector3).z).length()
	_check(flat < 1.0 and (clicked as Vector3).distance_to(dest) < 1.5, "the hero walked to the clicked spot (%.2f m off)" % flat)
	# a keyboard press cancels the walk
	player.click_mover.order_move(player.global_position + to_e.normalized() * 10.0)
	Input.action_press(&"move_back")
	await _frames(3)
	Input.action_release(&"move_back")
	_check(player.click_mover.order == ClickMover.Order.NONE, "keyboard movement cancels the mouse order")
	# attack: click on the monster
	await _frames(10)
	if not is_instance_valid(e) or e.is_dead():
		e = _nearest_enemy(player)
	var hp0 := e.hp
	var aim := cam.unproject_position(e.global_position + Vector3.UP * 0.8)
	_check(player.click_mover.pick(aim) == e, "the monster under the cursor is picked")
	await _mouse_click(aim)
	_check(player.click_mover.order == ClickMover.Order.ATTACK and player.combat.target == e, "left click on a monster targets it")
	for i in 900:
		await get_tree().process_frame
		player.heal(99999.0, false)
		if not is_instance_valid(e) or e.is_dead() or e.hp < hp0:
			break
	_check(not is_instance_valid(e) or e.is_dead() or e.hp < hp0, "the hero runs up and hits the clicked monster")
	player.click_mover.cancel()
	# talk: click on the merchant
	var npc := _npc(&"merchant")
	var npos := npc.global_position
	var away := Vector3(npos.x + 7.0, 0.0, npos.z + 0.5)
	away.y = float(world.call("ground", away.x, away.z)) + 0.2
	var tn := npos - away
	tn.y = 0.0
	player.place_at(away, rad_to_deg(atan2(-tn.x, -tn.z)))
	await _frames(20)
	var np := cam.unproject_position(npos + Vector3.UP * 1.0)
	_check(player.click_mover.pick(np) == npc, "the NPC under the cursor is picked")
	await _mouse_click(np)
	_check(player.click_mover.order == ClickMover.Order.INTERACT, "left click on an NPC orders to go and talk")
	for i in 300:
		await get_tree().process_frame
		if ui.get("current") != null:
			break
	_check(ui.get("current") != null, "the hero walked up and the merchant's window opened (%s)" % ui.get("current_id"))
	if ui.get("current") != null:
		ui.call("close_window")
	await _frames(3)
	# camera: hold the right button and drag
	var yaw0 := player.camera_rig.yaw
	var mid := Vector2(800, 450)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_RIGHT
	down.position = mid
	down.global_position = mid
	down.pressed = true
	down.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(down)
	await _frames(2)
	_check(player.camera_rig.rotating, "right button held: the camera turns")
	for k in 5:
		var mm := InputEventMouseMotion.new()
		mm.relative = Vector2(40, 0)
		mm.position = mid
		mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
		Input.parse_input_event(mm)
		await _frames(1)
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	Input.parse_input_event(up)
	await _frames(3)
	_check(absf(player.camera_rig.yaw - yaw0) > 10.0 and not player.camera_rig.rotating, "dragging with the right button turned the camera (%.0f deg)" % (player.camera_rig.yaw - yaw0))
	_check(player.click_mover.order == ClickMover.Order.NONE, "the right button does not move the hero")
	# the action controls bring the mouse attack back
	Settings.control_mode = 1
	var back := InputMap.action_get_events(&"attack").filter(func(ev: InputEvent) -> bool: return ev is InputEventMouseButton)
	_check(not back.is_empty() and not InputState.clicking(), "action controls: left mouse button attacks again")
	Settings.control_mode = old_mode
	_no_errors("mouse controls")


func _finish() -> void:
	# nothing may be left behind once the world is gone and caches are cleared
	get_tree().paused = false
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await _frames(5)
	ModelLibrary.clear()
	IconPainter.clear_cache()
	await _frames(2)
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > 0:
		Node.print_orphan_nodes()
	_check(orphans == 0, "no orphan nodes after leaving the world (%d)" % orphans)
	_no_errors("shutdown")
	var w := _log.warnings
	if w.size() > 0:
		print("\n[systems] %d warnings (first 10):" % w.size())
		for m in w.slice(0, 10):
			print("   ~ ", m)
	print("\n[systems] %d/%d checks passed, %.1f s" % [_checks - _fails.size(), _checks, (Time.get_ticks_msec() - _t0) / 1000.0])
	for f in _fails:
		print("   - FAIL: ", f)
	SaveManager.delete_save()
	get_tree().paused = false
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await _frames(3)
	OS.remove_logger(_log)
	get_tree().quit(1 if _fails.size() > 0 else 0)


# ------------------------------------------------------------------ update 1.7
## Best usable gear for the current hero at its level: for every slot the
## highest-level template it may wear, rolled epic at the hero's level.
func _gear_up() -> void:
	var best := {}
	for d: ItemData in GameDB.items.values():
		if not d.is_equipment() or d.required_level > GameState.level or not LootGenerator.usable_by_hero(d):
			continue
		var it := LootGenerator.create(d.id, GameState.level, 3)
		if it == null or not GameState.can_equip(it)["ok"]:
			continue
		var slot := GameState.slot_for(it)
		if slot == &"off_hand" and best.has(&"main_hand") and GameState.takes_both_hands((best[&"main_hand"] as ItemInstance).data()):
			continue
		var cur: ItemInstance = best.get(slot)
		if cur == null or d.item_level > cur.data().item_level or (d.item_level == cur.data().item_level and d.rank > cur.data().rank):
			best[slot] = it
	GameState.equipment.clear()
	for slot: StringName in best:
		GameState.equipment[slot] = best[slot]
	var progress := true
	while progress:
		progress = false
		for t: TalentData in GameState.class_data().talents:
			if GameState.can_rank_talent(t) and GameState.rank_talent(t):
				progress = true


func _region_monster(lvl: int, slot: int) -> MonsterData:
	var region: RegionData = null
	for r: RegionData in GameDB.regions_sorted():
		if lvl >= r.min_level and lvl <= r.max_level:
			region = r
	var by_region := {
		&"emerald_meadows": ["skeleton_warrior"], &"enchanted_forest": ["alpha_wolf"], &"desert_sun": ["sand_mummy"],
		&"ice_mountains": ["frost_wolf"], &"burning_hell": ["hellhound"], &"sky_kingdom": ["sky_guardian"],
		&"chaos_abyss": ["void_knight"], &"twilight_marsh": ["drowned_knight"], &"crystal_peaks": ["crystal_sentinel"],
		&"necropolis": ["death_knight"], &"astral_wastes": ["star_sentinel"], &"eternity_throne": ["eternal_guard"]}
	var ids: Array = by_region.get(region.id if region else &"", ["void_knight"])
	var md := GameDB.get_monster(StringName(ids[mini(slot, ids.size() - 1)]))
	return md if md else GameDB.get_monster(&"void_knight")


func _v17_round() -> void:
	_section("Update 1.7: balance to level 300, rank growth, new skills, grass and ambient life")
	# rank items: a fresh rank always beats an older rank dropped at the same level
	var r6 := GameDB.get_item(&"knight_longsword_r6")
	var r7 := GameDB.get_item(&"knight_longsword_r7")
	if r6 == null or r7 == null:
		for d: ItemData in GameDB.items.values():
			if d.rank == 7 and d.slot == &"main_hand":
				r7 = d
				r6 = GameDB.get_item(StringName(String(d.id).trim_suffix("_r7") + "_r6"))
				if r6:
					break
	_check(r6 != null and r7 != null, "rank VI and VII versions of one weapon exist")
	if r6 and r7:
		var a6 := 0.0
		var a7 := 0.0
		for k in r6.base_stats:
			if not (k in Stats.PERCENT):
				a6 += ((r6.base_stats[k] as Vector2).x + (r6.base_stats[k] as Vector2).y) * 0.5 * LootGenerator.level_scale(r6, r7.item_level)
				a7 += ((r7.base_stats[k] as Vector2).x + (r7.base_stats[k] as Vector2).y) * 0.5 * LootGenerator.level_scale(r7, r7.item_level)
		_check(a7 > a6 and a6 > 0.0, "a rank VII %s beats rank VI dropped at level %d (%.0f > %.0f)" % [r7.display_name, r7.item_level, a7, a6])
		_check(is_equal_approx(LootGenerator.level_scale(GameDB.get_item(StringName(String(r7.id).trim_suffix("_r7"))), 50), 1.0 + 0.11 * (50 - GameDB.get_item(StringName(String(r7.id).trim_suffix("_r7"))).item_level)) or GameDB.get_item(StringName(String(r7.id).trim_suffix("_r7"))).item_level > 50,
			"ordinary items keep their 11%%-per-level growth")
	_check(is_equal_approx(Enemy.high_level_mult(70), 1.0) and is_equal_approx(Enemy.high_level_dmg_mult(70), 1.0) and Enemy.high_level_mult(300) > 1.5 and Enemy.high_level_dmg_mult(300) > Enemy.high_level_mult(300) and Enemy.high_level_mult(100) < 1.4,
		"monsters harden smoothly past level 70 (HP x%.2f / damage x%.2f at 300)" % [Enemy.high_level_mult(300), Enemy.high_level_dmg_mult(300)])
	# balance: well-geared hero against a typical monster of its level
	var rows: Array[String] = []
	var bad: Array[String] = []
	for cid: StringName in GameDB.class_order:
		for lvl: int in [30, 70, 100, 150, 200, 250, 300]:
			_new_hero(cid, 1)
			while GameState.level < lvl:
				GameState.add_xp(maxi(5000, Progression.xp_to_next(GameState.level)))
			_gear_up()
			var st := GameState.compute_stats(false)
			var cd := GameState.class_data()
			var md := _region_monster(lvl, 0)
			var e := Enemy.new()
			e.setup(md, lvl, 0, Vector3.ZERO)
			e.compute_stats()
			var power := float(st.get(&"spell_power" if cd.basic_attack.uses_spell_power else &"attack", 10.0))
			var hit := power * cd.basic_attack.damage_mult * (1.0 + float(st.get(&"crit_chance", 0.05)) * (0.5 + float(st.get(&"crit_damage", 0.5))))
			var res := float(md.resistances.get(cd.basic_attack.damage_type, 0.0))
			var dealt := CombatMath.mitigate(hit, cd.basic_attack.damage_type, e.armor, res, lvl)
			var taken := CombatMath.mitigate(e.damage * Settings.enemy_damage_mult(), md.damage_type, float(st.get(&"armor", 0.0)), CombatMath.player_resist(md.damage_type, st), lvl)
			var to_kill := e.max_hp / maxf(dealt, 1.0)
			var to_die := float(st.get(&"max_hp", 100.0)) / maxf(taken, 1.0)
			rows.append("%s %d: %.1f hits to kill, %.1f hits to die" % [cid, lvl, to_kill, to_die])
			if to_kill < 1.5 or to_kill > 45.0 or to_die < 4.0:
				bad.append("%s %d (%.1f/%.1f)" % [cid, lvl, to_kill, to_die])
			e.free()
	for r in rows:
		print("       " + r)
	_check(bad.is_empty(), "every class stays in a fair fight from level 30 to 300 %s" % ", ".join(bad))
	# new skills: seven per class, the druid's buff works in game
	for cd2: CharacterClassData in GameDB.classes.values():
		var buffs := cd2.skills.filter(func(sk: SkillData) -> bool: return sk.kind == SkillData.Kind.BUFF and not sk.is_ultimate)
		_check(cd2.skills.size() == 7 and buffs.size() >= 1, "%s: 7 skills with a buff (%d)" % [cd2.id, cd2.skills.size()])
	_new_hero(&"druid", 24)
	var world := await _load_world()
	var player: Player = world.get("player")
	var combat := player.combat
	var slots := combat.skill_slots()
	_check(slots.size() == 7 and slots[4] != null and slots[4].is_ultimate and slots[5] != null and slots[6] != null and slots[6].id == &"wild_spirit", "druid bar: ultimate in slot R, new skills on 5 and 6")
	var as0 := GameState.get_stat(Stats.ATTACK_SPEED)
	combat.cooldowns.clear()
	player.restore_mana(99999.0)
	await _tap_key(KEY_6)
	await _frames(40)
	_check(combat.cooldowns.has(&"wild_spirit") and (player.get("_buffs") as Dictionary).has(&"wild_spirit"), "key 6 casts «Дух дикой природы» and the buff is on")
	_check(GameState.get_stat(Stats.ATTACK_SPEED) > as0 + 0.15, "the druid buff raises attack speed (%.2f -> %.2f)" % [as0, GameState.get_stat(Stats.ATTACK_SPEED)])
	for i in 200:
		if not combat.is_attacking():
			break
		await get_tree().process_frame
	await _tap_key(KEY_5)
	await _frames(40)
	_check(combat.cooldowns.has(&"thorn_storm"), "key 5 casts «Терновый вихрь»")
	var hud: Node = (world.get("ui") as Node).get("hud")
	var shown := {}
	for c in hud.find_children("*", "ActionButton", true, false):
		if (c as Control).is_visible_in_tree():
			shown[String((c as ActionButton).action)] = true
	_check(shown.has("skill_5") and shown.has("skill_6"), "the HUD shows buttons for skills 5 and 6")
	# graphics: grass patches and ambient life in the meadows
	Settings.apply_preset(2)
	await _frames(60)
	var grass: GrassField = world.get("grass")
	_check(grass != null and grass.patch_count() >= 3, "living grass grows around the hero (%d patches)" % (grass.patch_count() if grass else 0))
	if grass:
		var mm_total := 0
		for mi in grass.get_children():
			mm_total += (mi as MultiMeshInstance3D).multimesh.instance_count
		_check(mm_total > 300, "grass tufts: %d" % mm_total)
		_check(grass.meadow(0.0, 0.0) == 0.0 or world.call("grass_blocked", 0.0, 0.0), "no grass inside the village square")
	var life: AmbientLife = world.get("life")
	_check(life != null and life.emitter_count() >= 2, "butterflies and light motes fly in the meadows (%d emitters)" % (life.emitter_count() if life else 0))
	_check(world.find_child("Vignette", false, false) != null, "the soft vignette layer is there")
	Settings.apply_preset(0)
	await _frames(10)
	_check(grass == null or not grass.visible, "grass is off on the lowest preset")
	_check(life == null or life.emitter_count() == 0, "ambient life is off on the lowest preset")
	Settings.apply_preset(2)
	await _loot_readability(world, player)
	_no_errors("update 1.7")


## A dungeon-sized loot pile must stay readable: few plates, few pillars,
## no lamp per item, skipped junk does not glow and fades out.
func _loot_readability(world: Node, player: Player) -> void:
	for n in get_tree().get_nodes_in_group(&"loot"):
		n.queue_free()
	await _frames(2)
	var auto0 := Settings.auto_pickup
	var min0 := Settings.pickup_min_rarity
	Settings.auto_pickup = true
	Settings.pickup_min_rarity = 3
	var ids: Array[StringName] = []
	for d: ItemData in GameDB.items.values():
		if d.is_equipment() and d.rank <= 1:
			ids.append(d.id)
		if ids.size() >= 10:
			break
	var drops: Array[LootDrop] = []
	var origin := player.global_position + player.facing() * 4.0
	for i in 40:
		var it := LootGenerator.create(ids[i % ids.size()], GameState.level, [0, 1, 2, 2, 3, 4, 1, 2][i % 8])
		var ld := LootDrop.spawn_item(origin + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), it)
		ld.no_auto_pickup = false
		drops.append(ld)
	# keep the hero from vacuuming the good ones up during the check
	Settings.auto_pickup = false
	await _frames(70)
	var labels := 0
	var beams := 0
	var lights := 0
	for ld in drops:
		if not is_instance_valid(ld):
			continue
		for c in ld.get_children():
			if c is Label3D and (c as Label3D).visible:
				labels += 1
			elif c is MeshInstance3D and (c as MeshInstance3D).visible and (c as MeshInstance3D).material_override is ShaderMaterial and ((c as MeshInstance3D).material_override as ShaderMaterial).shader.resource_path.ends_with("loot_beam.gdshader"):
				beams += 1
			elif c is OmniLight3D and (c as OmniLight3D).visible:
				lights += 1
	_check(labels >= 1 and labels <= LootDrop.MAX_LABELS, "a pile of 40 drops shows at most %d name plates (%d)" % [LootDrop.MAX_LABELS, labels])
	_check(beams >= 1 and beams <= LootDrop.MAX_BEAMS, "and at most %d light pillars (%d)" % [LootDrop.MAX_BEAMS, beams])
	_check(lights <= LootDrop.MAX_LIGHTS, "and at most %d item lamps (%d)" % [LootDrop.MAX_LIGHTS, lights])
	var green := drops.filter(func(ld: LootDrop) -> bool: return is_instance_valid(ld) and ld.item.rarity <= 1)
	var green_beams := 0
	for ld: LootDrop in green:
		for c in ld.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).visible and (c as MeshInstance3D).material_override is ShaderMaterial:
				green_beams += 1
	_check(green.size() > 0 and green_beams == 0, "grey and green drops have no light pillar")
	# left-behind junk fades out after a minute, good loot stays
	Settings.auto_pickup = true
	var junk: LootDrop = null
	var keep: LootDrop = null
	for ld in drops:
		if is_instance_valid(ld) and ld.is_left_behind() and junk == null:
			junk = ld
		elif is_instance_valid(ld) and ld.item.rarity >= 4 and keep == null:
			keep = ld
	_check(junk != null and keep != null and not keep.is_left_behind(), "the rarity filter marks skipped drops as left behind")
	if junk and keep:
		player.place_at(player.global_position + Vector3(0, 0, 40), 0.0)   # out of auto-loot reach
		junk.set("_landed_at", -LootDrop.JUNK_LIFETIME - 1.0)
		keep.set("_landed_at", -LootDrop.JUNK_LIFETIME - 1.0)
		await _frames(60)
		_check(not is_instance_valid(junk) or junk.is_queued_for_deletion() or not junk.is_in_group(&"loot"), "left-behind junk fades out after %d s" % int(LootDrop.JUNK_LIFETIME))
		_check(is_instance_valid(keep) and keep.is_in_group(&"loot"), "a legendary drop stays on the ground")
	Settings.auto_pickup = auto0
	Settings.pickup_min_rarity = min0
	for n in get_tree().get_nodes_in_group(&"loot"):
		n.queue_free()
	# floating numbers are capped
	for i in 60:
		Vfx.damage_number(player.global_position + Vector3.UP * 2.0, str(1000 + i), Color.WHITE, i % 10 == 0)
	await _frames(2)
	var nums := get_tree().get_nodes_in_group(&"float_numbers").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
	_check(nums <= Vfx.MAX_NUMBERS, "a big fight shows at most %d floating numbers (%d)" % [Vfx.MAX_NUMBERS, nums])
	# the loot feed merges repeats into one row
	var hud: Hud = (world.get("ui") as Node).get("hud")
	var box: Control = hud.get("_loot_box")
	for c in box.get_children():
		c.free()
	var ore := LootGenerator.create(&"iron_ore", 1, 0)
	if ore == null:
		for d: ItemData in GameDB.items.values():
			if not d.is_equipment() and d.stack_max > 1:
				ore = LootGenerator.create(d.id, 1, 0)
				break
	for i in 3:
		EventBus.item_looted.emit(ore)
	await _frames(2)
	var rows := box.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(rows.size() == 1 and (rows[0].get_meta(&"feed_label") as Label).text.ends_with("×3"), "three identical pickups show as one feed row «×3» (%d rows)" % rows.size())
	# 1.8.1: the rare-loot card is small, top-right under the minimap, and goes away
	var gui := world.get("ui") as Node
	gui.call("show_rare_item", LootGenerator.create(&"iron_sword", 10, Rarity.LEGENDARY))
	await _secs(0.8)
	var card := gui.find_child("RareLoot", true, false) as Control
	var vp := get_viewport().get_visible_rect().size
	if card == null:
		_check(false, "a rare drop shows the loot card")
	else:
		var r := card.get_global_rect()
		var map_r := (hud.get("_map_col") as Control).get_global_rect()
		_check(r.size.x < vp.x * 0.3 and r.size.y < vp.y * 0.3, "the rare-loot card is compact (%s of %s)" % [r.size, vp])
		_check(r.position.x > vp.x * 0.6 and r.position.y >= map_r.end.y - 1.0, "the rare-loot card sits top-right under the minimap (%s)" % r.position)
		_check(not r.has_point(vp * 0.5), "the rare-loot card leaves the screen centre free")
		await _secs(4.8)
		_check(not is_instance_valid(card) or card.is_queued_for_deletion() or not card.is_inside_tree(), "the rare-loot card goes away by itself")


# ------------------------------------------------------------------ 1.8 heroes
func _parts(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).is_visible_in_tree() and (mi as MeshInstance3D).mesh:
			out.append(String(mi.name))
	out.sort()
	return out


func _hero(look: Dictionary, cid: StringName, eq: Dictionary) -> HeroModel:
	var h := HeroModel.new()
	add_child(h)
	h.build(look, cid, eq)
	return h


func _heroes_round() -> void:
	_section("1.8 heroes: every class and gender, creator options, NPC looks, helmet toggle, old saves")
	var menu_script: Script = load("res://scripts/main/main_menu.gd")
	# --- every class x gender builds with its weapons and all its skill animations
	for cid: StringName in GameDB.class_order:
		var cd := GameDB.get_class_data(cid)
		var eq: Dictionary = menu_script.call("_starter_equipment", cid)
		for g: String in ["female", "male"]:
			var look := GameState.default_appearance()
			look["gender"] = g
			var h := _hero(look, cid, eq)
			var parts := _parts(h)
			var tris := 0
			for mi in h.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).is_visible_in_tree() and (mi as MeshInstance3D).mesh:
					for si in (mi as MeshInstance3D).mesh.get_surface_count():
						tris += (mi as MeshInstance3D).mesh.surface_get_array_index_len(si) / 3
			_check((parts.size() >= 6 or h.is_heroine()) and tris > 8000, "%s %s: smooth model (%d parts, %d tris)" % [cid, g, parts.size(), tris])
			var in_hand := 0
			for slot_node in h.find_children("kslot_*", "", true, false):
				if String(slot_node.name) == "kslot_head":
					continue
				in_hand += slot_node.find_children("*", "MeshInstance3D", true, false).size()
			_check(in_hand > 0 or cid == &"archer", "%s %s: weapon in hand (%d meshes)" % [cid, g, in_hand])
			var missing: Array[String] = []
			for sk in cd.skills:
				var an: StringName = sk.get("animation") if sk.get("animation") != null else &""
				if an != &"" and not h.has_anim(an):
					missing.append(String(an))
			for an2: StringName in [&"Idle", &"Running_A", &"Walking_A", &"Death_A", &"Hit_A", &"Dodge_Forward", &"Interact", &"Cheer"]:
				if not h.has_anim(an2):
					missing.append(String(an2))
			_check(missing.is_empty(), "%s %s: every skill / move animation exists%s" % [cid, g, "" if missing.is_empty() else " (missing " + ", ".join(missing) + ")"])
			h.free()
	_no_errors("all classes and genders")
	# --- each creator option changes the model
	for g: String in ["female", "male"]:
		var seen := {}
		for i in (HeroModel.HAIR_STYLES[g] as Array).size():
			var look := GameState.default_appearance()
			look["gender"] = g
			look["hair_style"] = i
			look["lisa"] = false
			var h := _hero(look, &"mage", {})
			seen["|".join(_parts(h)) + str(h.find_children("Braid*", "", true, false).size())] = true
			h.free()
		_check(seen.size() == (HeroModel.HAIR_STYLES[g] as Array).size(), "%s: all %d hairstyles look different" % [g, seen.size()])
	var beards := {}
	for b in HeroModel.BEARDS.size():
		var look := GameState.default_appearance()
		look["gender"] = "male"
		look["beard"] = b
		var h := _hero(look, &"mage", {})
		beards["|".join(_parts(h))] = true
		h.free()
	_check(beards.size() == HeroModel.BEARDS.size(), "4 beard options look different")
	for e in 3:
		var look := GameState.default_appearance()
		look["ears"] = e
		look["lisa"] = false
		var h := _hero(look, &"mage", {})
		var p := _parts(h)
		_check((e == 0 and not p.has("Ear_1") and not p.has("Ear_2")) or (e > 0 and p.has("Ear_%d" % e)), "ears option %d shows the right ears" % e)
		h.free()
	var acc_counts := {}
	for a in HeroModel.ACCESSORIES.size():
		var look := GameState.default_appearance()
		look["accessory"] = a
		look["lisa"] = false
		var h := _hero(look, &"mage", {})
		acc_counts[a] = h.find_children("*", "MeshInstance3D", true, false).size()
		h.free()
	_check(acc_counts.values().max() > acc_counts[0], "accessories add jewellery meshes")
	for ht in 3:
		var look := GameState.default_appearance()
		look["height"] = ht
		var h := _hero(look, &"mage", {})
		acc_counts["h%d" % ht] = (h.get("_rig_root") as Node3D).scale.y
		h.free()
	_check(float(acc_counts["h0"]) < float(acc_counts["h1"]) and float(acc_counts["h1"]) < float(acc_counts["h2"]), "height option scales the hero")
	_no_errors("creator options")
	# --- helmet toggle hides the helmet and shows the hair
	var klook := GameState.default_appearance()
	klook["lisa"] = false     # the modular knight (female knights default to the Valkyrie)
	var keq: Dictionary = menu_script.call("_starter_equipment", &"knight")
	var kh := _hero(klook, &"knight", keq)
	var with_helmet := _parts(kh)
	klook["show_helmet"] = false
	kh.free()
	kh = _hero(klook, &"knight", keq)
	var bare := _parts(kh)
	_check(with_helmet != bare and bare.has("Hair_Long") and not with_helmet.has("Hair_Long"), "hiding the helmet shows the hair")
	kh.free()
	# --- NPCs: varied people with the new models
	_new_hero(&"knight", 5)
	GameState.appearance["lisa"] = false
	GameState.equipment = menu_script.call("_starter_equipment", &"knight")
	GameState.compute_stats(false)
	var world := await _load_world()
	var npcs := get_tree().get_nodes_in_group(&"npcs")
	if npcs.is_empty():
		npcs = world.find_children("*", "NPC", true, false)
	var looks := {}
	var men := 0
	for n in npcs:
		var m: Variant = n.get("model")
		if m is HeroModel:
			var full: Dictionary = n.call("appearance_full")
			looks[str(full)] = true
			if String(full.get("gender", "")) == "male":
				men += 1
	_check(npcs.size() >= 5 and looks.size() == npcs.size(), "%d NPCs, every one looks different" % npcs.size())
	_check(men > 0 and men < npcs.size(), "NPCs are men and women (%d men)" % men)
	_no_errors("NPC looks")
	# --- helmet toggle in the character window (knight wears a helmet)
	GameState.appearance["show_helmet"] = true
	var wui: Node = world.get("ui")
	wui.call("open_window", &"character")
	await _frames(5)
	var hb := (wui.get("current") as Node).find_child("HelmetToggle", true, false) as Button
	_check(hb != null, "character window has the helmet toggle")
	var pl_model: Node = (world.get("player") as Node).get("model")
	if hb:
		var before_parts := _parts(pl_model)
		hb.pressed.emit()
		await _frames(3)
		_check(not bool(GameState.appearance["show_helmet"]), "helmet toggle hides the helmet")
		_check(_parts(pl_model) != before_parts or false, "the hero in the world changes too")
		hb.pressed.emit()
		await _frames(3)
		_check(bool(GameState.appearance["show_helmet"]), "helmet toggle shows it again")
	wui.call("close_window")
	await _frames(3)
	_no_errors("helmet toggle")
	# --- saves: appearance round trip, v1 saves migrate, garbage is cleaned
	_new_hero(&"assassin", 3)
	GameState.appearance.merge({"gender": "male", "hair_style": 4, "beard": 3, "ears": 2, "eye_glow": true, "paint": 2, "eye_color": "c040ff"}, true)
	_check(SaveManager.save_game(), "save with a custom look")
	GameState.reset_new_game()
	_check(SaveManager.load_game() and int(GameState.appearance["hair_style"]) == 4 and int(GameState.appearance["beard"]) == 3 and bool(GameState.appearance["eye_glow"]) and String(GameState.appearance["eye_color"]) == "c040ff", "custom look survives save / load")
	_write(SaveManager.save_path, JSON.stringify({"version": 1, "state": {"has_character": true, "class": "berserker", "appearance": {"gender": "male", "hair_style": 2, "face": 2, "accessory": 3}}}))
	GameState.reset_new_game()
	_check(SaveManager.load_game() and int(GameState.appearance["beard"]) == 3 and int(GameState.appearance["hair_style"]) == 0 and int(GameState.appearance["accessory"]) == 1, "v1 save: northern beard and flower carried over")
	_write(SaveManager.save_path, JSON.stringify({"version": 2, "state": {"has_character": true, "class": "mage", "appearance": {"gender": "robot", "hair_color": "zzz", "eye_glow": "yes", "hair_style": -5, "body": 7}}}))
	GameState.reset_new_game()
	_check(SaveManager.load_game() and GameState.appearance["gender"] == "female" and GameState.appearance["hair_color"] == "6b3a1e" and GameState.appearance["eye_glow"] == false and int(GameState.appearance["hair_style"]) == 0 and GameState.appearance["body"] == "athletic", "broken look values fall back to defaults")
	var gh := _hero(GameState.appearance, GameState.class_id, {})
	gh.free()
	_no_errors("hero saves")
	SaveManager.delete_save()


# ------------------------------------------------------------------ 1.10 spell visuals
func _fx_count() -> int:
	return get_tree().current_scene.get_child_count() if get_tree().current_scene else 0


func _spells_round() -> void:
	_section("1.10 spell visuals: fire, ice, lightning, blink, meteors, element bolts, valley mist")
	_check(SpellFx.element_visual(&"arcane_bolt", "frost") == &"bolt_frost" and SpellFx.element_visual(&"arcane_orb", "fire") == &"orb_fire"
		and SpellFx.element_visual(&"arcane_bolt", "") == &"arcane_bolt", "mage bolts map to element visuals")
	var look := GameState.default_appearance()
	look["lisa"] = true
	look["outfit"] = 2   # frost
	GameState.create_character("Тест", &"mage", look)
	Quests.reset()
	while GameState.level < 30:
		GameState.add_xp(5000)
	var world := await _load_world()
	var player: Player = world.get("player")
	await _secs(1.0)
	_log.take_errors()
	var el := player.model.spell_element() if player.model else ""
	_check(player.model != null and player.model.is_lisa() and el != "", "Lisa casts in an element (%s)" % el)
	var water := world.find_child("Water", false, false)
	var env: Environment = world.get("env")
	_check(water == null or (env != null and env.fog_height_density > 0.0 and absf(env.fog_height - float(world.get("terrain").water_level) - 1.3) < 0.01),
		"low mist hangs over the water (height fog)")
	# projectiles build their element bodies
	var at := player.global_position + Vector3(0, 1.3, 0)
	var kinds := [&"fireball", &"meteor", &"arcane_bolt", &"arcane_orb", &"bolt_fire", &"bolt_frost", &"bolt_nature", &"orb_frost", &"orb_nature", &"thorn", &"vine_orb"]
	var built := 0
	for k: StringName in kinds:
		var pr := Projectile.spawn(at, Vector3.FORWARD, 0.0, null, 0, SpellFx.color_of("fire"), k)
		if bool(pr.get("_spell")) and pr.get_child_count() >= 2:
			built += 1
		pr.queue_free()
	_check(built == kinds.size(), "every spell projectile gets its own body (%d/%d)" % [built, kinds.size()])
	var fp := Projectile.spawn(at, Vector3.FORWARD, 0.0, null, 0, Color.ORANGE, &"fireball")
	_check(fp.find_child("FireOrb", true, false) != null, "the fireball is a living flame orb")
	fp.queue_free()
	await _frames(3)
	# every effect spawns, animates and cleans itself up
	var base := _fx_count()
	var p0 := player.global_position
	SpellFx.explosion(p0 + Vector3(3, 1, 0), 3.2)
	SpellFx.meteor_impact(p0 + Vector3(-3, 0, 0), 2.6)
	SpellFx.ice_nova(p0, 5.0)
	SpellFx.lightning(p0 + Vector3.UP * 1.4, p0 + Vector3(6, 1, 2), SpellFx.color_of("lightning"))
	SpellFx.blink(p0, p0 + Vector3(0, 0, 8), SpellFx.color_of("arcane"))
	SpellFx.arcane_burst(p0 + Vector3(0, 1, 3), SpellFx.color_of("arcane"))
	SpellFx.nature_burst(p0 + Vector3(0, 1, -3), SpellFx.color_of("nature"))
	SpellFx.ice_shatter(p0 + Vector3(2, 1, 2))
	await _frames(2)
	var crystals := 0
	for mi in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
		var sm := (mi as MeshInstance3D).material_override as ShaderMaterial
		if sm and sm.shader == SpellFx.ICE_SHADER:
			crystals += 1
	_check(_fx_count() > base + 10 and crystals >= 12, "spells spawn layered effects (%d nodes, %d ice crystals)" % [_fx_count() - base, crystals])
	await _secs(6.0)
	_check(_fx_count() <= base + 1, "spell effects clean themselves up (%d left)" % (_fx_count() - base))
	_no_errors("spell effects")
	# the real mage skills, cast at a monster
	var cd := GameDB.get_class_data(&"mage")
	var en := _nearest_enemy(player)
	var cast := 0
	var list: Array = [cd.basic_attack, cd.heavy_attack]
	list.append_array(cd.skills)
	for sk: SkillData in list:
		if sk == null:
			continue
		SkillExecutor.execute(sk, player, en if en and is_instance_valid(en) else null)
		cast += 1
		await _secs(0.4)
	await _secs(4.0)
	_check(cast >= 6, "every mage skill casts with the new visuals (%d)" % cast)
	_no_errors("mage skills with the new visuals")
