class_name RuneCircle
extends Control
## Glowing rune circle under the hero (reference: magic circle at her feet)
## with a soft violet light behind the figure.

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.9)
	var rx := size.x * 0.46
	# soft violet light behind the hero
	for i in 8:
		var k := 1.0 - float(i) / 8.0
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.45), 0.0, Vector2(1.0, 1.5))
		draw_circle(Vector2.ZERO, size.x * 0.42 * k, Color(0.55, 0.32, 1.0, 0.035))
	draw_set_transform(c, 0.0, Vector2(1.0, 0.28))
	for i in 6:
		draw_circle(Vector2.ZERO, rx * (1.0 - float(i) * 0.14), Color(0.62, 0.40, 1.0, 0.06))
	draw_arc(Vector2.ZERO, rx, 0.0, TAU, 64, Color(0.80, 0.66, 1.0, 0.85), 3.0, true)
	draw_arc(Vector2.ZERO, rx * 0.82, 0.0, TAU, 64, Color(0.70, 0.52, 1.0, 0.7), 2.0, true)
	draw_arc(Vector2.ZERO, rx * 0.5, 0.0, TAU, 48, Color(0.70, 0.52, 1.0, 0.55), 2.0, true)
	for i in 24:
		var a := TAU * float(i) / 24.0
		var d := Vector2(cos(a), sin(a))
		draw_line(d * rx * 0.84, d * rx * 0.98, Color(0.86, 0.76, 1.0, 0.7), 2.0, true)
	for i in 6:
		var a2 := TAU * float(i) / 6.0
		var a3 := TAU * float(i + 2) / 6.0
		draw_line(Vector2(cos(a2), sin(a2)) * rx * 0.8, Vector2(cos(a3), sin(a3)) * rx * 0.8, Color(0.74, 0.58, 1.0, 0.45), 1.5, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
