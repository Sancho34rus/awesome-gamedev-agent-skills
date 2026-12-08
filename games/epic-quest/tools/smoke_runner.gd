extends Node
## Smoke-test runner (see smoke_test.gd). Loaded at runtime so that it can use
## autoloads and project classes directly.

const MENU := "res://scenes/main/main_menu.tscn"
const CREATOR := "res://scenes/main/character_creator.tscn"
const WORLD := "res://scenes/worlds/emerald_meadows.tscn"

var _fails: Array[String] = []
var _checks := 0
var _t0 := 0
var gs: Node
var save: Node
var settings: Node
var quests: Node
var db: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# honest screen shapes: 16:9 desktop, 20:9 phone
	get_tree().root.size = Vector2i(2400, 1080) if Settings.is_mobile() else Vector2i(1600, 900)
	_run.call_deferred()


# ------------------------------------------------------------------ helpers
func _check(cond: bool, what: String) -> void:
	_checks += 1
	if cond:
		print("  ok   ", what)
	else:
		print("  FAIL ", what)
		_fails.append(what)


func _section(t: String) -> void:
	print("\n== ", t)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _wait_scene(path: String, timeout := 30.0) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < end:
		if get_tree().current_scene and get_tree().current_scene.scene_file_path == path:
			await _secs(1.2)   # SceneRouter fade-out
			return true
		await get_tree().process_frame
	return false


## Finds a visible, enabled Button whose text starts with `text`.
func _button(text: String, from: Node = null) -> Button:
	var base: Node = from if from else get_tree().root
	for b in base.find_children("*", "Button", true, false):
		var btn := b as Button
		if (btn.text.begins_with(text) or String(btn.get_meta(&"label", "")).begins_with(text)) and btn.is_visible_in_tree() and not btn.disabled and not btn.is_queued_for_deletion():
			return btn
	return null


func _press(text: String, from: Node = null) -> bool:
	var b := _button(text, from)
	if b == null:
		print("       (button '%s' not found)" % text)
		return false
	b.pressed.emit()
	return true


## Real keyboard press (through the Input singleton, like a player), held for
## a few frames so both "just pressed" polling and _unhandled_input see it.
func _key(keycode: Key, hold := 3) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(hold)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


func _touch(pos: Vector2) -> void:
	var t := InputEventScreenTouch.new()
	t.position = pos
	t.pressed = true
	Input.parse_input_event(t)
	await _frames(2)
	var up := t.duplicate() as InputEventScreenTouch
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)


func _ui_window() -> Node:
	for w in get_tree().root.find_children("*", "Control", true, false):
		if w is UiWindow and w.is_inside_tree() and not w.is_queued_for_deletion():
			return w
	return null


## Every window must fit on screen (phones use a larger UI scale).
func _fits(ui: Node, what: String) -> void:
	var w: Node = ui.get("current")
	if w == null:
		return
	await _frames(2)
	var panel: Control = w.get("panel")
	var vr := panel.get_viewport_rect()
	var pr := panel.get_global_rect()
	var ok := vr.grow(1.0).encloses(pr)
	_check(ok, "%s fits on screen (%dx%d in %dx%d)" % [what, pr.size.x, pr.size.y, vr.size.x, vr.size.y])
	if not ok:
		_dump_widths(w.get("body"), 0)


func _dump_widths(n: Node, depth: int) -> void:
	if depth > 5 or not (n is Control):
		return
	var c := n as Control
	print("       %s%s %s min=%s" % ["  ".repeat(depth), c.get_class(), c.name, c.get_combined_minimum_size()])
	for ch in c.get_children():
		_dump_widths(ch, depth + 1)


## Names of the visible hero parts (independent of material instances).
func _visible_parts(n: Node) -> String:
	var parts: Array[String] = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).is_visible_in_tree():
			parts.append(String(mi.name))
	parts.sort()
	return "|".join(parts)


func _mesh_signature(n: Node) -> String:
	var parts: Array[String] = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.is_visible_in_tree() and m.mesh:
			var mats := ""
			for si in m.mesh.get_surface_count():
				var om := m.get_surface_override_material(si)
				mats += str(om.get_instance_id() if om else 0) + ","
			parts.append(String(m.name) + ":" + str(m.mesh.get_rid().get_id()) + ":" + mats)
	parts.sort()
	return "|".join(parts)


func _hit(target: Node, amount: float, source: Node3D) -> void:
	var info := DamageInfo.new()
	info.amount = amount
	info.source = source
	target.call("take_damage", info)


# ------------------------------------------------------------------ test
func _run() -> void:
	_t0 = Time.get_ticks_msec()
	gs = get_tree().root.get_node("GameState")
	save = get_tree().root.get_node("SaveManager")
	settings = get_tree().root.get_node("Settings")
	quests = get_tree().root.get_node("Quests")
	db = get_tree().root.get_node("GameDB")
	save.save_path = "user://smoke_save.json"
	save.backup_path = "user://smoke_save.bak.json"
	save.delete_save()
	settings.path = "user://smoke_settings.cfg"
	if FileAccess.file_exists(settings.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.path))
	print("[smoke] classes=%d items=%d monsters=%d quests=%d" % [db.classes.size(), db.items.size(), db.monsters.size(), db.quests.size()])
	_check(db.items.size() >= 20, "at least 20 item types (%d)" % db.items.size())
	_check(db.classes.size() == 6, "6 hero classes")

	await _main_menu_fresh()
	await _creator()
	var world: Node = get_tree().current_scene
	if world == null or world.scene_file_path != WORLD:
		_finish()
		return
	await _world_basics(world)
	await _windows(world)
	await _economy(world)
	await _equipment(world)
	await _combat(world)
	await _lisa_and_rift(world)
	await _boss(world)
	await _touch_and_settings(world)
	await _death_and_respawn(world)
	await _back_to_menu_and_continue()
	_finish()


