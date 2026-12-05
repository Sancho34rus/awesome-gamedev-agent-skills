extends UiWindow
## Settings (docs/ui_reference/settings.png): categories on the left
## (Основные, Управление, Графика, Звук, Клавиши, Об игре), glass panels with
## icon rows (dropdowns, sliders with %, switches, check boxes) and the
## bottom buttons Сбросить настройки / Выйти / gold Применить.
## Every option applies immediately and is saved; "Применить" saves and closes.

const CATEGORIES := [
	[&"main", "Основные", &"gear"], [&"controls", "Управление", &"gamepad"], [&"graphics", "Графика", &"monitor"],
	[&"sound", "Звук", &"speaker"], [&"keys", "Клавиши", &"keyboard"], [&"about", "Об игре", &"info"],
]

var _scroll: ScrollContainer
var _sections: Dictionary = {}          ## category id -> panel
var _capturing: StringName = &""      ## action waiting for a key press
var _capture_btn: Button
var _key_status: Label
var _status_text := ""


func _init() -> void:
	super._init()
	window_title = "Настройки"
	full_screen = true
	emblem = &"gear"
	show_gold = true


func _custom_nav() -> bool:
	return true


func _build_nav_column() -> Control:
	var items: Array = []
	for c: Array in CATEGORIES:
		if c[0] == &"keys" and Settings.is_mobile():
			continue
		items.append(c)
	var col := nav_list(items, &"main", _jump_to)
	col.name = "Categories"
	return col


func _jump_to(id: StringName) -> void:
	var target: Control = _sections.get(id)
	if target == null or _scroll == null:
		return
	if id == &"main":
		_scroll.scroll_vertical = 0
		return
	_scroll.scroll_vertical = int(target.position.y + (target.get_parent() as Control).position.y) - 6


