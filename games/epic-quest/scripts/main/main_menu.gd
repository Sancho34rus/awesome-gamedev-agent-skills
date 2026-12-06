extends Node
## Main menu: living 3D backdrop with the saved hero, logo, continue /
## new game / settings / about / quit.

const WORLD_SCENE := "res://scenes/worlds/emerald_meadows.tscn"
const CREATOR_SCENE := "res://scenes/main/character_creator.tscn"
const WhatsNew := preload("res://scripts/ui/windows/whats_new_window.gd")

var backdrop: MenuBackdrop
var ui: Control
var _window: UiWindow
var _confirm: Control
var _news_dot: Control
var _hero: HeroModel


func _ready() -> void:
	get_tree().paused = false
	InputState.ui_blocking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	backdrop = MenuBackdrop.new()
	add_child(backdrop)
	var has_save := SaveManager.has_save() and SaveManager.load_game()
	_spawn_heroes(has_save)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.theme = UiTheme.get_theme()
	layer.add_child(ui)
	_build_ui(has_save)
	Audio.play_music(&"music_menu", 1.5)


func _spawn_heroes(has_save: bool) -> void:
	_hero = HeroModel.new()
	backdrop.hero_anchor.add_child(_hero)
	_hero.scale = Vector3.ONE * 0.82
	_hero.position = Vector3(0.6, backdrop.ground(0.6, 0.0), 0.0)
	_hero.rotation.y = 0.5
	if has_save:
		_hero.build(GameState.appearance, GameState.class_id, GameState.equipment)
	else:
		var look := GameState.default_appearance()
		look["hair_style"] = 1
		_hero.build(look, &"knight", _starter_equipment(&"knight"))
		var mage := HeroModel.new()
		backdrop.hero_anchor.add_child(mage)
		mage.scale = Vector3.ONE * 0.82
		mage.position = Vector3(-1.2, backdrop.ground(-1.2, -0.8), -0.8)
		mage.rotation.y = 0.9
		var ml := GameState.default_appearance()
		ml["gender"] = "male"
		ml["hair_style"] = 1
		ml["hair_color"] = "e2c27a"
		mage.build(ml, &"mage", _starter_equipment(&"mage"))
	backdrop.focus = Vector3(-0.6, 1.2, 0)


static func _starter_equipment(class_id: StringName) -> Dictionary:
	var eq := {}
	var cd := GameDB.get_class_data(class_id)
	if cd == null:
		return eq
	for id in cd.starting_items:
		var it := ItemInstance.make(StringName(id), 1)
		if it and it.data() and it.data().is_equipment():
			var slot: StringName = it.data().slot
			if slot == &"ring":
				slot = &"ring_1"
			eq[slot] = it
	return eq


func _build_ui(has_save: bool) -> void:
	var shade := TextureRect.new()
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.02, 0.04, 0.85))
	g.set_color(1, Color(0.02, 0.02, 0.04, 0.0))
	grad.gradient = g
	grad.fill_from = Vector2(0, 0)
	grad.fill_to = Vector2(0.6, 0)
	shade.texture = grad
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var col := UiTheme.vbox(14)
	col.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 90
	col.offset_right = 640
	col.offset_top = 70
	col.offset_bottom = -50
	ui.add_child(col)
	var logo := UiTheme.label("EPIC QUEST", 84, UiTheme.GOLD, &"logo")
	logo.add_theme_constant_override("outline_size", 14)
	logo.add_theme_color_override("font_outline_color", Color(0.18, 0.08, 0.02))
	logo.add_theme_constant_override("shadow_offset_y", 6)
	col.add_child(logo)
	var sub := UiTheme.label("ПУТЬ ГЕРОЯ", 40, Color(0.98, 0.92, 0.8), &"title")
	sub.add_theme_constant_override("outline_size", 8)
	sub.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	col.add_child(sub)
	var tag := UiTheme.label("Тьма пробуждается над Этерией. Станьте легендой.", 21, UiTheme.TEXT, &"title")
	col.add_child(tag)
	var sp := Control.new()
	sp.custom_minimum_size.y = 30
	col.add_child(sp)
	if has_save:
		var cd := GameState.class_data()
		var info := "%s · %s · ур. %d" % [GameState.hero_name, cd.display_name if cd else "", GameState.level]
		var cont := UiTheme.button("Продолжить", _continue, Vector2(420, 70), 26)
		col.add_child(cont)
		var il := UiTheme.label(info, 18, UiTheme.TEXT_DIM)
		col.add_child(il)
	col.add_child(UiTheme.button("Новая игра", func() -> void: _new_game(has_save), Vector2(420, 64), 24))
	col.add_child(UiTheme.button("Настройки", _settings, Vector2(420, 64), 24))
	var info_row := UiTheme.hbox(10)
	info_row.custom_minimum_size.x = 420
	info_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(info_row)
	var about := UiTheme.button("Об игре", _about, Vector2(205, 64), 22)
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(about)
	var news := UiTheme.button("Что нового", _whats_new, Vector2(205, 64), 22)
	news.name = "WhatsNew"
	news.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(news)
	if WhatsNew.is_unread():
		_news_dot = UiTheme.red_dot(16.0)
		_news_dot.position = Vector2(8, 8)
		news.add_child(_news_dot)
	if not Settings.is_mobile():
		col.add_child(UiTheme.button("Выход", func() -> void: get_tree().quit(), Vector2(420, 64), 24))
	for c in col.get_children():
		if c is Button:
			(c as Button).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ver := UiTheme.label("Версия %s · 12 регионов · герои до 300 уровня" % WhatsNew.VERSION, 15, UiTheme.TEXT_DIM)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -20
	ver.offset_bottom = -14
	ui.add_child(ver)
	col.modulate.a = 0.0
	col.create_tween().tween_property(col, "modulate:a", 1.0, 1.2)


