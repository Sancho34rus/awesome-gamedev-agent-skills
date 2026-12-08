extends SceneTree
## Measures the "T-pose equivalent" rest bases a retargeted heroine needs for
## hand / head slots (HeroModel.*_REST_EQ):
##   godot --headless --rendering-driver dummy --path . -s res://tools/rest_eq_probe.gd -- --anims=res://…_anims.glb
## EQ = HeroRest * HeroPose^-1 * HeroinePose for the same clip frame; prints the
## mean quaternion and the spread (should be ~0°).

const HERO := "res://assets/models/heroes/hero_anims_female.glb"
const BONES := ["hand_r", "hand_l", "Head", "spine_03"]
const CLIPS := ["Idle", "Running_A", "1H_Melee_Attack_Chop", "Block", "Spellcast_Shoot", "Walking_A"]


func _pose(root: Node, clip: String, t: float, bone: String) -> Basis:
	var ap := root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var sk := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	ap.play(clip)
	ap.seek(t, true)
	ap.advance(0.0)
	sk.force_update_all_bone_transforms()
	return sk.get_bone_global_pose(sk.find_bone(bone)).basis.orthonormalized()


func _initialize() -> void:
	var anims := "res://assets/models/heroes/valkyrie/valkyrie_anims.glb"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anims="):
			anims = a.substr(8)
	var hero: Node = (load(HERO) as PackedScene).instantiate()
	var her: Node = (load(anims) as PackedScene).instantiate()
	root.add_child(hero)
	root.add_child(her)
	_hero = hero
	_her = her


var _hero: Node
var _her: Node
var _frames := 0


func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_measure(_hero, _her)
	return true


func _measure(hero: Node, her: Node) -> void:
	var hsk := hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for bone: String in BONES:
		var rest := hsk.get_bone_global_rest(hsk.find_bone(bone)).basis.orthonormalized()
		var qs: Array[Quaternion] = []
		for clip: String in CLIPS:
			var hap := hero.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			if not hap.has_animation(clip):
				continue
			var ln := hap.get_animation(clip).length
			for k in 4:
				var t := ln * (0.1 + 0.25 * k)
				var eq := rest * _pose(hero, clip, t, bone).inverse() * _pose(her, clip, t, bone)
				qs.append(eq.get_rotation_quaternion())
		var m := qs[0]
		var spread := 0.0
		for q in qs:
			spread = maxf(spread, rad_to_deg(m.angle_to(q)))
		print("\"%s\": Quaternion(%.6f, %.6f, %.6f, %.6f),   # spread %.2f deg over %d frames" % [bone, m.x, m.y, m.z, m.w, spread, qs.size()])
