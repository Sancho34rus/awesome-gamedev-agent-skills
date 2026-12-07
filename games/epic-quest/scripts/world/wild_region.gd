class_name WildRegion
extends WorldBase
## Shared builder for the high-level regions (desert, ice mountains, hell).
## A region script fills `cfg` in _region_config(): terrain and colours, the
## camp with its NPCs, a list of places (each built in one of several styles),
## monster camps, the boss arena, vegetation and ambient particles. The base
## turns it into terrain, props, paths between the camp and every place,
## spawners, herbs, areas, chests, a dungeon gate, signs and map markers.

const N := "res://assets/models/nature/"
const B := "res://assets/models/buildings/"
const D := "res://assets/models/dungeon/"

var cfg: Dictionary = {}
var play_edge := 130.0
## 2.0: every wild region is 25 % wider; the new outer ring (beyond the old
## play edge `_core_half`) gets its own, slightly stronger monster packs.
const WILD_GROWTH := 1.25
var _core_half := 134.0
var _blockers: Array[Vector3] = []    ## x, z, radius — kept free of trees and rocks
var _clearings: Array[Vector3] = []


## Overridden by each region: returns the layout dictionary (see the keys used below).
func _region_config() -> Dictionary:
	return {}


func _camp() -> Vector2:
	return cfg.get("camp", {}).get("pos", Vector2.ZERO)


func _places() -> Array:
	return cfg.get("places", [])


func place_by_id(id: StringName) -> Dictionary:
	for p: Dictionary in _places():
		if StringName(p["id"]) == id:
			return p
	return {}


# =================================================================== terrain & environment
func _configure_terrain() -> void:
	cfg = _region_config()
	rifts_enabled = true
	grass_amount = float(cfg.get("grass", 0.0))
	life_cfg = cfg.get("life", {})
	_core_half = float(cfg.get("size", 320.0)) * 0.5 - 26.0
	terrain.size = float(cfg.get("size", 320.0)) * WILD_GROWTH
	terrain.border_start = terrain.size * 0.5 - 24.0
	play_edge = terrain.border_start - 2.0
	terrain.chunks = 10
	terrain.seed_value = int(cfg.get("seed", 777))
	terrain.hill_amp = float(cfg.get("hill", 6.0))
	terrain.border_height = float(cfg.get("border_height", 28.0))
	has_water = bool(cfg.get("water", false))
	terrain.water_level = float(cfg.get("water_level", -0.9))
	var camp := _camp()
	var flats: Array[Dictionary] = [{"pos": camp, "radius": 20.0, "height": 1.6, "blend": 12.0}]
	var paths: Array[PackedVector2Array] = []
	var rocks: Array[Dictionary] = []
	var sands: Array[Dictionary] = []
	_clearings.append(Vector3(camp.x, camp.y, 24.0))
	_blockers.append(Vector3(camp.x, camp.y, 19.0))
	for p: Dictionary in _places():
		var pos: Vector2 = p["pos"]
		var r := float(p.get("radius", 16.0))
		flats.append({"pos": pos, "radius": r + 2.0, "height": float(p.get("height", 2.0)), "blend": 12.0})
		if String(p.get("style", "")) == "pools":
			for i in 4:
				var a := TAU * i / 4.0 + 0.5
				flats.append({"pos": pos + Vector2(cos(a), sin(a)) * r * 0.5, "radius": r * 0.22, "height": terrain.water_level - 0.8, "blend": 3.5})
		_clearings.append(Vector3(pos.x, pos.y, r + 4.0))
		if p.get("rock", false):
			rocks.append({"pos": pos, "radius": r})
		if p.get("sand", false):
			sands.append({"pos": pos, "radius": r})
		# a road from the camp with a gentle bend
		var dir := (pos - camp)
		var mid := camp + dir * 0.5 + dir.orthogonal().normalized() * dir.length() * 0.12 * (1.0 if int(p.get("bend", 1)) > 0 else -1.0)
		var start := camp + dir.normalized() * 16.0
		var stop := pos - dir.normalized() * (r + 2.0)
		paths.append(PackedVector2Array([start, mid, stop]))
	for extra: Dictionary in cfg.get("extra_flats", []):
		flats.append(extra)
	terrain.flats = flats
	terrain.paths = paths
	terrain.rock_zones = rocks
	terrain.sand_zones = sands
	terrain_colors = (cfg.get("colors", {}) as Dictionary).duplicate()
	var env_cfg: Dictionary = cfg.get("env", {})
	terrain_colors["cloud_shadow"] = 0.28 * clampf(float(env_cfg.get("day", 1.0)), 0.3, 1.0) * float(env_cfg.get("clouds", 0.8))
	terrain_colors["glitter"] = float(cfg.get("glitter", 0.0))
	map_colors = cfg.get("map_colors", {})
	water_colors = cfg.get("water_colors", {})
	map_tint = cfg.get("map_tint", Color.WHITE)
	spawn_point = Vector3(camp.x, 0.0, camp.y + 9.0)
	spawn_yaw = 0.0
	for st: Dictionary in Travel.stones(region_id):
		var sp: Vector2 = st["pos"]
		_blockers.append(Vector3(sp.x, sp.y, 4.0))


