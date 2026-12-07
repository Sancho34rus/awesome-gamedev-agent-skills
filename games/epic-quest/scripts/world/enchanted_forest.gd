extends WorldBase
## Region 2 — «Зачарованный лес» (levels 5–12). A deep blue-green forest with
## the rangers' camp in the middle, a glade of giant glowing mushrooms to the
## north-west, the overgrown elven ruins to the north-east, a bandit hideout
## in the east and the poisoned marsh in the south where Мрачнокрыл nests.

const N := "res://assets/models/nature/"
const B := "res://assets/models/buildings/"
const D := "res://assets/models/dungeon/"
const CAMP := Vector2(0, 0)
const GLADE := Vector2(-66, -40)
const RUINS := Vector2(58, -70)
const MARSH := Vector2(-30, 92)
const HIDEOUT := Vector2(96, 44)
const DEN := Vector2(-92, 50)
const PLAY_EDGE := 122.0

var _blockers: Array[Vector3] = []
var _clearings: Array[Vector3] = []   ## x, z, radius — kept free of trees


func _init() -> void:
	rifts_enabled = true
	grass_amount = 0.9
	life_cfg = {"butterflies": 6, "butterfly_colors": [Color(0.5, 0.8, 1.0), Color(0.8, 0.5, 1.0)], "fireflies": 36, "firefly_color": Color(0.7, 1.0, 0.45), "motes": 18, "mote_color": Color(0.7, 1.0, 0.8)}
	region_id = &"enchanted_forest"
	music = &"music_forest"


func _configure_terrain() -> void:
	terrain.size = 300.0
	terrain.border_start = 128.0
	terrain.chunks = 10
	terrain.seed_value = 9191
	terrain.hill_amp = 6.5
	has_water = true
	terrain.water_level = -0.9
	terrain.flats = [
		{"pos": CAMP, "radius": 18.0, "height": 1.5, "blend": 12.0},
		{"pos": GLADE, "radius": 20.0, "height": 2.0, "blend": 12.0},
		{"pos": RUINS, "radius": 19.0, "height": 4.0, "blend": 14.0},
		{"pos": MARSH, "radius": 26.0, "height": -0.4, "blend": 12.0},
		{"pos": MARSH + Vector2(-12, 6), "radius": 5.0, "height": -1.6, "blend": 3.0},
		{"pos": MARSH + Vector2(14, -8), "radius": 4.0, "height": -1.6, "blend": 3.0},
		{"pos": MARSH + Vector2(4, 16), "radius": 4.5, "height": -1.6, "blend": 3.0},
		{"pos": MARSH + Vector2(-20, -10), "radius": 3.5, "height": -1.6, "blend": 3.0},
		{"pos": HIDEOUT, "radius": 13.0, "height": 2.5, "blend": 10.0},
		{"pos": DEN, "radius": 10.0, "height": 3.0, "blend": 12.0},
	]
	terrain.paths = [
		PackedVector2Array([Vector2(0, -18), Vector2(-20, -28), Vector2(-48, -36)]),
		PackedVector2Array([Vector2(12, -14), Vector2(30, -40), Vector2(48, -58)]),
		PackedVector2Array([Vector2(0, 18), Vector2(-8, 46), Vector2(-22, 70)]),
		PackedVector2Array([Vector2(18, 4), Vector2(54, 18), Vector2(84, 40)]),
		PackedVector2Array([Vector2(-18, 4), Vector2(-52, 24), Vector2(-84, 46)]),
	]
	terrain.rock_zones = [{"pos": RUINS, "radius": 16.0}, {"pos": DEN, "radius": 8.0}]
	terrain.sand_zones = [{"pos": HIDEOUT, "radius": 10.0}]
	terrain_colors = {
		"grass_a": Color(0.13, 0.30, 0.17), "grass_b": Color(0.22, 0.42, 0.2), "path_col": Color(0.40, 0.31, 0.23),
		"rock_col": Color(0.36, 0.39, 0.42), "sand_col": Color(0.55, 0.48, 0.36), "flower_col": Color(0.5, 0.8, 1.0),
	}
	map_tint = Color(0.75, 0.9, 0.85)
	spawn_point = Vector3(0, 0, 8)
	spawn_yaw = 0.0
	_clearings = [Vector3(CAMP.x, CAMP.y, 22.0), Vector3(GLADE.x, GLADE.y, 16.0), Vector3(RUINS.x, RUINS.y, 21.0),
		Vector3(MARSH.x, MARSH.y, 24.0), Vector3(HIDEOUT.x, HIDEOUT.y, 15.0), Vector3(DEN.x, DEN.y, 11.0)]
	for st: Dictionary in Travel.stones(region_id):
		var sp: Vector2 = st["pos"]
		_blockers.append(Vector3(sp.x, sp.y, 4.0))


