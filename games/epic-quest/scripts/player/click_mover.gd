class_name ClickMover
extends Node3D
## PC mouse controls in the style of Lineage 2 (Settings → Управление):
##   left click on the ground   — the hero walks there (a marker shows the spot);
##   left click on a monster    — target it, walk up and keep attacking it;
##   left click on an NPC, loot, chest, waystone… — walk up and use it;
##   hold the right button      — turn the camera (CameraRig).
## The cursor stays free; it turns into a hand over things that can be clicked.
## Keyboard movement or a dodge cancels the current order.

enum Order { NONE, MOVE, ATTACK, INTERACT }

const PICK_SLACK := 1.25        ## click tolerance around a target's screen outline
const MIN_PICK_PX := 26.0
const ARRIVE := 0.45
const STUCK_TIME := 1.1

var player: Player
var order: Order = Order.NONE
var dest := Vector3.ZERO
var target: Node3D
var move_dir := Vector3.ZERO     ## world-space wish direction (read by Player)
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _marker: MeshInstance3D
var _marker_t := 0.0
var _hover: Node3D
var _cursor_hand := false
var _hover_t := 0.0


func _ready() -> void:
	player = get_parent() as Player
	top_level = true
	_marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.32
	tm.outer_radius = 0.46
	tm.rings = 24
	tm.ring_segments = 6
	_marker.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.45, 1.0, 0.55, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 1.0, 0.45)
	_marker.material_override = mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.scale = Vector3(1, 0.25, 1)
	_marker.visible = false
	add_child(_marker)


func _exit_tree() -> void:
	if _cursor_hand:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func active() -> bool:
	return InputState.clicking() and not InputState.ui_blocking


func cancel() -> void:
	order = Order.NONE
	target = null
	move_dir = Vector3.ZERO
	_marker.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not active() or player == null or player.is_dead():
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	click_at(mb.position)
	get_viewport().set_input_as_handled()


## Handles a left click at a viewport position. Returns what was ordered.
func click_at(screen: Vector2) -> Order:
	var picked := pick(screen)
	if picked and picked.is_in_group(&"enemies"):
		order_attack(picked)
	elif picked:
		order_interact(picked)
	else:
		var p: Variant = ground_point(screen)
		if p == null:
			return Order.NONE
		order_move(p as Vector3)
	return order


func order_move(p: Vector3) -> void:
	order = Order.MOVE
	target = null
	dest = p
	_reset_stuck()
	_marker.global_position = p + Vector3.UP * 0.06
	_marker.visible = true
	_marker_t = 0.0
	if GameState.auto_hunt:
		player.auto_hunt.anchor = p   # auto-hunt keeps hunting around the new spot


func order_attack(e: Node3D) -> void:
	order = Order.ATTACK
	target = e
	_marker.visible = false
	_reset_stuck()
	player.combat.set_target(e)
	if GameState.auto_hunt:
		player.auto_hunt.foe = e


func order_interact(n: Node3D) -> void:
	order = Order.INTERACT
	target = n
	_marker.visible = false
	_reset_stuck()


func _reset_stuck() -> void:
	_stuck = 0.0
	_last_pos = player.global_position


# ------------------------------------------------------------------ picking
## The enemy / NPC / loot / object under the cursor, or null.
func pick(screen: Vector2) -> Node3D:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var best: Node3D = null
	var best_score := INF
	var focal := get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	for group: StringName in [&"enemies", &"interactable"]:
		for n in get_tree().get_nodes_in_group(group):
			var node := n as Node3D
			if node == null or not node.is_visible_in_tree() or node == player:
				continue
			if group == &"enemies":
				if node.has_method("is_dead") and node.call("is_dead"):
					continue
			elif node.has_method("can_interact") and not node.call("can_interact"):
				continue
			var shape := _pick_shape(node, group)   # x: radius, y: height
			var base := node.global_position
			var top := base + Vector3.UP * shape.y
			if cam.is_position_behind(base) and cam.is_position_behind(top):
				continue
			var depth := cam.global_position.distance_to(base + Vector3.UP * shape.y * 0.5)
			if depth > 70.0:
				continue
			var a := cam.unproject_position(base)
			var b := cam.unproject_position(top)
			var r_px := maxf(MIN_PICK_PX, shape.x * focal / maxf(depth, 0.5))
			var d := Geometry2D.get_closest_point_to_segment(screen, a, b).distance_to(screen)
			var score := d / (r_px * PICK_SLACK)
			if score > 1.0:
				continue
			if group == &"enemies":
				score -= 0.15   # a monster in front of a loot bag wins the click
			if score < best_score:
				best_score = score
				best = node
	return best


