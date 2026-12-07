extends WorldBase
## Region 1 — «Изумрудные луга» (levels 1–10) with the village of Дубрава.
## Layout: village in the centre, sunny meadows to the north, windmill hill
## to the west, the orc raiders' camp to the east, the old crypt in the
## north-western forest and the ancient arena of the Dragon Lord beyond the
## river in the south.

const B := "res://assets/models/buildings/"
const N := "res://assets/models/nature/"
const D := "res://assets/models/dungeon/"
const BUILDING_SCALE := 8.0
const TOWN := Vector2(0, 0)
const DUNGEON_GATE := Vector2(9, 23)   ## arch to the farm dungeons
const ORC_CAMP := Vector2(78, -10)
const CRYPT := Vector2(-74, -74)
const ARENA := Vector2(0, 95)
const WINDMILL_HILL := Vector2(-64, 24)
# outer ring (the map grew from 260 to 340 m)
const WOLF_DEN := Vector2(106, -98)
const BANDIT_CAMP := Vector2(94, 102)
const SWAMP := Vector2(-104, 104)
const GRAVEYARD := Vector2(-126, -18)
const OUTPOST := Vector2(34, -124)
## 2.0 frontier: the region grew from 340 to 460 m; a ring of new zones
## (levels 6–8, after the dragon) lies between the old border and the new one.
const TROLL_FORD := Vector2(-186, 14)
const BONE_BARROW := Vector2(168, -168)
const STORM_PASS := Vector2(-46, -188)
const NOMAD_CAMP := Vector2(176, 158)
const PLAGUE_HOLLOW := Vector2(-168, 172)
const CRYSTAL_RIDGE := Vector2(190, -18)
const PLAY_EDGE := 218.0      ## beyond this only the decorative border forest

var _blockers: Array[Vector3] = []   ## x, z, radius of hand-placed structures


func river_z(x: float) -> float:
	return 50.0 + 6.0 * sin(x * 0.03 + 0.4)


func _init() -> void:
	rifts_enabled = true
	grass_amount = 1.0
	life_cfg = {"butterflies": 16, "motes": 26, "mote_color": Color(1.0, 0.96, 0.75)}


func _configure_terrain() -> void:
	region_id = &"emerald_meadows"
	music = &"music_meadow"
	terrain.size = 460.0
	terrain.border_start = 206.0
	terrain.chunks = 10
	terrain.seed_value = 4242
	terrain.river = river_z
	terrain.river_width = 5.0
	var rz := river_z(0.0)
	terrain.flats = [
		{"pos": TOWN, "radius": 34.0, "height": 1.2, "blend": 14.0},
		{"pos": ORC_CAMP, "radius": 15.0, "height": 5.0, "blend": 14.0},
		{"pos": CRYPT, "radius": 17.0, "height": 2.2, "blend": 10.0},
		{"pos": ARENA, "radius": 23.0, "height": 1.0, "blend": 8.0},
		{"pos": WINDMILL_HILL, "radius": 9.0, "height": 6.5, "blend": 16.0},
		{"pos": Vector2(0, rz - 11.0), "radius": 3.5, "height": 1.0, "blend": 5.0},
		{"pos": Vector2(0, rz + 11.0), "radius": 3.5, "height": 1.0, "blend": 5.0},
		{"pos": Vector2(70, river_z(70.0) - 11.0), "radius": 3.5, "height": 1.0, "blend": 5.0},
		{"pos": Vector2(70, river_z(70.0) + 11.0), "radius": 3.5, "height": 1.0, "blend": 5.0},
		{"pos": Vector2(-90, river_z(-90.0) - 11.0), "radius": 3.5, "height": 1.0, "blend": 5.0},
		{"pos": Vector2(-90, river_z(-90.0) + 11.0), "radius": 3.5, "height": 1.0, "blend": 5.0},
		{"pos": WOLF_DEN, "radius": 10.0, "height": 4.0, "blend": 14.0},
		{"pos": BANDIT_CAMP, "radius": 15.0, "height": 1.6, "blend": 12.0},
		{"pos": SWAMP, "radius": 22.0, "height": -0.45, "blend": 12.0},
		{"pos": SWAMP + Vector2(-8, 6), "radius": 4.0, "height": -1.5, "blend": 3.0},
		{"pos": SWAMP + Vector2(9, -5), "radius": 3.0, "height": -1.5, "blend": 3.0},
		{"pos": SWAMP + Vector2(2, 14), "radius": 3.5, "height": -1.5, "blend": 3.0},
		{"pos": GRAVEYARD, "radius": 14.0, "height": 3.0, "blend": 12.0},
		{"pos": OUTPOST, "radius": 13.0, "height": 6.0, "blend": 16.0},
		{"pos": TROLL_FORD, "radius": 16.0, "height": 0.4, "blend": 12.0},
		{"pos": BONE_BARROW, "radius": 14.0, "height": 7.0, "blend": 18.0},
		{"pos": STORM_PASS, "radius": 15.0, "height": 9.0, "blend": 20.0},
		{"pos": NOMAD_CAMP, "radius": 16.0, "height": 2.0, "blend": 12.0},
		{"pos": PLAGUE_HOLLOW, "radius": 20.0, "height": -0.4, "blend": 12.0},
		{"pos": PLAGUE_HOLLOW + Vector2(6, -5), "radius": 3.5, "height": -1.5, "blend": 3.0},
		{"pos": PLAGUE_HOLLOW + Vector2(-7, 6), "radius": 4.0, "height": -1.5, "blend": 3.0},
		{"pos": CRYSTAL_RIDGE, "radius": 14.0, "height": 5.0, "blend": 16.0},
	]
	terrain.paths = [
		PackedVector2Array([Vector2(0, -36), Vector2(0, 36)]),
		PackedVector2Array([Vector2(-36, 0), Vector2(36, 0)]),
		PackedVector2Array([Vector2(0, -36), Vector2(3, -52), Vector2(-2, -70), Vector2(-28, -80), Vector2(-58, -74)]),
		PackedVector2Array([Vector2(3, -52), Vector2(30, -62), Vector2(52, -42), Vector2(56, -8)]),
		PackedVector2Array([Vector2(36, 0), Vector2(56, -8), Vector2(66, -10)]),
		PackedVector2Array([Vector2(0, 36), Vector2(0, 74)]),
		PackedVector2Array([Vector2(-36, 0), Vector2(-50, 10), Vector2(-60, 20)]),
		# new roads to the outer zones
		PackedVector2Array([Vector2(52, -42), Vector2(78, -62), Vector2(96, -80)]),
		PackedVector2Array([Vector2(2, 38), Vector2(40, 40), Vector2(70, 40), Vector2(70, 66), Vector2(78, 84), Vector2(88, 96)]),
		PackedVector2Array([Vector2(-60, 20), Vector2(-90, 30), Vector2(-90, 64), Vector2(-86, 78), Vector2(-96, 96)]),
		PackedVector2Array([Vector2(-58, -74), Vector2(-90, -50), Vector2(-112, -26)]),
		PackedVector2Array([Vector2(30, -62), Vector2(34, -92), Vector2(34, -112)]),
		# frontier roads
		PackedVector2Array([Vector2(-112, -26), Vector2(-150, -10), Vector2(-176, 8)]),
		PackedVector2Array([Vector2(96, -80), Vector2(130, -128), Vector2(160, -158)]),
		PackedVector2Array([Vector2(34, -112), Vector2(0, -150), Vector2(-40, -176)]),
		PackedVector2Array([Vector2(88, 96), Vector2(130, 128), Vector2(166, 150)]),
		PackedVector2Array([Vector2(-96, 96), Vector2(-130, 140), Vector2(-158, 164)]),
		PackedVector2Array([Vector2(66, -10), Vector2(120, -14), Vector2(178, -18)]),
	]
	terrain.rock_zones = [{"pos": CRYPT, "radius": 14.0}, {"pos": ARENA, "radius": 19.0}, {"pos": WOLF_DEN, "radius": 9.0},
		{"pos": GRAVEYARD, "radius": 11.0}, {"pos": OUTPOST, "radius": 9.0},
		{"pos": BONE_BARROW, "radius": 11.0}, {"pos": STORM_PASS, "radius": 13.0}, {"pos": CRYSTAL_RIDGE, "radius": 12.0}]
	terrain.sand_zones = [{"pos": ORC_CAMP, "radius": 13.0}, {"pos": BANDIT_CAMP, "radius": 12.0}, {"pos": NOMAD_CAMP, "radius": 15.0}]
	spawn_point = Vector3(0, 0, 8)
	spawn_yaw = 0.0


