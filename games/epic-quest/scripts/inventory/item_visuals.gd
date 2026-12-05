class_name ItemVisuals
extends RefCounted
## Builds a standalone 3D representation of an item: imported model, the
## armour mesh copied from the KayKit character, a procedural add-on, or a
## small composed model for rings and materials. Used for world drops,
## inventory icons and previews.

const CHAR_DIR := "res://assets/models/characters/"
const HERO_SHADER := preload("res://assets/shaders/hero_part.gdshader")


## Returns a Node3D centred on the origin whose largest side equals `size`.
static func build(d: ItemData, rarity := 0, size := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "ItemVisual"
	var content := Node3D.new()
	root.add_child(content)
	if d.model_path != "":
		var inst := ModelLibrary.instance(d.model_path)
		if inst:
			content.add_child(inst)
			inst.scale = Vector3.ONE * d.model_scale
	if content.get_child_count() == 0 and d.visual_parts.size() > 0:
		for spec in d.visual_parts:
			var mi := _part_mesh(spec)
			if mi:
				content.add_child(mi)
	if content.get_child_count() == 0:
		_procedural(d, rarity, content)
	if d.tint_strength > 0.0:
		for mi2 in ModelLibrary.meshes(content):
			_tint(mi2, d.tint, d.tint_strength)
	# normalise size and centre
	var box := ModelLibrary.bounds(root)
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest > 0.0001:
		var s := size / longest
		content.scale *= s
		content.position = -box.get_center() * s
	return root


## Gear of rank II+ lying on the ground or shown in a preview gets the same
## finish as on the hero (engraving, runes, embers, sparks, filigree): its
## materials are swapped for the hero part shader with the rank set.
static func apply_rank_finish(root: Node3D, d: ItemData) -> int:
	if d == null or d.rank < 2 or not d.is_equipment():
		return 0
	var done := 0
	for mi in ModelLibrary.meshes(root):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as StandardMaterial3D
			if src == null:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = HERO_SHADER
			if src.albedo_texture:
				mat.set_shader_parameter(&"albedo_tex", src.albedo_texture)
			else:
				mat.set_shader_parameter(&"tint", src.albedo_color)
				mat.set_shader_parameter(&"tint_strength", 1.0)
			if d.tint_strength > 0.0:
				mat.set_shader_parameter(&"tint", d.tint)
				mat.set_shader_parameter(&"tint_strength", d.tint_strength)
			mat.set_shader_parameter(&"metallic_amount", 0.35)
			mat.set_shader_parameter(&"rank", d.rank)
			mat.set_shader_parameter(&"rank_color", ItemData.rank_color(d.rank))
			mi.set_surface_override_material(s, mat)
			done += 1
	return done


static func _part_mesh(spec: String) -> MeshInstance3D:
	var src := spec.get_slice(":", 0)
	var mesh_name := spec.get_slice(":", 1)
	var path := CHAR_DIR + src + ".glb"
	if not ResourceLoader.exists(path):
		path = "res://assets/models/weapons/" + src + ".glb"
	var tpl := ModelLibrary.template(path)
	if tpl == null:
		return null
	var orig := tpl.find_child(mesh_name, true, false) as MeshInstance3D
	if orig == null or orig.mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = orig.mesh
	if orig.skin == null:
		mi.transform = orig.transform
	return mi


static func _tint(mi: MeshInstance3D, color: Color, strength: float) -> void:
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as StandardMaterial3D
		if m == null:
			continue
		var dup := m.duplicate() as StandardMaterial3D
		dup.albedo_color = m.albedo_color.lerp(color, strength)
		mi.set_surface_override_material(s, dup)


static func _add(parent: Node3D, mesh: Mesh, mat: Material, xf := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)
	return mi


static func _procedural(d: ItemData, rarity: int, parent: Node3D) -> void:
	var rc := Rarity.color(rarity)
	match d.extra_visual if d.extra_visual != &"" else d.icon:
		&"ring":
			var band := TorusMesh.new()
			band.inner_radius = 0.32
			band.outer_radius = 0.42
			band.rings = 24
			band.ring_segments = 10
			var metal := MeshKit.material(Color(0.95, 0.72, 0.35) if d.id != &"sage_ring" else Color(0.85, 0.87, 0.92), 0.95, 0.25)
			_add(parent, band, metal, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3.ZERO))
			var gem_col := d.tint if d.tint_strength > 0.0 else rc
			_add(parent, MeshKit.gem(), MeshKit.material(gem_col, 0.2, 0.1, 0.8), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.9), Vector3(0, 0.45, 0)))
		&"amulet":
			_add(parent, MeshKit.amulet(), MeshKit.material(Color(0.9, 0.75, 0.4), 0.9, 0.3))
			_add(parent, MeshKit.gem(), MeshKit.material(rc, 0.2, 0.15, 1.0), Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0.05)))
		&"bow":
			_add(parent, MeshKit.bow(), MeshKit.material(d.tint if d.tint_strength > 0.0 else Color(0.5, 0.3, 0.15), 0.1, 0.6))
		&"pauldrons":
			var m := MeshKit.material(d.tint if d.tint_strength > 0.0 else Color(0.7, 0.72, 0.78), 0.75, 0.35)
			_add(parent, MeshKit.pauldron(), m, Transform3D(Basis.IDENTITY, Vector3(-0.25, 0, 0)))
			_add(parent, MeshKit.pauldron(), m, Transform3D(Basis.from_euler(Vector3(0, PI, 0)), Vector3(0.25, 0, 0)))
		&"boot_cuffs":
			var leather := MeshKit.material(Color(0.42, 0.27, 0.16), 0.0, 0.8)
			var trim := MeshKit.material(d.tint if d.tint_strength > 0.0 else Color(0.65, 0.66, 0.7), 0.8, 0.3)
			for side in [-1.0, 1.0]:
				var shaft := CylinderMesh.new()
				shaft.top_radius = 0.11
				shaft.bottom_radius = 0.12
				shaft.height = 0.42
				_add(parent, shaft, leather, Transform3D(Basis.IDENTITY, Vector3(side * 0.16, 0.25, 0)))
				var foot := BoxMesh.new()
				foot.size = Vector3(0.22, 0.12, 0.38)
				_add(parent, foot, leather, Transform3D(Basis.IDENTITY, Vector3(side * 0.16, 0.06, 0.09)))
				_add(parent, MeshKit.boot_cuff(), trim, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.1), Vector3(side * 0.16, 0.44, 0)))
		&"herb":
			var stem := MeshKit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.02, 0.3, 0), Vector3(-0.03, 0.6, 0.02)]), PackedFloat32Array([0.025, 0.02, 0.015]), 6)
			_add(parent, stem, MeshKit.material(Color(0.3, 0.6, 0.2)))
			var petal := MeshKit.material(Color(1.0, 0.82, 0.15), 0.0, 0.5)
			petal.cull_mode = BaseMaterial3D.CULL_DISABLED
			_add(parent, MeshKit.flower(), petal, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.6), Vector3(-0.03, 0.62, 0.02)))
			for i in 3:
				var leaf := SphereMesh.new()
				leaf.radius = 0.06
				leaf.height = 0.03
				_add(parent, leaf, MeshKit.material(Color(0.25, 0.55, 0.2)), Transform3D(Basis.from_euler(Vector3(0, i * 2.1, 0.5)).scaled(Vector3(2.0, 1.0, 1.0)), Vector3(cos(i * 2.1) * 0.06, 0.2 + i * 0.1, sin(i * 2.1) * 0.06)))
		&"ore":
			var rock := MeshKit.material(Color(0.42, 0.4, 0.38), 0.1, 0.85)
			var metal2 := MeshKit.material(Color(0.8, 0.55, 0.35), 0.9, 0.3)
			for i in 4:
				var chunk := SphereMesh.new()
				chunk.radius = 0.2 - i * 0.03
				chunk.height = chunk.radius * 1.6
				chunk.radial_segments = 6
				chunk.rings = 3
				_add(parent, chunk, rock if i % 2 == 0 else metal2, Transform3D(Basis.from_euler(Vector3(i, i * 1.3, 0)), Vector3(cos(i * 1.7) * 0.15, chunk.radius * 0.6, sin(i * 1.7) * 0.15)))
		&"gel":
			var gel := StandardMaterial3D.new()
			gel.albedo_color = Color(0.45, 0.95, 0.35, 0.75)
			gel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gel.roughness = 0.1
			gel.rim_enabled = true
			var blob := SphereMesh.new()
			blob.radius = 0.3
			blob.height = 0.42
			_add(parent, blob, gel)
			var core := SphereMesh.new()
			core.radius = 0.1
			core.height = 0.2
			_add(parent, core, MeshKit.material(Color(0.2, 0.6, 0.15), 0.0, 0.4, 0.4), Transform3D(Basis.IDENTITY, Vector3(0.05, 0.02, 0)))
		&"scale":
			var sc := MeshKit.material(Color(0.85, 0.25, 0.12), 0.6, 0.3, 0.3)
			_add(parent, MeshKit.gem(), sc, Transform3D(Basis.IDENTITY.scaled(Vector3(2.2, 2.6, 0.5)), Vector3.ZERO))
		&"essence":
			_add(parent, MeshKit.gem(), MeshKit.material(Color(0.6, 0.35, 1.0), 0.2, 0.1, 2.0), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.0), Vector3.ZERO))
		&"dust":
			var pouch := SphereMesh.new()
			pouch.radius = 0.22
			pouch.height = 0.36
			_add(parent, pouch, MeshKit.material(Color(0.55, 0.4, 0.25), 0.0, 0.9))
			var knot := CylinderMesh.new()
			knot.top_radius = 0.09
			knot.bottom_radius = 0.05
			knot.height = 0.12
			_add(parent, knot, MeshKit.material(Color(0.5, 0.36, 0.22)), Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)))
			var dust := SphereMesh.new()
			dust.radius = 0.08
			dust.height = 0.06
			_add(parent, dust, MeshKit.material(Color(0.92, 0.9, 0.85)), Transform3D(Basis.IDENTITY, Vector3(0, 0.28, 0)))
		&"tusk":
			var pts := PackedVector3Array([Vector3.ZERO, Vector3(0.05, 0.2, 0), Vector3(0.18, 0.38, 0), Vector3(0.36, 0.48, 0)])
			_add(parent, MeshKit.tube(pts, PackedFloat32Array([0.08, 0.065, 0.04, 0.005]), 8), MeshKit.material(Color(0.95, 0.9, 0.78), 0.0, 0.5))
		_:
			_add(parent, MeshKit.gem(), MeshKit.material(rc, 0.2, 0.2, 0.5), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.5), Vector3.ZERO))
