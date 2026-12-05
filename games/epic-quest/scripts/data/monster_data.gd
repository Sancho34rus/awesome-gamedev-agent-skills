class_name MonsterData
extends Resource
## Monster archetype. Tiers (strong / elite / rare) and level scale these numbers.

@export var id: StringName
@export var display_name := ""
@export var family := &"beast"
@export var model_path := ""
@export var model_scale := 1.0
@export var model_rotation_y := 0.0
@export var tint := Color.WHITE
@export var tint_strength := 0.0
@export var uses_rig_library := false   ## KayKit skeletons share the hero animation library
@export var hide_meshes: PackedStringArray = []
@export var weapon_model := ""
@export var offhand_model := ""
@export var anims := {}                 ## idle, walk, run, hit, death, spawn, taunt -> animation name
@export var attacks: Array[Dictionary] = []   ## {name, anim, mult, range, radius, windup, cooldown, kind, status, speed}
@export var base_hp := 60.0
@export var hp_per_level := 18.0
@export var base_damage := 8.0
@export var damage_per_level := 2.2
@export var armor := 5.0
@export var damage_type := &"physical"
@export var resistances := {}
@export var move_speed := 2.0
@export var run_speed := 4.5
@export var aggro_range := 11.0
@export var leash_range := 30.0
@export var collision_radius := 0.5
@export var collision_height := 1.6
@export var xp := 20
@export var gold := Vector2i(1, 6)
@export var loot_table := &""
@export var is_boss := false
@export var hit_sound := &"hit_flesh"
@export var health_bar_height := 2.2