func _build_layout() -> void:
	for st: Dictionary in Travel.stones(region_id):
		var sp: Vector2 = st["pos"]
		_blockers.append(Vector3(sp.x, sp.y, 4.0))
	_build_village()
	_build_countryside()
	_build_orc_camp()
	_build_crypt()
	_build_arena()
	_build_outer_zones()
	_build_frontier()
	_scatter_nature()
	_build_gameplay()
	_ambient_life()


# =================================================================== village
func _face_center(x: float, z: float, center := TOWN) -> float:
	return rad_to_deg(atan2(center.x - x, center.y - z))


func _building(file: String, x: float, z: float, yaw: float, scale := BUILDING_SCALE, radius := 6.0) -> Node3D:
	var n := place(B + file, x, z, yaw, scale, true)
	_blockers.append(Vector3(x, z, radius))
	return n


func _build_village() -> void:
	_building("building_church_red.gltf", 0, -21, _face_center(0, -21), BUILDING_SCALE, 7.0)
	_building("building_tavern_red.gltf", -18, -12, _face_center(-18, -12), BUILDING_SCALE, 7.0)
	_building("building_blacksmith_red.gltf", 18, -12, _face_center(18, -12), BUILDING_SCALE, 7.0)
	_building("building_market_red.gltf", 18, 14, _face_center(18, 14), BUILDING_SCALE, 8.0)
	_building("building_home_A_red.gltf", -16, 15, _face_center(-16, 15), BUILDING_SCALE, 5.0)
	_building("building_home_B_red.gltf", -26, 23, _face_center(-26, 23), BUILDING_SCALE, 5.5)
	_building("building_home_A_red.gltf", 26, 25, _face_center(26, 25), BUILDING_SCALE, 5.0)
	var t1 := _building("building_tower_A_red.gltf", -26, -26, 45, 6.5, 4.5)
	var t2 := _building("building_tower_A_red.gltf", 27, -26, -45, 6.5, 4.5)
	for t in [t1, t2]:
		if t:
			place(B + "flag_red.gltf", t.position.x, t.position.z, 0, 6.0, false, null, 14.5)
	place(B + "building_well_red.gltf", 0, 0, 0, 4.5, true)
	_blockers.append(Vector3(0, 0, 3.0))
	# alchemist's tent with bottles
	place(B + "tent.gltf", -25, 6, 90, 7.0, true)
	_blockers.append(Vector3(-25, 6, 4.0))
	place(B + "crate_A_big.gltf", -21.5, 4.6, 0, 5.0, true, null)
	for i in 3:
		place(D + ["bottle_A_brown.glb", "bottle_A_green.glb", "bottle_B_green.glb"][i], -21.5 + (i - 1) * 0.3, 4.6 + (i % 2) * 0.2, 0, 0.45, false, null, 1.05)
	# cherry trees on the square
	place(N + "CherryBlossom_1.gltf", -9, -8, 30, 0.6, false)
	place(N + "CherryBlossom_1.gltf", 8, -6, 200, 0.55, false)
	Vegetation.add_cylinder_collider(props_root, Vector3(-9, ground(-9, -8), -8), 0.6, 4.0)
	Vegetation.add_cylinder_collider(props_root, Vector3(8, ground(8, -6), -6), 0.6, 4.0)
	# props
	for p: Array in [["barrel.gltf", -12, -8, 5.0], ["barrel.gltf", -12.8, -6.8, 5.0], ["barrel.gltf", -11.5, -6.2, 5.0],
			["crate_A_big.gltf", 8.6, 11.0, 5.0], ["crate_B_small.gltf", 9.8, 10.2, 5.0], ["sack.gltf", 8.0, 12.4, 6.0],
			["sack.gltf", 9.2, 13.0, 6.0], ["wheelbarrow.gltf", 22, -5, 5.0], ["resource_lumber.gltf", 23, -8, 5.0],
			["bucket_water.gltf", 1.8, 2.4, 5.0], ["weaponrack.gltf", 30, 10, 6.0], ["target.gltf", 31, 14, 6.0], ["target.gltf", 28, 15.5, 6.0]]:
		place(B + String(p[0]), float(p[1]), float(p[2]), rng.randf_range(0, 360), float(p[3]), true)
	# fence ring with four gates
	_fence_ring(TOWN, 35.0, [0.0, 90.0, 180.0, 270.0], 9.0)
	# street lamps
	for lp: Vector2 in [Vector2(4, -12), Vector2(-4, 12), Vector2(12, 4), Vector2(-12, -4), Vector2(4, 30), Vector2(-4, -30), Vector2(30, -4), Vector2(-30, 4)]:
		add_torch(lp.x, lp.y)
	place(N + "Bush_Large_Flowers.gltf", -6, 22, 0, 0.8, false)
	place(N + "Bush_Large_Flowers.gltf", 6, -27, 90, 0.7, false)
	add_area(&"dubrava", "Деревня Дубрава", TOWN.x, TOWN.y, 34.0, 0)


func _fence_ring(center: Vector2, radius: float, gate_angles: Array, gate_half_width_deg: float) -> void:
	var path := B + "fence_wood_straight.gltf"
	var mesh := Vegetation.mesh_of(path, 0.0)
	var b := model_bounds(path)
	var scale := 4.0
	var seg_len := b.size.z * scale
	var count := int(TAU * radius / seg_len)
	var xfs: Array[Transform3D] = []
	for i in count:
		var a := TAU * (i + 0.5) / count
		var deg := rad_to_deg(a)
		var skip := false
		for g: float in gate_angles:
			if absf(angle_difference(deg_to_rad(deg), deg_to_rad(g))) < deg_to_rad(gate_half_width_deg):
				skip = true
		if skip:
			continue
		var x := center.x + cos(a) * radius
		var z := center.y + sin(a) * radius
		var tangent_yaw := rad_to_deg(-a)   # fence length runs along local +Z
		xfs.append(prop_xf(path, x, z, tangent_yaw, scale, -0.1))
		add_box_collision(Vector3(x, ground(x, z) + 1.0, z), Vector3(0.4, 2.0, seg_len), tangent_yaw)
	Vegetation.place(props_root, mesh, xfs, 140.0)


# =================================================================== countryside
func _build_countryside() -> void:
	var wm := _building("building_windmill_red.gltf", WINDMILL_HILL.x, WINDMILL_HILL.y - 2, 60, 7.0, 6.0)
	if wm:
		add_spinner(wm, "building_windmill_top_fan_red", 0.6)
	var wm2 := _building("building_windmill_red.gltf", -80, 40, 30, 6.5, 6.0)
	if wm2:
		add_spinner(wm2, "building_windmill_top_fan_red", 0.5)
	var wx := 30.0
	var mill := _building("building_watermill_red.gltf", wx, river_z(wx) - 8.5, 0, 7.0, 6.0)
	if mill:
		add_spinner(mill, "building_watermill_wheel_red", 0.8)
	var lm := _building("building_lumbermill_red.gltf", -44, -30, 120, 7.0, 6.0)
	if lm:
		add_spinner(lm, "building_lumbermill_saw_red", 4.0)
	for i in 3:
		place(B + "resource_lumber.gltf", -36 + i * 1.6, -26 - i * 0.8, 20, 5.0, true)
	# bridge over the river on the southern road
	var rz := river_z(0.0)
	var br := place(B + "building_bridge_A.gltf", 0, rz, 0, 9.0, false)
	if br:
		br.position.y = 1.05 - 0.25 * 9.0
		add_trimesh_collision(br)
	_blockers.append(Vector3(0, rz, 9.0))
	# farm fields with fences near the windmill
	_fence_ring(Vector2(-48, 34), 9.0, [300.0], 20.0)
	for i in 14:
		var fx := -48.0 + rng.randf_range(-6, 6)
		var fz := 34.0 + rng.randf_range(-6, 6)
		place(N + ["Flower_2_Group.gltf", "Flower_4_Group.gltf", "Plant_1_Big.gltf"][i % 3], fx, fz, rng.randf_range(0, 360), rng.randf_range(0.8, 1.1), false)
	_blockers.append(Vector3(-48, 34, 9.5))


