@tool
extends EditorScenePostImport
## Post-import step for hero and monster models: every mesh is replaced by
## its Loop-subdivided, smooth-shaded version (see mesh_smoother.gd), so the
## characters look rounded instead of faceted. Runs only when Godot imports
## the .glb (editor and CI `--import`); the game loads the result.

const Smoother := preload("res://tools/import/mesh_smoother.gd")


func _post_import(scene: Node) -> Object:
	var t0 := Time.get_ticks_msec()
	var tris_before := 0
	var tris_after := 0
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var src := mi.mesh as ArrayMesh
		if src == null:
			continue
		var sm := Smoother.smooth_mesh(src)
		if sm == null or sm == src:
			continue
		tris_before += _tris(src)
		tris_after += _tris(sm)
		mi.mesh = sm
	print("[smooth_models] %s: %d -> %d triangles in %d ms" % [get_source_file().get_file(), tris_before, tris_after, Time.get_ticks_msec() - t0])
	return scene


static func _tris(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var ia: Variant = m.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		if ia != null:
			n += (ia as PackedInt32Array).size() / 3
	return n
