class_name Interactable
extends Node3D
## Base for things the hero can use with the interact button.

@export var interact_radius := 2.4
@export var prompt := "Взаимодействовать"


func _ready() -> void:
	add_to_group(&"interactable")


func can_interact() -> bool:
	return true


func prompt_text() -> String:
	return prompt


func interact(_player: Node3D) -> void:
	pass
