class_name HeroModel
extends Node3D
## Adult hero (Lineage-style proportions) built from one skinned model per
## gender that contains every switchable part: two outfit sets (R_* ranger,
## P_* peasant), cape, head, eyes, brow styles, elf ears and hairstyles
## (see tools/art/build_heroes.py, Quaternius CC0 assets). Parts are shown or
## hidden per class / equipment / appearance, every surface uses
## hero_skin.gdshader so skin, hair, eyes, makeup and the outfit palette are
## recoloured live. Weapons, shields, helmets and hats from the item database
## (KayKit meshes) are mounted through adapter nodes that reproduce the KayKit
## hand / head slot frames on this skeleton.

signal built

const MODEL := {"female": "res://assets/models/heroes/hero_female.glb", "male": "res://assets/models/heroes/hero_male.glb"}
const ANIMS := {"female": "res://assets/models/heroes/hero_anims_female.glb", "male": "res://assets/models/heroes/hero_anims_male.glb"}
const TEX := "res://assets/textures/heroes/"
## Lisa, the mage heroine (tools/art/mage_ref/lisa_mage.py): a fully dressed
## model per element on her own skeleton plus all 62 hero clips retargeted to
## it. Female mages use her unless appearance["lisa"] is false.
const LISA_DIR := "res://assets/models/heroes/lisa/"
const LISA_ANIMS := LISA_DIR + "lisa_anims.glb"
const LISA_ELEMENTS := ["fire", "nature", "frost", "arcane"]   ## by the "outfit" palette index
const LISA_OUTFIT_NAMES := ["Огненный наряд", "Наряд друида", "Наряд инея", "Наряд арканы"]
## Valkyrie, the knight heroine (tools/art/mage_ref/valk_rig.py, CC-BY 4.0
## "Valkyrie Crimson Herald" by junaid41): white-and-gold armour, crimson cloak,
## same 65-bone skeleton and retargeted clips. Female knights use her unless
## appearance["lisa"] (the "ready-made heroine" toggle) is false.
const VALK_DIR := "res://assets/models/heroes/valkyrie/"
## Demon Queen, the assassin heroine (tools/art/mage_ref/demon_rig.py, CC-BY 4.0
## "Dark Fantasy Demon Queen" by ItsKrish7): full 860k-triangle sculpt, bat wings,
## a 9-bone tail and an 8-chain overskirt on the same skeleton and clips.
const DEMON_DIR := "res://assets/models/heroes/demon/"
const DEMON_OUTFIT_NAMES := ["Королева демонов"]
## class -> heroine id; the creator toggle label per heroine
const HEROINE_CLASSES := {&"mage": "lisa", &"knight": "valk", &"assassin": "demon"}
const HEROINE_TOGGLE := {"lisa": "Лиза — героиня-маг (готовый образ)", "valk": "Валькирия — героиня-рыцарь (готовый образ)",
		"demon": "Королева демонов — героиня-ассасин (готовый образ)"}
const VALK_OUTFIT_NAMES := ["Багряный вестник"]
## The heroines rest in an A-pose: these are the global rest bases the slots must use
## so props sit in their hands exactly like on the T-posed hero rig (measured with
## tools/rest_eq_probe.gd: constant offset, 0.0° spread over all clips; identical
## for every heroine retargeted by seraphine_rig, i.e. Lisa and Valkyrie).
const LISA_REST_EQ := {
	"hand_r": Quaternion(-0.005612, -0.005611, 0.707085, 0.707084),
	"hand_l": Quaternion(-0.005612, 0.005611, -0.707084, 0.707085),
	"Head": Quaternion(0.009042, 0.0, 0.0, 0.999959),
	"spine_03": Quaternion(-0.098636, 0.0, 0.0, 0.995124),
}
const MAGE_WEAPONS := "res://assets/models/weapons/mage/"
const SHADER := preload("res://assets/shaders/hero_skin.gdshader")
const CHAR_DIR := "res://assets/models/characters/"
## Quaternius bodies are 1.8 m; the world was laid out for ~2.2-unit heroes.
const MODEL_SCALE := 1.2
const MASK_REFS := {"ranger": Vector4(0.275, 0.098, 0.585, 0.261), "peasant": Vector4(0.53, 0.106, 0.669, 0.266)}

const HAIR_STYLES := {
	"female": [
		{"name": "Длинные локоны", "mesh": "Hair_Long"},
		{"name": "Каре", "mesh": "Hair_Bob"},
		{"name": "Два пучка", "mesh": "Hair_Buns"},
		{"name": "Коса", "mesh": "Hair_Bob", "addon": "braid"},
		{"name": "Длинные с косой", "mesh": "Hair_Long", "addon": "braid"},
		{"name": "Короткая стрижка", "mesh": "Hair_SimpleParted"},
	],
	"male": [
		{"name": "Короткая стрижка", "mesh": "Hair_SimpleParted"},
		{"name": "Андеркат", "mesh": "Hair_SlickBack"},
		{"name": "Ёжик", "mesh": "Hair_Buzzed"},
		{"name": "Длинные волосы", "mesh": "Hair_Long"},
		{"name": "Воинская коса", "mesh": "Hair_SlickBack", "addon": "braid"},
		{"name": "Бритая голова", "mesh": ""},
	],
}
## "face" = makeup style (kept under the old key so saves stay compatible)
const FACES := ["Естественный вид", "Нежный макияж", "Яркий макияж", "Тёмный макияж"]
const FACES_MALE := ["Естественный вид", "Подведённые глаза", "Суровый взгляд", "Тёмный облик"]
const BROWS := ["Домиком", "Мягкие", "Прямые"]
const EARS := ["Человеческие", "Эльфийские", "Длинные эльфийские"]
const BEARDS := ["Без бороды", "Борода", "Усы", "Борода и усы"]
const PAINTS := ["Без раскраски", "Боевая раскраска", "Светящиеся руны", "Веснушки"]
const HEIGHTS := ["Невысокий рост", "Средний рост", "Высокий рост"]
const HEIGHT_SCALE := [0.95, 1.0, 1.05]
const OUTFITS := ["Цвета класса", "Лесные тона", "Ночные тона", "Королевские тона"]
const ACCESSORIES := ["Без украшений", "Венок из цветов", "Серебряная диадема", "Золотой обруч", "Серьги"]
const BODY_TYPES := ["slim", "athletic", "sturdy", "curvy"]
const BODY_NAMES := {"slim": "Стройное", "athletic": "Атлетичное", "sturdy": "Крепкое", "curvy": "Пышное"}
const HAIR_COLORS := ["2a1c14", "6b3a1e", "b5652b", "e8c27a", "f2e3b5", "dcdce8", "8a1f1f", "3f6a3a", "2d3f8f", "6a3a8a"]
const EYE_COLORS := ["2b7bd6", "8fd0ff", "3f8f3a", "38c060", "6b4423", "c28b16", "8c8c8c", "7a3fb5", "c040ff", "c02020"]
const SKIN_COLORS := ["fde0cf", "f4c8b0", "eab394", "d69a72", "a8714c", "6e4630", "b8acd8", "8a7fb0"]
const LIP_COLORS := ["c76a6a", "d8335a", "a8122e", "6a2a6a", "e0707a"]

