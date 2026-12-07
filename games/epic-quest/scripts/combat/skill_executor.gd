class_name SkillExecutor
extends RefCounted
## Turns SkillData into gameplay: hit detection, projectiles, zones, buffs,
## movement and VFX. The caster is the Player node.

const ENEMY_MASK := 4   # layer 3 "enemies"


static func execute(skill: SkillData, caster: Node3D, target: Node3D) -> void:
	var stats: Dictionary = GameState.get_stats()
	var origin := caster.global_position
	var fwd: Vector3 = caster.call("aim_direction")
	var world := caster.get_world_3d()
	var col := skill.color
	if skill.camera_shake > 0.0 and caster.has_method("shake"):
		caster.call("shake", skill.camera_shake)
	Audio.play_at(skill.sound, origin)
	match skill.kind:
		SkillData.Kind.MELEE_ARC:
			Vfx.skill_cast(skill.vfx, origin, fwd, col, skill.reach, skill.angle_deg)
			var hits := CombatMath.overlap_arc(world, origin + Vector3.UP, fwd, skill.reach, skill.angle_deg, ENEMY_MASK)
			_damage_all(hits, skill, stats, caster, origin)
			if not hits.is_empty() and caster.has_method("hitstop"):
				caster.call("hitstop", 0.06 if skill.damage_mult < 2.0 else 0.1)
		SkillData.Kind.AOE_SELF:
			if skill.duration > 0.0 and skill.tick_interval > 0.0 and not skill.stealth:
				_ticking_zone(skill, caster, stats, true)
			else:
				Vfx.skill_cast(skill.vfx, origin, fwd, col, skill.radius, 360.0)
				if skill.damage_mult > 0.0 or skill.status != &"":
					var hits2 := CombatMath.overlap_sphere(world, origin, skill.radius, ENEMY_MASK)
					if skill.damage_mult > 0.0:
						_damage_all(hits2, skill, stats, caster, origin)
					else:
						for h in hits2:
							if h.has_method("apply_status"):
								h.call("apply_status", skill.status, skill.status_duration, skill.status_power, caster, 1.0)
				if skill.heal_percent > 0.0:
					caster.call("heal_percent", skill.heal_percent)
				if skill.stealth:
					caster.call("enter_stealth", skill.duration)
					_apply_buff(skill, caster)
		SkillData.Kind.AOE_TARGET:
			var center := _target_point(caster, target, fwd, skill.reach)
			if skill.vfx == &"meteor":
				_meteors(skill, caster, stats, center)
			elif skill.duration > 0.0 and skill.tick_interval > 0.0:
				_ticking_zone(skill, caster, stats, false, center)
			else:
				var tg := Vfx.telegraph(center, skill.radius, 0.25, Color(col.r, col.g, col.b, 0.8))
				_later(caster, 0.25, func() -> void:
					if not is_instance_valid(caster):
						return
					if skill.vfx == &"pillar":
						Vfx.pillar(center, col, skill.radius * 0.6, 14.0, 1.0)
						Vfx.ring(center, col, skill.radius, 0.5)
						Vfx.burst(center + Vector3.UP, col, 50, 9.0, 0.4, 0.7)
					elif skill.vfx == &"roots":
						_roots_visual(center, skill.radius, col)
					else:
						Vfx.ring(center, col, skill.radius, 0.4)
						Vfx.burst(center, col, 30, 6.0, 0.3, 0.5)
					_damage_all(CombatMath.overlap_sphere(world, center, skill.radius, ENEMY_MASK), skill, GameState.get_stats(), caster, center))
		SkillData.Kind.PROJECTILE:
			_shoot(skill, caster, stats, fwd, target, 0.0)
		SkillData.Kind.MULTI_PROJECTILE:
			var n := maxi(1, skill.count)
			for i in n:
				var a := 0.0
				if skill.angle_deg >= 359.0:
					a = TAU * i / n
				elif n > 1:
					a = deg_to_rad(lerpf(-skill.angle_deg * 0.5, skill.angle_deg * 0.5, float(i) / (n - 1)))
				var d := fwd.rotated(Vector3.UP, a)
				var homing_target: Node3D = null
				if skill.vfx == &"firefly":
					homing_target = _nearest_enemy(caster, skill.reach, i)
				_shoot(skill, caster, stats, d, homing_target, 0.0)
		SkillData.Kind.CHAIN:
			_chain(skill, caster, stats, target)
		SkillData.Kind.DASH:
			_dash(skill, caster, stats, fwd, target)
		SkillData.Kind.LEAP:
			_leap(skill, caster, stats, fwd, target)
		SkillData.Kind.BUFF:
			Vfx.skill_cast(skill.vfx, origin, fwd, col, 3.0, 360.0)
			_apply_buff(skill, caster)
			if skill.heal_percent > 0.0:
				caster.call("heal_percent", skill.heal_percent)
		SkillData.Kind.HEAL:
			Vfx.skill_cast(skill.vfx, origin, fwd, col, 3.0, 360.0)
			caster.call("heal_percent", skill.heal_percent)
			_apply_buff(skill, caster)
		SkillData.Kind.TRAP:
			_trap(skill, caster, origin + fwd * 1.5)
		SkillData.Kind.SUMMON:
			pass


