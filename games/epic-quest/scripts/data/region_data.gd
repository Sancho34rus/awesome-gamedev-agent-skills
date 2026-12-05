class_name RegionData
extends Resource
## World region. Only regions with a scene are playable in this version.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var min_level := 1
@export var max_level := 10
@export var scene_path := ""
@export var color := Color.WHITE
@export var boss_name := ""
@export var order := 0