func _build(_ctx: Variant) -> void:
	_sections.clear()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	var content := UiTheme.vbox(14)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	var two := available_width() >= 1000.0
	var grid := GridContainer.new()
	grid.columns = 2 if two else 1
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(grid)
	# ---------------------------------------------------------------- general
	var general := _section(grid, &"main", "Общие настройки")
	var lang := PanelContainer.new()
	lang.add_theme_stylebox_override("panel", UiTheme.pill(Color(0.10, 0.07, 0.22, 0.9)))
	var lh := UiTheme.hbox(8)
	lang.add_child(lh)
	lh.add_child(_flag_ru())
	lh.add_child(UiTheme.label("Русский", 18, UiTheme.TEXT, &"bold"))
	_row(general, &"globe", "Язык игры", lang)
	var diff := OptionButton.new()
	diff.name = "Difficulty"
	diff.focus_mode = Control.FOCUS_NONE
	for n: String in Settings.DIFFICULTY_NAMES:
		diff.add_item(n)
	diff.select(Settings.difficulty)
	diff.tooltip_text = "Лёгкая: враги наносят -30% урона и имеют -20% здоровья.\nСложная: +35% урона, +30% здоровья, +25% опыта."
	diff.item_selected.connect(func(i: int) -> void:
		Settings.difficulty = i
		_save())
	_row(general, &"chart", "Сложность игры", diff)
	_check(general, &"save", "Автосохранение (каждые 45 с)", "autosave")
	var fpos := OptionButton.new()
	fpos.name = "HudFramePos"
	fpos.focus_mode = Control.FOCUS_NONE
	for n: String in ["Слева вверху", "Сверху по центру", "Справа вверху"]:
		fpos.add_item(n)
	fpos.select(Settings.hud_frame_pos)
	fpos.item_selected.connect(func(i: int) -> void:
		Settings.hud_frame_pos = i
		_save())
	_row(general, &"heart", "Здоровье и мана", fpos)
	_slider(general, &"portrait", "Масштаб интерфейса", "ui_scale", 0.8, 1.25, 0.05, true, false)
	_slider(general, &"info", "Размер текста в меню", "text_scale", Settings.TEXT_SCALE_MIN, Settings.TEXT_SCALE_MAX, 0.05, true, false, true)
	# ---------------------------------------------------------------- sound
	var sound := _section(grid, &"sound", "Звук")
	_slider(sound, &"speaker", "Общая громкость", "master_volume", 0.0, 1.0, 0.05, true)
	_slider(sound, &"music", "Музыка", "music_volume", 0.0, 1.0, 0.05, true)
	_slider(sound, &"volume", "Звуковые эффекты", "sfx_volume", 0.0, 1.0, 0.05, true)
	# ---------------------------------------------------------------- graphics
	var gfx := _section(grid, &"graphics", "Графика")
	var preset := OptionButton.new()
	preset.name = "Quality"
	preset.focus_mode = Control.FOCUS_NONE
	for n: String in ["Низкое (слабые телефоны)", "Среднее", "Высокое", "Ультра (ПК)"]:
		preset.add_item(n)
	preset.select(Settings.quality)
	preset.item_selected.connect(func(i: int) -> void:
		Settings.apply_preset(i)
		_save_and_rebuild())
	_row(gfx, &"monitor", "Качество графики", preset)
	_slider(gfx, &"portrait", "Разрешение (масштаб рендера)", "render_scale", 0.5, 1.0, 0.05, true)
	var fps := OptionButton.new()
	fps.name = "FpsLimit"
	fps.focus_mode = Control.FOCUS_NONE
	var fps_values := [30, 60, 90, 120, 0]
	for v: int in fps_values:
		fps.add_item("Без ограничения" if v == 0 else "%d FPS" % v)
	fps.select(maxi(0, fps_values.find(Settings.fps_limit)))
	fps.item_selected.connect(func(i: int) -> void:
		Settings.fps_limit = fps_values[i]
		_save())
	_row(gfx, &"speed", "FPS (плавность)", fps)
	_check(gfx, &"events", "Тени", "shadows")
	_slider(gfx, &"material", "Густота растительности*", "vegetation_density", 0.2, 1.5, 0.05, true)
	_slider(gfx, &"sparkle", "Количество частиц", "particle_density", 0.2, 1.5, 0.05, true)
	_slider(gfx, &"compass", "Дальность прорисовки", "view_distance", 0.5, 1.5, 0.05, true)
	_check(gfx, &"burst", "Пост-эффекты (свечение, SSAO)", "post_effects")
	_check(gfx, &"chart", "Показывать FPS", "show_fps")
	if not Settings.is_mobile():
		_check(gfx, &"monitor", "Полноэкранный режим", "fullscreen")
		_check(gfx, &"refresh", "Вертикальная синхронизация (VSync)", "vsync")
	var note := UiTheme.label("* применяется при следующей загрузке локации", 14, UiTheme.TEXT_DIM)
	gfx.get_child(0).add_child(note)
	# ---------------------------------------------------------------- controls
	var ctl := _section(grid, &"controls", "Управление")
	_slider(ctl, &"crosshair", "Чувствительность камеры", "camera_sensitivity", 0.3, 2.5, 0.05, false)
	_check(ctl, &"swap", "Инверсия оси Y", "invert_y")
	_check(ctl, &"compass", "Тряска камеры", "camera_shake")
	if not Settings.is_mobile():
		var cm := OptionButton.new()
		cm.name = "ControlMode"
		cm.focus_mode = Control.FOCUS_NONE
		cm.fit_to_longest_item = false
		cm.clip_text = true
		for n: String in Settings.CONTROL_NAMES:
			cm.add_item(n)
		cm.select(Settings.control_mode)
		cm.tooltip_text = "Как в Lineage 2: левая кнопка мыши по земле — идти, по монстру — атаковать, по NPC или добыче — взаимодействовать; зажатая правая кнопка — поворот камеры.\nЭкшен: мышь захвачена, левая кнопка — атака, правая — сильный удар."
		cm.item_selected.connect(func(i: int) -> void:
			Settings.control_mode = i
			_save())
		_row(ctl, &"crosshair", "Режим управления", cm)
	if Settings.is_mobile():
		var keys := UiTheme.rich()
		keys.text = "[color=#c4b8e6]Левый джойстик — движение, свайп по правой половине экрана — камера, кнопки справа — бой. Касание большой кнопки атаки — автобой. Кнопка «Назад» — пауза.[/color]"
		ctl.get_child(0).add_child(keys)
	# ---------------------------------------------------------------- extra
	var extra := _section(grid, &"extra", "Дополнительно")
	_box(extra, "Показывать урон", "damage_numbers")
	_box(extra, "Автоподбор предметов", "auto_pickup")
	_box(extra, "Пауза при открытом окне", "pause_in_menus")
	var pick := OptionButton.new()
	pick.name = "PickupRarity"
	pick.focus_mode = Control.FOCUS_NONE
	pick.fit_to_longest_item = false
	pick.clip_text = true
	for n: String in Settings.PICKUP_NAMES:
		pick.add_item(n)
	pick.select(Settings.pickup_min_rarity)
	pick.tooltip_text = "Автоподбор берёт снаряжение только начиная с этого качества.\nЗолото, материалы и зелья подбираются всегда; остальное можно поднять вручную."
	pick.item_selected.connect(func(i: int) -> void:
		Settings.pickup_min_rarity = i
		_save())
	_row(extra, &"bag", "Подбирать снаряжение", pick)
	_box(extra, "Вибрация при сильных ударах (телефон)", "vibration")
	# ---------------------------------------------------------------- keys
	if not Settings.is_mobile():
		_build_keys(content)
	# ---------------------------------------------------------------- about
	var about := _section(content, &"about", "Об игре")
	var ab := UiTheme.rich()
	ab.text = "[b]Epic Quest[/b] — фэнтезийная action-RPG: Изумрудные луга, деревня Дубрава, шесть классов, подземелья по уровням, кузница и Дракон-Властелин.\n[color=#c4b8e6]Модели: KayKit (CC0) · шрифты: Philosopher, PT Sans, Ruslan Display (Open Font License) · движок Godot 4.\nСохранение: автоматически и при сворачивании игры.[/color]"
	about.get_child(0).add_child(ab)
	# ---------------------------------------------------------------- bottom buttons
	var bottom := UiTheme.hbox(12)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(bottom)
	var reset := UiTheme.icon_button(&"refresh", "Сбросить настройки", func() -> void:
		Settings.reset_defaults()
		_rebuild(), Vector2(0, 58), 18, false, 26.0)
	reset.name = "ResetSettings"
	bottom.add_child(reset)
	if in_game():
		var ex := UiTheme.icon_button(&"exit", "Выйти в меню", _to_menu, Vector2(0, 58), 18, false, 26.0)
		ex.name = "ExitToMenu"
		bottom.add_child(ex)
	elif not Settings.is_mobile():
		var q := UiTheme.icon_button(&"exit", "Выйти из игры", func() -> void: get_tree().quit(), Vector2(0, 58), 18, false, 26.0)
		q.name = "QuitGame"
		bottom.add_child(q)
	var apply_btn := UiTheme.gold_button("Применить", func() -> void:
		_save()
		close(), Vector2(220, 58), 20)
	apply_btn.name = "Apply"
	bottom.add_child(apply_btn)


