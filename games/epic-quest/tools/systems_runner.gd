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
		if btn.text.begins_with(text) and btn.is_visible_in_tree() and not btn.disabled and not btn.is_queued_for_deletion():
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
	if only in ["", "fonts"]:
		var turned := CombatMath.turn_towards(Vector3(0, 0, 1), Vector3(0, 0, -1), 0.5)
		var turned2 := CombatMath.turn_towards(Vector3(0.0001, 0, 1), Vector3(-0.0001, 0, -1), 1.0)
		_check(is_equal_approx(turned.length(), 1.0) and absf(turned.z) < 0.01 and turned2.distance_to(Vector3(0, 0, -1)) < 0.01, "turning to the opposite direction is stable")
		_fonts_and_icons()
		_no_errors("font/icon checks")
	if only in ["", "items"]:
		await _items()
		_no_errors("item checks")
	if only in ["", "classes"]:
		for cid: StringName in GameDB.class_order:
			await _class_combat(cid)
	if only in ["", "quests", "talents", "trade", "chests"]:
		await _quest_chain()
	if only in ["", "talents"]:
		await _talents()
	if only in ["", "trade"]:
		await _trade_and_craft()
	if only in ["", "chests"]:
		await _chests()
	if only in ["", "soak"]:
		await _soak()
	if only in ["", "presets"]:
		await _preset_parity()
	if only in ["", "keys"]:
		await _key_rebinding()
	if only in ["", "saves"]:
		await _save_robustness()
	if only in ["", "auto"]:
		await _auto_hunt_and_loot()
	_finish()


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


func _auto_hunt_and_loot() -> void:
	_section("Auto-hunt, per-skill auto toggles, auto-loot")
	for cid: StringName in [&"knight", &"mage"]:
		_new_hero(cid, 12)
		var world := await _load_world()
		var player: Player = world.get("player")
		var ui: Node = world.get("ui")
		var e := _nearest_enemy(player)
		if e == null:
			_check(false, "%s: a monster to hunt" % cid)
			continue
		var to := e.global_position - player.global_position
		to.y = 0.0
		player.place_at(e.global_position - to.normalized() * (22.0 if GameState.class_data().ranged else 13.0), atan2(to.x, to.z))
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
			if GameState.kills >= kills0 + 2 and casts.size() >= 2:
				break
		_check(moved > 3.0, "%s: the hero walks to the monsters by himself (%.1f m)" % [cid, moved])
		_check(GameState.kills > kills0 or _hp_near(player, 40.0) < hp_e0, "%s: auto-hunt fights (kills +%d)" % [cid, GameState.kills - kills0])
		var ult := player.combat.skill_slots()[4]
		_check(casts.size() >= 1, "%s: auto-hunt casts skills (%s)" % [cid, ", ".join(casts.map(func(x: StringName) -> String: return String(x)))])
		_check(not casts.has(ult.id) or GameState.is_auto_skill(ult), "%s: the ultimate stays manual by default" % cid)
		# switch every skill off in the skills window: only basic attacks remain
		ui.call("open_window", &"skills", null)
		await _frames(3)
		var win: Node = ui.get("current")
		(win.get("_tabs") as TabBar).current_tab = 0   # spare talent points open the talents tab first
		await _frames(3)
		var toggles := win.find_children("Auto_*", "CheckButton", true, false)
		_check(toggles.size() == 5, "%s: 5 per-skill auto switches in the skills window (%d)" % [cid, toggles.size()])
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
		for i in 360:
			await get_tree().process_frame
			player.heal(99999.0, false)
			player.restore_mana(99999.0)
			if i % 60 == 0 and OS.get_environment("AH_DEBUG") != "":
				var f := player.auto_hunt.foe
				print("   dbg pos=%s foe=%s d=%.1f mv=%s st=%d att=%s fstate=%s anchor=%s" % [player.global_position, f, f.global_position.distance_to(player.global_position) if f else -1.0, player.auto_hunt.move_dir, player.state, player.combat.is_attacking(), f.get("state") if f else -1, player.auto_hunt.anchor])
		_check(casts.is_empty(), "%s: no skills cast when all auto switches are off (%d)" % [cid, casts.size()])
		var ah_foe := player.auto_hunt.foe
		_check(GameState.kills > k1 or _hp_near(player, 40.0) < hits0 or ah_foe == null, "%s: basic attacks keep hunting (kills +%d, foe %s at %.1f m)" % [cid, GameState.kills - k1,
			ah_foe.name if ah_foe else "-", ah_foe.global_position.distance_to(player.global_position) if ah_foe else 0.0])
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
	_new_hero(cid, 20)
	var world := await _load_world()
	var player: Player = world.get("player")
	var combat: PlayerCombat = player.combat
	var slots := combat.skill_slots()
	_check(slots.filter(func(s: SkillData) -> bool: return s != null).size() == 5, "%s has 4 skills + ultimate" % cid)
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
	_check(casts == 10, "%s cast all skills twice (%d/10)" % [cid, casts])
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
		_check(GameState.kills > k1 or hp2 < hp1, "%s basic/heavy attacks hit (enemy HP nearby %.0f -> %.0f, kills +%d)" % [cid, hp1, hp2, GameState.kills - k1])
	_no_errors("%s combat" % cid)