## Quick looks for the creator ("Облик"): forest elf, dark elf, human.
const RACES := {
	"human": {"ears": 0, "skin_color": "eab394", "eye_color": "2b7bd6", "eye_glow": false, "paint": 0},
	"elf": {"ears": 1, "skin_color": "fde0cf", "eye_color": "38c060", "hair_color": "e8c27a", "eye_glow": false, "accessory": 1},
	"dark_elf": {"ears": 2, "skin_color": "b8acd8", "eye_color": "c040ff", "hair_color": "dcdce8", "eye_glow": true, "accessory": 2, "paint": 2, "face": 3},
}

## Per class: outfit parts by slot, and four palettes (class / forest / night /
## royal). Palette keys: p = primary cloth, s = secondary cloth, l = leather,
## m = metal (hex colours); "metal_leather" turns the leather into plate.
const CLASS_LOOK := {
	&"knight": {"chest": ["R_Body", "R_Belt1", "R_Belt2"], "gloves": ["R_Arms", "R_Bracers"], "legs": ["R_Legs"], "boots": ["R_Feet"],
		"shoulders": ["R_PauldronL", "R_PauldronR"], "cape": true, "metal_leather": true,
		"palettes": [{"p": "2c4f9e", "s": "1b2236", "l": "8c93a3", "m": "d9dde6"}, {"p": "3d6b35", "s": "1e2a1a", "l": "7f8a7a", "m": "c9c3a5"},
			{"p": "2a2a36", "s": "121218", "l": "4a4d5a", "m": "b7bccb"}, {"p": "8a1f2a", "s": "2a1418", "l": "b89a5a", "m": "f0cf6a"}]},
	&"berserker": {"chest": ["R_Body", "R_Belt1"], "gloves": ["R_Arms", "R_Bracers"], "legs": ["R_Legs"], "boots": ["R_Feet"],
		"shoulders": ["R_PauldronL"], "cape": false, "metal_leather": false,
		"palettes": [{"p": "8f1d1d", "s": "2a1612", "l": "5e3b22", "m": "a7a7ae"}, {"p": "5a6b2a", "s": "2a2614", "l": "6b4a2a", "m": "a7a090"},
			{"p": "2a2026", "s": "120e10", "l": "3a2a26", "m": "8f8f99"}, {"p": "b0602a", "s": "3a1a10", "l": "6b3a1a", "m": "e8c060"}]},
	&"assassin": {"chest": ["R_Body", "R_Belt1", "R_Belt2"], "gloves": ["R_Arms", "R_Bracers"], "legs": ["R_Legs"], "boots": ["R_Feet"],
		"shoulders": [], "cape": false, "metal_leather": false, "hood": true,
		"palettes": [{"p": "2a1f2e", "s": "121016", "l": "3a2a30", "m": "b0b4c4"}, {"p": "2f4a2a", "s": "141c12", "l": "3a3020", "m": "a0a090"},
			{"p": "1a1a24", "s": "08080c", "l": "222230", "m": "8a3a4a"}, {"p": "5a1a2a", "s": "1a0a10", "l": "3a1a20", "m": "e0c070"}]},
	&"archer": {"chest": ["R_Body", "R_Belt1", "R_Belt2"], "gloves": ["R_Arms", "R_Bracers"], "legs": ["R_Legs"], "boots": ["R_Feet"],
		"shoulders": ["R_PauldronL"], "cape": false, "metal_leather": false,
		"palettes": [{"p": "4f7a2a", "s": "22381a", "l": "6b4423", "m": "c0c0b5"}, {"p": "6a8a3a", "s": "2a3a1a", "l": "7a5a30", "m": "c8b88a"},
			{"p": "2a3040", "s": "121620", "l": "2e2a2a", "m": "a0a8b8"}, {"p": "2a6a5a", "s": "10302a", "l": "6a4a2a", "m": "e8c86a"}]},
	&"druid": {"chest": ["P_Body"], "gloves": ["P_Arms"], "legs": ["P_Legs"], "boots": ["R_Feet"],
		"shoulders": [], "cape": true, "metal_leather": false,
		"palettes": [{"p": "c9cf9a", "s": "3c4a22", "l": "5a4126", "m": "c9a24f"}, {"p": "e2d6a8", "s": "4a3a22", "l": "6b4a2a", "m": "b08a4a"},
			{"p": "8a8aa8", "s": "22223a", "l": "3a3048", "m": "c0c0d8"}, {"p": "e8e0c0", "s": "2a5a3a", "l": "5a3a20", "m": "f0d070"}]},
	&"mage": {"chest": ["P_Body"], "gloves": ["P_Arms"], "legs": ["P_Legs"], "boots": ["P_Feet"],
		"shoulders": [], "cape": true, "metal_leather": false,
		"palettes": [{"p": "e6dcc0", "s": "22307a", "l": "3a2a4a", "m": "e0b850"}, {"p": "d8e0c0", "s": "2a4a2a", "l": "4a3a22", "m": "c8a050"},
			{"p": "b8a8d8", "s": "1e1430", "l": "2a1a3a", "m": "c0b0ff"}, {"p": "f0e8d0", "s": "7a1a2a", "l": "3a1a20", "m": "f0d070"}]},
}

## Equipped armour -> outfit parts (by the KayKit source of the item visuals)
const ITEM_PARTS := {
	"Knight": {"chest": ["R_Body", "R_Belt1", "R_Belt2"], "gloves": ["R_Arms", "R_Bracers"], "legs": ["R_Legs"], "heavy": true},
	"Rogue": {"chest": ["R_Body", "R_Belt1"], "gloves": ["R_Arms", "R_Bracers"], "legs": ["R_Legs"]},
	"Barbarian": {"chest": ["R_Body", "R_Belt1"], "gloves": ["R_Arms"], "legs": ["R_Legs"]},
	"Mage": {"chest": ["P_Body"], "gloves": ["P_Arms"], "legs": ["P_Legs"]},
}
const ALL_OUTFIT := ["R_Body", "R_Belt1", "R_Belt2", "R_Arms", "R_Bracers", "R_Legs", "R_Feet", "R_Hood", "R_PauldronL", "R_PauldronR",
	"P_Body", "P_Arms", "P_Legs", "P_Feet", "Cape"]

## KayKit bone frames (global rest, KayKit model space) the item meshes were authored for.
const KAY_HANDSLOT := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
const KAY_TO_ADULT_HEAD := 0.27
## Per-hat fit on the adult head (offset in KayKit units, scale).
const HAT_FIT := {"Barbarian_Hat": [Vector3(0, 0.42, -0.06), 0.9]}

