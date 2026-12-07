class_name Npc
extends CharacterBody3D
## Town character built from the hero rig (so villagers can wear any outfit).
## Shows a name plate and a quest marker, turns to face the player and opens
## the dialogue screen on interaction.

@export var npc_id: StringName = &""
@export var display_name := ""
@export var role := ""                       ## subtitle under the name
@export var class_look: StringName = &"knight"
@export var appearance: Dictionary = {}
@export var services: PackedStringArray = []   ## shop_potions, shop_gear, forge, stash
@export var greeting := ""
@export var idle_anim: StringName = &"Idle"

var interact_radius := 3.0
var model: HeroModel
var _marker: Label3D
var _name_label: Label3D
var _facing_target := 0.0
var _gesture_timer := 4.0


func _ready() -> void:
	add_to_group(&"interactable")
	add_to_group(&"npcs")
	collision_layer = 16
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	add_child(cs)
	# solid for the player too
	var blocker := StaticBody3D.new()
	blocker.collision_layer = 1
	var cs2 := CollisionShape3D.new()
	cs2.shape = cap
	cs2.position.y = 0.95
	blocker.add_child(cs2)
	add_child(blocker)
	model = HeroModel.new()
	add_child(model)
	model.scale = Vector3.ONE * 0.82
	model.build(appearance_full(), class_look, {})
	model.play_loop(idle_anim)
	_facing_target = model.rotation.y
	_name_label = Label3D.new()
	_name_label.text = display_name + ("\n" + role if role != "" else "")
	_name_label.font_size = 40
	_name_label.outline_size = 9
	_name_label.pixel_size = 0.005
	_name_label.modulate = Color(1.0, 0.95, 0.8)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position = Vector3(0, 2.35, 0)
	_name_label.visibility_range_end = 40.0
	add_child(_name_label)
	_marker = Label3D.new()
	_marker.font_size = 110
	_marker.outline_size = 18
	_marker.pixel_size = 0.006
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.position = Vector3(0, 3.05, 0)
	add_child(_marker)
	EventBus.quest_updated.connect(func(_q: StringName) -> void: _refresh_marker())
	EventBus.level_up.connect(func(_l: int) -> void: _refresh_marker())
	_refresh_marker()


func face_yaw(deg: float) -> void:
	if model:
		model.rotation.y = deg_to_rad(deg)
	_facing_target = deg_to_rad(deg)


func _refresh_marker() -> void:
	var m := Quests.npc_marker(npc_id)
	_marker.text = m
	_marker.modulate = Color(1.0, 0.85, 0.15) if m == "!" else Color(0.45, 1.0, 0.45)
	_marker.visible = m != ""


func _process(delta: float) -> void:
	if _marker.visible:
		_marker.position.y = 3.05 + sin(Time.get_ticks_msec() / 1000.0 * 3.0) * 0.08
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p and p.global_position.distance_to(global_position) < 7.0:
		var d := p.global_position - global_position
		_facing_target = atan2(d.x, d.z)
	model.rotation.y = lerp_angle(model.rotation.y, _facing_target, clampf(delta * 4.0, 0.0, 1.0))
	_gesture_timer -= delta
	if _gesture_timer <= 0.0:
		_gesture_timer = randf_range(6.0, 12.0)
		if not model.is_in_action():
			model.play_action([&"Interact", &"Cheer", &"Idle_B"][randi() % 3] if p and p.global_position.distance_to(global_position) < 7.0 else &"Idle_B", 1.0)
	if not model.is_in_action():
		model.play_loop(idle_anim)


func prompt_text() -> String:
	return "Говорить: " + display_name


func interact(_player: Node3D) -> void:
	Quests.talk_to(npc_id)
	model.play_action(&"Interact", 1.2)
	Audio.play(&"ui_open", 0.05, -4.0)
	EventBus.open_ui.emit(&"dialogue", self)


func appearance_full() -> Dictionary:
	var look := GameState.default_appearance()
	look.merge(HeroModel.npc_flavor(appearance, hash(String(npc_id) + display_name)), true)
	look.merge(appearance, true)
	if not appearance.has("lisa"):
		look["lisa"] = false      # Lisa is the player's heroine, not a town extra
	return look


func refresh_marker() -> void:
	_refresh_marker()


func play_happy() -> void:
	if model:
		model.play_action(&"Cheer", 1.0)
