extends Node
## Developer tool: assembles heroes through the real HeroModel code and dumps
## them (visible parts, shader parameters, attached item meshes with their
## skeleton-space rest transforms, pose) as JSON so tools/art/render_heroes.py
## can render accurate previews with Blender on machines without a GPU.
## Run: godot --headless --path . res://tools/art/hero_export.tscn -- --out=/abs/dir [--set=lineup]

const CLASSES := [&"knight", &"berserker", &"assassin", &"archer", &"druid", &"mage"]


func _ready() -> void:
	var out := "/tmp/hero_export"
	var set_name := "lineup"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--set="):
			set_name = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var heroes: Array = []
	for cfg: Dictionary in _configs(set_name):
		heroes.append(_export_hero(cfg, out, heroes.size()))
	var f := FileAccess.open(out.path_join("heroes.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"set": set_name, "heroes": heroes}))
	f.close()
	print("[hero_export] %d heroes -> %s" % [heroes.size(), out])
	get_tree().quit()


func _starter(class_id: StringName) -> Dictionary:
	var eq := {}
	var cd := GameDB.get_class_data(class_id)
	if cd == null:
		return eq
	for id in cd.starting_items:
		var it := ItemInstance.make(StringName(id), 1)
		if it and it.data() and it.data().is_equipment():
			var slot: StringName = it.data().slot
			eq[&"ring_1" if slot == &"ring" else slot] = it
	return eq


func _configs(set_name: String) -> Array:
	var list: Array = []
	match set_name:
		"lineup", "lineup_f", "lineup_m":
			var genders := ["female", "male"]
			if set_name == "lineup_f":
				genders = ["female"]
			elif set_name == "lineup_m":
				genders = ["male"]
			var hs := {"female": [0, 1, 2, 4, 3, 0], "male": [0, 1, 3, 4, 2, 3]}
			var hc := ["6b3a1e", "2a1c14", "dcdce8", "e8c27a", "b5652b", "f2e3b5"]
			var ec := ["2b7bd6", "3f8f3a", "c040ff", "38c060", "6b4423", "7a3fb5"]
			for g: String in genders:
				for i in CLASSES.size():
					var look := GameState.default_appearance()
					look["gender"] = g
					look["hair_style"] = hs[g][i]
					look["hair_color"] = hc[i]
					look["eye_color"] = ec[i]
					if g == "male" and i in [1, 4]:
						look["beard"] = 3 if i == 1 else 1
					list.append({"name": "%s_%s" % [g, CLASSES[i]], "look": look, "class": CLASSES[i], "eq": _starter(CLASSES[i]),
						"anim": "Idle", "time": 0.4, "hide_helmet": true})
		_ when set_name.begins_with("strip:"):
			# strip:<class>:<anim>:<gender>[:t0,t1,...]
			var bits := set_name.split(":")
			var times := [0.1, 0.25, 0.4, 0.55, 0.7, 0.9]
			if bits.size() > 4:
				times = Array(bits[4].split(",")).map(func(x: String) -> float: return x.to_float())
			for t: float in times:
				var l3 := GameState.default_appearance()
				l3["gender"] = bits[3]
				list.append({"name": "%s_%.2f" % [bits[2], t], "look": l3, "class": StringName(bits[1]), "eq": _starter(StringName(bits[1])),
					"anim": bits[2], "time": t, "hide_helmet": true})
		"faces":
			# race presets and makeup, both genders, for close-up portraits
			var specs := [["female", "elf", 0, {"face": 1, "accessory": 1}], ["female", "dark_elf", 4, {}], ["female", "human", 1, {"face": 2, "hair_color": "8a1f1f", "accessory": 4}],
				["male", "human", 1, {"beard": 0, "hair_color": "6b3a1e"}], ["male", "elf", 3, {"hair_color": "f2e3b5"}], ["male", "dark_elf", 4, {"beard": 0}]]
			for sp: Array in specs:
				var lf := GameState.default_appearance()
				lf["gender"] = sp[0]
				lf.merge(HeroModel.RACES[sp[1]], true)
				lf["hair_style"] = sp[2]
				lf.merge(sp[3], true)
				list.append({"name": "%s_%s" % [sp[0], sp[1]], "look": lf, "class": &"archer", "eq": {}, "anim": "Idle", "time": 0.4, "hide_helmet": true})
		"npcs":
			# townsfolk exactly as the world builds them (emerald meadows + forest)
			GameState.create_character("T", &"knight", GameState.default_appearance())
			for wp: String in ["res://scenes/worlds/emerald_meadows.tscn", "res://scenes/worlds/enchanted_forest.tscn"]:
				var w: Node = load(wp).instantiate()
				add_child(w)
				for npc in get_tree().get_nodes_in_group(&"npcs"):
					if list.size() < 12 and not list.any(func(x: Dictionary) -> bool: return x["name"] == String(npc.get("display_name"))):
						list.append({"name": String(npc.get("display_name")), "look": npc.call("appearance_full"), "class": npc.get("class_look"),
							"eq": {}, "anim": String(npc.get("idle_anim")), "time": 0.6})
				remove_child(w)
				w.free()
		"helmets":
			for g2: String in ["female", "male"]:
				for c: StringName in CLASSES:
					var l2 := GameState.default_appearance()
					l2["gender"] = g2
					list.append({"name": "%s_%s_gear" % [g2, c], "look": l2, "class": c, "eq": _starter(c), "anim": "Idle", "time": 0.4})
	return list


func _export_hero(cfg: Dictionary, out: String, index: int) -> Dictionary:
	var h := HeroModel.new()
	add_child(h)
	var eq: Dictionary = cfg["eq"]
	if bool(cfg.get("hide_helmet", false)):
		eq = eq.duplicate()
		eq.erase(&"helmet")
	h.build(cfg["look"], cfg["class"], eq)
	var parts := {}
	for c in h.skeleton.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).visible:
			var mi := c as MeshInstance3D
			var surfs: Array = []
			for s in mi.mesh.get_surface_count():
				surfs.append(_mat_dict(mi.get_active_material(s)))
			parts[String(mi.name)] = surfs
	var attach: Array = []
	var n := 0
	for p in h._parts:
		var meshes: Array[MeshInstance3D] = []
		if p is MeshInstance3D:
			meshes.append(p)
		meshes.append_array(ModelLibrary.meshes(p))
		for mi2 in meshes:
			var rec := _attach_dict(h, mi2)
			if rec.is_empty():
				continue
			var mesh_file := out.path_join("h%02d_m%02d.json" % [index, n])
			n += 1
			_write_mesh(mi2.mesh, mesh_file)
			rec["mesh"] = mesh_file
			attach.append(rec)
	var rec2 := {"name": cfg["name"], "gender": h._gender, "class": String(cfg["class"]), "look": cfg["look"],
		"anim": cfg.get("anim", "Idle"), "time": cfg.get("time", 0.0),
		"model": ProjectSettings.globalize_path(HeroModel.MODEL[h._gender]),
		"anims": ProjectSettings.globalize_path(HeroModel.ANIMS[h._gender]),
		"scale": h._rig_root.scale.x, "parts": parts, "attach": attach}
	h.queue_free()
	return rec2


func _val(v: Variant) -> Variant:
	if v is Texture2D:
		return ProjectSettings.globalize_path((v as Texture2D).resource_path)
	if v is Color:
		var c := v as Color
		return [c.r, c.g, c.b, c.a]
	if v is Vector4:
		var q := v as Vector4
		return [q.x, q.y, q.z, q.w]
	if v is Vector3:
		var w := v as Vector3
		return [w.x, w.y, w.z]
	if v is bool or v is int or v is float:
		return v
	return null


func _mat_dict(m: Material) -> Dictionary:
	var d := {}
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		d["shader"] = sm.shader.resource_path.get_file()
		for u in sm.shader.get_shader_uniform_list():
			var v: Variant = _val(sm.get_shader_parameter(u["name"]))
			if v != null:
				d[u["name"]] = v
	elif m is StandardMaterial3D:
		var st := m as StandardMaterial3D
		d["shader"] = "standard"
		d["albedo_color"] = _val(st.albedo_color)
		if st.albedo_texture:
			d["albedo_tex"] = _val(st.albedo_texture)
		d["metallic"] = st.metallic
		d["roughness"] = st.roughness
		if st.emission_enabled:
			d["emission"] = _val(st.emission * st.emission_energy_multiplier)
	return d


## Rest transform of an attached mesh in skeleton space.
func _attach_dict(h: HeroModel, mi: MeshInstance3D) -> Dictionary:
	var xf := Transform3D.IDENTITY
	var node: Node = mi
	while node and not node is BoneAttachment3D:
		if node is Node3D:
			xf = (node as Node3D).transform * xf
		node = node.get_parent()
		if node == h:
			return {}
	if node == null:
		return {}
	var bone := String((node as BoneAttachment3D).bone_name)
	var idx := h.skeleton.find_bone(bone)
	xf = h.skeleton.get_bone_global_rest(idx) * xf
	var b := xf.basis
	var mats: Array = []
	for s in mi.mesh.get_surface_count():
		mats.append(_mat_dict(mi.get_active_material(s)))
	return {"bone": bone, "xf": [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, xf.origin.x, xf.origin.y, xf.origin.z],
		"mats": mats}


func _write_mesh(mesh: Mesh, path: String) -> void:
	var surfs: Array = []
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		var verts: Array = []
		for p in v:
			verts.append_array([snappedf(p.x, 0.00001), snappedf(p.y, 0.00001), snappedf(p.z, 0.00001)])
		var uvs: Array = []
		if uv is PackedVector2Array:
			for t in (uv as PackedVector2Array):
				uvs.append_array([snappedf(t.x, 0.00001), snappedf(t.y, 0.00001)])
		var ids: Array = []
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			ids = Array(idx as PackedInt32Array)
		else:
			ids = range(v.size())
		surfs.append({"v": verts, "uv": uvs, "i": ids})
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(surfs))
	f.close()
