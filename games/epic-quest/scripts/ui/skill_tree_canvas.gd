class_name SkillTreeCanvas
extends Control
## Lays out TreeNodeButtons at relative x / row positions, puts a caption
## under each node and draws the connecting lines (bright when the lower node
## is open). Used by the skills window for skills and talents.

var row_height := 140.0
var top_pad := 18.0
var _nodes: Array[Dictionary] = []      ## {node, x, row, caption}
var _links: Array = []                  ## [from_node, to_node]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_layout)


func add_node(n: TreeNodeButton, x_rel: float, row: int, caption: String) -> void:
	add_child(n)
	var l := UiTheme.label(caption, 15, UiTheme.TEXT, &"bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	_nodes.append({"node": n, "x": x_rel, "row": row, "label": l})
	var rows := 0
	for d: Dictionary in _nodes:
		rows = maxi(rows, int(d["row"]) + 1)
	custom_minimum_size.y = top_pad + rows * row_height
	_layout.call_deferred()


func link(a: TreeNodeButton, b: TreeNodeButton) -> void:
	_links.append([a, b])
	queue_redraw()


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_nodes.clear()
	_links.clear()
	custom_minimum_size.y = 0
	queue_redraw()


func _layout() -> void:
	var cols_w := size.x
	for d: Dictionary in _nodes:
		var n := d["node"] as TreeNodeButton
		var px := n.custom_minimum_size.x
		var cx := clampf(float(d["x"]) * cols_w, px * 0.5 + 4.0, cols_w - px * 0.5 - 4.0)
		var cy := top_pad + int(d["row"]) * row_height + px * 0.5 + 6.0
		n.position = Vector2(cx - px * 0.5, cy - px * 0.5)
		n.size = Vector2(px, px)
		var l := d["label"] as Label
		var lw := clampf(cols_w / 4.2, 96.0, 220.0)
		l.position = Vector2(cx - lw * 0.5, cy + px * 0.5 + 10.0)
		l.size = Vector2(lw, 24)
	queue_redraw()


func _draw() -> void:
	for pair: Array in _links:
		var a := pair[0] as TreeNodeButton
		var b := pair[1] as TreeNodeButton
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		var pa := a.position + a.size * 0.5
		var pb := b.position + b.size * 0.5
		var ra := a.size.x * 0.5
		var rb := b.size.x * 0.5
		var dir := (pb - pa).normalized()
		var p0 := pa + dir * (ra + 14.0)   # below the badge / caption
		var p1 := pb - dir * (rb + 2.0)
		if pb.y > pa.y + 1.0:   # vertical links start under the caption
			p0 = pa + Vector2(0, ra + 34.0)
			p1 = pb - Vector2(0, rb + 2.0)
			var mid := (p0.y + p1.y) * 0.5
			var col := Color(0.42, 0.36, 0.54, 0.7) if b.locked else Color(0.76, 0.60, 1.0, 0.95)
			var w := 3.0 if not b.locked else 2.0
			draw_polyline(PackedVector2Array([p0, Vector2(p0.x, mid), Vector2(p1.x, mid), p1]), col, w, true)
			if not b.locked:
				draw_polyline(PackedVector2Array([p0, Vector2(p0.x, mid), Vector2(p1.x, mid), p1]), Color(0.7, 0.5, 1.0, 0.18), w + 6.0, true)
		else:
			draw_line(p0, p1, Color(0.76, 0.60, 1.0, 0.8), 3.0, true)
