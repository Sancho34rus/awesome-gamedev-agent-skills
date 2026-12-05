@tool
extends EditorScenePostImport
## Post-import step for hero and monster models:
##  1. every mesh is replaced by its Loop-subdivided, smooth-shaded version
##     (mesh_smoother.gd), so the characters look rounded instead of faceted;
##  2. ambient occlusion is baked into the vertex colours (ao_baker.gd) over
##     the whole model at once, so armour seams, folds, armpits and the
##     undersides of wings and bellies are shaded like a painted miniature.
## The imported materials are switched to multiply albedo by that colour;
## the hero and creature shaders read it as well.
## Runs only when Godot imports the .glb (editor and CI `--import`).

const Smoother := preload("res://tools/import/mesh_smoother.gd")
const AoBaker := preload("res://tools/import/ao_baker.gd")

## Subclasses (ao_models.gd) switch smoothing off and keep only the AO bake.
func _smooth() -> bool:
	return true


func _post_import(scene: Node) -> Object:
	var t0 := Time.get_ticks_msec()
	var tris_before := 0
	var tris_after := 0
	var entries: Array = []
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var src := mi.mesh as ArrayMesh
		if src == null or src.get_blend_shape_count() > 0:
			continue
		entries.append({"mi": mi, "src": src, "surfs": Smoother.surfaces(src, _smooth()), "xf": _xf_to_root(mi, scene),
			"core": _is_core(String(mi.name))})
	if not entries.any(func(e: Dictionary) -> bool: return e["core"]):
		for e: Dictionary in entries:
			e["core"] = not _ACCESSORY.search(String((e["mi"] as Node).name).to_lower())
	AoBaker.bake_group(entries)
	for e: Dictionary in entries:
		var mi: MeshInstance3D = e["mi"]
		var src: ArrayMesh = e["src"]
		var out := Smoother.build(src, e["surfs"])
		for s in out.get_surface_count():
			var m := out.surface_get_material(s) as StandardMaterial3D
			if m and not m.vertex_color_use_as_albedo:
				m.vertex_color_use_as_albedo = true
				m.vertex_color_is_srgb = false
		tris_before += _tris(src)
		tris_after += _tris(out)
		mi.mesh = out
	print("[smooth_models] %s: %d -> %d triangles, AO baked, %d ms" % [get_source_file().get_file(), tris_before, tris_after, Time.get_ticks_msec() - t0])
	return scene


static var _CORE := RegEx.create_from_string("body|head|arm|leg|torso")
static var _ACCESSORY := RegEx.create_from_string("weapon|sword|axe|shield|staff|wand|mug|bow|dagger|book|hat|helmet|cape")


## Body parts that are always visible occlude the whole model; accessories the
## runtime may hide (hats, weapons, shields) only shade themselves.
static func _is_core(n: String) -> bool:
	return _CORE.search(n.to_lower()) != null


static func _xf_to_root(n: Node, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur := n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _tris(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var ia: Variant = m.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		if ia != null:
			n += (ia as PackedInt32Array).size() / 3
	return n