## Deterministic extra variety for townsfolk whose data only sets the basics.
static func npc_flavor(base: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var male := String(base.get("gender", "female")) == "male"
	var f := {"brows": rng.randi() % BROWS.size(), "outfit": rng.randi() % OUTFITS.size(), "height": [0, 1, 1, 2][rng.randi() % 4],
		"ears": [0, 0, 0, 0, 0, 0, 1, 2][rng.randi() % 8], "show_helmet": rng.randf() < 0.3}
	if male:
		f["beard"] = [0, 1, 2, 3, 3][rng.randi() % 5]
		f["face"] = 0
	else:
		f["face"] = 1 + rng.randi() % 2
		f["lip_color"] = LIP_COLORS[rng.randi() % 3]
		f["accessory"] = rng.randi() % ACCESSORIES.size()
	return f


static func face_names(gender: String) -> Array:
	return FACES_MALE if gender == "male" else FACES


var appearance: Dictionary = {}
var class_id: StringName = &"knight"
var anim: AnimationPlayer
var skeleton: Skeleton3D
var body_mod: BodyShapeModifier

var _rig_root: Node3D
var _gender := "female"
var _model_key := ""
var skirt: SkirtPhysics = null         ## Lisa's spring-bone overskirt (null for the modular hero)
var wings: WingFlap = null             ## Demon Queen's wing beat and tail sway (null otherwise)
var _lisa := ""                       ## Lisa element ("fire", ...) or "" for the modular hero
var _heroine := ""                    ## "lisa", "valk" or "" (modular hero)
var _staff_el := ""                   ## element of the staff Lisa holds ("" = none)
var _meshes: Dictionary = {}          ## part name -> MeshInstance3D from the model
var _parts: Array[Node] = []          ## added nodes (weapons, helmets, accessories)
var _attachments: Dictionary = {}     ## key -> Node3D adapter
var _current_loop := &""
var _action_until := 0.0
var _helmet_on := false

static var _libs: Dictionary = {}     ## gender -> AnimationLibrary
static var _tex: Dictionary = {}


# ------------------------------------------------------------------ build
func build(p_appearance: Dictionary, p_class: StringName, equipment: Dictionary) -> void:
	appearance = p_appearance.duplicate()
	class_id = p_class
	var gender := "male" if String(appearance.get("gender", "female")) == "male" else "female"
	var lisa := lisa_element(appearance, class_id)
	var heroine := heroine_of(appearance, class_id)
	var key := "lisa_" + lisa if lisa != "" else (heroine if heroine != "" else gender)
	if _rig_root == null or key != _model_key:
		if _rig_root:
			_rig_root.queue_free()
			remove_child(_rig_root)
		_gender = gender
		_lisa = lisa
		_heroine = heroine
		_model_key = key
		var path: String = MODEL[gender]
		if lisa != "":
			path = LISA_DIR + "lisa_mage_%s.glb" % lisa
		elif heroine == "valk":
			path = VALK_DIR + "valkyrie.glb"
		elif heroine == "demon":
			path = DEMON_DIR + "demon.glb"
		_rig_root = ModelLibrary.instance(path)
		if _rig_root == null:
			return
		_rig_root.name = "Rig"
		add_child(_rig_root)
		skeleton = ModelLibrary.find_skeleton(_rig_root)
		_meshes.clear()
		_attachments.clear()
		_parts.clear()
		_staff_el = ""
		for c in skeleton.get_children():
			if c is MeshInstance3D:
				_meshes[String(c.name)] = c
				(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		anim = AnimationPlayer.new()
		anim.name = "AnimationPlayer"
		_rig_root.add_child(anim)
		anim.add_animation_library(&"", rig_library(heroine if heroine != "" else gender))
		body_mod = BodyShapeModifier.new()
		body_mod.name = "BodyShape"
		skeleton.add_child(body_mod)
		skirt = SkirtPhysics.attach(skeleton) if heroine != "" else null
		wings = WingFlap.attach(skeleton) if heroine != "" else null
		_current_loop = &""
	var h := float(HEIGHT_SCALE[clampi(int(appearance.get("height", 1)), 0, 2)])
	_rig_root.scale = body_mod.configure_adult(String(appearance.get("body", "athletic"))) * MODEL_SCALE * h
	if _heroine == "":
		_apply_appearance()
	refresh_equipment(equipment)
	play_loop(&"Idle")
	built.emit()


static func rig_library(gender: String) -> AnimationLibrary:
	if _libs.has(gender):
		return _libs[gender]
	var lib := AnimationLibrary.new()
	var src_path: String = ANIMS.get(gender, ANIMS["female"])
	if gender == "lisa":
		src_path = LISA_ANIMS
	elif gender == "valk":
		src_path = VALK_DIR + "valkyrie_anims.glb"
	elif gender == "demon":
		src_path = DEMON_DIR + "demon_anims.glb"
	var src := ModelLibrary.instance(src_path)
	if src:
		var ap := ModelLibrary.find_anim_player(src)
		if ap and ap.has_animation_library(&""):
			lib = ap.get_animation_library(&"")
		src.free()
	ModelLibrary.set_loops(lib)
	for loop_name: StringName in [&"Talk", &"Dance", &"Spellcasting", &"Blocking"]:
		if lib.has_animation(loop_name):
			lib.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	_libs[gender] = lib
	return lib


## Lisa's element for this look, or "" when the modular hero is used.
static func lisa_element(look: Dictionary, cls: StringName) -> String:
	if cls != &"mage" or String(look.get("gender", "female")) == "male" or not bool(look.get("lisa", true)):
		return ""
	var el: String = LISA_ELEMENTS[clampi(int(look.get("outfit", 0)), 0, LISA_ELEMENTS.size() - 1)]
	return el if ResourceLoader.exists(LISA_DIR + "lisa_mage_%s.glb" % el) else ""


func is_lisa() -> bool:
	return _lisa != ""


## True for any ready-made heroine (Lisa, Valkyrie): fixed look, own rig.
func is_heroine() -> bool:
	return _heroine != ""


func heroine_id() -> String:
	return _heroine


## Ready-made heroine for this look and class ("lisa", "valk") or "".
static func heroine_of(look: Dictionary, cls: StringName) -> String:
	if String(look.get("gender", "female")) == "male" or not bool(look.get("lisa", true)):
		return ""
	match String(HEROINE_CLASSES.get(cls, "")):
		"lisa":
			return "lisa" if lisa_element(look, cls) != "" else ""
		"valk":
			return "valk" if ResourceLoader.exists(VALK_DIR + "valkyrie.glb") else ""
		"demon":
			return "demon" if ResourceLoader.exists(DEMON_DIR + "demon.glb") else ""
	return ""


## Element of Lisa's spells (1.10): her staff's element, else her outfit's.
## "" for the modular heroes (their skills keep their own colours).
func spell_element() -> String:
	if _lisa == "":
		return ""
	return _staff_el if _staff_el != "" else _lisa


static func tex(file: String) -> Texture2D:
	if not _tex.has(file):
		var path := TEX + file
		_tex[file] = load(path) if ResourceLoader.exists(path) else null
	return _tex[file]


func _show(part: String, on: bool) -> void:
	var mi: MeshInstance3D = _meshes.get(part)
	if mi:
		mi.visible = on


# ------------------------------------------------------------------ appearance
func _apply_appearance() -> void:
	var g := "f" if _gender == "female" else "m"
	var skin := Color.html(String(appearance.get("skin_color", "eab394")))
	var hair := Color.html(String(appearance.get("hair_color", "6b3a1e")))
	var eyes := Color.html(String(appearance.get("eye_color", "2b7bd6")))
	var makeup := clampi(int(appearance.get("face", 0)), 0, FACES.size() - 1)
	var paint := clampi(int(appearance.get("paint", 0)), 0, PAINTS.size() - 1)

	var face := _mat(1 + 1, "face_%s_albedo.jpg" % g, "face_%s_normal.jpg" % g)
	face.set_shader_parameter(&"makeup_tex", tex("face_makeup.png"))
	face.set_shader_parameter(&"paint_tex", tex("face_paint.png"))
	var female := _gender == "female"
	var lips := Color.html(String(appearance.get("lip_color", LIP_COLORS[0])))
	if makeup == 2 and String(appearance.get("lip_color", LIP_COLORS[0])) == LIP_COLORS[0]:
		lips = Color.html(LIP_COLORS[1])
	match makeup:
		0:
			face.set_shader_parameter(&"lip_color", Color(lips, 0.25 if female else 0.0))
			face.set_shader_parameter(&"liner_strength", 0.25 if female else 0.0)
			face.set_shader_parameter(&"shadow_color", Color(0.32, 0.2, 0.15, 0.0))
			face.set_shader_parameter(&"blush_strength", 0.2 if female else 0.05)
		1:
			face.set_shader_parameter(&"lip_color", Color(lips, 0.55))
			face.set_shader_parameter(&"liner_strength", 0.6)
			face.set_shader_parameter(&"shadow_color", Color(0.45, 0.28, 0.22, 0.25))
			face.set_shader_parameter(&"blush_strength", 0.4)
		2:
			face.set_shader_parameter(&"lip_color", Color(lips, 0.85))
			face.set_shader_parameter(&"liner_strength", 0.85)
			face.set_shader_parameter(&"shadow_color", Color(0.4, 0.18, 0.3, 0.45))
			face.set_shader_parameter(&"blush_strength", 0.5)
		3:
			face.set_shader_parameter(&"lip_color", Color(0.3, 0.1, 0.32, 0.8))
			face.set_shader_parameter(&"liner_strength", 0.95)
			face.set_shader_parameter(&"shadow_color", Color(0.18, 0.05, 0.25, 0.6))
			face.set_shader_parameter(&"blush_strength", 0.0)
	if not female:
		face.set_shader_parameter(&"lip_color", Color(lips, 0.0))
		face.set_shader_parameter(&"blush_strength", 0.0)
	face.set_shader_parameter(&"paint_mode", paint)
	var glow_eyes := bool(appearance.get("eye_glow", false))
	face.set_shader_parameter(&"paint_color", Color(eyes, 1.0) if paint == 2 else Color(0.08, 0.08, 0.1, 1.0))
	_set_mat("Face", face)

	var body := _mat(1, "body_%s_albedo.jpg" % g, "body_%s_normal.jpg" % g)
	var ear := _mat(6, "", "")
	var hair2 := _mat(3, "hair2_albedo.jpg", "hair2_normal.jpg")
	var hair1 := _mat(3, "hair1_albedo.jpg", "hair1_normal.jpg")
	var brow := _mat(5, "", "")
	var eye := _mat(4, "eye.png", "")
	eye.set_shader_parameter(&"eye_glow", 1.6 if glow_eyes else 0.0)
	for m: ShaderMaterial in [face, body, ear, hair1, hair2, brow, eye]:
		m.set_shader_parameter(&"skin_color", skin)
		m.set_shader_parameter(&"hair_color", hair)
		m.set_shader_parameter(&"eye_color", eyes)
	_set_mat("Eyes", eye)
	for e in ["Ear_1", "Ear_2"]:
		_set_mat(e, ear)
	for b in ["Brow_0", "Brow_1", "Brow_2"]:
		_set_mat(b, brow)
	for k: String in _meshes:
		if k.begins_with("Hair_"):
			var mi: MeshInstance3D = _meshes[k]
			var surf_mat := mi.mesh.surface_get_material(0)
			_set_mat(k, hair1 if surf_mat and surf_mat.resource_name == "M_Hair1" else hair2)
	# skin surfaces inside outfit meshes (bare arms of the ranger set)
	for k: String in _meshes:
		var mi2: MeshInstance3D = _meshes[k]
		for s in mi2.mesh.get_surface_count():
			var sm := mi2.mesh.surface_get_material(s)
			if sm and sm.resource_name == "M_Skin":
				mi2.set_surface_override_material(s, body)
	_skin_mat = body
	_hair_mat = hair2

	var brow_i := clampi(int(appearance.get("brows", 0)), 0, 2)
	for i in 3:
		_show("Brow_%d" % i, i == brow_i)
	_ears = clampi(int(appearance.get("ears", 0)), 0, 2)


var _skin_mat: ShaderMaterial
var _hair_mat: ShaderMaterial
var _ears := 0


func _mat(part: int, albedo: String, normal: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"part", part)
	if albedo != "":
		m.set_shader_parameter(&"albedo_tex", tex(albedo))
	if normal != "":
		m.set_shader_parameter(&"normal_tex", tex(normal))
	m.set_shader_parameter(&"use_normal", normal != "")
	return m


func _set_mat(part: String, m: Material) -> void:
	var mi: MeshInstance3D = _meshes.get(part)
	if mi == null:
		return
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, m)


# ------------------------------------------------------------------ equipment
func refresh_equipment(equipment: Dictionary) -> void:
	if skeleton == null:
		return
	for p in _parts:
		if is_instance_valid(p):
			p.get_parent().remove_child(p)
			p.queue_free()
	_parts.clear()
	_staff_el = ""
	if _heroine != "":
		_helmet_on = false
		_add_held_items(equipment)
		return
	var look: Dictionary = CLASS_LOOK.get(class_id, CLASS_LOOK[&"knight"])
	var palettes: Array = look["palettes"]
	var pal: Dictionary = palettes[clampi(int(appearance.get("outfit", 0)), 0, palettes.size() - 1)]

	for part in ALL_OUTFIT:
		_show(part, false)
	# slot -> parts, palette overrides and the item that styles them
	var slots := {}
	for slot: String in ["chest", "gloves", "legs", "boots"]:
		slots[slot] = {"parts": look[slot], "item": null, "heavy": bool(look.get("metal_leather", false))}
	for slot2: String in ["chest", "gloves", "legs"]:
		var it: ItemInstance = equipment.get(StringName(slot2))
		if it == null or it.data() == null:
			continue
		slots[slot2]["item"] = it
		for spec: String in it.data().visual_parts:
			var map: Dictionary = ITEM_PARTS.get(spec.get_slice(":", 0), {})
			if map.has(slot2):
				slots[slot2]["parts"] = map[slot2]
				slots[slot2]["heavy"] = bool(map.get("heavy", false)) or bool(look.get("metal_leather", false))
	var boots: ItemInstance = equipment.get(&"boots")
	if boots and boots.data():
		slots["boots"]["item"] = boots
		if boots.data().extra_visual == &"boot_cuffs":
			slots["boots"]["parts"] = ["R_Feet"]
	# shoulders: pauldron item, or the class look
	var shoulders: ItemInstance = equipment.get(&"shoulders")
	var shoulder_parts: Array = look["shoulders"]
	var cape_item: ItemInstance = null
	if shoulders and shoulders.data():
		var d := shoulders.data()
		if d.extra_visual == &"pauldrons":
			shoulder_parts = ["R_PauldronL", "R_PauldronR"]
		for spec2: String in d.visual_parts:
			if spec2.contains("Cape"):
				cape_item = shoulders
	slots["shoulders"] = {"parts": shoulder_parts, "item": shoulders, "heavy": true}
	# keep the bare-armed ranger arms from fighting with peasant sleeves
	if (slots["chest"]["parts"] as Array).has("P_Body") and (slots["gloves"]["parts"] as Array).has("R_Arms"):
		slots["gloves"]["parts"] = ["R_Arms", "R_Bracers"]
	for slot3: String in slots:
		var entry: Dictionary = slots[slot3]
		for part2: String in entry["parts"]:
			_show(part2, true)
			_style_outfit_part(part2, pal, entry["item"], bool(entry["heavy"]))

	# helmet: hood, or a KayKit helmet / hat on the head slot
	var helmet: ItemInstance = equipment.get(&"helmet")
	_helmet_on = false
	var hood := bool(look.get("hood", false)) and helmet == null
	if not bool(appearance.get("show_helmet", true)):
		helmet = null
		hood = false
	if helmet and helmet.data():
		for spec3: String in helmet.data().visual_parts:
			if spec3.begins_with("Rogue_Hooded"):
				hood = true
			else:
				_add_kaykit_part(spec3, helmet)
				_helmet_on = true
	if hood:
		_show("R_Hood", true)
		_style_outfit_part("R_Hood", pal, helmet, false)
	# cape
	if bool(look.get("cape", false)) or cape_item != null:
		_show("Cape", true)
		var cm := _outfit_material("Cape", 7, pal, cape_item, false)
		_set_mat("Cape", cm)

	# hair, beard, ears (under helmets the hair is tucked away)
	var styles: Array = HAIR_STYLES[_gender]
	var style: Dictionary = styles[clampi(int(appearance.get("hair_style", 0)), 0, styles.size() - 1)]
	var covered := _helmet_on or hood
	for k: String in _meshes:
		if k.begins_with("Hair_") and k != "Hair_Beard" and k != "Hair_Moustache":
			_show(k, not covered and k == String(style.get("mesh", "")))
	var beard := clampi(int(appearance.get("beard", 0)), 0, 3) if _gender == "male" else 0
	_show("Hair_Beard", beard == 1 or beard == 3)
	_show("Hair_Moustache", beard == 2 or beard == 3)
	_show("Ear_1", _ears == 1 and not _helmet_on)
	_show("Ear_2", _ears == 2 and not _helmet_on)
	if not covered and String(style.get("addon", "")) == "braid":
		_add_braid()
	if not _helmet_on:
		var acc := clampi(int(appearance.get("accessory", 0)), 0, ACCESSORIES.size() - 1)
		if acc > 0 and not (hood and acc != 4):
			_add_accessory(acc)

	_add_held_items(equipment)


## Weapons, shields, books and the bow; amulet.
func _add_held_items(equipment: Dictionary) -> void:
	for slot4: StringName in [&"main_hand", &"off_hand"]:
		var w: ItemInstance = equipment.get(slot4)
		if w == null or w.data() == null:
			continue
		var wd := w.data()
		if _lisa != "" and _add_lisa_weapon(wd, slot4):
			continue
		for spec4: String in wd.visual_parts:
			_add_kaykit_part(spec4, w)
		if wd.visual_parts.is_empty() and wd.model_path != "":
			_add_model(wd, slot4, w)
		if wd.extra_visual == &"bow":
			_add_bow(wd, w)
	var neck: ItemInstance = equipment.get(&"necklace")
	if neck and neck.data() and neck.data().extra_visual == &"amulet":
		_add_amulet(neck)


## Lisa carries her own staves, wand and grimoire (art_src/weapons/mage):
## the element follows the item's damage type, else her outfit.
func _add_lisa_weapon(d: ItemData, slot: StringName) -> bool:
	var file := ""
	match d.weapon_type:
		&"staff":
			var el := String(d.damage_type)
			if el == "lightning":
				el = "frost"
			if not el in LISA_ELEMENTS:
				el = _lisa
			file = "staff_%s.glb" % el
			_staff_el = el
		&"wand":
			file = "wand_star.glb"
		&"tome":
			file = "grimoire.glb"
	if file == "" or not ResourceLoader.exists(MAGE_WEAPONS + file):
		return false
	var inst := ModelLibrary.instance(MAGE_WEAPONS + file)
	if inst == null:
		return false
	var right := slot == &"main_hand"
	var tilt := weapon_tilt(file, right) if d.weapon_type != &"tome" else 0.0
	_hand_slot(right, 1.0, tilt).add_child(inst)
	for mi in ModelLibrary.meshes(inst):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_parts.append(inst)
	return true


func _palette_color(pal: Dictionary, key: String) -> Color:
	return Color.html(String(pal.get(key, "ffffff")))


func _outfit_material(part: String, mode: int, pal: Dictionary, item: ItemInstance, heavy: bool) -> ShaderMaterial:
	var set_name := "ranger" if part.begins_with("R_") else "peasant"
	var m := _mat(mode, "%s_albedo.jpg" % set_name if mode == 0 else "", "%s_normal.jpg" % set_name if mode == 0 else "")
	if mode == 0:
		m.set_shader_parameter(&"mask_tex", tex("%s_mask.png" % set_name))
		m.set_shader_parameter(&"orm_tex", tex("%s_orm.jpg" % set_name))
		m.set_shader_parameter(&"use_orm", true)
		m.set_shader_parameter(&"mask_refs", MASK_REFS[set_name])
	var primary := _palette_color(pal, "p")
	var secondary := _palette_color(pal, "s")
	var leather := _palette_color(pal, "l")
	var metal := _palette_color(pal, "m")
	var glow := 0.0
	var glow_col := Color.WHITE
	var rank := 1
	if item and item.data():
		var d := item.data()
		if d.tint_strength > 0.0:
			primary = primary.lerp(d.tint, clampf(d.tint_strength, 0.0, 1.0))
			secondary = secondary.lerp(d.tint.darkened(0.55), clampf(d.tint_strength, 0.0, 1.0) * 0.6)
		if item.rarity >= Rarity.EPIC:
			glow = 0.08 + 0.06 * (item.rarity - Rarity.EPIC)
			glow_col = Rarity.color(item.rarity)
		if item.upgrade >= 5:
			glow = maxf(glow, 0.05 + item.upgrade * 0.015)
		rank = d.rank
		# rarer gear gets a brighter metal finish
		metal = metal.lerp(Rarity.color(item.rarity).lightened(0.35), 0.12 * maxf(0.0, float(item.rarity) - 1.0))
	if heavy:
		leather = leather.lerp(metal.darkened(0.25), 0.7)
	m.set_shader_parameter(&"col_primary", Color(primary, 0.92))
	m.set_shader_parameter(&"col_secondary", Color(secondary, 0.9))
	m.set_shader_parameter(&"col_leather", Color(leather, 0.85 if heavy else 0.6))
	m.set_shader_parameter(&"col_metal", Color(metal, 0.75))
	m.set_shader_parameter(&"metallic_amount", 0.85)
	m.set_shader_parameter(&"glow_strength", glow)
	m.set_shader_parameter(&"glow_color", glow_col)
	m.set_shader_parameter(&"rank", rank)
	m.set_shader_parameter(&"rank_color", ItemData.rank_color(rank))
	return m


func _style_outfit_part(part: String, pal: Dictionary, item: ItemInstance, heavy: bool) -> void:
	var mi: MeshInstance3D = _meshes.get(part)
	if mi == null:
		return
	var m := _outfit_material(part, 0, pal, item, heavy)
	for s in mi.mesh.get_surface_count():
		var sm := mi.mesh.surface_get_material(s)
		if sm and sm.resource_name == "M_Skin":
			mi.set_surface_override_material(s, _skin_mat)
		else:
			mi.set_surface_override_material(s, m)


# ------------------------------------------------------------------ attachments
func _bone(name_hint: String) -> int:
	if skeleton == null:
		return -1
	var i := skeleton.find_bone(name_hint)
	if i < 0 and name_hint == "Head":
		for n in ["Head_2", "head"]:
			i = skeleton.find_bone(n)
			if i >= 0:
				break
	return i


func _bone_attachment(bone: String) -> BoneAttachment3D:
	var key := "bone:" + bone
	if _attachments.has(key) and is_instance_valid(_attachments[key]):
		return _attachments[key]
	var att := BoneAttachment3D.new()
	att.name = "att_" + bone
	skeleton.add_child(att)
	var idx := _bone(bone)
	att.bone_name = skeleton.get_bone_name(idx) if idx >= 0 else bone
	_attachments[key] = att
	return att


## A node on `bone` whose frame equals `frame` (model space) at rest, shifted
## by `offset` (model space metres) and scaled by `s`.
func _adapter(key: String, bone: String, frame: Basis, offset: Vector3, s: float) -> Node3D:
	if _attachments.has(key) and is_instance_valid(_attachments[key]):
		return _attachments[key]
	var att := _bone_attachment(bone)
	var n := Node3D.new()
	n.name = key
	att.add_child(n)
	var idx := _bone(bone)
	if idx >= 0:
		var inv := _rest_basis(idx).inverse()
		n.transform = Transform3D(inv * frame.scaled(Vector3.ONE * s), inv * offset)
	_attachments[key] = n
	return n


## KayKit "handslot" frame in the palm of this rig. `tilt` (radians) leans the
## held item back towards the wrist: the adult clips hold the fist level, so
## staves and two-handers would otherwise point at the camera.
func _hand_slot(right: bool, s: float, tilt := 0.0) -> Node3D:
	var bone := "hand_r" if right else "hand_l"
	var key := "kslot_%s_%.2f_%.2f" % ["r" if right else "l", s, tilt]
	var idx := _bone(bone)
	var palm := Vector3.ZERO
	if idx >= 0:
		var rest := _rest_basis(idx)
		# along the bone towards the fingers, a little to the palm side (down in T-pose)
		palm = rest.y * 0.085 + Vector3(0, -0.025, 0.012)
	# lean back towards the wrist, then roll the top outwards (away from the face)
	var roll := tilt * 0.48
	var frame := KAY_HANDSLOT * Basis(Vector3(0, 0, 1), tilt if right else -tilt) * Basis(Vector3(1, 0, 0), roll)
	return _adapter(key, bone, frame, palm, s)


## Global rest basis used to build slot frames (Lisa: T-pose equivalent).
func _rest_basis(idx: int) -> Basis:
	if _heroine != "":
		var bn := skeleton.get_bone_name(idx)
		if LISA_REST_EQ.has(bn):
			return Basis(LISA_REST_EQ[bn] as Quaternion)
	return skeleton.get_bone_global_rest(idx).basis.orthonormalized()


func _head_slot() -> Node3D:
	var s := KAY_TO_ADULT_HEAD * (1.07 if _gender == "male" else 1.0)
	return _adapter("kslot_head", "Head", Basis.IDENTITY, Vector3(0, -0.095 if _gender == "female" else -0.115, 0.004), s)


func _model_slot(bone: String, offset: Vector3) -> Node3D:
	return _adapter("mslot_%s_%s" % [bone, offset], bone, Basis.IDENTITY, offset, 1.0)


static func weapon_tilt(mesh_or_path: String, right: bool) -> float:
	var n := mesh_or_path.to_lower()
	if n.contains("staff") or n.contains("2h_") or n.contains("2h") or n.contains("crossbow"):
		return deg_to_rad(38.0)
	if not right or n.contains("shield") or n.contains("book") or n.contains("offhand"):
		return 0.0
	return deg_to_rad(12.0)


## 1.8.1: KayKit weapons are chunky toys. Keep the length, slim the cross
## section (x = blade width, z = thickness in the hand-slot frame).
static func weapon_slender(mesh_or_path: String) -> Vector3:
	var n := mesh_or_path.to_lower()
	if n.contains("skeleton_staff"):
		return Vector3(0.7, 1.0, 0.58)
	if n.contains("staff") or n.contains("wand"):
		return Vector3(0.72, 1.0, 0.72)
	if n.contains("shield"):
		return Vector3(0.94, 0.94, 0.62)
	if n.contains("axe"):
		return Vector3(0.76, 1.03, 0.66)
	if n.contains("knife") or n.contains("dagger"):
		return Vector3(0.78, 1.05, 0.7)
	if n.contains("sword") or n.contains("blade"):
		return Vector3(0.7, 1.06, 0.66)
	if n.contains("crossbow"):
		return Vector3(0.85, 0.85, 0.85)
	return Vector3.ONE


static func weapon_scale(mesh_or_path: String) -> float:
	var n := mesh_or_path.to_lower()
	if n.contains("staff"):
		return 0.72
	if n.contains("shield"):
		return 0.56
	if n.contains("spellbook") or n.contains("book"):
		return 0.6
	if n.contains("crossbow"):
		return 0.6
	return 0.56


## Copies an attached KayKit part (`Source:Mesh`) onto the matching slot.
func _add_kaykit_part(spec: String, item: ItemInstance) -> void:
	var src := spec.get_slice(":", 0)
	var mesh_name := spec.get_slice(":", 1)
	var path := CHAR_DIR + src + ".glb"
	if src.begins_with("Skeleton_") and not ResourceLoader.exists(path):
		path = "res://assets/models/weapons/" + src + ".glb"
	var tpl := ModelLibrary.template(path)
	if tpl == null:
		return
	var orig := tpl.find_child(mesh_name, true, false) as MeshInstance3D
	if orig == null or orig.skin != null:
		return     # skinned KayKit body parts are replaced by the outfit sets
	var parent := orig.get_parent()
	if not parent is BoneAttachment3D:
		return
	var kbone := String((parent as BoneAttachment3D).bone_name)
	var slot: Node3D
	match kbone:
		"handslot.r":
			slot = _hand_slot(true, weapon_scale(mesh_name), weapon_tilt(mesh_name, true))
		"handslot.l":
			slot = _hand_slot(false, weapon_scale(mesh_name), weapon_tilt(mesh_name, false))
		"head":
			slot = _head_slot()
		_:
			return
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = orig.mesh
	mi.transform = orig.transform
	if kbone.begins_with("handslot"):
		mi.transform = Transform3D(Basis.from_scale(weapon_slender(mesh_name)), Vector3.ZERO) * orig.transform
	if HAT_FIT.has(mesh_name):
		# KayKit hats are cut for the big chibi head: lift / shrink to the face
		var fit: Array = HAT_FIT[mesh_name]
		mi.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(fit[1])), fit[0]) * orig.transform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	slot.add_child(mi)
	_apply_item_materials(mi, item)
	_parts.append(mi)


