extends Node
## Tracks quest progress by listening to gameplay events.

var active: Dictionary = {}          ## quest id -> progress
var completed: Array[StringName] = []


func _ready() -> void:
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.boss_defeated.connect(func(boss_id: StringName, _r: Array) -> void: _advance(&"boss", boss_id, 1))
	EventBus.area_discovered.connect(func(area: StringName, _n: String) -> void: _advance(&"explore", area, 1))
	EventBus.npc_rescued.connect(func(npc: StringName) -> void: _advance(&"escort", npc, 1))
	EventBus.dungeon_cleared.connect(func(dng: StringName) -> void: _advance(&"dungeon", dng, 1))
	EventBus.inventory_changed.connect(_refresh_collect)


func reset() -> void:
	active.clear()
	completed.clear()


func state(id: StringName) -> String:
	if completed.has(id):
		return "done"
	if active.has(id):
		var q := GameDB.get_quest(id)
		return "ready" if q and int(active[id]) >= q.count else "active"
	var q2 := GameDB.get_quest(id)
	if q2 == null:
		return "none"
	for r in q2.requires:
		if not completed.has(StringName(r)):
			return "locked"
	if GameState.level < q2.min_level:
		return "locked"
	return "available"


func progress(id: StringName) -> int:
	return int(active.get(id, 0))


func accept(id: StringName) -> void:
	if state(id) != "available":
		return
	active[id] = 0
	var q := GameDB.get_quest(id)
	EventBus.notify.emit("Новое задание: %s" % q.title, Color(1, 0.85, 0.35))
	Audio.play(&"quest")
	if q.kind == &"collect":
		_refresh_collect()
	elif q.kind == &"explore" and GameState.discovered_areas.has(q.target):
		active[id] = q.count
	EventBus.quest_updated.emit(id)


func turn_in(id: StringName) -> bool:
	if state(id) != "ready":
		return false
	var q := GameDB.get_quest(id)
	if q.kind == &"collect" and not GameState.inventory.consume(q.target, q.count):
		return false
	active.erase(id)
	completed.append(id)
	GameState.add_xp(q.xp_reward)
	GameState.add_gold(q.gold_reward)
	for item_id in q.item_rewards:
		var it: ItemInstance = null
		if String(item_id).begins_with("@"):
			var d := LootGenerator.pick_equipment(GameState.level)
			if d:
				it = LootGenerator.create(d.id, GameState.level, maxi(q.reward_rarity, d.min_rarity))
		else:
			it = LootGenerator.create(StringName(item_id), GameState.level, q.reward_rarity)
		if it == null:
			continue
		if not GameState.inventory.add(it):
			GameState.stash.add(it)
			EventBus.notify.emit("Награда отправлена на склад: %s" % it.display_name(), Color(1, 0.8, 0.4))
	EventBus.notify.emit("Задание выполнено: %s" % q.title, Color(0.45, 1.0, 0.5))
	Audio.play(&"quest_done")
	EventBus.quest_completed.emit(id)
	EventBus.quest_updated.emit(id)
	SaveManager.save_game()
	return true


func quests_for_npc(npc_id: StringName) -> Array[QuestData]:
	var out: Array[QuestData] = []
	for q: QuestData in GameDB.quests.values():
		var st := state(q.id)
		if (st == "available" and q.giver == npc_id) or (st == "ready" and (q.turn_in if q.turn_in != &"" else q.giver) == npc_id) or (st == "active" and q.giver == npc_id):
			out.append(q)
	out.sort_custom(func(a: QuestData, b: QuestData) -> bool: return a.story and not b.story)
	return out


func npc_marker(npc_id: StringName) -> String:
	var has_available := false
	for q: QuestData in GameDB.quests.values():
		var st := state(q.id)
		if st == "ready" and (q.turn_in if q.turn_in != &"" else q.giver) == npc_id:
			return "?"
		if st == "available" and q.giver == npc_id:
			has_available = true
	return "!" if has_available else ""


func talk_to(npc_id: StringName) -> void:
	for id in active.keys():
		var q := GameDB.get_quest(id)
		if q and q.kind == &"talk" and q.target == npc_id:
			active[id] = q.count
			EventBus.quest_updated.emit(id)


func active_quests() -> Array[QuestData]:
	var out: Array[QuestData] = []
	for id in active:
		var q := GameDB.get_quest(id)
		if q:
			out.append(q)
	out.sort_custom(func(a: QuestData, b: QuestData) -> bool: return a.story and not b.story)
	return out


func _on_enemy_killed(monster_id: StringName, family: StringName, _pos: Vector3, _lvl: int, _tier: int) -> void:
	_advance(&"kill", monster_id, 1)
	if family != monster_id:
		_advance(&"kill", family, 1)


func _advance(kind: StringName, target: StringName, amount: int) -> void:
	for id in active.keys():
		var q := GameDB.get_quest(id)
		if q == null or q.kind != kind or q.target != target:
			continue
		var before := int(active[id])
		if before >= q.count:
			continue
		active[id] = mini(q.count, before + amount)
		EventBus.quest_updated.emit(id)
		if int(active[id]) >= q.count:
			EventBus.notify.emit("Цель выполнена: %s — вернитесь к заказчику" % q.title, Color(0.6, 1.0, 0.6))
			Audio.play(&"quest")


func _refresh_collect() -> void:
	for id in active.keys():
		var q := GameDB.get_quest(id)
		if q and q.kind == &"collect":
			var c := mini(q.count, GameState.inventory.count(q.target))
			if c != int(active[id]):
				var was_ready := int(active[id]) >= q.count
				active[id] = c
				EventBus.quest_updated.emit(id)
				if c >= q.count and not was_ready:
					EventBus.notify.emit("Собрано: %s — вернитесь к заказчику" % q.title, Color(0.6, 1.0, 0.6))


func to_dict() -> Dictionary:
	var a := {}
	for k in active:
		a[String(k)] = active[k]
	var c: Array = []
	for k in completed:
		c.append(String(k))
	return {"active": a, "completed": c}


func from_dict(d: Dictionary) -> void:
	reset()
	var a := SaveUtil.dict(d.get("active"))
	for k in a:
		if GameDB.get_quest(StringName(str(k))):
			active[StringName(str(k))] = maxi(0, SaveUtil.integer(a[k]))
	for k in SaveUtil.names(d.get("completed")):
		if GameDB.get_quest(k) and not completed.has(k):
			completed.append(k)
