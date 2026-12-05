extends Node
## JSON save game with versioning, backup and autosave (also on Android pause).

const SAVE_PATH := "user://savegame.json"
const BACKUP_PATH := "user://savegame.bak.json"
const VERSION := 1
const AUTOSAVE_INTERVAL := 45.0

var _timer := 0.0
var autosave_enabled := true
## Set by the world scene so the hero position can be stored.
var position_provider: Callable


func _process(delta: float) -> void:
	if not GameState.has_character or not autosave_enabled or position_provider.is_null():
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
	return FileAccess.file_exists(SAVE_PATH)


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
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(BACKUP_PATH))
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write %s (%d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func load_game() -> bool:
	var data := _read(SAVE_PATH)
	if data.is_empty():
		data = _read(BACKUP_PATH)
	if data.is_empty():
		return false
	data = _migrate(data)
	GameState.from_dict(data.get("state", {}))
	Quests.from_dict(data.get("quests", {}))
	return GameState.has_character


func delete_save() -> void:
	for p in [SAVE_PATH, BACKUP_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	push_warning("SaveManager: corrupt save " + path)
	return {}


func _migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 0))
	if v < 1:
		data["version"] = 1
	return data
