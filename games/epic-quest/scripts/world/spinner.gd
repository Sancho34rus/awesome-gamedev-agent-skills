class_name Spinner
extends Node
## Rotates its parent Node3D around `axis` through `pivot_offset` (local).

var axis := Vector3.BACK
var speed := 1.0
var pivot_offset := Vector3.ZERO
var _base: Transform3D
var _angle := 0.0
var _target: Node3D


func _ready() -> void:
	_target = get_parent() as Node3D
	if _target:
		_base = _target.transform
	_angle = randf() * TAU


func _process(delta: float) -> void:
	if _target == null:
		return
	_angle = fmod(_angle + speed * delta, TAU)
	var spin := Transform3D(Basis(axis, _angle), Vector3.ZERO)
	_target.transform = _base * Transform3D(Basis.IDENTITY, pivot_offset) * spin * Transform3D(Basis.IDENTITY, -pivot_offset)
