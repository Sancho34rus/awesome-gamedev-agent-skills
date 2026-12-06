class_name HeroModel
extends Node3D
## Modular hero: a KayKit rig whose body parts, head, hair, accessories and
## every visible equipment piece are swapped at runtime. Skin, hair and eye
## colours are recoloured through per-texture masks (hero_part.gdshader).

signal built

const CHAR_DIR := "res://assets/models/characters/"
const MASK_DIR := "res://assets/textures/characters/"
const SHADER := preload("res://assets/shaders/hero_part.gdshader")
const MASK_KEYS := {"Knight": "knight", "Barbarian": "barbarian", "Mage": "mage", "Rogue": "rogue", "Rogue_Hooded": "rogue_hooded"}
const HAIR_REF := {"Knight": 0.51, "Barbarian": 0.27, "Mage": 0.06, "Rogue": 0.19, "Rogue_Hooded": 0.19}
const BASE := {"male": "Knight", "female": "Rogue"}

const HAIR_STYLES := {
	"male": [
		{"name": "Короткая стрижка", "head": "Knight:Knight_Head"},
		{"name": "Чёлка мага", "head": "Mage:Mage_Head"},
		{"name": "Борода северянина", "head": "Barbarian:Barbarian_Head"},
		{"name": "Воинский пучок", "head": "Knight:Knight_Head", "addon": "topknot"},
	],
	"female": [
		{"name": "Каре", "head": "Rogue:Rogue_Head"},
		{"name": "Высокий хвост", "head": "Rogue:Rogue_Head", "addon": "ponytail"},
		{"name": "Пучок", "head": "Rogue:Rogue_Head", "addon": "bun"},
		{"name": "Две косы", "head": "Rogue:Rogue_Head", "addon": "braids"},
	],
}
const FACES := ["Мягкие черты", "Округлое лицо", "Вытянутое лицо"]
const ACCESSORIES := ["Без украшений", "Налобная повязка", "Серьги-кольца", "Цветок в волосах"]
const BODY_TYPES := ["slim", "athletic", "sturdy", "curvy"]
const BODY_NAMES := {"slim": "Стройное", "athletic": "Атлетичное", "sturdy": "Крепкое", "curvy": "Пышное"}
const HAIR_COLORS := ["2a1c14", "6b3a1e", "b5652b", "e2c27a", "d9d4cc", "8a1f1f", "2d3f8f", "6a3a8a"]
const EYE_COLORS := ["2b7bd6", "3f8f3a", "6b4423", "8c8c8c", "c28b16", "7a3fb5"]
const SKIN_COLORS := ["fde0cf", "f6c09c", "e2a77d", "c68457", "8d5534", "5e3620"]

## Body-part groups per armour slot (KayKit mesh suffixes).
const SLOT_SUFFIXES := {&"chest": ["Body"], &"gloves": ["ArmLeft", "ArmRight"], &"legs": ["LegLeft", "LegRight"]}

var appearance: Dictionary = {}
var class_id: StringName = &"knight"
var anim: AnimationPlayer
var skeleton: Skeleton3D
var body_mod: BodyShapeModifier

var _rig_root: Node3D
var _parts: Array[Node] = []
var _attachments: Dictionary = {}     ## bone name -> BoneAttachment3D
var _materials: Dictionary = {}
var _current_loop := &""
var _action_until := 0.0
var _helmet_on := false


func build(p_appearance: Dictionary, p_class: StringName, equipment: Dictionary) -> void:
	appearance = p_appearance.duplicate()
	class_id = p_class
	var gender := String(appearance.get("gender", "female"))
	if _rig_root:
		_rig_root.queue_free()
		_parts.clear()
		_attachments.clear()
	_rig_root = ModelLibrary.instance(CHAR_DIR + BASE.get(gender, "Rogue") + ".glb")
	if _rig_root == null:
		return
	add_child(_rig_root)
	skeleton = ModelLibrary.find_skeleton(_rig_root)
	# strip the template meshes; every visible part is added explicitly
	for c in skeleton.get_children():
		skeleton.remove_child(c)
		c.queue_free()
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	_rig_root.add_child(anim)
	anim.add_animation_library(&"", ModelLibrary.rig_library())
	body_mod = BodyShapeModifier.new()
	body_mod.name = "BodyShape"
	skeleton.add_child(body_mod)
	_rig_root.scale = body_mod.configure(String(appearance.get("body", "athletic")), int(appearance.get("face", 0)))
	_current_loop = &""
	refresh_equipment(equipment)
	play_loop(&"Idle")
	built.emit()


