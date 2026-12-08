class_name SkirtPhysics
extends SpringBoneSimulator3D
## Spring-bone overskirt: Lisa's two robe tails carry bone chains
## (skirt_<L|R><c>_0.._3, tools/art/mage_ref/lisa_mage.py SKIRT_BONES=1).
## The Valkyrie's cloak uses the same chains hung from spine_02
## (tools/art/mage_ref/valk_rig.py): a "cape" gets extra spheres on the back
## and the seat so it drapes over them instead of sinking into the body.
## Each chain is simulated with inertia relative to the character root and
## pushed out of capsules on the thighs and shins, so the tails swing, trail
## and get kicked aside by the legs instead of being glued to the thighs.

const CHAIN_PREFIX := "skirt_"
const SIDES := ["L", "R"]
## bone -> [child bone that ends it, capsule radius]
const LEG_COLLIDERS := {
	"thigh_l": ["calf_l", 0.085], "thigh_r": ["calf_r", 0.085],
	"calf_l": ["foot_l", 0.06], "calf_r": ["foot_r", 0.06],
}
const HIP_RADIUS := 0.12

var chains: Array[String] = []
var cape := false                     ## chains hang from the back (cloak), not from the hips


## Adds the simulator to a skeleton with skirt chains; returns null otherwise.
static func attach(skel: Skeleton3D) -> SkirtPhysics:
	if skel == null or skel.find_bone("skirt_L0_0") < 0:
		return null
	var sp := SkirtPhysics.new()
	sp.name = "SkirtPhysics"
	skel.add_child(sp)
	sp._setup(skel)
	return sp


func _setup(skel: Skeleton3D) -> void:
	for side: String in SIDES:
		var c := 0
		while skel.find_bone("%s%s%d_0" % [CHAIN_PREFIX, side, c]) >= 0:
			chains.append("%s%s%d" % [CHAIN_PREFIX, side, c])
			c += 1
	setting_count = chains.size()
	if not chains.is_empty():
		var pr := skel.get_bone_parent(skel.find_bone(chains[0] + "_0"))
		cape = pr >= 0 and skel.get_bone_name(pr) != "pelvis"
	var down := Vector3.DOWN
	# inertia relative to the skeleton node: running / turning the whole body
	# does not whip the cloth, the animated hips and legs do
	for i in chains.size():
		var ch := chains[i]
		set_root_bone_name(i, ch + "_0")
		set_end_bone_name(i, ch + "_3")
		set_extend_end_bone(i, false)
		set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		set_center_node(i, NodePath(".."))
		set_radius(i, 0.03)
		set_stiffness(i, 2.6 if not cape else 1.8)
		set_drag(i, 0.7 if not cape else 0.6)
		set_gravity(i, 0.6 if not cape else 0.9)
		set_gravity_direction(i, down)
		set_enable_all_child_collisions(i, true)
		# the waist segment stays close to its rest, the hem swings freely
		var stiff := Curve.new()
		stiff.add_point(Vector2(0, 1.0))
		stiff.add_point(Vector2(1, 0.6))
		set_stiffness_damping_curve(i, stiff)
	for bn: String in LEG_COLLIDERS:
		var spec: Array = LEG_COLLIDERS[bn]
		_add_capsule(skel, bn, String(spec[0]), float(spec[1]))
	# hips: keeps the waist segments from swinging into the body
	var hip := SpringBoneCollisionSphere3D.new()
	hip.name = "Col_pelvis"
	add_child(hip)
	hip.bone = skel.find_bone("pelvis")
	hip.radius = HIP_RADIUS
	if cape:
		# seat and shoulder blades (offsets in model space: the hero faces +Z)
		_add_sphere(skel, "pelvis", Vector3(0, -0.04, -0.07), 0.13, "Col_seat")
		_add_sphere(skel, "spine_01", Vector3(0, 0.0, -0.05), 0.13, "Col_back_low")
		_add_sphere(skel, "spine_03", Vector3(0, -0.02, -0.06), 0.14, "Col_back_high")


func _add_sphere(skel: Skeleton3D, bn: String, model_offset: Vector3, radius: float, nm: String) -> void:
	var b := skel.find_bone(bn)
	if b < 0:
		return
	var sph := SpringBoneCollisionSphere3D.new()
	sph.name = nm
	add_child(sph)
	sph.bone = b
	sph.radius = radius
	sph.position_offset = skel.get_bone_global_rest(b).basis.orthonormalized().inverse() * model_offset


func _add_capsule(skel: Skeleton3D, bn: String, child: String, radius: float) -> void:
	var b := skel.find_bone(bn)
	var cb := skel.find_bone(child)
	if b < 0 or cb < 0:
		return
	var tip := skel.get_bone_rest(cb).origin       # child origin in the bone's local frame
	var length := tip.length()
	if length < 0.01:
		return
	var cap := SpringBoneCollisionCapsule3D.new()
	cap.name = "Col_" + bn
	add_child(cap)
	cap.bone = b
	cap.radius = radius
	cap.height = length + radius * 2.0
	cap.position_offset = tip * 0.5
	cap.rotation_offset = Quaternion(Vector3.UP, tip / length)
