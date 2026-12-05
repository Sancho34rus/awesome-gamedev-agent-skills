extends Node
## Hero creation: gender, 6 classes, body type, hair style & colour, face,
## eye colour, skin tone, accessory and name — with a live 3D preview that
## wears the class starter gear. Outfits are modest (family adventure).

const WORLD_SCENE := "res://scenes/worlds/emerald_meadows.tscn"
const NAMES := {"male": ["Ратибор", "Светозар", "Ярослав", "Добрыня", "Мирослав", "Велимир"], "female": ["Ведана", "Злата", "Милена", "Аглая", "Весна", "Любава"]}

var look := GameState.default_appearance()
var class_id: StringName = &"knight"
var backdrop: MenuBackdrop
var hero: HeroModel
var ui: Control
var _name_edit: LineEdit
var _class_buttons: Dictionary = {}
var _gender_buttons: Dictionary = {}
var _class_info: RichTextLabel
var _option_labels: Dictionary = {}
var _swatch_rows: Dictionary = {}
var _rotating := false
var _yaw := 0.4


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	backdrop = MenuBackdrop.new()
	backdrop.orbit = false
	add_child(backdrop)
	backdrop.distance = 5.2
	backdrop.height = 1.45
	backdrop.focus = Vector3(0, 1.0, 0)
	hero = HeroModel.new()
	backdrop.hero_anchor.add_child(hero)
	hero.scale = Vector3.ONE * 0.82
	hero.position = Vector3(0, backdrop.ground(0, 0), 0)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.theme = UiTheme.get_theme()
	ui.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(ui)
	look["hair_style"] = 1
	_name_edit = LineEdit.new()
	_name_edit.text = NAMES["female"][randi() % 6]
	_build_ui()
	_rebuild_hero()
	Audio.play_music(&"music_menu", 1.0)


# =================================================================== UI
func _side_panel(left: bool) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.04, 0.055, 0.13, 0.88), UiTheme.FRAME, 2, 14, 16, 16))
	if left:
		p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		p.offset_left = 20
		p.offset_right = 470
	else:
		p.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		p.offset_left = -480
		p.offset_right = -20
	p.offset_top = 20
	p.offset_bottom = -110
	ui.add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := UiTheme.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	return v


