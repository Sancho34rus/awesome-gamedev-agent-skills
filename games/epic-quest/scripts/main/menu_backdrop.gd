class_name MenuBackdrop
extends Node3D
## Small living diorama for the main menu and character creator: sky,
## meadow terrain, trees, a windmill, a campfire and slow camera drift.

const N := "res://assets/models/nature/"
const B := "res://assets/models/buildings/"

var camera: Camera3D
var hero_anchor: Node3D
var terrain := TerrainBuilder.new()
var orbit := true
var focus := Vector3(0, 1.1, 0)
var distance := 7.5
var height := 1.9
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/sky_dome.gdshader")
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.008
	nt.noise = fn
	sm.set_shader_parameter(&"noise_tex", nt)
	sm.set_shader_parameter(&"day_amount", 0.85)
	sm.set_shader_parameter(&"sunset_amount", 0.55)
	sm.set_shader_parameter(&"cloud_cover", 0.45)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = Settings.post_effects
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(1.0, 0.82, 0.62)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.6)
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-24, -50, 0)
	sun.shadow_enabled = Settings.shadows
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	# terrain
	terrain.size = 120.0
	terrain.chunks = 2
	terrain.cell = 2.0
	terrain.border_start = 200.0
	terrain.hill_amp = 4.0
	terrain.flats = [{"pos": Vector2.ZERO, "radius": 9.0, "height": 0.0, "blend": 14.0}]
	terrain.paths = [PackedVector2Array([Vector2(-3, 4), Vector2(-14, 26), Vector2(-30, 50)])]
	terrain.setup()
	terrain.bake()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/terrain.gdshader")
	mat.set_shader_parameter(&"noise_tex", nt)
	mat.set_shader_parameter(&"water_level", -100.0)
	TerrainBuilder.apply_detail(mat)
	for mi in terrain.build_meshes(mat):
		add_child(mi)
	# scenery
	for i in 22:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(14.0, 40.0)
		var p := Vector2(cos(a), sin(a)) * r
		if p.y > 4.0 and absf(p.x) < 12.0:
			continue   # keep the view towards the camera open
		_put(N + ["CommonTree_1", "CommonTree_2", "Pine_1", "Birch_2", "CommonTree_3"][i % 5] + ".gltf", p, _rng.randf_range(0.8, 1.2))
	for i in 10:
		var a2 := _rng.randf() * TAU
		_put(N + ["Rock_Medium_1", "Bush_Common_Flowers", "Bush_Large_Flowers"][i % 3] + ".gltf", Vector2(cos(a2), sin(a2)) * _rng.randf_range(6.0, 13.0), _rng.randf_range(0.7, 1.1))
	var grass := Vegetation.mesh_of(N + "Grass_Common_Short.gltf", 0.3)
	var flowers := Vegetation.mesh_of(N + "Flower_3_Group.gltf", 0.3)
	var gx: Array[Transform3D] = []
	var fx: Array[Transform3D] = []
	for i in 900:
		var p2 := Vector2(_rng.randf_range(-26, 26), _rng.randf_range(-26, 26))
		if p2.length() < 2.0:
			continue
		var xf := Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, 0)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3)), Vector3(p2.x, terrain.sample(p2.x, p2.y) - 0.05, p2.y))
		(fx if _rng.randf() < 0.12 else gx).append(xf)
	Vegetation.place(self, grass, gx, 60.0, false)
	Vegetation.place(self, flowers, fx, 60.0, false)
	var mill := _put(B + "building_windmill_red.gltf", Vector2(-16, -22), 7.0)
	if mill:
		var fan := mill.find_child("building_windmill_top_fan_red", true, false) as MeshInstance3D
		if fan:
			var s := Spinner.new()
			s.speed = 0.5
			var aabb := fan.mesh.get_aabb()
			s.pivot_offset = aabb.get_center()
			s.axis = Vector3.BACK if aabb.size.z < aabb.size.x else Vector3.RIGHT
			fan.add_child(s)
	_put(B + "tent.gltf", Vector2(5.5, -4.0), 5.0)
	_campfire(Vector3(3.2, terrain.sample(3.2, 1.0), 1.0))
	hero_anchor = Node3D.new()
	add_child(hero_anchor)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 300.0
	add_child(camera)
	camera.make_current()


func _put(path: String, p: Vector2, scale: float) -> Node3D:
	var n := ModelLibrary.instance(path)
	if n == null:
		return null
	add_child(n)
	n.scale = Vector3.ONE * scale
	n.position = Vector3(p.x, terrain.sample(p.x, p.y) - 0.1, p.y)
	n.rotation.y = _rng.randf() * TAU
	return n


func _campfire(pos: Vector3) -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = pos
	for i in 7:
		var a := TAU * i / 7.0
		var st := ModelLibrary.instance(N + "Pebble_Round_1.gltf")
		if st:
			holder.add_child(st)
			st.scale = Vector3.ONE * 1.6
			st.position = Vector3(cos(a) * 0.55, 0, sin(a) * 0.55)
	var fire := Vfx.emitter(holder, Color(1.0, 0.55, 0.15), 22, 0.3, 0.7, Vector3(0, 1.4, 0), Vector3(0.12, 0.05, 0.12))
	if fire:
		fire.gravity = Vector3(0, 0.6, 0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.light_energy = 1.8
	l.omni_range = 6.0
	l.position.y = 0.6
	holder.add_child(l)
	var fl := Flicker.new()
	fl.base_energy = 1.8
	l.add_child(fl)


func ground(x: float, z: float) -> float:
	return terrain.sample(x, z)


func _process(delta: float) -> void:
	_t += delta
	if camera == null:
		return
	var yaw := 0.35 + (sin(_t * 0.07) * 0.25 if orbit else 0.0)
	var target_pos := focus + Vector3(sin(yaw) * distance, height - focus.y + 0.6 * sin(_t * 0.11) * (1.0 if orbit else 0.2), cos(yaw) * distance)
	camera.position = camera.position.lerp(target_pos, minf(1.0, delta * 2.0)) if _t > 0.1 else target_pos
	if not camera.position.is_equal_approx(focus):
		camera.basis = Basis.looking_at(focus - camera.position, Vector3.UP)
