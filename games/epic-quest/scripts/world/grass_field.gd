class_name GrassField
extends Node3D
## Living grass around the hero (update 1.7). The world is cut into square
## patches; patches within reach of the hero are filled with grass tufts
## (one MultiMesh each) on meadow ground — never on roads, rock, sand, water,
## steep slopes or inside camps and buildings. Far patches are freed, so the
## cost stays flat on any map size. Density follows the vegetation setting and
## grass is off on the lowest preset.

const SHADER := preload("res://assets/shaders/grass.gdshader")
const PATCH := 12.0
const SAMPLES := 5              ## meadow-weight samples per patch side

var world: WorldBase
var amount := 1.0               ## region multiplier (0 = no grass)
var _patches: Dictionary = {}   ## Vector2i -> MultiMeshInstance3D (null = empty patch)
var _material: ShaderMaterial
var _mesh: ArrayMesh
var _reach := 30.0
var _per_patch := 220
var _check_t := 0.0
var _last_cell := Vector2i(1 << 30, 0)


func setup(w: WorldBase, region_amount: float) -> void:
	world = w
	amount = region_amount
	name = "Grass"
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var tc := w.terrain_colors
	var ga: Color = tc.get("grass_a", Color(0.30, 0.58, 0.18))
	var gb: Color = tc.get("grass_b", Color(0.46, 0.70, 0.22))
	var dry: Color = tc.get("dry_col", Color(0.62, 0.62, 0.30))
	_material.set_shader_parameter(&"root_col", ga)
	_material.set_shader_parameter(&"tip_col", gb.lightened(0.12))
	_material.set_shader_parameter(&"dry_col", dry)
	_mesh = _tuft_mesh()
	_apply_settings()
	Settings.changed.connect(_on_settings)


func _on_settings() -> void:
	var old := _per_patch
	_apply_settings()
	if old != _per_patch:
		clear()


func _apply_settings() -> void:
	var on := Settings.quality >= 1 and amount > 0.0
	visible = on
	_reach = 26.0 * clampf(Settings.view_distance, 0.6, 1.5)
	_per_patch = int(240.0 * amount * clampf(Settings.vegetation_density, 0.3, 1.5)) if on else 0
	_material.set_shader_parameter(&"fade_start", _reach - PATCH * 0.9)
	_material.set_shader_parameter(&"fade_end", _reach - 2.0)


func clear() -> void:
	for k: Vector2i in _patches:
		var mi: Node = _patches[k]
		if is_instance_valid(mi):
			mi.queue_free()
	_patches.clear()
	_last_cell = Vector2i(1 << 30, 0)


func patch_count() -> int:
	var n := 0
	for k: Vector2i in _patches:
		if _patches[k] != null:
			n += 1
	return n


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world.player) or _per_patch <= 0:
		return
	var p := world.player.global_position
	_material.set_shader_parameter(&"player_pos", p)
	_check_t -= delta
	var cell := Vector2i(floori(p.x / PATCH), floori(p.z / PATCH))
	if cell == _last_cell and _check_t > 0.0:
		return
	_check_t = 0.5
	_last_cell = cell
	var r := ceili(_reach / PATCH)
	var built := 0
	# nearest patches first, at most two per frame so moving never stutters
	var wanted: Array[Vector2i] = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := cell + Vector2i(dx, dz)
			var centre := (Vector2(k) + Vector2(0.5, 0.5)) * PATCH
			if centre.distance_to(Vector2(p.x, p.z)) <= _reach + PATCH * 0.75:
				wanted.append(k)
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - cell).length_squared() < (b - cell).length_squared())
	for k in wanted:
		if not _patches.has(k):
			if built >= 2:
				_check_t = 0.0   # keep building next frame
				break
			_patches[k] = _build_patch(k)
			built += 1
	var far := (_reach + PATCH * 2.0)
	for k: Vector2i in _patches.keys():
		var centre := (Vector2(k) + Vector2(0.5, 0.5)) * PATCH
		if centre.distance_to(Vector2(p.x, p.z)) > far:
			var mi: Node = _patches[k]
			if is_instance_valid(mi):
				mi.queue_free()
			_patches.erase(k)


