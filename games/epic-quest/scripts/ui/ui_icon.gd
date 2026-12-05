class_name UiIcon
extends Control
## Flat vector glyphs for menus and the HUD (navigation, header, settings
## rows): person, bag, sparkle, scroll, pin, gear, coin, gem, close… Drawn
## with canvas primitives so they stay sharp at any UI scale and need no
## font glyphs (every non-ASCII character must exist in the bundled fonts).

var icon: StringName = &"":
	set(v):
		icon = v
		queue_redraw()
var color := Color(0.96, 0.94, 1.0):
	set(v):
		color = v
		queue_redraw()


static func make(id: StringName, px := 32.0, col := Color(0.96, 0.94, 1.0)) -> UiIcon:
	var i := UiIcon.new()
	i.icon = id
	i.color = col
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y)
	var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
	paint(self, r, icon, color)


## Draws glyph `id` into `rect` of `ci`.
static func paint(ci: CanvasItem, rect: Rect2, id: StringName, col: Color) -> void:
	var o := rect.position
	var k := rect.size.x
	var shade := Color(0, 0, 0, 0.35)
	match id:
		&"person":
			ci.draw_circle(_pt(o, k, 0.5, 0.3), 0.17 * k, col)
			var body := PackedVector2Array()
			for i in 17:
				var a := PI + PI * float(i) / 16.0
				body.append(_pt(o, k, 0.5 + cos(a) * 0.33, 0.9 + sin(a) * 0.36))
			ci.draw_colored_polygon(body, col)
		&"people":
			ci.draw_circle(_pt(o, k, 0.36, 0.32), 0.13 * k, col)
			ci.draw_circle(_pt(o, k, 0.68, 0.36), 0.11 * k, Color(col, 0.75))
			for spec: Array in [[0.36, 0.86, 0.25, col], [0.7, 0.86, 0.2, Color(col, 0.75)]]:
				var pts := PackedVector2Array()
				for i in 13:
					var a := PI + PI * float(i) / 12.0
					pts.append(_pt(o, k, float(spec[0]) + cos(a) * float(spec[2]), float(spec[1]) + sin(a) * float(spec[2]) * 1.15))
				ci.draw_colored_polygon(pts, spec[3])
		&"bag":
			ci.draw_arc(_pt(o, k, 0.5, 0.3), 0.14 * k, PI, TAU, 12, col, _w(k, 0.07), true)
			_rrect(ci, Rect2(_pt(o, k, 0.2, 0.28), Vector2(0.6, 0.62) * k), 0.14 * k, col)
			_rrect(ci, Rect2(_pt(o, k, 0.2, 0.28), Vector2(0.6, 0.22) * k), 0.1 * k, col.darkened(0.25))
			_rrect(ci, Rect2(_pt(o, k, 0.33, 0.6), Vector2(0.34, 0.2) * k), 0.05 * k, col.darkened(0.3))
			ci.draw_rect(Rect2(_pt(o, k, 0.46, 0.46), Vector2(0.08, 0.1) * k), col.lightened(0.3))
		&"sparkle", &"skills":
			_star4(ci, _pt(o, k, 0.44, 0.56), 0.36 * k, 0.09 * k, col)
			_star4(ci, _pt(o, k, 0.78, 0.22), 0.16 * k, 0.045 * k, col)
		&"scroll", &"quests":
			_rrect(ci, Rect2(_pt(o, k, 0.24, 0.16), Vector2(0.52, 0.7) * k), 0.04 * k, col)
			ci.draw_circle(_pt(o, k, 0.24, 0.2), 0.08 * k, col.darkened(0.2))
			ci.draw_circle(_pt(o, k, 0.76, 0.82), 0.08 * k, col.darkened(0.2))
			for y: float in [0.34, 0.46, 0.58, 0.7]:
				ci.draw_line(_pt(o, k, 0.34, y), _pt(o, k, 0.66 if y < 0.65 else 0.54, y), shade, _w(k, 0.045))
		&"pin", &"map":
			var tip := _pt(o, k, 0.5, 0.92)
			var c := _pt(o, k, 0.5, 0.38)
			var rad := 0.27 * k
			var pts := PackedVector2Array()
			for i in 21:
				var a := deg_to_rad(150.0 - 300.0 * float(i) / 20.0) - PI * 0.5
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			pts.append(tip)
			ci.draw_colored_polygon(pts, col)
			ci.draw_circle(c, rad * 0.42, Color(0.15, 0.08, 0.3, 0.9))
		&"gear", &"settings":
			var c := _pt(o, k, 0.5, 0.5)
			for i in 8:
				var a := TAU * float(i) / 8.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				var t := PackedVector2Array([c + d * 0.25 * k + n * 0.08 * k, c + d * 0.43 * k + n * 0.06 * k,
					c + d * 0.43 * k - n * 0.06 * k, c + d * 0.25 * k - n * 0.08 * k])
				ci.draw_colored_polygon(t, col)
			ci.draw_circle(c, 0.3 * k, col)
			ci.draw_circle(c, 0.12 * k, Color(0.15, 0.08, 0.3, 0.95))
		&"coin":
			var c := _pt(o, k, 0.5, 0.5)
			ci.draw_circle(c, 0.44 * k, Color(0.72, 0.48, 0.12))
			ci.draw_circle(c, 0.38 * k, Color(1.0, 0.80, 0.28))
			ci.draw_arc(c, 0.3 * k, 0, TAU, 24, Color(0.85, 0.6, 0.15), _w(k, 0.04), true)
			_star5(ci, c, 0.2 * k, 0.09 * k, Color(1.0, 0.95, 0.65))
		&"gem":
			var top := [_pt(o, k, 0.22, 0.36), _pt(o, k, 0.36, 0.18), _pt(o, k, 0.64, 0.18), _pt(o, k, 0.78, 0.36)]
			var bottom := _pt(o, k, 0.5, 0.88)
			ci.draw_colored_polygon(PackedVector2Array([top[0], top[1], top[2], top[3], bottom]), Color(0.62, 0.36, 1.0))
			ci.draw_colored_polygon(PackedVector2Array([top[1], top[2], _pt(o, k, 0.6, 0.36), _pt(o, k, 0.4, 0.36)]), Color(0.85, 0.7, 1.0))
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.4, 0.36), _pt(o, k, 0.6, 0.36), bottom]), Color(0.75, 0.55, 1.0))
		&"close":
			ci.draw_line(_pt(o, k, 0.24, 0.24), _pt(o, k, 0.76, 0.76), col, _w(k, 0.12), true)
			ci.draw_line(_pt(o, k, 0.76, 0.24), _pt(o, k, 0.24, 0.76), col, _w(k, 0.12), true)
		&"plus":
			ci.draw_line(_pt(o, k, 0.5, 0.2), _pt(o, k, 0.5, 0.8), col, _w(k, 0.12), true)
			ci.draw_line(_pt(o, k, 0.2, 0.5), _pt(o, k, 0.8, 0.5), col, _w(k, 0.12), true)
		&"minus":
			ci.draw_line(_pt(o, k, 0.2, 0.5), _pt(o, k, 0.8, 0.5), col, _w(k, 0.12), true)
		&"check":
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.2, 0.52), _pt(o, k, 0.42, 0.74), _pt(o, k, 0.82, 0.28)]), col, _w(k, 0.12), true)
		&"chevron":
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.38, 0.22), _pt(o, k, 0.66, 0.5), _pt(o, k, 0.38, 0.78)]), col, _w(k, 0.11), true)
		&"chevron_left":
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.62, 0.22), _pt(o, k, 0.34, 0.5), _pt(o, k, 0.62, 0.78)]), col, _w(k, 0.11), true)
		&"help":
			ci.draw_arc(_pt(o, k, 0.5, 0.5), 0.4 * k, 0, TAU, 28, col, _w(k, 0.07), true)
			ci.draw_arc(_pt(o, k, 0.5, 0.4), 0.13 * k, PI * 1.05, PI * 2.35, 12, col, _w(k, 0.08), true)
			ci.draw_line(_pt(o, k, 0.5, 0.53), _pt(o, k, 0.5, 0.6), col, _w(k, 0.08), true)
			ci.draw_circle(_pt(o, k, 0.5, 0.72), 0.045 * k, col)
		&"info":
			ci.draw_circle(_pt(o, k, 0.5, 0.5), 0.42 * k, col)
			ci.draw_rect(Rect2(_pt(o, k, 0.45, 0.43), Vector2(0.1, 0.32) * k), Color(0.15, 0.08, 0.3))
			ci.draw_circle(_pt(o, k, 0.5, 0.3), 0.065 * k, Color(0.15, 0.08, 0.3))
		&"pencil":
			var a := _pt(o, k, 0.24, 0.76)
			var b := _pt(o, k, 0.72, 0.28)
			ci.draw_line(a.lerp(b, 0.12), b, col, _w(k, 0.14), true)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.18, 0.82), _pt(o, k, 0.22, 0.66), _pt(o, k, 0.34, 0.78)]), col)
		&"trash":
			ci.draw_line(_pt(o, k, 0.2, 0.26), _pt(o, k, 0.8, 0.26), col, _w(k, 0.08), true)
			ci.draw_rect(Rect2(_pt(o, k, 0.4, 0.14), Vector2(0.2, 0.08) * k), col)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.26, 0.32), _pt(o, k, 0.74, 0.32), _pt(o, k, 0.68, 0.88), _pt(o, k, 0.32, 0.88)]), col)
			for x: float in [0.41, 0.5, 0.59]:
				ci.draw_line(_pt(o, k, x, 0.42), _pt(o, k, x, 0.78), shade, _w(k, 0.04))
		&"music":
			ci.draw_line(_pt(o, k, 0.38, 0.72), _pt(o, k, 0.38, 0.2), col, _w(k, 0.07))
			ci.draw_line(_pt(o, k, 0.78, 0.62), _pt(o, k, 0.78, 0.12), col, _w(k, 0.07))
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.36, 0.17), _pt(o, k, 0.8, 0.08), _pt(o, k, 0.8, 0.22), _pt(o, k, 0.36, 0.31)]), col)
			ci.draw_circle(_pt(o, k, 0.28, 0.74), 0.12 * k, col)
			ci.draw_circle(_pt(o, k, 0.68, 0.64), 0.12 * k, col)
		&"speaker", &"sound":
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.12, 0.38), _pt(o, k, 0.3, 0.38), _pt(o, k, 0.52, 0.18), _pt(o, k, 0.52, 0.82),
				_pt(o, k, 0.3, 0.62), _pt(o, k, 0.12, 0.62)]), col)
			ci.draw_arc(_pt(o, k, 0.52, 0.5), 0.16 * k, -0.9, 0.9, 10, col, _w(k, 0.06), true)
			ci.draw_arc(_pt(o, k, 0.52, 0.5), 0.3 * k, -0.9, 0.9, 12, col, _w(k, 0.06), true)
		&"mic", &"volume":
			_rrect(ci, Rect2(_pt(o, k, 0.38, 0.12), Vector2(0.24, 0.44) * k), 0.12 * k, col)
			ci.draw_arc(_pt(o, k, 0.5, 0.46), 0.22 * k, 0.1, PI - 0.1, 12, col, _w(k, 0.06), true)
			ci.draw_line(_pt(o, k, 0.5, 0.68), _pt(o, k, 0.5, 0.86), col, _w(k, 0.06))
			ci.draw_line(_pt(o, k, 0.36, 0.88), _pt(o, k, 0.64, 0.88), col, _w(k, 0.06))
		&"monitor", &"graphics":
			ci.draw_rect(Rect2(_pt(o, k, 0.12, 0.18), Vector2(0.76, 0.5) * k), col, false, _w(k, 0.07))
			ci.draw_line(_pt(o, k, 0.5, 0.7), _pt(o, k, 0.5, 0.82), col, _w(k, 0.07))
			ci.draw_line(_pt(o, k, 0.32, 0.84), _pt(o, k, 0.68, 0.84), col, _w(k, 0.07))
		&"gamepad", &"controls":
			_rrect(ci, Rect2(_pt(o, k, 0.08, 0.3), Vector2(0.84, 0.42) * k), 0.2 * k, col)
			var dark := Color(0.15, 0.08, 0.3)
			ci.draw_rect(Rect2(_pt(o, k, 0.2, 0.47), Vector2(0.2, 0.07) * k), dark)
			ci.draw_rect(Rect2(_pt(o, k, 0.265, 0.405), Vector2(0.07, 0.2) * k), dark)
			ci.draw_circle(_pt(o, k, 0.68, 0.45), 0.045 * k, dark)
			ci.draw_circle(_pt(o, k, 0.77, 0.55), 0.045 * k, dark)
		&"keyboard":
			_rrect(ci, Rect2(_pt(o, k, 0.08, 0.28), Vector2(0.84, 0.46) * k), 0.06 * k, col)
			var dk := Color(0.15, 0.08, 0.3)
			for row in 2:
				for c2 in 5:
					ci.draw_rect(Rect2(_pt(o, k, 0.16 + c2 * 0.14, 0.36 + row * 0.13), Vector2(0.09, 0.08) * k), dk)
			ci.draw_rect(Rect2(_pt(o, k, 0.26, 0.62), Vector2(0.48, 0.07) * k), dk)
		&"globe", &"language":
			var c := _pt(o, k, 0.5, 0.5)
			ci.draw_arc(c, 0.4 * k, 0, TAU, 28, col, _w(k, 0.06), true)
			_ellipse_arc(ci, c, Vector2(0.17, 0.4) * k, col, _w(k, 0.05))
			ci.draw_line(_pt(o, k, 0.5, 0.1), _pt(o, k, 0.5, 0.9), col, _w(k, 0.05))
			ci.draw_line(_pt(o, k, 0.1, 0.5), _pt(o, k, 0.9, 0.5), col, _w(k, 0.05))
			ci.draw_line(_pt(o, k, 0.18, 0.3), _pt(o, k, 0.82, 0.3), col, _w(k, 0.04))
			ci.draw_line(_pt(o, k, 0.18, 0.7), _pt(o, k, 0.82, 0.7), col, _w(k, 0.04))
		&"bell":
			var pts := PackedVector2Array([_pt(o, k, 0.18, 0.74), _pt(o, k, 0.28, 0.6), _pt(o, k, 0.3, 0.38), _pt(o, k, 0.4, 0.22), _pt(o, k, 0.6, 0.22),
				_pt(o, k, 0.7, 0.38), _pt(o, k, 0.72, 0.6), _pt(o, k, 0.82, 0.74)])
			ci.draw_colored_polygon(pts, col)
			ci.draw_circle(_pt(o, k, 0.5, 0.82), 0.08 * k, col)
			ci.draw_circle(_pt(o, k, 0.5, 0.17), 0.05 * k, col)
		&"heart":
			_heart(ci, _pt(o, k, 0.5, 0.55), 0.36 * k, Color(1.0, 0.3, 0.45) if col == Color(0.96, 0.94, 1.0) else col)
		&"drop":
			var c := _pt(o, k, 0.5, 0.62)
			var pts := PackedVector2Array()
			for i in 17:
				var a := deg_to_rad(-30.0 + 240.0 * float(i) / 16.0)
				pts.append(c + Vector2(cos(a), sin(a)) * 0.26 * k)
			pts.append(_pt(o, k, 0.5, 0.1))
			ci.draw_colored_polygon(pts, Color(0.35, 0.65, 1.0) if col == Color(0.96, 0.94, 1.0) else col)
		&"sword":
			ci.draw_line(_pt(o, k, 0.22, 0.78), _pt(o, k, 0.8, 0.2), col, _w(k, 0.1), true)
			ci.draw_line(_pt(o, k, 0.2, 0.58), _pt(o, k, 0.42, 0.8), col, _w(k, 0.08), true)
			ci.draw_line(_pt(o, k, 0.12, 0.88), _pt(o, k, 0.24, 0.76), col, _w(k, 0.09), true)
		&"shield":
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.5, 0.1), _pt(o, k, 0.84, 0.22), _pt(o, k, 0.8, 0.56), _pt(o, k, 0.5, 0.9),
				_pt(o, k, 0.2, 0.56), _pt(o, k, 0.16, 0.22)]), col)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.5, 0.2), _pt(o, k, 0.74, 0.29), _pt(o, k, 0.71, 0.54), _pt(o, k, 0.5, 0.78)]), Color(1, 1, 1, 0.22))
		&"boot", &"speed":
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.34, 0.12), _pt(o, k, 0.6, 0.12), _pt(o, k, 0.6, 0.6), _pt(o, k, 0.86, 0.7),
				_pt(o, k, 0.86, 0.86), _pt(o, k, 0.24, 0.86), _pt(o, k, 0.3, 0.6)]), col)
		&"crit":
			_star4(ci, _pt(o, k, 0.5, 0.5), 0.42 * k, 0.12 * k, col)
			_star4(ci, _pt(o, k, 0.5, 0.5), 0.3 * k, 0.08 * k, col.lightened(0.3), PI * 0.25)
		&"burst":
			_star5(ci, _pt(o, k, 0.5, 0.5), 0.42 * k, 0.2 * k, col)
		&"regen":
			_heart(ci, _pt(o, k, 0.5, 0.55), 0.36 * k, Color(1.0, 0.3, 0.45))
			ci.draw_line(_pt(o, k, 0.5, 0.36), _pt(o, k, 0.5, 0.66), Color.WHITE, _w(k, 0.08))
			ci.draw_line(_pt(o, k, 0.35, 0.51), _pt(o, k, 0.65, 0.51), Color.WHITE, _w(k, 0.08))
		&"lock":
			ci.draw_arc(_pt(o, k, 0.5, 0.4), 0.17 * k, PI, TAU, 12, col, _w(k, 0.08), true)
			ci.draw_line(_pt(o, k, 0.33, 0.4), _pt(o, k, 0.33, 0.48), col, _w(k, 0.08))
			ci.draw_line(_pt(o, k, 0.67, 0.4), _pt(o, k, 0.67, 0.48), col, _w(k, 0.08))
			_rrect(ci, Rect2(_pt(o, k, 0.24, 0.46), Vector2(0.52, 0.42) * k), 0.06 * k, col)
			ci.draw_circle(_pt(o, k, 0.5, 0.64), 0.05 * k, Color(0.15, 0.08, 0.3))
		&"refresh":
			ci.draw_arc(_pt(o, k, 0.5, 0.5), 0.3 * k, -PI * 0.2, PI * 1.3, 20, col, _w(k, 0.08), true)
			var tipp: Vector2 = _pt(o, k, 0.5, 0.5) + Vector2(cos(-PI * 0.2), sin(-PI * 0.2)) * 0.3 * k
			ci.draw_colored_polygon(PackedVector2Array([tipp + Vector2(-0.14, -0.04) * k, tipp + Vector2(0.06, -0.16) * k, tipp + Vector2(0.08, 0.06) * k]), col)
		&"exit":
			ci.draw_rect(Rect2(_pt(o, k, 0.16, 0.14), Vector2(0.38, 0.72) * k), col, false, _w(k, 0.07))
			ci.draw_line(_pt(o, k, 0.42, 0.5), _pt(o, k, 0.86, 0.5), col, _w(k, 0.08))
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.72, 0.36), _pt(o, k, 0.86, 0.5), _pt(o, k, 0.72, 0.64)]), col, _w(k, 0.08), true)
		&"save":
			_rrect(ci, Rect2(_pt(o, k, 0.16, 0.16), Vector2(0.68, 0.68) * k), 0.06 * k, col)
			ci.draw_rect(Rect2(_pt(o, k, 0.3, 0.16), Vector2(0.36, 0.2) * k), Color(0.15, 0.08, 0.3))
			ci.draw_rect(Rect2(_pt(o, k, 0.28, 0.52), Vector2(0.44, 0.26) * k), Color(0.15, 0.08, 0.3))
		&"chart", &"difficulty":
			for i in 3:
				var hgt := 0.25 + 0.2 * i
				ci.draw_rect(Rect2(_pt(o, k, 0.18 + i * 0.24, 0.84 - hgt), Vector2(0.16, hgt) * k), col)
		&"crosshair":
			var c := _pt(o, k, 0.5, 0.5)
			ci.draw_arc(c, 0.28 * k, 0, TAU, 24, col, _w(k, 0.07), true)
			ci.draw_circle(c, 0.07 * k, col)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ci.draw_line(c + d * 0.2 * k, c + d * 0.44 * k, col, _w(k, 0.07))
		&"swap":
			ci.draw_line(_pt(o, k, 0.2, 0.36), _pt(o, k, 0.8, 0.36), col, _w(k, 0.07))
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.66, 0.22), _pt(o, k, 0.8, 0.36), _pt(o, k, 0.66, 0.5)]), col, _w(k, 0.07), true)
			ci.draw_line(_pt(o, k, 0.2, 0.66), _pt(o, k, 0.8, 0.66), col, _w(k, 0.07))
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.34, 0.52), _pt(o, k, 0.2, 0.66), _pt(o, k, 0.34, 0.8)]), col, _w(k, 0.07), true)
		&"cube", &"view3d":
			var a := _pt(o, k, 0.5, 0.14)
			var lft := _pt(o, k, 0.16, 0.32)
			var rgt := _pt(o, k, 0.84, 0.32)
			var mid := _pt(o, k, 0.5, 0.5)
			ci.draw_colored_polygon(PackedVector2Array([a, rgt, mid, lft]), col.lightened(0.2))
			ci.draw_colored_polygon(PackedVector2Array([lft, mid, _pt(o, k, 0.5, 0.9), _pt(o, k, 0.16, 0.72)]), col.darkened(0.1))
			ci.draw_colored_polygon(PackedVector2Array([mid, rgt, _pt(o, k, 0.84, 0.72), _pt(o, k, 0.5, 0.9)]), col.darkened(0.3))
		&"portrait":
			_rrect(ci, Rect2(_pt(o, k, 0.14, 0.12), Vector2(0.72, 0.76) * k), 0.08 * k, col, false, _w(k, 0.07))
			ci.draw_circle(_pt(o, k, 0.5, 0.38), 0.12 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.26, 0.8), _pt(o, k, 0.36, 0.58), _pt(o, k, 0.64, 0.58), _pt(o, k, 0.74, 0.8)]), col)
		&"chat":
			_rrect(ci, Rect2(_pt(o, k, 0.1, 0.16), Vector2(0.8, 0.54) * k), 0.14 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.26, 0.66), _pt(o, k, 0.44, 0.66), _pt(o, k, 0.22, 0.86)]), col)
		&"events", &"star":
			_star5(ci, _pt(o, k, 0.5, 0.53), 0.42 * k, 0.18 * k, col)
		&"compass":
			var c := _pt(o, k, 0.5, 0.5)
			ci.draw_arc(c, 0.4 * k, 0, TAU, 28, col, _w(k, 0.06), true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.32) * k, c + Vector2(0.1, 0) * k, c + Vector2(-0.1, 0) * k]), Color(1, 0.4, 0.4))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0.32) * k, c + Vector2(0.1, 0) * k, c + Vector2(-0.1, 0) * k]), col)
		&"sort":
			for i in 3:
				ci.draw_line(_pt(o, k, 0.18, 0.28 + i * 0.22), _pt(o, k, 0.18 + 0.64 - i * 0.18, 0.28 + i * 0.22), col, _w(k, 0.08))
		&"filter_all":
			for i in 2:
				for j in 2:
					_rrect(ci, Rect2(_pt(o, k, 0.16 + i * 0.36, 0.16 + j * 0.36), Vector2(0.3, 0.3) * k), 0.06 * k, col)
		&"armor":
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.3, 0.14), _pt(o, k, 0.42, 0.2), _pt(o, k, 0.58, 0.2), _pt(o, k, 0.7, 0.14),
				_pt(o, k, 0.9, 0.3), _pt(o, k, 0.8, 0.46), _pt(o, k, 0.72, 0.42), _pt(o, k, 0.72, 0.86), _pt(o, k, 0.28, 0.86), _pt(o, k, 0.28, 0.42),
				_pt(o, k, 0.2, 0.46), _pt(o, k, 0.1, 0.3)]), col)
		&"ring":
			ci.draw_arc(_pt(o, k, 0.5, 0.6), 0.26 * k, 0, TAU, 28, col, _w(k, 0.09), true)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.38, 0.3), _pt(o, k, 0.5, 0.14), _pt(o, k, 0.62, 0.3), _pt(o, k, 0.5, 0.4)]), col.lightened(0.2))
		&"potion":
			ci.draw_circle(_pt(o, k, 0.5, 0.62), 0.28 * k, col)
			ci.draw_rect(Rect2(_pt(o, k, 0.41, 0.16), Vector2(0.18, 0.22) * k), col)
			ci.draw_rect(Rect2(_pt(o, k, 0.37, 0.12), Vector2(0.26, 0.07) * k), col.darkened(0.3))
		&"material":
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.5, 0.1), _pt(o, k, 0.8, 0.4), _pt(o, k, 0.6, 0.88), _pt(o, k, 0.32, 0.8), _pt(o, k, 0.2, 0.38)]), col)
			ci.draw_colored_polygon(PackedVector2Array([_pt(o, k, 0.5, 0.1), _pt(o, k, 0.56, 0.5), _pt(o, k, 0.32, 0.8), _pt(o, k, 0.2, 0.38)]), Color(1, 1, 1, 0.18))
		&"teleport":
			var c := _pt(o, k, 0.5, 0.5)
			for i in 3:
				ci.draw_arc(c, (0.14 + i * 0.12) * k, float(i), float(i) + PI * 1.4, 16, col, _w(k, 0.06), true)
		&"sprint":
			ci.draw_circle(_pt(o, k, 0.62, 0.18), 0.1 * k, col)
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.3, 0.42), _pt(o, k, 0.48, 0.32), _pt(o, k, 0.66, 0.36), _pt(o, k, 0.6, 0.58), _pt(o, k, 0.74, 0.74), _pt(o, k, 0.68, 0.9)]), col, _w(k, 0.09), true)
			ci.draw_polyline(PackedVector2Array([_pt(o, k, 0.6, 0.58), _pt(o, k, 0.42, 0.7), _pt(o, k, 0.24, 0.66)]), col, _w(k, 0.09), true)
			ci.draw_line(_pt(o, k, 0.66, 0.36), _pt(o, k, 0.84, 0.48), col, _w(k, 0.08), true)
		_:
			ci.draw_circle(_pt(o, k, 0.5, 0.5), 0.2 * k, col)


static func _pt(o: Vector2, k: float, x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * k


static func _w(k: float, w: float) -> float:
	return maxf(1.0, w * k)


static func _rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color, filled := true, width := 2.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col if filled else Color(0, 0, 0, 0)
	sb.draw_center = filled
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	if not filled:
		sb.border_color = col
		sb.set_border_width_all(int(width))
	ci.draw_style_box(sb, r)


static func _star4(ci: CanvasItem, c: Vector2, outer: float, inner: float, col: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := rot + TAU * float(i) / 8.0 - PI * 0.5
		var rr := outer if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


static func _star5(ci: CanvasItem, c: Vector2, outer: float, inner: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0 - PI * 0.5
		var rr := outer if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


static func _heart(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var t := TAU * float(i) / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) / 17.0 * s)
	ci.draw_colored_polygon(pts, col)


static func _ellipse_arc(ci: CanvasItem, c: Vector2, radii: Vector2, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * float(i) / 32.0
		pts.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	ci.draw_polyline(pts, col, w, true)
