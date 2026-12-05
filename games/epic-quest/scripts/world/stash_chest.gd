class_name StashChest
extends Interactable
## The town storage: opens the stash screen (items kept between adventures).


func _ready() -> void:
	super._ready()
	prompt = "Открыть хранилище"
	var m := ModelLibrary.instance("res://assets/models/dungeon/chest_gold.glb")
	if m:
		add_child(m)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.2, 1.3)
	cs.shape = box
	cs.position.y = 0.6
	body.add_child(cs)
	add_child(body)


func interact(_p: Node3D) -> void:
	Audio.play_at(&"chest_open", global_position)
	EventBus.open_ui.emit(&"stash", self)
