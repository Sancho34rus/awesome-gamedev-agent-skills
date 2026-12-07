extends Node
## Dev probe for the spring-bone overskirt: plays clips on Lisa with and without
## SkirtPhysics, reports leg clearance / swing and dumps skinned OBJ frames.
## godot --headless --path . res://tools/skirt_probe.tscn -- --out=/tmp/dir [--nocol] [--nograv] [--gdir=x,y,z]
## Prints per clip the minimum clearance of the skirt joints to the leg capsules
## (sim vs. unsimulated) and the largest swing; writes CPU-skinned OBJ frames
## (*_sim.obj next to *_rigid.obj) that any DCC can render.

var out := "/tmp/skirt_probe"
const CLIPS := [["Idle", 0.0], ["Running_A", 0.0], ["Running_B", 0.0], ["Walking_A", 0.0], ["Dodge_Backward", 0.0], ["2H_Melee_Attack_Spin", 0.0]]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await _run()
	get_tree().quit()


func _hero(sim: bool) -> HeroModel:
	var h := HeroModel.new()
	add_child(h)
	h.build({"gender": "female", "outfit": 0}, &"mage", {})
	if h.skirt and not sim:
		h.skirt.active = false
	return h


var _snaps := {}


func _snap(h: HeroModel) -> void:
	var sk := h.skeleton
	var g: Array[Transform3D] = []
	for i in sk.get_bone_count():
		g.append(sk.get_bone_global_pose(i))
	_snaps[h] = g


func _gp(h: HeroModel, i: int) -> Transform3D:
	if _snaps.has(h):
		return _snaps[h][i]
	return h.skeleton.get_bone_global_pose(i)


func _rest_report(h: HeroModel) -> void:
	var sk := h.skeleton
	for leg: String in ["thigh_l", "calf_l"]:
		var b := sk.find_bone(leg)
		var a := sk.get_bone_global_rest(b).origin
		var e := sk.get_bone_global_rest(sk.find_bone("calf_l" if leg == "thigh_l" else "foot_l")).origin
		var best := INF
		var bn := ""
		for i in sk.get_bone_count():
			var n := sk.get_bone_name(i)
			if n.begins_with("skirt_L") and not n.ends_with("_0"):
				var d := _seg_dist(sk.get_bone_global_rest(i).origin, a, e)
				if d < best:
					best = d
					bn = n
		print("REST nearest joint to %s axis: %s %.3f m (skeleton space)" % [leg, bn, best])


func _joint_pos(h: HeroModel) -> Dictionary:
	var d := {}
	var sk := h.skeleton
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.begins_with("skirt_"):
			d[n] = sk.global_transform * _gp(h, i).origin
	return d


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _clearance(h: HeroModel) -> float:
	var sk := h.skeleton
	var best := INF
	var jp := _joint_pos(h)
	for leg: Array in [["thigh_l", "calf_l", 0.085], ["thigh_r", "calf_r", 0.085], ["calf_l", "foot_l", 0.06], ["calf_r", "foot_r", 0.06]]:
		var a := sk.global_transform * _gp(h, sk.find_bone(leg[0])).origin
		var b := sk.global_transform * _gp(h, sk.find_bone(leg[1])).origin
		var sc := sk.global_transform.basis.get_scale().x
		for n: String in jp:
			if n.ends_with("_0"):
				continue
			best = minf(best, _seg_dist(jp[n], a, b) - float(leg[2]) * sc)
	return best