func refresh_equipment(equipment: Dictionary) -> void:
	if skeleton == null:
		return
	for p in _parts:
		if is_instance_valid(p):
			p.get_parent().remove_child(p)
			p.queue_free()
	_parts.clear()
	_materials.clear()
	var gender := String(appearance.get("gender", "female"))
	var cd := GameDB.get_class_data(class_id)
	var outfit: Dictionary = cd.default_outfit if cd else {}
	var outfit_tint: Color = outfit.get("tint", Color.WHITE)
	var outfit_strength := float(outfit.get("tint_strength", 0.0))
	var base_src: String = BASE.get(gender, "Rogue")

	# --- head and hair
	var styles: Array = HAIR_STYLES.get(gender, HAIR_STYLES["female"])
	var style: Dictionary = styles[clampi(int(appearance.get("hair_style", 0)), 0, styles.size() - 1)]
	var helmet: ItemInstance = equipment.get(&"helmet")
	_helmet_on = helmet != null and helmet.data() != null and helmet.data().visual_parts.size() > 0
	_add_part(String(style["head"]), Color.WHITE, 0.0, null)

	# --- body slots: chest / gloves / legs (boots fall back to legs)
	for slot: StringName in [&"chest", &"gloves", &"legs"]:
		var it: ItemInstance = equipment.get(slot)
		if slot == &"legs" and (it == null or it.data() == null or it.data().visual_parts.is_empty()):
			var boots: ItemInstance = equipment.get(&"boots")
			if boots and boots.data() and boots.data().visual_parts.size() > 0:
				it = boots
		if it and it.data() and it.data().visual_parts.size() > 0:
			for spec in it.data().visual_parts:
				if _spec_matches_slot(spec, slot):
					_add_part(spec, it.data().tint, it.data().tint_strength, it)
		else:
			var specs: Array = outfit.get(String(slot), [])
			if specs.is_empty():
				for suffix in SLOT_SUFFIXES[slot]:
					specs.append("%s:%s_%s" % [base_src, base_src, suffix])
			for spec in specs:
				_add_part(String(spec), outfit_tint, outfit_strength, null)

	# --- attached equipment: helmet, cape/pauldrons, weapons, shield
	for slot: StringName in [&"helmet", &"shoulders", &"boots", &"main_hand", &"off_hand", &"necklace"]:
		var it2: ItemInstance = equipment.get(slot)
		if it2 == null or it2.data() == null:
			continue
		var d := it2.data()
		if slot != &"boots":
			for spec in d.visual_parts:
				_add_part(spec, d.tint, d.tint_strength, it2)
		if d.visual_parts.is_empty() and d.model_path != "" and (slot == &"main_hand" or slot == &"off_hand"):
			_add_model(d, slot, it2)
		if d.extra_visual != &"":
			_add_extra(d.extra_visual, d, it2)

	# --- hair add-on and accessory (hidden under helmets)
	if not _helmet_on:
		var addon := String(style.get("addon", ""))
		if addon != "":
			_add_hair_addon(addon)
		var acc := int(appearance.get("accessory", 0))
		if acc > 0:
			_add_accessory(acc)


func _spec_matches_slot(spec: String, slot: StringName) -> bool:
	var mesh_name := spec.get_slice(":", 1)
	for suffix in SLOT_SUFFIXES[slot]:
		if mesh_name.ends_with(suffix):
			return true
	# armour pieces that are not body meshes (capes, helmets) are added by their own slot
	return false


## Copies mesh `Source:MeshName` from a template character onto this rig.
func _add_part(spec: String, tint: Color, tint_strength: float, item: ItemInstance) -> void:
	var src := spec.get_slice(":", 0)
	var mesh_name := spec.get_slice(":", 1)
	var path := CHAR_DIR + src + ".glb"
	if src.begins_with("Skeleton_") and not ResourceLoader.exists(path):
		path = "res://assets/models/weapons/" + src + ".glb"
	var tpl := ModelLibrary.template(path)
	if tpl == null:
		return
	var orig := tpl.find_child(mesh_name, true, false) as MeshInstance3D
	if orig == null:
		push_warning("HeroModel: part not found " + spec)
		return
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = orig.mesh
	mi.skin = orig.skin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var parent := orig.get_parent()
	if orig.skin != null:
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
	elif parent is BoneAttachment3D:
		var att := _attachment((parent as BoneAttachment3D).bone_name)
		att.add_child(mi)
		mi.transform = orig.transform
	else:
		var att2 := _attachment(&"handslot.r")
		att2.add_child(mi)
	_apply_materials(mi, src, tint, tint_strength, item)
	_parts.append(mi)