func _tune_environment() -> void:
	env.fog_light_color = Color(0.36, 0.52, 0.56)
	env.fog_density = 0.011
	env.fog_sky_affect = 0.45
	env.ambient_light_energy = 0.7
	env.ambient_light_color = Color(0.55, 0.75, 0.8)
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.08
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_albedo = Color(0.6, 0.85, 0.8)
	env.glow_intensity = 0.8
	sun.light_color = Color(0.86, 0.96, 0.82)
	sun.light_energy = 1.0
	sun.rotation_degrees = Vector3(-38, 20, 0)
	var sky_mat := env.sky.sky_material as ShaderMaterial
	if sky_mat:
		sky_mat.set_shader_parameter(&"sunset_amount", 0.35)
		sky_mat.set_shader_parameter(&"cloud_cover", 0.55)


func _build_layout() -> void:
	_build_camp()
	_build_glade()
	_build_ruins()
	_build_marsh()
	_build_hideout()
	_build_den()
	_scatter_forest()
	_build_gameplay()
	_ambient_life()


# =================================================================== camp
func _face(x: float, z: float, center: Vector2) -> float:
	return rad_to_deg(atan2(center.x - x, center.y - z))


func _build_camp() -> void:
	var c := CAMP
	for i in 4:
		var a := deg_to_rad(200.0 + i * 48.0)
		var x := c.x + cos(a) * 12.0
		var z := c.y + sin(a) * 12.0
		place(B + "tent.gltf", x, z, _face(x, z, c), 7.0, true)
	add_fire(Vector3(c.x - 3, ground(c.x - 3, c.y - 2) + 0.1, c.y - 2), 1.2)
	for i in 8:
		var a2 := TAU * i / 8.0
		place(N + "Pebble_Round_1.gltf", c.x - 3 + cos(a2) * 1.3, c.y - 2 + sin(a2) * 1.3, rng.randf_range(0, 360), 2.2, false)
	place(B + "building_tower_A_red.gltf", c.x + 13, c.y - 9, -40, 6.0, true)
	place(B + "crate_A_big.gltf", c.x + 7, c.y + 9, 15, 5.0, true)
	place(B + "barrel.gltf", c.x + 8.6, c.y + 10.2, 0, 5.0, true)
	place(B + "weaponrack.gltf", c.x - 12, c.y + 6, 80, 6.0, true)
	place(B + "flag_red.gltf", c.x, c.y - 16, 0, 8.0, false)
	for tp: Vector2 in [Vector2(-8, 10), Vector2(9, -2), Vector2(-14, -6)]:
		add_torch(c.x + tp.x, c.y + tp.y, 2.0)
	_blockers.append(Vector3(c.x, c.y, 18.0))


