class_name Portraits
extends RefCounted
## Painted class portraits (assets/portraits/<class>_<gender>.jpg). Classes
## without art fall back to their procedural icon, so callers must handle null.

const DIR := "res://assets/portraits/"
const ROUND_SHADER := preload("res://assets/shaders/ui_round_portrait.gdshader")


static func path(class_id: StringName, gender: String) -> String:
	return DIR + "%s_%s.jpg" % [class_id, "male" if gender == "male" else "female"]


static func texture(class_id: StringName, gender: String) -> Texture2D:
	var p := path(class_id, gender)
	if not ResourceLoader.exists(p):
		return null
	return load(p) as Texture2D


## A TextureRect showing the portrait, cropped to fill; `round` masks it to a circle.
static func view(class_id: StringName, gender: String, round := false) -> TextureRect:
	var tex := texture(class_id, gender)
	if tex == null:
		return null
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if round:
		var mat := ShaderMaterial.new()
		mat.shader = ROUND_SHADER
		mat.set_shader_parameter(&"rim", Color(0.45, 0.6, 1.0, 0.35))
		tr.material = mat
	return tr