func _run() -> void:
	var hs := _hero(true)
	var hr := _hero(false)
	if "--nocol" in OS.get_cmdline_user_args():
		for i in hs.skirt.setting_count:
			hs.skirt.set_enable_all_child_collisions(i, false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gdir="):
			var v := a.substr(7).split_floats(",")
			for i in hs.skirt.setting_count:
				hs.skirt.set_gravity_direction(i, Vector3(v[0], v[1], v[2]))
				hs.skirt.set_gravity(i, 1.0)
	if "--nograv" in OS.get_cmdline_user_args():
		for i in hs.skirt.setting_count:
			hs.skirt.set_gravity(i, 0.0)
	for c in hs.skirt.get_children():
		if c is SpringBoneCollision3D:
			var cc := c as SpringBoneCollision3D
			print("  COL %s bone %s gpos %s" % [cc.name, cc.bone_name, cc.global_position])
	hr.position.x = 3.0
	print("PROBE skirt=", hs.skirt != null, " chains=", hs.skirt.chains.size() if hs.skirt else 0, " bones=", hs.skeleton.get_bone_count())
	hs.skeleton.skeleton_updated.connect(_snap.bind(hs))
	hr.skeleton.skeleton_updated.connect(_snap.bind(hr))
	_rest_report(hs)
	for spec: Array in CLIPS:
		var clip: StringName = spec[0]
		for h: HeroModel in [hs, hr]:
			h.anim.play(clip, 0.0)
			h.anim.seek(0.0, true)
		var len := hs.anim.get_animation(clip).length
		var frames := int(maxf(len, 1.0) * 60.0 * 2.0)
		var minc_s := INF
		var minc_r := INF
		var swing := 0.0
		var dumped := 0
		for f in frames:
			await get_tree().process_frame
			minc_s = minf(minc_s, _clearance(hs))
			minc_r = minf(minc_r, _clearance(hr))
			var a := _joint_pos(hs)
			var b := _joint_pos(hr)
			for n: String in a:
				swing = maxf(swing, (a[n] - (b[n] - Vector3(3, 0, 0))).length())
			var tt := hs.anim.current_animation_position
			if dumped < 2 and f > frames / 2 and (dumped == 0 and tt > len * 0.25 or dumped == 1 and tt > len * 0.7):
				_dump(hs, "%s/%s_%d_sim.obj" % [out, clip, dumped])
				_dump(hr, "%s/%s_%d_rigid.obj" % [out, clip, dumped], Vector3(-1.6, 0, 0))
				dumped += 1
		var sk := hs.skeleton
		if clip == &"Idle":
			for jn: String in ["skirt_L1_0", "skirt_L1_1", "skirt_L1_2", "skirt_L1_3", "skirt_R2_3"]:
				var bi := sk.find_bone(jn)
				print("  %s rest %s sim %s restbasisY %s" % [jn, sk.get_bone_global_rest(bi).origin, _gp(hs, bi).origin, sk.get_bone_global_rest(bi).basis.y])
		print("  root %s pelvis %s" % [_gp(hs, sk.find_bone("root")).origin, _gp(hs, sk.find_bone("pelvis")).origin])
		print("CLIP %s len %.2f clearance sim %.3f rigid %.3f max_swing %.3f" % [clip, len, minc_s, minc_r, swing])


func _dump(h: HeroModel, path: String, shift := Vector3.ZERO) -> void:
	var sk := h.skeleton
	var f := FileAccess.open(path, FileAccess.WRITE)
	var vbase := 1
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var skin := mi.skin
		var bind_bone := PackedInt32Array()
		var bind_pose: Array[Transform3D] = []
		for bi in skin.get_bind_count():
			var bn := skin.get_bind_name(bi)
			bind_bone.append(sk.find_bone(bn) if bn != "" else skin.get_bind_bone(bi))
			bind_pose.append(skin.get_bind_pose(bi))
		var mats: Array[Transform3D] = []
		for bi in skin.get_bind_count():
			mats.append(sk.global_transform * _gp(h, bind_bone[bi]) * bind_pose[bi])
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var UV: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var B: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var W: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var nw := B.size() / V.size()
			var mat := mi.mesh.surface_get_material(s)
			f.store_line("o %s_%d" % [mi.name, s])
			f.store_line("usemtl %s" % (mat.resource_name if mat else "m%d" % s))
			for vi in V.size():
				var p := Vector3.ZERO
				for k in nw:
					var w := W[vi * nw + k]
					if w > 0.0:
						p += (mats[B[vi * nw + k]] * V[vi]) * w
				p += shift
				f.store_line("v %.5f %.5f %.5f" % [p.x, p.y, p.z])
			for vi in UV.size():
				f.store_line("vt %.5f %.5f" % [UV[vi].x, 1.0 - UV[vi].y])
			for t in range(0, I.size(), 3):
				var a := I[t] + vbase
				var b := I[t + 1] + vbase
				var cc := I[t + 2] + vbase
				f.store_line("f %d/%d %d/%d %d/%d" % [a, a, cc, cc, b, b])
			vbase += V.size()
	f.close()