func _to_menu() -> void:
	_save()
	SaveManager.save_game()
	InputState.ui_blocking = false
	get_tree().paused = false
	SceneRouter.goto("res://scenes/main/main_menu.tscn", "Возвращение в главное меню…")


func _flag_ru() -> Control:
	var f := VBoxContainer.new()
	f.add_theme_constant_override("separation", 0)
	f.custom_minimum_size = Vector2(30, 21)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c: Color in [Color(0.97, 0.97, 0.97), Color(0.0, 0.32, 0.72), Color(0.84, 0.10, 0.12)]:
		var r := ColorRect.new()
		r.color = c
		r.custom_minimum_size = Vector2(30, 7)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_child(r)
	return f


# =================================================================== widgets
func _section(parent: Control, id: StringName, title: String) -> PanelContainer:
	var p := UiWindow.glass_panel(16)
	p.name = "Section_" + String(id)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiTheme.vbox(10)
	p.add_child(v)
	v.add_child(UiTheme.section_title(title, 22))
	v.add_child(UiTheme.hsep())
	parent.add_child(p)
	_sections[id] = p
	return p


func _rows_of(sec: PanelContainer) -> VBoxContainer:
	return sec.get_child(0) as VBoxContainer


func _row(sec: PanelContainer, icon: StringName, label: String, ctrl: Control) -> void:
	var h := UiTheme.hbox(10)
	h.add_child(UiIcon.make(icon, 28, Color(0.84, 0.78, 1.0)))
	var l := UiTheme.label(label, 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 150
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	ctrl.custom_minimum_size.x = maxf(ctrl.custom_minimum_size.x, 210.0)
	ctrl.custom_minimum_size.y = maxf(ctrl.custom_minimum_size.y, 44.0)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ctrl)
	_rows_of(sec).add_child(h)