func _pick_shape(node: Node3D, group: StringName) -> Vector2:
	if group == &"enemies":
		var r := float(node.get("ring_radius")) if node.get("ring_radius") != null else 0.8
		var dat: Variant = node.get("data")
		var h := 1.6
		if dat is MonsterData:
			h = (dat as MonsterData).health_bar_height
		return Vector2(maxf(0.5, r * 0.75), h)
	if node is LootDrop:
		return Vector2(0.55, 0.9)
	if node is Npc:
		return Vector2(0.6, 1.9)
	return Vector2(0.8, 1.6)


## World point on the ground under the cursor (null when the sky is clicked).
func ground_point(screen: Vector2) -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var from := cam.project_ray_origin(screen)
	var to := from + cam.project_ray_normal(screen) * 250.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	return hit["position"]


# ------------------------------------------------------------------ orders
func _process(delta: float) -> void:
	if player == null:
		return
	if _marker.visible:
		_marker_t += delta
		_marker.rotation.y += delta * 2.0
		var pulse := 1.0 + sin(_marker_t * 8.0) * 0.08
		_marker.scale = Vector3(pulse, 0.25, pulse)
	_hover_t -= delta
	if _hover_t <= 0.0:
		_hover_t = 0.08
		_update_cursor()
	move_dir = Vector3.ZERO
	if order == Order.NONE:
		return
	if not InputState.clicking() or player.is_dead():
		cancel()
		return
	if player.state != Player.State.NORMAL or player.status.is_disabled():
		return   # an open window does not cancel the order: the hero keeps hitting
	if InputState.move_vector().length() > 0.15:
		cancel()   # the keyboard takes over
		return
	match order:
		Order.MOVE:
			_do_move(delta)
		Order.ATTACK:
			_do_attack(delta)
		Order.INTERACT:
			_do_interact(delta)


func _flat_to(p: Vector3) -> Vector3:
	var to := p - player.global_position
	to.y = 0.0
	return to


func _do_move(delta: float) -> void:
	var to := _flat_to(dest)
	if to.length() < ARRIVE:
		cancel()
		return
	move_dir = to.normalized()
	if _track_stuck(delta):
		cancel()


func _do_attack(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree() \
			or (target.has_method("is_dead") and target.call("is_dead")):
		cancel()
		return
	var combat := player.combat
	if combat.target != target:
		combat.set_target(target)
	var to := _flat_to(target.global_position)
	if to.length() > player.auto_hunt.attack_range(target):
		move_dir = to.normalized()
		if _track_stuck(delta):
			cancel()
		return
	_reset_stuck()
	player.face_now(to)
	if not combat.is_attacking():
		combat.basic_attack()


func _do_interact(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree() \
			or (target.has_method("can_interact") and not target.call("can_interact")):
		cancel()
		return
	var r := float(target.get("interact_radius")) if target.get("interact_radius") != null else 2.5
	var to := _flat_to(target.global_position)
	if to.length() <= maxf(0.8, r * 0.8):
		var t := target
		cancel()
		player.face_now(to)
		t.call("interact", player)
		return
	move_dir = to.normalized()
	if _track_stuck(delta):
		cancel()


## True when the hero has not been getting anywhere for a while (a wall, a fence).
func _track_stuck(delta: float) -> bool:
	var moved := Vector2(player.global_position.x - _last_pos.x, player.global_position.z - _last_pos.z).length()
	if moved > 0.6:
		_reset_stuck()
		return false
	_stuck += delta
	if _stuck > STUCK_TIME:
		EventBus.notify.emit("Не пройти", Color(1, 0.75, 0.5))
		return true
	return false


func _update_cursor() -> void:
	if not active() or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		_set_hand(false)
		return
	_hover = pick(get_viewport().get_mouse_position())
	_set_hand(_hover != null)


func _set_hand(on: bool) -> void:
	if on == _cursor_hand:
		return
	_cursor_hand = on
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)


## The thing under the cursor right now (for tests and the HUD).
func hovered() -> Node3D:
	return _hover
