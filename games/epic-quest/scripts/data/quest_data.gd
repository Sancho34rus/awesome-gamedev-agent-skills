class_name QuestData
extends Resource
## Quest definition. Kinds: kill, collect, boss, explore, escort, dungeon, talk.

@export var id: StringName
@export var title := ""
@export_multiline var description := ""
@export var objective := ""
@export var kind := &"kill"
@export var target := &""               ## monster id / family / item id / area id / boss id
@export var count := 1
@export var giver := &""                ## npc id
@export var turn_in := &""
@export var requires: PackedStringArray = []
@export var min_level := 1
@export var story := false
@export var xp_reward := 100
@export var gold_reward := 50
@export var item_rewards: PackedStringArray = []
@export var reward_rarity := 1
@export var completion_text := ""
