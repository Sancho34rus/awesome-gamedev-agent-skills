class_name TalentData
extends Resource
## A node of a class talent tree. Branch = column, tier = row.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var icon := &"star"
@export var branch := 0
@export var tier := 0
@export var max_rank := 3
@export var stats_per_rank := {}        ## flat or percent stat bonus per rank
@export var skill_bonus := {}           ## skill id -> damage multiplier bonus per rank


func points_required() -> int:
	return tier * 3