# =================================================================== glade
func _build_glade() -> void:
	var g := GLADE
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(5.0, 14.0)
		var x := g.x + cos(a) * r
		var z := g.y + sin(a) * r
		var big := rng.randf_range(3.5, 6.5)
		place(N + ("Mushroom_RedCap.gltf" if i % 3 != 0 else "Mushroom_Common.gltf"), x, z, rng.randf_range(0, 360), big, false)
		Vegetation.add_cylinder_collider(props_root, Vector3(x, ground(x, z), z), 0.3 * big, 3.0)
		_glow(Vector3(x, ground(x, z) + big * 0.35, z), Color(0.45, 0.85, 1.0) if i % 2 == 0 else Color(0.9, 0.5, 1.0), i % 3 == 0)
	add_chest(&"glade_chest", &"chest_common", 6, g.x + 2, g.y - 3, 30)
	_blockers.append(Vector3(g.x, g.y, 15.0))


## Soft glowing spores over a mushroom (a light only for some, within budget).
func _glow(pos: Vector3, col: Color, light: bool) -> void:
	var n := Node3D.new()
	props_root.add_child(n)
	n.position = pos
	var e := Vfx.emitter(n, col, 8, 0.09, 3.0, Vector3(0.2, 0.25, 0.2), Vector3(1.5, 0.6, 1.5))
	if e:
		e.gravity = Vector3(0, 0.15, 0)
	if light and _lights_budget > 0:
		_lights_budget -= 1
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 1.4
		l.omni_range = 7.0
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40.0
		l.distance_fade_length = 10.0
		n.add_child(l)


# =================================================================== ruins
func _build_ruins() -> void:
	var c := RUINS
	var y := ground(c.x, c.y)
	var tile_mesh := Vegetation.mesh_of(D + "floor_tile_large.glb", 0.0)
	var tiles: Array[Transform3D] = []
	for ix in range(-4, 4):
		for iz in range(-4, 4):
			if (ix * 7 + iz * 3) % 5 == 0:
				continue
			var x := c.x + ix * 4.0 + 2.0
			var z := c.y + iz * 4.0 + 2.0
			if Vector2(x, z).distance_to(c) < 15.0:
				tiles.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.03, z)))
	Vegetation.place(props_root, tile_mesh, tiles, 140.0, false)
	for i in 10:
		var a := TAU * i / 10.0
		if absf(angle_difference(a, PI * 0.75)) < 0.35:
			continue   # entrance faces the camp road
		var x2 := c.x + cos(a) * 16.0
		var z2 := c.y + sin(a) * 16.0
		match i % 3:
			0:
				place(D + "column.glb", x2, z2, rng.randf_range(0, 90), 1.5, true)
			1:
				place(D + "pillar_decorated.glb", x2, z2, rad_to_deg(-a), 1.3, true)
			_:
				place(D + "rubble_large.glb", x2, z2, rng.randf_range(0, 360), 0.7, true)
	for wx in [-6.0, -2.0, 2.0]:
		place(D + "wall.glb", c.x + wx, c.y - 10.0, 0, 1.0, true)
	place(D + "stairs.glb", c.x, c.y - 7.0, 180, 1.0, true)
	place(D + "banner_patternA_red.glb", c.x - 4, c.y - 9.6, 0, 1.2, false)
	add_torch(c.x - 7, c.y - 6, 1.8)
	add_torch(c.x + 7, c.y - 6, 1.8)
	add_chest(&"ruins_chest", &"chest_crypt", 8, c.x + 2, c.y - 8, 180, true)
	for i in 5:
		var a3 := TAU * i / 5.0 + 0.3
		_glow(Vector3(c.x + cos(a3) * 9.0, y + 1.0, c.y + sin(a3) * 9.0), Color(0.55, 1.0, 0.75), i == 0)
	_blockers.append(Vector3(c.x, c.y, 20.0))