func _main_menu_fresh() -> void:
	_section("Main menu (no save)")
	get_tree().change_scene_to_file(MENU)
	await _frames(10)
	await _secs(0.5)
	_check(get_tree().current_scene != null and get_tree().current_scene.scene_file_path == MENU, "main menu loads")
	_check(_button("Продолжить") == null, "no 'Continue' without a save")
	_check(_button("Новая игра") != null, "'New game' button")
	if Settings.is_mobile():
		_check(_button("Выход") == null, "no 'Quit' button on mobile")
	else:
		_check(_button("Выход") != null, "'Quit' button on desktop")
	_check(get_tree().current_scene.get("backdrop") != null and get_tree().current_scene.get("backdrop").get_child_count() > 3, "3D backdrop built")
	# --- settings
	_check(_press("Настройки"), "open settings from menu")
	await _frames(3)
	var w := _ui_window()
	_check(w != null and w.window_title == "Настройки", "settings window shown")
	if w:
		await _settings_window(w)
	_check(_ui_window() == null, "settings closed with 'Done'")
	# --- about
	_check(_press("Об игре"), "open about")
	await _frames(3)
	w = _ui_window()
	var rich := w.find_children("*", "RichTextLabel", true, false) if w else []
	_check(rich.size() > 0 and String(rich[0].text).contains("KayKit") and String(rich[0].text).contains("Open Font License"), "about shows credits + licenses")
	await _key(KEY_ESCAPE)
	await _frames(4)
	_check(_ui_window() == null, "Esc closes the about window")
	# --- new game
	_check(_press("Новая игра"), "press 'New game'")
	_check(await _wait_scene(CREATOR), "character creator opens")


func _settings_window(w: Node) -> void:
	var checks := w.find_children("*", "CheckButton", true, false)
	var sliders := w.find_children("*", "HSlider", true, false)
	var options := w.find_children("*", "OptionButton", true, false)
	_check(checks.size() >= 7, "settings has %d toggles" % checks.size())
	_check(sliders.size() >= 8, "settings has %d sliders" % sliders.size())
	_check(options.size() >= 4 and w.find_child("Quality", true, false) is OptionButton and w.find_child("FpsLimit", true, false) is OptionButton \
		and w.find_child("HudFramePos", true, false) is OptionButton and w.find_child("Difficulty", true, false) is OptionButton, "difficulty, HP-frame, quality and FPS dropdowns (%d)" % options.size())
	_check(w.find_child("Categories", true, false) != null and w.find_children("Nav_*", "Button", true, false).size() >= 5, "settings category list")
	var key_btns := w.find_children("Key_*", "Button", true, false).size()
	if Settings.is_mobile():
		_check(key_btns == 0, "no keyboard rebinding on phones")
	else:
		_check(key_btns == Settings.REBINDABLE.size(), "key rebinding rows (%d)" % key_btns)
	settings.master_volume = 0.8
	for s in sliders:
		var hs := s as HSlider
		hs.value = hs.min_value + (hs.max_value - hs.min_value) * 0.2 + hs.step * 0.4
		hs.drag_ended.emit(true)
	_check(absf(settings.master_volume - 0.2) < 0.03, "volume slider changes Settings (%.2f)" % settings.master_volume)
	var bus := AudioServer.get_bus_index(&"Master")
	_check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(settings.master_volume)) < 0.1, "master bus volume applied")
	_check(settings.ui_scale != 1.0 and absf(get_tree().root.content_scale_factor - settings.ui_scale) < 0.01, "UI scale applied (%.2f)" % get_tree().root.content_scale_factor)
	var before := {}
	for c in checks:
		(c as CheckButton).button_pressed = not (c as CheckButton).button_pressed
	_check(settings.invert_y == true and settings.show_fps == true, "toggles change Settings")
	var fps_opt := w.find_child("FpsLimit", true, false) as OptionButton
	fps_opt.select(3)
	fps_opt.item_selected.emit(3)
	_check(settings.fps_limit == 120 and Engine.max_fps == 120, "FPS limit applied")
	for q in [0, 3, 1]:
		var opt := w.find_children("Quality", "OptionButton", true, false).filter(func(o: Node) -> bool: return not o.is_queued_for_deletion())[0] as OptionButton
		opt.select(q)
		opt.item_selected.emit(q)
		await _frames(2)
	_check(settings.quality == 1 and absf(settings.render_scale - 0.85) < 0.01, "quality preset applied")
	var scrolls := 0
	for c in w.get("body").get_children():
		if c is ScrollContainer and not c.is_queued_for_deletion():
			scrolls += 1
	_check(scrolls == 1, "preset change rebuilds the page without duplicates (%d)" % scrolls)
	_check(FileAccess.file_exists(settings.path), "settings saved to disk")
	var cfg := ConfigFile.new()
	cfg.load(settings.path)
	_check(cfg.get_value("settings", "invert_y", false) == true and cfg.get_value("settings", "quality", -1) == 1, "saved values are correct")
	_check(_press("Сбросить настройки", w), "press 'Reset to defaults'")
	await _frames(2)
	var def_q := 1 if Settings.is_mobile() else 2
	var def_scale := 1.15 if Settings.is_mobile() else 1.0
	_check(settings.invert_y == false and settings.quality == def_q and settings.master_volume == 0.8 and absf(get_tree().root.content_scale_factor - def_scale) < 0.01, "defaults restored (quality %d, UI %.2f)" % [settings.quality, get_tree().root.content_scale_factor])
	settings.load_settings()
	_check(settings.invert_y == false and settings.quality == def_q, "defaults persisted")
	w = _ui_window()
	_check(_press("Применить", w), "press 'Apply'")
	await _frames(3)


