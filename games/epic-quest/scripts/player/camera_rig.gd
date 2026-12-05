class_name CameraRig
extends Node3D
## Third-person orbit camera: mouse look (captured cursor on PC), touch drag
## on mobile, zoom, collision via SpringArm3D and trauma-based shake.

@export var distance := 7.5
@export var min_distance := 3.5
@export var max_distance := 12.0
@export var pitch_min := -65.0
@export var pitch_max := 15.0
@export var height := 1.7

var target: Node3D
var yaw := 0.0
var pitch := -22.0
var camera: Camera3D
var arm: SpringArm3D
var _trauma := 0.0
var _shake_t := 0.0
var _zoom_target := 7.5
var _freed_by_rig := false
## Lineage-2 style controls: the right mouse button is held to turn the camera.
## The cursor is hidden only while turning and comes back where it was.
var rotating := false
var _rotate_from := Vector2.ZERO


func _ready() -> void:
	top_level = true
	arm = SpringArm3D.new()
	arm.collision_mask = 1
	arm.margin = 0.3
	arm.spring_length = distance
	add_child(arm)
	var shape := SphereShape3D.new()
	shape.radius = 0.25
	arm.shape = shape
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 600.0
	camera.near = 0.08
	arm.add_child(camera)
	camera.current = true
	_zoom_target = distance
	if not Settings.is_mobile():
		Input.mouse_mode = InputState.game_mouse_mode()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func snap_behind(y: float) -> void:
	yaw = y
	if target:
		global_position = target.global_position + Vector3.UP * height


func add_trauma(amount: float) -> void:
	if not Settings.camera_shake:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if InputState.ui_blocking:
		return
	var sens := Settings.camera_sensitivity
	var inv := -1.0 if Settings.invert_y else 1.0
	if event is InputEventMouseMotion and (rotating or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not InputState.clicking())):
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.18 * sens
		pitch = clampf(pitch - mm.relative.y * 0.14 * sens * inv, pitch_min, pitch_max)
	elif event is InputEventMouseButton and InputState.clicking() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			start_rotate((event as InputEventMouseButton).position)
		else:
			stop_rotate()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_target = clampf(_zoom_target - 0.8, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_target = clampf(_zoom_target + 0.8, min_distance, max_distance)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Settings.is_mobile() and not InputState.touch_mode and not InputState.click_mode:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func start_rotate(at: Vector2) -> void:
	rotating = true
	_rotate_from = at
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func stop_rotate() -> void:
	if not rotating:
		return
	rotating = false
	Input.mouse_mode = InputState.game_mouse_mode()
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and DisplayServer.get_name() != "headless":
		get_viewport().warp_mouse(_rotate_from)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	# free the cursor while Alt is held or a menu is open (PC)
	if InputState.clicking():
		if rotating and (InputState.ui_blocking or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
			stop_rotate()
		elif not rotating and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # switched controls in the settings
		_freed_by_rig = false
	elif not Settings.is_mobile() and not InputState.touch_mode:
		var want_free := InputState.ui_blocking or Input.is_key_pressed(KEY_ALT)
		if want_free and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_freed_by_rig = true
		elif not want_free and _freed_by_rig:
			_freed_by_rig = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var look := InputState.consume_look()
	if look != Vector2.ZERO:
		var inv := -1.0 if Settings.invert_y else 1.0
		yaw -= look.x * 0.25 * Settings.camera_sensitivity
		pitch = clampf(pitch - look.y * 0.2 * Settings.camera_sensitivity * inv, pitch_min, pitch_max)
	# gamepad right stick
	var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.2:
		yaw -= rs.x * 140.0 * delta * Settings.camera_sensitivity
		pitch = clampf(pitch - rs.y * 90.0 * delta, pitch_min, pitch_max)
	var goal := target.global_position + Vector3.UP * height
	global_position = global_position.lerp(goal, clampf(delta * 12.0, 0.0, 1.0))
	distance = lerpf(distance, _zoom_target, clampf(delta * 8.0, 0.0, 1.0))
	arm.spring_length = distance
	rotation_degrees = Vector3(pitch, yaw, 0)
	# shake
	_trauma = maxf(_trauma - delta * 1.6, 0.0)
	_shake_t += delta * 40.0
	var s := _trauma * _trauma
	camera.h_offset = sin(_shake_t * 1.3) * 0.25 * s
	camera.v_offset = cos(_shake_t * 1.7) * 0.25 * s
	camera.rotation.z = sin(_shake_t * 0.9) * 0.03 * s


## Horizontal camera basis used to make movement camera-relative.
func flat_forward() -> Vector3:
	return Vector3(-sin(deg_to_rad(yaw)), 0, -cos(deg_to_rad(yaw)))


func flat_right() -> Vector3:
	return Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