# =================================================================== marsh
func _build_marsh() -> void:
	var m := MARSH
	for i in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(10.0, 26.0)
		var x := m.x + cos(a) * r
		var z := m.y + sin(a) * r
		place(N + ["DeadTree_1.gltf", "TwistedTree_1.gltf"][i % 2], x, z, rng.randf_range(0, 360), rng.randf_range(0.8, 1.2), false)
		Vegetation.add_cylinder_collider(props_root, Vector3(x, ground(x, z), z), 0.4, 5.0)
	for i in 6:
		var a2 := TAU * i / 6.0
		place(N + ["Rock_Big_1.gltf", "Rock_Big_2.gltf"][i % 2], m.x + cos(a2) * 30.0, m.y + sin(a2) * 30.0, rng.randf_range(0, 360), rng.randf_range(1.0, 1.5), true)
	var mist := Node3D.new()
	props_root.add_child(mist)
	mist.position = Vector3(m.x, terrain.water_level + 0.6, m.y)
	var e := Vfx.emitter(mist, Color(0.5, 0.85, 0.45, 0.3), 30, 2.2, 6.0, Vector3(0.2, 0.05, 0.0), Vector3(24, 0.5, 24))
	if e:
		e.gravity = Vector3.ZERO
	for i in 4:
		var a3 := TAU * i / 4.0 + 0.6
		_glow(Vector3(m.x + cos(a3) * 14.0, terrain.water_level + 1.0, m.y + sin(a3) * 14.0), Color(0.55, 1.0, 0.35), i % 2 == 0)
	_blockers.append(Vector3(m.x, m.y, 24.0))


# =================================================================== hideout & den
func _build_hideout() -> void:
	var c := HIDEOUT
	for i in 3:
		var a := deg_to_rad(100.0 + i * 70.0)
		var x := c.x + cos(a) * 8.0
		var z := c.y + sin(a) * 8.0
		place(B + "tent.gltf", x, z, _face(x, z, c), 6.5, true)
	add_fire(Vector3(c.x, ground(c.x, c.y) + 0.1, c.y), 1.0)
	place(B + "sack.gltf", c.x + 4, c.y + 3, 10, 6.0, false)
	place(D + "crates_stacked.glb", c.x - 5, c.y - 4, 30, 1.0, true)
	add_chest(&"hideout_chest", &"chest_common", 7, c.x + 5, c.y - 3, -90)
	_blockers.append(Vector3(c.x, c.y, 14.0))


func _build_den() -> void:
	var c := DEN
	for i in 8:
		var a := TAU * i / 8.0
		if absf(angle_difference(a, 0.0)) < 0.4:
			continue
		place(N + ["Rock_Big_1.gltf", "Rock_Big_2.gltf", "Rock_Medium_2.gltf"][i % 3], c.x + cos(a) * 10.0, c.y + sin(a) * 10.0, rng.randf_range(0, 360), rng.randf_range(1.0, 1.5), true)
	_blockers.append(Vector3(c.x, c.y, 11.0))


# =================================================================== forest
func _blocked(x: float, z: float, margin: float) -> bool:
	for bl in _blockers:
		if Vector2(x, z).distance_to(Vector2(bl.x, bl.y)) < bl.z + margin:
			return true
	if terrain.path_distance(x, z) < 2.8 + margin:
		return true
	return ground(x, z) < terrain.water_level + 0.2


func _tree_density(x: float, z: float) -> float:
	var edge := maxf(absf(x), absf(z))
	var d := 0.62 + 0.25 * smoothstep(110.0, 130.0, edge)
	for cl in _clearings:
		d *= smoothstep(cl.z * 0.85, cl.z + 8.0, Vector2(x, z).distance_to(Vector2(cl.x, cl.y)))
	return d


