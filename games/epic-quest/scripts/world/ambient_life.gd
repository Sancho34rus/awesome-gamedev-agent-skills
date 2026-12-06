class_name AmbientLife
extends Node3D
## Butterflies, fireflies and floating light motes that live around the hero
## (update 1.7). The emitters follow the hero while the particles stay in the
## world, so creatures drift past naturally. Amounts follow the particle
## setting; everything is off on the lowest preset.

const SHADER := preload("res://assets/shaders/ambient_life.gdshader")

var target: Node3D
var _emitters: Array[CPUParticles3D] = []
var _cfg: Dictionary = {}


## cfg keys: butterflies (count), butterfly_colors (Array[Color]),
## fireflies (count), firefly_color, motes (count), mote_color.
func setup(follow: Node3D, cfg: Dictionary) -> void:
	name = "AmbientLife"
	target = follow
	_cfg = cfg
	_build()
	Settings.changed.connect(_rebuild)


func _rebuild() -> void:
	for e in _emitters:
		e.queue_free()
	_emitters.clear()
	_build()


func emitter_count() -> int:
	return _emitters.size()


func _build() -> void:
	if Settings.quality < 1:
		return
	var dens := clampf(Settings.particle_density, 0.3, 1.5)
	var nb := int(float(_cfg.get("butterflies", 0)) * dens)
	if nb > 0:
		var cols: Array = _cfg.get("butterfly_colors", [Color(1.0, 0.85, 0.3), Color(0.55, 0.75, 1.0), Color(1.0, 0.5, 0.7), Color(1, 1, 1)])
		_emitters.append(_make(0, nb, cols, 0.32, 9.0, Vector3(16, 1.2, 16), 1.1, 0.35))
	var nf := int(float(_cfg.get("fireflies", 0)) * dens)
	if nf > 0:
		var fc: Color = _cfg.get("firefly_color", Color(0.75, 1.0, 0.4))
		_emitters.append(_make(1, nf, [fc, fc.lightened(0.3)], 0.14, 7.0, Vector3(18, 1.6, 18), 1.5, 0.25))
	var nm := int(float(_cfg.get("motes", 0)) * dens)
	if nm > 0:
		var mc: Color = _cfg.get("mote_color", Color(1.0, 0.95, 0.8))
		_emitters.append(_make(1, nm, [mc, mc.lightened(0.2)], 0.06, 9.0, Vector3(14, 2.5, 14), 2.2, 0.12))


func _make(mode: int, amount: int, colors: Array, size: float, life: float, box: Vector3, height: float, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(2, amount)
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.position = Vector3(0, height, 0)
	p.direction = Vector3(1, 0.1, 0)
	p.spread = 180.0
	p.flatness = 0.8
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed * 1.5
	p.gravity = Vector3.ZERO
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.tangential_accel_min = -0.3
	p.tangential_accel_max = 0.3
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.12, 0.85, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = grad
	var init := Gradient.new()
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in colors.size():
		offs.append(float(i) / maxf(1.0, colors.size() - 1.0))
		cs.append(colors[i])
	init.offsets = offs
	init.colors = cs
	p.color_initial_ramp = init
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"mode", mode)
	var mesh: Mesh
	if mode == 0:
		mesh = _wings(size)
	else:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * size
		mesh = q
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = mat
	else:
		mesh.surface_set_material(0, mat)
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.custom_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
	add_child(p)
	return p


## Two wing quads hinged on the body axis (x = 0), lying flat.
static func _wings(size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	for side: float in [-1.0, 1.0]:
		var x0 := 0.0
		var x1 := side * h
		var u0 := 0.5
		var u1 := 0.5 + side * 0.5
		var quad := [[Vector3(x0, 0, -h * 0.8), Vector2(u0, 0)], [Vector3(x1, 0, -h * 0.8), Vector2(u1, 0)], [Vector3(x1, 0, h * 0.8), Vector2(u1, 1)],
			[Vector3(x0, 0, -h * 0.8), Vector2(u0, 0)], [Vector3(x1, 0, h * 0.8), Vector2(u1, 1)], [Vector3(x0, 0, h * 0.8), Vector2(u0, 1)]]
		for v: Array in quad:
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


func _process(_delta: float) -> void:
	if is_instance_valid(target):
		global_position = target.global_position
