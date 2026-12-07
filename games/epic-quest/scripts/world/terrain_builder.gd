class_name TerrainBuilder
extends RefCounted
## Procedural height field for an outdoor region: rolling hills, flattened
## areas (town, camps, arena), a carved river, painted paths and mountains at
## the borders. Produces chunked meshes (for culling) and an exact
## HeightMapShape3D collider.

var size := 260.0               ## world extent (square, centred at origin)
var cell := 2.0                 ## render mesh spacing
var chunks := 6                 ## chunks per side
var seed_value := 1337
var base_height := 1.5
var hill_amp := 5.0
var border_start := 104.0
var border_height := 26.0
var water_level := -0.9
var flats: Array[Dictionary] = []   ## {pos: Vector2, radius, height, blend}
var paths: Array[PackedVector2Array] = []
var path_width := 3.2
var river: Callable              ## func(x: float) -> float (z of river centre) or invalid

const DETAIL_DIR := "res://assets/textures/terrain/"
static var _detail_tex: Dictionary = {}


## Hooks the tiling detail textures (tools/art/terrain_textures.py) into a
## terrain.gdshader material. Low quality keeps the purely procedural look.
static func apply_detail(mat: ShaderMaterial) -> void:
	if Settings.quality < 1:
		return
	for set_name: String in ["grass", "dirt", "rock", "sand"]:
		for kind: String in ["alb", "nrm"]:
			var key := "%s_%s" % [set_name, kind]
			if not _detail_tex.has(key):
				var path := DETAIL_DIR + set_name + ("_albedo.jpg" if kind == "alb" else "_nrm.png")
				_detail_tex[key] = load(path) if ResourceLoader.exists(path) else null
			if _detail_tex[key] == null:
				return
			mat.set_shader_parameter(StringName(key), _detail_tex[key])
	mat.set_shader_parameter(&"use_detail", 1.0)
var river_width := 6.0
var river_depth := -1.9
var sand_zones: Array[Dictionary] = []   ## {pos, radius}
var rock_zones: Array[Dictionary] = []

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _cache := PackedFloat32Array()
var _res := 0


func setup() -> void:
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.011
	_noise.fractal_octaves = 3
	_detail.seed = seed_value + 7
	_detail.frequency = 0.06
	_detail.fractal_octaves = 2


## Bakes the height field at 1 m resolution. Call after configuring flats/paths/river.
func bake() -> void:
	_res = int(size) + 1
	_cache.resize(_res * _res)
	var half := size * 0.5
	for iz in _res:
		for ix in _res:
			_cache[iz * _res + ix] = height(-half + ix, -half + iz)


## Fast bilinear lookup in the baked height field (world units).
func sample(x: float, z: float) -> float:
	if _res == 0:
		return height(x, z)
	var half := size * 0.5
	var fx := clampf(x + half, 0.0, size - 0.001)
	var fz := clampf(z + half, 0.0, size - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * _res + ix
	var a := lerpf(_cache[i], _cache[i + 1], tx)
	var b := lerpf(_cache[i + _res], _cache[i + _res + 1], tx)
	return lerpf(a, b, tz)


func river_distance(x: float, z: float) -> float:
	if not river.is_valid():
		return INF
	return absf(z - float(river.call(x)))


func height(x: float, z: float) -> float:
	var h := base_height + _noise.get_noise_2d(x, z) * hill_amp + _detail.get_noise_2d(x, z) * 0.35
	h = maxf(h, 0.3)
	# mountains around the playable area
	var edge := maxf(absf(x), absf(z))
	var e := smoothstep(border_start, size * 0.5, edge)
	h += e * e * border_height * (0.75 + 0.5 * (_noise.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5))
	# flattened gameplay areas
	for f in flats:
		var d := Vector2(x, z).distance_to(f["pos"])
		var r: float = f["radius"]
		var blend: float = f.get("blend", 10.0)
		if d < r + blend:
			var w := 1.0 - smoothstep(r, r + blend, d)
			h = lerpf(h, float(f["height"]), w)
	# river channel
	var rd := river_distance(x, z)
	if rd < river_width * 2.2:
		var w2 := 1.0 - smoothstep(river_width * 0.55, river_width * 1.6, rd)
		h = lerpf(minf(h, 0.6), river_depth, w2)
		if rd < river_width * 2.2:
			h = minf(h, lerpf(0.6, h, smoothstep(river_width * 1.4, river_width * 2.2, rd)))
	# paths are gently levelled
	var pd := path_distance(x, z)
	if pd < path_width * 1.5:
		h -= (1.0 - smoothstep(0.0, path_width * 1.5, pd)) * 0.12
	return h


func path_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for line in paths:
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.0
	var hl := sample(x - e, z)
	var hr := sample(x + e, z)
	var hd := sample(x, z - e)
	var hu := sample(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()


## Vertex colour channels for the terrain shader: r = path, g = rock, b = sand, a = flowers.
func paint(x: float, z: float, n: Vector3) -> Color:
	var pd := path_distance(x, z)
	var r := 1.0 - smoothstep(path_width * 0.45, path_width, pd)
	var g := smoothstep(0.72, 0.5, n.y)
	for rz in rock_zones:
		g = maxf(g, 1.0 - smoothstep(float(rz["radius"]) * 0.6, float(rz["radius"]), Vector2(x, z).distance_to(rz["pos"])))
	var b := 0.0
	var rd := river_distance(x, z)
	b = 1.0 - smoothstep(river_width * 1.1, river_width * 1.9, rd)
	for sz in sand_zones:
		b = maxf(b, 1.0 - smoothstep(float(sz["radius"]) * 0.6, float(sz["radius"]), Vector2(x, z).distance_to(sz["pos"])))
	var edge := maxf(absf(x), absf(z))
	g = maxf(g, smoothstep(border_start + 6.0, border_start + 20.0, edge))
	var a := clampf(_detail.get_noise_2d(x * 0.5 + 100.0, z * 0.5) * 2.0, 0.0, 1.0) * (1.0 - r) * (1.0 - b)
	return Color(r, g, b, a)


func build_meshes(material: Material) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var half := size * 0.5
	var cells_total := int(size / cell)
	var per := cells_total / chunks
	for cz in chunks:
		for cx in chunks:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var verts := per + 1
			for iz in verts:
				for ix in verts:
					var x := -half + (cx * per + ix) * cell
					var z := -half + (cz * per + iz) * cell
					var h := sample(x, z)
					var n := normal_at(x, z)
					st.set_color(paint(x, z, n))
					st.set_normal(n)
					st.set_uv(Vector2(x, z) * 0.1)
					st.add_vertex(Vector3(x, h, z))
			for iz in per:
				for ix in per:
					var i0 := iz * verts + ix
					var i1 := i0 + 1
					var i2 := i0 + verts
					var i3 := i2 + 1
					st.add_index(i0)
					st.add_index(i1)
					st.add_index(i2)
					st.add_index(i1)
					st.add_index(i3)
					st.add_index(i2)
			var mi := MeshInstance3D.new()
			mi.name = "TerrainChunk_%d_%d" % [cx, cz]
			mi.mesh = st.commit()
			mi.material_override = material
			out.append(mi)
	return out


## Exact 1 m resolution collision height map.
func build_collision() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	if _res == 0:
		bake()
	var res := _res
	var data := _cache.duplicate()
	var shape := HeightMapShape3D.new()
	shape.map_width = res
	shape.map_depth = res
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	return body
