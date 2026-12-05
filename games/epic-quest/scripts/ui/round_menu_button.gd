class_name RoundMenuButton
extends Button
## HUD menu button from the reference: a glassy violet disc with a glyph and
## a caption underneath, optional red notification dot.

var icon_id: StringName = &"bag"
var caption := ""
var dot := false:
	set(v):
		if dot != v:
			dot = v
			queue_redraw()
var disc := 58.0


func _init(p_icon: StringName, p_caption: String, p_disc := 58.0) -> void:
	icon_id = p_icon
	caption = p_caption
	disc = p_disc
	focus_mode = Control.FOCUS_NONE
	flat = true
	text = ""
	var empty := StyleBoxEmpty.new()
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(s, empty)
	custom_minimum_size = Vector2(maxf(disc + 18.0, 76.0), disc + 30.0)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func _draw() -> void:
	var r := disc * 0.5
	var c := Vector2(size.x * 0.5, r + 2.0)
	var press := is_pressed()
	draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.35))
	for i in 3:
		draw_circle(c, r + 5.0 - i * 1.6, Color(0.62, 0.44, 1.0, 0.07))
	var base := Color(0.20, 0.12, 0.42, 0.92) if not press else Color(0.32, 0.20, 0.60, 0.95)
	if is_hovered() and not press:
		base = base.lightened(0.1)
	draw_circle(c, r, base)
	draw_circle(c + Vector2(0, -r * 0.35), r * 0.62, Color(1, 1, 1, 0.06))
	draw_arc(c, r - 1.0, 0.0, TAU, 48, Color(0.86, 0.76, 1.0, 0.9), 2.5, true)
	var ir := r * 0.58
	UiIcon.paint(self, Rect2(c - Vector2(ir, ir), Vector2(ir, ir) * 2.0), icon_id, Color(1.0, 0.97, 1.0))
	if dot:
		var dp := c + Vector2(r * 0.72, -r * 0.72)
		draw_circle(dp, 9.0, Color(0.15, 0.02, 0.05))
		draw_circle(dp, 7.5, Color(0.95, 0.18, 0.22))
	var f := get_theme_font(&"font")
	var fs := UiTheme.fs(15)
	var tw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := Vector2((size.x - tw) * 0.5, disc + 24.0)
	draw_string_outline(f, tp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.08, 0.03, 0.16, 0.95))
	draw_string(f, tp, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
