class_name WingFlap
extends SkeletonModifier3D
## Procedural motion for the Demon Queen's extra bones (tools/art/mage_ref/demon_rig.py):
## the rigid wings (wing_l / wing_r) breathe open and closed and beat harder while
## the body moves, the tail (tail_0..tail_8) sways in a wave that runs to the tip.
## The retargeted clips never key these bones, so the motion is applied on top of
## the rest pose and works with every animation.

const TAIL_PREFIX := "tail_"
## idle: slow breathing; moving: a faster, wider beat (blended by the hips' speed)
const IDLE_PERIOD := 3.2
const MOVE_PERIOD := 0.9
const IDLE_DEG := 5.0
const MOVE_DEG := 16.0
const TAIL_PERIOD := 2.6
const TAIL_DEG := 4.5

var _wings: Array[int] = []
var _wing_sign: Array[float] = []
var _wing_axis: Array[Vector3] = []     ## bone-local axis of the flap (model forward)
var _tail: Array[int] = []
var _tail_axis: Array[Vector3] = []     ## bone-local axis of the sway (model up)
var _tail_lift: Array[Vector3] = []     ## bone-local axis of the lift (model side)
var _pelvis := -1
var _last_hip := Vector3.ZERO
var _speed := 0.0
var _t := 0.0
var _last_ms := -1


## Adds the modifier to a skeleton that has wing or tail bones; returns null otherwise.
static func attach(skel: Skeleton3D) -> WingFlap:
	if skel == null or (skel.find_bone("wing_l") < 0 and skel.find_bone(TAIL_PREFIX + "0") < 0):
		return null
	var wf := WingFlap.new()
	wf.name = "WingFlap"
	skel.add_child(wf)
	wf._setup(skel)
	return wf


func _setup(skel: Skeleton3D) -> void:
	for s: String in ["l", "r"]:
		var b := skel.find_bone("wing_" + s)
		if b < 0:
			continue
		_wings.append(b)
		_wing_sign.append(1.0 if s == "l" else -1.0)
		_wing_axis.append(_local_axis(skel, b, Vector3.FORWARD))
	var i := 0
	while skel.find_bone(TAIL_PREFIX + str(i)) >= 0:
		var b := skel.find_bone(TAIL_PREFIX + str(i))
		_tail.append(b)
		_tail_axis.append(_local_axis(skel, b, Vector3.UP))
		_tail_lift.append(_local_axis(skel, b, Vector3.RIGHT))
		i += 1
	_pelvis = skel.find_bone("pelvis")


static func _local_axis(skel: Skeleton3D, b: int, model_axis: Vector3) -> Vector3:
	return (skel.get_bone_global_rest(b).basis.orthonormalized().inverse() * model_axis).normalized()


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var ms := Time.get_ticks_msec()
	var dt := 0.0 if _last_ms < 0 else clampf((ms - _last_ms) / 1000.0, 0.0, 0.1)
	_last_ms = ms
	# how much the body moves: hip motion in world space (running, dodging, attacks)
	if _pelvis >= 0 and dt > 0.0:
		var hip := (skel.global_transform * skel.get_bone_global_pose(_pelvis)).origin
		var v := (hip - _last_hip).length() / dt
		_last_hip = hip
		_speed = lerpf(_speed, clampf(v / 4.0, 0.0, 1.0), clampf(dt * 3.0, 0.0, 1.0))
	var period := lerpf(IDLE_PERIOD, MOVE_PERIOD, _speed)
	_t += dt / period
	var beat := sin(_t * TAU)
	var amp := deg_to_rad(lerpf(IDLE_DEG, MOVE_DEG, _speed))
	for k in _wings.size():
		var b := _wings[k]
		# open upward/outward on the down-beat, fold slightly in on the up-beat
		var q := Quaternion(_wing_axis[k], -_wing_sign[k] * amp * (0.35 + 0.65 * beat))
		skel.set_bone_pose_rotation(b, skel.get_bone_rest(b).basis.get_rotation_quaternion() * q)
	var tt := float(ms) / 1000.0 / TAIL_PERIOD * TAU
	for k in _tail.size():
		var b := _tail[k]
		var w := 0.4 + 0.6 * float(k) / maxf(1.0, _tail.size() - 1.0)
		var sway := Quaternion(_tail_axis[k], deg_to_rad(TAIL_DEG) * w * sin(tt - k * 0.55))
		var lift := Quaternion(_tail_lift[k], deg_to_rad(TAIL_DEG * 0.4) * w * sin(tt * 0.5 - k * 0.4))
		skel.set_bone_pose_rotation(b, skel.get_bone_rest(b).basis.get_rotation_quaternion() * sway * lift)
