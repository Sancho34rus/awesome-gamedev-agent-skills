class_name WorldBase
extends Node3D
## Shared region setup: sky, sun, post-processing tuned by quality settings,
## terrain + water, model placement helpers with collisions, lamps,
## rotating parts, the player and the game UI. Regions extend this and
## describe their layout in `_build_layout()`.

const SKY_SHADER := preload("res://assets/shaders/sky_dome.gdshader")
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")

@export var region_id: StringName = &"emerald_meadows"
@export var music: StringName = &"music_meadow"

var terrain := TerrainBuilder.new()
var env: Environment
var sun: DirectionalLight3D
var player: Player
var ui: Node
var spawn_point := Vector3.ZERO
var spawn_yaw := 0.0
var rng := RandomNumberGenerator.new()
var props_root: Node3D
var nature_root: Node3D
var collision_root: StaticBody3D
var _lights_budget := 10
var map_pois: Array[Dictionary] = []   ## {pos: Vector2, name: String, kind: StringName}
var _map_tex: ImageTexture
var _bounds_cache: Dictionary = {}
var terrain_colors: Dictionary = {}    ## terrain shader colour overrides (grass_a, path_col, …)
var has_water := false                 ## water plane even without a river (pools, marshes)
var map_tint := Color.WHITE            ## multiplies the painted map colours
var map_colors: Dictionary = {}        ## painted map overrides: low, high, flower, path, rock, sand, water, deep
var water_colors: Dictionary = {}      ## water shader overrides (deep_color, shallow_color, foam_color, …)
var grass_amount := 0.0                ## living grass density of the region (0 = none)
var grass: GrassField
var life_cfg: Dictionary = {}          ## butterflies / fireflies / motes (see AmbientLife)
var life: AmbientLife
var _vignette: CanvasLayer
var rifts_enabled := false             ## 2.0 «Разлом бездны» world events (outdoor regions)
var rift: RiftEvent


func _ready() -> void:
	rng.seed = 20261204
	GameState.current_region = region_id
	props_root = Node3D.new()
	props_root.name = "Props"
	add_child(props_root)
	nature_root = Node3D.new()
	nature_root.name = "Nature"
	add_child(nature_root)
	collision_root = StaticBody3D.new()
	collision_root.name = "StaticCollision"
	collision_root.collision_layer = 1
	collision_root.collision_mask = 0
	add_child(collision_root)
	_lights_budget = [0, 4, 10, 16][clampi(Settings.quality, 0, 3)]
	_build_environment()
	_configure_terrain()
	_tune_environment()
	terrain.setup()
	terrain.bake()
	_build_terrain()
	_build_layout()
	_build_waystones()
	_spawn_player()
	if rifts_enabled:
		rift = RiftEvent.new()
		rift.name = "RiftEvent"
		add_child(rift)
	_build_grass()
	_build_vignette()
	_build_ui()
	Settings.changed.connect(_on_settings_changed)
	Audio.play_music(music, 2.0)


## Cinematic vignette under the HUD (only with post effects on).
func _build_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Vignette"
	layer.layer = -1
	add_child(layer)
	var rect := ColorRect.new()
	rect.name = "VignetteRect"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/vignette.gdshader")
	rect.material = mat
	layer.add_child(rect)
	_vignette = layer
	_sync_vignette()
	Settings.changed.connect(_sync_vignette)


func _sync_vignette() -> void:
	if is_instance_valid(_vignette):
		_vignette.visible = Settings.post_effects


func _build_grass() -> void:
	if not life_cfg.is_empty() and player:
		life = AmbientLife.new()
		add_child(life)
		life.setup(player, life_cfg)
	if grass_amount <= 0.0:
		return
	grass = GrassField.new()
	add_child(grass)
	grass.setup(self, grass_amount)


## No grass inside hand-placed structures (camps, houses, gates) or flats.
func grass_blocked(x: float, z: float) -> bool:
	var blockers: Variant = get("_blockers")
	if blockers is Array:
		for b: Vector3 in blockers:
			if Vector2(x - b.x, z - b.y).length() < b.z + 1.5:
				return true
	for f: Dictionary in terrain.flats:
		if float(f.get("height", 0.0)) > 0.5 and (f["pos"] as Vector2).distance_to(Vector2(x, z)) < float(f.get("radius", 0.0)):
			return true
	return false