func _creator() -> void:
	_section("Character creator")
	var cr: Node = get_tree().current_scene
	if cr == null or cr.scene_file_path != CREATOR:
		return
	var hero: Node3D = cr.get("hero")
	_check(hero != null and hero.get("skeleton") != null, "preview hero built")
	var buttons: Dictionary = cr.get("_class_buttons")
	_check(buttons.size() == 6, "6 class tiles")
	var sigs := {}
	for cid in buttons:
		(buttons[cid] as Button).pressed.emit()
		await _frames(2)
		sigs[_mesh_signature(cr.get("hero"))] = true
		_check(cr.get("class_id") == cid, "select class %s" % cid)
	_check(sigs.size() == 6, "each class looks different (%d unique)" % sigs.size())
	var g: Dictionary = cr.get("_gender_buttons")
	for gid in g:
		(g[gid] as Button).pressed.emit()
		await _frames(1)
	_check(String(cr.get("look")["gender"]) == String(g.keys()[-1]), "gender switch")
	var look0: Dictionary = (cr.get("look") as Dictionary).duplicate()
	for b in cr.find_children("*", "Button", true, false):
		if (b as Button).text == "▶":
			(b as Button).pressed.emit()
	await _frames(2)
	_check(cr.get("look") != look0, "appearance steppers change the look")
	# appearance editor tabs, presets, hairstyles, close-up camera
	var tabs: Dictionary = cr.get("_tab_buttons")
	_check(tabs.size() == 4, "4 appearance tabs")
	(tabs["face"] as Button).pressed.emit()
	await _frames(2)
	_check(bool(cr.get("_close_up")), "face tab moves the camera in")
	(cr.get("_gender_buttons")["male"] as Button).pressed.emit()
	(tabs["hair"] as Button).pressed.emit()
	await _frames(2)
	_check((cr.get("_rows")["beard"] as Control).is_visible_in_tree(), "beard option for men")
	var hair0 := _visible_parts(cr.get("hero"))
	cr.call("_step", "hair_style", 1)
	await _frames(2)
	_check(_visible_parts(cr.get("hero")) != hair0, "hairstyle changes the hair mesh")
	cr.call("_step", "beard", 1)
	await _frames(2)
	_check(_visible_parts(cr.get("hero")).contains("Hair_Beard") or _visible_parts(cr.get("hero")).contains("Hair_Moustache"), "beard / moustache visible")
	(tabs["look"] as Button).pressed.emit()
	await _frames(2)
	_check(not bool(cr.get("_close_up")), "look tab shows the full figure")
	_check(_press("Тёмный эльф"), "dark elf preset")
	await _frames(2)
	_check(int(cr.get("look")["ears"]) == 2 and _visible_parts(cr.get("hero")).contains("Ear_2"), "elf ears visible")
	(cr.get("_gender_buttons")["female"] as Button).pressed.emit()
	await _frames(1)
	_check(not (cr.get("_rows")["beard"] as Control).is_visible_in_tree(), "no beard option for women")
	var look_before: Dictionary = (cr.get("look") as Dictionary).duplicate()
	_check(_press("Случайная внешность"), "randomize appearance")
	await _frames(2)
	_check(_press("Отменить") and cr.get("look") == look_before, "undo brings the previous look back")
	_check(_press("Случайная внешность"), "randomize again")
	_check(_press("Случайное"), "random name")
	_check(_press("Показать приёмы"), "show-off animation")
	await _frames(20)
	(buttons[&"knight"] as Button).pressed.emit()
	(cr.get("_name_edit") as LineEdit).text = "Тестер"
	_check(_press("Начать приключение"), "press 'Start adventure'")
	_check(await _wait_scene(WORLD, 60.0), "world loads after the creator")
	_check(gs.hero_name == "Тестер" and gs.class_id == &"knight", "hero created (%s, %s)" % [gs.hero_name, gs.class_id])
	_check(FileAccess.file_exists(save.save_path), "new hero saved immediately")


func _world_basics(world: Node) -> void:
	_section("World")
	await _frames(60)
	var player: Node3D = world.get("player")
	_check(player != null and player.is_inside_tree(), "player spawned")
	_check(player.is_on_floor() and player.global_position.y > -5.0, "player stands on terrain (y=%.2f)" % player.global_position.y)
	var enemies := get_tree().get_nodes_in_group(&"enemies")
	var families := {}
	for e in enemies:
		families[e.get("data").family] = true
	print("[smoke] enemies=%d npcs=%d chests=%d interactables=%d" % [enemies.size(), get_tree().get_nodes_in_group(&"npcs").size(), get_tree().get_nodes_in_group(&"chests").size(), get_tree().get_nodes_in_group(&"interactable").size()])
	_check(enemies.size() >= 20, "monsters spawned (%d)" % enemies.size())
	_check(families.size() >= 3, "3+ monster families %s" % str(families.keys()))
	_check(get_tree().get_nodes_in_group(&"npcs").size() == 6, "6 town NPCs (%d)" % get_tree().get_nodes_in_group(&"npcs").size())
	_check(get_tree().get_nodes_in_group(&"bosses").size() == 1, "dragon boss present")
	_check(world.get("ui") != null and world.get("ui").get("hud") != null, "HUD built")
	if Settings.is_mobile():
		_check(InputState.touch_mode, "mobile starts in touch mode")
		var j: Array = world.get("ui").get("hud").find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is TouchJoystick)
		_check(j.size() == 1 and (j[0] as Control).is_visible_in_tree(), "joystick visible from the start on mobile")
		world.get("ui").notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
		_check(world.get("ui").get("current_id") == &"pause", "Android back opens pause")
		world.get("ui").notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
		_check(world.get("ui").get("current") == null, "Android back closes it")
		world.get("ui").notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await _frames(3)
		_check(world.get("ui").get("current_id") == &"pause", "app sent to background -> pause menu")
		world.get("ui").call("close_window")
		await _frames(2)
	# walk forward with the real input action
	var p0 := player.global_position
	Input.action_press(&"move_forward")
	await _frames(45)
	Input.action_release(&"move_forward")
	await _frames(10)
	_check(player.global_position.distance_to(p0) > 1.0, "WASD moves the hero (%.1f m)" % player.global_position.distance_to(p0))
	var y0 := player.global_position.y
	var max_y := y0
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in 25:
		await get_tree().process_frame
		max_y = maxf(max_y, player.global_position.y)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	_check(max_y > y0 + 0.4, "Space makes the hero jump (+%.2f m)" % (max_y - y0))
	await _frames(60)


