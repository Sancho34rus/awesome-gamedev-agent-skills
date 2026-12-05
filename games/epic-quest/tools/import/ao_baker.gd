extends RefCounted
## Bakes ambient occlusion into vertex colours at import time.
##
## The meshes of a group are voxelised together (a 64-cell grid over the
## group's bounds); from every vertex a fan of rays over its normal
## hemisphere marches through the grid. Creases, armpits, the gaps between
## armour plates and the underside of a dragon's wings get darker, so the
## models read as solid sculpted figures instead of evenly lit plastic.
## The result goes to COLOR (rgb = occlusion, a = 1); the hero, creature and
## item shaders multiply their albedo by it.

const GRID := 64
const RAYS := 14
const STEPS: Array[float] = [1.0, 2.0, 3.0, 4.5, 6.5, 9.0, 12.5, 17.0]
const STRENGTH := 0.85
const MIN_AO := 0.3

static var _dirs: Array[Vector3] = []


## `entries`: [{"surfs": Array[Dictionary] (see mesh_smoother.surfaces),
##              "xf": Transform3D, "core": bool}]
## Core entries (body, head, limbs) occlude everything; the others (weapons,
## hats, shields the model may hide at runtime) only occlude themselves, so a
## hidden mug never leaves a dark stain on the hero's chest.
static func bake_group(entries: Array) -> void:
	if _dirs.is_empty():
		_make_dirs()
	var box := AABB()
	var first := true
	for e: Dictionary in entries:
		var xf: Transform3D = e["xf"]
		for sd: Dictionary in e["surfs"]:
			for p: Vector3 in (sd["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q := xf * p
				if first:
					box = AABB(q, Vector3.ZERO)
					first = false
				else:
					box = box.expand(q)
	if first:
		return
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest <= 0.0001:
		return
	var vs := longest / float(GRID)
	var org := box.position - Vector3.ONE * vs * 2.0
	var dims := Vector3i(ceili(box.size.x / vs) + 5, ceili(box.size.y / vs) + 5, ceili(box.size.z / vs) + 5)
	var core := PackedByteArray()
	core.resize(dims.x * dims.y * dims.z)
	for e: Dictionary in entries:
		if e.get("core", true):
			_voxelise(core, dims, org, vs, e)
	for e: Dictionary in entries:
		var grid := core
		if not e.get("core", true):
			grid = core.duplicate()
			_voxelise(grid, dims, org, vs, e)
		_bake_entry(grid, dims, org, vs, e)


static func _voxelise(grid: PackedByteArray, dims: Vector3i, org: Vector3, vs: float, e: Dictionary) -> void:
	var xf: Transform3D = e["xf"]
	for sd: Dictionary in e["surfs"]:
		var a: Array = sd["arrays"]
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		for t in idx.size() / 3:
			var p0 := xf * pos[idx[t * 3]]
			var p1 := xf * pos[idx[t * 3 + 1]]
			var p2 := xf * pos[idx[t * 3 + 2]]
			var edge := maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0)))
			var k := clampi(ceili(edge / (vs * 0.7)), 1, 64)
			for u in k + 1:
				for v in k + 1 - u:
					_mark(grid, dims, org, vs, p0 + (p1 - p0) * (float(u) / k) + (p2 - p0) * (float(v) / k))


static func _bake_entry(grid: PackedByteArray, dims: Vector3i, org: Vector3, vs: float, e: Dictionary) -> void:
	var xf: Transform3D = e["xf"]
	var nb := xf.basis.inverse().transposed()
	for sd: Dictionary in e["surfs"]:
		var a: Array = sd["arrays"]
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		if nrm.size() != pos.size():
			continue
		var cols := PackedColorArray()
		cols.resize(pos.size())
		var cache := {}
		for i in pos.size():
			var p := xf * pos[i]
			var n := (nb * nrm[i]).normalized()
			var ck := Vector4i(roundi(p.x / vs * 3.0), roundi(p.y / vs * 3.0), roundi(p.z / vs * 3.0),
				roundi((n.x + 1.0) * 4.0) * 81 + roundi((n.y + 1.0) * 4.0) * 9 + roundi((n.z + 1.0) * 4.0))
			var ao: float = cache.get(ck, -1.0)
			if ao < 0.0:
				ao = _occlusion(grid, dims, org, vs, p, n)
				cache[ck] = ao
			cols[i] = Color(ao, ao, ao, 1.0)
		a[Mesh.ARRAY_COLOR] = cols


static func _occlusion(grid: PackedByteArray, dims: Vector3i, org: Vector3, vs: float, p: Vector3, n: Vector3) -> float:
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := n.cross(t)
	var start := p + n * vs * 1.25
	var occ := 0.0
	for d in _dirs:
		var dir := t * d.x + b * d.y + n * d.z
		for si in STEPS.size():
			var q := start + dir * (STEPS[si] * vs)
			var c := Vector3i(floori((q.x - org.x) / vs), floori((q.y - org.y) / vs), floori((q.z - org.z) / vs))
			if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= dims.x or c.y >= dims.y or c.z >= dims.z:
				break
			if grid[(c.z * dims.y + c.y) * dims.x + c.x] != 0:
				occ += 1.0 - 0.55 * float(si) / float(STEPS.size() - 1)
				break
	var vis := 1.0 - occ / float(_dirs.size())
	return clampf(lerpf(1.0, pow(vis, 1.25), STRENGTH), MIN_AO, 1.0)


static func _mark(grid: PackedByteArray, dims: Vector3i, org: Vector3, vs: float, p: Vector3) -> void:
	var c := Vector3i(floori((p.x - org.x) / vs), floori((p.y - org.y) / vs), floori((p.z - org.z) / vs))
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= dims.x or c.y >= dims.y or c.z >= dims.z:
		return
	grid[(c.z * dims.y + c.y) * dims.x + c.x] = 1


## Cosine-weighted directions over the +Z hemisphere (golden-angle spiral).
static func _make_dirs() -> void:
	_dirs.clear()
	for i in RAYS:
		var u := (float(i) + 0.5) / RAYS
		var r := sqrt(u)
		var phi := float(i) * 2.399963
		_dirs.append(Vector3(r * cos(phi), r * sin(phi), sqrt(maxf(0.0, 1.0 - u))))