func _add_model(d: ItemData, slot: StringName, item: ItemInstance) -> void:
	var inst := ModelLibrary.instance(d.model_path)
	if inst == null:
		return
	var s := weapon_scale(d.model_path)
	var right := slot == &"main_hand"
	var att := _hand_slot(right, s, weapon_tilt(d.model_path + ("_2h" if d.two_handed else ""), right))
	att.add_child(inst)
	inst.position = d.grip_offset
	inst.rotation_degrees = d.grip_rotation
	inst.scale = weapon_slender(d.model_path) * d.model_scale
	for mi in ModelLibrary.meshes(inst):
		_apply_item_materials(mi, item)
	_parts.append(inst)


## Item meshes (weapons, helmets) keep the KayKit gear shader look: tint,
## rarity glow and rank finish through hero_part.gdshader.
const GEAR_SHADER := preload("res://assets/shaders/hero_part.gdshader")


static var _item_mats: Dictionary = {}


func _apply_item_materials(mi: MeshInstance3D, item: ItemInstance) -> void:
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var orig := mi.mesh.surface_get_material(s) as StandardMaterial3D
		if orig == null:
			continue
		var key := "%d|%s|%d|%d|%s" % [orig.get_instance_id(), item.base_id if item else &"", item.rarity if item else -1, item.upgrade if item else 0, item.data().tint.to_html() if item and item.data() else ""]
		if _item_mats.has(key):
			mi.set_surface_override_material(s, _item_mats[key])
			continue
		if _item_mats.size() > 600:
			_item_mats.clear()
		var mat := ShaderMaterial.new()
		_item_mats[key] = mat
		mat.shader = GEAR_SHADER
		mat.set_shader_parameter(&"albedo_tex", orig.albedo_texture)
		if orig.albedo_texture == null:
			mat.set_shader_parameter(&"tint", orig.albedo_color)
			mat.set_shader_parameter(&"tint_strength", 1.0)
		if item and item.data():
			var d := item.data()
			if d.tint_strength > 0.0:
				mat.set_shader_parameter(&"tint", d.tint)
				mat.set_shader_parameter(&"tint_strength", d.tint_strength)
			var glow := 0.0
			var glow_col := Color.WHITE
			if item.rarity >= Rarity.EPIC:
				glow = 0.12 + 0.1 * (item.rarity - Rarity.EPIC)
				glow_col = Rarity.color(item.rarity)
			if item.upgrade >= 5:
				glow = maxf(glow, 0.08 + item.upgrade * 0.02)
			if d.category != ItemData.Category.ACCESSORY:
				mat.set_shader_parameter(&"metallic_amount", 0.25 + 0.08 * item.rarity)
			mat.set_shader_parameter(&"glow_strength", glow)
			mat.set_shader_parameter(&"glow_color", glow_col)
			mat.set_shader_parameter(&"rank", d.rank)
			mat.set_shader_parameter(&"rank_color", ItemData.rank_color(d.rank))
		mi.set_surface_override_material(s, mat)


