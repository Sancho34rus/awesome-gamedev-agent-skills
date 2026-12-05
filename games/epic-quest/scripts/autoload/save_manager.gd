extends Node
## JSON save game with versioning, backup and autosave (also on Android pause).

## Variables (not consts) so automated tests can use their own files.
var save_path := "user://savegame.json"
var backup_path := "user://savegame.bak.json"
const VERSION := 1
const AUTOSAVE_INTERVAL := 45.0

var _timer := 0.0
var autosave_enabled := true
## Set by the world scene so the hero position can be stored.
var position_provider: Callable


func _process(delta: float) -> void:
	if not GameState.has_character or not autosave_enabled or not Settings.autosave or position_provider.is_null():
		return
	_timer += delta
	if _timer >= AUTOSAVE_INTERVAL:
		_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if GameState.has_character and position_provider.is_valid():
			save_game()


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_game() -> bool:
	if not GameState.has_character:
		return false
	if position_provider.is_valid():
		var p: Variant = position_provider.call()
		if p is Vector3:
			GameState.position = p
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"state": GameState.to_dict(),
		"quests": Quests.to_dict(),
	}
	# write to a temporary file first, so a crash or a full disk mid-write never
	# destroys the existing save
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write %s (%d)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if _read(tmp).is_empty():
		push_error("SaveManager: save verification failed")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	if FileAccess.file_exists(save_path) and not _read(save_path).is_empty():
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(backup_path))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path))
	return true


func load_game() -> bool:
	for path in [save_path, backup_path]:
		var data := _read(path)
		if data.is_empty():
			continue
		data = _migrate(data)
		var state := SaveUtil.dict(data.get("state"))
		if not SaveUtil.flag(state.get("has_character")):
			push_warning("SaveManager: %s has no playable character" % path)
			continue
		GameState.from_dict(state)
		if not GameState.has_character:   # e.g. unknown class
			push_warning("SaveManager: %s cannot be loaded" % path)
			GameState.reset_new_game()
			continue
		Quests.from_dict(SaveUtil.dict(data.get("quests")))
		return true
	return false


func delete_save() -> void:
	for p in [save_path, backup_path]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(txt) == OK and json.data is Dictionary:
		return json.data
	push_warning("SaveManager: corrupt save " + path)
	return {}


func _migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 0))
	if v < 1:
		data["version"] = 1
	return data
