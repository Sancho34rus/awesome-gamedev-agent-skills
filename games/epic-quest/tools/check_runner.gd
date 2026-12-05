extends Node
## Loads (= compiles) every GDScript of the game with the autoloads present.
## Run: godot --headless --path . res://tools/check_runner.tscn
## Compile errors are printed by the engine as "SCRIPT ERROR" lines.

func _ready() -> void:
	var files: Array[String] = []
	_collect("res://scripts", files)
	_collect("res://tools", files)
	var n := 0
	for f in files:
		if f == (get_script() as Script).resource_path:
			continue
		var s: Resource = load(f)
		n += 1
		if s == null or not (s as GDScript).can_instantiate():
			print("BROKEN ", f)
	print("checked %d scripts" % n)
	get_tree().quit()


func _collect(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d), out)
