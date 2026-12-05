class_name TrapZone
extends Node3D
## Hunter's snare: waits on the ground and snaps shut on the first enemy.

var skill: SkillData
var caster: Node3D
var _life := 0.0
var _jaws: Array[MeshInstance3D] = []


func _ready() -> void:
	var metal := MeshKit.material(Color(0.55, 0.55, 0.6), 0.9, 0.35)
	var base := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.45
	t.outer_radius = 0.55
	base.mesh = t
	base.material_override = metal
	add_child(base)
	for side in [-1.0, 1.0]:
		var jaw := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.0, 0.05, 0.08)
		jaw.mesh = b
		jaw.material_override = metal
		jaw.position = Vector3(0, 0.05, side * 0.45)
		add_child(jaw)
		_jaws.append(jaw)
	Vfx.ring(global_position, skill.color if skill else Color.WHITE, 1.2, 0.4)


func _physics_process(delta: float) -> void:
	_life += delta
	if skill == null or _life > skill.duration:
		queue_free()
		return
	for e in CombatMath.overlap_sphere(get_world_3d(), global_position, skill.radius, 4):
		if e.has_method("take_damage") and not (e.has_method("is_dead") and e.call("is_dead")):
			_snap(e)
			return


func _snap(e: Node3D) -> void:
	set_physics_process(false)
	Audio.play_at(&"trap", global_position)
	for j in _jaws:
		var tw := j.create_tween()
		tw.tween_property(j, "position:z", 0.0, 0.08)
		tw.parallel().tween_property(j, "rotation:x", deg_to_rad(80.0) * signf(j.position.z), 0.08)
	var hits: Array[Node3D] = [e]
	for other in CombatMath.overlap_sphere(get_world_3d(), global_position, skill.radius, 4):
		if other != e:
			hits.append(other)
	for h in hits:
		if h.has_method("take_damage"):
			var info := CombatMath.player_hit(skill, GameState.get_stats(), caster if is_instance_valid(caster) else null)
			h.call("take_damage", info)
	Vfx.burst(global_position + Vector3.UP * 0.3, Color(0.9, 0.9, 0.8), 14, 4.0, 0.2, 0.4)
	var tw2 := create_tween()
	tw2.tween_interval(1.0)
	tw2.tween_callback(queue_free)