func _tune_environment() -> void:
	var e: Dictionary = cfg.get("env", {})
	env.fog_light_color = e.get("fog", Color(0.72, 0.84, 0.98))
	env.fog_density = float(e.get("fog_density", 0.005))
	env.fog_sky_affect = float(e.get("fog_sky", 0.35))
	env.ambient_light_color = e.get("ambient", Color(1, 1, 1))
	env.ambient_light_energy = float(e.get("ambient_energy", 0.85))
	env.adjustment_saturation = float(e.get("saturation", 1.1))
	env.adjustment_contrast = float(e.get("contrast", 1.06))
	env.tonemap_exposure = float(e.get("exposure", 1.05))
	env.volumetric_fog_albedo = e.get("vol_fog", Color(0.95, 0.95, 1.0))
	env.volumetric_fog_density = float(e.get("vol_fog_density", 0.01))
	env.glow_intensity = float(e.get("glow", 0.6))
	sun.light_color = e.get("sun", Color(1.0, 0.95, 0.86))
	sun.light_energy = float(e.get("sun_energy", 1.3))
	sun.rotation_degrees = e.get("sun_rot", Vector3(-48, -32, 0))
	var sky_mat := env.sky.sky_material as ShaderMaterial
	if sky_mat:
		sky_mat.set_shader_parameter(&"sunset_amount", float(e.get("sunset", 0.12)))
		sky_mat.set_shader_parameter(&"cloud_cover", float(e.get("clouds", 0.42)))
		if e.has("day"):
			sky_mat.set_shader_parameter(&"day_amount", float(e["day"]))


# =================================================================== layout
func _build_layout() -> void:
	_build_camp()
	for p: Dictionary in _places():
		_build_place(p)
	for d: Array in cfg.get("decor", []):   # [file, x, z, scale]
		var dx := float(d[1])
		var dz := float(d[2])
		place(String(d[0]), dx, dz, rng.randf_range(0, 360), float(d[3]), false)
		Vegetation.add_cylinder_collider(props_root, Vector3(dx, ground(dx, dz), dz), 0.4 * float(d[3]), 4.0)
		_blockers.append(Vector3(dx, dz, 2.5))
	_scatter_flora()
	_build_gameplay()
	_ambient()


func _face(x: float, z: float, center: Vector2) -> float:
	return rad_to_deg(atan2(center.x - x, center.y - z))


