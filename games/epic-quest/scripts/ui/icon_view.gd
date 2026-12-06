class_name IconView
extends Control
## Draws an item / skill icon (painted textures from tools/gen/icons.py, or the
## vector IconPainter fallback) on a rarity backdrop: a soft radial glow in
## the rarity colour, a light vignette, corner sparks for legendary items and
## a rank gem with its numeral (ranks II-X) in the bottom-left corner.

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
var rank := 1:
	set(v):
		rank = v
		queue_redraw()
var dim := false:
	set(v):
		dim = v
		queue_redraw()
var backdrop := true

const RING_STEPS := 28


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if backdrop and rarity >= 0:
		_draw_backdrop(rect, Rarity.color(rarity))
	if icon_id == &"":
		return
	var pad := rect.size * 0.08
	IconPainter.paint(self, Rect2(rect.position + pad, rect.size - pad * 2.0), icon_id, tint)
	if backdrop and rank >= 2:
		_draw_rank(rect)
	if dim:
		draw_rect(rect, Color(0, 0, 0, 0.55), true)


## Radial glow: a triangle fan with an opaque-ish centre fading to clear.
func _draw_backdrop(rect: Rect2, c: Color) -> void:
	var centre := rect.get_center() + Vector2(0, rect.size.y * 0.04)
	var rad := rect.size.x * 0.62
	var strength := 0.22 + 0.06 * clampi(rarity, 0, 5)
	var pts := PackedVector2Array([centre])
	var cols := PackedColorArray([Color(c, strength)])
	for i in RING_STEPS + 1:
		var a := TAU * i / RING_STEPS
		pts.append(centre + Vector2(cos(a), sin(a)) * rad)
		cols.append(Color(c, 0.0))
	draw_polygon(pts, cols)
	# soft top highlight and a darker bottom: reads as a recessed slot
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.35)), Color(1, 1, 1, 0.035), true)
	draw_rect(Rect2(rect.position + Vector2(0, rect.size.y * 0.72), Vector2(rect.size.x, rect.size.y * 0.28)), Color(0, 0, 0, 0.12), true)
	if rarity >= 4:
		# legendary: four little sparkles in the corners
		var s := rect.size.x * 0.07
		for p: Vector2 in [Vector2(0.14, 0.14), Vector2(0.86, 0.14), Vector2(0.86, 0.86), Vector2(0.14, 0.86)]:
			var q := rect.position + p * rect.size
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -s), q + Vector2(s * 0.28, 0), q + Vector2(0, s), q + Vector2(-s * 0.28, 0)]), Color(c.lightened(0.4), 0.8))
			draw_colored_polygon(PackedVector2Array([q + Vector2(-s, 0), q + Vector2(0, s * 0.28), q + Vector2(s, 0), q + Vector2(0, -s * 0.28)]), Color(c.lightened(0.4), 0.8))


## Rank II-X: a faceted gem in the rank colour plus the numeral.
func _draw_rank(rect: Rect2) -> void:
	var col := ItemData.rank_color(rank)
	var g := rect.size.x * 0.12
	var p := rect.position + Vector2(g * 1.15, rect.size.y - g * 1.15)
	var outline := PackedVector2Array([p + Vector2(0, -g * 1.15), p + Vector2(g * 1.15, 0), p + Vector2(0, g * 1.15), p + Vector2(-g * 1.15, 0)])
	draw_colored_polygon(outline, Color(0.04, 0.03, 0.06, 0.95))
	var top := PackedVector2Array([p + Vector2(0, -g), p + Vector2(g, 0), p, p + Vector2(-g, 0)])
	var bot := PackedVector2Array([p + Vector2(-g, 0), p, p + Vector2(g, 0), p + Vector2(0, g)])
	draw_colored_polygon(top, col.lightened(0.35))
	draw_colored_polygon(bot, col.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-g * 0.45, -g * 0.15), p + Vector2(0, -g * 0.6), p + Vector2(g * 0.1, -g * 0.45)]), Color(1, 1, 1, 0.75))
	var f := get_theme_default_font()
	if f == null:
		return
	var fs := maxi(8, int(rect.size.x * 0.17))
	var txt := ItemData.RANK_NUMERALS[clampi(rank, 0, ItemData.MAX_RANK)]
	var at := p + Vector2(g * 1.25, g * 0.45)
	draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.25)), Color(0, 0, 0, 0.9))
	draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.3))