# =================================================================== orc camp
func _build_orc_camp() -> void:
	var c := ORC_CAMP
	for i in 5:
		var a := deg_to_rad(40.0 + i * 64.0)
		var x := c.x + cos(a) * 9.0
		var z := c.y + sin(a) * 9.0
		place(B + "tent.gltf", x, z, _face_center(x, z, c), 7.0, true)
	add_fire(Vector3(c.x, ground(c.x, c.y) + 0.1, c.y), 1.3)
	for i in 8:
		var a2 := TAU * i / 8.0
		place(N + "Pebble_Round_1.gltf", c.x + cos(a2) * 1.3, c.y + sin(a2) * 1.3, rng.randf_range(0, 360), 2.2, false)
	place(B + "weaponrack.gltf", c.x + 4, c.y - 3, 30, 6.0, true)
	place(B + "target.gltf", c.x - 3, c.y + 5, 200, 6.0, true)
	place(D + "barrel_large.glb", c.x + 6, c.y + 4, 0, 0.8, true)
	place(D + "crates_stacked.glb", c.x + 11, c.y - 1, 15, 1.0, true)
	place(D + "banner_patternA_red.glb", c.x - 13, c.y - 4, 90, 1.3, false)
	place(D + "banner_patternA_red.glb", c.x - 13, c.y + 4, 90, 1.3, false)
	place(B + "flag_red.gltf", c.x, c.y - 12, 0, 8.0, false)
	_fence_ring(c, 15.5, [180.0, 300.0], 16.0)
	add_chest(&"orc_camp_chest", &"chest_common", 4, c.x + 8, c.y - 7, -60)
	_blockers.append(Vector3(c.x, c.y, 17.0))


# =================================================================== crypt
func _build_crypt() -> void:
	var c := CRYPT
	var y := ground(c.x, c.y)
	var tile_mesh := Vegetation.mesh_of(D + "floor_tile_large.glb", 0.0)
	var tiles: Array[Transform3D] = []
	for ix in 4:
		for iz in 4:
			var x := c.x - 6.0 + ix * 4.0
			var z := c.y - 6.0 + iz * 4.0
			if (ix + iz) % 5 == 4:
				continue   # missing tiles give a ruined look
			tiles.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.02, z)))
	Vegetation.place(props_root, tile_mesh, tiles, 120.0, false)
	# walls: north / south / west, east side has the entrance
	for i in 4:
		var off := -6.0 + i * 4.0
		place(D + "wall.glb", c.x + off, c.y - 8.5, 0, 1.0, true)
		if i != 2:
			place(D + "wall.glb", c.x + off, c.y + 8.5, 0, 1.0, true)
		else:
			place(D + "rubble_large.glb", c.x + off, c.y + 9.5, 10, 0.6, true)
		place(D + "wall.glb", c.x - 8.5, c.y + off, 90, 1.0, true)
	place(D + "wall.glb", c.x + 8.5, c.y - 6.0, 90, 1.0, true)
	place(D + "wall.glb", c.x + 8.5, c.y + 6.0, 90, 1.0, true)
	for corner: Vector2 in [Vector2(-8.5, -8.5), Vector2(8.5, -8.5), Vector2(-8.5, 8.5), Vector2(8.5, 8.5)]:
		place(D + "pillar.glb", c.x + corner.x, c.y + corner.y, 0, 1.0, true)
	place(D + "pillar_decorated.glb", c.x + 9.5, c.y - 2.5, 90, 1.0, true)
	place(D + "pillar_decorated.glb", c.x + 9.5, c.y + 2.5, 90, 1.0, true)
	# inner sanctum: stairs up to the guardian's chest
	place(D + "column.glb", c.x - 2, c.y - 4, 0, 1.2, true)
	place(D + "column.glb", c.x - 2, c.y + 4, 0, 1.2, true)
	place(D + "banner_patternA_red.glb", c.x - 7.9, c.y, 90, 1.0, false, null, 0.2)
	add_chest(&"crypt_guardian_chest", &"chest_crypt", 5, c.x - 5.5, c.y, 90, true, &"crypt_key")
	for tp: Vector2 in [Vector2(6, -6), Vector2(6, 6), Vector2(-6, -6), Vector2(-6, 6)]:
		add_torch(c.x + tp.x, c.y + tp.y, 1.6)
	# eerie mist
	var mist := Node3D.new()
	props_root.add_child(mist)
	mist.position = Vector3(c.x, y + 0.3, c.y)
	var m := Vfx.emitter(mist, Color(0.55, 0.6, 0.75, 0.35), 24, 1.6, 5.0, Vector3(0.3, 0.1, 0.0), Vector3(12, 0.3, 12))
	if m:
		m.gravity = Vector3.ZERO
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		place(N + "DeadTree_1.gltf", c.x + cos(a) * 21.0, c.y + sin(a) * 21.0, rng.randf_range(0, 360), rng.randf_range(0.8, 1.1), false)
		Vegetation.add_cylinder_collider(props_root, Vector3(c.x + cos(a) * 21.0, ground(c.x + cos(a) * 21.0, c.y + sin(a) * 21.0), c.y + sin(a) * 21.0), 0.5, 5.0)
	_blockers.append(Vector3(c.x, c.y, 22.0))


# =================================================================== arena
func _build_arena() -> void:
	var c := ARENA
	var y := ground(c.x, c.y)
	var tile_mesh := Vegetation.mesh_of(D + "floor_tile_large.glb", 0.0)
	var tiles: Array[Transform3D] = []
	for ix in range(-5, 5):
		for iz in range(-5, 5):
			var x := c.x + ix * 4.0 + 2.0
			var z := c.y + iz * 4.0 + 2.0
			if Vector2(x, z).distance_to(c) < 18.5:
				tiles.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.03, z)))
	Vegetation.place(props_root, tile_mesh, tiles, 160.0, false)
	for i in 12:
		var a := TAU * i / 12.0
		var x2 := c.x + cos(a) * 21.0
		var z2 := c.y + sin(a) * 21.0
		if absf(angle_difference(a, -PI * 0.5)) < 0.3:
			continue   # entrance on the north side
		if i % 4 == 1:
			place(D + "rubble_large.glb", x2, z2, rad_to_deg(-a), 0.7, true)
		elif i % 4 == 3:
			place(D + "column.glb", x2, z2, rng.randf_range(0, 90), 1.6, true)
		else:
			place(D + "pillar.glb", x2, z2, rad_to_deg(-a), 1.4, true)
	for i in 4:
		var a3 := TAU * i / 4.0 + PI * 0.25
		add_torch(c.x + cos(a3) * 16.0, c.y + sin(a3) * 16.0, 2.4)
	for i in 6:
		var a4 := TAU * i / 6.0 + 0.4
		place(N + ["Rock_Big_1.gltf", "Rock_Big_2.gltf"][i % 2], c.x + cos(a4) * 28.0, c.y + sin(a4) * 28.0, rng.randf_range(0, 360), rng.randf_range(0.9, 1.4), true)
	_blockers.append(Vector3(c.x, c.y, 27.0))


# =================================================================== outer ring
func _bridge(x: float) -> void:
	var rz := river_z(x)
	var br := place(B + "building_bridge_A.gltf", x, rz, rad_to_deg(atan(6.0 * 0.03 * cos(x * 0.03 + 0.4))) * -1.0, 9.0, false)
	if br:
		br.position.y = 1.05 - 0.25 * 9.0
		add_trimesh_collision(br)
	_blockers.append(Vector3(x, rz, 9.0))