static func _damage_all(hits: Array[Node3D], skill: SkillData, stats: Dictionary, caster: Node3D, from: Vector3, mult := 1.0) -> void:
	for h in hits:
		if not h.has_method("take_damage"):
			continue
		if h.has_method("is_dead") and h.call("is_dead"):
			continue
		var info := CombatMath.player_hit(skill, stats, caster, mult)
		info.direction = (h.global_position - from).normalized()
		h.call("take_damage", info)


static func _target_point(caster: Node3D, target: Node3D, fwd: Vector3, reach: float) -> Vector3:
	if target and is_instance_valid(target) and caster.global_position.distance_to(target.global_position) <= reach + 2.0:
		return target.global_position
	var p := caster.global_position + fwd * minf(reach, 6.0)
	p.y = CombatMath.ground_height(caster.get_world_3d(), p, caster.global_position.y)
	return p


static func _shoot(skill: SkillData, caster: Node3D, stats: Dictionary, dir: Vector3, target: Node3D, _spread: float) -> void:
	var from := caster.global_position + Vector3.UP * 1.3 + dir * 0.6
	var d := dir
	if target and is_instance_valid(target) and skill.kind == SkillData.Kind.PROJECTILE:
		d = (target.global_position + Vector3.UP * 0.9 - from).normalized()
	else:
		d.y = 0.0
		d = d.normalized()
	var info := CombatMath.player_hit(skill, stats, caster)
	var visual := skill.vfx
	var col := skill.color
	if visual in [&"arcane_bolt", &"arcane_orb"]:
		var el := _spell_element(caster)
		if el != "" and el != "arcane":
			visual = SpellFx.element_visual(visual, el)
			col = SpellFx.color_of(el)
	var p := Projectile.spawn(from, d, skill.projectile_speed, info, ENEMY_MASK, col, visual)
	p.max_distance = skill.reach
	p.pierce = maxi(1, skill.count) if skill.kind == SkillData.Kind.PROJECTILE else 1
	if skill.radius > 0.0 and skill.kind == SkillData.Kind.PROJECTILE and skill.count <= 1:
		p.explode_radius = skill.radius
	if skill.vfx == &"firefly" and target:
		p.homing = target
		p.homing_strength = 3.0
	elif skill.vfx in [&"arcane_bolt", &"thorn"] and target:
		p.homing = target
		p.homing_strength = 2.0


## Lisa's spell element (staff, else outfit); "" for other heroes.
static func _spell_element(caster: Node3D) -> String:
	var m: Variant = caster.get("model")
	if m is Node and (m as Node).has_method("spell_element"):
		return String((m as Node).call("spell_element"))
	return ""


static func _nearest_enemy(caster: Node3D, reach: float, skip: int) -> Node3D:
	var list := CombatMath.overlap_sphere(caster.get_world_3d(), caster.global_position, reach, ENEMY_MASK)
	list = list.filter(func(n: Node3D) -> bool: return not (n.has_method("is_dead") and n.call("is_dead")))
	if list.is_empty():
		return null
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_to(caster.global_position) < b.global_position.distance_to(caster.global_position))
	return list[skip % list.size()]


