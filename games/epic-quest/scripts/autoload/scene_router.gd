extends CanvasLayer
## Scene changes with a fade and a loading label.

var _rect: ColorRect
var _label: Label
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0.03, 0.03, 0.08, 0.0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", UiTheme.fs(34))
	_label.modulate.a = 0.0
	_label.text = "Загрузка…"
	_rect.add_child(_label)


func goto(path: String, label := "Загрузка…") -> void:
	if _busy:
		return
	_busy = true
	_label.text = label
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_rect, "color:a", 1.0, 0.35)
	tw.tween_property(_label, "modulate:a", 1.0, 0.35)
	await tw.finished
	get_tree().paused = false
	Engine.time_scale = 1.0
	await get_tree().process_frame
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneRouter: failed to open " + path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(_rect, "color:a", 0.0, 0.5)
	tw2.tween_property(_label, "modulate:a", 0.0, 0.3)
	await tw2.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