## `live` = apply while dragging; otherwise apply when the drag ends (UI scale
## would otherwise move the slider under the finger).
func _slider(sec: PanelContainer, icon: StringName, label: String, prop: String, mn: float, mx: float, step: float, percent: bool, live := true, rebuild := false) -> void:
	var h := UiTheme.hbox(10)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = float(Settings.get(prop))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = 32
	s.focus_mode = Control.FOCUS_NONE
	h.add_child(s)
	var val := UiTheme.label("", 18, UiTheme.TEXT, &"bold")
	val.custom_minimum_size.x = 64
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	var fmt := func(v: float) -> String: return ("%d%%" % int(round(v * 100))) if percent else ("%.2f" % v)
	val.text = fmt.call(s.value)
	if live:
		s.value_changed.connect(func(v: float) -> void:
			Settings.set(prop, v)
			val.text = fmt.call(v)
			_save())
	else:
		s.value_changed.connect(func(v: float) -> void: val.text = fmt.call(v))
		s.drag_ended.connect(func(changed: bool) -> void:
			if changed:
				Settings.set(prop, s.value)
				if rebuild:
					_save_and_rebuild.call_deferred()   # show the new text size right away
				else:
					_save())
	h.custom_minimum_size.x = 250
	_row(sec, icon, label, h)


func _check(sec: PanelContainer, icon: StringName, label: String, prop: String) -> void:
	var c := CheckButton.new()
	c.name = "Toggle_" + prop
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = Settings.get(prop) == true
	c.size_flags_horizontal = Control.SIZE_SHRINK_END
	c.toggled.connect(func(on: bool) -> void:
		Settings.set(prop, on)
		_save())
	var wrap := HBoxContainer.new()
	wrap.alignment = BoxContainer.ALIGNMENT_END
	wrap.add_child(c)
	_row(sec, icon, label, wrap)


## Check box row ("Дополнительно" panel of the reference).
func _box(sec: PanelContainer, label: String, prop: String) -> void:
	var c := CheckButton.new()
	c.name = "Toggle_" + prop
	c.focus_mode = Control.FOCUS_NONE
	c.text = label
	c.add_theme_font_size_override("font_size", UiTheme.fs(18))
	c.add_theme_icon_override("checked", UiTheme.get_theme().get_icon("checked", "CheckBox"))
	c.add_theme_icon_override("unchecked", UiTheme.get_theme().get_icon("unchecked", "CheckBox"))
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.button_pressed = Settings.get(prop) == true
	c.toggled.connect(func(on: bool) -> void:
		Settings.set(prop, on)
		_save())
	_rows_of(sec).add_child(c)