# ------------------------------------------------------------------ overridables
func _configure_terrain() -> void:
	pass


func _build_layout() -> void:
	pass


## Regions change fog, sun and sky here (called after _configure_terrain).
func _tune_environment() -> void:
	pass


# ------------------------------------------------------------------ environment
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	env = Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 512
	nt.height = 512
	var fn := FastNoiseLite.new()
	fn.frequency = 0.008
	fn.fractal_octaves = 4
	nt.noise = fn
	sky_mat.set_shader_parameter(&"noise_tex", nt)
	sky_mat.set_shader_parameter(&"day_amount", 1.0)
	sky_mat.set_shader_parameter(&"sunset_amount", 0.12)
	sky_mat.set_shader_parameter(&"cloud_cover", 0.42)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if Settings.quality < 2 else Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_light_color = Color(0.72, 0.84, 0.98)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.08
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	for gl in [[0, 0.0], [1, 0.6], [2, 1.0], [4, 0.6]]:
		env.set_glow_level(int(gl[0]), float(gl[1]))
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_albedo = Color(0.95, 0.95, 1.0)
	env.volumetric_fog_density = 0.008
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	Settings.configure_environment(env, sun)


func _on_settings_changed() -> void:
	Settings.configure_environment(env, sun)


func _build_terrain() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	nt.noise = fn
	mat.set_shader_parameter(&"noise_tex", nt)
	TerrainBuilder.apply_detail(mat)
	mat.set_shader_parameter(&"water_level", terrain.water_level if (terrain.river.is_valid() or has_water) else -100.0)
	for k: String in terrain_colors:
		mat.set_shader_parameter(StringName(k), terrain_colors[k])
	var root := Node3D.new()
	root.name = "Terrain"
	add_child(root)
	for mi in terrain.build_meshes(mat):
		root.add_child(mi)
	add_child(terrain.build_collision())
	if terrain.river.is_valid() or has_water:
		var water := MeshInstance3D.new()
		water.name = "Water"
		var pm := PlaneMesh.new()
		pm.size = Vector2(terrain.size, terrain.size)
		pm.subdivide_width = 32
		pm.subdivide_depth = 32
		water.mesh = pm
		var wm := ShaderMaterial.new()
		wm.shader = WATER_SHADER
		wm.set_shader_parameter(&"noise_tex", nt)
		for wk: String in water_colors:
			wm.set_shader_parameter(StringName(wk), water_colors[wk])
		water.material_override = wm
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.position.y = terrain.water_level
		add_child(water)
		# 1.10: low mist hugging lakes, rivers and marshes (height fog)
		if env and terrain.water_level > -20.0:
			env.fog_height = terrain.water_level + 1.3
			env.fog_height_density = 0.09