func _build_camp() -> void:
	var c := _camp()
	var camp: Dictionary = cfg.get("camp", {})
	var tent := String(camp.get("tent", B + "tent.gltf"))
	for i in 5:
		var a := deg_to_rad(205.0 + i * 36.0)
		var x := c.x + cos(a) * 13.0
		var z := c.y + sin(a) * 13.0
		place(tent, x, z, _face(x, z, c), 7.0, true)
	add_fire(Vector3(c.x - 2, ground(c.x - 2, c.y - 3) + 0.1, c.y - 3), 1.3)
	for i in 8:
		var a2 := TAU * i / 8.0
		place(N + "Pebble_Round_1.gltf", c.x - 2 + cos(a2) * 1.3, c.y - 3 + sin(a2) * 1.3, rng.randf_range(0, 360), 2.2, false)
	place(B + "building_tower_A_red.gltf", c.x + 15, c.y - 10, -40, 6.0, true)
	place(B + "crate_A_big.gltf", c.x + 9, c.y + 10, 15, 5.0, true)
	place(B + "barrel.gltf", c.x + 10.6, c.y + 11.4, 0, 5.0, true)
	place(B + "weaponrack.gltf", c.x - 14, c.y + 7, 80, 6.0, true)
	place(B + "flag_red.gltf", c.x, c.y - 17, 0, 8.0, false)
	for tp: Vector2 in [Vector2(-9, 11), Vector2(10, -2), Vector2(-15, -6), Vector2(-3, 17)]:
		add_torch(c.x + tp.x, c.y + tp.y, 2.0)


## One place of interest. Styles: ruins, obelisks, camp, rocks, pools, boneyard.
func _build_place(p: Dictionary) -> void:
	var c: Vector2 = p["pos"]
	var r := float(p.get("radius", 16.0))
	var y := ground(c.x, c.y)
	var glow: Color = p.get("glow", cfg.get("glow", Color(1.0, 0.75, 0.4)))
	match String(p.get("style", "rocks")):
		"ruins":
			var tile_mesh := Vegetation.mesh_of(D + "floor_tile_large.glb", 0.0)
			var tiles: Array[Transform3D] = []
			var n := int(r / 4.0)
			for ix in range(-n, n):
				for iz in range(-n, n):
					if (ix * 7 + iz * 3) % 5 == 0:
						continue
					var x := c.x + ix * 4.0 + 2.0
					var z := c.y + iz * 4.0 + 2.0
					if Vector2(x, z).distance_to(c) < r - 1.0:
						tiles.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.03, z)))
			Vegetation.place(props_root, tile_mesh, tiles, 140.0, false)
			_ring(c, r, 10, [D + "column.glb", D + "pillar_decorated.glb", D + "rubble_large.glb"], [1.5, 1.3, 0.7], true)
			for wx in [-6.0, -2.0, 2.0]:
				place(D + "wall.glb", c.x + wx, c.y - r * 0.62, 0, 1.0, true)
			place(D + "banner_patternA_red.glb", c.x - 4, c.y - r * 0.6, 0, 1.2, false)
			add_torch(c.x - 7, c.y - r * 0.4, 1.8)
			add_torch(c.x + 7, c.y - r * 0.4, 1.8)
		"obelisks":
			_ring(c, r * 0.85, 8, [D + "pillar.glb", D + "pillar_decorated.glb"], [1.8, 1.6], true)
			place(D + "stairs.glb", c.x, c.y, 0, 1.4, true)
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				add_torch(c.x + cos(a) * r * 0.55, c.y + sin(a) * r * 0.55, 2.0)
		"camp":
			for i in 3:
				var a2 := deg_to_rad(100.0 + i * 70.0)
				var x2 := c.x + cos(a2) * r * 0.55
				var z2 := c.y + sin(a2) * r * 0.55
				place(String(cfg.get("camp", {}).get("tent", B + "tent.gltf")), x2, z2, _face(x2, z2, c), 6.5, true)
			add_fire(Vector3(c.x, y + 0.1, c.y), 1.0)
			place(B + "sack.gltf", c.x + 4, c.y + 3, 10, 6.0, false)
			place(D + "crates_stacked.glb", c.x - 5, c.y - 4, 30, 1.0, true)
			place(D + "barrel_large.glb", c.x + 5, c.y - 5, 0, 1.0, true)
		"pools":
			_ring(c, r * 0.95, 9, [N + "Rock_Big_1.gltf", N + "Rock_Big_2.gltf", N + "Rock_Medium_2.gltf"], [1.3, 1.2, 1.4], true)
			for i in 4:
				var a3 := TAU * i / 4.0 + 0.5
				_glow(Vector3(c.x + cos(a3) * r * 0.5, terrain.water_level + 0.6, c.y + sin(a3) * r * 0.5), glow, i % 2 == 0)
		"boneyard":
			for i in 12:
				var a4 := rng.randf() * TAU
				var rr := rng.randf_range(r * 0.4, r)
				var x4 := c.x + cos(a4) * rr
				var z4 := c.y + sin(a4) * rr
				place(N + ["DeadTree_1.gltf", "TwistedTree_1.gltf"][i % 2], x4, z4, rng.randf_range(0, 360), rng.randf_range(0.9, 1.3), false)
				Vegetation.add_cylinder_collider(props_root, Vector3(x4, ground(x4, z4), z4), 0.4, 5.0)
			_ring(c, r * 0.6, 6, [D + "rubble_large.glb", D + "column.glb"], [0.6, 1.2], true)
		_:
			_ring(c, r * 0.9, 8, [N + "Rock_Big_1.gltf", N + "Rock_Big_2.gltf", N + "Rock_Medium_2.gltf"], [1.2, 1.5, 1.3], true)
	if p.has("chest"):
		var ch: Array = p["chest"]
		add_chest(StringName(String(p["id"]) + "_chest"), StringName(ch[0]), int(ch[1]), c.x + 2, c.y - 3, rng.randf_range(0, 360), bool(ch[2]) if ch.size() > 2 else false)
	if p.get("lights", true):
		for i in 3:
			var a5 := TAU * i / 3.0 + 0.9
			_glow(Vector3(c.x + cos(a5) * r * 0.45, y + 1.2, c.y + sin(a5) * r * 0.45), glow, i == 0)
	_blockers.append(Vector3(c.x, c.y, r))


