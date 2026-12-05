class_name IconView
extends Control
## Draws a procedural icon (see IconPainter) on a rarity-tinted backdrop.

var icon_id: StringName = &"":
	set(v):
		icon_id = v
		queue_redraw()
var tint := Color.WHITE:
	set(v):
		tint = v
		queue_redraw()
var rarity := -1:
	set(v):
		rarity = v
		queue_redraw()
var dim := false:
	set(v):
		dim = v
		queue_redraw()
var backdrop := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if backdrop and rarity >= 0:
		var c := Rarity.color(rarity)
		var steps := 6
		for i in steps:
			var k := float(i) / steps
			var rr := rect.grow(-rect.size.x * 0.5 * k * 0.9)
			draw_rect(rr, Color(c, 0.05 + 0.05 * k), true)
	if icon_id == &"":
		return
	var pad := rect.size * 0.08
	IconPainter.paint(self, Rect2(rect.position + pad, rect.size - pad * 2.0), icon_id, tint)
	if dim:
		draw_rect(rect, Color(0, 0, 0, 0.55), true)