func _windows(world: Node) -> void:
	_section("Windows")
	var ui: Node = world.get("ui")
	for id: StringName in [&"inventory", &"character", &"skills", &"quests", &"map", &"pause", &"settings", &"stash", &"bestiary", &"whats_new"]:
		ui.call("open_window", id, null)
		await _frames(3)
		_check(ui.get("current") != null and not get_tree().paused, "window %s opens, the world keeps running" % id)
		await _fits(ui, String(id))
		ui.call("close_window")
		await _frames(2)
	_check(not get_tree().paused, "game runs after closing")
	# the old behaviour is one switch away
	settings.pause_in_menus = true
	ui.call("open_window", &"map", null)
	await _frames(3)
	_check(get_tree().paused, "with \"Пауза при открытом окне\" a window pauses the world")
	ui.call("close_window")
	await _frames(2)
	_check(not get_tree().paused, "and closing it resumes")
	settings.pause_in_menus = false
	# hotkeys
	await _key(KEY_I)
	await _frames(3)
	_check(ui.get("current_id") == &"inventory", "I opens the inventory")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check(ui.get("current") == null, "Esc closes it")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check(ui.get("current_id") == &"pause", "Esc opens pause")
	_check(_press("Настройки", ui.get("current")), "pause -> settings")
	await _frames(3)
	_check(ui.get("current_id") == &"settings", "settings from pause")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check(ui.get("current_id") == &"pause", "Esc in settings returns to pause")
	_check(_press("Продолжить", ui.get("current")), "pause -> continue")
	await _frames(3)
	_check(ui.get("current") == null and not get_tree().paused, "back in the game")
	# largest UI scale a player can pick: every window must still fit
	# ...and with the largest text size on top of it
	var old_scale: float = settings.ui_scale
	var old_text: float = settings.text_scale
	settings.ui_scale = 1.25
	settings.text_scale = settings.TEXT_SCALE_MAX
	settings.apply()
	await _frames(2)
	for id: StringName in [&"inventory", &"character", &"skills", &"quests", &"map", &"pause", &"settings", &"stash", &"bestiary", &"whats_new"]:
		ui.call("open_window", id, null)
		await _fits(ui, "%s at 125%% UI scale, 140%% text" % id)
		ui.call("close_window")
		await _frames(1)
	for ctx: Array in [[&"shop", {"npc": _npc(&"merchant"), "kind": &"shop_gear"}], [&"forge", {"npc": _npc(&"blacksmith"), "station": &"forge"}], [&"dialogue", _npc(&"elder")],
			[&"workshop", {"tab": 0}], [&"workshop", {"tab": 1}], [&"workshop", {"tab": 2}]]:
		ui.call("open_window", ctx[0], ctx[1])
		await _fits(ui, "%s at 125%% UI scale, 140%% text" % ("%s tab %d" % [ctx[0], ctx[1]["tab"]] if ctx[0] == &"workshop" else String(ctx[0])))
		ui.call("close_window")
		await _frames(1)
	settings.ui_scale = old_scale
	settings.text_scale = old_text
	settings.apply()


func _npc(id: StringName) -> Node:
	for n in get_tree().get_nodes_in_group(&"npcs"):
		if n.get("npc_id") == id:
			return n
	return null


func _economy(world: Node) -> void:
	_section("Quests, shops, forge")
	var ui: Node = world.get("ui")
	var player: Node3D = world.get("player")
	var elder := _npc(&"elder")
	player.call("place_at", elder.global_position + Vector3(0, 0, 2.2), 0.0)
	await _frames(20)
	elder.call("interact", player)
	await _frames(3)
	_check(ui.get("current_id") == &"dialogue", "talking to the elder opens dialogue")
	await _fits(ui, "dialogue")
	_check(_press("[!] Слизь на полях", ui.get("current")), "quest offer listed with [!]")
	await _frames(2)
	_check(_press("Принять задание", ui.get("current")), "press 'Accept quest'")
	await _frames(2)
	_check(quests.call("state", &"q01_slimes") == "active", "quest q01 accepted")
	ui.call("close_window")
	gs.gold = 3000
	var merchant := _npc(&"merchant")
	ui.call("open_window", &"shop", {"npc": merchant, "kind": &"shop_gear"})
	await _frames(3)
	var shop: Node = ui.get("current")
	_check(shop != null and ui.get("current_id") == &"shop", "gear shop opens")
	await _fits(ui, "shop")
	var slots := shop.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is ItemSlot and (c as ItemSlot).item != null)
	_check(slots.size() >= 4, "merchant has goods (%d)" % slots.size())
	var inv_before: int = gs.inventory.items.size()
	var gold_before: int = gs.gold
	if slots.size() > 0:
		(slots[0] as ItemSlot).slot_pressed.emit(slots[0])
		await _frames(2)
		_press("Купить за", shop)
		await _frames(2)
	_check(gs.inventory.items.size() == inv_before + 1 and gs.gold < gold_before, "bought an item (%d -> %d gold)" % [gold_before, gs.gold])
	ui.call("close_window")
	ui.call("open_window", &"shop", {"npc": _npc(&"alchemist"), "kind": &"shop_potions"})
	await _frames(3)
	_check(ui.get("current") != null, "potion shop opens")
	ui.call("close_window")
	# forge upgrade through the window
	var weapon: ItemInstance = gs.equipment.get(&"main_hand")
	gs.inventory.add(ItemInstance.make(&"iron_ore", 20))
	ui.call("open_window", &"forge", {"npc": _npc(&"blacksmith"), "station": &"forge"})
	await _frames(3)
	var forge: Node = ui.get("current")
	_check(forge != null, "forge opens")
	await _fits(ui, "forge")
	for c in forge.find_children("*", "Control", true, false):
		if c is ItemSlot and (c as ItemSlot).item == weapon:
			(c as ItemSlot).slot_pressed.emit(c)
			break
	await _frames(2)
	_press("Улучшить до +1", forge)
	await _frames(2)
	_check(weapon.upgrade == 1, "sword upgraded to +1 in the forge")
	ui.call("close_window")
	await _frames(2)