## Top-down painted map of the region (cached), used by minimap and world map.
func map_texture(res := 256) -> ImageTexture:
	if _map_tex:
		return _map_tex
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var half := terrain.size * 0.5
	var light := Vector3(-0.5, 0.8, -0.4).normalized()
	var c_low: Color = map_colors.get("low", Color(0.36, 0.58, 0.25))
	var c_high: Color = map_colors.get("high", Color(0.52, 0.66, 0.3))
	var c_flower: Color = map_colors.get("flower", Color(0.85, 0.75, 0.3))
	var c_sand: Color = map_colors.get("sand", Color(0.52, 0.45, 0.36))
	var c_rock: Color = map_colors.get("rock", Color(0.5, 0.5, 0.52))
	var c_path: Color = map_colors.get("path", Color(0.66, 0.53, 0.36))
	var c_water: Color = map_colors.get("water", Color(0.22, 0.45, 0.68))
	var c_deep: Color = map_colors.get("deep", Color(0.12, 0.28, 0.5))
	for py in res:
		for px in res:
			var x := -half + (px + 0.5) / res * terrain.size
			var z := -half + (py + 0.5) / res * terrain.size
			var h := terrain.sample(x, z)
			var n := terrain.normal_at(x, z)
			var paint := terrain.paint(x, z, n)
			var col := c_low.lerp(c_high, clampf(h / 10.0, 0.0, 1.0))
			col = col.lerp(c_flower, paint.a * 0.35)
			col = col.lerp(c_sand, paint.b)
			col = col.lerp(c_rock, paint.g)
			col = col.lerp(c_path, paint.r)
			if h < terrain.water_level and (terrain.river.is_valid() or has_water):
				col = c_water.lerp(c_deep, clampf((terrain.water_level - h) / 1.5, 0.0, 1.0))
			col *= map_tint
			var shade := clampf(n.dot(light) * 1.25, 0.55, 1.15)
			col = Color(col.r * shade, col.g * shade, col.b * shade)
			if maxf(absf(x), absf(z)) > terrain.border_start:
				col = col.darkened(0.35)
			img.set_pixel(px, py, col)
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func world_to_map(p: Vector3) -> Vector2:
	return Vector2(p.x / terrain.size + 0.5, p.z / terrain.size + 0.5)


func ground(x: float, z: float) -> float:
	return terrain.sample(x, z)


# ------------------------------------------------------------------ placement helpers
func model_bounds(path: String) -> AABB:
	if not _bounds_cache.has(path):
		var tpl := ModelLibrary.template(path)
		_bounds_cache[path] = ModelLibrary.bounds(tpl) if tpl else AABB()
	return _bounds_cache[path]


## Instances a model on the ground, centred on its footprint. Optional convex collision.
func place(path: String, x: float, z: float, yaw_deg := 0.0, scale := 1.0, collide := true, parent: Node3D = null, y_offset := 0.0) -> Node3D:
	var inst := ModelLibrary.instance(path)
	if inst == null:
		return null
	var b := model_bounds(path)
	var holder := Node3D.new()
	(parent if parent else props_root).add_child(holder)
	holder.add_child(inst)
	inst.scale = Vector3.ONE * scale
	inst.position = Vector3(-b.get_center().x * scale, 0, -b.get_center().z * scale)
	# sit on the lowest ground point of the footprint so nothing floats
	var hx := b.size.x * scale * 0.4
	var hz := b.size.z * scale * 0.4
	var y := minf(minf(ground(x - hx, z - hz), ground(x + hx, z - hz)), minf(ground(x - hx, z + hz), ground(x + hx, z + hz)))
	y = minf(y, ground(x, z))
	holder.position = Vector3(x, y + y_offset, z)
	holder.rotation_degrees.y = yaw_deg
	if collide:
		add_convex_collision(inst)
	return holder


## Adds a convex collider per mesh of `root` (in its current global pose) to the shared static body.
func add_convex_collision(root: Node3D) -> void:
	for mi in ModelLibrary.meshes(root):
		if mi.mesh == null:
			continue
		var xf := _relative_xf(mi)
		var faces := mi.mesh.get_faces()
		if faces.is_empty():
			continue
		var pts := PackedVector3Array()
		var step := maxi(1, faces.size() / 600)
		for i in range(0, faces.size(), step):
			pts.append(xf * faces[i])
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = shape
		collision_root.add_child(cs)


## Exact (concave) collider — for walkable structures like bridges and stairs.
func add_trimesh_collision(root: Node3D) -> void:
	for mi in ModelLibrary.meshes(root):
		if mi.mesh == null:
			continue
		var xf := _relative_xf(mi)
		var faces := mi.mesh.get_faces()
		for i in faces.size():
			faces[i] = xf * faces[i]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		collision_root.add_child(cs)


func add_box_collision(center: Vector3, size: Vector3, yaw_deg := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0)), center)
	collision_root.add_child(cs)


