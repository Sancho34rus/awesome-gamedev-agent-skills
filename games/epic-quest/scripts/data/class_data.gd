class_name CharacterClassData
extends Resource
## A playable class: stats, weapons, skills, talents and default look.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var tagline := ""
@export var icon := &"sword"
@export var color := Color.WHITE
@export var primary_attribute := &"strength"
@export var resource_label := "Мана"
@export var base_stats := {}
@export var growth_per_level := {}
@export var allowed_weapons: PackedStringArray = []
@export var allowed_offhands: PackedStringArray = []
@export var starting_items: PackedStringArray = []
@export var default_outfit := {}        ## slot -> "Source:MeshName" used when slot is empty
@export var branch_names: PackedStringArray = ["", "", ""]
@export var skills: Array[SkillData] = []
@export var talents: Array[TalentData] = []
@export var basic_attack: SkillData
@export var heavy_attack: SkillData
@export var idle_anim := &"Idle"
@export var run_anim := &"Running_A"
@export var walk_anim := &"Walking_A"
@export var combat_idle_anim := &"Idle"
@export var basic_combo: PackedStringArray = []   ## animation names cycled by the basic attack
@export var ranged := false