func _equipment(world: Node) -> void:
	_section("Equipment visuals")
	var player: Node3D = world.get("player")
	var model: Node3D = player.get("model")
	# the female knight is the Valkyrie heroine (fixed look): test the modular hero
	_check((model as HeroModel).is_heroine(), "the new female knight plays as the Valkyrie")
	gs.appearance["lisa"] = false
	(model as HeroModel).build(gs.appearance, gs.class_id, gs.equipment)
	await _frames(2)
	var before := _mesh_signature(model)
	var cloak := LootGenerator.create(&"knight_cloak", 1, 2)
	var chest := LootGenerator.create(&"plate_chest", 1, 2)
	_check(cloak != null and chest != null, "loot generator creates cloak + plate chest")
	gs.inventory.add(cloak)
	gs.inventory.add(chest)
	var r1: Dictionary = gs.equip(cloak)
	var r2: Dictionary = gs.equip(chest)
	await _frames(3)
	var after := _mesh_signature(model)
	_check(r1["ok"] and r2["ok"], "equip cloak + chest")
	_check(before != after, "hero model changes when armour is equipped")
	var sword := LootGenerator.create(&"steel_greatsword", 1, 3)
	gs.inventory.add(sword)
	var r3: Dictionary = gs.equip(sword)
	await _frames(2)
	_check(r3["ok"] and gs.equipment.get(&"off_hand") == null, "two-handed sword removes the shield")
	_check(_mesh_signature(model) != after, "greatsword visible in hands")
	var stats_before: float = gs.get_stat(Stats.MAX_HP)
	gs.unequip(&"chest")
	_check(gs.get_stat(Stats.MAX_HP) < stats_before, "unequipping lowers stats")
	gs.equip(chest)
	# inventory window 'equip best'
	world.get("ui").call("open_window", &"inventory", null)
	await _frames(3)
	_check(_press("Надеть лучшее", world.get("ui").get("current")), "'equip best' button")
	world.get("ui").call("close_window")


func _combat(world: Node) -> void:
	_section("Combat, XP, loot")
	var player: Node3D = world.get("player")
	var xp0: int = gs.xp + gs.level * 1000000
	var kills0: int = gs.kills
	var victims := 0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if victims >= 6:
			break
		if e.is_in_group(&"bosses") or e.call("is_dead"):
			continue
		_hit(e, 99999.0, player)
		victims += 1
	await _frames(90)
	_check(gs.xp + gs.level * 1000000 > xp0, "XP from kills")
	_check(gs.kills >= kills0 + victims, "kill counter (%d)" % gs.kills)
	_check(get_tree().get_nodes_in_group(&"loot").size() > 0, "loot drops in the world (%d)" % get_tree().get_nodes_in_group(&"loot").size())
	_check(quests.call("progress", &"q01_slimes") > 0 or quests.call("state", &"q01_slimes") == "ready", "slime kills advance the quest")
	var lvl0: int = gs.level
	for i in 10:
		gs.add_xp(800)
	_check(gs.level > lvl0 and gs.talent_points > 0, "level up (lvl %d, %d talent points)" % [gs.level, gs.talent_points])
	# a real fight with input
	var target: Node3D = null
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if not e.is_in_group(&"bosses") and not e.call("is_dead"):
			target = e
			break
	if target:
		player.call("place_at", target.global_position + Vector3(0, 0, 1.6), 0.0)
		await _frames(5)
		var hp0: float = target.get("hp")
		for i in 6:
			await _key(KEY_J)
			await _frames(25)
		_check(target.call("is_dead") or target.get("hp") < hp0, "basic attacks damage a monster (%.0f -> %.0f)" % [hp0, target.get("hp")])
	var combat: Node = player.get("combat")
	var slots: Array = combat.call("skill_slots")
	var used: bool = combat.call("use_skill", slots[0])
	await _frames(30)
	_check(used, "skill 1 cast (%s)" % slots[0].display_name)
	_check(float(combat.get("cooldowns").get(slots[0].id, 0.0)) > 0.0, "skill goes on cooldown")
	gs.inventory.add(ItemInstance.make(&"potion_health", 2))
	gs.hp = gs.get_stat(Stats.MAX_HP) * 0.5   # (a raw hit may be blocked by the knight's shield)
	await _frames(2)
	var hp_before: float = gs.hp
	_check(combat.call("use_potion", true), "drink a health potion")
	await _frames(30)
	_check(gs.hp > hp_before, "health potion heals (%.0f -> %.0f)" % [hp_before, gs.hp])