func _build_outer_zones() -> void:
	_bridge(70.0)
	_bridge(-90.0)
	# --- Волчья чаща: a rocky den ringed by boulders and dead trees
	var w := WOLF_DEN
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		if absf(angle_difference(a, PI * 0.75)) < 0.45:
			continue   # opening towards the road
		place(N + ["Rock_Big_1.gltf", "Rock_Big_2.gltf", "Rock_Medium_1.gltf"][i % 3], w.x + cos(a) * 11.0, w.y + sin(a) * 11.0, rng.randf_range(0, 360), rng.randf_range(1.0, 1.6), true)
	for i in 5:
		var a2 := TAU * i / 5.0
		place(N + "DeadTree_1.gltf", w.x + cos(a2) * 6.0, w.y + sin(a2) * 6.0, rng.randf_range(0, 360), rng.randf_range(0.7, 1.0), false)
	place(D + "rubble_large.glb", w.x + 2, w.y - 1, 30, 0.6, true)
	add_chest(&"wolf_den_chest", &"chest_common", 4, w.x - 3, w.y + 2, 120)
	_blockers.append(Vector3(w.x, w.y, 12.0))
	# --- Разбойничий брод: tents, a fire, loot and a palisade
	var c := BANDIT_CAMP
	for i in 6:
		var a3 := deg_to_rad(20.0 + i * 55.0)
		var tx := c.x + cos(a3) * 9.5
		var tz := c.y + sin(a3) * 9.5
		place(B + "tent.gltf", tx, tz, _face_center(tx, tz, c), 7.0, true)
	add_fire(Vector3(c.x, ground(c.x, c.y) + 0.1, c.y), 1.2)
	for i in 8:
		var a4 := TAU * i / 8.0
		place(N + "Pebble_Round_1.gltf", c.x + cos(a4) * 1.3, c.y + sin(a4) * 1.3, rng.randf_range(0, 360), 2.2, false)
	place(B + "crate_A_big.gltf", c.x + 5, c.y + 3, 20, 5.0, true)
	place(B + "crate_B_small.gltf", c.x + 6, c.y + 4.4, 50, 5.0, true)
	place(D + "barrel_large.glb", c.x - 5, c.y + 4, 0, 0.8, true)
	place(B + "sack.gltf", c.x - 4, c.y - 4, 10, 6.0, false)
	place(B + "wheelbarrow.gltf", c.x + 3, c.y - 6, 60, 6.0, true)
	place(D + "coin_stack_small.glb", c.x - 1.5, c.y + 6, 0, 1.4, false)
	place(B + "weaponrack.gltf", c.x - 7, c.y - 1, 90, 6.0, true)
	_fence_ring(c, 16.0, [200.0], 18.0)
	add_chest(&"bandit_camp_chest", &"chest_common", 5, c.x + 1, c.y + 9, 180, true)
	_blockers.append(Vector3(c.x, c.y, 17.5))
	# --- Туманная топь: pools, reeds and dead trees under a low mist
	var sw := SWAMP
	for i in 10:
		var a5 := rng.randf() * TAU
		var r5 := rng.randf_range(10.0, 20.0)
		place(N + ["DeadTree_1.gltf", "TwistedTree_1.gltf"][i % 2], sw.x + cos(a5) * r5, sw.y + sin(a5) * r5, rng.randf_range(0, 360), rng.randf_range(0.7, 1.1), false)
	var mist := Node3D.new()
	props_root.add_child(mist)
	mist.position = Vector3(sw.x, terrain.water_level + 0.5, sw.y)
	var me := Vfx.emitter(mist, Color(0.6, 0.75, 0.6, 0.3), 26, 2.0, 6.0, Vector3(0.25, 0.05, 0.0), Vector3(20, 0.4, 20))
	if me:
		me.gravity = Vector3.ZERO
	# --- Заброшенный погост: broken columns, rubble and torches
	var g := GRAVEYARD
	for ix in 4:
		for iz in 3:
			var gx := g.x - 6.0 + ix * 4.0 + rng.randf_range(-0.6, 0.6)
			var gz := g.y - 4.0 + iz * 4.0 + rng.randf_range(-0.6, 0.6)
			if (ix + iz) % 3 == 0:
				place(D + "rubble_large.glb", gx, gz, rng.randf_range(0, 360), 0.35, true)
			else:
				place(D + "pillar.glb", gx, gz, rng.randf_range(-12, 12), 0.45, true, null, -0.2)
	place(D + "column.glb", g.x + 8, g.y - 7, 0, 1.3, true)
	place(D + "column.glb", g.x - 8, g.y + 7, 0, 1.1, true)
	add_torch(g.x + 9, g.y + 6, 1.6)
	add_torch(g.x - 9, g.y - 6, 1.6)
	for i in 5:
		var a6 := TAU * i / 5.0 + 0.5
		place(N + "DeadTree_1.gltf", g.x + cos(a6) * 15.0, g.y + sin(a6) * 15.0, rng.randf_range(0, 360), rng.randf_range(0.8, 1.1), false)
	add_chest(&"graveyard_chest", &"chest_crypt", 5, g.x, g.y + 1, 90)
	_blockers.append(Vector3(g.x, g.y, 15.0))
	# --- Северная застава: an orc watch post on a hill
	var o := OUTPOST
	_building("building_tower_A_red.gltf", o.x - 4, o.y - 3, 20, 6.0, 4.5)
	for i in 3:
		var a7 := deg_to_rad(60.0 + i * 70.0)
		place(B + "tent.gltf", o.x + cos(a7) * 8.0, o.y + sin(a7) * 8.0, _face_center(o.x + cos(a7) * 8.0, o.y + sin(a7) * 8.0, o), 6.5, true)
	add_fire(Vector3(o.x + 2, ground(o.x + 2, o.y + 2) + 0.1, o.y + 2), 1.0)
	place(B + "flag_red.gltf", o.x + 6, o.y - 6, 0, 8.0, false)
	_blockers.append(Vector3(o.x, o.y, 13.0))


