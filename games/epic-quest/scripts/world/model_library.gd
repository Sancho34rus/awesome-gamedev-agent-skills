class_name ModelLibrary
extends RefCounted
## Shared caches: imported scenes, template instances to copy parts from,
## and the KayKit animation library used by heroes and skeleton enemies.

const RIG_ANIM_SOURCE := "res://assets/models/characters/Skeleton_Minion.glb"
const LOOPING := ["Idle", "Idle_B", "Idle_Combat", "2H_Melee_Idle", "Running_A", "Running_B", "Running_C",
	"Running_Strafe_Left", "Running_Strafe_Right", "Walking_A", "Walking_B", "Walking_C", "Walking_Backwards",
	"Walking_D_Skeletons", "Blocking", "Spellcasting", "Jump_Idle", "Lie_Idle", "Sit_Chair_Idle", "Sit_Floor_Idle",
	"Unarmed_Idle", "1H_Ranged_Aiming", "2H_Ranged_Aiming", "2H_Melee_Attack_Spinning", "1H_Ranged_Shooting",
	"2H_Ranged_Shooting", "Walk", "Run", "Flying_Idle", "Fast_Flying", "Dance", "Jump_Idle", "Walking"]

static var _scenes: Dictionary = {}
static var _templates: Dictionary = {}
static var _creature_mats: Dictionary = {}
static var _rig_lib: AnimationLibrary


static func scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
		if _scenes[path] == null:
			push_warning("ModelLibrary: missing " + path)
	return _scenes[path]


static func instance(path: String) -> Node3D:
	var ps := scene(path)
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	return n


## Template instance kept out of the tree — parts are duplicated from it.
static func template(path: String) -> Node3D:
	if not _templates.has(path) or not is_instance_valid(_templates[path]):
		_templates[path] = instance(path)
	return _templates[path]


## Frees the template nodes and drops every cached resource. Called on quit:
## nodes held in static variables are never freed automatically.
static func clear() -> void:
	for t in _templates.values():
		if t is Node and is_instance_valid(t):
			(t as Node).free()
	_templates.clear()
	_scenes.clear()
	_creature_mats.clear()
	_rig_lib = null


## Creature look: the imported flat material gets a soft rim light, gentle
## specular and a touch of back-lit translucency, tinted per monster type.
## Shared between all monsters with the same source material and tint.
static func creature_material(src: StandardMaterial3D, tint := Color.WHITE, strength := 0.0) -> StandardMaterial3D:
	var key := "%d|%s|%.2f" % [src.get_instance_id(), tint.to_html(), strength]
	var m: StandardMaterial3D = _creature_mats.get(key)
	if m:
		return m
	m = src.duplicate() as StandardMaterial3D
	if strength > 0.0:
		m.albedo_color = src.albedo_color.lerp(tint, strength)
	m.roughness = clampf(src.roughness, 0.45, 0.8)
	m.metallic_specular = 0.45
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.55
	m.backlight_enabled = true
	m.backlight = m.albedo_color.darkened(0.55)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_creature_mats[key] = m
	return m


static func rig_library() -> AnimationLibrary:
	if _rig_lib:
		return _rig_lib
	var src := instance(RIG_ANIM_SOURCE)
	if src == null:
		_rig_lib = AnimationLibrary.new()
		return _rig_lib
	var ap := find_anim_player(src)
	if ap and ap.has_animation_library(&""):
		_rig_lib = ap.get_animation_library(&"")
	else:
		_rig_lib = AnimationLibrary.new()
	set_loops(_rig_lib)
	src.free()
	return _rig_lib


static func set_loops(lib: AnimationLibrary) -> void:
	for anim_name in lib.get_animation_list():
		var a := lib.get_animation(anim_name)
		if LOOPING.has(String(anim_name)):
			a.loop_mode = Animation.LOOP_LINEAR
		else:
			a.loop_mode = Animation.LOOP_NONE


static func find_anim_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for c in root.get_children():
		var r := find_anim_player(c)
		if r:
			return r
	return null


static func find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root
	for c in root.get_children():
		var r := find_skeleton(c)
		if r:
			return r
	return null


static func meshes(root: Node, out: Array[MeshInstance3D] = []) -> Array[MeshInstance3D]:
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		meshes(c, out)
	return out


## Axis-aligned bounds of all meshes, in the space of `root`.
static func bounds(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mi in meshes(root):
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != root:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var box := xf * mi.mesh.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result
