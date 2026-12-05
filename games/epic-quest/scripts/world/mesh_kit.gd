class_name MeshKit
extends RefCounted
## Small procedural meshes for details that have no ready-made model yet:
## hair add-ons, accessories, pauldrons, boot cuffs and the bow. All are
## replaceable — swap the returned Mesh for an imported one later.

static var _cache: Dictionary = {}


static func material(color: Color, metallic := 0.0, roughness := 0.7, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


## A tube following a list of points with per-point radius (smooth, closed tips).
static func tube(points: PackedVector3Array, radii: PackedFloat32Array, sides := 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for i in points.size():
		var fwd: Vector3
		if i == 0:
			fwd = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			fwd = (points[i] - points[i - 1]).normalized()
		else:
			fwd = (points[i + 1] - points[i - 1]).normalized()
		var side := fwd.cross(Vector3.UP)
		if side.length() < 0.01:
			side = fwd.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(fwd).normalized()
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			var n := side * cos(a) + up * sin(a)
			ring.append([points[i] + n * radii[i], n])
		rings.append(ring)
	for i in points.size() - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			var a: Array = rings[i][s]
			var b: Array = rings[i][s2]
			var c: Array = rings[i + 1][s]
			var d: Array = rings[i + 1][s2]
			for v: Array in [a, c, b, b, c, d]:
				st.set_normal(v[1])
				st.add_vertex(v[0])
	# caps
	for cap in [0, points.size() - 1]:
		var center := points[cap]
		var dir := (points[1] - points[0]).normalized() * (-1.0 if cap == 0 else 1.0)
		for s in sides:
			var s2 := (s + 1) % sides
			var p1: Vector3 = rings[cap][s][0]
			var p2: Vector3 = rings[cap][s2][0]
			var tip := center + dir * radii[cap] * 0.6
			if cap == 0:
				for v in [tip, p1, p2]:
					st.set_normal(dir)
					st.add_vertex(v)
			else:
				for v in [tip, p2, p1]:
					st.set_normal(dir)
					st.add_vertex(v)
	return st.commit()


static func ponytail() -> Mesh:
	return _cached("ponytail", func() -> Mesh:
		var pts := PackedVector3Array([Vector3(0, 0.82, -0.42), Vector3(0, 0.78, -0.62), Vector3(0, 0.55, -0.72), Vector3(0, 0.25, -0.72), Vector3(0, 0.0, -0.66)])
		return tube(pts, PackedFloat32Array([0.11, 0.14, 0.13, 0.1, 0.04]), 10))


static func bun() -> Mesh:
	return _cached("bun", func() -> Mesh:
		var s := SphereMesh.new()
		s.radius = 0.2
		s.height = 0.34
		s.radial_segments = 14
		s.rings = 8
		return s)


static func braid(side: float) -> Mesh:
	return _cached("braid%d" % int(side), func() -> Mesh:
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		for i in 9:
			var t := i / 8.0
			pts.append(Vector3(side * (0.5 - t * 0.05), 0.35 - t * 0.75, -0.05 + sin(t * 9.0) * 0.025))
			rad.append(0.075 - t * 0.03 + (0.012 if i % 2 == 0 else 0.0))
		return tube(pts, rad, 8))


static func topknot() -> Mesh:
	return _cached("topknot", func() -> Mesh:
		var pts := PackedVector3Array([Vector3(0, 1.0, -0.2), Vector3(0, 1.14, -0.25), Vector3(0, 1.22, -0.33)])
		return tube(pts, PackedFloat32Array([0.12, 0.13, 0.06]), 10))


static func headband() -> Mesh:
	return _cached("headband", func() -> Mesh:
		var t := TorusMesh.new()
		t.inner_radius = 0.5
		t.outer_radius = 0.57
		t.rings = 24
		t.ring_segments = 6
		return t)


static func earring() -> Mesh:
	return _cached("earring", func() -> Mesh:
		var t := TorusMesh.new()
		t.inner_radius = 0.035
		t.outer_radius = 0.055
		t.rings = 12
		t.ring_segments = 6
		return t)


static func flower() -> Mesh:
	return _cached("flower", func() -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in 6:
			var a := TAU * p / 6.0
			var c := Vector3(cos(a), sin(a), 0) * 0.07
			var l := Vector3(cos(a + 0.5), sin(a + 0.5), 0) * 0.13
			var r := Vector3(cos(a - 0.5), sin(a - 0.5), 0) * 0.13
			var tip := Vector3(cos(a), sin(a), 0.02) * 0.17
			for v in [Vector3.ZERO, r, tip, Vector3.ZERO, tip, l, c, r, l]:
				st.set_normal(Vector3.BACK)
				st.add_vertex(v)
		st.generate_normals()
		return st.commit())


## Rounded layered shoulder guard. Built along +Y (arm direction) with +Z up.
static func pauldron() -> Mesh:
	return _cached("pauldron", func() -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for layer in 3:
			var r := 0.24 - layer * 0.03
			var off := layer * 0.09
			var seg := 12
			var rings := 5
			for i in rings:
				for j in seg:
					var p := func(ii: int, jj: int) -> Vector3:
						var th := PI * 0.5 * ii / float(rings)     # from top to side
						var ph := PI * (jj / float(seg)) - PI * 0.5   # half dome
						return Vector3(sin(th) * sin(ph) * r * 1.1, off + sin(th) * cos(ph) * r * 0.55, cos(th) * r * 0.8)
					var a: Vector3 = p.call(i, j)
					var b: Vector3 = p.call(i + 1, j)
					var c: Vector3 = p.call(i, j + 1)
					var d: Vector3 = p.call(i + 1, j + 1)
					for v in [a, b, c, c, b, d]:
						st.add_vertex(v)
		st.generate_normals()
		return st.commit())


static func boot_cuff() -> Mesh:
	return _cached("cuff", func() -> Mesh:
		var t := TorusMesh.new()
		t.inner_radius = 0.13
		t.outer_radius = 0.2
		t.rings = 16
		t.ring_segments = 8
		return t)


## Recurve bow: limbs along local Y, string along Y behind the grip (−Z).
static func bow() -> Mesh:
	return _cached("bow", func() -> Mesh:
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		for i in 15:
			var t := (i / 14.0) * 2.0 - 1.0
			var y := t * 0.75
			var z := 0.22 * (1.0 - t * t) - 0.06 * pow(absf(t), 6.0) * 2.0
			pts.append(Vector3(0, y, z))
			rad.append(0.035 if absf(t) < 0.15 else 0.025 - absf(t) * 0.01)
		var m := tube(pts, rad, 6)
		var string_pts := PackedVector3Array([Vector3(0, -0.74, -0.1), Vector3(0, 0.74, -0.1)])
		var s := tube(string_pts, PackedFloat32Array([0.006, 0.006]), 4)
		var st := SurfaceTool.new()
		st.create_from(s, 0)
		var arr := st.commit_to_arrays()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m)


static func amulet() -> Mesh:
	return _cached("amulet", func() -> Mesh:
		var s := PrismMesh.new()
		s.size = Vector3(0.12, 0.16, 0.04)
		return s)


static func gem() -> Mesh:
	return _cached("gem", func() -> Mesh:
		var s := SphereMesh.new()
		s.radius = 0.08
		s.height = 0.16
		s.radial_segments = 6
		s.rings = 3
		return s)


static func _cached(key: String, builder: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]
