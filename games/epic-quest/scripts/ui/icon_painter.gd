class_name IconPainter
extends RefCounted
## Procedural vector icons for items, skills and talents. Everything is drawn
## with CanvasItem primitives in a normalized 0..1 box so icons stay sharp at
## any size (phone or 4K). Replaceable later by painted textures: ItemData /
## SkillData only store an icon id.

const OUTLINE := Color(0.05, 0.04, 0.06, 0.9)
const STEEL := Color(0.80, 0.84, 0.90)
const STEEL_D := Color(0.50, 0.55, 0.62)
const WOOD := Color(0.55, 0.36, 0.20)
const LEATHER := Color(0.45, 0.28, 0.16)
const GOLD := Color(1.0, 0.80, 0.30)

var ci: CanvasItem
var r: Rect2
var tint := Color.WHITE


const TEX_DIR := "res://assets/icons/items/"
## Set false to force the vector fallback (tests compare both paths).
static var use_textures := true
static var _tex: Dictionary = {}   ## id -> [under, tint, over] textures, [] when the id has no painted icon


## Painted icon layers for `id` (tools/gen/icons.py): the base, a grey layer
## multiplied by the item colour, and highlights on top. Empty when missing.
static func textures(id: StringName) -> Array:
	if _tex.has(id):
		return _tex[id]
	var out: Array = []
	var base := TEX_DIR + String(id) + ".png"
	if id != &"" and ResourceLoader.exists(base):
		out.append(load(base))
		for suffix: String in ["_t", "_o"]:
			var pth := TEX_DIR + String(id) + suffix + ".png"
			out.append(load(pth) if ResourceLoader.exists(pth) else null)
	_tex[id] = out
	return out


static func has_texture(id: StringName) -> bool:
	return not textures(id).is_empty()


## Drops the cached textures (called on quit with the other static caches).
static func clear_cache() -> void:
	_tex.clear()


## `color` tints the item-coloured parts; its alpha fades the whole icon
## (empty-slot placeholders). `dim` darkens it (locked / unaffordable).
static func paint(canvas: CanvasItem, rect: Rect2, id: StringName, color := Color.WHITE, dim := false) -> void:
	if use_textures:
		var layers := textures(id)
		if not layers.is_empty():
			var r := rect.grow(rect.size.x * 0.06)
			var v := 0.45 if dim else 1.0
			var base_mod := Color(v, v, v, color.a)
			if color.a < 0.5:
				# placeholder silhouettes: a faint monochrome ghost of the item
				base_mod = Color(0.75, 0.8, 0.95, color.a * 1.6)
			canvas.draw_texture_rect(layers[0], r, false, base_mod)
			if layers[1]:
				var tm := Color(color.r * v, color.g * v, color.b * v, color.a) if color.a >= 0.5 else base_mod
				canvas.draw_texture_rect(layers[1], r, false, tm)
			if layers[2]:
				canvas.draw_texture_rect(layers[2], r, false, base_mod)
			return
	if dim:
		color = color.darkened(0.5)
	var p := IconPainter.new()
	p.ci = canvas
	p.r = rect
	p.tint = color
	p._draw_icon(id)


func P(x: float, y: float) -> Vector2:
	return r.position + Vector2(x, y) * r.size


func S(v: float) -> float:
	return v * minf(r.size.x, r.size.y)


func poly(pts: Array, col: Color, outline := true) -> void:
	var arr := PackedVector2Array()
	for p: Vector2 in pts:
		arr.append(P(p.x, p.y))
	if arr.size() < 3:
		return
	if outline:
		var ol := arr.duplicate()
		ol.append(arr[0])
		ci.draw_polyline(ol, OUTLINE, S(0.05), true)
	ci.draw_colored_polygon(arr, col)


func line(a: Vector2, b: Vector2, col: Color, w: float, outline := true) -> void:
	if outline:
		ci.draw_line(P(a.x, a.y), P(b.x, b.y), OUTLINE, S(w + 0.05), true)
	ci.draw_line(P(a.x, a.y), P(b.x, b.y), col, S(w), true)


func circle(c: Vector2, rad: float, col: Color, outline := true) -> void:
	if outline:
		ci.draw_circle(P(c.x, c.y), S(rad + 0.025), OUTLINE)
	ci.draw_circle(P(c.x, c.y), S(rad), col)


func ring(c: Vector2, rad: float, col: Color, w: float) -> void:
	ci.draw_arc(P(c.x, c.y), S(rad), 0, TAU, 32, OUTLINE, S(w + 0.05), true)
	ci.draw_arc(P(c.x, c.y), S(rad), 0, TAU, 32, col, S(w), true)


