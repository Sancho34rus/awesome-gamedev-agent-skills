extends SceneTree
## Spring-chain probe for heroine skirts / cloaks: runs a clip while moving the
## hero forward and prints how far each chain tip swings away from its animated
## rest and how close it gets to the spine (penetration check).
## godot --headless --rendering-driver dummy --path . -s res://tools/cape_probe.gd [-- --cls=knight --clip=Running_A --speed=6]

var hm: HeroModel
var frame := 0
var stats := {}
var clip := &"Running_A"
var speed := 6.0
var tips: Array[int] = []


func _initialize() -> void:
	var cls := &"knight"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cls="):
			cls = StringName(a.substr(6))
		elif a.begins_with("--clip="):
			clip = StringName(a.substr(7))
		elif a.begins_with("--speed="):
			speed = float(a.substr(8))
	var root3 := Node3D.new()
	root.add_child(root3)
	hm = HeroModel.new()
	root3.add_child(hm)
	var eq: Dictionary = load("res://scripts/main/main_menu.gd")._starter_equipment(cls)
	hm.build({"gender": "female"}, cls, eq)
	hm.play_loop(clip)
	var sk := hm.skeleton
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.begins_with("skirt_") and n.ends_with("_3"):
			tips.append(i)
	print("PROBE heroine=%s chains=%d cape=%s tips=%d" % [hm.heroine_id(), hm.skirt.chains.size() if hm.skirt else 0, hm.skirt.cape if hm.skirt else false, tips.size()])


func _process(dt: float) -> bool:
	frame += 1
	hm.global_position.z += speed * dt          # hero faces +Z
	var sk := hm.skeleton
	if frame > 20:
		var sp := sk.get_bone_global_pose(sk.find_bone("spine_01")).origin
		var pv := sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
		for t in tips:
			var n := sk.get_bone_name(t)
			var p := sk.get_bone_global_pose(t).origin
			var r := sk.get_bone_global_rest(t).origin
			var s: Dictionary = stats.get(n, {"swing": 0.0, "near": 9.0, "back": 0.0, "nb": 0})
			s.swing = max(float(s.swing), p.distance_to(r))
			s.near = min(float(s.near), min(Vector2(p.x - sp.x, p.z - sp.z).length(), Vector2(p.x - pv.x, p.z - pv.z).length()))
			s.back = float(s.back) + (pv.z - p.z)
			s.nb = int(s.nb) + 1
			stats[n] = s
	if frame >= 200:
		for n in stats:
			var s: Dictionary = stats[n]
			print("TIP %s swing %.2f m  min-horiz-dist-to-spine %.2f m  mean-behind %.2f m" % [n, s.swing, s.near, float(s.back) / int(s.nb)])
		return true
	return false
