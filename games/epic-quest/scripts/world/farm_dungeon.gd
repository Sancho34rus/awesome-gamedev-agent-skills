extends WorldBase
## Farm dungeon: a round underground hall. Monsters of the chosen tier walk
## out of four gates and go straight for the hero; each one comes back a few
## seconds after it dies. The hall is never part of the save: the game keeps
## the spot outside where the hero entered, so loading always starts there.

## 1.8.1: the hall is ~2.5x larger (radius 24 -> 38 m)
const HALL_RADIUS := 38.0
const GATE_RADIUS := 35.0
const EXIT_POS := Vector2(0, 31)
## more room, a few more monsters on the floor at once
const COUNT_MULT := 1.35
const SUMMON_RADIUS := 16.0
const GATE_ANGLES := [45.0, 135.0, 225.0, 315.0]

var is_dungeon := true
var tier: Dictionary = {}
var map_title := ""
var run_kills := 0
var run_xp := 0
var spawner: EnemySpawner
var exit_portal: DungeonPortal
var _outside_pos := Vector3.INF
var _xp_level := 0
var _xp_value := 0


func _ready() -> void:
	tier = FarmDungeons.get_tier(GameState.farm_tier)
	if tier.is_empty():
		tier = FarmDungeons.TIERS[0]
		GameState.farm_tier = tier["id"]
	map_title = "Подземелье " + FarmDungeons.title(tier)
	region_id = &"farm_dungeon"
	music = &"music_boss" if int(tier["min_level"]) >= 10 else &"music_forest"
	var outside_region := GameState.current_region
	super._ready()
	# the hall is not a region: saves keep the outside region and position
	GameState.current_region = outside_region
	_xp_level = GameState.level
	_xp_value = GameState.xp
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.xp_changed.connect(_on_xp_changed)
	get_tree().create_timer(1.2).timeout.connect(_announce)


func _announce() -> void:
	var lv: Vector2i = tier["levels"]
	EventBus.notify.emit("%s · монстры ур. %d–%d. Встаньте в центре и включите автобой!" % [FarmDungeons.title(tier), lv.x, lv.y], tier["color"])


func _configure_terrain() -> void:
	terrain.size = 140.0
	terrain.seed_value = 4242
	terrain.base_height = 1.0
	terrain.hill_amp = 0.25
	terrain.border_start = HALL_RADIUS + 5.0
	terrain.border_height = 26.0
	terrain.water_level = -50.0
	terrain.flats = [{"pos": Vector2.ZERO, "radius": HALL_RADIUS + 2.0, "height": 1.0, "blend": 3.0}]
	var col: Color = tier["color"]
	terrain_colors = {
		"grass_a": Color(0.22, 0.21, 0.2), "grass_b": Color(0.28, 0.26, 0.24), "dry_col": Color(0.25, 0.23, 0.21),
		"path_col": Color(0.3, 0.28, 0.25), "rock_col": Color(0.27, 0.26, 0.27).lerp(col, 0.06),
		"sand_col": Color(0.3, 0.28, 0.25), "flower_col": col.darkened(0.55),
	}
	spawn_point = Vector3(0, 0, 5)
	spawn_yaw = 0.0


func _tune_environment() -> void:
	var col: Color = tier["color"]
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.015, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.7).lerp(col, 0.25)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.fog_light_color = col.darkened(0.7)
	env.fog_density = 0.018
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	env.volumetric_fog_albedo = col.lerp(Color.WHITE, 0.6)
	env.adjustment_saturation = 1.05
	sun.light_color = Color(0.85, 0.88, 1.0).lerp(col, 0.2)
	sun.light_energy = 0.55
	sun.rotation_degrees = Vector3(-68, -25, 0)


