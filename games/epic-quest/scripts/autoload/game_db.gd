extends Node
## Loads every data Resource once and serves look-ups by id.

const DIRS := {
	"classes": "res://resources/classes",
	"skills": "res://resources/skills",
	"weapons": "res://resources/weapons",
	"armor": "res://resources/armor",
	"items": "res://resources/items",
	"monsters": "res://resources/monsters",
	"loot_tables": "res://resources/loot_tables",
	"quests": "res://resources/quests",
	"regions": "res://resources/regions",
}

var classes: Dictionary = {}      ## StringName -> CharacterClassData
var items: Dictionary = {}        ## StringName -> ItemData (weapons + armour + items)
var monsters: Dictionary = {}
var loot_tables: Dictionary = {}
var quests: Dictionary = {}
var regions: Dictionary = {}
var skills: Dictionary = {}
var class_order: Array[StringName] = [&"knight", &"mage", &"archer", &"berserker", &"assassin", &"druid"]
var sets: Dictionary = {
	&"dragonslayer": {"name": "Доспехи Драконоборца", "bonus": {2: {&"max_hp": 150.0, &"fire_res": 0.15}, 4: {&"attack": 25.0, &"spell_power": 25.0, &"crit_damage": 0.25}}},
	&"meadow_warden": {"name": "Облачение Стража Лугов", "bonus": {2: {&"hp_regen": 4.0, &"move_speed": 0.05}, 3: {&"armor": 40.0, &"dodge": 0.04}}},
	&"bone_lord": {"name": "Регалии Костяного Владыки", "bonus": {2: {&"lifesteal": 0.03}, 3: {&"crit_chance": 0.06, &"attack": 15.0}}},
}


func _ready() -> void:
	for key in DIRS:
		for res in _load_dir(DIRS[key]):
			_register(key, res)
	TalentExtra.apply()
	print("[GameDB] classes=%d items=%d monsters=%d loot=%d quests=%d" % [classes.size(), items.size(), monsters.size(), loot_tables.size(), quests.size()])
	if OS.get_cmdline_user_args().has("--self-check") or OS.get_cmdline_args().has("--self-check"):
		DataCheck.run_and_quit.call_deferred(get_tree())


## On quit, release everything held in static caches before the engine shuts
## its servers down (otherwise template nodes leak and release builds may crash
## on exit).
func _exit_tree() -> void:
	ModelLibrary.clear()
	IconPainter.clear_cache()
	Vegetation._mesh_cache.clear()
	MeshKit._cache.clear()
	Vfx._slash_meshes.clear()
	Vfx._particle_mat = null
	Vfx._soft_tex = null
	Vfx._sphere = null
	Vfx._quad = null
	LootDrop._beam_shader = null
	Enemy._bar_material = null
	Enemy._overlay_shader = null


func _register(key: String, res: Resource) -> void:
	if not ("id" in res):
		return   # helper resources such as the affix pool live next to tables
	var rid: StringName = res.get("id")
	match key:
		"classes": classes[rid] = res
		"skills": skills[rid] = res
		"weapons", "armor", "items": items[rid] = res
		"monsters": monsters[rid] = res
		"loot_tables": loot_tables[rid] = res
		"quests": quests[rid] = res
		"regions": regions[rid] = res


func _load_dir(path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("GameDB: missing folder " + path)
		return out
	var files := dir.get_files()
	files.sort()
	for f in files:
		var file := f.trim_suffix(".remap")   # exported builds rename resources
		if not file.ends_with(".tres") and not file.ends_with(".res"):
			continue
		var res := load(path.path_join(file))
		if res:
			out.append(res)
	return out


func get_item(id: StringName) -> ItemData:
	return items.get(id) as ItemData


func get_class_data(id: StringName) -> CharacterClassData:
	return classes.get(id) as CharacterClassData


func get_monster(id: StringName) -> MonsterData:
	return monsters.get(id) as MonsterData


func get_loot_table(id: StringName) -> LootTable:
	return loot_tables.get(id) as LootTable


func get_region(id: StringName) -> RegionData:
	return regions.get(id) as RegionData


func get_quest(id: StringName) -> QuestData:
	return quests.get(id) as QuestData


func equipment_pool() -> Array[ItemData]:
	var pool: Array[ItemData] = []
	for it: ItemData in items.values():
		if it.is_equipment() and it.can_drop:
			pool.append(it)
	return pool


func regions_sorted() -> Array[RegionData]:
	var arr: Array[RegionData] = []
	for r: RegionData in regions.values():
		arr.append(r)
	arr.sort_custom(func(a: RegionData, b: RegionData) -> bool: return a.order < b.order)
	return arr