## Meadow weight 0..1 at a point (0 on roads, rock, sand, water, slopes, camps).
func meadow(x: float, z: float) -> float:
	var t := world.terrain
	var half := t.border_start
	if absf(x) > half or absf(z) > half:
		return 0.0
	var h := t.sample(x, z)
	if (t.river.is_valid() or world.has_water) and h < t.water_level + 0.35:
		return 0.0
	var n := t.normal_at(x, z)
	if n.y < 0.82:
		return 0.0
	if world.grass_blocked(x, z):
		return 0.0
	var c := t.paint(x, z, n)
	return clampf((1.0 - c.r * 1.6) * (1.0 - c.g * 1.4) * (1.0 - c.b * 1.4), 0.0, 1.0)


func _build_patch(k: Vector2i) -> MultiMeshInstance3D:
	var x0 := float(k.x) * PATCH
	var z0 := float(k.y) * PATCH
	var step := PATCH / float(SAMPLES - 1)
	var w := PackedFloat32Array()
	w.resize(SAMPLES * SAMPLES)
	var any := false
	for j in SAMPLES:
		for i in SAMPLES:
			var m := meadow(x0 + i * step, z0 + j * step)
			w[j * SAMPLES + i] = m
			any = any or m > 0.05
	if not any:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	var dry: Array[float] = []
	for n in _per_patch:
		var u := rng.randf()
		var v := rng.randf()
		var fi := u * (SAMPLES - 1)
		var fj := v * (SAMPLES - 1)
		var i0 := mini(int(fi), SAMPLES - 2)
		var j0 := mini(int(fj), SAMPLES - 2)
		var tx := fi - i0
		var ty := fj - j0
		var m := lerpf(lerpf(w[j0 * SAMPLES + i0], w[j0 * SAMPLES + i0 + 1], tx), lerpf(w[(j0 + 1) * SAMPLES + i0], w[(j0 + 1) * SAMPLES + i0 + 1], tx), ty)
		if rng.randf() > m:
			continue
		var x := x0 + u * PATCH
		var z := z0 + v * PATCH
		var y := world.terrain.sample(x, z)
		var s := rng.randf_range(0.65, 1.25) * (0.7 + 0.3 * m)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
		xf.append(Transform3D(b, Vector3(x, y - 0.03, z)))
		var shade := rng.randf_range(0.82, 1.12)
		cols.append(Color(shade, shade * rng.randf_range(0.96, 1.04), shade * rng.randf_range(0.9, 1.0)))
		dry.append(clampf(rng.randf() * 0.5 + (1.0 - m) * 0.5, 0.0, 1.0))
	if xf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = xf.size()
	for n in xf.size():
		mm.set_instance_transform(n, xf[n])
		mm.set_instance_color(n, cols[n])
		mm.set_instance_custom_data(n, Color(dry[n], 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Patch_%d_%d" % [k.x, k.y]
	mi.multimesh = mm
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(x0 - 1.0, -50.0, z0 - 1.0), Vector3(PATCH + 2.0, 100.0, PATCH + 2.0))
	add_child(mi)
	return mi


## One tuft: five tapered, slightly curved blades fanned around the root.
static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 5
	for b in blades:
		var ang := TAU * float(b) / blades + 0.4 * sin(b * 2.1)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var height := 0.42 + 0.28 * absf(sin(b * 1.7))
		var lean := 0.12 + 0.1 * absf(cos(b * 2.3))
		var width := 0.045
		var segs := 3
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for s in segs + 1:
			var t := float(s) / segs
			var centre := dir * (lean * t * t + 0.03) + Vector3(0, height * t, 0)
			var wd := width * (1.0 - t * 0.92)
			var l := centre - side * wd
			var r := centre + side * wd
			if s > 0:
				# normals lean up so tufts light like a soft carpet, not flat cards
				var n := (Vector3.UP * 0.8 + dir * 0.35).normalized()
				for v: Vector3 in [prev_l, prev_r, r, prev_l, r, l]:
					st.set_normal(n)
					st.set_color(Color.WHITE)
					st.add_vertex(v)
			prev_l = l
			prev_r = r
	return st.commit()
