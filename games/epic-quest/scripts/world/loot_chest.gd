class_name LootChest
extends Interactable
## Treasure chest. Opens once per save (id stored in GameState.opened_chests),
## optionally requires a key item, and spills loot from its table.

@export var chest_id: StringName = &""
@export var loot_table: StringName = &"chest_common"
@export var level := 1
@export var golden := false
@export var key_item: StringName = &""
var _model: Node3D
var _lid: Node3D
var _opened := false


func _ready() -> void:
	add_to_group(&"chests")
	super._ready()
	_model = ModelLibrary.instance("res://assets/models/dungeon/chest_gold.glb" if golden else "res://assets/models/dungeon/chest.glb")
	if _model:
		add_child(_model)
		for mi in ModelLibrary.meshes(_model):
			if String(mi.name).to_lower().contains("lid") or String(mi.name).to_lower().contains("top"):
				_lid = mi
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.2, 1.3)
	cs.shape = box
	cs.position.y = 0.6
	body.add_child(cs)
	add_child(body)
	_opened = GameState.opened_chests.has(chest_id)
	if _opened:
		_show_open()
	prompt = "Открыть сундук" if key_item == &"" else "Открыть сундук (нужен ключ)"


func can_interact() -> bool:
	return not _opened


func interact(_p: Node3D) -> void:
	if _opened:
		return
	if key_item != &"" and GameState.inventory.count(key_item) <= 0:
		var kd := GameDB.get_item(key_item)
		EventBus.notify.emit("Нужен предмет: " + (kd.display_name if kd else String(key_item)), Color(1, 0.6, 0.4))
		return
	if key_item != &"":
		GameState.inventory.consume(key_item, 1)
	_opened = true
	GameState.opened_chests.append(chest_id)
	Audio.play_at(&"chest_open", global_position)
	_show_open()
	var stats := GameState.get_stats()
	var res := LootGenerator.roll_table(loot_table, level, 1 if golden else 0, float(stats.get(Stats.MAGIC_FIND, 0.0)), float(stats.get(Stats.GOLD_FIND, 0.0)), Vector2i(8, 20))
	var origin := global_position + Vector3.UP * 1.0
	LootDrop.spawn_gold(origin, int(res["gold"]))
	for it: ItemInstance in res["items"]:
		LootDrop.spawn_item(origin, it)
	Vfx.burst(origin, Color(1, 0.85, 0.4), 30, 4.0, 0.2, 0.8, -2.0)
	SaveManager.save_game()


func _show_open() -> void:
	if _lid:
		var tw := create_tween()
		tw.tween_property(_lid, "rotation:x", deg_to_rad(-100.0), 0.4).set_trans(Tween.TRANS_BACK)