## 2.0: Lisa (the mage heroine model) and the «Разлом бездны» world event.
func _lisa_and_rift(world: Node) -> void:
	_section("Lisa mage model, rift event")
	var eq: Dictionary = load("res://scripts/main/main_menu.gd")._starter_equipment(&"mage")
	for i in 4:
		var hm := HeroModel.new()
		world.add_child(hm)
		hm.build({"gender": "female", "outfit": i}, &"mage", eq)
		var el: String = HeroModel.LISA_ELEMENTS[i]
		_check(hm.is_lisa() and hm.skeleton != null, "Lisa %s model loads" % el)
		var missing: Array[String] = []
		for a: StringName in [&"Idle", &"Walking_A", &"Running_A", &"Spellcast_Shoot", &"Spellcast_Raise", &"Hit_A", &"Death_A", &"Jump_Idle", &"Spawn_Ground", &"Dodge_Forward", &"PickUp"]:
			if not hm.has_anim(a):
				missing.append(String(a))
		_check(missing.is_empty(), "Lisa %s has the hero clips %s" % [el, missing])
		_check(hm.get("_parts").size() > 0, "Lisa %s holds her staff" % el)
		var sp: SkirtPhysics = hm.skirt
		_check(sp != null and sp.chains.size() == 8 and sp.get_children().filter(func(c: Node) -> bool: return c is SpringBoneCollision3D).size() == 5,
			"Lisa %s overskirt is simulated (8 spring chains, leg / hip colliders)" % el)
		hm.queue_free()
	var male := HeroModel.new()
	world.add_child(male)
	male.build({"gender": "male"}, &"mage", eq)
	_check(not male.is_lisa(), "male mages keep the modular hero")
	male.queue_free()
	var off := HeroModel.new()
	world.add_child(off)
	off.build({"gender": "female", "lisa": false}, &"mage", eq)
	_check(not off.is_lisa(), "Lisa can be switched off")
	off.queue_free()
	# 1.11: Valkyrie, the knight heroine
	var keq: Dictionary = load("res://scripts/main/main_menu.gd")._starter_equipment(&"knight")
	var vk := HeroModel.new()
	world.add_child(vk)
	vk.build({"gender": "female"}, &"knight", keq)
	_check(vk.is_heroine() and vk.heroine_id() == "valk" and not vk.is_lisa() and vk.skeleton != null, "female knights are the Valkyrie heroine")
	var vmiss: Array[String] = []
	for a: StringName in [&"Idle", &"Running_A", &"1H_Melee_Attack_Chop", &"1H_Melee_Attack_Slice_Diagonal", &"Block_Attack", &"Hit_A", &"Death_A", &"Dodge_Forward", &"Cheer"]:
		if not vk.has_anim(a):
			vmiss.append(String(a))
	_check(vmiss.is_empty(), "Valkyrie has the knight clips %s" % [vmiss])
	_check(vk.get("_parts").size() >= 2, "Valkyrie holds sword and shield (%d)" % vk.get("_parts").size())
	var vsp: SkirtPhysics = vk.skirt
	_check(vsp != null and vsp.cape and vsp.chains.size() == 6 and vsp.find_child("Col_back_high", false, false) != null,
		"Valkyrie cloak is simulated (6 spring chains from the back, back colliders)")
	vk.queue_free()
	var vm := HeroModel.new()
	world.add_child(vm)
	vm.build({"gender": "male"}, &"knight", keq)
	_check(not vm.is_heroine(), "male knights keep the modular hero")
	vm.queue_free()
	var voff := HeroModel.new()
	world.add_child(voff)
	voff.build({"gender": "female", "lisa": false}, &"knight", keq)
	_check(not voff.is_heroine(), "the Valkyrie can be switched off")
	voff.queue_free()
	# 1.12: the Demon Queen, the assassin heroine
	var aeq: Dictionary = load("res://scripts/main/main_menu.gd")._starter_equipment(&"assassin")
	var dq := HeroModel.new()
	world.add_child(dq)
	dq.build({"gender": "female"}, &"assassin", aeq)
	_check(dq.is_heroine() and dq.heroine_id() == "demon" and dq.skeleton != null, "female assassins are the Demon Queen heroine")
	var dmiss: Array[String] = []
	for a: StringName in [&"Idle", &"Running_A", &"Dualwield_Melee_Attack_Slice", &"Dualwield_Melee_Attack_Stab", &"Hit_A", &"Death_A", &"Dodge_Forward"]:
		if not dq.has_anim(a):
			dmiss.append(String(a))
	_check(dmiss.is_empty(), "Demon Queen has the assassin clips %s" % [dmiss])
	var dsp: SkirtPhysics = dq.skirt
	_check(dsp != null and not dsp.cape and dsp.chains.size() == 8, "Demon Queen overskirt is simulated (8 chains from the hips)")
	var dwf: WingFlap = dq.wings
	_check(dwf != null and dq.skeleton.find_bone("wing_l") >= 0 and dq.skeleton.find_bone("tail_8") >= 0, "Demon Queen wings and tail move")
	var wl := dq.skeleton.find_bone("wing_l")
	var wing_moved := [false]
	var on_upd := func() -> void:
		if not dq.skeleton.get_bone_pose_rotation(wl).is_equal_approx(dq.skeleton.get_bone_rest(wl).basis.get_rotation_quaternion()):
			wing_moved[0] = true
	dq.skeleton.skeleton_updated.connect(on_upd)
	await _frames(6)
	dq.skeleton.skeleton_updated.disconnect(on_upd)
	_check(wing_moved[0], "Demon Queen wings beat")
	dq.queue_free()
	var doff := HeroModel.new()
	world.add_child(doff)
	doff.build({"gender": "female", "lisa": false}, &"assassin", aeq)
	_check(not doff.is_heroine(), "the Demon Queen can be switched off")
	doff.queue_free()
	var rift: RiftEvent = world.get("rift")
	_check(rift != null, "rift event present in the meadows")
	if rift == null:
		return
	var player: Node3D = world.get("player")
	var at := player.global_position + Vector3(24, 0, 0)
	_check(rift.open_rift(at), "rift opens")
	var pois: Array = world.get("map_pois")
	_check(pois.any(func(p: Dictionary) -> bool: return String(p.get("name", "")).begins_with("Разлом")), "rift shown on the map")
	player.call("place_at", rift.global_position + Vector3(0, 0, 4), 0.0)
	await _frames(10)
	_check(rift.state == RiftEvent.State.FIGHT, "walking up starts the waves")
	var loot0 := get_tree().get_nodes_in_group(&"loot").size()
	for k in 40:
		await _frames(8)
		for sp in rift.get("_wave_spawners"):
			if is_instance_valid(sp):
				for e in (sp as EnemySpawner).alive().duplicate():
					if not e.call("is_dead"):
						_hit(e, 999999.0, player)
		if rift.closed > 0:
			break
	await _frames(20)
	_check(rift.closed == 1, "three waves beaten, rift sealed")
	_check(get_tree().get_nodes_in_group(&"loot").size() > loot0, "rift drops its reward")


func _dmg(max_hp: float, frac: float) -> DamageInfo:
	var d := DamageInfo.new()
	d.amount = max_hp * frac
	return d


func _boss(world: Node) -> void:
	_section("Dragon boss")
	var ui: Node = world.get("ui")
	var player: Node3D = world.get("player")
	var boss: Node3D = get_tree().get_nodes_in_group(&"bosses")[0]
	var got := [false, 0]
	get_tree().root.get_node("EventBus").boss_defeated.connect(func(_id: StringName, r: Array) -> void:
		got[0] = true
		got[1] = r.size())
	for q in [&"q01_slimes", &"q02_herbs", &"q03_smith", &"q04_orcs", &"q05_warlord", &"q06_crypt", &"q07_skeletons"]:
		if not quests.completed.has(q):
			quests.completed.append(q)
	quests.active.clear()
	quests.call("accept", &"q08_dragon")
	_check(quests.call("state", &"q08_dragon") == "active", "dragon quest active")
	var loot0: int = get_tree().get_nodes_in_group(&"loot").size()
	var inv_pre: int = gs.inventory.items.size()
	var gold_pre: int = gs.gold
	player.call("place_at", boss.global_position + Vector3(0, 0, -9), 0.0)
	await _frames(20)
	boss.call("engage", player)
	await _frames(10)
	var phases := {}
	for i in 14:
		if boss.call("is_dead"):
			break
		player.call("heal", 999999.0)
		_hit(boss, float(boss.get("max_hp")) * 0.3, player)
		phases[boss.get("phase")] = true
		await _secs(2.3)
	await _secs(3.0)
	_check(phases.size() == 3, "boss went through 3 phases %s" % str(phases.keys()))
	_check(got[0], "boss defeated")
	_check(gs.defeated_bosses.has(&"dragon_lord"), "boss saved as defeated")
	_check(quests.call("state", &"q08_dragon") == "ready", "dragon quest ready to turn in")
	_check(ui.get("current_id") == &"victory", "victory window shown")
	await _fits(ui, "victory")
	# with auto-loot on, the rewards may already be flying into the bag
	_check(get_tree().get_nodes_in_group(&"loot").size() > loot0 or gs.inventory.items.size() > inv_pre, "boss dropped loot (%d rewards)" % got[1])
	var inv0: int = gs.inventory.items.size()
	var gold0: int = gs.gold
	_press("Забрать всё", ui.get("current"))
	await _frames(10)
	_check(gs.inventory.items.size() > inv0 or gs.gold > gold0 or gs.inventory.items.size() > inv_pre, "'Take all' picks up the loot (bag %d -> %d)" % [inv_pre, gs.inventory.items.size()])
	if ui.get("current"):
		ui.call("close_window")
	await _frames(3)


