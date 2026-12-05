class_name HerbNode
extends Interactable
## Gatherable plant (collect quests, alchemy material). Regrows after a while.

@export var item_id: StringName = &"meadow_herb"
@export var regrow_time := 90.0
var _visual: Node3D
var _glow: CPUParticles3D
var _ready_to_pick := true


func _ready() -> void:
	super._ready()
	prompt = "Собрать: " + (GameDB.get_item(item_id).display_name if GameDB.get_item(item_id) else "растение")
	_visual = Node3D.new()
	add_child(_visual)
	var flowers := ModelLibrary.instance("res://assets/models/nature/Flower_3_Group.gltf")
	if flowers:
		_visual.add_child(flowers)
		flowers.scale = Vector3.ONE * 0.9
	var herb := ItemVisuals.build(GameDB.get_item(item_id), 0, 0.7)
	_visual.add_child(herb)
	herb.position = Vector3(0, 0.4, 0)
	_glow = Vfx.emitter(self, Color(1.0, 0.9, 0.4), 8, 0.12, 1.6, Vector3(0, 0.6, 0), Vector3(0.6, 0.3, 0.6))
	if _glow:
		_glow.position.y = 0.3


func can_interact() -> bool:
	return _ready_to_pick


func interact(p: Node3D) -> void:
	if not _ready_to_pick:
		return
	var it := ItemInstance.make(item_id, 1)
	if not GameState.inventory.add(it):
		EventBus.notify.emit("Сумка переполнена!", Color(1, 0.4, 0.3))
		return
	_ready_to_pick = false
	EventBus.item_looted.emit(it)
	Audio.play(&"pickup")
	if p is Player:
		(p as Player).model.play_action(&"PickUp", 1.6)
	Vfx.burst(global_position + Vector3.UP * 0.5, Color(1.0, 0.9, 0.4), 16, 2.5, 0.15, 0.6, 1.0)
	_visual.visible = false
	if _glow:
		_glow.emitting = false
	get_tree().create_timer(regrow_time).timeout.connect(func() -> void:
		_ready_to_pick = true
		_visual.visible = true
		if _glow:
			_glow.emitting = true)
