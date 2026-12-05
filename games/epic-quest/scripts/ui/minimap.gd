class_name Minimap
extends Control
## Circular minimap (rotates with the camera) or full map view.
## Shows terrain, enemies, NPC quest markers, chests, POIs and the hero.

var world: Node
var full_map := false
var view_radius := 42.0           ## metres shown from centre (minimap)
var zoom := 1.0
var _tex: Texture2D
var _timer := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.1
		queue_redraw()


func _cam_yaw() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null or full_map:
		return 0.0
	var f := -cam.global_transform.basis.z
	return atan2(f.x, -f.z)


func _to_screen(p: Vector3, center: Vector3, yaw: float, scale: float) -> Vector2:
	var d := Vector2(p.x - center.x, p.z - center.z).rotated(-yaw)
	return size * 0.5 + d * scale


func _draw() -> void:
	if world == null or not is_instance_valid(world):
		return
	if _tex == null:
		_tex = world.call("map_texture")
	var player: Node3D = world.get("player")
	if player == null:
		return
	var terrain: TerrainBuilder = world.get("terrain")
	var c := size * 0.5
	var rad := minf(size.x, size.y) * 0.5
	var yaw := _cam_yaw()
	var center := player.global_position
	var scale := rad / view_radius
	if full_map:
		center = Vector3.ZERO
		scale = minf(size.x, size.y) / terrain.size * zoom
	# terrain texture as a rotated quad
	var half := terrain.size * 0.5
	var corners := [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]
	var pts := PackedVector2Array()
	for k: Vector3 in corners:
		pts.append(_to_screen(k, center, yaw, scale))
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	if full_map:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.06), true)
		draw_colored_polygon(pts, Color.WHITE, uvs, _tex)
	else:
		# circular mask: draw a fan of triangles sampling the texture
		var fan := PackedVector2Array()
		var fan_uv := PackedVector2Array()
		var steps := 40
		for i in steps:
			var a := TAU * i / steps
			var sp := c + Vector2(cos(a), sin(a)) * rad
			fan.append(sp)
			var wd := (sp - c).rotated(yaw) / scale
			fan_uv.append(Vector2((center.x + wd.x) / terrain.size + 0.5, (center.z + wd.y) / terrain.size + 0.5))
		draw_colored_polygon(fan, Color.WHITE, fan_uv, _tex)
	# POIs
	var pois: Array = world.get("map_pois")
	for poi: Dictionary in pois:
		var pp: Vector2 = poi["pos"]
		var sp2 := _to_screen(Vector3(pp.x, 0, pp.y), center, yaw, scale)
		if not full_map and sp2.distance_to(c) > rad - 8:
			continue
		var kind: StringName = poi.get("kind", &"poi")
		if kind == &"waystone":
			# diamond: bright when attuned, grey when still unknown
			var known := Travel.is_known(world.get("region_id"), poi.get("id", &""))
			var dr := 9.0 if full_map else 6.0
			var dia := PackedVector2Array([sp2 + Vector2(0, -dr), sp2 + Vector2(dr * 0.7, 0), sp2 + Vector2(0, dr), sp2 + Vector2(-dr * 0.7, 0)])
			draw_colored_polygon(dia, Color(0.45, 0.8, 1.0) if known else Color(0.5, 0.55, 0.6))
			draw_polyline(dia + PackedVector2Array([dia[0]]), Color(0, 0, 0, 0.8), 2.0)
			continue
		var col := Color(1, 0.85, 0.4)
		match kind:
			&"boss":
				col = Color(1, 0.3, 0.2)
			&"town":
				col = Color(0.95, 0.9, 0.7)
			&"danger":
				col = Color(1, 0.55, 0.3)
			&"dungeon":
				col = Color(0.7, 0.6, 1.0)
		var poi_r := 8.0 if full_map else 5.0
		draw_circle(sp2, poi_r + 2, Color(0, 0, 0, 0.7))
		draw_circle(sp2, poi_r, col)
		if full_map:
			var f := UiTheme.font(&"title")
			var label := String(poi.get("name", ""))
			var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string_outline(f, sp2 + Vector2(-w * 0.5, -14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.85))
			draw_string(f, sp2 + Vector2(-w * 0.5, -14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
	# chests
	for ch in get_tree().get_nodes_in_group(&"chests"):
		if ch is Node3D and ch.has_method("can_interact") and ch.call("can_interact"):
			var sc := _to_screen((ch as Node3D).global_position, center, yaw, scale)
			if full_map or sc.distance_to(c) < rad - 4:
				draw_rect(Rect2(sc - Vector2(4, 3), Vector2(8, 6)), Color(1, 0.75, 0.2), true)
	# enemies
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if not (e is Node3D) or (e.has_method("is_dead") and e.call("is_dead")):
			continue
		var se := _to_screen((e as Node3D).global_position, center, yaw, scale)
		if not full_map and se.distance_to(c) > rad - 4:
			continue
		var is_boss := (e as Node).is_in_group(&"bosses")
		var tier := int(e.get("tier")) if "tier" in e else 0
		draw_circle(se, (7.0 if is_boss else (4.0 if tier >= 2 else 3.0)), Color(1, 0.2, 0.15) if tier < 2 else Color(1, 0.55, 0.1))
	# town services (signposts): a gold diamond, named on the world map
	for sgn in get_tree().get_nodes_in_group(&"town_signs"):
		var ss := _to_screen((sgn as Node3D).global_position, center, yaw, scale)
		if not full_map and ss.distance_to(c) > rad - 6:
			continue
		var col: Color = sgn.get("accent")
		var r := 5.0 if not full_map else 7.0
		draw_colored_polygon(PackedVector2Array([ss + Vector2(0, -r), ss + Vector2(r, 0), ss + Vector2(0, r), ss + Vector2(-r, 0)]), col)
		if full_map:
			var f := UiTheme.font(&"bold")
			var txt := String(sgn.get("title"))
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string_outline(f, ss + Vector2(-tw * 0.5, -10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
			draw_string(f, ss + Vector2(-tw * 0.5, -10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	# npcs with quest markers
	for n in get_tree().get_nodes_in_group(&"npcs"):
		if not (n is Node3D):
			continue
		var sn := _to_screen((n as Node3D).global_position, center, yaw, scale)
		if not full_map and sn.distance_to(c) > rad - 6:
			continue
		var marker := Quests.npc_marker(StringName(n.get("npc_id")))
		draw_circle(sn, 4.5, Color(0.3, 0.9, 0.4))
		if marker != "":
			var fnt := UiTheme.font(&"bold")
			draw_string_outline(fnt, sn + Vector2(-4, -6), marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color.BLACK)
			draw_string(fnt, sn + Vector2(-4, -6), marker, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.85, 0.2) if marker == "!" else Color(0.5, 0.9, 1.0))
	# hero arrow
	var hp := _to_screen(player.global_position, center, yaw, scale)
	var fwd: Vector3 = player.call("facing")
	var ang := atan2(fwd.x, -fwd.z) - yaw
	var dir := Vector2(sin(ang), -cos(ang))
	var side := Vector2(-dir.y, dir.x)
	var s := 9.0 if not full_map else 11.0
	var arrow := PackedVector2Array([hp + dir * s * 1.3, hp - dir * s * 0.7 + side * s * 0.8, hp - dir * s * 0.3, hp - dir * s * 0.7 - side * s * 0.8])
	draw_colored_polygon(arrow, Color(1, 0.95, 0.75))
	var ol := arrow.duplicate()
	ol.append(arrow[0])
	draw_polyline(ol, Color(0.1, 0.05, 0.0), 2.0, true)
	if not full_map:
		draw_arc(c, rad - 1.5, 0, TAU, 64, UiTheme.GOLD_DIM, 4.0, true)
		draw_arc(c, rad - 4.5, 0, TAU, 64, Color(0, 0, 0, 0.5), 2.0, true)
		# north marker
		var north := c + Vector2(0, -1).rotated(-yaw) * (rad - 10)
		var fn := UiTheme.font(&"title")
		draw_string_outline(fn, north + Vector2(-6, 7), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color.BLACK)
		draw_string(fn, north + Vector2(-6, 7), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiTheme.GOLD)