func arc(c: Vector2, rad: float, a0: float, a1: float, col: Color, w: float, outline := true) -> void:
	if outline:
		ci.draw_arc(P(c.x, c.y), S(rad), a0, a1, 24, OUTLINE, S(w + 0.05), true)
	ci.draw_arc(P(c.x, c.y), S(rad), a0, a1, 24, col, S(w), true)


func glow(c: Vector2, rad: float, col: Color) -> void:
	for i in 5:
		var k := 1.0 - i / 5.0
		ci.draw_circle(P(c.x, c.y), S(rad * k), Color(col, 0.12 + 0.1 * i))


func star(c: Vector2, outer: float, inner: float, n: int, col: Color, rot := 0.0) -> void:
	var pts: Array = []
	for i in n * 2:
		var a := rot + PI * i / n - PI * 0.5
		var rr := outer if i % 2 == 0 else inner
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	poly(pts, col)


func flame(c: Vector2, h: float, col: Color, core := Color(1, 0.95, 0.6)) -> void:
	poly([c + Vector2(0, -h), c + Vector2(h * 0.38, -h * 0.35), c + Vector2(h * 0.42, h * 0.1), c + Vector2(h * 0.2, h * 0.4),
		c + Vector2(-h * 0.2, h * 0.4), c + Vector2(-h * 0.42, h * 0.1), c + Vector2(-h * 0.25, -h * 0.35), c + Vector2(-h * 0.1, -h * 0.55)], col)
	poly([c + Vector2(0, -h * 0.45), c + Vector2(h * 0.2, 0.0), c + Vector2(h * 0.12, h * 0.33), c + Vector2(-h * 0.12, h * 0.33), c + Vector2(-h * 0.2, 0.0)], core, false)


func bolt(a: Vector2, scale: float, col: Color) -> void:
	poly([a + Vector2(0.05, -0.35) * scale, a + Vector2(-0.15, 0.03) * scale, a + Vector2(0.0, 0.03) * scale, a + Vector2(-0.08, 0.38) * scale,
		a + Vector2(0.17, -0.06) * scale, a + Vector2(0.02, -0.06) * scale, a + Vector2(0.14, -0.35) * scale], col)


func leaf(c: Vector2, size: float, angle: float, col: Color) -> void:
	var d := Vector2(cos(angle), sin(angle))
	var n := Vector2(-d.y, d.x)
	poly([c - d * size, c - d * size * 0.3 + n * size * 0.45, c + d * size * 0.4 + n * size * 0.3, c + d * size,
		c + d * size * 0.4 - n * size * 0.3, c - d * size * 0.3 - n * size * 0.45], col)
	line(c - d * size * 0.9, c + d * size * 0.8, col.darkened(0.35), 0.015, false)


func blade(tip: Vector2, base: Vector2, width: float, col := STEEL) -> void:
	var d := (tip - base).normalized()
	var n := Vector2(-d.y, d.x) * width
	poly([tip, base + d * (tip - base).length() * 0.85 + n, base + n, base - n, base + d * (tip - base).length() * 0.85 - n], col)
	line(tip - d * 0.06, base + d * 0.02, col.darkened(0.25), width * 0.35, false)


func sword_shape(tip: Vector2, guard: Vector2, width: float, guard_w: float, grip: float) -> void:
	var d := (tip - guard).normalized()
	var n := Vector2(-d.y, d.x)
	blade(tip, guard, width, STEEL.lerp(tint, 0.2))
	line(guard - n * guard_w, guard + n * guard_w, GOLD, 0.06)
	line(guard - d * 0.02, guard - d * grip, LEATHER, 0.05)
	circle(guard - d * (grip + 0.03), 0.04, GOLD)


func axe_head(handle_top: Vector2, size: float, double := false) -> void:
	var c := handle_top
	poly([c + Vector2(0.02, -0.08) * size * 4, c + Vector2(0.24, -0.16) * size * 4, c + Vector2(0.28, 0.0) * size * 4,
		c + Vector2(0.24, 0.16) * size * 4, c + Vector2(0.02, 0.08) * size * 4], STEEL.lerp(tint, 0.2))
	if double:
		poly([c + Vector2(-0.02, -0.08) * size * 4, c + Vector2(-0.24, -0.16) * size * 4, c + Vector2(-0.28, 0.0) * size * 4,
			c + Vector2(-0.24, 0.16) * size * 4, c + Vector2(-0.02, 0.08) * size * 4], STEEL.lerp(tint, 0.2))


