class_name TreeNodeButton
extends Button
## Round node of a skill / talent tree: icon on a violet disc, a glowing ring
## (gold when selected), "n/m" rank badge, padlock when locked.

var icon_id: StringName = &"":
	set(v):
		icon_id = v
		queue_redraw()
var tint := Color.WHITE
var locked := false:
	set(v):
		locked = v
		queue_redraw()
var badge := "":
	set(v):
		badge = v
		queue_redraw()
var selected := false:
	set(v):
		selected = v
		queue_redraw()
var accent := Color(0.74, 0.58, 1.0)
var maxed := false


func _init(px := 76.0) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	focus_mode = Control.FOCUS_NONE
	flat = true
	var empty := StyleBoxEmpty.new()
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(s, empty)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	if selected:
		for i in 5:
			draw_circle(c, r + 10.0 - i * 2.0, Color(1.0, 0.82, 0.4, 0.07))
	elif not locked:
		for i in 4:
			draw_circle(c, r + 7.0 - i * 2.0, Color(accent, 0.06))
	var fill := Color(0.20, 0.13, 0.40) if not locked else Color(0.12, 0.10, 0.18)
	if is_hovered():
		fill = fill.lightened(0.12)
	draw_circle(c, r - 2.0, fill)
	var inner := r * 0.62
	IconPainter.paint(self, Rect2(c - Vector2(inner, inner), Vector2(inner, inner) * 2.0), icon_id,
		tint if not locked else Color(0.55, 0.52, 0.62), locked)
	if locked:
		draw_circle(c, r - 2.0, Color(0.05, 0.03, 0.10, 0.45))
		UiIcon.paint(self, Rect2(c - Vector2(r, r) * 0.42, Vector2(r, r) * 0.84), &"lock", Color(0.85, 0.82, 0.92))
	var ring := Color(1.0, 0.84, 0.42) if selected else (Color(0.40, 0.36, 0.48) if locked else (Color(1.0, 0.8, 0.4) if maxed else accent))
	draw_arc(c, r - 2.0, 0.0, TAU, 48, ring, 3.0 if not selected else 4.0, true)
	if badge != "":
		var f := get_theme_font(&"font")
		var fsz := UiTheme.fs(15)
		var tw := f.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var bw := tw + 14.0
		var br := Rect2(Vector2(c.x - bw * 0.5, size.y - 16.0), Vector2(bw, 22.0))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.07, 0.22, 0.95)
		sb.border_color = ring
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(11)
		sb.anti_aliasing = true
		draw_style_box(sb, br)
		draw_string(f, Vector2(br.position.x + 7.0, br.position.y + 16.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)
