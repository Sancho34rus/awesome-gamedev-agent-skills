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


## Creature look: the flat imported colour becomes a procedural material
## (creature.gdshader) - fur for wolves, scales for dragons, glossy glowing
## gel for slimes, mottled hide for orcs, bone for skeletons - with the baked
## AO, rim light and per-monster tint. Shared between all monsters with the
## same source material, family, tint and glow.
const CREATURE_SHADER := "res://assets/shaders/creature.gdshader"
enum Kind { SKIN, FUR, SCALES, SLIME, METAL, GOLD, WOOD, LEATHER, BONE, EYE, HAIR, WET, CLOTH_TEX, BONE_TEX }


static func creature_material(src: StandardMaterial3D, tint := Color.WHITE, strength := 0.0, family := &"beast",
		glow := Color(1.0, 0.45, 0.1), glow_strength := 0.0) -> Material:
	var detail := creature_detail()
	var key := "%d|%s|%.2f|%s|%s|%.2f|%.2f" % [src.get_instance_id(), tint.to_html(), strength, family, glow.to_html(), glow_strength, detail]
	var cached: Material = _creature_mats.get(key)
	if cached:
		return cached
	var kind := creature_kind(src, family)
	var m := ShaderMaterial.new()
	m.shader = load(CREATURE_SHADER)
	var base := src.albedo_color
	if strength > 0.0 and src.albedo_texture == null:
		base = base.lerp(tint, strength)
	m.set_shader_parameter(&"kind", kind)
	m.set_shader_parameter(&"base_color", base)
	m.set_shader_parameter(&"accent_color", _accent(kind, base, family))
	m.set_shader_parameter(&"detail", detail)
	if src.albedo_texture:
		m.set_shader_parameter(&"use_tex", true)
		m.set_shader_parameter(&"albedo_tex", src.albedo_texture)
		m.set_shader_parameter(&"tex_tint", tint)
		m.set_shader_parameter(&"tex_tint_strength", strength)
	var is_glowing_part := kind == Kind.EYE or kind == Kind.SLIME
	if glow_strength > 0.0 and is_glowing_part:
		m.set_shader_parameter(&"glow_color", glow)
		m.set_shader_parameter(&"glow_strength", glow_strength)
	m.set_shader_parameter(&"rim_amount", 0.4 if kind == Kind.SLIME else 0.3)
	_creature_mats[key] = m
	return m


## Graphics "Низкое" keeps the flat look (cheaper on weak phones).
static func creature_detail() -> float:
	var st := Engine.get_main_loop() as SceneTree
	var settings: Node = st.root.get_node_or_null(^"Settings") if st else null
	if settings == null:
		return 1.0
	return 0.0 if int(settings.get(&"quality")) <= 0 else 1.0


## Material kind for one surface, from its imported name and the family.
static func creature_kind(src: StandardMaterial3D, family: StringName) -> int:
	var n := src.resource_name.to_lower()
	if src.albedo_texture:
		return Kind.BONE_TEX if family == &"skeleton" else Kind.CLOTH_TEX
	if n.contains("eye"):
		return Kind.EYE
	if n.contains("gold"):
		return Kind.GOLD
	if n.contains("metal"):
		return Kind.METAL
	if n.contains("wood"):
		return Kind.WOOD
	if n.contains("belt"):
		return Kind.LEATHER
	if n.contains("horn") or n.contains("mushroomking"):
		return Kind.BONE
	if n.contains("hair"):
		return Kind.HAIR
	if n.contains("mouth") or n.contains("tongue"):
		return Kind.WET
	match family:
		&"wolf":
			return Kind.FUR
		&"dragon":
			return Kind.SCALES
		&"slime":
			return Kind.SLIME
		&"skeleton":
			return Kind.BONE
	return Kind.SKIN


static func _accent(kind: int, base: Color, family: StringName) -> Color:
	match kind:
		Kind.FUR:
			return base.lightened(0.45)
		Kind.SCALES:
			return Color(0.95, 0.82, 0.55) if family == &"dragon" else base.lightened(0.4)
		Kind.SLIME:
			return base.lightened(0.55)
	return base.lightened(0.3)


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
