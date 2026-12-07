class_name Projectile
extends Node3D
## Fast-moving shot checked by shape queries each physics frame (reliable at
## high speed). Used by player skills and ranged monsters.

signal hit(target: Node3D, at: Vector3)

var velocity := Vector3.ZERO
var max_distance := 25.0
var hit_mask := 4                 ## physics layer bits of valid targets
var hit_radius := 0.45
var explode_radius := 0.0
var pierce := 1                   ## how many targets before disappearing
var homing: Node3D
var homing_strength := 6.0
var damage: DamageInfo
var color := Color.WHITE
var gravity := 0.0
var on_impact: Callable           ## optional: func(pos: Vector3) for explosions
var _travelled := 0.0
var _hit_targets: Array[Node3D] = []
var _dead := false
var _kind: StringName = &"orb"
var _spell := false               ## SpellFx builds the body and the impact


static func spawn(from: Vector3, dir: Vector3, speed: float, p_damage: DamageInfo, mask: int, p_color: Color, visual: StringName = &"orb") -> Projectile:
	var p := Projectile.new()
	p.velocity = dir.normalized() * speed
	p.damage = p_damage
	p.hit_mask = mask
	p.color = p_color
	var root := Vfx.scene()
	if root == null:
		return p
	root.add_child(p)
	p.global_position = from
	p._build_visual(visual)
	return p


func _build_visual(kind: StringName) -> void:
	_kind = kind
	if SpellFx.build_projectile(kind, self, color):
		_spell = true
		return
	match kind:
		&"arrow", &"arrow_pierce", &"knife", &"storm_arrow":
			var tpl := ModelLibrary.instance("res://assets/models/weapons/arrow.glb") if kind != &"knife" else null
			if tpl:
				add_child(tpl)
				tpl.rotation_degrees = Vector3(-90, 0, 0)
				tpl.scale = Vector3.ONE * 1.4
			else:
				var shaft := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.05, 0.05, 0.7) if kind != &"knife" else Vector3(0.08, 0.02, 0.35)
				shaft.mesh = box
				shaft.material_override = MeshKit.material(Color(0.8, 0.8, 0.85), 0.8, 0.3)
				add_child(shaft)
			if kind == &"storm_arrow" or kind == &"arrow_pierce":
				var g := Vfx.glow_ball(color, 0.25, kind == &"storm_arrow")
				add_child(g)
				Vfx.emitter(self, color, 18, 0.25, 0.35, Vector3.ZERO, Vector3(0.1, 0.1, 0.1))
		_:
			add_child(Vfx.glow_ball(color, 0.3))
			Vfx.emitter(self, color, 14, 0.25, 0.3, Vector3.ZERO, Vector3(0.1, 0.1, 0.1))


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if homing and is_instance_valid(homing):
		var to := (homing.global_position + Vector3.UP * 1.0 - global_position).normalized()
		velocity = velocity.lerp(to * velocity.length(), clampf(homing_strength * delta, 0.0, 1.0))
	velocity.y -= gravity * delta
	var from := global_position
	var step := velocity * delta
	var to_pos := from + step
	if velocity.length() > 0.01:
		var vdir := velocity.normalized()
		global_basis = Basis.looking_at(vdir, Vector3.UP if absf(vdir.y) < 0.98 else Vector3.RIGHT)
	# world obstacle
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, to_pos, 1)
	var wall := space.intersect_ray(ray)
	# targets
	for t in CombatMath.overlap_sphere(get_world_3d(), to_pos, hit_radius, hit_mask):
		if _hit_targets.has(t) or not t.has_method("take_damage"):
			continue
		if t.has_method("is_dead") and t.call("is_dead"):
			continue
		_hit_targets.append(t)
		_apply(t, to_pos)
		if _hit_targets.size() >= pierce:
			_finish(to_pos)
			return
	if wall:
		_finish(wall["position"])
		return
	global_position = to_pos
	_travelled += step.length()
	if _travelled >= max_distance:
		_finish(global_position)


func _apply(t: Node3D, at: Vector3) -> void:
	hit.emit(t, at)
	if explode_radius > 0.0:
		return   # explosion damage handled in _finish
	if damage:
		var d := _copy_damage()
		d.direction = velocity.normalized()
		t.call("take_damage", d)
	if not _spell:
		Vfx.burst(at, color, 8, 3.0, 0.2, 0.3)


func _copy_damage() -> DamageInfo:
	var d := DamageInfo.make(damage.amount, damage.type, damage.source)
	d.is_crit = damage.is_crit
	d.knockback = damage.knockback
	d.skill_id = damage.skill_id
	d.with_status(damage.status, damage.status_chance, damage.status_duration, damage.status_power)
	return d


func _finish(at: Vector3) -> void:
	if _dead:
		return
	_dead = true
	if _spell:
		SpellFx.projectile_impact(_kind, at, color, explode_radius)
	elif explode_radius > 0.0:
		Vfx.burst(at, color, 30, 7.0, 0.4, 0.5)
		Vfx.ring(at, color, explode_radius, 0.4)
	if explode_radius > 0.0:
		if damage:
			for t in CombatMath.overlap_sphere(get_world_3d(), at, explode_radius, hit_mask):
				if t.has_method("take_damage"):
					var d := _copy_damage()
					d.direction = (t.global_position - at).normalized()
					t.call("take_damage", d)
	if on_impact.is_valid():
		on_impact.call(at)
	_release_trails()
	queue_free()


## Spell trails (world-space particles) outlive the projectile and fade out.
func _release_trails() -> void:
	var root := Vfx.scene()
	if not _spell or root == null:
		return
	for c in get_children():
		var p := c as CPUParticles3D
		if p == null or p.one_shot:
			continue
		p.reparent(root)
		p.emitting = false
		var tw := p.create_tween()
		tw.tween_interval(p.lifetime + 0.1)
		tw.tween_callback(p.queue_free)