## Props on a circle around a point, leaving an opening towards the camp.
func _ring(c: Vector2, r: float, count: int, models: Array, scales: Array, collide: bool) -> void:
	var gap := (_camp() - c).angle()
	for i in count:
		var a := TAU * i / count
		if absf(angle_difference(a, gap)) < 0.38:
			continue
		var x := c.x + cos(a) * r
		var z := c.y + sin(a) * r
		var k := i % models.size()
		place(String(models[k]), x, z, rng.randf_range(0, 360), float(scales[k]) * rng.randf_range(0.9, 1.1), collide)


## Soft glowing motes (a light only for some, within the light budget).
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
		l.light_energy = 1.5
		l.omni_range = 8.0
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 10.0
		n.add_child(l)


# =================================================================== vegetation
func _blocked(x: float, z: float, margin: float) -> bool:
	for bl in _blockers:
		if Vector2(x, z).distance_to(Vector2(bl.x, bl.y)) < bl.z + margin:
			return true
	if terrain.path_distance(x, z) < 2.8 + margin:
		return true
	return has_water and ground(x, z) < terrain.water_level + 0.2


func _density(x: float, z: float, base: float, edge_extra: float) -> float:
	var edge := maxf(absf(x), absf(z))
	var d := base + edge_extra * smoothstep(play_edge - 20.0, play_edge + 6.0, edge)
	for cl in _clearings:
		d *= smoothstep(cl.z * 0.85, cl.z + 8.0, Vector2(x, z).distance_to(Vector2(cl.x, cl.y)))
	return d