func _relative_xf(n: Node3D) -> Transform3D:
	# global transform computed manually (works before the first frame)
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Transform for instanced props (MultiMesh) that matches `place()` centring.
func prop_xf(path: String, x: float, z: float, yaw_deg: float, scale: float, y_offset := 0.0, tilt := Vector2.ZERO) -> Transform3D:
	var b := model_bounds(path)
	var basis := Basis.from_euler(Vector3(tilt.x, deg_to_rad(yaw_deg), tilt.y)).scaled(Vector3.ONE * scale)
	var origin := Vector3(x, ground(x, z) + y_offset, z)
	return Transform3D(basis, origin) * Transform3D(Basis.IDENTITY, Vector3(-b.get_center().x, 0, -b.get_center().z))


## Rotates a sub-mesh (windmill fan, water wheel, saw) around its thinnest axis.
func add_spinner(root: Node3D, mesh_name: String, speed: float) -> void:
	var n := root.find_child(mesh_name, true, false) as MeshInstance3D
	if n == null:
		return
	var s := Spinner.new()
	var aabb := n.mesh.get_aabb()
	var axis := Vector3.RIGHT
	if aabb.size.y < aabb.size.x and aabb.size.y < aabb.size.z:
		axis = Vector3.UP
	elif aabb.size.z < aabb.size.x:
		axis = Vector3.BACK
	s.axis = axis
	s.speed = speed
	s.pivot_offset = aabb.get_center()
	n.add_child(s)


## Fire source with flickering light (respects the light budget) and particles.
func add_fire(pos: Vector3, scale := 1.0, light := true) -> void:
	var fire := Node3D.new()
	props_root.add_child(fire)
	fire.position = pos
	var core := Vfx.emitter(fire, Color(1.0, 0.55, 0.15), int(18 * scale), 0.35 * scale, 0.7, Vector3(0, 1.6 * scale, 0), Vector3(0.15, 0.05, 0.15) * scale)
	if core:
		core.gravity = Vector3(0, 0.5, 0)
	Vfx.emitter(fire, Color(1.0, 0.85, 0.4), int(8 * scale), 0.12 * scale, 1.2, Vector3(0, 2.4 * scale, 0), Vector3(0.2, 0.1, 0.2) * scale)
	if light and _lights_budget > 0:
		_lights_budget -= 1
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.65, 0.3)
		l.light_energy = 1.6 * scale
		l.omni_range = 7.0 * scale
		l.position.y = 0.6 * scale
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 35.0
		l.distance_fade_length = 10.0
		fire.add_child(l)
		var fl := Flicker.new()
		fl.base_energy = l.light_energy
		l.add_child(fl)


func add_torch(x: float, z: float, scale := 2.0) -> void:
	var t := place("res://assets/models/dungeon/torch_lit.glb", x, z, 0.0, scale, false)
	if t:
		add_fire(t.position + Vector3.UP * 1.0 * scale, 0.45 * scale / 2.0)
		add_box_collision(t.position + Vector3.UP * 0.5 * scale, Vector3(0.3, 1.0 * scale, 0.3))


# ------------------------------------------------------------------ actors
func add_npc(id: StringName, npc_name: String, role: String, class_look: StringName, look: Dictionary, x: float, z: float, yaw: float, services: PackedStringArray, greeting: String) -> Npc:
	var n := Npc.new()
	n.npc_id = id
	n.display_name = npc_name
	n.role = role
	n.class_look = class_look
	n.appearance = look
	n.services = services
	n.greeting = greeting
	add_child(n)
	n.global_position = Vector3(x, ground(x, z), z)
	n.face_yaw(yaw)
	return n


func add_spawner(monsters: PackedStringArray, x: float, z: float, count: int, radius: float, lmin: int, lmax: int, extra := {}) -> EnemySpawner:
	var s := EnemySpawner.new()
	s.monsters = monsters
	s.count = count
	s.radius = radius
	s.level_min = lmin
	s.level_max = lmax
	s.terrain = terrain
	for k: String in extra:
		s.set(k, extra[k])
	add_child(s)
	s.global_position = Vector3(x, ground(x, z), z)
	return s


func add_area(id: StringName, area_name: String, x: float, z: float, radius: float, xp := 25) -> AreaTrigger:
	var a := AreaTrigger.new()
	a.area_id = id
	a.area_name = area_name
	a.radius = radius
	a.xp_reward = xp
	add_child(a)
	a.global_position = Vector3(x, ground(x, z), z)
	return a


