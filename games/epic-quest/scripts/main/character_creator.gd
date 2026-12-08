extends Node
## Hero creation: name, gender, 6 classes and a full appearance editor in four
## tabs (look / face / hair / outfit): race presets, body and height, makeup,
## brows, eye colour and glow, lips, face paint, elf ears, hairstyles, beards,
## hair / skin colours, outfit palettes, jewellery and helmet visibility —
## with a live 3D preview wearing the class starter gear. The camera moves in
## to the face on the face / hair tabs.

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
var _tab := "look"
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _rows: Dictionary = {}            ## key -> row container (to hide gender-specific rows)
var _toggles: Dictionary = {}         ## key -> CheckButton
var _close_up := false
var _close_btn: Button
var _cam_focus := Vector3(0, 1.0, 0)
var _cam_dist := 5.2
var _cam_height := 1.45

const TABS := [["look", "Облик"], ["face", "Лицо"], ["hair", "Волосы"], ["outfit", "Наряд"]]
const PRESETS := [["human", "Человек"], ["elf", "Лесной эльф"], ["dark_elf", "Тёмный эльф"]]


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
	p.add_theme_stylebox_override("panel", UiTheme.glass(20, 16))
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
	# right: appearance, in tabs
	var right := _side_panel(false)
	right.add_child(UiTheme.title("Внешность", 32))
	var tabs := UiTheme.hbox(6)
	right.add_child(tabs)
	for t: Array in TABS:
		var tid := String(t[0])
		var tb := UiTheme.button(String(t[1]), func() -> void: _set_tab(tid), Vector2(0, 46), 17)
		tb.toggle_mode = true
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tb)
		_tab_buttons[tid] = tb
		var page := UiTheme.vbox(8)
		page.name = "Page_" + tid
		right.add_child(page)
		_tab_pages[tid] = page
	# look: race presets, skin, body, height
	var look_page: VBoxContainer = _tab_pages["look"]
	look_page.add_child(UiTheme.label("Облик", 19, UiTheme.GOLD, &"title"))
	var ph := UiTheme.hbox(6)
	look_page.add_child(ph)
	for pr: Array in PRESETS:
		var pid := String(pr[0])
		var pb := UiTheme.button(String(pr[1]), func() -> void: _apply_preset(pid), Vector2(0, 46), 16)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph.add_child(pb)
	_swatches(look_page, "skin_color", "Тон кожи", HeroModel.SKIN_COLORS)
	_stepper(look_page, "body", "Телосложение")
	_stepper(look_page, "height", "Рост")
	_stepper(look_page, "ears", "Уши")
	# face: makeup, brows, eyes, lips, paint
	var face_page: VBoxContainer = _tab_pages["face"]
	_stepper(face_page, "face", "Макияж")
	_stepper(face_page, "brows", "Брови")
	_swatches(face_page, "eye_color", "Цвет глаз", HeroModel.EYE_COLORS)
	_toggle(face_page, "eye_glow", "Светящиеся глаза")
	_swatches(face_page, "lip_color", "Цвет губ", HeroModel.LIP_COLORS)
	_stepper(face_page, "paint", "Раскраска лица")
	# hair
	var hair_page: VBoxContainer = _tab_pages["hair"]
	_stepper(hair_page, "hair_style", "Причёска")
	_swatches(hair_page, "hair_color", "Цвет волос", HeroModel.HAIR_COLORS)
	_stepper(hair_page, "beard", "Борода и усы")
	# outfit
	var outfit_page: VBoxContainer = _tab_pages["outfit"]
	_stepper(outfit_page, "outfit", "Цвета снаряжения")
	_stepper(outfit_page, "accessory", "Украшение")
	_toggle(outfit_page, "show_helmet", "Показывать шлем")
	_toggle(outfit_page, "lisa", "Лиза — героиня-маг (готовый образ)")
	var hint := UiTheme.label("Цвета снаряжения меняют палитру одежды класса; надетые предметы добавляют свой оттенок.", 15, UiTheme.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outfit_page.add_child(hint)
	right.add_child(UiTheme.hsep())
	var rh := UiTheme.hbox(8)
	right.add_child(rh)
	var rnd := UiTheme.button("Случайная внешность", _randomize, Vector2(0, 50), 17)
	rnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rnd)
	_undo_btn = UiTheme.button("Отменить", _undo, Vector2(0, 50), 17)
	_undo_btn.name = "UndoLook"
	_undo_btn.tooltip_text = "Вернуть предыдущую внешность (до 30 шагов)"
	_undo_btn.disabled = true
	rh.add_child(_undo_btn)
	_close_btn = UiTheme.button("Крупный план", func() -> void: _set_close_up(not _close_up), Vector2(0, 50), 17)
	_close_btn.toggle_mode = true
	_close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(_close_btn)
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
	_set_tab("look")