func _build_keys(content: Control) -> void:
	var sec := _section(content, &"keys", "Клавиши")
	var rows := _rows_of(sec)
	var hint := UiTheme.label("Нажмите на клавишу, затем новую клавишу на клавиатуре (Esc — отмена). Если клавиша уже занята, действия поменяются клавишами.", 16, UiTheme.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(hint)
	_key_status = UiTheme.label(_status_text, 17, UiTheme.GOLD, &"bold")
	_key_status.visible = _status_text != ""
	rows.add_child(_key_status)
	_status_text = ""
	var grid := GridContainer.new()
	grid.columns = 2 if available_width() >= 900 else 1
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(grid)
	for entry: Array in Settings.REBINDABLE:
		var action: StringName = entry[0]
		var h := UiTheme.hbox(8)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := UiTheme.label(entry[1], 17)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		h.add_child(l)
		var changed: bool = Settings.key_of(action) != Settings.default_key_of(action)
		var b := UiTheme.button(Settings.key_label(action), Callable(), Vector2(150, 42), 17)
		b.name = "Key_" + String(action)
		if changed:
			b.add_theme_color_override("font_color", UiTheme.GOLD)
		b.pressed.connect(_start_capture.bind(action, b))
		h.add_child(b)
		grid.add_child(h)
	var fixed := UiTheme.label(("Неизменяемые: ЛКМ — идти / атаковать / говорить, зажатая ПКМ — поворот камеры, колесо — приближение, Esc — пауза." if InputState.click_mode else "Неизменяемые: ЛКМ / ПКМ — атаки, мышь — камера, Esc — пауза, Alt — свободный курсор."), 15, UiTheme.TEXT_DIM)
	fixed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(fixed)
	var reset := UiTheme.button("Вернуть клавиши по умолчанию", func() -> void:
		_stop_capture()
		Settings.reset_key_binds()
		_save_and_rebuild(), Vector2(0, 46), 17)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rows.add_child(reset)


func _start_capture(action: StringName, b: Button) -> void:
	_stop_capture()
	_capturing = action
	_capture_btn = b
	b.text = "Нажмите…"
	b.add_theme_color_override("font_color", UiTheme.GOLD)


func _stop_capture() -> void:
	if _capturing != &"" and is_instance_valid(_capture_btn):
		_capture_btn.text = Settings.key_label(_capturing)
	_capturing = &""
	_capture_btn = null


func _input(event: InputEvent) -> void:
	if _capturing == &"":
		return
	if event is InputEventMouseButton and event.pressed:
		# clicking anywhere else cancels; the click itself still works
		_stop_capture()
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	get_viewport().set_input_as_handled()
	var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	if code == KEY_ESCAPE:
		_stop_capture()
		return
	if Settings.RESERVED_KEYS.has(code):
		_key_status.text = "Клавишу %s назначить нельзя — выберите другую" % Settings.key_name(code)
		_key_status.visible = true
		return
	var action := _capturing
	_capturing = &""
	var swapped := Settings.bind_key(action, code)
	_status_text = "«%s» — %s" % [Settings.action_title(action), Settings.key_label(action)]
	if swapped != &"":
		_status_text += ";  «%s» теперь на %s" % [Settings.action_title(swapped), Settings.key_label(swapped)]
	_save_and_rebuild()


func _save() -> void:
	Settings.apply()
	Settings.save_settings()


func _save_and_rebuild() -> void:
	_save()
	_rebuild()


## Rebuilds the whole page (after a preset or reset), keeping the scroll offset.
func _rebuild() -> void:
	var scroll := 0
	for c in body.get_children():
		if c is ScrollContainer:
			scroll = (c as ScrollContainer).scroll_vertical
		body.remove_child(c)
		c.queue_free()
	_build(null)
	for c in body.get_children():
		if c is ScrollContainer:
			(c as ScrollContainer).set_deferred(&"scroll_vertical", scroll)
