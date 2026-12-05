extends RefCounted
## Loop subdivision for imported character and monster meshes.
##
## The KayKit / Quaternius models are low-poly with faceted shading, which
## reads as "blocky bricks" up close. Each triangle is split into four, the
## new and old vertices are moved by Loop's smoothing rules (welded by
## position, so UV seams do not tear) and the normals are recomputed smooth.
## Skin weights are blended, UVs and colours interpolated per corner, so
## skinned meshes keep animating. The original triangles are kept as a cheap
## LOD on the smoothed vertices for monsters far from the camera.

const QUANT := 100000.0


## Returns a smoothed copy of `src`, or `src` itself when it can't be handled.
static func smooth_mesh(src: ArrayMesh, strength := 0.85) -> ArrayMesh:
	if src == null or src.get_blend_shape_count() > 0:
		return src
	return build(src, surfaces(src, true, strength))


## Surface data of `src` ready for build(): Loop-subdivided when `smooth`,
## otherwise the original arrays. Each entry: arrays, lods, prim, flags, mat, name.
static func surfaces(src: ArrayMesh, smooth: bool, strength := 0.85) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var prim := src.surface_get_primitive_type(s)
		var fmt := src.surface_get_format(s)
		var res: Array = []
		var lods := {}
		if smooth and prim == Mesh.PRIMITIVE_TRIANGLES and arrays[Mesh.ARRAY_INDEX] != null and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() >= 3:
			res = _subdivide(arrays, strength, (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0, lods)
		if res.is_empty():
			res = arrays
			lods = {}
		out.append({"arrays": res, "lods": lods, "prim": prim, "flags": fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS,
			"mat": src.surface_get_material(s), "name": src.surface_get_name(s)})
	return out


static func build(src: ArrayMesh, surfs: Array[Dictionary]) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.resource_name = src.resource_name
	for sd: Dictionary in surfs:
		out.add_surface_from_arrays(sd["prim"], sd["arrays"], [], sd["lods"], sd["flags"])
		var idx := out.get_surface_count() - 1
		out.surface_set_material(idx, sd["mat"])
		out.surface_set_name(idx, sd["name"])
	return out


static func _subdivide(a: Array, strength: float, eight: bool, lods_out: Dictionary) -> Array:
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
	var nv := pos.size()
	var nt := idx.size() / 3
	var bw := 8 if eight else 4
	var skinned := bones.size() == nv * bw and weights.size() == nv * bw
	# --- weld by position: original vertex -> topological vertex
	var topo := PackedInt32Array()
	topo.resize(nv)
	var tpos := PackedVector3Array()
	var key_to_t := {}
	for i in nv:
		var p := pos[i]
		var k := Vector3i(roundi(p.x * QUANT), roundi(p.y * QUANT), roundi(p.z * QUANT))
		var t: int = key_to_t.get(k, -1)
		if t < 0:
			t = tpos.size()
			key_to_t[k] = t
			tpos.append(p)
		topo[i] = t
	var ntv := tpos.size()
	# --- edges over topological vertices
	var edge_of := {}            # int64 key -> edge id
	var e_a := PackedInt32Array()
	var e_b := PackedInt32Array()
	var e_faces := PackedInt32Array()
	var e_opp0 := PackedInt32Array()
	var e_opp1 := PackedInt32Array()
	var tri_edges := PackedInt32Array()
	tri_edges.resize(nt * 3)
	for f in nt:
		var tv := [topo[idx[f * 3]], topo[idx[f * 3 + 1]], topo[idx[f * 3 + 2]]]
		if tv[0] == tv[1] or tv[1] == tv[2] or tv[0] == tv[2]:
			tri_edges[f * 3] = -1
			continue
		for j in 3:
			var va: int = tv[j]
			var vb: int = tv[(j + 1) % 3]
			var vo: int = tv[(j + 2) % 3]
			var lo := mini(va, vb)
			var hi := maxi(va, vb)
			var ek := lo * ntv + hi
			var e: int = edge_of.get(ek, -1)
			if e < 0:
				e = e_a.size()
				edge_of[ek] = e
				e_a.append(lo)
				e_b.append(hi)
				e_faces.append(0)
				e_opp0.append(vo)
				e_opp1.append(-1)
			elif e_faces[e] == 1:
				e_opp1[e] = vo
			e_faces[e] += 1
			tri_edges[f * 3 + j] = e
	var ne := e_a.size()
	# --- neighbours and boundary flags
	var nb_sum := PackedVector3Array()
	nb_sum.resize(ntv)
	var valence := PackedInt32Array()
	valence.resize(ntv)
	var bnd_sum := PackedVector3Array()
	bnd_sum.resize(ntv)
	var bnd_count := PackedInt32Array()
	bnd_count.resize(ntv)
	for e in ne:
		var va2 := e_a[e]
		var vb2 := e_b[e]
		nb_sum[va2] += tpos[vb2]
		nb_sum[vb2] += tpos[va2]
		valence[va2] += 1
		valence[vb2] += 1
		if e_faces[e] != 2:
			bnd_sum[va2] += tpos[vb2]
			bnd_sum[vb2] += tpos[va2]
			bnd_count[va2] += 1
			bnd_count[vb2] += 1
	# --- new positions of the old vertices
	var vpt := PackedVector3Array()
	vpt.resize(ntv)
	for v in ntv:
		var p0 := tpos[v]
		var sm := p0
		if bnd_count[v] == 2:
			sm = p0 * 0.75 + bnd_sum[v] * 0.125
		elif bnd_count[v] == 0 and valence[v] >= 3:
			var n := valence[v]
			var beta := 3.0 / 16.0 if n == 3 else 3.0 / (8.0 * n)
			sm = p0 * (1.0 - n * beta) + nb_sum[v] * beta
		vpt[v] = p0.lerp(sm, strength)
	# --- edge points
	var ept := PackedVector3Array()
	ept.resize(ne)
	var max_err := 0.0
	for e in ne:
		var pa := tpos[e_a[e]]
		var pb := tpos[e_b[e]]
		var mid := (pa + pb) * 0.5
		var sm2 := mid
		if e_faces[e] == 2 and e_opp1[e] >= 0:
			sm2 = (pa + pb) * 0.375 + (tpos[e_opp0[e]] + tpos[e_opp1[e]]) * 0.125
		ept[e] = mid.lerp(sm2, strength)
		max_err = maxf(max_err, ept[e].distance_to((vpt[e_a[e]] + vpt[e_b[e]]) * 0.5))
	# --- output vertices (one per original corner attribute set)
	var o_pos := PackedVector3Array()
	var o_topo := PackedInt32Array()     # >= 0 old topo vertex, < 0 -(edge + 1)
	var o_uv := PackedVector2Array()
	var o_uv2 := PackedVector2Array()
	var o_col := PackedColorArray()
	var o_bones := PackedInt32Array()
	var o_w := PackedFloat32Array()
	var corner_map := PackedInt32Array()
	corner_map.resize(nv)
	corner_map.fill(-1)
	var edge_vert := {}
	var o_idx := PackedInt32Array()
	var lod_idx := PackedInt32Array()
	for f in nt:
		if tri_edges[f * 3] < 0:
			continue
		var c := [idx[f * 3], idx[f * 3 + 1], idx[f * 3 + 2]]
		var cv := [0, 0, 0]
		for j in 3:
			var i: int = c[j]
			if corner_map[i] < 0:
				corner_map[i] = o_pos.size()
				o_pos.append(vpt[topo[i]])
				o_topo.append(topo[i])
				if uv.size() == nv:
					o_uv.append(uv[i])
				if uv2.size() == nv:
					o_uv2.append(uv2[i])
				if col.size() == nv:
					o_col.append(col[i])
				if skinned:
					for k in bw:
						o_bones.append(bones[i * bw + k])
						o_w.append(weights[i * bw + k])
			cv[j] = corner_map[i]
		var ev := [0, 0, 0]
		for j in 3:
			var ia: int = c[j]
			var ib: int = c[(j + 1) % 3]
			var ek2 := mini(ia, ib) * nv + maxi(ia, ib)
			var o: int = edge_vert.get(ek2, -1)
			if o < 0:
				o = o_pos.size()
				edge_vert[ek2] = o
				var e2 := tri_edges[f * 3 + j]
				o_pos.append(ept[e2])
				o_topo.append(-(e2 + 1))
				if uv.size() == nv:
					o_uv.append((uv[ia] + uv[ib]) * 0.5)
				if uv2.size() == nv:
					o_uv2.append((uv2[ia] + uv2[ib]) * 0.5)
				if col.size() == nv:
					o_col.append(col[ia].lerp(col[ib], 0.5))
				if skinned:
					_blend_weights(bones, weights, ia, ib, bw, o_bones, o_w)
			ev[j] = o
		# corners c0 c1 c2, edges e01 e12 e20 — same winding as the source
		o_idx.append_array(PackedInt32Array([cv[0], ev[0], ev[2], ev[0], cv[1], ev[1], ev[2], ev[1], cv[2], ev[0], ev[1], ev[2]]))
		lod_idx.append_array(PackedInt32Array([cv[0], cv[1], cv[2]]))
	if o_idx.is_empty():
		return []
	# --- smooth normals over the welded surface (area weighted)
	var no := o_pos.size()
	var tn := PackedVector3Array()
	tn.resize(ntv + ne)
	for t2 in o_idx.size() / 3:
		var i0 := o_idx[t2 * 3]
		var i1 := o_idx[t2 * 3 + 1]
		var i2 := o_idx[t2 * 3 + 2]
		var fnrm := (o_pos[i2] - o_pos[i0]).cross(o_pos[i1] - o_pos[i0])
		for ii: int in [i0, i1, i2]:
			var slot := o_topo[ii] if o_topo[ii] >= 0 else ntv - o_topo[ii] - 1
			tn[slot] += fnrm
	var o_nrm := PackedVector3Array()
	o_nrm.resize(no)
	var src_nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	for i3 in no:
		var slot2 := o_topo[i3] if o_topo[i3] >= 0 else ntv - o_topo[i3] - 1
		var n3 := tn[slot2]
		o_nrm[i3] = n3.normalized() if n3.length_squared() > 1e-20 else Vector3.UP
	# Godot's front faces are clockwise: make sure the normals face outwards
	# the same way the imported ones did
	if src_nrm.size() == nv:
		var agree := 0.0
		for i in nv:
			if corner_map[i] >= 0:
				agree += o_nrm[corner_map[i]].dot(src_nrm[i])
		if agree < 0.0:
			for i4 in no:
				o_nrm[i4] = -o_nrm[i4]
	var r: Array = []
	r.resize(Mesh.ARRAY_MAX)
	r[Mesh.ARRAY_VERTEX] = o_pos
	r[Mesh.ARRAY_NORMAL] = o_nrm
	if o_uv.size() == no:
		r[Mesh.ARRAY_TEX_UV] = o_uv
	if o_uv2.size() == no:
		r[Mesh.ARRAY_TEX_UV2] = o_uv2
	if o_col.size() == no:
		r[Mesh.ARRAY_COLOR] = o_col
	if skinned:
		r[Mesh.ARRAY_BONES] = o_bones
		r[Mesh.ARRAY_WEIGHTS] = o_w
	r[Mesh.ARRAY_INDEX] = o_idx
	# the coarse triangles on the smoothed vertices act as the far LOD
	lods_out[maxf(max_err, 0.0005)] = lod_idx
	return r


static func _blend_weights(bones: PackedInt32Array, weights: PackedFloat32Array, ia: int, ib: int, bw: int,
		o_bones: PackedInt32Array, o_w: PackedFloat32Array) -> void:
	var acc := {}
	for k in bw:
		var wa := weights[ia * bw + k]
		if wa > 0.0:
			acc[bones[ia * bw + k]] = float(acc.get(bones[ia * bw + k], 0.0)) + wa * 0.5
		var wb := weights[ib * bw + k]
		if wb > 0.0:
			acc[bones[ib * bw + k]] = float(acc.get(bones[ib * bw + k], 0.0)) + wb * 0.5
	var keys := acc.keys()
	keys.sort_custom(func(x: int, y: int) -> bool: return float(acc[x]) > float(acc[y]))
	var total := 0.0
	for k2 in mini(bw, keys.size()):
		total += float(acc[keys[k2]])
	for k3 in bw:
		if k3 < keys.size() and total > 0.0:
			o_bones.append(int(keys[k3]))
			o_w.append(float(acc[keys[k3]]) / total)
		else:
			o_bones.append(0)
			o_w.append(0.0)
