class_name ActionButton
extends Control
## Round HUD button bound to an input action (attack, skill_1, dodge…).
## Works with mouse and multi-touch, shows an icon, key hint, cooldown sweep,
## charge count and a disabled state (not enough mana / locked).

signal tapped
signal quick_tapped       ## tap_toggle buttons: a short tap (no action fired)

const HOLD_TIME := 0.28

var action: StringName = &""
var icon_id: StringName = &"sword"
var icon_tint := Color.WHITE
var key_hint := ""
var radius := 48.0
var cooldown := 0.0
var cooldown_total := 0.0
var count_text := ""
var locked := false
var lock_text := ""
var unaffordable := false
var accent := UiTheme.GOLD
var caption := ""          ## small text under the icon (e.g. "АВТО")
var toggled_on := false    ## toggle buttons glow green while on
## Touch only: a short tap emits quick_tapped instead of pressing the action;
## holding longer than HOLD_TIME presses the action until released.
var tap_toggle := false
var _held := 0.0
var _action_down := false
var _down := false
var _index := -1
var _flash := 0.0


func _init(p_action: StringName = &"", p_icon: StringName = &"sword", p_radius := 48.0) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	action = p_action
	icon_id = p_icon
	radius = p_radius
	custom_minimum_size = Vector2.ONE * radius * 2.0
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP


func _has_point(point: Vector2) -> bool:
	return point.distance_to(size * 0.5) <= radius * 1.12


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _index == -1:
			_index = t.index
			_press()
		elif not t.pressed and t.index == _index:
			_index = -1
			_release()
		accept_event()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press()
			else:
				_release()
			accept_event()


func _press() -> void:
	if _down:
		return
	_down = true
	_flash = 1.0
	_held = 0.0
	if action != &"" and not (tap_toggle and InputState.touch_mode):
		Input.action_press(action)
		_action_down = true
	tapped.emit()
	queue_redraw()


func _release() -> void:
	if not _down:
		return
	_down = false
	if _action_down:
		Input.action_release(action)
	elif tap_toggle and InputState.touch_mode and _held < HOLD_TIME:
		quick_tapped.emit()
	_action_down = false
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release()
		_index = -1


func _process(delta: float) -> void:
	if _down and tap_toggle and not _action_down:
		_held += delta
		if _held >= HOLD_TIME and action != &"":
			Input.action_press(action)   # held: plain manual attacks
			_action_down = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := radius * (0.94 if _down else 1.0)
	draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.35))
	draw_arc(c, r + 3.0, 0, TAU, 48, Color(0.35, 0.5, 1.0, 0.32), 6.0, true)   # arcane glow
	draw_circle(c, r, Color(0.04, 0.06, 0.15, 0.84))
	draw_circle(c, r * 0.82, Color(0.08, 0.12, 0.28, 0.5))
	var icon_r := r * 0.62
	var dim := locked or unaffordable
	IconPainter.paint(self, Rect2(c - Vector2.ONE * icon_r, Vector2.ONE * icon_r * 2.0), icon_id, icon_tint, dim)
	if cooldown > 0.0 and cooldown_total > 0.0:
		var frac := clampf(cooldown / cooldown_total, 0.0, 1.0)
		var pts := PackedVector2Array([c])
		var steps := 32
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * frac * float(i) / steps
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		if pts.size() >= 3:
			draw_colored_polygon(pts, Color(0, 0, 0, 0.62))
		var txt := ("%.1f" % cooldown) if cooldown < 3.0 else str(ceili(cooldown))
		_text(c + Vector2(0, 9), txt, int(r * 0.5), Color.WHITE)
	if locked:
		draw_circle(c, r, Color(0, 0, 0, 0.55))
		_text(c + Vector2(0, 7), lock_text, int(r * 0.36), Color(0.95, 0.88, 0.7))
	if caption != "":
		_text(c + Vector2(0, r * 0.78), caption, int(maxf(12.0, r * 0.34)), Color(0.55, 1.0, 0.6) if toggled_on else Color(0.9, 0.86, 0.76))
	var ring_col := accent if not dim else Color(0.4, 0.38, 0.35)
	if toggled_on:
		ring_col = Color(0.4, 1.0, 0.5)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
		draw_arc(c, r + 4.0, 0, TAU, 48, Color(0.4, 1.0, 0.5, 0.25 + 0.35 * pulse), 4.0, true)
	if unaffordable and not locked:
		ring_col = Color(0.3, 0.45, 0.9)
	draw_arc(c, r, 0, TAU, 48, ring_col, 3.5, true)
	if _flash > 0.0:
		draw_arc(c, r + 6.0 * (1.0 - _flash), 0, TAU, 48, Color(1, 1, 1, _flash), 4.0, true)
	if key_hint != "" and not InputState.touch_mode:
		var kp := c + Vector2(r * 0.62, r * 0.62)
		draw_circle(kp, 13, Color(0.05, 0.05, 0.05, 0.9))
		draw_arc(kp, 13, 0, TAU, 20, UiTheme.GOLD_DIM, 1.5, true)
		_text(kp + Vector2(0, 6), key_hint, 15, UiTheme.GOLD)
	if count_text != "":
		_text(c + Vector2(r * 0.55, -r * 0.5), count_text, 18, Color.WHITE)


func _text(pos: Vector2, s: String, fs: int, col: Color) -> void:
	var f := UiTheme.font(&"bold")
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(f, pos - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
	draw_string(f, pos - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