func _build_ui() -> void:
	var left := _side_panel(true)
	left.add_child(UiTheme.title("Создание героя", 32))
	left.add_child(UiTheme.label("Имя", 20, UiTheme.GOLD, &"title"))
	var nh := UiTheme.hbox(8)
	left.add_child(nh)
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size.y = 48
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", UiTheme.fs(22))
	nh.add_child(_name_edit)
	nh.add_child(UiTheme.button("Случайное", _random_name, Vector2(140, 48), 17))
	left.add_child(UiTheme.label("Пол", 20, UiTheme.GOLD, &"title"))
	var gh := UiTheme.hbox(8)
	left.add_child(gh)
	for g: Array in [["male", "Мужской"], ["female", "Женский"]]:
		var gid := String(g[0])
		var b := UiTheme.button(String(g[1]), func() -> void: _set_gender(gid), Vector2(0, 50), 20)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gh.add_child(b)
		_gender_buttons[gid] = b
	left.add_child(UiTheme.label("Класс", 20, UiTheme.GOLD, &"title"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	for cid in GameDB.class_order:
		var cd := GameDB.get_class_data(cid)
		if cd == null:
			continue
		var b2 := Button.new()
		b2.toggle_mode = true
		b2.focus_mode = Control.FOCUS_NONE
		b2.custom_minimum_size = Vector2(128, 112)
		b2.tooltip_text = cd.tagline
		var v := UiTheme.vbox(2)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		b2.add_child(v)
		# painted portrait filling the card (follows the chosen gender)
		var art := TextureRect.new()
		art.name = "Art"
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left = 3
		art.offset_top = 3
		art.offset_right = -3
		art.offset_bottom = -3
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b2.add_child(art)
		b2.move_child(art, 0)
		var icon := IconView.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(60, 60)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.icon_id = cd.icon
		icon.tint = cd.color
		v.add_child(icon)
		var plate := PanelContainer.new()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.05, 0.13, 0.78), Color(cd.color, 0.0), 0, 6, 0, 2))
		v.add_child(plate)
		var l := UiTheme.label(cd.display_name, 17, cd.color.lerp(Color.WHITE, 0.4), &"bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(l)
		var c2 := cid
		b2.pressed.connect(func() -> void: _set_class(c2))
		grid.add_child(b2)
		_class_buttons[cid] = b2
	_class_info = UiTheme.rich()
	_class_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_class_info)
	# right: appearance
	var right := _side_panel(false)
	right.add_child(UiTheme.title("Внешность", 32))
	_stepper(right, "body", "Телосложение")
	_stepper(right, "hair_style", "Причёска")
	_swatches(right, "hair_color", "Цвет волос", HeroModel.HAIR_COLORS)
	_stepper(right, "face", "Лицо")
	_swatches(right, "eye_color", "Цвет глаз", HeroModel.EYE_COLORS)
	_swatches(right, "skin_color", "Тон кожи", HeroModel.SKIN_COLORS)
	_stepper(right, "accessory", "Украшение")
	right.add_child(UiTheme.hsep())
	right.add_child(UiTheme.button("Случайная внешность", _randomize, Vector2(0, 50), 19))
	var note := UiTheme.label("Вращайте героя, перетаскивая его по центру экрана.", 15, UiTheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(note)
	# bottom bar
	var bar := UiTheme.hbox(14)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -92
	bar.offset_bottom = -20
	bar.offset_left = 20
	bar.offset_right = -20
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	ui.add_child(bar)
	bar.add_child(UiTheme.button("Назад", _back, Vector2(200, 64), 22))
	var anims := UiTheme.button("Показать приёмы", _show_off, Vector2(260, 64), 22)
	bar.add_child(anims)
	var start := UiTheme.button("Начать приключение", _start, Vector2(380, 64), 26)
	start.add_theme_color_override("font_color", UiTheme.GOLD)
	bar.add_child(start)
	_set_gender("female")
	_set_class(&"knight")


func _stepper(parent: Control, key: String, title: String) -> void:
	parent.add_child(UiTheme.label(title, 19, UiTheme.GOLD, &"title"))
	var h := UiTheme.hbox(8)
	parent.add_child(h)
	h.add_child(UiTheme.button("◀", func() -> void: _step(key, -1), Vector2(56, 48)))
	var l := UiTheme.label("", 20, UiTheme.TEXT, &"bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UiTheme.button("▶", func() -> void: _step(key, 1), Vector2(56, 48)))
	_option_labels[key] = l


func _swatches(parent: Control, key: String, title: String, colors: Array) -> void:
	parent.add_child(UiTheme.label(title, 19, UiTheme.GOLD, &"title"))
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 6)
	parent.add_child(h)
	var buttons: Array[Button] = []
	for hex: String in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 46)
		b.focus_mode = Control.FOCUS_NONE
		var c := Color(hex)
		b.add_theme_stylebox_override("normal", UiTheme.box(c, Color(0, 0, 0, 0.6), 2, 23, 2, 0))
		b.add_theme_stylebox_override("hover", UiTheme.box(c.lightened(0.1), UiTheme.GOLD, 2, 23, 3, 0))
		b.add_theme_stylebox_override("pressed", UiTheme.box(c, Color.WHITE, 4, 23, 3, 0))
		b.toggle_mode = true
		var hx := hex
		b.pressed.connect(func() -> void:
			look[key] = hx
			_refresh_options()
			_rebuild_hero())
		h.add_child(b)
		buttons.append(b)
	_swatch_rows[key] = {"buttons": buttons, "colors": colors}


func _options_for(key: String) -> Array:
	var gender := String(look["gender"])
	match key:
		"body":
			return HeroModel.BODY_TYPES
		"hair_style":
			return range((HeroModel.HAIR_STYLES[gender] as Array).size())
		"face":
			return range(HeroModel.FACES.size())
		"accessory":
			return range(HeroModel.ACCESSORIES.size())
	return []


func _step(key: String, dir: int) -> void:
	var opts := _options_for(key)
	var idx := opts.find(look[key])
	idx = wrapi(idx + dir, 0, opts.size())
	look[key] = opts[idx]
	Audio.play(&"click", 0.05, -10.0)
	_refresh_options()
	_rebuild_hero()


func _refresh_options() -> void:
	var gender := String(look["gender"])
	(_option_labels["body"] as Label).text = String(HeroModel.BODY_NAMES.get(String(look["body"]), ""))
	var styles: Array = HeroModel.HAIR_STYLES[gender]
	look["hair_style"] = clampi(int(look["hair_style"]), 0, styles.size() - 1)
	(_option_labels["hair_style"] as Label).text = String(styles[int(look["hair_style"])]["name"])
	(_option_labels["face"] as Label).text = HeroModel.FACES[int(look["face"])]
	(_option_labels["accessory"] as Label).text = HeroModel.ACCESSORIES[int(look["accessory"])]
	for key: String in _swatch_rows:
		var row: Dictionary = _swatch_rows[key]
		var colors: Array = row["colors"]
		var btns: Array[Button] = row["buttons"]
		for i in btns.size():
			btns[i].button_pressed = String(colors[i]) == String(look[key])
	for g: String in _gender_buttons:
		(_gender_buttons[g] as Button).button_pressed = g == gender
	for c: StringName in _class_buttons:
		(_class_buttons[c] as Button).button_pressed = c == class_id


