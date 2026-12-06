class_name DataCheck
extends RefCounted
## Sanity check of the loaded game data. The exported game runs it with
## `-- --self-check` (CI does this on the real Linux build), the systems test
## runs it in the editor. It exists because an export once lost every
## PackedStringArray: classes had no weapons ("Для классов: никому"), druids
## could not equip anything and gear lost its look.


static func problems() -> Array[String]:
	var out: Array[String] = []
	if GameDB.classes.size() != GameDB.class_order.size():
		out.append("classes loaded: %d of %d" % [GameDB.classes.size(), GameDB.class_order.size()])
	for cid: StringName in GameDB.class_order:
		var cd := GameDB.get_class_data(cid)
		if cd == null:
			out.append("%s: class missing" % cid)
			continue
		if cd.allowed_weapons.is_empty():
			out.append("%s: no allowed weapons" % cid)
		if cd.basic_combo.is_empty() or cd.basic_attack == null:
			out.append("%s: no basic attack" % cid)
		if cd.branch_names.size() < 3 or cd.branch_names.has(""):
			out.append("%s: talent branch names lost" % cid)
		if cd.starting_items.is_empty():
			out.append("%s: no starting items" % cid)
		for sid: String in cd.starting_items:
			var sd := GameDB.get_item(StringName(sid))
			if sd == null:
				out.append("%s: starting item %s missing" % [cid, sid])
			elif sd.is_equipment() and not Crafting.classes_for(sd).has(cid):
				out.append("%s: cannot wear its starting item %s" % [cid, sid])
		var weapons := 0
		for d: ItemData in GameDB.items.values():
			if d.slot == &"main_hand" and Crafting.classes_for(d).has(cid):
				weapons += 1
		if weapons < 3:
			out.append("%s: only %d weapons to choose from" % [cid, weapons])
	# every weapon and off-hand belongs to somebody
	var looks := 0
	var locked := 0
	for d: ItemData in GameDB.items.values():
		if not d.is_equipment():
			continue
		if (d.slot == &"main_hand" or d.slot == &"off_hand") and Crafting.classes_for(d).is_empty():
			out.append("%s: no class can use it" % d.id)
		if d.visual_parts.size() > 0:
			looks += 1
		if d.class_restriction.size() > 0:
			locked += 1
	if looks < 20:
		out.append("only %d items have model parts" % looks)
	if locked < 4:
		out.append("only %d class-locked items (druid weapons lost their lock?)" % locked)
	# the druid gets weapons, an off-hand and shields
	var druid_off := GameDB.items.values().filter(func(d: ItemData) -> bool:
		return d.slot == &"off_hand" and Crafting.classes_for(d).has(&"druid"))
	if druid_off.size() < 3:
		out.append("druid: only %d off-hands" % druid_off.size())
	for m: MonsterData in GameDB.monsters.values():
		if m.attacks.is_empty():
			out.append("%s: no attacks" % m.id)
	# hero and monster models are smoothed at import (tools/import/smooth_models.gd):
	# the 622-triangle wolf must come out subdivided
	var wolf := ModelLibrary.template("res://assets/models/monsters/Wolf.glb")
	var wolf_tris := 0
	if wolf:
		for mi in ModelLibrary.meshes(wolf):
			for si in mi.mesh.get_surface_count():
				wolf_tris += (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	if wolf_tris < 2000:
		out.append("models are not smoothed (wolf has %d triangles)" % wolf_tris)
	# rank gear: every rank II-X exists for the base items
	var ranks := {}
	for d: ItemData in GameDB.items.values():
		ranks[d.rank] = int(ranks.get(d.rank, 0)) + 1
	for r in range(2, ItemData.MAX_RANK + 1):
		if int(ranks.get(r, 0)) < 20:
			out.append("only %d items of rank %d" % [int(ranks.get(r, 0)), r])
	return out


## `--self-check`: prints the result and quits (exit code 1 on problems).
static func run_and_quit(tree: SceneTree) -> void:
	var list := problems()
	if list.is_empty():
		print("[self-check] OK: %d classes, %d items, %d monsters, %d quests" % [GameDB.classes.size(), GameDB.items.size(), GameDB.monsters.size(), GameDB.quests.size()])
	else:
		for p in list:
			printerr("[self-check] FAIL: " + p)
	tree.quit(0 if list.is_empty() else 1)
