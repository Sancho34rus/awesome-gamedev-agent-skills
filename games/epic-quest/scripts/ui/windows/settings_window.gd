extends UiWindow
## Graphics (presets + fine tuning for Android), audio, controls, gameplay.

var _rows: VBoxContainer
var _preset: OptionButton


func _init() -> void:
	super._init()
	window_title = "Настройки"
	panel_size = Vector2(1000, 820)


func _build(_ctx: Variant) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	_rows = UiTheme.vbox(10)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_rows)
	_header("Графика")
	_preset = OptionButton.new()
	_preset.focus_mode = Control.FOCUS_NONE
	for n: String in ["Низкое (слабые телефоны)", "Среднее", "Высокое", "Ультра (ПК)"]:
		_preset.add_item(n)
	_preset.select(Settings.quality)
	_preset.item_selected.connect(func(i: int) -> void:
		Settings.apply_preset(i)
		_save_and_rebuild())
	_row("Качество", _preset)
	_slider("Масштаб рендера", "render_scale", 0.5, 1.0, 0.05, true)
	_check("Тени", "shadows")
	_slider("Густота растительности*", "vegetation_density", 0.2, 1.5, 0.05, true)
	_slider("Количество частиц", "particle_density", 0.2, 1.5, 0.05, true)
	_slider("Дальность прорисовки", "view_distance", 0.5, 1.5, 0.05, true)
	_check("Пост-эффекты (свечение, SSAO)", "post_effects")
	var fps := OptionButton.new()
	fps.focus_mode = Control.FOCUS_NONE
	var fps_values := [30, 60, 90, 120, 0]
	for v: int in fps_values:
		fps.add_item("Без ограничения" if v == 0 else "%d кадров/с" % v)
	fps.select(maxi(0, fps_values.find(Settings.fps_limit)))
	fps.item_selected.connect(func(i: int) -> void:
		Settings.fps_limit = fps_values[i]
		_save())
	_row("Ограничение FPS", fps)
	_check("Показывать FPS", "show_fps")
	if not Settings.is_mobile():
		_check("Полноэкранный режим", "fullscreen")
	_slider("Масштаб интерфейса", "ui_scale", 0.8, 1.25, 0.05, true, false)
	var note := UiTheme.label("* применяется при следующей загрузке локации", 15, UiTheme.TEXT_DIM)
	_rows.add_child(note)
	_header("Звук")
	_slider("Общая громкость", "master_volume", 0.0, 1.0, 0.05, true)
	_slider("Эффекты", "sfx_volume", 0.0, 1.0, 0.05, true)
	_slider("Музыка", "music_volume", 0.0, 1.0, 0.05, true)
	_header("Управление и игра")
	_slider("Чувствительность камеры", "camera_sensitivity", 0.3, 2.5, 0.05, false)
	_check("Инвертировать ось Y", "invert_y")
	_check("Тряска камеры", "camera_shake")
	_check("Числа урона", "damage_numbers")
	_check("Автоподбор предметов", "auto_pickup")
	var keys := UiTheme.rich()
	keys.text = "[color=#b0a890]ПК: WASD — движение · Пробел — прыжок · Shift — перекат · ЛКМ/J — атака · ПКМ/K — сильная атака · 1–4 — навыки · R — ультимейт · E — взаимодействие · Tab — цель · Q/F — зелья · I/N/L/M/C — меню · Esc — пауза · Alt — курсор\nТелефон: левый джойстик — движение, свайп справа — камера, кнопки справа — бой.[/color]"
	_rows.add_child(keys)
	var bottom := UiTheme.hbox(12)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(UiTheme.button("Сбросить по умолчанию", func() -> void:
		Settings.reset_defaults()
		_rebuild(), Vector2(320, 56)))
	bottom.add_child(UiTheme.button("Готово", close, Vector2(200, 56)))
	_rows.add_child(bottom)


func _header(t: String) -> void:
	var l := UiTheme.label(t, 24, UiTheme.GOLD, &"title")
	_rows.add_child(l)
	_rows.add_child(UiTheme.hsep())


func _row(label: String, ctrl: Control) -> void:
	var h := UiTheme.hbox(12)
	var l := UiTheme.label(label, 19)
	l.custom_minimum_size.x = 380
	h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.custom_minimum_size.y = 44
	h.add_child(ctrl)
	_rows.add_child(h)


## `live` = apply while dragging; otherwise apply when the drag ends (UI scale
## would otherwise move the slider under the finger).
func _slider(label: String, prop: String, mn: float, mx: float, step: float, percent: bool, live := true) -> void:
	var h := UiTheme.hbox(10)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = float(Settings.get(prop))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	h.add_child(s)
	var val := UiTheme.label("", 18, UiTheme.GOLD, &"bold")
	val.custom_minimum_size.x = 70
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
				_save())
	_row(label, h)


func _check(label: String, prop: String) -> void:
	var c := CheckButton.new()
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = bool(Settings.get(prop))
	c.toggled.connect(func(on: bool) -> void:
		Settings.set(prop, on)
		_save())
	_row(label, c)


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