func potion(col: Color) -> void:
	poly([Vector2(0.42, 0.14), Vector2(0.58, 0.14), Vector2(0.58, 0.34), Vector2(0.76, 0.5), Vector2(0.76, 0.76), Vector2(0.64, 0.88),
		Vector2(0.36, 0.88), Vector2(0.24, 0.76), Vector2(0.24, 0.5), Vector2(0.42, 0.34)], Color(0.85, 0.92, 1.0, 0.55))
	poly([Vector2(0.27, 0.56), Vector2(0.73, 0.56), Vector2(0.73, 0.75), Vector2(0.62, 0.85), Vector2(0.38, 0.85), Vector2(0.27, 0.75)], col, false)
	circle(Vector2(0.4, 0.66), 0.04, Color(1, 1, 1, 0.6), false)
	poly([Vector2(0.4, 0.08), Vector2(0.6, 0.08), Vector2(0.6, 0.16), Vector2(0.4, 0.16)], WOOD)


func _draw_icon(id: StringName) -> void:
	var t := tint
	match id:
		# ---------------------------------------------------------- weapons
		&"sword":
			sword_shape(Vector2(0.82, 0.18), Vector2(0.36, 0.64), 0.055, 0.12, 0.16)
		&"greatsword":
			sword_shape(Vector2(0.86, 0.12), Vector2(0.32, 0.66), 0.075, 0.16, 0.2)
		&"dagger":
			sword_shape(Vector2(0.72, 0.26), Vector2(0.42, 0.58), 0.05, 0.1, 0.13)
		&"knives":
			sword_shape(Vector2(0.7, 0.2), Vector2(0.42, 0.52), 0.04, 0.08, 0.1)
			sword_shape(Vector2(0.84, 0.44), Vector2(0.5, 0.66), 0.04, 0.08, 0.1)
			sword_shape(Vector2(0.48, 0.12), Vector2(0.3, 0.46), 0.04, 0.08, 0.1)
		&"axe":
			line(Vector2(0.3, 0.86), Vector2(0.6, 0.18), WOOD, 0.06)
			axe_head(Vector2(0.56, 0.27), 0.22)
		&"greataxe":
			line(Vector2(0.28, 0.9), Vector2(0.6, 0.12), WOOD, 0.065)
			axe_head(Vector2(0.56, 0.24), 0.26, true)
		&"bow":
			arc(Vector2(0.32, 0.5), 0.4, -1.1, 1.1, WOOD.lerp(t, 0.25), 0.065)
			line(Vector2(0.32, 0.5) + Vector2(cos(-1.1), sin(-1.1)) * 0.4, Vector2(0.32, 0.5) + Vector2(cos(1.1), sin(1.1)) * 0.4, Color(0.95, 0.92, 0.85), 0.012, false)
			line(Vector2(0.38, 0.5), Vector2(0.86, 0.5), WOOD, 0.025)
			poly([Vector2(0.92, 0.5), Vector2(0.82, 0.45), Vector2(0.82, 0.55)], STEEL)
		&"crossbow":
			line(Vector2(0.5, 0.88), Vector2(0.5, 0.25), WOOD, 0.08)
			arc(Vector2(0.5, 0.6), 0.34, -2.6, -0.54, STEEL_D.lerp(t, 0.25), 0.06)
			line(Vector2(0.21, 0.42), Vector2(0.79, 0.42), Color(0.95, 0.92, 0.85), 0.012, false)
			poly([Vector2(0.5, 0.12), Vector2(0.45, 0.22), Vector2(0.55, 0.22)], STEEL)
		&"staff":
			line(Vector2(0.28, 0.9), Vector2(0.62, 0.3), WOOD, 0.055)
			arc(Vector2(0.66, 0.24), 0.1, 0.0, TAU, WOOD.darkened(0.2), 0.035)
			glow(Vector2(0.66, 0.24), 0.14, t)
			circle(Vector2(0.66, 0.24), 0.06, t.lightened(0.3))
		&"wand":
			line(Vector2(0.3, 0.82), Vector2(0.66, 0.34), WOOD.lightened(0.1), 0.045)
			glow(Vector2(0.7, 0.28), 0.16, t)
			star(Vector2(0.7, 0.28), 0.1, 0.04, 4, t.lightened(0.4))
		&"shield":
			poly([Vector2(0.5, 0.1), Vector2(0.82, 0.2), Vector2(0.78, 0.55), Vector2(0.5, 0.9), Vector2(0.22, 0.55), Vector2(0.18, 0.2)], t.darkened(0.15))
			poly([Vector2(0.5, 0.2), Vector2(0.72, 0.27), Vector2(0.69, 0.53), Vector2(0.5, 0.78), Vector2(0.31, 0.53), Vector2(0.28, 0.27)], t.lightened(0.15), false)
			line(Vector2(0.5, 0.22), Vector2(0.5, 0.76), GOLD, 0.05, false)
			line(Vector2(0.32, 0.42), Vector2(0.68, 0.42), GOLD, 0.05, false)
		&"tome":
			poly([Vector2(0.22, 0.18), Vector2(0.74, 0.14), Vector2(0.78, 0.82), Vector2(0.26, 0.86)], t.darkened(0.3))
			poly([Vector2(0.26, 0.82), Vector2(0.78, 0.78), Vector2(0.78, 0.86), Vector2(0.27, 0.9)], Color(0.95, 0.9, 0.78))
			star(Vector2(0.5, 0.48), 0.14, 0.06, 5, GOLD)
		# ---------------------------------------------------------- armor
		&"helmet":
			poly([Vector2(0.2, 0.62), Vector2(0.22, 0.36), Vector2(0.36, 0.18), Vector2(0.64, 0.18), Vector2(0.78, 0.36), Vector2(0.8, 0.62),
				Vector2(0.72, 0.86), Vector2(0.58, 0.86), Vector2(0.58, 0.56), Vector2(0.42, 0.56), Vector2(0.42, 0.86), Vector2(0.28, 0.86)], STEEL.lerp(t, 0.35))
			line(Vector2(0.5, 0.12), Vector2(0.5, 0.48), GOLD, 0.05, false)
		&"hood":
			poly([Vector2(0.5, 0.1), Vector2(0.78, 0.34), Vector2(0.84, 0.88), Vector2(0.16, 0.88), Vector2(0.22, 0.34)], t.darkened(0.2))
			poly([Vector2(0.5, 0.34), Vector2(0.66, 0.5), Vector2(0.62, 0.8), Vector2(0.38, 0.8), Vector2(0.34, 0.5)], Color(0.08, 0.06, 0.1), false)
		&"hat":
			poly([Vector2(0.1, 0.74), Vector2(0.9, 0.74), Vector2(0.74, 0.84), Vector2(0.26, 0.84)], t.darkened(0.2))
			poly([Vector2(0.3, 0.74), Vector2(0.46, 0.14), Vector2(0.62, 0.3), Vector2(0.7, 0.74)], t)
			line(Vector2(0.31, 0.68), Vector2(0.69, 0.68), GOLD, 0.05, false)
		&"chest":
			poly([Vector2(0.3, 0.16), Vector2(0.42, 0.2), Vector2(0.58, 0.2), Vector2(0.7, 0.16), Vector2(0.86, 0.3), Vector2(0.76, 0.46),
				Vector2(0.72, 0.86), Vector2(0.28, 0.86), Vector2(0.24, 0.46), Vector2(0.14, 0.3)], STEEL.lerp(t, 0.4))
			line(Vector2(0.5, 0.24), Vector2(0.5, 0.82), t.darkened(0.3), 0.03, false)
			line(Vector2(0.3, 0.58), Vector2(0.7, 0.58), GOLD, 0.035, false)
		&"robe":
			poly([Vector2(0.36, 0.12), Vector2(0.64, 0.12), Vector2(0.84, 0.32), Vector2(0.72, 0.4), Vector2(0.84, 0.9), Vector2(0.16, 0.9),
				Vector2(0.28, 0.4), Vector2(0.16, 0.32)], t)
			line(Vector2(0.5, 0.14), Vector2(0.5, 0.88), GOLD, 0.03, false)
		&"cape":
			poly([Vector2(0.3, 0.14), Vector2(0.7, 0.14), Vector2(0.86, 0.9), Vector2(0.66, 0.82), Vector2(0.5, 0.9), Vector2(0.34, 0.82), Vector2(0.14, 0.9)], t)
			circle(Vector2(0.5, 0.17), 0.05, GOLD)
		&"gloves":
			poly([Vector2(0.3, 0.86), Vector2(0.3, 0.46), Vector2(0.22, 0.36), Vector2(0.3, 0.3), Vector2(0.38, 0.38), Vector2(0.4, 0.14),
				Vector2(0.48, 0.14), Vector2(0.5, 0.3), Vector2(0.54, 0.12), Vector2(0.62, 0.12), Vector2(0.62, 0.3), Vector2(0.68, 0.18),
				Vector2(0.75, 0.2), Vector2(0.72, 0.5), Vector2(0.7, 0.86)], LEATHER.lerp(t, 0.35))
			line(Vector2(0.3, 0.72), Vector2(0.7, 0.72), GOLD, 0.04, false)
		&"legs":
			poly([Vector2(0.26, 0.12), Vector2(0.74, 0.12), Vector2(0.78, 0.88), Vector2(0.56, 0.88), Vector2(0.5, 0.4), Vector2(0.44, 0.88), Vector2(0.22, 0.88)], LEATHER.lerp(t, 0.4))
			line(Vector2(0.26, 0.2), Vector2(0.74, 0.2), GOLD, 0.04, false)
		&"boots":
			poly([Vector2(0.3, 0.12), Vector2(0.56, 0.12), Vector2(0.56, 0.62), Vector2(0.84, 0.72), Vector2(0.86, 0.88), Vector2(0.26, 0.88)], LEATHER.lerp(t, 0.35))
			line(Vector2(0.28, 0.3), Vector2(0.58, 0.3), t.darkened(0.2), 0.05, false)
		&"amulet":
			arc(Vector2(0.5, 0.3), 0.26, 0.2, PI - 0.2, GOLD, 0.03)
			poly([Vector2(0.5, 0.52), Vector2(0.64, 0.68), Vector2(0.5, 0.88), Vector2(0.36, 0.68)], t)
			glow(Vector2(0.5, 0.69), 0.1, Color.WHITE)
		&"ring":
			ring(Vector2(0.5, 0.58), 0.22, GOLD, 0.07)
			poly([Vector2(0.5, 0.18), Vector2(0.62, 0.3), Vector2(0.5, 0.42), Vector2(0.38, 0.3)], t)
		# ---------------------------------------------------------- consumables & materials
		&"potion_red":
			potion(Color(0.9, 0.12, 0.15))
		&"potion_blue":
			potion(Color(0.2, 0.45, 1.0))
		&"potion_gold":
			potion(Color(1.0, 0.72, 0.1))
			glow(Vector2(0.5, 0.7), 0.2, Color(1, 0.9, 0.4))
		&"essence":
			glow(Vector2(0.5, 0.5), 0.36, t)
			star(Vector2(0.5, 0.5), 0.26, 0.1, 4, t.lightened(0.4), PI * 0.25)
		&"dust":
			for p: Vector3 in [Vector3(0.35, 0.62, 0.12), Vector3(0.6, 0.66, 0.14), Vector3(0.48, 0.42, 0.11), Vector3(0.7, 0.42, 0.07), Vector3(0.3, 0.38, 0.06)]:
				circle(Vector2(p.x, p.y), p.z, Color(0.9, 0.88, 0.8))
		&"scale":
			poly([Vector2(0.5, 0.12), Vector2(0.8, 0.36), Vector2(0.72, 0.72), Vector2(0.5, 0.9), Vector2(0.28, 0.72), Vector2(0.2, 0.36)], t)
			arc(Vector2(0.5, 0.2), 0.42, 1.0, 2.14, t.darkened(0.35), 0.03, false)
			arc(Vector2(0.5, 0.0), 0.5, 1.15, 2.0, t.lightened(0.3), 0.02, false)
		&"ore":
			poly([Vector2(0.2, 0.66), Vector2(0.32, 0.34), Vector2(0.56, 0.22), Vector2(0.8, 0.4), Vector2(0.82, 0.7), Vector2(0.56, 0.84)], Color(0.42, 0.4, 0.44))
			for p2: Vector2 in [Vector2(0.4, 0.5), Vector2(0.62, 0.42), Vector2(0.58, 0.66)]:
				poly([p2 + Vector2(0, -0.06), p2 + Vector2(0.06, 0), p2 + Vector2(0, 0.06), p2 + Vector2(-0.06, 0)], t.lightened(0.3), false)
		&"tusk":
			poly([Vector2(0.22, 0.86), Vector2(0.34, 0.8), Vector2(0.56, 0.56), Vector2(0.72, 0.3), Vector2(0.8, 0.12), Vector2(0.62, 0.3), Vector2(0.4, 0.5), Vector2(0.24, 0.66)], Color(0.95, 0.9, 0.75))
		&"gel":
			poly([Vector2(0.5, 0.18), Vector2(0.72, 0.52), Vector2(0.78, 0.74), Vector2(0.64, 0.86), Vector2(0.36, 0.86), Vector2(0.22, 0.74), Vector2(0.28, 0.52)], Color(t, 0.85))
			circle(Vector2(0.42, 0.6), 0.05, Color(1, 1, 1, 0.7), false)
		&"herb", &"leaf":
			leaf(Vector2(0.5, 0.42), 0.26, -PI * 0.5 + 0.3, Color(0.35, 0.75, 0.3).lerp(t, 0.2))
			leaf(Vector2(0.34, 0.6), 0.2, -PI * 0.5 - 0.9, Color(0.3, 0.65, 0.25).lerp(t, 0.2))
			leaf(Vector2(0.66, 0.62), 0.2, -PI * 0.5 + 1.1, Color(0.4, 0.8, 0.35).lerp(t, 0.2))
			line(Vector2(0.5, 0.9), Vector2(0.5, 0.62), Color(0.3, 0.55, 0.2), 0.03)
		&"key":
			ring(Vector2(0.32, 0.36), 0.14, GOLD, 0.06)
			line(Vector2(0.42, 0.46), Vector2(0.8, 0.84), GOLD, 0.06)
			line(Vector2(0.68, 0.72), Vector2(0.6, 0.8), GOLD, 0.05)
			line(Vector2(0.76, 0.8), Vector2(0.68, 0.88), GOLD, 0.05)
		# ---------------------------------------------------------- skills
		&"fire":
			glow(Vector2(0.5, 0.56), 0.4, Color(1, 0.5, 0.1))
			flame(Vector2(0.5, 0.56), 0.4, Color(1.0, 0.42, 0.1))
		&"meteor":
			for i in 3:
				line(Vector2(0.18 + i * 0.1, 0.12), Vector2(0.52 + i * 0.05, 0.56), Color(1, 0.6, 0.2, 0.6 - i * 0.15), 0.06 - i * 0.012, false)
			glow(Vector2(0.62, 0.66), 0.3, Color(1, 0.45, 0.1))
			circle(Vector2(0.62, 0.66), 0.15, Color(0.45, 0.22, 0.12))
			circle(Vector2(0.58, 0.62), 0.07, Color(1, 0.7, 0.2), false)
		&"ice":
			for i in 3:
				var a := PI * i / 3.0
				line(Vector2(0.5, 0.5) - Vector2(cos(a), sin(a)) * 0.36, Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.36, Color(0.7, 0.9, 1.0), 0.05)
			star(Vector2(0.5, 0.5), 0.14, 0.06, 6, Color(0.85, 0.95, 1.0))
		&"lightning":
			glow(Vector2(0.5, 0.5), 0.38, Color(0.5, 0.7, 1.0))
			bolt(Vector2(0.5, 0.5), 1.1, Color(0.9, 0.95, 1.0))
		&"arcane", &"blink":
			glow(Vector2(0.5, 0.5), 0.4, Color(0.7, 0.4, 1.0))
			ring(Vector2(0.5, 0.5), 0.28, Color(0.85, 0.6, 1.0), 0.03)
			star(Vector2(0.5, 0.5), 0.2, 0.07, 4 if id == &"arcane" else 6, Color(0.95, 0.85, 1.0), PI * 0.25)
		&"holy":
			glow(Vector2(0.5, 0.5), 0.42, Color(1, 0.9, 0.5))
			for i in 8:
				var a2 := TAU * i / 8.0
				line(Vector2(0.5, 0.5) + Vector2(cos(a2), sin(a2)) * 0.2, Vector2(0.5, 0.5) + Vector2(cos(a2), sin(a2)) * 0.4, GOLD, 0.03, false)
			poly([Vector2(0.46, 0.22), Vector2(0.54, 0.22), Vector2(0.54, 0.4), Vector2(0.68, 0.4), Vector2(0.68, 0.48), Vector2(0.54, 0.48),
				Vector2(0.54, 0.8), Vector2(0.46, 0.8), Vector2(0.46, 0.48), Vector2(0.32, 0.48), Vector2(0.32, 0.4), Vector2(0.46, 0.4)], Color(1, 0.97, 0.85))
		&"heal", &"heart":
			glow(Vector2(0.5, 0.52), 0.4, Color(0.4, 1.0, 0.5) if id == &"heal" else Color(1, 0.3, 0.35))
			var hc := Color(0.45, 0.95, 0.5) if id == &"heal" else Color(0.95, 0.2, 0.28)
			circle(Vector2(0.38, 0.4), 0.14, hc)
			circle(Vector2(0.62, 0.4), 0.14, hc)
			poly([Vector2(0.25, 0.46), Vector2(0.75, 0.46), Vector2(0.5, 0.82)], hc, false)
			if id == &"heal":
				line(Vector2(0.5, 0.36), Vector2(0.5, 0.62), Color.WHITE, 0.05, false)
				line(Vector2(0.37, 0.49), Vector2(0.63, 0.49), Color.WHITE, 0.05, false)
		&"charge":
			for i in 3:
				line(Vector2(0.12, 0.38 + i * 0.12), Vector2(0.4, 0.38 + i * 0.12), Color(1, 1, 1, 0.55), 0.03, false)
			poly([Vector2(0.4, 0.3), Vector2(0.62, 0.3), Vector2(0.88, 0.5), Vector2(0.62, 0.7), Vector2(0.4, 0.7), Vector2(0.56, 0.5)], STEEL.lerp(t, 0.3))
		&"whirl":
			for i in 3:
				arc(Vector2(0.5, 0.5), 0.12 + i * 0.12, i * 2.0, i * 2.0 + 3.6, STEEL.lerp(t, 0.3 * i), 0.04)
			sword_shape(Vector2(0.78, 0.26), Vector2(0.5, 0.52), 0.035, 0.07, 0.08)
		&"arrow", &"volley":
			var count := 1 if id == &"arrow" else 3
			for i in count:
				var off := Vector2(0.0, (i - (count - 1) * 0.5) * 0.18)
				line(Vector2(0.14, 0.82) + off, Vector2(0.78, 0.2) + off, WOOD.lightened(0.2), 0.03)
				poly([Vector2(0.86, 0.12) + off, Vector2(0.72, 0.18) + off, Vector2(0.8, 0.26) + off], STEEL)
				poly([Vector2(0.14, 0.82) + off, Vector2(0.14, 0.7) + off, Vector2(0.22, 0.74) + off], Color(0.9, 0.3, 0.25))
		&"rain":
			for i in 5:
				var x := 0.18 + i * 0.16
				line(Vector2(x, 0.12 + (i % 2) * 0.1), Vector2(x, 0.62 + (i % 2) * 0.1), WOOD.lightened(0.2), 0.025)
				poly([Vector2(x, 0.82 + (i % 2) * 0.06), Vector2(x - 0.05, 0.66 + (i % 2) * 0.1), Vector2(x + 0.05, 0.66 + (i % 2) * 0.1)], STEEL)
		&"trap":
			arc(Vector2(0.5, 0.62), 0.28, PI, TAU, STEEL_D, 0.05)
			for i in 6:
				var x2 := 0.26 + i * 0.096
				poly([Vector2(x2, 0.62), Vector2(x2 + 0.048, 0.44), Vector2(x2 + 0.096, 0.62)], STEEL, false)
			line(Vector2(0.18, 0.66), Vector2(0.82, 0.66), STEEL_D, 0.05)
		&"roll", &"leap":
			arc(Vector2(0.5, 0.56), 0.3, PI * 1.05, PI * 1.95, Color(1, 1, 1, 0.8), 0.05)
			poly([Vector2(0.8, 0.5), Vector2(0.86, 0.68), Vector2(0.7, 0.62)], Color.WHITE)
			circle(Vector2(0.5, 0.26 if id == &"leap" else 0.6), 0.1, t)
			if id == &"leap":
				line(Vector2(0.2, 0.86), Vector2(0.8, 0.86), Color(0.6, 0.45, 0.3), 0.05)
		&"shadow":
			glow(Vector2(0.5, 0.5), 0.42, Color(0.45, 0.2, 0.7))
			poly([Vector2(0.5, 0.14), Vector2(0.7, 0.36), Vector2(0.66, 0.86), Vector2(0.34, 0.86), Vector2(0.3, 0.36)], Color(0.12, 0.08, 0.18))
			circle(Vector2(0.43, 0.42), 0.03, Color(0.8, 0.5, 1.0), false)
			circle(Vector2(0.57, 0.42), 0.03, Color(0.8, 0.5, 1.0), false)
		&"poison":
			poly([Vector2(0.5, 0.12), Vector2(0.7, 0.48), Vector2(0.72, 0.66), Vector2(0.6, 0.8), Vector2(0.4, 0.8), Vector2(0.28, 0.66), Vector2(0.3, 0.48)], Color(0.45, 0.85, 0.2))
			circle(Vector2(0.44, 0.58), 0.05, Color(0.8, 1, 0.6, 0.8), false)
			circle(Vector2(0.72, 0.84), 0.05, Color(0.45, 0.85, 0.2))
		&"smoke":
			for p3: Vector3 in [Vector3(0.36, 0.62, 0.18), Vector3(0.6, 0.6, 0.2), Vector3(0.48, 0.4, 0.2), Vector3(0.68, 0.36, 0.13), Vector3(0.3, 0.38, 0.12)]:
				circle(Vector2(p3.x, p3.y), p3.z, Color(0.62, 0.6, 0.7))
		&"rage", &"blood":
			glow(Vector2(0.5, 0.5), 0.42, Color(1, 0.15, 0.1))
			if id == &"rage":
				poly([Vector2(0.2, 0.3), Vector2(0.44, 0.44), Vector2(0.24, 0.48)], Color(1, 0.85, 0.3))
				poly([Vector2(0.8, 0.3), Vector2(0.56, 0.44), Vector2(0.76, 0.48)], Color(1, 0.85, 0.3))
				arc(Vector2(0.5, 0.82), 0.2, PI * 1.15, PI * 1.85, Color(0.95, 0.9, 0.85), 0.05)
			else:
				poly([Vector2(0.5, 0.14), Vector2(0.72, 0.52), Vector2(0.7, 0.72), Vector2(0.5, 0.86), Vector2(0.3, 0.72), Vector2(0.28, 0.52)], Color(0.8, 0.05, 0.1))
		&"roar":
			for i in 3:
				arc(Vector2(0.3, 0.5), 0.2 + i * 0.14, -0.7, 0.7, Color(1, 0.75, 0.3, 1.0 - i * 0.25), 0.045)
			circle(Vector2(0.24, 0.5), 0.1, t)
		&"quake":
			line(Vector2(0.1, 0.62), Vector2(0.9, 0.62), Color(0.55, 0.4, 0.28), 0.12)
			poly([Vector2(0.5, 0.56), Vector2(0.44, 0.7), Vector2(0.54, 0.76), Vector2(0.46, 0.9), Vector2(0.6, 0.74), Vector2(0.52, 0.68)], Color(1, 0.6, 0.2))
			for i in 3:
				poly([Vector2(0.24 + i * 0.26, 0.5), Vector2(0.3 + i * 0.26, 0.28 - (i % 2) * 0.08), Vector2(0.36 + i * 0.26, 0.5)], Color(0.6, 0.5, 0.42))
		&"roots":
			for i in 4:
				var x3 := 0.2 + i * 0.2
				arc(Vector2(x3 + 0.1, 0.9), 0.3 + (i % 2) * 0.1, PI * 1.25, PI * 1.6, Color(0.5, 0.36, 0.2), 0.05)
			leaf(Vector2(0.42, 0.26), 0.1, -0.6, Color(0.4, 0.8, 0.35))
			leaf(Vector2(0.66, 0.34), 0.08, 0.4, Color(0.4, 0.8, 0.35))
		&"firefly":
			for p4: Vector3 in [Vector3(0.3, 0.3, 0.07), Vector3(0.62, 0.24, 0.06), Vector3(0.5, 0.52, 0.09), Vector3(0.74, 0.6, 0.06), Vector3(0.3, 0.7, 0.07)]:
				glow(Vector2(p4.x, p4.y), p4.z * 2.2, Color(0.8, 1.0, 0.4))
				circle(Vector2(p4.x, p4.y), p4.z * 0.5, Color(1, 1, 0.75), false)
		&"bloom":
			for i in 6:
				var a3 := TAU * i / 6.0
				leaf(Vector2(0.5, 0.5) + Vector2(cos(a3), sin(a3)) * 0.2, 0.15, a3, Color(1.0, 0.6, 0.8))
			circle(Vector2(0.5, 0.5), 0.09, GOLD)
		&"crit":
			ring(Vector2(0.5, 0.5), 0.3, Color(1, 0.3, 0.25), 0.04)
			ring(Vector2(0.5, 0.5), 0.14, Color(1, 0.3, 0.25), 0.04)
			for i in 4:
				var a4 := TAU * i / 4.0
				line(Vector2(0.5, 0.5) + Vector2(cos(a4), sin(a4)) * 0.2, Vector2(0.5, 0.5) + Vector2(cos(a4), sin(a4)) * 0.42, Color.WHITE, 0.035)
		_:
			glow(Vector2(0.5, 0.5), 0.35, t)
			star(Vector2(0.5, 0.5), 0.24, 0.1, 5, t)