func _build_layout() -> void:
	var D := "res://assets/models/dungeon/"
	var y := ground(0, 0)
	var col: Color = tier["color"]
	# floor tiles in the middle of the hall
	var tile_mesh := Vegetation.mesh_of(D + "floor_tile_large.glb", 0.0)
	var tiles: Array[Transform3D] = []
	for ix in range(-8, 9):
		for iz in range(-8, 9):
			var p := Vector2(ix * 4.0, iz * 4.0)
			if p.length() > HALL_RADIUS - 4.0:
				continue
			tiles.append(Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.02, p.y)))
	Vegetation.place(props_root, tile_mesh, tiles, 120.0, false)
	# round wall with four gates, collision all around
	var wall_mesh := Vegetation.mesh_of(D + "wall.glb", 0.0)
	var walls: Array[Transform3D] = []
	var n := int(round(TAU * HALL_RADIUS / 4.0))
	var seg := TAU * HALL_RADIUS / n
	for i in n:
		var a := TAU * i / n
		var deg := rad_to_deg(a)
		var gate := false
		for ga: float in GATE_ANGLES:
			if absf(angle_difference(a, deg_to_rad(ga))) < TAU / n * 0.75:
				gate = true
		var pos := Vector3(cos(a) * HALL_RADIUS, y, sin(a) * HALL_RADIUS)
		var bs := Basis(Vector3.UP, -a - PI * 0.5) * Basis.from_scale(Vector3(seg / 4.0, 1.0, 1.0))
		add_box_collision(pos + Vector3.UP * 3.0 + Vector3(cos(a), 0, sin(a)) * 0.6, Vector3(seg + 0.3, 6.0, 1.2), rad_to_deg(-a - PI * 0.5))
		if gate:
			continue
		walls.append(Transform3D(bs, pos))
		walls.append(Transform3D(bs, pos + Vector3.UP * 4.0))
		if i % 3 == 0:
			place(D + "pillar.glb", cos(a) * (HALL_RADIUS - 0.6), sin(a) * (HALL_RADIUS - 0.6), -deg - 90.0, 1.0, false)
	Vegetation.place(props_root, wall_mesh, walls, 160.0, true)
	for ga2: float in GATE_ANGLES:
		_build_gate(deg_to_rad(ga2), col)
	# torches along the wall
	for ta: float in [0.0, 25.0, 65.0, 115.0, 155.0, 180.0, 205.0, 245.0, 295.0, 335.0]:
		var r := deg_to_rad(ta)
		add_torch(cos(r) * (HALL_RADIUS - 1.6), sin(r) * (HALL_RADIUS - 1.6), 2.0)
	# rubble, barrels and banners by the walls (the middle stays clear)
	for d: Array in [[D + "rubble_large.glb", 20.0, 0.7], [D + "rubble_large.glb", 160.0, 0.6], [D + "barrel_large.glb", 200.0, 0.8],
			[D + "crates_stacked.glb", 340.0, 1.0], [D + "rubble_large.glb", 265.0, 0.5], [D + "barrel_large.glb", 75.0, 0.8],
			[D + "crates_stacked.glb", 100.0, 0.9], [D + "rubble_large.glb", 190.0, 0.7], [D + "barrel_large.glb", 300.0, 0.8],
			[D + "rubble_large.glb", 120.0, 0.55], [D + "barrel_large.glb", 240.0, 0.75], [D + "crates_stacked.glb", 10.0, 0.9]]:
		var r2 := deg_to_rad(float(d[1]))
		place(String(d[0]), cos(r2) * (HALL_RADIUS - 2.4), sin(r2) * (HALL_RADIUS - 2.4), float(d[1]), float(d[2]), true)
	for ba: float in [30.0, 60.0, 120.0, 150.0, 210.0, 240.0, 300.0, 330.0]:
		var r3 := deg_to_rad(ba)
		place(D + "banner_patternA_red.glb", cos(r3) * (HALL_RADIUS - 0.9), sin(r3) * (HALL_RADIUS - 0.9), -ba - 90.0, 1.3, false)
	# glowing rune circle in the centre
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 5.6
	tm.outer_radius = 6.0
	tm.rings = 48
	tm.ring_segments = 4
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = col
	rm.emission_enabled = true
	rm.emission = col
	rm.emission_energy_multiplier = 1.4
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.position = Vector3(0, y + 0.06, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props_root.add_child(ring)
	# a wide, dimmer outer circle: marks the fighting floor of the big hall
	var ring2 := ring.duplicate() as MeshInstance3D
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 21.6
	tm2.outer_radius = 22.0
	tm2.rings = 96
	tm2.ring_segments = 4
	ring2.mesh = tm2
	var rm2 := rm.duplicate() as StandardMaterial3D
	rm2.emission_energy_multiplier = 0.7
	rm2.albedo_color = col.darkened(0.25)
	ring2.material_override = rm2
	props_root.add_child(ring2)
	# exit portal by the south wall
	exit_portal = DungeonPortal.new()
	exit_portal.is_exit = true
	exit_portal.accent = Color(0.5, 0.85, 1.0)
	add_child(exit_portal)
	exit_portal.global_position = Vector3(EXIT_POS.x, ground(EXIT_POS.x, EXIT_POS.y), EXIT_POS.y)
	exit_portal.rotation.y = PI
	# the monsters
	var gates := PackedVector3Array()
	for ga3: float in GATE_ANGLES:
		var r4 := deg_to_rad(ga3)
		gates.append(Vector3(cos(r4), 0, sin(r4)) * GATE_RADIUS)
	# summoning circles between the gates: in the big hall monsters also rise
	# from the floor, so waves reach the centre quickly
	var circles := PackedVector3Array()
	for ca: float in [0.0, 90.0, 180.0, 270.0]:
		var r5 := deg_to_rad(ca)
		var cp := Vector3(cos(r5), 0, sin(r5)) * SUMMON_RADIUS
		if Vector2(cp.x, cp.z).distance_to(EXIT_POS) < 6.0:
			cp = Vector3(cos(r5), 0, sin(r5)) * (SUMMON_RADIUS - 9.0)
		circles.append(cp)
		_build_summon_circle(cp, col)
	var lv: Vector2i = tier["levels"]
	spawner = add_spawner(PackedStringArray(tier["monsters"]), 0, 0, int(round(int(tier["count"]) * COUNT_MULT)), 2.0, lv.x, lv.y,
		{"farm": true, "gates": gates, "respawn_time": float(tier["respawn"]), "hunt_radius": 90.0,
		"strong_chance": 0.16, "elite_chance": 0.05, "rare_chance": 0.02})
	spawner.summon_points = circles
	map_pois = [{"pos": EXIT_POS, "name": "Выход", "kind": &"town"}]
	for g: Vector3 in gates:
		map_pois.append({"pos": Vector2(g.x, g.z), "name": "Врата", "kind": &"danger"})
	for cp2: Vector3 in circles:
		map_pois.append({"pos": Vector2(cp2.x, cp2.z), "name": "Круг призыва", "kind": &"danger"})


func _build_summon_circle(p: Vector3, col: Color) -> void:
	var y := ground(p.x, p.z)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.7
	tm.outer_radius = 2.0
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.55, 1.0).lerp(col, 0.4)
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 1.1
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props_root.add_child(ring)
	ring.global_position = Vector3(p.x, y + 0.07, p.z)
	var e := Vfx.emitter(props_root, m.albedo_color, 6, 0.08, 1.4, Vector3(0, 0.5, 0), Vector3(1.4, 0.1, 1.4))
	if e:
		e.global_position = Vector3(p.x, y + 0.2, p.z)


