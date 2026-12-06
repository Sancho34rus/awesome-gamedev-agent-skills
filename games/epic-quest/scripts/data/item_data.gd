class_name ItemData
extends Resource
## Item template. Random instances are rolled from it by LootGenerator.

enum Category { WEAPON, ARMOR, ACCESSORY, CONSUMABLE, MATERIAL, QUEST }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var category: Category = Category.WEAPON
@export var slot := &""                 ## helmet, chest, shoulders, gloves, legs, boots, necklace, ring, main_hand, off_hand
@export var weapon_type := &""          ## sword, greatsword, axe, greataxe, dagger, bow, crossbow, staff, wand, shield, tome
@export var two_handed := false
@export var item_level := 1
@export var required_level := 1
@export var min_rarity := 0
@export var max_rarity := 5
@export var base_stats := {}            ## stat -> Vector2(min, max) at item_level
@export var damage_type := &"physical"
@export var model_path := ""            ## scene used in the world, in hands and for the icon
@export var model_scale := 1.0
@export var grip_rotation := Vector3.ZERO
@export var grip_offset := Vector3.ZERO
@export var visual_parts: PackedStringArray = []   ## armour: "Source:Mesh" parts skinned to the hero rig
@export var extra_visual := &""         ## procedural add-on: pauldrons, boots, amulet, ring, bow
@export var tint := Color.WHITE
@export var tint_strength := 0.0
@export var icon := &""                 ## procedural fallback icon id
@export var class_restriction: PackedStringArray = []
@export var set_id := &""
@export var stack_max := 1
@export var base_price := 10
@export var heal_amount := 0.0          ## consumables: fraction of max hp
@export var mana_amount := 0.0          ## consumables: fraction of max mp
@export var source_text := ""
@export var drop_weight := 1.0
@export var rank := 1                   ## gear rank I–X (I = the original items; II–X from level 18, 32, 46, 62, 80, 110, 150, 200, 260)
@export var can_drop := true


func is_equipment() -> bool:
	return category == Category.WEAPON or category == Category.ARMOR or category == Category.ACCESSORY


func category_name() -> String:
	match category:
		Category.WEAPON: return "Оружие"
		Category.ARMOR: return "Броня"
		Category.ACCESSORY: return "Украшение"
		Category.CONSUMABLE: return "Расходник"
		Category.MATERIAL: return "Материал"
		_: return "Задание"


## Signature colour of each gear rank (runes, sparks and filigree on the model,
## the gem on the item icon).
static func rank_color(rank: int) -> Color:
	return [Color(0.8, 0.8, 0.8), Color(0.8, 0.8, 0.8), Color(0.62, 0.82, 1.0), Color(0.25, 0.95, 1.0),
		Color(1.0, 0.42, 0.1), Color(0.65, 0.72, 1.0), Color(1.0, 0.84, 0.35), Color(0.3, 1.0, 0.68),
		Color(0.76, 0.48, 1.0), Color(1.0, 0.26, 0.34), Color(0.94, 0.96, 1.0)][clampi(rank, 0, MAX_RANK)]


const MAX_RANK := 10
const RANK_NUMERALS: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