func _touch_and_settings(world: Node) -> void:
	_section("Touch HUD + live settings")
	var hud: Node = world.get("ui").get("hud")
	await _touch(Vector2(800, 300))   # a tap in free space switches the HUD to touch controls
	_check(InputState.touch_mode, "first touch enables touch mode")
	var joy := hud.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is TouchJoystick)
	_check(joy.size() == 1 and (joy[0] as Control).is_visible_in_tree(), "touch joystick visible in touch mode")
	var abtn := hud.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is ActionButton and (c as Control).is_visible_in_tree())
	_check(abtn.size() >= 7, "touch action buttons (%d)" % abtn.size())
	InputState.joy = Vector2(0, -1)
	var player: Node3D = world.get("player")
	var p0 := player.global_position
	await _frames(30)
	InputState.joy = Vector2.ZERO
	_check(player.global_position.distance_to(p0) > 0.5, "virtual joystick moves the hero")
	if player.global_position.distance_to(p0) <= 0.5:
		print("       (debug: paused %s, window %s, state %s, dead %s)" % [get_tree().paused, world.get("ui").get("current"), player.get("state"), player.call("is_dead")])
	# on a phone every touch is also emulated as a left click; steering or
	# dragging the camera must never swing the weapon
	var combat: Node = player.get("combat")
	await _frames(40)
	var tch := InputEventScreenTouch.new()
	tch.position = Vector2(900, 260)
	tch.pressed = true
	Input.parse_input_event(tch)
	var swung := false
	for i in 12:
		await get_tree().process_frame
		swung = swung or Input.is_action_pressed(&"attack") or bool(combat.call("is_attacking"))
	var tup := tch.duplicate() as InputEventScreenTouch
	tup.pressed = false
	Input.parse_input_event(tup)
	await _frames(2)
	_check(not swung, "a free touch (camera drag) does not attack")
	await _attack_tap_toggle(hud, combat)
	await _hud_layout(hud)
	await _key(KEY_W, 2)
	if Settings.is_mobile():
		_check(InputState.touch_mode, "mobile stays in touch mode")
	else:
		_check(not InputState.touch_mode and not (joy[0] as Control).is_visible_in_tree(), "keyboard switches back to desktop HUD")
		await _attack_click_toggle(hud)
	var sun: DirectionalLight3D = null
	for n in world.find_children("*", "DirectionalLight3D", true, false):
		sun = n
	settings.shadows = false
	settings.apply()
	await _frames(2)
	_check(sun != null and sun.shadow_enabled == false, "shadows toggle applies live")
	settings.shadows = true
	settings.apply()


## On PC a mouse click on the big attack button toggles auto-battle too.
func _attack_click_toggle(hud: Node) -> void:
	var b: ActionButton = hud.get("_attack_btn")
	await _frames(2)
	if b == null or not b.is_visible_in_tree():
		_check(false, "the attack button is shown on PC")
		return
	var center := b.get_viewport().get_final_transform() * (b.get_global_transform_with_canvas() * (b.size * 0.5))
	var was: bool = GameState.auto_hunt
	for i in 2:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.position = center
		mb.global_position = center
		mb.pressed = true
		Input.parse_input_event(mb)
		await _frames(2)
		var up := mb.duplicate() as InputEventMouseButton
		up.pressed = false
		Input.parse_input_event(up)
		await _frames(3)
		if i == 0:
			_check(GameState.auto_hunt != was and b.caption == "АВТО", "a mouse click on the big attack button switches auto-battle on (PC)")
	_check(GameState.auto_hunt == was, "a second click switches it off")


## Touch buttons must never overlap each other or the menu buttons, and must
## stay on screen, on common phone shapes and every UI scale.
## The big attack button on phones: a tap toggles auto-battle, holding attacks.
func _attack_tap_toggle(hud: Node, combat: Node) -> void:
	var btns := hud.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is ActionButton and (c as ActionButton).tap_toggle)
	_check(btns.size() == 1, "the attack button has tap-to-toggle")
	if btns.is_empty():
		return
	var b := btns[0] as ActionButton
	# canvas -> window coordinates (the UI is scaled by content_scale_factor)
	var center := b.get_viewport().get_final_transform() * (b.get_global_transform_with_canvas() * (b.size * 0.5))
	var was: bool = GameState.auto_hunt
	await _touch(center)
	await _frames(3)
	_check(GameState.auto_hunt != was, "a tap on the attack button switches auto-battle on")
	await _touch(center)
	await _frames(3)
	_check(GameState.auto_hunt == was, "a second tap switches it off")
	var t := InputEventScreenTouch.new()
	t.position = center
	t.pressed = true
	Input.parse_input_event(t)
	var attacked := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 700:
		await get_tree().process_frame
		attacked = attacked or Input.is_action_pressed(&"attack") or bool(combat.call("is_attacking"))
	var up := t.duplicate() as InputEventScreenTouch
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(3)
	_check(attacked and GameState.auto_hunt == was, "holding the attack button attacks without toggling auto-battle")
	# the hero frame sits top-left by default (reference layout) and can be moved
	var frame: Control = hud.get("_hero_frame")
	if frame:
		for pos_i in [2, 0, 1]:
			settings.hud_frame_pos = pos_i
			hud.call("_place_hero_frame")
			var r := frame.get_global_rect()
			var vw := (hud as Control).size.x
			var ok: bool = (pos_i == 2 and r.position.x > vw * 0.5) or (pos_i == 0 and r.position.x < 40.0) or (pos_i == 1 and absf(r.get_center().x - vw * 0.5) < 40.0)
			_check(ok, "hero HP/MP frame position %d is applied (x=%.0f of %.0f)" % [pos_i, r.position.x, vw])
		settings.hud_frame_pos = 0
		hud.call("_place_hero_frame")