func _scatter_flora() -> void:
	var f: Dictionary = cfg.get("flora", {})
	var trees: Dictionary = f.get("trees", {})        ## file -> weight
	var cover: Dictionary = f.get("cover", {})        ## ground cover file -> weight
	var half := terrain.size * 0.5 - 2.0
	var lists := {}
	for k: String in trees:
		lists[k] = [] as Array[Transform3D]
	for k2: String in ["Rock_Big_1", "Rock_Big_2", "Rock_Medium_1", "Rock_Medium_2"]:
		lists[k2] = [] as Array[Transform3D]
	for k3: String in cover:
		lists[k3] = [] as Array[Transform3D]
	var tree_total := 0.0
	for k4: String in trees:
		tree_total += float(trees[k4])
	var border_keep: float = [0.45, 0.7, 1.0, 1.0][clampi(Settings.quality, 0, 3)]
	var tdens := float(f.get("tree_density", 0.15))
	var tscale: Vector2 = f.get("tree_scale", Vector2(0.9, 1.4))
	var step := 5.0
	var x := -half
	while x < half:
		var z := -half
		while z < half:
			var px := x + rng.randf_range(-2.0, 2.0)
			var pz := z + rng.randf_range(-2.0, 2.0)
			var keep := rng.randf()
			var pick := rng.randf() * tree_total
			var s := rng.randf_range(tscale.x, tscale.y)
			var yaw := rng.randf() * TAU
			if tree_total > 0.0 and rng.randf() < _density(px, pz, tdens, float(f.get("edge_trees", 0.5))) and not _blocked(px, pz, 1.5):
				var border := maxf(absf(px), absf(pz)) >= play_edge
				if not (border and keep > border_keep):
					var kind := ""
					for k5: String in trees:
						pick -= float(trees[k5])
						if pick <= 0.0:
							kind = k5
							break
					if kind == "":
						kind = String(trees.keys()[0])
					var h := ground(px, pz)
					(lists[kind] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3.ONE * s), Vector3(px, h - 0.15, pz)))
					if not border:
						Vegetation.add_cylinder_collider(nature_root, Vector3(px, h, pz), 0.38 * s, 5.0)
			z += step
		x += step
	# rocks
	var rock_d := float(f.get("rocks", 0.1))
	x = -half
	while x < half:
		var z2 := -half
		while z2 < half:
			var px2 := x + rng.randf_range(-3.0, 3.0)
			var pz2 := z2 + rng.randf_range(-3.0, 3.0)
			var rr := rng.randf()
			var s2 := rng.randf_range(0.8, 1.8)
			if rr < rock_d and not _blocked(px2, pz2, 0.5):
				var h2 := ground(px2, pz2)
				var big := rr < rock_d * 0.35
				var key := ("Rock_Big_1" if rng.randf() < 0.5 else "Rock_Big_2") if big else ("Rock_Medium_1" if rng.randf() < 0.5 else "Rock_Medium_2")
				(lists[key] as Array[Transform3D]).append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * s2), Vector3(px2, h2 - 0.2, pz2)))
				if maxf(absf(px2), absf(pz2)) < play_edge:
					Vegetation.add_cylinder_collider(nature_root, Vector3(px2, h2, pz2), (2.0 if big else 1.2) * s2, 2.5 * s2)
			z2 += 7.0
		x += 7.0
	# ground cover
	var cover_total := 0.0
	for k6: String in cover:
		cover_total += float(cover[k6])
	if cover_total > 0.0:
		var gstep := float(f.get("cover_step", 3.0)) / sqrt(maxf(Settings.vegetation_density, 0.2))
		var cover_chance := float(f.get("cover_chance", 0.5))
		x = -half
		while x < half:
			var z3 := -half
			while z3 < half:
				var gx := x + rng.randf_range(-0.8, 0.8) * gstep
				var gz := z3 + rng.randf_range(-0.8, 0.8) * gstep
				z3 += gstep
				if maxf(absf(gx), absf(gz)) > play_edge - 4.0 or rng.randf() > cover_chance:
					continue
				if terrain.path_distance(gx, gz) < 1.8 or (has_water and ground(gx, gz) < terrain.water_level + 0.1):
					continue
				var pick2 := rng.randf() * cover_total
				var ck := ""
				for k7: String in cover:
					pick2 -= float(cover[k7])
					if pick2 <= 0.0:
						ck = k7
						break
				if ck == "":
					continue
				var basis := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1))).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4))
				(lists[ck] as Array[Transform3D]).append(Transform3D(basis, Vector3(gx, ground(gx, gz) - 0.05, gz)))
			x += gstep
	var shadows_ok := Settings.quality >= 2
	for key2: String in lists:
		var all: Array[Transform3D] = lists[key2]
		if all.is_empty():
			continue
		var is_cover := cover.has(key2)
		var is_rock := key2.begins_with("Rock_")
		var wind := 0.3 if is_cover else (0.0 if is_rock else 0.1)
		var mesh := Vegetation.mesh_of(N + key2 + ".gltf", wind)
		Vegetation.place(nature_root, mesh, all, 40.0 if is_cover else (120.0 if is_rock else 150.0), (not is_cover) and (is_rock or shadows_ok))