func _stepper(parent: Control, key: String, title: String) -> void:
	var row := UiTheme.vbox(4)
	parent.add_child(row)
	_rows[key] = row
	row.add_child(UiTheme.label(title, 19, UiTheme.GOLD, &"title"))
	var h := UiTheme.hbox(8)
	row.add_child(h)
	h.add_child(UiTheme.button("◀", func() -> void: _step(key, -1), Vector2(56, 48)))
	var l := UiTheme.label("", 20, UiTheme.TEXT, &"bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UiTheme.button("▶", func() -> void: _step(key, 1), Vector2(56, 48)))
	_option_labels[key] = l


func _toggle(parent: Control, key: String, title: String) -> void:
	var cb := CheckButton.new()
	cb.text = title
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_font_size_override("font_size", UiTheme.fs(18))
	cb.custom_minimum_size.y = 46
	cb.toggled.connect(func(on: bool) -> void:
		if bool(look.get(key, false)) == on:
			return
		look[key] = on
		Audio.play(&"click", 0.05, -10.0)
		_rebuild_hero())
	parent.add_child(cb)
	_toggles[key] = cb


func _swatches(parent: Control, key: String, title: String, colors: Array) -> void:
	parent.add_child(UiTheme.label(title, 19, UiTheme.GOLD, &"title"))
	var h := HFlowContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 6)
	parent.add_child(h)
	var buttons: Array[Button] = []
	for hex: String in colors:
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 44)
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
		"height":
			return range(HeroModel.HEIGHTS.size())
		"ears":
			return range(HeroModel.EARS.size())
		"brows":
			return range(HeroModel.BROWS.size())
		"paint":
			return range(HeroModel.PAINTS.size())
		"beard":
			return range(HeroModel.BEARDS.size())
		"outfit":
			return range(HeroModel.OUTFITS.size())
	return []


func _step(key: String, dir: int) -> void:
	var opts := _options_for(key)
	var idx := opts.find(look.get(key, opts[0]))
	idx = wrapi(idx + dir, 0, opts.size())
	look[key] = opts[idx]
	Audio.play(&"click", 0.05, -10.0)
	_refresh_options()
	_rebuild_hero()


func _outfit_names() -> Array:
	match HeroModel.heroine_of(look, class_id):
		"lisa":
			return HeroModel.LISA_OUTFIT_NAMES
		"valk":
			return HeroModel.VALK_OUTFIT_NAMES
		"demon":
			return HeroModel.DEMON_OUTFIT_NAMES
	return HeroModel.OUTFITS


func _refresh_options() -> void:
	var gender := String(look["gender"])
	(_option_labels["body"] as Label).text = String(HeroModel.BODY_NAMES.get(String(look["body"]), ""))
	var styles: Array = HeroModel.HAIR_STYLES[gender]
	look["hair_style"] = clampi(int(look["hair_style"]), 0, styles.size() - 1)
	(_option_labels["hair_style"] as Label).text = String(styles[int(look["hair_style"])]["name"])
	var names := {"face": HeroModel.face_names(gender), "accessory": HeroModel.ACCESSORIES, "height": HeroModel.HEIGHTS,
		"ears": HeroModel.EARS, "brows": HeroModel.BROWS, "paint": HeroModel.PAINTS, "beard": HeroModel.BEARDS,
		"outfit": _outfit_names()}
	for k: String in names:
		var arr: Array = names[k]
		look[k] = clampi(int(look.get(k, 0)), 0, arr.size() - 1)
		(_option_labels[k] as Label).text = String(arr[int(look[k])])
	(_rows["beard"] as Control).visible = gender == "male"
	if _toggles.has("lisa"):
		var hid := String(HeroModel.HEROINE_CLASSES.get(class_id, ""))
		(_toggles["lisa"] as Control).visible = hid != "" and gender == "female"
		if hid != "":
			(_toggles["lisa"] as CheckButton).text = String(HeroModel.HEROINE_TOGGLE[hid])
	for tk: String in _toggles:
		(_toggles[tk] as CheckButton).set_pressed_no_signal(bool(look.get(tk, tk in ["show_helmet", "lisa"])))
	for key: String in _swatch_rows:
		var row: Dictionary = _swatch_rows[key]
		var colors: Array = row["colors"]
		var btns: Array[Button] = row["buttons"]
		for i in btns.size():
			btns[i].button_pressed = String(colors[i]) == String(look.get(key, ""))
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
	# remember every change, so a lucky random look is never lost
	if _snapshot.is_empty():
		_snapshot = look.duplicate()
	elif _snapshot != look:
		_history.append(_snapshot)
		if _history.size() > 30:
			_history.pop_front()
		_snapshot = look.duplicate()
	if _undo_btn:
		_undo_btn.disabled = _history.is_empty()
	var preview := look.duplicate()
	if _tab in ["face", "hair"]:
		preview["show_helmet"] = false     # let the player see what they are changing
	hero.build(preview, class_id, preload("res://scripts/main/main_menu.gd")._starter_equipment(class_id))


