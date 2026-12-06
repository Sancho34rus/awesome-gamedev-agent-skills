extends Node
## Developer check: loads every script and shader of the game with the
## autoloads present and reports compile failures. Run with
## `godot --headless --path . res://tools/load_all.tscn`.

var _bad := 0


func _ready() -> void:
	for dir in ["res://scripts", "res://tools", "res://assets/shaders"]:
		_walk(dir)
	print("[load_all] done, %d failures" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


func _walk(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	for d in da.get_directories():
		_walk(path.path_join(d))
	for f in da.get_files():
		var full := path.path_join(f)
		if f.ends_with(".gd"):
			var s := ResourceLoader.load(full, "", ResourceLoader.CACHE_MODE_REUSE) as GDScript
			if s == null or not s.can_instantiate():
				if not (s != null and s.is_abstract()):
					_bad += 1
					print("[load_all] SCRIPT FAIL ", full)
		elif f.ends_with(".gdshader"):
			var sh := load(full) as Shader
			var mat := ShaderMaterial.new()
			mat.shader = sh
			if sh == null or sh.get_shader_uniform_list().is_empty() and sh.code.replace("instance uniform", "").contains("uniform "):
				_bad += 1
				print("[load_all] SHADER FAIL ", full)
