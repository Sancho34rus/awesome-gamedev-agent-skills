class_name Portraits
extends RefCounted
## Rendered class portraits (assets/portraits/<class>_<gender>.jpg, head and
## shoulders) and the full-body hero art (assets/art/heroes/<class>_<gender>.jpg, a
## 1408x768 canvas with the hero in the middle). A missing portrait is cut
## from the full-body art (the head is near the top centre); a missing
## full-body picture falls back to the other gender. Callers must still
## handle null (procedural icon).

const DIR := "res://assets/portraits/"
const ART_DIR := "res://assets/art/heroes/"
## Part of the full-body canvas that holds the hero (relative coordinates).
const BODY_REGION := Rect2(0.3, 0.03, 0.4, 0.95)
const HEAD_REGION := Rect2(0.44, 0.08, 0.12, 0.22)
const ROUND_SHADER := preload("res://assets/shaders/ui_round_portrait.gdshader")


static func path(class_id: StringName, gender: String) -> String:
	return DIR + "%s_%s.jpg" % [class_id, "male" if gender == "male" else "female"]


static func texture(class_id: StringName, gender: String) -> Texture2D:
	var p := path(class_id, gender)
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	var full := _full_raw(class_id, gender, false)
	return _crop(full, HEAD_REGION) if full else null


static func _full_raw(class_id: StringName, gender: String, any_gender := false) -> Texture2D:
	var g := "male" if gender == "male" else "female"
	var p := ART_DIR + "%s_%s.jpg" % [class_id, g]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	if any_gender:
		var p2 := ART_DIR + "%s_%s.jpg" % [class_id, "female" if g == "male" else "male"]
		if ResourceLoader.exists(p2):
			return load(p2) as Texture2D
	return null


static func _crop(tex: Texture2D, rel: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex
	var sz := tex.get_size()
	at.region = Rect2(rel.position * sz, rel.size * sz)
	at.filter_clip = true
	return at


## Full-body hero art cropped to the figure (null when the class has none).
static func full_body(class_id: StringName, gender: String) -> Texture2D:
	var raw := _full_raw(class_id, gender)
	return _crop(raw, BODY_REGION) if raw else null


## TextureRect with the full-body art, kept whole and centred.
static func art_view(class_id: StringName, gender: String) -> TextureRect:
	var tex := full_body(class_id, gender)
	if tex == null:
		return null
	var tr := TextureRect.new()
	tr.name = "HeroArt"
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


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
		mat.set_shader_parameter(&"rim", Color(0.72, 0.52, 1.0, 0.4))
		tr.material = mat
	return tr