# =================================================================== frontier (2.0)
func _build_frontier() -> void:
	# --- Тролличий брод: boulders, a broken cart and bones on the ford
	var t := TROLL_FORD
	for i in 8:
		var a := TAU * i / 8.0 + 0.3
		if absf(angle_difference(a, 0.0)) < 0.5:
			continue   # road opening to the east
		place(N + ["Rock_Big_1.gltf", "Rock_Big_2.gltf", "Rock_Medium_1.gltf"][i % 3], t.x + cos(a) * 13.0, t.y + sin(a) * 13.0, rng.randf_range(0, 360), rng.randf_range(1.2, 1.8), true)
	for i in 4:
		var a1 := TAU * i / 4.0 + 0.8
		place(N + "TwistedTree_1.gltf", t.x + cos(a1) * 8.0, t.y + sin(a1) * 8.0, rng.randf_range(0, 360), rng.randf_range(0.9, 1.2), false)
	place(B + "wheelbarrow.gltf", t.x + 3, t.y - 2, 130, 6.0, true)
	place(D + "rubble_large.glb", t.x - 3, t.y + 3, 70, 0.5, true)
	add_fire(Vector3(t.x, ground(t.x, t.y) + 0.1, t.y), 1.1)
	add_chest(&"troll_ford_chest", &"chest_common", 7, t.x - 5, t.y - 4, 30, true)
	_blockers.append(Vector3(t.x, t.y, 14.0))
	# --- Курган костей: a ring of pillars on a hill around a barrow mound
	var b := BONE_BARROW
	for i in 10:
		var a2 := TAU * i / 10.0
		var px := b.x + cos(a2) * 10.0
		var pz := b.y + sin(a2) * 10.0
		if i % 3 == 0:
			place(D + "rubble_large.glb", px, pz, rng.randf_range(0, 360), 0.4, true)
		else:
			place(D + "pillar.glb", px, pz, rng.randf_range(-10, 10), 0.55, true, null, -0.2)
	place(D + "column.glb", b.x, b.y, 0, 1.6, true)
	add_torch(b.x + 4, b.y + 4, 1.8)
	add_torch(b.x - 4, b.y - 4, 1.8)
	add_chest(&"bone_barrow_chest", &"chest_crypt", 8, b.x + 2, b.y - 3, 225, true)
	_blockers.append(Vector3(b.x, b.y, 12.0))
	# --- Грозовой перевал: standing stones with storm sparks
	var sp := STORM_PASS
	for i in 6:
		var a3 := TAU * i / 6.0 + 0.4
		var sx := sp.x + cos(a3) * 9.0
		var sz := sp.y + sin(a3) * 9.0
		place(D + "column.glb", sx, sz, rng.randf_range(0, 360), rng.randf_range(0.9, 1.3), true)
		var orb := Vfx.glow_ball(Color(0.55, 0.75, 1.0), 0.25, i % 2 == 0)
		props_root.add_child(orb)
		orb.position = Vector3(sx, ground(sx, sz) + 4.2, sz)
	for i in 6:
		var a4 := rng.randf() * TAU
		place(N + ["Rock_Big_1.gltf", "Rock_Big_2.gltf"][i % 2], sp.x + cos(a4) * 15.0, sp.y + sin(a4) * 15.0, rng.randf_range(0, 360), rng.randf_range(1.4, 2.0), true)
	var sparks := Node3D.new()
	props_root.add_child(sparks)
	sparks.position = Vector3(sp.x, ground(sp.x, sp.y) + 3.0, sp.y)
	var se := Vfx.emitter(sparks, Color(0.6, 0.8, 1.0), 18, 0.1, 1.6, Vector3(0, 1.2, 0), Vector3(14, 2.0, 14))
	if se:
		se.gravity = Vector3.ZERO
	add_chest(&"storm_pass_chest", &"chest_common", 7, sp.x + 3, sp.y + 2, 160, true)
	_blockers.append(Vector3(sp.x, sp.y, 13.0))
	# --- Стоянка кочевников: tents around a fire on sand
	var n := NOMAD_CAMP
	for i in 5:
		var a5 := deg_to_rad(30.0 + i * 62.0)
		var tx := n.x + cos(a5) * 10.0
		var tz := n.y + sin(a5) * 10.0
		place(B + "tent.gltf", tx, tz, _face_center(tx, tz, n), 7.0, true)
	add_fire(Vector3(n.x, ground(n.x, n.y) + 0.1, n.y), 1.3)
	place(B + "crate_A_big.gltf", n.x + 4, n.y - 3, 15, 5.0, true)
	place(B + "sack.gltf", n.x - 4, n.y + 2, 40, 6.0, false)
	place(D + "barrel_large.glb", n.x - 3, n.y - 4, 0, 0.8, true)
	place(B + "flag_red.gltf", n.x + 7, n.y + 6, 0, 8.0, false)
	add_chest(&"nomad_camp_chest", &"chest_common", 7, n.x + 1, n.y + 6, 200, true)
	_blockers.append(Vector3(n.x, n.y, 15.0))
	# --- Чумная низина: rotten pools, dead trees and green mist
	var ph := PLAGUE_HOLLOW
	for i in 9:
		var a6 := rng.randf() * TAU
		var r6 := rng.randf_range(9.0, 18.0)
		place(N + ["DeadTree_1.gltf", "TwistedTree_1.gltf"][i % 2], ph.x + cos(a6) * r6, ph.y + sin(a6) * r6, rng.randf_range(0, 360), rng.randf_range(0.8, 1.2), false)
	var mist := Node3D.new()
	props_root.add_child(mist)
	mist.position = Vector3(ph.x, terrain.water_level + 0.5, ph.y)
	var me := Vfx.emitter(mist, Color(0.55, 0.8, 0.35, 0.3), 24, 2.0, 6.0, Vector3(0.2, 0.05, 0.0), Vector3(18, 0.4, 18))
	if me:
		me.gravity = Vector3.ZERO
	add_chest(&"plague_hollow_chest", &"chest_crypt", 8, ph.x + 9, ph.y - 9, 315, true)
	# --- Хрустальный гребень: glowing crystals among boulders
	var cr := CRYSTAL_RIDGE
	var crystal := MeshKit.material(Color(0.55, 0.85, 1.0), 0.2, 0.15, 1.4)
	for i in 9:
		var a7 := TAU * i / 9.0 + 0.2
		var r7 := 6.0 + (i % 3) * 3.0
		var cx := cr.x + cos(a7) * r7
		var cz := cr.y + sin(a7) * r7
		var mi := MeshInstance3D.new()
		mi.mesh = MeshKit.gem()
		mi.material_override = crystal
		props_root.add_child(mi)
		var hgt := rng.randf_range(1.2, 2.6)
		var rot := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		mi.transform = Transform3D(rot * Basis.from_scale(Vector3(0.45, hgt, 0.45)), Vector3(cx, ground(cx, cz) + hgt * 0.35, cz))
		place(N + "Rock_Medium_1.gltf", cx + 1.4, cz - 1.0, rng.randf_range(0, 360), rng.randf_range(0.9, 1.3), true)
	var cl := OmniLight3D.new()
	cl.light_color = Color(0.55, 0.85, 1.0)
	cl.light_energy = 2.0
	cl.omni_range = 16.0
	cl.shadow_enabled = false
	props_root.add_child(cl)
	cl.position = Vector3(cr.x, ground(cr.x, cr.y) + 3.0, cr.y)
	add_chest(&"crystal_ridge_chest", &"chest_common", 8, cr.x - 2, cr.y + 2, 90, true)
	_blockers.append(Vector3(cr.x, cr.y, 14.0))


func gh_low(x: float, z: float) -> bool:
	return ground(x, z) < terrain.water_level + 0.15


# =================================================================== nature
func _forest_density(x: float, z: float) -> float:
	var edge := maxf(absf(x), absf(z))
	var d := 0.05
	d = maxf(d, 1.0 - smoothstep(30.0, 60.0, Vector2(x, z).distance_to(Vector2(-88, -62))))
	d = maxf(d, smoothstep(194.0, 208.0, edge))
	# the wolf thicket and the swamp edge are wooded too
	d = maxf(d, 0.6 * (1.0 - smoothstep(16.0, 34.0, Vector2(x, z).distance_to(WOLF_DEN))) * smoothstep(9.0, 14.0, Vector2(x, z).distance_to(WOLF_DEN)))
	d = maxf(d, 0.35 * (1.0 - smoothstep(20.0, 34.0, Vector2(x, z).distance_to(SWAMP))) * smoothstep(18.0, 22.0, Vector2(x, z).distance_to(SWAMP)))
	d = maxf(d, 0.75 * (1.0 - smoothstep(14.0, 30.0, Vector2(x, z).distance_to(Vector2(72, 72)))))
	d = maxf(d, 0.35 * (1.0 - smoothstep(10.0, 24.0, Vector2(x, z).distance_to(Vector2(58, 40)))))
	d = maxf(d, 0.5 * (1.0 - smoothstep(10.0, 22.0, Vector2(x, z).distance_to(Vector2(-60, 70)))))
	# meadows to the north stay open and sunny
	d *= 1.0 - 0.8 * (1.0 - smoothstep(18.0, 36.0, Vector2(x, z).distance_to(Vector2(10, -62))))
	return d


func _blocked(x: float, z: float, margin: float) -> bool:
	for bl in _blockers:
		if Vector2(x, z).distance_to(Vector2(bl.x, bl.y)) < bl.z + margin:
			return true
	if Vector2(x, z).distance_to(TOWN) < 37.0 + margin:
		return true
	if terrain.river_distance(x, z) < 7.0 + margin:
		return true
	if terrain.path_distance(x, z) < 2.6 + margin:
		return true
	return false


