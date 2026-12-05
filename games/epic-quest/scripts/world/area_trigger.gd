class_name AreaTrigger
extends Node3D
## Named location. Entering it the first time "discovers" it (exploration
## quests, map), shows a banner and gives a little experience.

@export var area_id: StringName = &""
@export var area_name := ""
@export var radius := 14.0
@export var xp_reward := 25
@export var music: StringName = &""
@export var safe_zone := false
var _inside := false


func _ready() -> void:
	add_to_group(&"areas")


func _physics_process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	var inside := d < radius
	if inside and not _inside:
		_enter()
	_inside = inside


func _enter() -> void:
	if not GameState.discovered_areas.has(area_id):
		GameState.discovered_areas.append(area_id)
		EventBus.area_discovered.emit(area_id, area_name)
		GameState.add_xp(xp_reward)
		Audio.play(&"quest", 0.0, -4.0)
	EventBus.notify.emit("◆ " + area_name, Color(1.0, 0.92, 0.7))


func is_player_inside() -> bool:
	return _inside