func _add_model(d: ItemData, slot: StringName, item: ItemInstance) -> void:
	var inst := ModelLibrary.instance(d.model_path)
	if inst == null:
		return
	var bone := &"handslot.r" if slot == &"main_hand" else &"handslot.l"
	var att := _attachment(bone)
	att.add_child(inst)
	inst.position = d.grip_offset
	inst.rotation_degrees = d.grip_rotation
	inst.scale = Vector3.ONE * d.model_scale
	for mi in ModelLibrary.meshes(inst):
		_apply_materials(mi, "", d.tint, d.tint_strength, item)
	_parts.append(inst)


func _attachment(bone: StringName) -> BoneAttachment3D:
	if _attachments.has(bone) and is_instance_valid(_attachments[bone]):
		return _attachments[bone]
	var att := BoneAttachment3D.new()
	att.name = "att_" + String(bone).replace(".", "_")
	skeleton.add_child(att)
	att.bone_name = bone
	_attachments[bone] = att
	return att


func _apply_materials(mi: MeshInstance3D, src: String, tint: Color, tint_strength: float, item: ItemInstance) -> void:
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var orig := mi.mesh.surface_get_material(s) as StandardMaterial3D
		if orig == null:
			continue
		var glow := 0.0
		var glow_col := Color.WHITE
		if item:
			if item.rarity >= Rarity.EPIC:
				glow = 0.12 + 0.1 * (item.rarity - Rarity.EPIC)
				glow_col = Rarity.color(item.rarity)
			if item.upgrade >= 5:
				glow = maxf(glow, 0.08 + item.upgrade * 0.02)
		var rank := item.data().rank if item and item.data() else 1
		var key := "%s|%s|%s|%.2f|%.2f|%d|%d" % [src, orig.get_instance_id(), tint.to_html(), tint_strength, glow, item.rarity if item else -1, rank]
		var mat: ShaderMaterial = _materials.get(key)
		if mat == null:
			mat = ShaderMaterial.new()
			mat.shader = SHADER
			mat.set_shader_parameter(&"albedo_tex", orig.albedo_texture)
			if orig.albedo_texture == null:
				mat.set_shader_parameter(&"tint", orig.albedo_color)
				mat.set_shader_parameter(&"tint_strength", 1.0)
			var mask_key: String = MASK_KEYS.get(src, "")
			if mask_key != "":
				var mask_path := MASK_DIR + mask_key + "_mask.png"
				if ResourceLoader.exists(mask_path):
					mat.set_shader_parameter(&"mask_tex", load(mask_path))
					mat.set_shader_parameter(&"use_mask", true)
			mat.set_shader_parameter(&"hair_ref_lum", float(HAIR_REF.get(src, 0.2)))
			mat.set_shader_parameter(&"skin_color", Color.html(String(appearance.get("skin_color", "f6c09c"))))
			mat.set_shader_parameter(&"hair_color", Color.html(String(appearance.get("hair_color", "6b3a1e"))))
			mat.set_shader_parameter(&"eye_color", Color.html(String(appearance.get("eye_color", "2b7bd6"))))
			if tint_strength > 0.0:
				mat.set_shader_parameter(&"tint", tint)
				mat.set_shader_parameter(&"tint_strength", tint_strength)
			if item and item.data() and item.data().category != ItemData.Category.ACCESSORY:
				var metal := 0.0
				if item.data().slot in [&"helmet", &"chest", &"gloves", &"main_hand", &"off_hand", &"shoulders"]:
					metal = 0.25 + 0.08 * item.rarity
				mat.set_shader_parameter(&"metallic_amount", metal)
			mat.set_shader_parameter(&"glow_strength", glow)
			mat.set_shader_parameter(&"glow_color", glow_col)
			mat.set_shader_parameter(&"rank", rank)
			mat.set_shader_parameter(&"rank_color", ItemData.rank_color(rank))
			_materials[key] = mat
		mi.set_surface_override_material(s, mat)


func _hair_material() -> StandardMaterial3D:
	return MeshKit.material(Color.html(String(appearance.get("hair_color", "6b3a1e"))), 0.0, 0.65)