func add_herb(x: float, z: float) -> void:
	var h := HerbNode.new()
	add_child(h)
	h.global_position = Vector3(x, ground(x, z), z)


func add_chest(id: StringName, table: StringName, level: int, x: float, z: float, yaw: float, golden := false, key := &"") -> void:
	var c := LootChest.new()
	c.chest_id = id
	c.loot_table = table
	c.level = level
	c.golden = golden
	c.key_item = key
	add_child(c)
	c.global_position = Vector3(x, ground(x, z), z)
	c.rotation_degrees.y = yaw


func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var pos := spawn_point
	var saved := GameState.position
	var arrive := _pending_stone_pos()
	if arrive != Vector3.INF:
		pos = arrive
		pos.y = ground(pos.x, pos.z) + 0.2
	elif saved != Vector3.INF and absf(saved.x) < terrain.size * 0.5 and absf(saved.z) < terrain.size * 0.5:
		pos = saved
		pos.y = maxf(saved.y, ground(saved.x, saved.z)) + 0.2
	else:
		pos.y = ground(pos.x, pos.z) + 0.2
	player.spawn_point = spawn_point
	player.place_at(pos, spawn_yaw)
	SaveManager.position_provider = func() -> Variant: return player.global_position if is_instance_valid(player) else Vector3.INF
	EventBus.player_died.connect(_on_player_died)


# ------------------------------------------------------------------ teleport network
func _build_waystones() -> void:
	for st: Dictionary in Travel.stones(region_id):
		var w := Waystone.new()
		w.stone_id = st["id"]
		w.display_name = st["name"]
		w.region_id = region_id
		add_child(w)
		var p: Vector2 = st["pos"]
		w.global_position = Vector3(p.x, ground(p.x, p.y), p.y)
		map_pois.append({"pos": p, "name": "", "kind": &"waystone", "id": st["id"]})
	var hub := Travel.hub_key(region_id)
	if hub != &"" and not GameState.waystones.has(hub):
		GameState.waystones.append(hub)


## Arrival point next to the waystone chosen in another region (or INF).
func _pending_stone_pos() -> Vector3:
	var key := GameState.pending_waystone
	if key == &"":
		return Vector3.INF
	GameState.pending_waystone = &""
	var parts := String(key).split("/")
	if parts.size() != 2 or StringName(parts[0]) != region_id:
		return Vector3.INF
	var st := Travel.stone(region_id, StringName(parts[1]))
	if st.is_empty():
		return Vector3.INF
	var p := Travel.arrival(st)
	return Vector3(p.x, 0.0, p.y)


## Teleport inside this region (waystone travel): flash out, move, flash in.
## `spot` is the arrival point next to the stone (Travel.arrival).
func teleport_player(spot: Vector2) -> void:
	if player == null:
		return
	var from := player.global_position
	Vfx.pillar(from, Color(0.45, 0.8, 1.0), 1.0, 6.0, 0.7)
	Audio.play(&"blink")
	var dest := Vector3(spot.x, 0.0, spot.y)
	dest.y = ground(dest.x, dest.z) + 0.3
	player.velocity = Vector3.ZERO
	player.global_position = dest
	if player.auto_hunt and player.auto_hunt.has_method("reanchor"):
		player.auto_hunt.call("reanchor")
	Vfx.pillar(dest, Color(0.45, 0.8, 1.0), 1.0, 6.0, 0.7)
	SaveManager.save_game()


func _on_player_died() -> void:
	SaveManager.save_game()


func _exit_tree() -> void:
	SaveManager.position_provider = Callable()


func respawn_player() -> void:
	var p := spawn_point
	p.y = ground(p.x, p.z) + 0.3
	player.respawn(p)


func _build_ui() -> void:
	var game_ui := load("res://scripts/ui/game_ui.gd") as GDScript
	if game_ui == null:
		return
	ui = game_ui.new()
	ui.name = "GameUI"
	add_child(ui)
	ui.set("world", self)
