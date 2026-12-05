class_name TouchJoystick
extends Control
## Floating virtual stick: appears where the thumb lands inside its zone.
## Multi-touch safe (tracks its own finger index). Writes InputState.joy.

const RADIUS := 95.0
var _index := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _rest := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rest = Vector2(size.x * 0.42, size.y * 0.62)
	resized.connect(func() -> void: _rest = Vector2(size.x * 0.42, size.y * 0.62); queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _index == -1:
			_index = t.index
			_origin = t.position
			_knob = Vector2.ZERO
			accept_event()
		elif not t.pressed and t.index == _index:
			_release()
			accept_event()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _index:
			_knob = (d.position - _origin).limit_length(RADIUS)
			InputState.joy = _knob / RADIUS
			queue_redraw()
			accept_event()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_index = 99
				_origin = mb.position
			else:
				_release()
	elif event is InputEventMouseMotion and _index == 99 and event.device != InputEvent.DEVICE_ID_EMULATION:
		_knob = ((event as InputEventMouseMotion).position - _origin).limit_length(RADIUS)
		InputState.joy = _knob / RADIUS
		queue_redraw()


func _release() -> void:
	_index = -1
	_knob = Vector2.ZERO
	InputState.joy = Vector2.ZERO
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release()


func _draw() -> void:
	var c := _origin if _index != -1 else _rest
	draw_circle(c, RADIUS + 12, Color(0, 0, 0, 0.28))
	draw_arc(c, RADIUS + 12, 0, TAU, 48, Color(1, 0.85, 0.5, 0.55), 3.0, true)
	for i in 4:
		var a := TAU * i / 4.0
		var p := c + Vector2(cos(a), sin(a)) * (RADIUS - 6)
		draw_colored_polygon(PackedVector2Array([p + Vector2(cos(a), sin(a)) * 10, p + Vector2(cos(a + 1.6), sin(a + 1.6)) * 8, p + Vector2(cos(a - 1.6), sin(a - 1.6)) * 8]), Color(1, 0.9, 0.6, 0.5))
	draw_circle(c + _knob, 46, Color(0.12, 0.1, 0.09, 0.85))
	draw_arc(c + _knob, 46, 0, TAU, 40, Color(1, 0.82, 0.45, 0.95), 4.0, true)
	draw_circle(c + _knob, 20, Color(1, 0.85, 0.5, 0.35))
