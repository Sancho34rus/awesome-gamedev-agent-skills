class_name BodyShapeModifier
extends SkeletonModifier3D
## Applies body-type and face proportions on top of any animation.
## Scales are absolute (rest scale × factor) so they never accumulate.

var bone_scales: Dictionary = {}   ## bone name -> Vector3
const HEAD_SCALE := 0.84
var _indices: Dictionary = {}


## Returns the scale that should be applied to the model root. Bone scales
## compensate the head so it keeps its proportions.
func configure(body: String, face: int) -> Vector3:
	bone_scales.clear()
	var root := Vector3.ONE
	match body:
		"slim":
			root = Vector3(0.92, 1.03, 0.92)
		"sturdy":
			root = Vector3(1.12, 0.98, 1.1)
			bone_scales["chest"] = Vector3(1.04, 1.0, 1.04)
		"curvy":
			root = Vector3(1.0, 1.0, 1.0)
			bone_scales["hips"] = Vector3(1.12, 1.0, 1.08)
			bone_scales["spine"] = Vector3(1.0 / 1.12, 1.0, 1.0 / 1.08)
			bone_scales["chest"] = Vector3(1.04, 1.0, 1.06)
	# anime-realistic proportions instead of the chibi rig: a smaller head
	# and a slightly taller, slimmer figure (feet stay on the ground: only the
	# root height and the upper body change)
	root *= Vector3(0.97, 1.06, 0.97)
	bone_scales["chest"] = (bone_scales.get("chest", Vector3.ONE) as Vector3) * Vector3(0.96, 1.04, 0.95)
	var chest: Vector3 = bone_scales.get("chest", Vector3.ONE)
	var head := Vector3.ONE / (root * chest) * HEAD_SCALE
	match face:
		1: head *= Vector3(1.06, 0.96, 1.03)
		2: head *= Vector3(0.95, 1.05, 0.97)
	if not head.is_equal_approx(Vector3.ONE):
		bone_scales["head"] = head
	_indices.clear()
	return root


## Body types for the adult (Quaternius / UE-named) hero rig. Returns the
## root scale; bone scales shape hips and chest and compensate children.
func configure_adult(body: String) -> Vector3:
	bone_scales.clear()
	var root := Vector3.ONE
	match body:
		"slim":
			root = Vector3(0.94, 1.01, 0.94)
		"sturdy":
			root = Vector3(1.07, 0.99, 1.07)
			bone_scales["spine_03"] = Vector3(1.05, 1.0, 1.04)
			bone_scales["neck_01"] = Vector3(1.0 / 1.05, 1.0, 1.0 / 1.04)
		"curvy":
			bone_scales["pelvis"] = Vector3(1.1, 1.0, 1.06)
			bone_scales["spine_01"] = Vector3(1.0 / 1.1, 1.0, 1.0 / 1.06)
			bone_scales["spine_03"] = Vector3(1.03, 1.0, 1.06)
			bone_scales["neck_01"] = Vector3(1.0 / 1.03, 1.0, 1.0 / 1.06)
	_indices.clear()
	return root


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or bone_scales.is_empty():
		return
	if _indices.is_empty():
		for b in bone_scales:
			_indices[b] = sk.find_bone(b)
	for b in bone_scales:
		var idx: int = _indices.get(b, -1)
		if idx < 0:
			continue
		var rest_scale := sk.get_bone_rest(idx).basis.get_scale()
		sk.set_bone_pose_scale(idx, rest_scale * (bone_scales[b] as Vector3))