func _hud_layout(hud: Node) -> void:
	var old_size := get_tree().root.size
	var old_scale: float = settings.ui_scale
	var bad: Array[String] = []
	var combos := 0
	for sz: Vector2i in [Vector2i(2400, 1080), Vector2i(1920, 1080), Vector2i(2340, 1080), Vector2i(2960, 1440), Vector2i(1280, 800)]:
		for sc: float in [1.0, 1.15, 1.25]:
			get_tree().root.size = sz
			settings.ui_scale = sc
			settings.apply()
			await _frames(3)
			combos += 1
			var vr := (hud as Control).get_viewport_rect()
			var rects: Array[Dictionary] = hud.call("tappable_rects")
			for i in rects.size():
				var a: Dictionary = rects[i]
				if a.has("radius"):
					var c: Vector2 = a["center"]
					var r: float = a["radius"]
					if not vr.grow(1.0).encloses(Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0)):
						bad.append("%s off screen at %s x%.2f" % [a["name"], sz, sc])
				for j in range(i + 1, rects.size()):
					var b: Dictionary = rects[j]
					var hit := false
					if a.has("radius") and b.has("radius"):
						hit = (a["center"] as Vector2).distance_to(b["center"]) < float(a["radius"]) + float(b["radius"]) + 4.0
					elif a.has("radius") or b.has("radius"):
						var circ: Dictionary = a if a.has("radius") else b
						var box: Rect2 = (b if a.has("radius") else a)["rect"]
						var cc: Vector2 = circ["center"]
						var nearest := Vector2(clampf(cc.x, box.position.x, box.end.x), clampf(cc.y, box.position.y, box.end.y))
						hit = nearest.distance_to(cc) < float(circ["radius"]) + 4.0
					else:
						hit = (a["rect"] as Rect2).grow(-1.0).intersects(b["rect"])
					if hit:
						bad.append("%s overlaps %s at %s x%.2f" % [a["name"], b["name"], sz, sc])
	_check(bad.is_empty(), "touch HUD: no overlapping or off-screen buttons (%d screen shapes)%s" % [combos, ("  " + ", ".join(bad.slice(0, 6))) if not bad.is_empty() else ""])
	get_tree().root.size = old_size
	settings.ui_scale = old_scale
	settings.apply()
	await _frames(3)


func _death_and_respawn(world: Node) -> void:
	_section("Death and respawn")
	var player: Node3D = world.get("player")
	player.call("take_damage", _dmg(gs.get_stat(Stats.MAX_HP), 50.0))
	await _secs(2.6)
	_check(player.call("is_dead"), "hero dies")
	_check(_button("Возродиться в деревне") != null, "death screen with respawn button")
	_check(FileAccess.file_exists(save.save_path), "progress saved on death")
	_press("Возродиться в деревне")
	await _frames(20)
	_check(not player.call("is_dead") and gs.hp > 0.0, "hero respawned with HP")
	_check(player.global_position.distance_to(world.get("spawn_point")) < 6.0, "respawned in the village")
	_check(_button("Возродиться в деревне") == null and world.get("ui").get("hud").visible, "death screen hidden, HUD back")
	_check(not InputState.ui_blocking, "controls unlocked after respawn")


func _back_to_menu_and_continue() -> void:
	_section("Pause -> main menu -> continue")
	var world: Node = get_tree().current_scene
	var ui: Node = world.get("ui")
	var lvl: int = gs.level
	var eq_count: int = gs.equipment.size()
	var pos: Vector3 = world.get("player").global_position
	ui.call("open_window", &"pause", null)
	await _frames(3)
	_check(_press("Сохранить игру", ui.get("current")), "save from pause")
	_check(_press("Главное меню", ui.get("current")), "pause -> main menu")
	_check(await _wait_scene(MENU), "main menu opens")
	_check(not get_tree().paused, "tree not paused in the menu")
	_check(_button("Продолжить") != null, "'Continue' offered with a save")
	_check(_press("Новая игра"), "'New game' with a save asks first")
	await _frames(2)
	_check(_button("Создать нового героя") != null, "overwrite confirmation shown")
	_press("Отмена")
	await _frames(2)
	_check(_button("Создать нового героя") == null, "confirmation cancelled")
	gs.reset_new_game()
	_check(_press("Продолжить"), "press 'Continue'")
	_check(await _wait_scene(WORLD, 60.0), "world loads from the save")
	await _frames(30)
	_check(gs.level == lvl and gs.equipment.size() == eq_count, "level and equipment restored (lvl %d)" % gs.level)
	_check(gs.defeated_bosses.has(&"dragon_lord"), "boss kill restored")
	var p: Node3D = get_tree().current_scene.get("player")
	_check(p.global_position.distance_to(pos) < 4.0, "hero restored at the saved position (%.1f m off)" % p.global_position.distance_to(pos))
	_check(get_tree().get_nodes_in_group(&"bosses").size() == 0 or get_tree().get_nodes_in_group(&"bosses")[0].call("is_dead"), "defeated boss does not respawn")


func _finish() -> void:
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
	print("\n[smoke] %d/%d checks passed, %.1f s" % [_checks - _fails.size(), _checks, (Time.get_ticks_msec() - _t0) / 1000.0])
	for f in _fails:
		print("   - FAIL: ", f)
	save.delete_save()
	if FileAccess.file_exists(settings.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.path))
	get_tree().paused = false
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	await _frames(3)
	get_tree().quit(1 if _fails.size() > 0 else 0)
