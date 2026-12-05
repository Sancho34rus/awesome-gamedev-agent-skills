class_name LootTable
extends Resource
## entries: {item: StringName or "@category", weight, min, max, chance}
## Special item ids: "@equipment" rolls any droppable gear near the monster level,
## "@set:<set_id>" rolls one piece of an item set.

@export var id: StringName
@export var rolls := Vector2i(0, 1)
@export var entries: Array[Dictionary] = []
@export var guaranteed: Array[Dictionary] = []
@export var gold_mult := 1.0
@export var rarity_bonus := 0.0         ## shifts rarity rolls upward (bosses)
@export var min_rarity := 0
