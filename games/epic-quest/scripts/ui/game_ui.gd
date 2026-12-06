extends CanvasLayer
## Root of the in-game UI. Owns the HUD and opens/closes windows (the world
## keeps running unless Settings.pause_in_menus is on or the app went to the
## background), handles menu hotkeys, the death screen, the boss victory
## popup and the rare-loot popup.

const WINDOWS := {
	&"inventory": "res://scripts/ui/windows/inventory_window.gd",
	&"character": "res://scripts/ui/windows/inventory_window.gd",
	&"skills": "res://scripts/ui/windows/skills_window.gd",
	&"quests": "res://scripts/ui/windows/quest_window.gd",
	&"map": "res://scripts/ui/windows/map_window.gd",
	&"pause": "res://scripts/ui/windows/pause_window.gd",
	&"settings": "res://scripts/ui/windows/settings_window.gd",
	&"dialogue": "res://scripts/ui/windows/dialogue_window.gd",
	&"shop": "res://scripts/ui/windows/merchant_window.gd",
	&"forge": "res://scripts/ui/windows/forge_window.gd",
	&"stash": "res://scripts/ui/windows/stash_window.gd",
	&"victory": "res://scripts/ui/windows/victory_window.gd",
	&"teleport": "res://scripts/ui/windows/teleport_window.gd",
	&"dungeons": "res://scripts/ui/windows/dungeon_window.gd",
	&"workshop": "res://scripts/ui/windows/workshop_window.gd",
	&"bestiary": "res://scripts/ui/windows/bestiary_window.gd",
	&"whats_new": "res://scripts/ui/windows/whats_new_window.gd",
}
const HOTKEYS := {&"menu_inventory": &"inventory", &"menu_skills": &"skills", &"menu_quests": &"quests",
	&"menu_map": &"map", &"menu_character": &"character"}

var world: Node
var hud: Hud
var current: UiWindow
var current_id: StringName = &""
var _death: Control
var _rare_popup: Control
var _pending_victory: Array = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	hud = Hud.new()
	root.add_child(hud)
	# `world` is assigned right after add_child by WorldBase
	await get_tree().process_frame
	hud.setup(self, world)
	EventBus.open_ui.connect(_on_open_ui)
	EventBus.close_ui.connect(close_window)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(_hide_death)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	InputState.touch_mode = Settings.is_mobile()
	if not GameState.discovered_areas.has(&"intro_seen"):
		GameState.discovered_areas.append(&"intro_seen")
		_intro()


func _root() -> Control:
	return get_node("Root") as Control


# =================================================================== windows
func open_window(id: StringName, ctx: Variant = null) -> void:
	if current and current_id == id and id != &"dialogue":
		close_window()
		return
	if not WINDOWS.has(id):
		push_warning("GameUI: unknown window " + String(id))
		return
	if world and world.get("player") and (world.get("player") as Player).is_dead() and id != &"pause" and id != &"settings":
		return
	_close_current(false)
	var script := load(WINDOWS[id]) as GDScript
	if script == null:
		return
	var w := script.new() as UiWindow
	w.window_id = id
	if id == &"character":
		w.set("start_tab", 1)
	_root().add_child(w)
	w.setup(self, ctx)
	w.closed.connect(close_window)
	current = w
	current_id = id
	InputState.ui_blocking = true
	InputState.joy = Vector2.ZERO
	get_tree().paused = should_pause(id, ctx)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.visible = false


## Windows do not stop the fight: the hero keeps hunting and hitting his target
## behind the bag or the map. The pause menu opened because the phone app went
## to the background (and every window with the setting on) pauses the world.
func should_pause(id: StringName, ctx: Variant = null) -> bool:
	if Settings.pause_in_menus:
		return true
	return id == &"pause" and ctx is Dictionary and (ctx as Dictionary).get("background", false)


func _close_current(resume: bool) -> void:
	if current and is_instance_valid(current):
		current.queue_free()
	current = null
	current_id = &""
	if resume:
		InputState.ui_blocking = false
		get_tree().paused = false
		hud.visible = true
		Input.mouse_mode = InputState.game_mouse_mode()


func close_window() -> void:
	_close_current(true)
	if not _pending_victory.is_empty():
		var v: Array = _pending_victory.pop_front()
		open_window(&"victory", v)


func replace_window(id: StringName, ctx: Variant) -> void:
	_close_current(false)
	open_window(id, ctx)


func _on_open_ui(ui_name: StringName, ctx: Variant) -> void:
	match ui_name:
		&"shop_potions", &"shop_gear":
			open_window(&"shop", {"npc": ctx, "kind": ui_name})
		_:
			open_window(ui_name, ctx)


## Android back button / app sent to background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_toggle_pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if current == null and (_death == null or not _death.visible) and is_inside_tree() and Settings.is_mobile():
			open_window(&"pause", {"background": true})
		elif current and Settings.is_mobile() and is_inside_tree():
			get_tree().paused = true   # the app is hidden: never fight unattended


func _toggle_pause() -> void:
	if current:
		if current_id == &"settings":
			replace_window(&"pause", null)
		else:
			close_window()
	elif _death == null or not _death.visible:
		open_window(&"pause", null)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if event.is_action_pressed(&"pause_menu"):
		if current:
			if current_id == &"settings":
				replace_window(&"pause", null)
			else:
				close_window()
		elif _death == null or not _death.visible:
			open_window(&"pause", null)
		get_viewport().set_input_as_handled()
		return
	# gamepad B closes the open window (Esc is handled above as pause_menu)
	if current and event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B and event.pressed:
		if current_id == &"settings":
			replace_window(&"pause", null)
		else:
			close_window()
		get_viewport().set_input_as_handled()
		return
	for action: StringName in HOTKEYS:
		if event.is_action_pressed(action):
			var id: StringName = HOTKEYS[action]
			if current and current_id != id and current_id in [&"dialogue", &"shop", &"forge", &"stash", &"victory"]:
				return
			open_window(id, null)
			get_viewport().set_input_as_handled()
			return