func _set_gender(g: String) -> void:
	var changed := String(look["gender"]) != g
	look["gender"] = g
	if changed and NAMES["male" if g == "female" else "female"].has(_name_edit.text):
		_name_edit.text = NAMES[g][randi() % 6]
	_refresh_options()
	_refresh_class_art()
	_rebuild_hero()


## Shows each class card's portrait for the current gender (icon if no art).
func _refresh_class_art() -> void:
	for cid: StringName in _class_buttons:
		var b: Button = _class_buttons[cid]
		var tex := Portraits.texture(cid, String(look.get("gender", "female")))
		var art := b.find_child("Art", true, false) as TextureRect
		var icon := b.find_child("Icon", true, false) as Control
		if art:
			art.texture = tex
			art.modulate = Color.WHITE if cid == class_id else Color(0.62, 0.66, 0.8)
		if icon:
			icon.modulate.a = 0.0 if tex else 1.0   # keep the layout, hide the icon over art
		var v := icon.get_parent() as BoxContainer if icon else null
		if v:
			v.alignment = BoxContainer.ALIGNMENT_END if tex else BoxContainer.ALIGNMENT_CENTER


func _set_class(cid: StringName) -> void:
	class_id = cid
	var cd := GameDB.get_class_data(cid)
	if cd:
		var s := "[font_size=24][b][color=#%s]%s[/color][/b][/font_size]\n[i][color=#f5cc6a]%s[/color][/i]\n%s\n\n[b]Навыки:[/b] " % [UiTheme.color_hex(cd.color.lerp(Color.WHITE, 0.3)), cd.display_name, cd.tagline, cd.description]
		var names: Array[String] = []
		for sk in cd.skills:
			names.append(sk.display_name + (" (ульт.)" if sk.is_ultimate else ""))
		s += ", ".join(names)
		var weapons: Array[String] = []
		for w in cd.allowed_weapons:
			weapons.append(String(ItemTooltip.WEAPON_NAMES.get(StringName(w), w)).to_lower())
		s += "\n[b]Оружие:[/b] " + ", ".join(weapons)
		_class_info.text = s
	_refresh_options()
	_refresh_class_art()
	_rebuild_hero()
	hero.play_action(&"Cheer", 1.0)


func _rebuild_hero() -> void:
	hero.build(look, class_id, preload("res://scripts/main/main_menu.gd")._starter_equipment(class_id))


func _random_name() -> void:
	_name_edit.text = NAMES[String(look["gender"])][randi() % 6]


func _randomize() -> void:
	look["body"] = HeroModel.BODY_TYPES[randi() % HeroModel.BODY_TYPES.size()]
	look["hair_style"] = randi() % (HeroModel.HAIR_STYLES[String(look["gender"])] as Array).size()
	look["hair_color"] = HeroModel.HAIR_COLORS[randi() % HeroModel.HAIR_COLORS.size()]
	look["face"] = randi() % HeroModel.FACES.size()
	look["eye_color"] = HeroModel.EYE_COLORS[randi() % HeroModel.EYE_COLORS.size()]
	look["skin_color"] = HeroModel.SKIN_COLORS[randi() % HeroModel.SKIN_COLORS.size()]
	look["accessory"] = randi() % HeroModel.ACCESSORIES.size()
	_refresh_options()
	_rebuild_hero()


func _show_off() -> void:
	var cd := GameDB.get_class_data(class_id)
	if cd == null:
		return
	var pool: Array[StringName] = []
	for sk in cd.skills:
		if hero.has_anim(sk.animation):
			pool.append(sk.animation)
	if not pool.is_empty():
		hero.play_action(pool[randi() % pool.size()], 1.0)


var _starting := false


func _start() -> void:
	if _starting:
		return
	_starting = true
	var n := _name_edit.text.strip_edges()
	if n == "":
		n = NAMES[String(look["gender"])][0]
	GameState.create_character(n, class_id, look)
	Quests.reset()
	SaveManager.save_game()
	SceneRouter.goto(WORLD_SCENE, "Изумрудные луга")


func _back() -> void:
	SceneRouter.goto("res://scenes/main/main_menu.tscn", "Главное меню")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	var pad_b: bool = event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B and event.pressed
	if pad_b or (event is InputEventKey and (event.is_action_pressed(&"pause_menu") or event.is_action_pressed(&"ui_cancel"))):
		_back()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_rotating = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		_rotating = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseMotion and _rotating:
		_yaw += (event as InputEventMouseMotion).relative.x * 0.01
	elif event is InputEventScreenDrag:
		_yaw += (event as InputEventScreenDrag).relative.x * 0.01


func _process(delta: float) -> void:
	if hero:
		hero.rotation.y = lerp_angle(hero.rotation.y, _yaw, minf(1.0, delta * 10.0))
