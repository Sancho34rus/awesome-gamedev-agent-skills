@tool
extends "res://tools/import/smooth_models.gd"
## Weapons, shields and props: keep the authored hard edges (no smoothing),
## but bake ambient occlusion into vertex colours like the characters.

func _smooth() -> bool:
	return false
