class_name Vegetation
extends RefCounted
## Instanced scattering of nature models. Instances are grouped into spatial
## chunks of MultiMeshInstance3D so distant chunks are culled
## (visibility ranges), which keeps draw calls low on mobile.
## Alpha-cut leaf materials get the wind-animated foliage shader.

const FOLIAGE_SHADER := preload("res://assets/shaders/foliage.gdshader")
const CHUNK := 40.0

static var _mesh_cache: Dictionary = {}


## Mesh of the first MeshInstance3D in a model, with foliage materials applied.
static func mesh_of(path: String, wind := 0.12) -> Mesh:
	var key := path + str(wind)
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var tpl := ModelLibrary.template(path)
	if tpl == null:
		_mesh_cache[key] = null
		return null
	var list := ModelLibrary.meshes(tpl)
	if list.is_empty():
		_mesh_cache[key] = null
		return null
	var src := list[0].mesh
	var m := src.duplicate() as Mesh
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s) as StandardMaterial3D
		if mat == null:
			continue
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			var sm := ShaderMaterial.new()
			sm.shader = FOLIAGE_SHADER
			sm.set_shader_parameter(&"albedo_tex", mat.albedo_texture)
			sm.set_shader_parameter(&"tint", mat.albedo_color)
			sm.set_shader_parameter(&"wind_strength", wind)
			sm.set_shader_parameter(&"alpha_cut", 0.4)
			m.surface_set_material(s, sm)
	_mesh_cache[key] = m
	return m


## Creates chunked MultiMeshInstance3D nodes under `parent` for the given transforms.
static func place(parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], view_range: float, shadows := true) -> void:
	if mesh == null or transforms.is_empty():
		return
	var buckets: Dictionary = {}
	for xf in transforms:
		var key := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
		if not buckets.has(key):
			buckets[key] = [] as Array[Transform3D]
		(buckets[key] as Array[Transform3D]).append(xf)
	for key: Vector2i in buckets:
		var list: Array[Transform3D] = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows and Settings.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = view_range * Settings.view_distance
		mmi.visibility_range_end_margin = 8.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if Settings.quality >= 2 else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mmi)
		# keep the chunk origin meaningful for visibility range checks
		var center := Vector3((key.x + 0.5) * CHUNK, list[0].origin.y, (key.y + 0.5) * CHUNK)
		mmi.position = center
		for i in list.size():
			var xf := list[i]
			xf.origin -= center
			mm.set_instance_transform(i, xf)


## Static obstacle collider (tree trunks, rocks).
static func add_cylinder_collider(parent: Node3D, pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position.y = height * 0.5
	body.add_child(cs)
	parent.add_child(body)
	body.global_position = pos
