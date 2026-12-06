class_name AreaTrigger
extends Node3D
## Named location. Entering it the first time "discovers" it (exploration
## quests, map), shows a banner and gives a little experience.

@export var area_id: StringName = &""
@export var area_name := ""
## Monster levels of the zone (shown on entering and on the map), 0 = none.
@export var levels := Vector2i.ZERO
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
		EventBus.area_discovered.emit(area_id, area_name + level_text())
		GameState.add_xp(xp_reward)
		Audio.play(&"quest", 0.0, -4.0)
	EventBus.notify.emit("◆ " + area_name + level_text(), Color(1.0, 0.92, 0.7))


func level_text() -> String:
	if levels.x <= 0:
		return ""
	return "  ·  ур. %d" % levels.x if levels.x == levels.y else "  ·  ур. %d–%d" % [levels.x, levels.y]


func is_player_inside() -> bool:
	return _inside