func _scatter_nature() -> void:
	var half := terrain.size * 0.5 - 2.0
	var dens := Settings.vegetation_density
	var lists := {}
	for key in ["common", "pine", "birch", "dead", "twisted", "bush", "bush_f", "rock_b", "rock_m", "grass", "grass_t", "flower1", "flower3", "clover", "fern", "mush"]:
		lists[key] = [] as Array[Transform3D]
	# trees
	var border_keep: float = [0.5, 0.75, 1.0, 1.0][clampi(Settings.quality, 0, 3)]
	var step := 5.5
	var x := -half
	while x < half:
		var z := -half
		while z < half:
			var px := x + rng.randf_range(-2.2, 2.2)
			var pz := z + rng.randf_range(-2.2, 2.2)
			var fd := _forest_density(px, pz)
			var keep_roll := rng.randf()
			# decorative border forest (outside the playable area) is thinned on weak presets
			var border := maxf(absf(px), absf(pz)) >= PLAY_EDGE
			if rng.randf() < fd and not _blocked(px, pz, 1.5):
				var h := ground(px, pz)
				var kind := "common"
				var r := rng.randf()
				if h > 9.0 or Vector2(px, pz).distance_to(Vector2(-88, -62)) < 45.0:
					kind = "pine" if r < 0.6 else ("dead" if r < 0.68 and Vector2(px, pz).distance_to(CRYPT) < 40.0 else "common")
				elif r < 0.15:
					kind = "birch"
				elif r < 0.18 and fd > 0.5:
					kind = "twisted"
				var s := rng.randf_range(0.85, 1.35)
				var yaw := rng.randf() * TAU   # drawn before the skip: identical random sequence on every preset
				if border and keep_roll > border_keep:
					z += step
					continue
				(lists[kind] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3.ONE * s), Vector3(px, h - 0.15, pz)))
				if maxf(absf(px), absf(pz)) < PLAY_EDGE:
					Vegetation.add_cylinder_collider(nature_root, Vector3(px, h, pz), 0.38 * s, 5.0)
			z += step
		x += step
	# rocks and bushes
	x = -half
	while x < half:
		var z2 := -half
		while z2 < half:
			var px2 := x + rng.randf_range(-3.0, 3.0)
			var pz2 := z2 + rng.randf_range(-3.0, 3.0)
			if not _blocked(px2, pz2, 0.5):
				var h2 := ground(px2, pz2)
				var rr := rng.randf()
				var edge := maxf(absf(px2), absf(pz2))
				if rr < (0.05 if edge < 135.0 else 0.25):
					var s2 := rng.randf_range(0.6, 1.3)
					var big := rng.randf() < 0.35
					(lists["rock_b" if big else "rock_m"] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * s2), Vector3(px2, h2 - 0.3, pz2)))
					if edge < PLAY_EDGE:
						Vegetation.add_cylinder_collider(nature_root, Vector3(px2, h2, pz2), (2.0 if big else 1.2) * s2, 2.5 * s2)
				elif rr < 0.22:
					var s3 := rng.randf_range(0.8, 1.4)
					(lists["bush_f" if rng.randf() < 0.4 else "bush"] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * s3), Vector3(px2, h2 - 0.1, pz2)))
			z2 += 8.0
		x += 8.0
	# ground cover: grass everywhere except roads, water and paved areas
	var gstep := 1.9 / sqrt(maxf(dens, 0.2))
	x = -half
	while x < half:
		var z3 := -half
		while z3 < half:
			var gx := x + rng.randf_range(-0.8, 0.8) * gstep
			var gz := z3 + rng.randf_range(-0.8, 0.8) * gstep
			z3 += gstep
			if maxf(absf(gx), absf(gz)) > PLAY_EDGE - 6.0:
				continue
			if terrain.river_distance(gx, gz) < 6.5 or terrain.path_distance(gx, gz) < 1.8:
				continue
			if Vector2(gx, gz).distance_to(ARENA) < 19.0 or Vector2(gx, gz).distance_to(CRYPT) < 10.0 or Vector2(gx, gz).distance_to(TOWN) < 4.0 \
					or Vector2(gx, gz).distance_to(BANDIT_CAMP) < 10.0 or gh_low(gx, gz):
				continue
			var gh := ground(gx, gz)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1))).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35))
			var roll := rng.randf()
			var forest := _forest_density(gx, gz) > 0.5
			if forest:
				if roll < 0.06:
					(lists["fern"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
				elif roll < 0.075:
					(lists["mush"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.02, gz)))
				elif roll < 0.4:
					(lists["grass"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
			else:
				if roll < 0.035:
					(lists["flower1" if rng.randf() < 0.5 else "flower3"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
				elif roll < 0.05:
					(lists["clover"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
				elif roll < 0.12:
					(lists["grass_t"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
				elif roll < 0.85:
					(lists["grass"] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, gh - 0.05, gz)))
		x += gstep
	var files := {"common": ["CommonTree_1", "CommonTree_2", "CommonTree_3"], "pine": ["Pine_1", "Pine_2"], "birch": ["Birch_2"], "dead": ["DeadTree_1"],
		"twisted": ["TwistedTree_1"], "bush": ["Bush_Common"], "bush_f": ["Bush_Common_Flowers", "Bush_Large_Flowers"], "rock_b": ["Rock_Big_1", "Rock_Big_2"],
		"rock_m": ["Rock_Medium_1", "Rock_Medium_2"], "grass": ["Grass_Common_Short"], "grass_t": ["Grass_Wispy_Tall"], "flower1": ["Flower_1_Group", "Flower_2_Group"],
		"flower3": ["Flower_3_Group", "Flower_4_Group"], "clover": ["Clover_1"], "fern": ["Fern_1"], "mush": ["Mushroom_Common", "Mushroom_RedCap"]}
	var ranges := {"common": 150.0, "pine": 150.0, "birch": 140.0, "dead": 120.0, "twisted": 150.0, "bush": 70.0, "bush_f": 70.0, "rock_b": 160.0, "rock_m": 90.0,
		"grass": 38.0, "grass_t": 38.0, "flower1": 50.0, "flower3": 50.0, "clover": 35.0, "fern": 40.0, "mush": 30.0}
	var winds := {"grass": 0.35, "grass_t": 0.45, "flower1": 0.3, "flower3": 0.3, "clover": 0.25, "fern": 0.25, "bush": 0.08, "bush_f": 0.08}
	for key: String in lists:
		var all: Array[Transform3D] = lists[key]
		var variants: Array = files[key]
		var shadows := not (key in ["grass", "grass_t", "clover", "mush", "fern", "flower1", "flower3"])
		# tree/bush shadows are the most expensive shadow casters: only on high presets
		if key in ["common", "pine", "birch", "dead", "twisted", "bush", "bush_f"] and Settings.quality < 2:
			shadows = false
		for vi in variants.size():
			var subset: Array[Transform3D] = []
			for i in range(vi, all.size(), variants.size()):
				subset.append(all[i])
			var wind: float = winds.get(key, 0.12)
			var mesh := Vegetation.mesh_of(N + String(variants[vi]) + ".gltf", wind)
			if key in ["grass", "grass_t", "clover", "fern", "flower1", "flower3"]:
				mesh = _force_foliage(mesh, wind)
			Vegetation.place(nature_root, mesh, subset, float(ranges[key]), shadows)


## Grass meshes are opaque in the source files; give them the wind shader too.
func _force_foliage(mesh: Mesh, wind: float) -> Mesh:
	if mesh == null:
		return null
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if m is StandardMaterial3D:
			var sm := ShaderMaterial.new()
			sm.shader = Vegetation.FOLIAGE_SHADER
			sm.set_shader_parameter(&"albedo_tex", (m as StandardMaterial3D).albedo_texture)
			sm.set_shader_parameter(&"tint", (m as StandardMaterial3D).albedo_color)
			sm.set_shader_parameter(&"wind_strength", wind)
			sm.set_shader_parameter(&"alpha_cut", 0.3)
			mesh.surface_set_material(s, sm)
	return mesh


# =================================================================== gameplay
func _build_gameplay() -> void:
	# townsfolk
	add_npc(&"elder", "Староста Мирон", "Глава деревни", &"mage",
		{"ears": 0, "gender": "male", "hair_style": 3, "hair_color": "dcdce8", "skin_color": "eab394", "body": "sturdy", "beard": 3, "outfit": 3, "brows": 1},
		-3, -13.5, 0, PackedStringArray(), "Добро пожаловать в Дубраву, путник. Нам очень нужна помощь.")
	add_npc(&"alchemist", "Алхимик Лира", "Зелья и травы", &"druid",
		{"ears": 0, "gender": "female", "hair_style": 2, "hair_color": "b5652b", "skin_color": "fde0cf", "eye_color": "3f8f3a", "accessory": 1, "paint": 3, "outfit": 1},
		-21, 7, 90, PackedStringArray(["shop_potions", "alchemy"]), "Травы лугов творят чудеса. Нужны зелья?")
	add_npc(&"blacksmith", "Кузнец Горан", "Кузница и улучшения", &"berserker",
		{"ears": 0, "gender": "male", "hair_style": 2, "hair_color": "2a1c14", "skin_color": "d69a72", "body": "sturdy", "beard": 1, "height": 2, "brows": 2},
		12, -7.5, -56, PackedStringArray(["forge"]), "Огонь горячий, молот тяжёлый. Что будем ковать?")
	add_npc(&"merchant", "Торговка Марфа", "Оружие и доспехи", &"archer",
		{"ears": 0, "gender": "female", "hair_style": 1, "hair_color": "e8c27a", "skin_color": "f4c8b0", "accessory": 4, "face": 2, "outfit": 3},
		10, 6.5, -123, PackedStringArray(["shop_gear"]), "Лучшие товары от Дубравы до самых гор!")
	add_npc(&"captain", "Капитан Борис", "Стража Дубравы", &"knight",
		{"ears": 0, "gender": "male", "hair_style": 1, "hair_color": "6b3a1e", "skin_color": "f4c8b0", "body": "athletic", "beard": 2, "height": 2, "show_helmet": false},
		28, 6.5, -90, PackedStringArray(), "Стража всегда начеку. Но против орков нас слишком мало.")
	add_npc(&"priestess", "Жрица Агния", "Благословения храма", &"mage",
		{"gender": "female", "hair_style": 0, "hair_color": "f2e3b5", "skin_color": "fde0cf", "eye_color": "8fd0ff", "accessory": 2, "face": 1, "ears": 1, "outfit": 0},
		5.0, -12.8, -15, PackedStringArray(["blessings"]), "Да хранит тебя свет. Подойди — я благословлю тебя на долгий путь.")
	var stash := StashChest.new()
	add_child(stash)
	stash.global_position = Vector3(-10.5, ground(-10.5, -6.5), -6.5)
	stash.rotation_degrees.y = 60.0
	# gates to the farm dungeons
	var portal := DungeonPortal.new()
	add_child(portal)
	portal.global_position = Vector3(DUNGEON_GATE.x, ground(DUNGEON_GATE.x, DUNGEON_GATE.y), DUNGEON_GATE.y)
	portal.rotation_degrees.y = _face_center(DUNGEON_GATE.x, DUNGEON_GATE.y) + 180.0
	# signposts so every service can be found from the square
	for sg: Array in [["Кузница", "ковка и улучшения", 14.5, -5.0, Color(1.0, 0.62, 0.3)],
			["Лавка", "оружие и доспехи", 12.5, 9.5, Color(1.0, 0.85, 0.4)],
			["Алхимик", "зелья и травы", -18.5, 10.0, Color(0.55, 1.0, 0.6)],
			["Склад", "хранилище вещей", -12.8, -3.8, Color(0.7, 0.85, 1.0)],
			["Храм", "благословения на час", 7.5, -9.8, Color(1.0, 0.95, 0.7)],
			["Подземелья", "прокачка по уровням", 5.0, 19.0, Color(0.78, 0.62, 1.0)]]:
		var sign := TownSign.create(String(sg[0]), String(sg[1]), sg[4])
		props_root.add_child(sign)
		var sx := float(sg[2])
		var sz := float(sg[3])
		sign.global_position = Vector3(sx, ground(sx, sz), sz)
		sign.rotation_degrees.y = _face_center(sx, sz)
	# monsters — inner meadows (levels 1–4)
	add_spawner(PackedStringArray(["emerald_slime"]), -4, -58, 5, 9.0, 1, 2)
	add_spawner(PackedStringArray(["emerald_slime", "berry_slime"]), 20, -72, 5, 9.0, 1, 2)
	add_spawner(PackedStringArray(["emerald_slime"]), -24, -44, 4, 8.0, 1, 2)
	add_spawner(PackedStringArray(["berry_slime"]), 40, -50, 4, 8.0, 2, 3)
	add_spawner(PackedStringArray(["emerald_slime", "berry_slime"]), -52, 18, 5, 9.0, 2, 3, {"strong_chance": 0.2})
	add_spawner(PackedStringArray(["emerald_slime", "berry_slime"]), 38, 28, 4, 8.0, 1, 2)
	add_spawner(PackedStringArray(["berry_slime", "emerald_slime"]), -38, 26, 4, 8.0, 2, 3)
	add_spawner(PackedStringArray(["spiky_slime", "berry_slime"]), 56, 40, 5, 10.0, 3, 4, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["orc_raider"]), ORC_CAMP.x, ORC_CAMP.y, 6, 10.0, 3, 4)
	add_spawner(PackedStringArray(["orc_raider"]), 50, -6, 3, 5.0, 3, 3)
	add_spawner(PackedStringArray(["orc_raider"]), 100, 10, 4, 8.0, 3, 4)
	add_spawner(PackedStringArray(["orc_warlord"]), ORC_CAMP.x + 6, ORC_CAMP.y - 2, 1, 1.0, 4, 4, {"fixed_tier": 2, "respawn_time": 90.0, "unique": true})
	add_spawner(PackedStringArray(["skeleton_warrior", "skeleton_warrior", "skeleton_mage"]), CRYPT.x + 2, CRYPT.y, 6, 6.0, 4, 5)
	add_spawner(PackedStringArray(["skeleton_warrior", "skeleton_mage", "skeleton_minion"]), -48, -92, 4, 7.0, 4, 5)
	add_spawner(PackedStringArray(["skeleton_warrior"]), CRYPT.x - 4, CRYPT.y, 1, 1.0, 5, 5, {"fixed_tier": 2, "respawn_time": 120.0, "bonus_drop": &"crypt_key"})
	# outer ring (levels 3–6)
	add_spawner(PackedStringArray(["wolf"]), 84, -66, 4, 9.0, 3, 4)
	add_spawner(PackedStringArray(["wolf"]), 120, -82, 5, 10.0, 3, 5)
	add_spawner(PackedStringArray(["wolf"]), 96, -118, 4, 9.0, 4, 5)
	add_spawner(PackedStringArray(["wolf"]), 132, -50, 4, 9.0, 3, 4)
	add_spawner(PackedStringArray(["alpha_wolf"]), WOLF_DEN.x, WOLF_DEN.y, 1, 1.0, 5, 5, {"fixed_tier": 2, "respawn_time": 100.0, "unique": true})
	add_spawner(PackedStringArray(["bandit_rogue", "bandit_brute"]), BANDIT_CAMP.x - 4, BANDIT_CAMP.y - 2, 5, 9.0, 4, 5)
	add_spawner(PackedStringArray(["bandit_rogue"]), 70, 78, 3, 6.0, 4, 4)
	add_spawner(PackedStringArray(["bandit_brute", "bandit_rogue"]), 118, 120, 4, 8.0, 4, 5)
	add_spawner(PackedStringArray(["bandit_rogue", "bandit_rogue", "bandit_brute"]), 124, 84, 4, 8.0, 4, 5)
	add_spawner(PackedStringArray(["bandit_chief"]), BANDIT_CAMP.x + 3, BANDIT_CAMP.y + 3, 1, 1.0, 6, 6, {"fixed_tier": 2, "respawn_time": 150.0, "unique": true})
	add_spawner(PackedStringArray(["spiky_slime", "berry_slime"]), SWAMP.x, SWAMP.y, 6, 14.0, 4, 6, {"elite_chance": 0.1})
	add_spawner(PackedStringArray(["skeleton_minion", "spiky_slime"]), SWAMP.x + 22, SWAMP.y - 18, 4, 8.0, 5, 6)
	add_spawner(PackedStringArray(["berry_slime", "spiky_slime"]), -128, 70, 4, 9.0, 4, 5)
	add_spawner(PackedStringArray(["skeleton_minion", "skeleton_rogue"]), GRAVEYARD.x, GRAVEYARD.y, 6, 10.0, 4, 5)
	add_spawner(PackedStringArray(["skeleton_rogue", "skeleton_mage"]), -112, -52, 4, 8.0, 5, 6)
	add_spawner(PackedStringArray(["skeleton_minion"]), -134, 14, 4, 8.0, 4, 5)
	add_spawner(PackedStringArray(["orc_raider"]), OUTPOST.x, OUTPOST.y, 5, 9.0, 4, 5)
	add_spawner(PackedStringArray(["orc_raider", "wolf"]), 4, -132, 4, 9.0, 4, 5)
	add_spawner(PackedStringArray(["emerald_slime", "berry_slime"]), -40, -128, 4, 9.0, 3, 4)
	# frontier (levels 6–8): the ring beyond the old border
	var t := TROLL_FORD
	add_spawner(PackedStringArray(["swamp_troll", "bog_wolf"]), t.x, t.y, 5, 10.0, 6, 7, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["bog_wolf"]), t.x + 18, t.y + 22, 4, 8.0, 6, 7)
	add_spawner(PackedStringArray(["mire_slime", "bog_wolf"]), t.x + 10, t.y - 34, 5, 10.0, 6, 7)
	add_spawner(PackedStringArray(["swamp_troll"]), t.x - 4, t.y + 4, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 150.0, "unique": true})
	var b := BONE_BARROW
	add_spawner(PackedStringArray(["ghoul_hound", "skeleton_warrior"]), b.x, b.y, 5, 9.0, 7, 8, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["ghoul_hound"]), b.x - 30, b.y + 14, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["skeleton_mage", "skeleton_rogue"]), b.x + 10, b.y + 36, 4, 9.0, 7, 8)
	add_spawner(PackedStringArray(["bone_ogre"]), b.x + 1, b.y + 1, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 180.0, "unique": true})
	var sp := STORM_PASS
	add_spawner(PackedStringArray(["storm_wisp", "cloud_wolf"]), sp.x, sp.y, 5, 10.0, 6, 7, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["cloud_wolf"]), sp.x + 40, sp.y + 6, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["storm_wisp"]), sp.x - 36, sp.y + 10, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["sky_guardian"]), sp.x + 2, sp.y - 2, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 150.0, "unique": true})
	var nc := NOMAD_CAMP
	add_spawner(PackedStringArray(["nomad_raider", "desert_jackal"]), nc.x, nc.y, 6, 10.0, 6, 7, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["desert_jackal"]), nc.x - 34, nc.y + 12, 5, 10.0, 6, 7)
	add_spawner(PackedStringArray(["nomad_raider"]), nc.x + 4, nc.y - 36, 4, 8.0, 6, 7)
	add_spawner(PackedStringArray(["nomad_raider"]), nc.x + 3, nc.y + 3, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 150.0, "unique": true})
	var ph := PLAGUE_HOLLOW
	add_spawner(PackedStringArray(["plague_ooze", "mire_slime"]), ph.x, ph.y, 6, 14.0, 7, 8, {"elite_chance": 0.1})
	add_spawner(PackedStringArray(["ghoul_hound", "plague_ooze"]), ph.x + 34, ph.y - 8, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["bog_witch"]), ph.x - 2, ph.y + 2, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 180.0, "unique": true})
	var cr := CRYSTAL_RIDGE
	add_spawner(PackedStringArray(["crystal_wolf", "shard_slime"]), cr.x, cr.y, 5, 10.0, 7, 8, {"elite_chance": 0.08})
	add_spawner(PackedStringArray(["shard_slime"]), cr.x - 22, cr.y + 40, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["crystal_wolf"]), cr.x - 18, cr.y - 44, 4, 9.0, 6, 7)
	add_spawner(PackedStringArray(["crystal_sentinel"]), cr.x + 2, cr.y, 1, 1.0, 8, 8, {"fixed_tier": 2, "respawn_time": 180.0, "unique": true})
	# wanderers between the old border and the frontier
	add_spawner(PackedStringArray(["wolf", "bog_wolf"]), -150, -120, 4, 10.0, 5, 6)
	add_spawner(PackedStringArray(["orc_raider", "bandit_brute"]), 150, 60, 4, 10.0, 5, 6)
	add_spawner(PackedStringArray(["skeleton_minion", "ghoul_hound"]), -160, 100, 4, 10.0, 5, 6)
	add_spawner(PackedStringArray(["desert_jackal", "wolf"]), 60, 176, 4, 10.0, 5, 6)
	add_spawner(PackedStringArray(["emerald_slime", "spiky_slime"]), 100, -176, 4, 10.0, 5, 6)
	add_spawner(PackedStringArray(["bandit_rogue", "nomad_raider"]), -70, 180, 4, 10.0, 5, 6)
	var boss := add_spawner(PackedStringArray(["dragon_lord"]), ARENA.x, ARENA.y + 4, 1, 0.0, 6, 6, {"boss": true, "fixed_tier": 0})
	boss.condition = func() -> bool: return not GameState.defeated_bosses.has(&"dragon_lord")
	# herbs for the alchemist
	for hp: Vector2 in [Vector2(-12, -48), Vector2(14, -50), Vector2(-8, -78), Vector2(26, -82), Vector2(40, -66), Vector2(-20, -62),
			Vector2(-58, 30), Vector2(-70, 14), Vector2(8, -88), Vector2(48, -30)]:
		add_herb(hp.x, hp.y)
	for hp2: Vector2 in [Vector2(92, -60), Vector2(128, -100), Vector2(-96, 92), Vector2(-118, 112), Vector2(-120, -40), Vector2(20, -118), Vector2(110, 70)]:
		add_herb(hp2.x, hp2.y)
	for hp3: Vector2 in [Vector2(-170, 30), Vector2(150, -150), Vector2(-60, -170), Vector2(160, 140), Vector2(-150, 160), Vector2(176, 10)]:
		add_herb(hp3.x, hp3.y)
	add_chest(&"windmill_chest", &"chest_common", 2, -70, 30, 40)
	# named places
	add_area(&"sunny_meadows", "Солнечные поляны", 8, -64, 26.0)
	add_area(&"windmill_hill", "Ветряной холм", WINDMILL_HILL.x, WINDMILL_HILL.y, 16.0)
	add_area(&"orc_camp", "Лагерь налётчиков", ORC_CAMP.x, ORC_CAMP.y, 18.0)
	add_area(&"old_crypt", "Старый склеп", CRYPT.x, CRYPT.y, 18.0, 40)
	add_area(&"ancient_arena", "Древняя арена", ARENA.x, ARENA.y, 24.0, 40)
	add_area(&"east_hills", "Восточные холмы", 58, 40, 18.0)
	add_area(&"wolf_den", "Волчья чаща", WOLF_DEN.x, WOLF_DEN.y, 24.0, 35)
	add_area(&"bandit_camp", "Разбойничий брод", BANDIT_CAMP.x, BANDIT_CAMP.y, 22.0, 35)
	add_area(&"misty_swamp", "Туманная топь", SWAMP.x, SWAMP.y, 24.0, 35)
	add_area(&"old_graveyard", "Заброшенный погост", GRAVEYARD.x, GRAVEYARD.y, 18.0, 35)
	add_area(&"north_outpost", "Северная застава", OUTPOST.x, OUTPOST.y, 18.0, 35)
	add_area(&"troll_ford", "Тролличий брод", TROLL_FORD.x, TROLL_FORD.y, 22.0, 60)
	add_area(&"bone_barrow", "Курган костей", BONE_BARROW.x, BONE_BARROW.y, 20.0, 60)
	add_area(&"storm_pass", "Грозовой перевал", STORM_PASS.x, STORM_PASS.y, 20.0, 60)
	add_area(&"nomad_camp", "Стоянка кочевников", NOMAD_CAMP.x, NOMAD_CAMP.y, 22.0, 60)
	add_area(&"plague_hollow", "Чумная низина", PLAGUE_HOLLOW.x, PLAGUE_HOLLOW.y, 24.0, 60)
	add_area(&"crystal_ridge", "Хрустальный гребень", CRYSTAL_RIDGE.x, CRYSTAL_RIDGE.y, 20.0, 60)
	map_pois = [
		{"pos": TOWN, "name": "Дубрава", "kind": &"town"},
		{"pos": DUNGEON_GATE, "name": "Подземелья", "kind": &"dungeon"},
		{"pos": Vector2(8, -64), "name": "Солнечные поляны", "kind": &"poi"},
		{"pos": WINDMILL_HILL, "name": "Ветряной холм", "kind": &"poi"},
		{"pos": ORC_CAMP, "name": "Лагерь налётчиков", "kind": &"danger"},
		{"pos": CRYPT, "name": "Старый склеп", "kind": &"dungeon"},
		{"pos": ARENA, "name": "Древняя арена", "kind": &"boss"},
		{"pos": Vector2(58, 40), "name": "Восточные холмы", "kind": &"poi"},
		{"pos": WOLF_DEN, "name": "Волчья чаща", "kind": &"danger"},
		{"pos": BANDIT_CAMP, "name": "Разбойничий брод", "kind": &"danger"},
		{"pos": SWAMP, "name": "Туманная топь", "kind": &"poi"},
		{"pos": GRAVEYARD, "name": "Заброшенный погост", "kind": &"dungeon"},
		{"pos": OUTPOST, "name": "Северная застава", "kind": &"danger"},
		{"pos": TROLL_FORD, "name": "Тролличий брод", "kind": &"danger"},
		{"pos": BONE_BARROW, "name": "Курган костей", "kind": &"danger"},
		{"pos": STORM_PASS, "name": "Грозовой перевал", "kind": &"danger"},
		{"pos": NOMAD_CAMP, "name": "Стоянка кочевников", "kind": &"danger"},
		{"pos": PLAGUE_HOLLOW, "name": "Чумная низина", "kind": &"danger"},
		{"pos": CRYSTAL_RIDGE, "name": "Хрустальный гребень", "kind": &"danger"},
	]



func _ambient_life() -> void:
	# butterflies over the meadows and fireflies near the river
	for p: Vector2 in [Vector2(6, -60), Vector2(-50, 30), Vector2(30, -70), Vector2(-14, 40)]:
		var n := Node3D.new()
		props_root.add_child(n)
		n.position = Vector3(p.x, ground(p.x, p.y) + 1.0, p.y)
		var e := Vfx.emitter(n, Color(1.0, 0.85, 0.4), 10, 0.12, 6.0, Vector3(0.3, 0.2, 0.2), Vector3(12, 1.0, 12))
		if e:
			e.gravity = Vector3.ZERO
	for i in 4:
		var fx := -40.0 + i * 26.0
		var n2 := Node3D.new()
		props_root.add_child(n2)
		n2.position = Vector3(fx, terrain.water_level + 0.8, river_z(fx))
		var e2 := Vfx.emitter(n2, Color(0.75, 1.0, 0.5), 10, 0.08, 4.0, Vector3(0, 0.15, 0), Vector3(10, 0.6, 5))
		if e2:
			e2.gravity = Vector3.ZERO