# =================================================================== gameplay
func _build_gameplay() -> void:
	var c := _camp()
	var camp: Dictionary = cfg.get("camp", {})
	for n: Array in cfg.get("npcs", []):
		var off: Vector2 = n[5]
		add_npc(StringName(n[0]), String(n[1]), String(n[2]), StringName(n[3]), n[4], c.x + off.x, c.y + off.y, float(n[6]), PackedStringArray(n[7]), String(n[8]))
	var stash := StashChest.new()
	add_child(stash)
	stash.global_position = Vector3(c.x + 13, ground(c.x + 13, c.y - 2), c.y - 2)
	stash.rotation_degrees.y = -100.0
	var gate := c + Vector2(-13, 10)
	var portal := DungeonPortal.new()
	add_child(portal)
	portal.global_position = Vector3(gate.x, ground(gate.x, gate.y), gate.y)
	portal.rotation_degrees.y = _face(gate.x, gate.y, c) + 180.0
	_blockers.append(Vector3(gate.x, gate.y, 4.0))
	var accent: Color = camp.get("accent", Color(1.0, 0.85, 0.5))
	for sg: Array in [[String(camp.get("name", "Лагерь")), String(camp.get("sub", "торговец, кузнец, жрица, склад")), 1.0, 20.0, accent],
			["Подземелья", "прокачка по уровням", -18.0, 14.0, Color(0.78, 0.62, 1.0)]]:
		var sign := TownSign.create(String(sg[0]), String(sg[1]), sg[4])
		props_root.add_child(sign)
		var sx := c.x + float(sg[2])
		var sz := c.y + float(sg[3])
		sign.global_position = Vector3(sx, ground(sx, sz), sz)
		sign.rotation_degrees.y = 180.0
	for sp: Array in cfg.get("spawns", []):
		var extra: Dictionary = sp[7] if sp.size() > 7 else {}
		add_spawner(PackedStringArray(sp[0]), float(sp[1]), float(sp[2]), int(sp[3]), float(sp[4]), int(sp[5]), int(sp[6]), extra)
	_build_frontier_packs()
	var boss_cfg: Dictionary = cfg.get("boss", {})
	if not boss_cfg.is_empty():
		var bp: Dictionary = place_by_id(StringName(boss_cfg["place"]))
		var bpos: Vector2 = bp.get("pos", Vector2.ZERO)
		var bid := StringName(boss_cfg["id"])
		var boss := add_spawner(PackedStringArray([String(bid)]), bpos.x, bpos.y + 4.0, 1, 0.0, int(boss_cfg["level"]), int(boss_cfg["level"]), {"boss": true, "fixed_tier": 0})
		boss.condition = func() -> bool: return not GameState.defeated_bosses.has(bid)
	for hp: Vector2 in cfg.get("herbs", []):
		add_herb(hp.x, hp.y)
	add_area(StringName(String(region_id) + "_camp"), String(camp.get("name", "Лагерь")), c.x, c.y, 22.0, int(camp.get("xp", 60)))
	map_pois = [{"pos": c, "name": String(camp.get("name", "Лагерь")), "kind": &"town"}]
	for p: Dictionary in _places():
		var pos: Vector2 = p["pos"]
		var area := add_area(StringName(p["id"]), String(p["name"]), pos.x, pos.y, float(p.get("radius", 16.0)) + 4.0, int(p.get("xp", 80)))
		area.levels = place_levels(p)
		map_pois.append({"pos": pos, "name": String(p["name"]) + area.level_text().replace("  ·  ", " · "), "kind": StringName(p.get("kind", &"poi"))})