func _add_mesh_on(slot: Node3D, mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	slot.add_child(mi)
	_parts.append(mi)
	return mi


func _add_bow(d: ItemData, item: ItemInstance) -> void:
	var wood := MeshKit.material(d.tint if d.tint_strength > 0.0 else Color(0.45, 0.28, 0.14), 0.1, 0.6, 0.8 if item.rarity >= Rarity.LEGENDARY else 0.0)
	_add_mesh_on(_hand_slot(false, 0.6), MeshKit.bow(), wood, Transform3D(Basis.from_euler(Vector3(0, PI, 0)), Vector3(0, 0.05, 0)))


func _add_amulet(item: ItemInstance) -> void:
	var gem := MeshKit.material(Rarity.color(item.rarity), 0.3, 0.2, 1.2)
	var chain := MeshKit.material(Color(0.95, 0.8, 0.4), 0.9, 0.3)
	var slot := _model_slot("spine_03", Vector3(0, 0.07, 0.115 if _gender == "female" else 0.105))
	_add_mesh_on(slot, MeshKit.gem(), gem, Transform3D(Basis.IDENTITY.scaled(Vector3(0.022, 0.03, 0.014)), Vector3.ZERO))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.075
	ring.outer_radius = 0.08
	_add_mesh_on(slot, ring, chain, Transform3D(Basis.from_euler(Vector3(deg_to_rad(-62), 0, 0)), Vector3(0, 0.075, -0.045)))


static var _skull_cache: Dictionary = {}


## Crown measurements of the current head from the face mesh (skeleton rest
## space): "top" y, band "center" ~6.5 cm under the top, half-sizes "rx"/"rz"
## of the head there, and "ear" (y, half-width at ear height).
func _skull_metrics() -> Dictionary:
	if _skull_cache.has(_gender):
		return _skull_cache[_gender]
	var res := {"top": 1.77, "center": Vector3(0, 1.7, -0.005), "rx": 0.085, "rz": 0.1, "ear": Vector2(1.6, 0.075)}
	var mi: MeshInstance3D = _meshes.get("Face")
	if mi and mi.mesh:
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top := -INF
		for v in verts:
			top = maxf(top, v.y)
		var band_y := top - 0.065
		var lo := Vector3(INF, 0, INF)
		var hi := Vector3(-INF, 0, -INF)
		var ear_y := top - 0.17
		var ear_w := 0.0
		for v in verts:
			if absf(v.y - band_y) < 0.008:
				lo = Vector3(minf(lo.x, v.x), 0, minf(lo.z, v.z))
				hi = Vector3(maxf(hi.x, v.x), 0, maxf(hi.z, v.z))
			if absf(v.y - ear_y) < 0.01 and v.z < 0.03:
				ear_w = maxf(ear_w, absf(v.x))
		if lo.x < hi.x:
			res = {"top": top, "center": Vector3((lo.x + hi.x) * 0.5, band_y, (lo.z + hi.z) * 0.5),
				"rx": (hi.x - lo.x) * 0.5, "rz": (hi.z - lo.z) * 0.5, "ear": Vector2(ear_y, ear_w if ear_w > 0.0 else 0.075)}
	_skull_cache[_gender] = res
	return res


## Head-relative helper frame: origin at the crown band centre, model axes.
func _skull() -> Node3D:
	var m := _skull_metrics()
	var idx := _bone("Head")
	var head := skeleton.get_bone_global_rest(idx).origin if idx >= 0 else Vector3(0, 1.55, 0)
	return _model_slot("Head", (m["center"] as Vector3) - head)


func _add_braid() -> void:
	var slot := _skull()
	var seg := SphereMesh.new()
	seg.radius = 0.5
	seg.height = 1.0
	seg.radial_segments = 10
	seg.rings = 6
	var mat := _hair_mat
	var long := _gender == "female"
	var rz_b := float(_skull_metrics()["rz"]) + 0.01
	var n := 9 if long else 6
	for i in n:
		var t := float(i) / float(n - 1)
		var r := lerpf(0.032, 0.016, t)
		var pos := Vector3(0, -0.09 - t * (0.42 if long else 0.26), -rz_b - 0.03 * sin(t * PI) - t * 0.02)
		var xf := Transform3D(Basis.from_euler(Vector3(0, 0, (0.35 if i % 2 == 0 else -0.35))).scaled(Vector3(r * 2.1, r * 3.1, r * 2.1)), pos)
		_add_mesh_on(slot, seg, mat, xf)
	var tie := MeshKit.material(Color(0.75, 0.15, 0.2), 0.0, 0.6)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.019
	cyl.bottom_radius = 0.019
	cyl.height = 0.022
	_add_mesh_on(slot, cyl, tie, Transform3D(Basis.IDENTITY, Vector3(0, -0.09 - (0.42 if long else 0.26) * 0.92, -rz_b - 0.03)))


func _add_accessory(acc: int) -> void:
	var slot := _skull()
	var m := _skull_metrics()
	var hair_pad := 0.0 if String(HAIR_STYLES[_gender][clampi(int(appearance.get("hair_style", 0)), 0, 5)].get("mesh", "")) == "" else 0.014
	var rx := float(m["rx"]) + hair_pad
	var rz := float(m["rz"]) + hair_pad
	if _gender == "male":
		rx *= 0.95
		rz *= 0.97
	var ring_scale := Vector3(rx / 0.1, 1.0, rz / 0.1)
	if _gender == "male" and acc in [2, 3]:
		slot = _model_slot("Head", (m["center"] as Vector3) - skeleton.get_bone_global_rest(_bone("Head")).origin + Vector3(0, -0.03, 0.0))
	match acc:
		1:   # flower crown
			var petal := MeshKit.material(Color(1.0, 0.97, 0.9), 0.0, 0.6)
			var heart := MeshKit.material(Color(1.0, 0.78, 0.2), 0.0, 0.5)
			var leaf := MeshKit.material(Color(0.2, 0.45, 0.15), 0.0, 0.6)
			var sph := SphereMesh.new()
			sph.radius = 0.5
			sph.height = 1.0
			sph.radial_segments = 8
			sph.rings = 4
			for i in 12:
				var a := -PI * 0.62 + float(i) / 11.0 * PI * 1.24
				var p := Vector3(sin(a) * (rx + 0.006), 0.018 + 0.014 * cos(a), cos(a) * (rz + 0.006))
				if i % 2 == 0:
					for k in 5:
						var b := float(k) / 5.0 * TAU
						_add_mesh_on(slot, sph, petal, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, b)).scaled(Vector3(0.022, 0.012, 0.006)), p + Vector3(cos(b) * 0.011, sin(b) * 0.011, 0)))
					_add_mesh_on(slot, sph, heart, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.011), p))
				else:
					_add_mesh_on(slot, sph, leaf, Transform3D(Basis.from_euler(Vector3(0, a, 0.4)).scaled(Vector3(0.026, 0.01, 0.014)), p))
		2:   # silver tiara with a glowing gem
			var silver := MeshKit.material(Color(0.86, 0.87, 0.95), 0.95, 0.22)
			var gem := MeshKit.material(Color(0.7, 0.35, 1.0), 0.2, 0.1, 1.6)
			var band := TorusMesh.new()
			band.inner_radius = 0.098
			band.outer_radius = 0.104
			_add_mesh_on(slot, band, silver, Transform3D(Basis.from_euler(Vector3(deg_to_rad(-14), 0, 0)) * Basis.from_scale(ring_scale * 1.02), Vector3(0, 0.012, 0.0)))
			var spike := CylinderMesh.new()
			spike.top_radius = 0.0
			spike.bottom_radius = 0.007
			spike.height = 0.04
			for i in 7:
				var a2 := -0.9 + float(i) * 0.3
				var hgt := 1.6 if i == 3 else 1.0
				_add_mesh_on(slot, spike, silver, Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20) * cos(a2), 0, -a2 * 0.4)) * Basis.from_scale(Vector3(1, hgt, 1)), Vector3(sin(a2) * rx * 1.02, 0.035 + 0.012 * hgt + 0.024 * cos(a2), cos(a2) * rz * 1.02)))
			var g := SphereMesh.new()
			g.radius = 0.011
			g.height = 0.022
			_add_mesh_on(slot, g, gem, Transform3D(Basis.IDENTITY, Vector3(0, 0.038, rz * 1.04 + 0.004)))
		3:   # golden circlet
			var gold := MeshKit.material(Color(1.0, 0.8, 0.35), 0.95, 0.25)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.1
			ring.outer_radius = 0.106
			_add_mesh_on(slot, ring, gold, Transform3D(Basis.from_euler(Vector3(deg_to_rad(-8), 0, 0)) * Basis.from_scale(ring_scale * 1.0), Vector3(0, 0.0, 0.0)))
			var gem2 := MeshKit.material(Color(0.2, 0.75, 1.0), 0.2, 0.1, 0.9)
			var g2 := SphereMesh.new()
			g2.radius = 0.009
			g2.height = 0.018
			_add_mesh_on(slot, g2, gem2, Transform3D(Basis.IDENTITY, Vector3(0, 0.008, rz * 1.0 + 0.006)))
		4:   # earrings
			var gold2 := MeshKit.material(Color(1.0, 0.8, 0.35), 0.95, 0.25)
			var hoop := TorusMesh.new()
			hoop.inner_radius = 0.009
			hoop.outer_radius = 0.012
			for side in [-1.0, 1.0]:
				var ear: Vector2 = m["ear"]
				var ear_off := (m["center"] as Vector3)
				_add_mesh_on(slot, hoop, gold2, Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3(side * (ear.y + 0.004), ear.x - ear_off.y - 0.035, -0.005 - ear_off.z)))


