class_name InputState
extends RefCounted
## Bridges touch controls (virtual joystick, camera drag area) and the
## keyboard/mouse so the player code reads a single source of input.

static var joy := Vector2.ZERO          ## virtual joystick, -1..1
static var look := Vector2.ZERO         ## accumulated camera drag in pixels (consumed each frame)
static var ui_blocking := false         ## a full-screen menu is open: ignore gameplay input
static var touch_mode := false          ## touch controls are shown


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
