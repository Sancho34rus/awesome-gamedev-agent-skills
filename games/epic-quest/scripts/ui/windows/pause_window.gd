extends UiWindow
## Pause menu: resume, settings, save, return to the main menu, quit.

var _status: Label


func _init() -> void:
	super._init()
	window_title = "Меню"
	panel_size = Vector2(580, 660)


func _build(ctx: Variant) -> void:
	var v := UiTheme.vbox(12)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(v)
	v.add_child(UiTheme.button("Продолжить", close, Vector2(0, 60), 22))
	v.add_child(UiTheme.button("Настройки", func() -> void: game_ui.call("replace_window", &"settings", null), Vector2(0, 60), 22))
	var extra := UiTheme.hbox(12)
	v.add_child(extra)
	var bb := UiTheme.button("Бестиарий", func() -> void: game_ui.call("replace_window", &"bestiary", null), Vector2(0, 60), 22)
	bb.name = "OpenBestiary"
	bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra.add_child(bb)
	var nb := UiTheme.button("Что нового", func() -> void: game_ui.call("replace_window", &"whats_new", null), Vector2(0, 60), 22)
	nb.name = "OpenWhatsNew"
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra.add_child(nb)
	v.add_child(UiTheme.button("Сохранить игру", _save, Vector2(0, 60), 22))
	v.add_child(UiTheme.button("Главное меню", _to_menu, Vector2(0, 60), 22))
	if not Settings.is_mobile():
		v.add_child(UiTheme.button("Выйти из игры", _quit, Vector2(0, 60), 22))
	var note := "Игра сохраняется автоматически каждые 45 секунд."
	if not bool(game_ui.call("should_pause", &"pause", ctx)):
		note += "\nБой продолжается за окном (пауза — в настройках, «Дополнительно»)."
	_status = UiTheme.label(note, 16, UiTheme.TEXT_DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)


func _save() -> void:
	if SaveManager.save_game():
		_status.text = "Игра сохранена."
		_status.add_theme_color_override("font_color", UiTheme.GOOD)
	else:
		_status.text = "Не удалось сохранить игру!"
		_status.add_theme_color_override("font_color", UiTheme.BAD)


func _to_menu() -> void:
	SaveManager.save_game()
	InputState.ui_blocking = false
	get_tree().paused = false
	SceneRouter.goto("res://scenes/main/main_menu.tscn", "Возвращение в главное меню…")


func _quit() -> void:
	SaveManager.save_game()
	get_tree().quit()