# ------------------------------------------------------------------ animation
## Seconds into each one-shot clip (at speed 1) where the blow lands / the
## spell leaves the hand, measured from the weapon-tip speed of the clips in
## hero_anims_*.glb. Combat keeps the skill's tuned impact_delay and plays the
## clip at the rate that puts this frame exactly on it.
const IMPACT := {
	&"1H_Melee_Attack_Chop": 0.22, &"Dualwield_Melee_Attack_Slice": 0.22,
	&"1H_Melee_Attack_Slice_Diagonal": 0.27, &"2H_Melee_Attack_Slice": 0.3,
	&"1H_Melee_Attack_Slice_Horizontal": 0.23, &"Dualwield_Melee_Attack_Chop": 0.23,
	&"1H_Melee_Attack_Stab": 0.25, &"Dualwield_Melee_Attack_Stab": 0.25, &"2H_Melee_Attack_Stab": 0.3,
	&"1H_Melee_Attack_Jump_Chop": 0.52, &"2H_Melee_Attack_Chop": 0.4,
	&"2H_Melee_Attack_Spin": 0.53, &"2H_Melee_Attack_Spinning": 0.57,
	&"Throw": 0.45, &"Block_Attack": 0.3, &"Taunt": 0.4,
	&"1H_Ranged_Shoot": 0.1, &"2H_Ranged_Shoot": 0.25,
	&"Spellcast_Shoot": 0.68, &"Spellcast_Raise": 0.55, &"Spellcast_Summon": 1.5, &"Spellcast_Long": 1.9,
}


## Playback-rate factor that lines the clip's strike frame up with `impact_delay`.
func anim_rate(anim_name: StringName, impact_delay: float) -> float:
	if not IMPACT.has(anim_name) or impact_delay < 0.03:
		return 1.0
	return clampf(float(IMPACT[anim_name]) / impact_delay, 0.6, 3.0)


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
	return _hand_slot(right, 1.0)
