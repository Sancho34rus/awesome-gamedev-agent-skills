class_name Flicker
extends Node
## Makes the parent light flicker like a flame.

var base_energy := 1.5
var _t := 0.0
var _light: Light3D


func _ready() -> void:
	_light = get_parent() as Light3D
	_t = randf() * 10.0


func _process(delta: float) -> void:
	if _light == null:
		return
	_t += delta
	_light.light_energy = base_energy * (0.85 + 0.1 * sin(_t * 9.0) + 0.06 * sin(_t * 23.0 + 1.3))