func _build_gate(a: float, col: Color) -> void:
	var D := "res://assets/models/dungeon/"
	var c := Vector2(cos(a), sin(a))
	var tangent := Vector2(-sin(a), cos(a))
	for s: float in [-1.0, 1.0]:
		var p := c * (HALL_RADIUS - 0.4) + tangent * s * 2.5
		place(D + "pillar_decorated.glb", p.x, p.y, -rad_to_deg(a) - 90.0, 1.2, true)
	# dark tunnel mouth glowing in the tier colour
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.4, 4.6)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.03)
	m.emission_enabled = true
	m.emission = col.darkened(0.5)
	m.emission_energy_multiplier = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props_root.add_child(q)
	var p2 := c * (HALL_RADIUS + 0.9)
	q.global_position = Vector3(p2.x, ground(p2.x, p2.y) + 2.3, p2.y)
	q.rotation.y = -a - PI * 0.5
	var e := Vfx.emitter(props_root, col, 10, 0.12, 1.8, Vector3(0, 0.4, 0), Vector3(1.6, 0.3, 0.6))
	if e:
		var p3 := c * (HALL_RADIUS - 1.0)
		e.global_position = Vector3(p3.x, ground(p3.x, p3.y) + 0.3, p3.y)
	var p4 := c * (HALL_RADIUS - 1.2)
	add_fire(Vector3(p4.x + tangent.x * 3.6, ground(p4.x, p4.y), p4.y + tangent.y * 3.6), 0.6)


## Painted hall plan for the minimap and the map window.
func map_texture(res := 256) -> ImageTexture:
	if _map_tex:
		return _map_tex
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var col: Color = tier["color"]
	for py in res:
		for px in res:
			var x := -terrain.size * 0.5 + (px + 0.5) / res * terrain.size
			var z := -terrain.size * 0.5 + (py + 0.5) / res * terrain.size
			var d := Vector2(x, z).length()
			var c := Color(0.04, 0.04, 0.05)
			if d < HALL_RADIUS:
				var tile := (int(floor(x / 4.0)) + int(floor(z / 4.0))) % 2 == 0
				c = Color(0.36, 0.34, 0.31) if tile else Color(0.32, 0.3, 0.28)
				if absf(d - 5.8) < 0.4 or absf(d - 21.8) < 0.4:
					c = col
			elif d < HALL_RADIUS + 1.4:
				c = Color(0.55, 0.53, 0.5)
				var a := atan2(z, x)
				for ga: float in GATE_ANGLES:
					if absf(angle_difference(a, deg_to_rad(ga))) < 0.12:
						c = col.darkened(0.3)
			img.set_pixel(px, py, c)
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


func _spawn_player() -> void:
	_outside_pos = GameState.position
	GameState.position = Vector3.INF
	super._spawn_player()
	GameState.position = _outside_pos
	# autosaves keep working but always store the spot outside
	SaveManager.position_provider = func() -> Variant: return _outside_pos


## Falling here sends the hero back outside (no endless death loop in a
## hall full of monsters).
func respawn_player() -> void:
	var p := spawn_point
	p.y = ground(p.x, p.z) + 0.3
	player.respawn(p)
	FarmDungeons.leave()


func _on_enemy_killed(_id: StringName, _family: StringName, _pos: Vector3, _level: int, _tier: int) -> void:
	run_kills += 1


func _on_xp_changed(xp: int, _needed: int) -> void:
	var gained := 0
	if GameState.level == _xp_level:
		gained = xp - _xp_value
	else:
		gained = Progression.xp_to_next(_xp_level) - _xp_value
		for l in range(_xp_level + 1, GameState.level):
			gained += Progression.xp_to_next(l)
		gained += xp
	run_xp += maxi(gained, 0)
	_xp_level = GameState.level
	_xp_value = xp