static func _chain(skill: SkillData, caster: Node3D, stats: Dictionary, target: Node3D) -> void:
	var first := target if target and is_instance_valid(target) and caster.global_position.distance_to(target.global_position) <= skill.reach else _nearest_enemy(caster, skill.reach, 0)
	if first == null:
		Vfx.burst(caster.global_position + Vector3.UP * 1.5, skill.color, 12, 3.0)
		return
	var visited: Array[Node3D] = []
	var current := first
	var prev_pos := caster.global_position + Vector3.UP * 1.4
	var melee_dance := skill.vfx == &"shadow_dance"
	var start_pos := caster.global_position
	for i in skill.count:
		if current == null:
			break
		visited.append(current)
		var hit_pos := current.global_position + Vector3.UP * 1.0
		var delay := 0.12 * i
		var cur_ref: WeakRef = weakref(current)
		var pp := prev_pos
		_later(caster, delay, func() -> void:
			var cur: Node3D = cur_ref.get_ref() as Node3D
			if cur == null or not is_instance_valid(caster):
				return
			if melee_dance:
				var to_dir := (cur.global_position - caster.global_position)
				to_dir.y = 0
				caster.global_position = cur.global_position - to_dir.normalized() * 1.2
				Vfx.slash(cur.global_position + Vector3.UP, to_dir, skill.color, 2.0, 160.0, randf_range(-40, 40))
				Vfx.burst(caster.global_position + Vector3.UP, skill.color, 14, 3.0, 0.3, 0.4, 0.0)
				Audio.play_at(&"stab", cur.global_position)
			else:
				SpellFx.lightning(pp, cur.global_position + Vector3.UP * 1.0, skill.color)
			var hits: Array[Node3D] = [cur]
			_damage_all(hits, skill, GameState.get_stats(), caster, pp))
		prev_pos = hit_pos
		var next: Node3D = null
		var best := INF
		for n in CombatMath.overlap_sphere(caster.get_world_3d(), current.global_position, skill.radius, ENEMY_MASK):
			if visited.has(n) or (n.has_method("is_dead") and n.call("is_dead")):
				continue
			var dist := n.global_position.distance_to(current.global_position)
			if dist < best:
				best = dist
				next = n
		current = next
	if melee_dance:
		_later(caster, 0.12 * skill.count + 0.15, func() -> void:
			if is_instance_valid(caster) and caster.global_position.distance_to(start_pos) > 25.0:
				caster.global_position = start_pos)


static func _dash(skill: SkillData, caster: Node3D, stats: Dictionary, fwd: Vector3, target: Node3D) -> void:
	var dir := fwd
	var dist := skill.reach
	if dist < 0.0:
		dir = -fwd
		dist = -dist
	if target and is_instance_valid(target) and skill.damage_mult > 0.0:
		var to := target.global_position - caster.global_position
		to.y = 0
		if to.length() <= skill.reach + 1.0:
			dir = to.normalized()
			dist = maxf(0.0, to.length() - 1.2)
	var start := caster.global_position
	if skill.vfx != &"blink":
		Vfx.skill_cast(skill.vfx, start, dir, skill.color, 1.0, 360.0)
	var end_pos: Vector3 = caster.call("dash_to", dir, dist, 0.18 if skill.vfx != &"blink" else 0.0)
	if skill.buff_stats.size() > 0:
		_apply_buff(skill, caster)
	if skill.damage_mult > 0.0:
		_later(caster, 0.2, func() -> void:
			if not is_instance_valid(caster):
				return
			var p := caster.global_position
			Vfx.skill_cast(&"impact", p, dir, skill.color, 2.0, 360.0)
			_damage_all(CombatMath.overlap_sphere(caster.get_world_3d(), p, maxf(skill.radius, 2.0), ENEMY_MASK), skill, GameState.get_stats(), caster, p))
	if skill.vfx == &"blink":
		SpellFx.blink(start, end_pos, skill.color)


static func _leap(skill: SkillData, caster: Node3D, stats: Dictionary, fwd: Vector3, target: Node3D) -> void:
	var dest := caster.global_position + fwd * skill.reach * 0.8
	if target and is_instance_valid(target) and caster.global_position.distance_to(target.global_position) <= skill.reach + 1.0:
		dest = target.global_position - fwd * 0.8
	caster.call("leap_to", dest, skill.impact_delay)
	_later(caster, skill.impact_delay, func() -> void:
		if not is_instance_valid(caster):
			return
		var p := caster.global_position
		Vfx.skill_cast(skill.vfx, p, fwd, skill.color, skill.radius, 360.0)
		if caster.has_method("shake"):
			caster.call("shake", 0.5)
		Audio.play_at(&"slam", p)
		_damage_all(CombatMath.overlap_sphere(caster.get_world_3d(), p, skill.radius, ENEMY_MASK), skill, GameState.get_stats(), caster, p))


static func _apply_buff(skill: SkillData, caster: Node3D) -> void:
	if skill.buff_stats.is_empty() or skill.duration <= 0.0:
		return
	caster.call("add_buff", skill.id, skill.buff_stats, skill.duration, skill.color)


