class_name CombatMath
extends RefCounted
## Damage formulas shared by the player, enemies and skills.

const ELEMENT_COLORS := {&"physical": Color(1, 1, 1), &"fire": Color(1, 0.55, 0.15), &"ice": Color(0.55, 0.85, 1),
	&"lightning": Color(0.75, 0.85, 1), &"poison": Color(0.5, 1, 0.35), &"arcane": Color(0.8, 0.55, 1),
	&"nature": Color(0.55, 1, 0.45), &"holy": Color(1, 0.92, 0.5)}
const RES_KEYS := {&"fire": &"fire_res", &"ice": &"ice_res", &"lightning": &"lightning_res", &"poison": &"poison_res"}


static func element_color(t: StringName) -> Color:
	return ELEMENT_COLORS.get(t, Color.WHITE)


## Builds the outgoing hit for a player skill using the current stats.
static func player_hit(skill: SkillData, stats: Dictionary, source: Node3D, extra_mult := 1.0) -> DamageInfo:
	var power := float(stats.get(&"spell_power" if skill.uses_spell_power else &"attack", 10.0))
	var mult := skill.damage_mult * (1.0 + GameState.skill_damage_bonus(skill.id)) * extra_mult
	var dmg := power * mult + skill.flat_damage
	dmg *= randf_range(0.92, 1.08)
	var info := DamageInfo.make(dmg, skill.damage_type, source)
	if randf() < float(stats.get(&"crit_chance", 0.05)):
		info.is_crit = true
		info.amount *= 1.5 + float(stats.get(&"crit_damage", 0.5))
	info.knockback = skill.knockback
	info.skill_id = skill.id
	if skill.status != &"":
		info.with_status(skill.status, skill.status_chance, skill.status_duration, skill.status_power)
	return info


## Damage after armour and resistances (target side).
## Armour constant: 100 up to level 70. Beyond it, monster armour and gear
## armour keep growing with level, so the constant grows at the same pace;
## a level-300 fight mitigates like a level-70 one instead of nearly to zero.
static func armor_constant(level: int) -> float:
	if level <= ARMOR_FLAT_LEVEL:
		return 100.0
	return 100.0 * (1.0 + 0.12 * level) / (1.0 + 0.12 * ARMOR_FLAT_LEVEL)


const ARMOR_FLAT_LEVEL := 70


## `level` is the defender's level (0 = classic constant).
static func mitigate(amount: float, type: StringName, armor: float, resist: float, level := 0) -> float:
	var a := amount
	var k := armor_constant(level)
	if type == &"physical":
		a *= k / (k + maxf(armor, 0.0))
	else:
		a *= k / (k + maxf(armor, 0.0) * 0.4)
	a *= clampf(1.0 - resist, 0.1, 2.0)
	return maxf(1.0, a)


static func player_resist(type: StringName, stats: Dictionary) -> float:
	var key: StringName = RES_KEYS.get(type, &"")
	return float(stats.get(key, 0.0)) if key != &"" else 0.0


## Bodies of the given collision mask inside a sphere.
static func overlap_sphere(world: World3D, center: Vector3, radius: float, mask: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.collision_mask = mask
	q.collide_with_areas = false
	q.collide_with_bodies = true
	for r in world.direct_space_state.intersect_shape(q, 48):
		var c: Object = r.get("collider")
		if c is Node3D and not out.has(c):
			out.append(c)
	return out


## Bodies inside a cone (arc) in front of `origin`.
static func overlap_arc(world: World3D, origin: Vector3, forward: Vector3, reach: float, angle_deg: float, mask: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var f := Vector3(forward.x, 0, forward.z).normalized()
	for n in overlap_sphere(world, origin, reach + 0.6, mask):
		var to := n.global_position - origin
		to.y = 0
		if to.length() < 0.9:
			out.append(n)
			continue
		if rad_to_deg(f.angle_to(to.normalized())) <= angle_deg * 0.5:
			out.append(n)
	return out


static func ground_height(world: World3D, pos: Vector3, fallback := 0.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 30.0, pos + Vector3.DOWN * 60.0, 1)
	var hit := world.direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if hit else fallback


## Turns a horizontal facing vector towards `dir` by fraction `t` of the yaw
## difference. Unlike Vector3.slerp it is stable for opposite directions.
static func turn_towards(facing: Vector3, dir: Vector3, t: float) -> Vector3:
	if Vector2(dir.x, dir.z).length_squared() < 0.000001:
		return facing
	var cur := atan2(facing.x, facing.z) if Vector2(facing.x, facing.z).length_squared() > 0.000001 else atan2(dir.x, dir.z)
	var yaw := lerp_angle(cur, atan2(dir.x, dir.z), clampf(t, 0.0, 1.0))
	return Vector3(sin(yaw), 0.0, cos(yaw))