func _scatter_forest() -> void:
	var half := terrain.size * 0.5 - 2.0
	var dens := Settings.vegetation_density
	var lists := {}
	for key in ["common", "pine", "birch", "twisted", "dead", "bush", "bush_f", "rock_b", "rock_m", "grass", "grass_t", "fern", "mush", "flower", "clover"]:
		lists[key] = [] as Array[Transform3D]
	var border_keep: float = [0.45, 0.7, 1.0, 1.0][clampi(Settings.quality, 0, 3)]
	var step := 5.0
	var x := -half
	while x < half:
		var z := -half
		while z < half:
			var px := x + rng.randf_range(-2.0, 2.0)
			var pz := z + rng.randf_range(-2.0, 2.0)
			var keep := rng.randf()
			var r := rng.randf()
			var s := rng.randf_range(0.9, 1.5)
			var yaw := rng.randf() * TAU
			if rng.randf() < _tree_density(px, pz) and not _blocked(px, pz, 1.5):
				var border := maxf(absf(px), absf(pz)) >= PLAY_EDGE
				if not (border and keep > border_keep):
					var kind := "pine" if r < 0.42 else ("common" if r < 0.72 else ("twisted" if r < 0.86 else ("birch" if r < 0.95 else "dead")))
					var h := ground(px, pz)
					(lists[kind] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3.ONE * s), Vector3(px, h - 0.15, pz)))
					if not border:
						Vegetation.add_cylinder_collider(nature_root, Vector3(px, h, pz), 0.38 * s, 5.0)
			z += step
		x += step
	# rocks, bushes and ferns between the trees
	x = -half
	while x < half:
		var z2 := -half
		while z2 < half:
			var px2 := x + rng.randf_range(-3.0, 3.0)
			var pz2 := z2 + rng.randf_range(-3.0, 3.0)
			var rr := rng.randf()
			var s2 := rng.randf_range(0.7, 1.4)
			if not _blocked(px2, pz2, 0.5):
				var h2 := ground(px2, pz2)
				var xf := Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * s2), Vector3(px2, h2 - 0.2, pz2))
				if rr < 0.08:
					var big := rr < 0.03
					(lists["rock_b" if big else "rock_m"] as Array[Transform3D]).append(xf)
					if maxf(absf(px2), absf(pz2)) < PLAY_EDGE:
						Vegetation.add_cylinder_collider(nature_root, Vector3(px2, h2, pz2), (2.0 if big else 1.2) * s2, 2.5 * s2)
				elif rr < 0.34:
					(lists["bush_f" if rr < 0.14 else "bush"] as Array[Transform3D]).append(xf)
			z2 += 7.0
		x += 7.0
	# ground cover
	var gstep := 2.0 / sqrt(maxf(dens, 0.2))
	x = -half
	while x < half:
		var z3 := -half
		while z3 < half:
			var gx := x + rng.randf_range(-0.8, 0.8) * gstep
			var gz := z3 + rng.randf_range(-0.8, 0.8) * gstep
			z3 += gstep
			if maxf(absf(gx), absf(gz)) > PLAY_EDGE - 4.0:
				continue
			if terrain.path_distance(gx, gz) < 1.8 or ground(gx, gz) < terrain.water_level + 0.1:
				continue
			if Vector2(gx, gz).distance_to(RUINS) < 15.0:
				continue
			var gh := ground(gx, gz)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1))).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4))
			var roll := rng.randf()
			var key := ""
			if roll < 0.09:
				key = "fern"
			elif roll < 0.12:
				key = "mush"
			elif roll < 0.14:
				key = "flower"
			elif roll < 0.16:
				key = "clover"
			elif roll < 0.24:
				key = "grass_t"
			elif roll < 0.7:
				key = "grass"
			if key != "":
				(lists[key] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
		x += gstep
	var files := {"common": ["CommonTree_1", "CommonTree_2", "CommonTree_3"], "pine": ["Pine_1", "Pine_2"], "birch": ["Birch_2"], "twisted": ["TwistedTree_1"],
		"dead": ["DeadTree_1"], "bush": ["Bush_Common"], "bush_f": ["Bush_Common_Flowers", "Bush_Large_Flowers"], "rock_b": ["Rock_Big_1", "Rock_Big_2"],
		"rock_m": ["Rock_Medium_1", "Rock_Medium_2"], "grass": ["Grass_Common_Short"], "grass_t": ["Grass_Wispy_Tall"], "fern": ["Fern_1"],
		"mush": ["Mushroom_Common", "Mushroom_RedCap"], "flower": ["Flower_3_Group", "Flower_1_Group"], "clover": ["Clover_1"]}
	var ranges := {"common": 140.0, "pine": 140.0, "birch": 130.0, "twisted": 140.0, "dead": 110.0, "bush": 65.0, "bush_f": 65.0, "rock_b": 150.0,
		"rock_m": 85.0, "grass": 36.0, "grass_t": 36.0, "fern": 42.0, "mush": 32.0, "flower": 45.0, "clover": 32.0}
	var winds := {"grass": 0.35, "grass_t": 0.45, "fern": 0.25, "flower": 0.3, "clover": 0.25, "bush": 0.08, "bush_f": 0.08}
	var foliage := ["grass", "grass_t", "fern", "flower", "clover", "mush"]
	for key: String in lists:
		var all: Array[Transform3D] = lists[key]
		var variants: Array = files[key]
		var shadows := not foliage.has(key)
		if key in ["common", "pine", "birch", "twisted", "dead", "bush", "bush_f"] and Settings.quality < 2:
			shadows = false
		for vi in variants.size():
			var subset: Array[Transform3D] = []
			for i in range(vi, all.size(), variants.size()):
				subset.append(all[i])
			var wind: float = winds.get(key, 0.12)
			var mesh := Vegetation.mesh_of(N + String(variants[vi]) + ".gltf", wind)
			Vegetation.place(nature_root, mesh, subset, float(ranges[key]), shadows)


# =================================================================== gameplay
func _build_gameplay() -> void:
	add_npc(&"ranger", "Лесничая Велена", "Хранительница леса", &"archer",
		{"gender": "female", "hair_style": 4, "hair_color": "3b2a1a", "skin_color": "eab394", "eye_color": "38c060", "ears": 2, "paint": 1, "outfit": 1},
		-6, -7, 30, PackedStringArray(), "Тише, странник. Лес слышит каждый шаг — и не всегда добр к чужакам.")
	add_npc(&"forest_trader", "Торговец Ждан", "Снаряжение и зелья", &"berserker",
		{"ears": 0, "gender": "male", "hair_style": 4, "hair_color": "7a4a22", "skin_color": "d69a72", "body": "sturdy", "beard": 3, "outfit": 1},
		8, 7, -130, PackedStringArray(["shop_gear", "shop_potions"]), "Добрался? Тут каждая стрела на вес золота. Посмотри товар.")
	add_npc(&"forest_druid", "Друид Ольха", "Благословения рощи", &"druid",
		{"gender": "female", "hair_style": 3, "hair_color": "c9d6a3", "skin_color": "fde0cf", "eye_color": "38c060", "accessory": 1, "ears": 1, "eye_glow": true, "paint": 2, "outfit": 1},
		-10, 6, 120, PackedStringArray(["blessings"]), "Роща делится силой с теми, кто её бережёт. Прими благословение.")
	var stash := StashChest.new()
	add_child(stash)
	stash.global_position = Vector3(12, ground(12, -3), -3)
	stash.rotation_degrees.y = -100.0
	for sg: Array in [["Лагерь лесничих", "торговец, друид, склад", 0.0, 16.0, Color(0.7, 1.0, 0.75)]]:
		var sign := TownSign.create(String(sg[0]), String(sg[1]), sg[4])
		props_root.add_child(sign)
		var sx := float(sg[2])
		var sz := float(sg[3])
		sign.global_position = Vector3(sx, ground(sx, sz), sz)
		sign.rotation_degrees.y = 180.0
	# monsters (levels 5–10)
	add_spawner(PackedStringArray(["wolf"]), -26, -18, 4, 9.0, 5, 6)
	add_spawner(PackedStringArray(["wolf"]), 28, 24, 4, 9.0, 5, 6)
	add_spawner(PackedStringArray(["wolf", "wolf", "alpha_wolf"]), DEN.x, DEN.y, 5, 8.0, 6, 7, {"strong_chance": 0.25})
	add_spawner(PackedStringArray(["wolf"]), -110, 10, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["spiky_slime", "berry_slime"]), GLADE.x, GLADE.y, 6, 13.0, 5, 7, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["spiky_slime"]), -96, -80, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["skeleton_warrior", "skeleton_mage", "skeleton_rogue"]), RUINS.x, RUINS.y, 7, 12.0, 6, 8, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["skeleton_rogue", "skeleton_minion"]), 30, -100, 5, 9.0, 6, 7)
	add_spawner(PackedStringArray(["skeleton_warrior"]), RUINS.x, RUINS.y - 6, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 120.0, "unique": true})
	add_spawner(PackedStringArray(["bandit_rogue", "bandit_brute"]), HIDEOUT.x, HIDEOUT.y, 6, 10.0, 6, 8)
	add_spawner(PackedStringArray(["bandit_rogue"]), 70, 86, 4, 8.0, 6, 7)
	add_spawner(PackedStringArray(["skeleton_minion", "spiky_slime"]), MARSH.x + 24, MARSH.y - 20, 5, 9.0, 7, 8)
	add_spawner(PackedStringArray(["skeleton_minion", "skeleton_rogue"]), MARSH.x - 26, MARSH.y - 22, 4, 8.0, 7, 8)
	add_spawner(PackedStringArray(["berry_slime", "spiky_slime"]), 104, -24, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["wolf", "bandit_rogue"]), 60, -24, 4, 9.0, 6, 7)
	var boss := add_spawner(PackedStringArray(["gloomwing"]), MARSH.x, MARSH.y + 6, 1, 0.0, 10, 10, {"boss": true, "fixed_tier": 0})
	boss.condition = func() -> bool: return not GameState.defeated_bosses.has(&"gloomwing")
	for hp: Vector2 in [Vector2(-40, -20), Vector2(-80, -30), Vector2(-54, -56), Vector2(40, -46), Vector2(70, -90), Vector2(-14, 50),
			Vector2(20, 60), Vector2(-70, 70), Vector2(90, 10), Vector2(-100, -10)]:
		add_herb(hp.x, hp.y)
	add_area(&"ranger_camp", "Лагерь лесничих", CAMP.x, CAMP.y, 20.0, 30)
	add_area(&"mushroom_glade", "Грибная поляна", GLADE.x, GLADE.y, 20.0, 50)
	add_area(&"elven_ruins", "Эльфийские руины", RUINS.x, RUINS.y, 20.0, 60)
	add_area(&"gloom_marsh", "Гнилые топи", MARSH.x, MARSH.y, 26.0, 60)
	add_area(&"bandit_hideout", "Логово контрабандистов", HIDEOUT.x, HIDEOUT.y, 16.0, 50)
	add_area(&"wolf_rocks", "Волчьи скалы", DEN.x, DEN.y, 14.0, 50)
	map_pois = [
		{"pos": CAMP, "name": "Лагерь лесничих", "kind": &"town"},
		{"pos": GLADE, "name": "Грибная поляна", "kind": &"poi"},
		{"pos": RUINS, "name": "Эльфийские руины", "kind": &"dungeon"},
		{"pos": MARSH, "name": "Гнилые топи", "kind": &"boss"},
		{"pos": HIDEOUT, "name": "Логово контрабандистов", "kind": &"danger"},
		{"pos": DEN, "name": "Волчьи скалы", "kind": &"danger"},
	]


func _ambient_life() -> void:
	# fireflies drift between the trees everywhere in the playable forest
	var spots: Array[Vector2] = [Vector2(-20, 20), Vector2(30, -20), Vector2(-50, -60), Vector2(70, 10), Vector2(-80, 30), Vector2(10, 70),
		Vector2(-30, -90), Vector2(90, -50)]
	for p in spots:
		var n := Node3D.new()
		props_root.add_child(n)
		n.position = Vector3(p.x, ground(p.x, p.y) + 1.2, p.y)
		var e := Vfx.emitter(n, Color(0.75, 1.0, 0.45), 14, 0.08, 5.0, Vector3(0.25, 0.2, 0.25), Vector3(14, 1.4, 14))
		if e:
			e.gravity = Vector3.ZERO