# ------------------------------------------------------------------ quests
func _quest_chain() -> void:
	_section("Whole quest chain through dialogue")
	_new_hero(&"archer", 1)
	var world := await _load_world()
	var ui: Node = world.get("ui")
	var player: Player = world.get("player")
	var order: Array[StringName] = [&"q01_slimes", &"q02_herbs", &"q03_smith", &"q04_orcs", &"q05_warlord", &"q06_crypt", &"q07_skeletons", &"q08_dragon"]
	for qid in order:
		var q := GameDB.get_quest(qid)
		while GameState.level < q.min_level:
			GameState.add_xp(200)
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
	_check(Quests.completed.size() == 8, "all 8 quests completed")
	_no_errors("quest chain")


# ------------------------------------------------------------------ talents
func _talents() -> void:
	_section("Talents")
	var world := get_tree().current_scene
	var ui: Node = world.get("ui")
	GameState.talent_points = 40
	GameState.gold = 10000
	var cd := GameState.class_data()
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
	_check(_press("Продать за", shop), "sell button")
	await _frames(2)
	_check(not GameState.inventory.items.has(junk) and GameState.gold > g0, "item sold (+%d gold)" % (GameState.gold - g0))
	(shop.get("_tabs") as TabBar).current_tab = 2
	await _frames(2)
	var bb := _slots_with_items(shop)
	_check(bb.size() >= 1, "item listed for buyback")
	if bb.size() > 0:
		(bb[0] as ItemSlot).slot_pressed.emit(bb[0])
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
	var ore0 := GameState.inventory.count(&"iron_ore")
	ui.call("open_window", &"forge", {"npc": _npc(&"blacksmith"), "station": &"forge"})
	await _frames(3)
	var forge: Node = ui.get("current")
	(forge.get("_tabs") as TabBar).current_tab = 1
	await _frames(2)
	for s in _slots_with_items(forge):
		if (s as ItemSlot).item == old:
			(s as ItemSlot).slot_pressed.emit(s)
	await _frames(2)
	_check(_press("Разобрать", forge), "salvage button")
	await _frames(2)
	_check(not GameState.inventory.items.has(old) and GameState.inventory.count(&"iron_ore") + GameState.stash.count(&"iron_ore") > ore0, "salvage gives materials")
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
	_check(chests.size() == 3, "3 chests")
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


func _finish() -> void:
	# nothing may be left behind once the world is gone and caches are cleared
	get_tree().paused = false
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await _frames(5)
	ModelLibrary.clear()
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