# =================================================================== death
func _on_player_died() -> void:
	await get_tree().create_timer(1.6).timeout
	if world == null or not (world.get("player") as Player).is_dead():
		return
	if current:   # killed behind an open window: the death screen replaces it
		_close_current(false)
		get_tree().paused = false
	if _death == null:
		_death = Control.new()
		_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_death.mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := ColorRect.new()
		bg.color = Color(0.15, 0.0, 0.0, 0.55)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_death.add_child(bg)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_death.add_child(center)
		var v := UiTheme.vbox(18)
		center.add_child(v)
		v.add_child(UiTheme.title("Вы пали в бою", 56))
		var sub := UiTheme.label("Но легенды не умирают. Деревня Дубрава ждёт вашего возвращения.", 22, UiTheme.TEXT, &"title")
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
		var b := UiTheme.button("Возродиться в деревне", func() -> void: world.call("respawn_player"), Vector2(360, 64), 24)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
		_root().add_child(_death)
	_death.visible = true
	_death.modulate.a = 0.0
	_death.create_tween().tween_property(_death, "modulate:a", 1.0, 0.8)
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	InputState.ui_blocking = true


func _hide_death() -> void:
	if _death:
		_death.visible = false
	hud.visible = current == null
	InputState.ui_blocking = current != null
	if current == null:
		Input.mouse_mode = InputState.game_mouse_mode()


# =================================================================== boss victory & rare loot
func _on_boss_defeated(boss_id: StringName, rewards: Array) -> void:
	await get_tree().create_timer(2.5).timeout
	var ctx := [boss_id, rewards]
	if current:
		_pending_victory.append(ctx)
	else:
		open_window(&"victory", ctx)


func show_rare_item(it: ItemInstance) -> void:
	if _rare_popup and is_instance_valid(_rare_popup):
		_rare_popup.queue_free()
	var d := it.data()
	if d == null:
		return
	# compact card at the right edge under the minimap: never over the hero
	var col := Rarity.color(it.rarity)
	var p := PanelContainer.new()
	p.name = "RareLoot"
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.035, 0.03, 0.86), col, 2, 10, 6, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var h := UiTheme.hbox(10)
	p.add_child(h)
	var icon := IconView.new()
	icon.custom_minimum_size = Vector2(52, 52)
	icon.icon_id = d.icon
	icon.tint = d.tint if d.tint != Color.WHITE else col.lerp(Color.WHITE, 0.4)
	icon.rarity = it.rarity
	icon.rank = d.rank
	h.add_child(icon)
	var v := UiTheme.vbox(0)
	v.custom_minimum_size.x = 220
	h.add_child(v)
	v.add_child(UiTheme.label("%s предмет" % Rarity.display_name(it.rarity), 14, col.lerp(Color.WHITE, 0.25), &"bold"))
	var name_l := UiTheme.label(it.display_name(), 18, col, &"title")
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size.x = 220
	v.add_child(name_l)
	var best := it.total_stats()
	var lines: Array[String] = []
	for k in Stats.ORDER:
		if best.has(k) and lines.size() < 2:
			lines.append(Stats.line(k, float(best[k])))
	if not lines.is_empty():
		v.add_child(UiTheme.label("  ·  ".join(lines), 14, UiTheme.TEXT_DIM))
	_root().add_child(p)
	_rare_popup = p
	var w := p.get_combined_minimum_size().x
	var top := 250.0
	if hud and is_instance_valid(hud.get("_map_col")):
		var mc := hud.get("_map_col") as Control
		top = mc.get_global_rect().end.y + 10.0
	p.offset_right = -14.0
	p.offset_left = -14.0 - w
	p.offset_top = top
	p.offset_bottom = top + p.get_combined_minimum_size().y
	Audio.play(&"loot_legendary", 0.0, -2.0)
	p.modulate.a = 0.0
	var slide := p.offset_left
	p.position.x += 60.0
	var tw := p.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_property(p, "offset_left", slide, 0.3)
	tw.tween_property(p, "offset_right", -14.0, 0.3)
	tw.chain().tween_interval(3.5)
	tw.chain().tween_property(p, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(p.queue_free)


func _intro() -> void:
	await get_tree().create_timer(1.2).timeout
	var cd := GameState.class_data()
	EventBus.notify.emit("Добро пожаловать в Этерию, %s!" % GameState.hero_name, UiTheme.GOLD)
	await get_tree().create_timer(2.5).timeout
	EventBus.notify.emit("Поговорите со старостой Мироном у церкви (знак «!»)", Color(0.9, 0.9, 0.8))
	if cd and not InputState.touch_mode:
		await get_tree().create_timer(3.0).timeout
		var k := func(a: StringName) -> String: return Settings.key_label(a)
		EventBus.notify.emit(("%s%s%s%s или ЛКМ по земле — движение, ЛКМ по монстру — атака, зажатая ПКМ — камера, %s %s %s %s %s %s и %s — навыки, %s — говорить" if InputState.click_mode else "%s%s%s%s — движение, ЛКМ — атака, %s %s %s %s %s %s и %s — навыки, %s — говорить") % [k.call(&"move_forward"), k.call(&"move_left"), k.call(&"move_back"), k.call(&"move_right"),
			k.call(&"skill_1"), k.call(&"skill_2"), k.call(&"skill_3"), k.call(&"skill_4"), k.call(&"skill_5"), k.call(&"skill_6"), k.call(&"ultimate"), k.call(&"interact")], Color(0.8, 0.85, 0.9))