func _add_mesh_on(bone: StringName, mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	_attachment(bone).add_child(mi)
	_parts.append(mi)
	return mi


func _add_hair_addon(addon: String) -> void:
	var mat := _hair_material()
	match addon:
		"ponytail":
			_add_mesh_on(&"head", MeshKit.ponytail(), mat, Transform3D.IDENTITY)
		"bun":
			_add_mesh_on(&"head", MeshKit.bun(), mat, Transform3D(Basis.IDENTITY, Vector3(0, 0.98, -0.32)))
		"braids":
			_add_mesh_on(&"head", MeshKit.braid(1.0), mat, Transform3D.IDENTITY)
			_add_mesh_on(&"head", MeshKit.braid(-1.0), mat, Transform3D.IDENTITY)
		"topknot":
			_add_mesh_on(&"head", MeshKit.topknot(), mat, Transform3D.IDENTITY)


func _add_accessory(acc: int) -> void:
	match acc:
		1:
			var band := MeshKit.material(Color(0.75, 0.12, 0.12), 0.0, 0.6)
			var xf := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-8), 0, 0)), Vector3(0, 0.78, 0.0))
			_add_mesh_on(&"head", MeshKit.headband(), band, xf)
		2:
			var gold := MeshKit.material(Color(1.0, 0.78, 0.3), 0.9, 0.25)
			for side in [-1.0, 1.0]:
				var xf2 := Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3(side * 0.56, 0.32, 0.02))
				_add_mesh_on(&"head", MeshKit.earring(), gold, xf2)
		3:
			var petal := MeshKit.material(Color(1.0, 0.55, 0.75), 0.0, 0.5)
			petal.cull_mode = BaseMaterial3D.CULL_DISABLED
			var xf3 := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(70), deg_to_rad(15))), Vector3(0.5, 0.8, 0.12))
			_add_mesh_on(&"head", MeshKit.flower(), petal, xf3)
			var center := MeshKit.material(Color(1.0, 0.85, 0.2), 0.0, 0.5)
			var dot := SphereMesh.new()
			dot.radius = 0.04
			dot.height = 0.08
			_add_mesh_on(&"head", dot, center, xf3.translated_local(Vector3(0, 0, 0.02)))


func _add_extra(kind: StringName, d: ItemData, item: ItemInstance) -> void:
	var col := d.tint if d.tint_strength > 0.0 else Color(0.7, 0.7, 0.75)
	var metal_mat := MeshKit.material(col, 0.7, 0.35, 0.6 if item.rarity >= Rarity.LEGENDARY else 0.0)
	match kind:
		&"pauldrons":
			for bone: StringName in [&"upperarm.l", &"upperarm.r"]:
				_add_mesh_on(bone, MeshKit.pauldron(), metal_mat, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.06)))
		&"boot_cuffs":
			for bone2: StringName in [&"lowerleg.l", &"lowerleg.r"]:
				_add_mesh_on(bone2, MeshKit.boot_cuff(), metal_mat, Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0)))
		&"bow":
			var wood := MeshKit.material(d.tint if d.tint_strength > 0.0 else Color(0.45, 0.28, 0.14), 0.1, 0.6, 0.8 if item.rarity >= Rarity.LEGENDARY else 0.0)
			_add_mesh_on(&"handslot.l", MeshKit.bow(), wood, Transform3D(Basis.from_euler(Vector3(0, PI, 0)), Vector3(0, 0.05, 0)))
		&"amulet":
			var gem := MeshKit.material(Rarity.color(item.rarity), 0.3, 0.2, 1.2)
			_add_mesh_on(&"chest", MeshKit.gem(), gem, Transform3D(Basis.IDENTITY.scaled(Vector3(0.7, 0.9, 0.5)), Vector3(0, 0.12, 0.3)))


# ------------------------------------------------------------------ animation
func has_anim(anim_name: StringName) -> bool:
	return anim != null and anim.has_animation(anim_name)


func play_loop(anim_name: StringName, blend := 0.18, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(anim_name):
		return
	if Time.get_ticks_msec() / 1000.0 < _action_until:
		return
	if _current_loop == anim_name and anim.is_playing() and anim.current_animation == anim_name:
		anim.speed_scale = speed
		return
	_current_loop = anim_name
	anim.play(anim_name, blend)
	anim.speed_scale = speed


## Plays a one-shot animation and returns its real duration in seconds.
func play_action(anim_name: StringName, speed := 1.0, blend := 0.08) -> float:
	if anim == null or not anim.has_animation(anim_name):
		return 0.0
	var a := anim.get_animation(anim_name)
	anim.play(anim_name, blend)
	anim.speed_scale = maxf(speed, 0.05)
	anim.seek(0.0, true)
	var dur := a.length / maxf(speed, 0.05)
	_action_until = Time.get_ticks_msec() / 1000.0 + dur * 0.92
	_current_loop = &""
	return dur


func cancel_action() -> void:
	_action_until = 0.0


func is_in_action() -> bool:
	return Time.get_ticks_msec() / 1000.0 < _action_until


func hand(right := true) -> Node3D:
	if skeleton == null:
		return self
	return _attachment(&"handslot.r" if right else &"handslot.l")