func _set_tab(tid: String) -> void:
	var changed := tid != _tab
	_tab = tid
	for t: String in _tab_pages:
		(_tab_pages[t] as Control).visible = t == tid
		(_tab_buttons[t] as Button).set_pressed_no_signal(t == tid)
	_set_close_up(tid in ["face", "hair"])
	if changed:
		_rebuild_hero()


func _set_close_up(on: bool) -> void:
	_close_up = on
	if _close_btn:
		_close_btn.set_pressed_no_signal(on)
	var gy := backdrop.ground(0, 0) if backdrop else 0.0
	if on:
		var head := 1.53 if String(look.get("gender", "female")) == "female" else 1.58
		head *= HeroModel.MODEL_SCALE * 0.82 * float(HeroModel.HEIGHT_SCALE[clampi(int(look.get("height", 1)), 0, 2)])
		_cam_focus = Vector3(0, gy + head, 0)
		_cam_dist = 1.35
		_cam_height = gy + head + 0.04
	else:
		_cam_focus = Vector3(0, 1.0, 0)
		_cam_dist = 5.2
		_cam_height = 1.45


func _apply_preset(pid: String) -> void:
	var preset: Dictionary = HeroModel.RACES.get(pid, {})
	for k: String in preset:
		look[k] = preset[k]
	for k2: String in ["ears", "paint", "accessory"]:
		if not preset.has(k2):
			look[k2] = 0
	if not preset.has("eye_glow"):
		look["eye_glow"] = false
	Audio.play(&"click", 0.05, -10.0)
	_refresh_options()
	_rebuild_hero()
	hero.play_action(&"Cheer", 1.0)


var _history: Array[Dictionary] = []
var _snapshot := {}
var _undo_btn: Button


func _undo() -> void:
	if _history.is_empty():
		return
	var prev: Dictionary = _history.pop_back()
	var gender_changed := String(prev.get("gender", "")) != String(look.get("gender", ""))
	look = prev.duplicate()
	_snapshot = look.duplicate()
	Audio.play(&"click", 0.05, -10.0)
	_refresh_options()
	if gender_changed:
		_refresh_class_art()
	_rebuild_hero()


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
	look["brows"] = randi() % HeroModel.BROWS.size()
	look["ears"] = [0, 0, 1, 2][randi() % 4]
	look["paint"] = [0, 0, 0, 1, 2, 3][randi() % 6]
	look["beard"] = randi() % HeroModel.BEARDS.size()
	look["lip_color"] = HeroModel.LIP_COLORS[randi() % HeroModel.LIP_COLORS.size()]
	look["eye_glow"] = randf() < 0.15
	look["height"] = randi() % HeroModel.HEIGHTS.size()
	look["outfit"] = randi() % HeroModel.OUTFITS.size()
	_refresh_options()
	_rebuild_hero()


func _show_off() -> void:
	var cd := GameDB.get_class_data(class_id)
	if cd == null:
		return
	var pool: Array[SkillData] = []
	for sk in cd.skills:
		if hero.has_anim(sk.animation):
			pool.append(sk)
	if pool.is_empty():
		return
	# go through the class skills one by one, naming each
	_show_i = (_show_i + 1) % pool.size()
	var sk2: SkillData = pool[_show_i]
	hero.play_action(sk2.animation, 1.0)
	if _show_label == null:
		_show_label = UiTheme.label("", 24, UiTheme.GOLD, &"title")
		_show_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_show_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_show_label.offset_left = -300
		_show_label.offset_right = 300
		_show_label.offset_top = -150
		_show_label.offset_bottom = -110
		_show_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(_show_label)
	_show_label.text = "%s  (%d / %d)" % [sk2.display_name, _show_i + 1, pool.size()]
	_show_label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(_show_label, "modulate:a", 0.0, 0.6)


var _show_i := -1
var _show_label: Label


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
	if backdrop:
		var k := minf(1.0, delta * 4.0)
		backdrop.focus = backdrop.focus.lerp(_cam_focus, k)
		backdrop.distance = lerpf(backdrop.distance, _cam_dist, k)
		backdrop.height = lerpf(backdrop.height, _cam_height, k)