static func _ticking_zone(skill: SkillData, caster: Node3D, stats: Dictionary, follow_caster: bool, center := Vector3.ZERO) -> void:
	var ticks := maxi(1, int(skill.duration / skill.tick_interval))
	var zone := Node3D.new()
	var root := Vfx.scene()
	root.add_child(zone)
	zone.global_position = caster.global_position if follow_caster else center
	if not follow_caster:
		Vfx.telegraph(center, skill.radius, skill.duration, Color(skill.color.r, skill.color.g, skill.color.b, 0.5))
	for i in ticks:
		_later(caster, skill.tick_interval * i + 0.05, func() -> void:
			if not is_instance_valid(caster) or not is_instance_valid(zone):
				return
			var p := caster.global_position if follow_caster else center
			if follow_caster:
				Vfx.slash(p + Vector3.UP * 0.9, caster.call("aim_direction").rotated(Vector3.UP, i * 2.1), skill.color, skill.radius, 300.0, 0.0, 0.25)
			elif skill.vfx == &"arrow_rain":
				for k in 6:
					var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * skill.radius
					Vfx.burst(p + off, Color(0.9, 0.85, 0.7), 4, 2.0, 0.15, 0.25)
					var arrow := Projectile.spawn(p + off + Vector3.UP * 9.0, Vector3.DOWN, 30.0, null, 0, skill.color, &"arrow")
					arrow.max_distance = 9.0
			_damage_all(CombatMath.overlap_sphere(caster.get_world_3d(), p, skill.radius, ENEMY_MASK), skill, GameState.get_stats(), caster, p))
	caster.get_tree().create_timer(skill.duration + 0.2).timeout.connect(zone.queue_free)


static func _meteors(skill: SkillData, caster: Node3D, stats: Dictionary, center: Vector3) -> void:
	Vfx.telegraph(center, skill.radius, skill.duration, Color(1, 0.4, 0.1, 0.6))
	for i in skill.count:
		var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * skill.radius * 0.8
		var land := center + off
		land.y = CombatMath.ground_height(caster.get_world_3d(), land, center.y)
		var delay := skill.duration * float(i) / skill.count
		_later(caster, delay, func() -> void:
			if not is_instance_valid(caster):
				return
			var start := land + Vector3(-4, 16, -4)
			var p := Projectile.spawn(start, (land - start).normalized(), 28.0, null, 0, skill.color, &"meteor")
			p.max_distance = start.distance_to(land)
			p.on_impact = func(at: Vector3) -> void:
				SpellFx.meteor_impact(at, 2.6)
				Audio.play_at(&"fire", at)
				if is_instance_valid(caster):
					if caster.has_method("shake"):
						caster.call("shake", 0.2)
					_damage_all(CombatMath.overlap_sphere(caster.get_world_3d(), at, 2.6, ENEMY_MASK), skill, GameState.get_stats(), caster, at))


static func _roots_visual(center: Vector3, radius: float, color: Color) -> void:
	var root := Node3D.new()
	Vfx.scene().add_child(root)
	root.global_position = center
	var mat := MeshKit.material(Color(0.35, 0.25, 0.12), 0.0, 0.8)
	for i in 10:
		var a := TAU * i / 10.0 + randf() * 0.4
		var r := randf_range(0.3, radius * 0.9)
		var pts := PackedVector3Array([Vector3.ZERO, Vector3(0.1, 0.6, 0.05), Vector3(-0.05, 1.2, 0.15), Vector3(0.1, 1.7, 0.0)])
		var vine := MeshInstance3D.new()
		vine.mesh = MeshKit.tube(pts, PackedFloat32Array([0.12, 0.09, 0.06, 0.02]), 6)
		vine.material_override = mat
		root.add_child(vine)
		vine.position = Vector3(cos(a) * r, -1.8, sin(a) * r)
		vine.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
		var tw := vine.create_tween()
		tw.tween_property(vine, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(2.0)
		tw.tween_property(vine, "position:y", -2.0, 0.4)
	Vfx.ring(center, color, radius, 0.5)
	Vfx.burst(center, color, 20, 4.0, 0.3, 0.6)
	root.get_tree().create_timer(3.0).timeout.connect(root.queue_free)


static func _trap(skill: SkillData, caster: Node3D, pos: Vector3) -> void:
	var trap := TrapZone.new()
	trap.skill = skill
	trap.caster = caster
	Vfx.scene().add_child(trap)
	pos.y = CombatMath.ground_height(caster.get_world_3d(), pos, caster.global_position.y)
	trap.global_position = pos


## Runs `fn` after `delay` seconds via a Timer parented to `owner`: the call is
## dropped if the owner is freed first (no "lambda capture was freed" errors when
## the world unloads mid-cast) and it respects pause like the rest of the game.
static func _later(owner: Node, delay: float, fn: Callable) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = maxf(delay, 0.001)
	t.timeout.connect(fn)
	t.timeout.connect(t.queue_free)
	owner.add_child(t)
	t.start()
