extends SceneTree
## Scene-cost probe: builds Emerald Meadows at a quality preset and reports node,
## mesh-instance, MultiMesh-instance, light and triangle counts.
##   godot --headless --path . --script res://tools/perf_probe.gd -- <quality 0-3>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var q := 2
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		q = int(args[0])
	var settings: Node = root.get_node("Settings")
	settings.call("apply_preset", q)
	var gs: Node = root.get_node("GameState")
	gs.call("create_character", "Probe", &"knight", gs.call("default_appearance"))
	var t := Time.get_ticks_msec()
	var world: Node = (load("res://scenes/worlds/emerald_meadows.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	var build_ms := Time.get_ticks_msec() - t
	for i in 10:
		await process_frame
	var nodes := 0
	var mis := 0
	var mm_inst := 0
	var tris := 0
	var mm_tris := 0
	var lights := 0
	var shadow_lights := 0
	var bodies := 0
	for n in world.find_children("*", "", true, false):
		nodes += 1
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			mis += 1
			tris += _tri(((n as MeshInstance3D).mesh))
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			var mm := (n as MultiMeshInstance3D).multimesh
			var c := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			mm_inst += c
			if mm.mesh:
				mm_tris += _tri(mm.mesh) * c
		elif n is OmniLight3D or n is SpotLight3D:
			lights += 1
			if (n as Light3D).shadow_enabled:
				shadow_lights += 1
		elif n is CollisionObject3D:
			bodies += 1
	var per := {}
	for n in world.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var key := mmi.multimesh.mesh.resource_name if mmi.multimesh.mesh.resource_name != "" else String(mmi.name)
		var e: Array = per.get(key, [0, 0, 0.0, _tri(mmi.multimesh.mesh)])
		e[0] += 1
		e[1] += mmi.multimesh.instance_count
		e[2] = mmi.visibility_range_end
		per[key] = e
	if OS.get_cmdline_user_args().has("detail"):
		for k in per:
			var e2: Array = per[k]
			print("  %-34s chunks=%3d inst=%5d tris/inst=%5d total=%6.0fk vis_end=%.0f" % [k, e2[0], e2[1], e2[3], e2[1] * e2[3] / 1000.0, e2[2]])
	print("quality=%d build=%d ms nodes=%d mesh_instances=%d (%.0fk tris) multimesh_instances=%d (%.0fk tris) lights=%d shadowed=%d bodies=%d" % [
		q, build_ms, nodes, mis, tris / 1000.0, mm_inst, mm_tris / 1000.0, lights, shadow_lights, bodies])
	world.queue_free()
	await process_frame
	quit()


func _tri(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			t += (idx as PackedInt32Array).size() / 3
		else:
			t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