## Packs in the outer ring that the map gained in 2.0: the region's
## strongest monster mixes, one level higher, with more elites.
func _build_frontier_packs() -> void:
	var spawns: Array = (cfg.get("spawns", []) as Array).duplicate()
	if spawns.is_empty() or play_edge - _core_half < 12.0:
		return
	spawns.sort_custom(func(a: Array, b: Array) -> bool: return int(a[6]) > int(b[6]))
	var pool := spawns.slice(0, maxi(3, spawns.size() / 2))
	var ring := (_core_half + play_edge) * 0.5
	var made := 0
	for i in 12:
		var ang := TAU * i / 12.0 + 0.13
		var dir := Vector2(cos(ang), sin(ang))
		var pos := dir / maxf(absf(dir.x), absf(dir.y)) * ring
		if _blocked(pos.x, pos.y, 6.0):
			continue
		var sp: Array = pool[made % pool.size()]
		var lmax := int(sp[6]) + 1
		add_spawner(PackedStringArray(sp[0]), pos.x, pos.y, int(sp[3]) + 1, 10.0, lmax - 1, lmax, {"elite_chance": 0.1, "strong_chance": 0.25})
		made += 1


## Monster levels of a place: the "levels" key, the boss level for the boss
## arena, otherwise the range of the monster packs inside it.
func place_levels(p: Dictionary) -> Vector2i:
	if p.has("levels"):
		return p["levels"]
	var boss_cfg: Dictionary = cfg.get("boss", {})
	if not boss_cfg.is_empty() and StringName(boss_cfg["place"]) == StringName(p["id"]):
		return Vector2i(int(boss_cfg["level"]), int(boss_cfg["level"]))
	var pos: Vector2 = p["pos"]
	var reach := float(p.get("radius", 16.0)) + 8.0
	var out := Vector2i(9999, 0)
	for sp: Array in cfg.get("spawns", []):
		if Vector2(float(sp[1]), float(sp[2])).distance_to(pos) <= reach:
			out = Vector2i(mini(out.x, int(sp[5])), maxi(out.y, int(sp[6])))
	return out if out.y > 0 else Vector2i.ZERO


## Drifting particles over the whole playable area (sand, snow, embers).
func _ambient() -> void:
	var a: Dictionary = cfg.get("ambient", {})
	if a.is_empty():
		return
	var col: Color = a.get("color", Color.WHITE)
	var spots: Array[Vector2] = []
	for gx in range(-2, 3):
		for gz in range(-2, 3):
			spots.append(Vector2(gx * 48.0, gz * 48.0))
	for p in spots:
		var n := Node3D.new()
		props_root.add_child(n)
		n.position = Vector3(p.x, ground(p.x, p.y) + float(a.get("height", 6.0)), p.y)
		var e := Vfx.emitter(n, col, int(a.get("count", 24)), float(a.get("size", 0.08)), float(a.get("life", 6.0)), a.get("velocity", Vector3(0.3, -0.2, 0.2)), Vector3(24, 4, 24))
		if e:
			e.gravity = a.get("gravity", Vector3(0.4, -0.3, 0.1))
