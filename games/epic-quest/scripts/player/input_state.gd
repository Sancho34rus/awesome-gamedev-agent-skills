class_name InputState
extends RefCounted
## Bridges touch controls (virtual joystick, camera drag area) and the
## keyboard/mouse so the player code reads a single source of input.

static var joy := Vector2.ZERO          ## virtual joystick, -1..1
static var look := Vector2.ZERO         ## accumulated camera drag in pixels (consumed each frame)
static var ui_blocking := false         ## a full-screen menu is open: ignore gameplay input
## Touch controls are shown. On touch screens every tap is also emulated as a
## left mouse click, so the mouse buttons bound to attack/heavy attack are
## taken off while touch mode is on: otherwise steering with the joystick or
## dragging the camera would swing the weapon at thin air.
static var touch_mode := false:
	set(v):
		touch_mode = v
		_apply_mouse_binds()

## PC mouse controls like Lineage 2 (left click walks / attacks / talks, right
## button turns the camera): the mouse buttons are not attack buttons then.
static var click_mode := false:
	set(v):
		click_mode = v
		_apply_mouse_binds()

const MOUSE_ACTIONS: Array[StringName] = [&"attack", &"heavy_attack"]
static var _mouse_events: Dictionary = {}   # action -> Array[InputEvent] taken off


static func move_vector() -> Vector2:
	if ui_blocking:
		return Vector2.ZERO
	var v := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if joy.length() > 0.08:
		v = joy
	return v.limit_length(1.0)


static func consume_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l


static func action_pressed(action: StringName) -> bool:
	return not ui_blocking and Input.is_action_just_pressed(action)


static func action_held(action: StringName) -> bool:
	return not ui_blocking and Input.is_action_pressed(action)


## Mouse-driven controls are active right now (not on a touch screen).
static func clicking() -> bool:
	return click_mode and not touch_mode


## Mouse mode for gameplay: captured for the action controls, a free visible
## cursor for touch screens and the Lineage-2 style mouse controls.
static func game_mouse_mode() -> Input.MouseMode:
	if touch_mode or click_mode or OS.has_feature("mobile"):
		return Input.MOUSE_MODE_VISIBLE
	return Input.MOUSE_MODE_CAPTURED


static func _apply_mouse_binds() -> void:
	for a in MOUSE_ACTIONS:
		if not InputMap.has_action(a):
			continue
		if touch_mode or click_mode:
			var taken: Array = _mouse_events.get(a, [])
			for e in InputMap.action_get_events(a):
				if e is InputEventMouseButton:
					taken.append(e)
					InputMap.action_erase_event(a, e)
			_mouse_events[a] = taken
			if Input.is_action_pressed(a):
				Input.action_release(a)
		else:
			for e: InputEvent in _mouse_events.get(a, []):
				if not InputMap.action_has_event(a, e):
					InputMap.action_add_event(a, e)
			_mouse_events.erase(a)