func _continue() -> void:
	if SaveManager.load_game():
		var rd := GameDB.get_region(GameState.current_region)
		SceneRouter.goto(Travel.region_scene(GameState.current_region), rd.display_name if rd else "Загрузка…")


func _new_game(has_save: bool) -> void:
	if is_instance_valid(_confirm) or _window:
		return
	if not has_save:
		SceneRouter.goto(CREATOR_SCENE, "Создание героя")
		return
	_confirm = PanelContainer.new()
	_confirm.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD, 3, 14, 14, 24))
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_confirm.offset_left = -330
	_confirm.offset_right = 330
	_confirm.offset_top = -130
	_confirm.offset_bottom = 130
	var v := UiTheme.vbox(16)
	_confirm.add_child(v)
	v.add_child(UiTheme.title("Начать заново?", 30))
	var l := UiTheme.label("Текущее сохранение героя %s будет перезаписано после создания нового персонажа." % GameState.hero_name, 19)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var h := UiTheme.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	h.add_child(UiTheme.button("Создать нового героя", func() -> void: SceneRouter.goto(CREATOR_SCENE, "Создание героя"), Vector2(280, 56)))
	h.add_child(UiTheme.button("Отмена", _close_confirm, Vector2(160, 56)))
	ui.add_child(_confirm)


func _settings() -> void:
	if _window:
		return
	var w := (load("res://scripts/ui/windows/settings_window.gd") as GDScript).new() as UiWindow
	ui.add_child(w)
	w.setup(self, null)
	w.closed.connect(func() -> void:
		w.queue_free()
		_window = null)
	_window = w


func _whats_new() -> void:
	if _window:
		return
	var w := WhatsNew.new() as UiWindow
	ui.add_child(w)
	w.setup(self, null)
	if is_instance_valid(_news_dot):
		_news_dot.queue_free()
	w.closed.connect(func() -> void:
		w.queue_free()
		_window = null)
	_window = w


func _about() -> void:
	if _window:
		return
	var w := UiWindow.new()
	w.window_title = "Об игре"
	w.panel_size = Vector2(980, 700)
	ui.add_child(w)
	w.setup(self, null)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.body.add_child(sc)
	var r := UiTheme.rich()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", UiTheme.fs(19))
	r.text = FileAccess.get_file_as_string("res://CREDITS.md").replace("# ", "").replace("## ", "") if FileAccess.file_exists("res://CREDITS.md") else "EPIC QUEST — ПУТЬ ГЕРОЯ"
	sc.add_child(r)
	w.closed.connect(func() -> void:
		w.queue_free()
		_window = null)
	_window = w


func _close_confirm() -> void:
	if is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null


## Esc / gamepad B / Android "back": close the top-most popup. On Android, back
## on the bare menu leaves the game (the usual platform behaviour).
func _back() -> void:
	if _window:
		_window.close()
	elif is_instance_valid(_confirm):
		_close_confirm()
	elif Settings.is_mobile():
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	var pad_b: bool = event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B and event.pressed
	if event.is_action_pressed(&"pause_menu") or event.is_action_pressed(&"ui_cancel") or pad_b:
		_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
