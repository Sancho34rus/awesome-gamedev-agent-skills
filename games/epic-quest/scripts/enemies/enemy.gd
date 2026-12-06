class_name Enemy
extends CharacterBody3D
## Data-driven monster. Everything numeric comes from MonsterData; tiers
## (normal / strong / elite / rare) and level scale it.
## States: idle (wander) → alert → chase → attack (windup → strike → recover)
## plus hurt, disabled (stun/freeze), return (leash) and dead.

enum State { IDLE, ALERT, CHASE, ATTACK, HURT, RETURN, DEAD, SPAWN }

const TIER_NAMES: Array[String] = ["", "Сильный", "Элитный", "Редкий"]
const TIER_HP: Array[float] = [1.0, 1.7, 3.2, 5.0]
const TIER_DMG: Array[float] = [1.0, 1.25, 1.6, 1.9]
const TIER_SCALE: Array[float] = [1.0, 1.08, 1.22, 1.3]
const TIER_XP: Array[float] = [1.0, 1.6, 3.0, 5.0]
const TIER_COLORS: Array[Color] = [Color(1, 1, 1), Color(0.6, 0.85, 1.0), Color(0.75, 0.45, 1.0), Color(1.0, 0.75, 0.2)]
const RARE_PREFIX: Array[String] = ["Свирепый", "Древний", "Проклятый", "Яростный", "Каменный"]
const GRAVITY := 24.0
const PLAYER_MASK := 2

## Global monster pace (1.8.1): monsters run slower than the hero and swing in
## readable arcs, so the hero's own skills are seen, not just survived.
const RUN_PACE := 0.8
const WALK_PACE := 0.85
const WINDUP_PACE := 1.2
const COOLDOWN_PACE := 1.1

var data: MonsterData
var level := 1
var tier := 0
var max_hp := 100.0
var hp := 100.0
## Global toughness on top of the monster data (players asked for stronger mobs).
const BASE_HP_MULT := 1.3
const BASE_DMG_MULT := 1.2
var damage := 10.0
var armor := 0.0
var display_name := ""
var home := Vector3.ZERO
var wander_radius := 6.0
var ring_radius := 1.0
var state: State = State.IDLE
var model_root: Node3D
var anim: AnimationPlayer
var status: StatusEffects
var target: Node3D
var damage_buff := 1.0
var spawner: Node

var _state_time := 0.0
var _attack: Dictionary = {}
var _attack_cds: Dictionary = {}      ## attack index -> time remaining
var _struck := false
var _wander_target := Vector3.ZERO
var _wander_wait := 0.0
var _facing := Vector3.FORWARD
var _bar: MeshInstance3D
var _label: Label3D
var _chip := 1.0
var _bar_visible_until := 0.0
var _hit_anim_cd := 0.0
var _blocking_until := 0.0
var _telegraph: Node3D
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _current_loop := &""
var _meshes: Array[MeshInstance3D] = []
var _overlay: ShaderMaterial
var _hover := 0.0
var _aura: Node3D
var _think := 0.0
var last_drops: Array[ItemInstance] = []
var bonus_drop: StringName = &""   ## guaranteed extra item (e.g. a key) if the hero has none
var last_gold := 0
var hunt_radius := 0.0   ## farm dungeons: seek the hero from this far (0 = normal aggro range)

static var _bar_material: ShaderMaterial
static var _overlay_shader: Shader


func setup(p_data: MonsterData, p_level: int, p_tier: int, p_home: Vector3) -> void:
	data = p_data
	level = p_level
	tier = clampi(p_tier, 0, 3)
	home = p_home


## HP, damage and armor from data, level and tier (bosses add their own multipliers).
## Past level 70 heroes grow faster than a straight line (rank gear,
## legend talents, bestiary), so monsters get extra HP and damage. Damage
## grows faster than HP: high-level fights stay short but dangerous
## (HP ×1.12 / damage ×1.36 at 100, ×1.92 / ×3.76 at 300).
static func high_level_mult(lvl: int) -> float:
	return 1.0 + maxf(0.0, float(lvl - 70)) * 0.004


static func high_level_dmg_mult(lvl: int) -> float:
	return 1.0 + maxf(0.0, float(lvl - 70)) * 0.012


func compute_stats() -> void:
	var hl := high_level_mult(level)
	max_hp = (data.base_hp + data.hp_per_level * (level - 1)) * TIER_HP[tier] * Settings.enemy_hp_mult() * BASE_HP_MULT * hl
	hp = max_hp
	damage = (data.base_damage + data.damage_per_level * (level - 1)) * TIER_DMG[tier] * BASE_DMG_MULT * high_level_dmg_mult(level)
	armor = data.armor * (1.0 + level * 0.12)


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = 4
	collision_mask = 1 | 4
	floor_snap_length = 0.5
	if data == null:
		push_warning("Enemy without data")
		queue_free()
		return
	compute_stats()
	display_name = data.display_name
	if tier == 3:
		display_name = RARE_PREFIX[randi() % RARE_PREFIX.size()] + " " + data.display_name.to_lower()
	elif tier > 0:
		display_name = TIER_NAMES[tier] + " " + data.display_name.to_lower()
	var sc := TIER_SCALE[tier]
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = data.collision_radius * sc
	cap.height = maxf(data.collision_height * sc, cap.radius * 2.0 + 0.1)
	shape.shape = cap
	shape.position = Vector3(0, cap.height * 0.5, 0)
	add_child(shape)
	ring_radius = data.collision_radius * sc * 1.6
	status = StatusEffects.new()
	status.name = "Status"
	status.immune = data.is_boss
	add_child(status)
	_build_model(sc)
	Vfx.contact_shadow(self, data.collision_radius * sc * 1.5)
	_build_ui()
	_wander_target = home
	_wander_wait = randf_range(0.5, 3.0)
	_facing = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_apply_facing()
	_play_loop(_anim_name("idle"))


func _build_model(sc: float) -> void:
	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)
	var inst := ModelLibrary.instance(data.model_path)
	if inst == null:
		return
	model_root.add_child(inst)
	inst.scale = Vector3.ONE * data.model_scale * sc
	inst.rotation_degrees.y = data.model_rotation_y
	for hidden in data.hide_meshes:
		var h := inst.find_child(hidden, true, false)
		if h:
			h.queue_free()
	if data.uses_rig_library:
		anim = AnimationPlayer.new()
		anim.name = "AnimationPlayer"
		inst.add_child(anim)
		anim.add_animation_library(&"", ModelLibrary.rig_library())
		var sk := ModelLibrary.find_skeleton(inst)
		if sk:
			_attach_weapon(sk, &"handslot.r", data.weapon_model)
			_attach_weapon(sk, &"handslot.l", data.offhand_model)
	else:
		anim = ModelLibrary.find_anim_player(inst)
		if anim:
			for lib_name in anim.get_animation_library_list():
				ModelLibrary.set_loops(anim.get_animation_library(lib_name))
	if anim:
		anim.playback_default_blend_time = 0.15
	_meshes = ModelLibrary.meshes(inst)
	if _overlay_shader == null:
		_overlay_shader = load("res://assets/shaders/overlay_fx.gdshader")
	_overlay = ShaderMaterial.new()
	_overlay.shader = _overlay_shader
	_overlay.set_shader_parameter(&"flash", 0.0)
	if tier >= 2:
		_overlay.set_shader_parameter(&"rim", 0.9 if tier == 3 else 0.6)
		_overlay.set_shader_parameter(&"rim_color", TIER_COLORS[tier])
	# bosses and elites get glowing eyes (slimes a glowing core) in the tier colour
	var eye_glow := 0.0
	var eye_col := Color(1.0, 0.45, 0.1)
	if tier >= 2:
		eye_glow = 2.5 if tier == 3 else 1.4
		eye_col = TIER_COLORS[tier]
	elif data.family == &"dragon":
		eye_glow = 0.6
	for mi in _meshes:
		mi.material_overlay = _overlay
		if mi.mesh:
			var longest := mi.mesh.get_aabb().get_longest_axis_size()
			if longest > 0.001:
				mi.set_instance_shader_parameter(&"pattern_scale", 2.2 / longest)
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s) as StandardMaterial3D
				if m:
					mi.set_surface_override_material(s, ModelLibrary.creature_material(m, data.tint, data.tint_strength, data.family, eye_col, eye_glow))
	if tier >= 2:
		_aura = Vfx.emitter(self, TIER_COLORS[tier], 12, 0.25, 1.2, Vector3(0, 1.2, 0), Vector3(data.collision_radius, 0.2, data.collision_radius) * sc)
		if _aura:
			_aura.position = Vector3(0, 0.1, 0)


func _attach_weapon(sk: Skeleton3D, bone: StringName, path: String) -> void:
	if path == "" or sk.find_bone(bone) < 0:
		return
	var w := ModelLibrary.instance(path)
	if w == null:
		return
	var att := BoneAttachment3D.new()
	sk.add_child(att)
	att.bone_name = bone
	att.add_child(w)


func _build_ui() -> void:
	var h := data.health_bar_height * TIER_SCALE[tier]
	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = load("res://assets/shaders/hp_bar.gdshader")
	_bar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.3 if not data.is_boss else 3.0, 0.13 if not data.is_boss else 0.22)
	_bar.mesh = q
	_bar.material_override = _bar_material
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position = Vector3(0, h, 0)
	_bar.set_instance_shader_parameter(&"fill_color", Color(0.85, 0.15, 0.12) if tier < 3 else Color(1.0, 0.6, 0.1))
	_bar.visible = false
	add_child(_bar)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = false
	_label.pixel_size = 0.006
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = TIER_COLORS[tier]
	_label.text = "%s  [%d]" % [display_name, level]
	_label.position = Vector3(0, h + 0.28, 0)
	_label.visible = tier >= 2
	add_child(_label)


# ------------------------------------------------------------------ loop
## Monsters far from the hero (and not fighting) sleep: no AI, no physics,
## frozen animation. Keeps big maps with ~100 monsters cheap on phones.
const SLEEP_DISTANCE := 75.0
var _sleep_check := 0.0
var _asleep := false


func _sleep_tick(delta: float) -> bool:
	_sleep_check -= delta
	if _sleep_check > 0.0:
		return _asleep
	_sleep_check = 0.4 + randf() * 0.2
	var far := false
	if state == State.IDLE and not (self is Boss):
		var p := get_tree().get_first_node_in_group(&"player") as Node3D
		far = p != null and p.global_position.distance_squared_to(global_position) > SLEEP_DISTANCE * SLEEP_DISTANCE
	if far != _asleep:
		_asleep = far
		if anim:
			if far:
				anim.pause()
			elif anim.assigned_animation != &"":
				anim.play()
	return _asleep


func _physics_process(delta: float) -> void:
	if data == null:
		return
	if _sleep_tick(delta):
		return
	_state_time += delta
	_hit_anim_cd = maxf(_hit_anim_cd - delta, 0.0)
	for k in _attack_cds.keys():
		_attack_cds[k] = float(_attack_cds[k]) - delta
	_update_bar(delta)
	if state == State.DEAD:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	var disabled := status.is_disabled()
	if disabled and state != State.ATTACK:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		if anim:
			anim.speed_scale = 0.0 if status.has(&"freeze") else 0.3
		_gravity_and_move(delta)
		return
	if anim and not status.has(&"freeze"):
		anim.speed_scale = status.speed_mult() if state != State.ATTACK else 1.0
	match state:
		State.IDLE:
			_do_idle(delta)
		State.ALERT:
			_do_alert(delta)
		State.CHASE:
			_do_chase(delta)
		State.ATTACK:
			_do_attack(delta)
		State.HURT:
			_halt(delta)
			if _state_time > 0.35:
				_set_state(State.CHASE)
		State.RETURN:
			_do_return(delta)
		State.SPAWN:
			_halt(delta)
			if _state_time > 1.2:
				_set_state(State.IDLE)
	_gravity_and_move(delta)


func _gravity_and_move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -1.0
	move_and_slide()
	if global_position.y < -40.0:
		global_position = home + Vector3.UP * 2.0
		velocity = Vector3.ZERO


func _halt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 25.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 25.0 * delta)


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _can_see(p: Player) -> bool:
	return p != null and not p.is_dead() and not p.is_stealthed()


# ------------------------------------------------------------------ idle / wander
func _do_idle(delta: float) -> void:
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		var p := _player()
		if _can_see(p) and p.global_position.distance_to(global_position) < maxf(hunt_radius, data.aggro_range * (1.25 if tier >= 2 else 1.0)):
			engage(p)
			return
	var to := _wander_target - global_position
	to.y = 0.0
	if to.length() < 0.6:
		_halt(delta)
		_play_loop(_anim_name("idle"))
		_wander_wait -= delta
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(2.0, 5.5)
			var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.5, wander_radius)
			_wander_target = home + off
	else:
		_move_towards(to.normalized(), data.move_speed * WALK_PACE, delta)
		_play_loop(_anim_name("walk"), clampf(data.move_speed * WALK_PACE / 1.8, 0.7, 1.4))


func engage(p: Node3D) -> void:
	if state == State.DEAD or (state != State.IDLE and state != State.RETURN):
		target = p
		return
	target = p
	_set_state(State.ALERT)
	_face_towards(p.global_position)
	_play_action(_anim_name("taunt"), 1.3)
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 96
	mark.outline_size = 16
	mark.modulate = Color(1, 0.85, 0.2)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.pixel_size = 0.008
	add_child(mark)
	mark.position = Vector3(0, data.health_bar_height * TIER_SCALE[tier] + 0.7, 0)
	var tw := mark.create_tween()
	tw.tween_property(mark, "position:y", mark.position.y + 0.5, 0.6)
	tw.parallel().tween_property(mark, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.tween_callback(mark.queue_free)
	# call nearby pack members
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e != self and e is Enemy and (e as Enemy).state == State.IDLE and (e as Enemy).global_position.distance_to(global_position) < 9.0:
			(e as Enemy).engage(p)


func lose_target(_who: Node3D) -> void:
	if state in [State.CHASE, State.ALERT]:
		target = null
		_set_state(State.RETURN)


func _do_alert(delta: float) -> void:
	_halt(delta)
	if target:
		_face_towards(target.global_position, delta)
	if _state_time > 0.55:
		_set_state(State.CHASE)


# ------------------------------------------------------------------ chase
func _do_chase(delta: float) -> void:
	var p := target as Player
	if not _can_see(p) or global_position.distance_to(home) > data.leash_range:
		target = null
		_set_state(State.RETURN)
		return
	var to := p.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	# pick an attack that is ready and in range
	var choice := _choose_attack(dist)
	if choice >= 0:
		_start_attack(choice)
		return
	var keep := 0.0
	for a: Dictionary in data.attacks:
		keep = maxf(keep, float(a.get("keep_distance", 0.0)))
	var dir := to.normalized()
	if keep > 0.0 and dist < keep - 1.0:
		_move_towards(-dir, data.move_speed * WALK_PACE, delta)
		_face_towards(p.global_position, delta)
		_play_loop(_anim_name("walk"))
		return
	var min_range := 99.0
	for a2: Dictionary in data.attacks:
		if float(a2.get("mult", 0.0)) > 0.0:
			min_range = minf(min_range, float(a2.get("range", 2.0)))
	if dist > min_range * 0.8 or (keep > 0.0 and dist > keep):
		_move_towards(dir + _separation() * 0.6, data.run_speed * RUN_PACE * status.speed_mult(), delta)
		_play_loop(_anim_name("run"), clampf(data.run_speed * RUN_PACE / 4.5, 0.8, 1.4))
	else:
		_halt(delta)
		_face_towards(p.global_position, delta)
		_play_loop(_anim_name("idle"))


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e == self:
			continue
		var en := e as Node3D
		var d := global_position - en.global_position
		d.y = 0.0
		var l := d.length()
		if l < 1.6 and l > 0.01:
			push += d / l * (1.6 - l)
	return push


func _move_towards(dir: Vector3, speed: float, delta: float) -> void:
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = move_toward(velocity.x, dir.x * speed, 20.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 20.0 * delta)
	if dir.length() > 0.05:
		_face_dir(dir, delta)


func _face_towards(pos: Vector3, delta := 1.0) -> void:
	var d := pos - global_position
	d.y = 0.0
	if d.length() > 0.05:
		_face_dir(d.normalized(), delta)


func _face_dir(dir: Vector3, delta: float) -> void:
	_facing = CombatMath.turn_towards(_facing, dir, 10.0 * delta)
	_apply_facing()


func _apply_facing() -> void:
	if model_root:
		model_root.rotation.y = atan2(_facing.x, _facing.z)


func _do_return(delta: float) -> void:
	var to := home - global_position
	to.y = 0.0
	hp = minf(max_hp, hp + max_hp * 0.25 * delta)
	if to.length() < 1.0:
		_set_state(State.IDLE)
		status.clear()
		return
	_move_towards(to.normalized(), data.run_speed, delta)
	_play_loop(_anim_name("run"))
	if _state_time > 1.0:
		var p := _player()
		if _can_see(p) and p.global_position.distance_to(global_position) < maxf(hunt_radius, data.aggro_range * 0.6) and global_position.distance_to(home) < data.leash_range * 0.7:
			engage(p)


# ------------------------------------------------------------------ attacks
func _attack_allowed(a: Dictionary) -> bool:
	return true


func _choose_attack(dist: float) -> int:
	var best := -1
	var best_mult := -1.0
	for i in data.attacks.size():
		var a: Dictionary = data.attacks[i]
		if float(_attack_cds.get(i, 0.0)) > 0.0 or not _attack_allowed(a):
			continue
		var kind := String(a.get("kind", "melee"))
		var rng := float(a.get("range", 2.0))
		if kind == "buff":
			if _allies_near(float(a.get("radius", 8.0))) == 0:
				continue
		elif kind == "block":
			if dist > rng or randf() > 0.4:
				_attack_cds[i] = 1.5
				continue
		elif kind == "leap":
			if dist < 3.5 or dist > rng:
				continue
		elif dist > rng:
			continue
		# prefer stronger attacks when ready, basic as fallback
		var m := float(a.get("mult", 0.5)) + randf() * 0.4
		if m > best_mult:
			best_mult = m
			best = i
	return best


func _allies_near(r: float) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e != self and (e as Node3D).global_position.distance_to(global_position) < r:
			n += 1
	return n


func _start_attack(i: int) -> void:
	_attack = (data.attacks[i] as Dictionary).duplicate()
	_attack["_index"] = i
	# calmer pace: longer, readable wind-ups and a little more time between hits
	_attack["windup"] = float(_attack.get("windup", 0.5)) * WINDUP_PACE
	_attack_cds[i] = float(_attack.get("cooldown", 2.0)) * COOLDOWN_PACE
	_struck = false
	_set_state(State.ATTACK)
	velocity.x = 0.0
	velocity.z = 0.0
	var kind := String(_attack.get("kind", "melee"))
	var windup := float(_attack.get("windup", 0.5))
	var anim_name := StringName(_attack.get("anim", ""))
	var speed := 1.0
	if anim and anim.has_animation(anim_name):
		var len_s := anim.get_animation(anim_name).length
		# align the hit frame (≈45% of the clip) with the windup time
		speed = clampf(len_s * 0.45 / maxf(windup, 0.1), 0.6, 2.2)
	_play_action(anim_name, speed)
	if target:
		_face_towards(target.global_position)
	if bool(_attack.get("telegraph", false)) and target:
		var r := float(_attack.get("radius", 2.0))
		match kind:
			"leap", "aoe_target":
				_attack["_point"] = target.global_position
				_telegraph = Vfx.telegraph(target.global_position, r, windup)
			"aoe", "nova":
				_telegraph = Vfx.telegraph(global_position, r, windup)
			_:
				var p := global_position + _facing * float(_attack.get("range", 2.0)) * 0.6
				_telegraph = Vfx.telegraph(p, r, windup)
	elif kind == "aoe_target" and target:
		_attack["_point"] = target.global_position
	if kind == "leap":
		_leap_from = global_position
		_leap_to = _attack.get("_point", target.global_position if target else global_position)
		var back := (_leap_to - _leap_from)
		back.y = 0.0
		if back.length() > 1.5:
			_leap_to -= back.normalized() * 1.0
	if kind == "block":
		_blocking_until = _now() + float(_attack.get("duration", 1.5))
	_on_attack_started(kind)


func _on_attack_started(_kind: String) -> void:
	pass


func _do_attack(delta: float) -> void:
	var kind := String(_attack.get("kind", "melee"))
	var windup := float(_attack.get("windup", 0.5))
	if not _struck:
		if kind == "leap":
			var t := clampf(_state_time / windup, 0.0, 1.0)
			var p := _leap_from.lerp(_leap_to, t)
			p.y = lerpf(_leap_from.y, _leap_to.y, t) + sin(t * PI) * 2.5
			global_position = p
			velocity = Vector3.ZERO
		elif target and _state_time < windup * 0.7 and kind in ["melee", "projectile", "breath"]:
			_face_towards(target.global_position, delta * 0.6)
		_halt(delta)
		if _state_time >= windup:
			_struck = true
			if status.is_disabled():
				pass
			else:
				_strike(kind)
	else:
		_halt(delta)
		var recover := float(_attack.get("recover", 0.45))
		if kind == "block":
			recover = float(_attack.get("duration", 1.5))
		if _state_time >= windup + recover:
			_set_state(State.CHASE)


func _hit_info(mult: float, a: Dictionary) -> DamageInfo:
	var info := DamageInfo.make(damage * mult * damage_buff * randf_range(0.9, 1.1) * Bestiary.defense_mult(data.family), data.damage_type, self)
	var st := StringName(a.get("status", ""))
	if st != &"":
		info.with_status(st, float(a.get("status_chance", 0.4)), float(a.get("status_duration", 2.0 if st != &"stun" else 1.0)), float(a.get("status_power", 0.3)))
	info.knockback = float(a.get("knockback", 2.0 if mult >= 1.5 else 0.0))
	return info


func _strike(kind: String) -> void:
	var mult := float(_attack.get("mult", 1.0))
	var r := float(_attack.get("radius", 1.5))
	var rng := float(_attack.get("range", 2.0))
	match kind:
		"melee":
			var center := global_position + _facing * rng * 0.55
			_damage_area(center, r, mult)
			Vfx.slash(global_position + Vector3.UP * data.collision_height * 0.5, _facing, Color(1, 0.85, 0.7), r * 1.2, 120.0, randf_range(-25.0, 25.0))
			Audio.play_at(&"swing" if mult < 1.5 else &"swing_heavy", global_position, 0.1, -4.0)
			if mult >= 1.5:
				Vfx.burst(center, Color(0.75, 0.65, 0.5), 18, 4.0, 0.3, 0.5)
		"leap", "aoe", "nova":
			var c := global_position
			_damage_area(c, r, mult)
			var col := CombatMath.element_color(data.damage_type) if data.damage_type != &"physical" else Color(0.85, 0.75, 0.55)
			Vfx.ring(c, col, r, 0.5)
			Vfx.burst(c + Vector3.UP * 0.2, col, 30, 6.0, 0.35, 0.6)
			Audio.play_at(&"slam", c, 0.1, -2.0)
			var p := _player()
			if p and p.global_position.distance_to(c) < r * 3.0:
				p.shake(0.25)
		"aoe_target":
			var c2: Vector3 = _attack.get("_point", global_position)
			_damage_area(c2, r, mult)
			var col2 := CombatMath.element_color(data.damage_type)
			Vfx.pillar(c2, col2, r * 0.7, 5.0, 0.7)
			Vfx.burst(c2 + Vector3.UP * 0.2, col2, 26, 5.0, 0.3, 0.6)
			Audio.play_at(&"cast_heavy", c2, 0.1, -3.0)
		"projectile":
			if target:
				var from := global_position + Vector3.UP * data.collision_height * 0.6 + _facing * data.collision_radius
				var dir := (target.global_position + Vector3.UP * 1.0 - from).normalized()
				var col3: Color = _attack.get("color", CombatMath.element_color(data.damage_type))
				var pr := Projectile.spawn(from, dir, float(_attack.get("speed", 12.0)), _hit_info(mult, _attack), PLAYER_MASK, col3, &"orb")
				pr.max_distance = rng * 1.6
				Audio.play_at(&"cast", from, 0.1, -4.0)
		"buff":
			Vfx.ring(global_position, Color(1, 0.4, 0.2), r, 0.6)
			Audio.play_at(&"roar", global_position, 0.1, -2.0)
			for e in get_tree().get_nodes_in_group(&"enemies"):
				var en := e as Enemy
				if en and en.global_position.distance_to(global_position) < r:
					en.apply_rage(8.0)
		"block":
			pass
		_:
			_strike_special(kind, mult, r, rng)


func _strike_special(_kind: String, _mult: float, _r: float, _rng: float) -> void:
	pass


func _damage_area(center: Vector3, r: float, mult: float) -> void:
	for t in CombatMath.overlap_sphere(get_world_3d(), center + Vector3.UP * 0.8, r, PLAYER_MASK):
		if t.has_method("take_damage"):
			var info := _hit_info(mult, _attack)
			info.direction = (t.global_position - global_position).normalized()
			t.call("take_damage", info)


func apply_rage(duration: float) -> void:
	damage_buff = 1.3
	Vfx.burst(global_position + Vector3.UP, Color(1, 0.3, 0.2), 14, 3.0, 0.25, 0.5, 2.0)
	get_tree().create_timer(duration).timeout.connect(func() -> void: damage_buff = 1.0)


# ------------------------------------------------------------------ damage
func is_dead() -> bool:
	return state == State.DEAD


func apply_status(s: StringName, dur: float, power: float, source: Node3D, base: float) -> void:
	if state != State.DEAD:
		status.apply(s, dur, power, source, base)


func take_damage(info: DamageInfo) -> void:
	if state == State.DEAD:
		return
	# leashed and running home: evade instead of being stun-locked by re-engages
	if state == State.RETURN and global_position.distance_to(home) > data.leash_range * 0.7:
		if not info.is_dot:
			Vfx.damage_number(global_position + Vector3.UP * (data.health_bar_height * TIER_SCALE[tier] * 0.85), "Уклонение", Color(0.8, 0.9, 1.0))
		return
	var resist := float(data.resistances.get(info.type, data.resistances.get(String(info.type), 0.0)))
	var amount := CombatMath.mitigate(info.amount, info.type, armor, resist, level)
	if _now() < _blocking_until and not info.is_dot:
		var to_src := (info.source.global_position - global_position) if is_instance_valid(info.source) else -_facing
		if _facing.dot(to_src.normalized()) > 0.2:
			amount *= 0.2
			Audio.play_at(&"shield_hit", global_position, 0.1, -2.0)
			Vfx.burst(global_position + Vector3.UP * 1.2 + _facing * 0.5, Color(1, 0.9, 0.6), 10, 4.0, 0.12, 0.25)
	amount = _modify_incoming(amount, info)
	if is_instance_valid(info.source) and info.source is Player:
		amount *= Bestiary.damage_bonus(data.family)
	amount = maxf(1.0, round(amount))
	hp -= amount
	_bar_visible_until = _now() + 6.0
	if Settings.damage_numbers:
		var col := CombatMath.element_color(info.type)
		if info.is_crit:
			col = Color(1.0, 0.85, 0.2)
		var txt := str(int(amount)) + ("!" if info.is_crit else "")
		Vfx.damage_number(global_position + Vector3.UP * (data.health_bar_height * TIER_SCALE[tier] * 0.85), txt, col, info.is_crit)
	if is_instance_valid(info.source) and info.source.has_method("on_damage_dealt"):
		info.source.call("on_damage_dealt", amount)
	if not info.is_dot:
		_flash()
		Audio.play_at(data.hit_sound, global_position, 0.12, -3.0)
		Vfx.burst(global_position + Vector3.UP * data.collision_height * 0.55, _blood_color(), 8, 3.5, 0.14, 0.35)
		if info.status != &"" and randf() < info.status_chance:
			status.apply(info.status, info.status_duration, info.status_power, info.source, info.amount)
		if info.knockback > 0.0 and not data.is_boss:
			var kb := info.direction
			kb.y = 0.0
			velocity += kb.normalized() * info.knockback / (1.0 + tier * 0.5)
		if is_instance_valid(info.source) and (state == State.IDLE or state == State.RETURN):
			engage(info.source)
		elif is_instance_valid(info.source) and info.source.is_in_group(&"player"):
			target = info.source
		# stagger: normal monsters flinch on bigger hits
		if state != State.ATTACK and tier < 2 and not data.is_boss and _hit_anim_cd <= 0.0 and (info.is_crit or amount > max_hp * 0.15):
			_hit_anim_cd = 1.2
			_play_action(_anim_name("hit"), 1.3)
			_set_state(State.HURT)
	if hp <= 0.0:
		die(info.source)


func _modify_incoming(amount: float, _info: DamageInfo) -> float:
	return amount


func _blood_color() -> Color:
	match data.family:
		&"slime":
			return data.tint if data.tint_strength > 0.0 else Color(0.5, 0.95, 0.4)
		&"skeleton":
			return Color(0.9, 0.88, 0.8)
		&"dragon":
			return Color(1.0, 0.5, 0.15)
	return Color(0.75, 0.1, 0.08)


func _flash() -> void:
	if _overlay == null:
		return
	_overlay.set_shader_parameter(&"flash", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _overlay.set_shader_parameter(&"flash", v), 1.0, 0.0, 0.18)


func die(killer: Node3D) -> void:
	if state == State.DEAD:
		return
	_set_state(State.DEAD)
	hp = 0.0
	remove_from_group(&"enemies")
	collision_layer = 0
	collision_mask = 1
	status.clear()
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	var death_anim := _anim_name("death")
	if anim and death_anim != &"" and anim.has_animation(death_anim):
		_play_action(death_anim, 1.0)
	elif model_root:
		# models without a death clip (wolves) keel over onto their side
		if anim:
			anim.pause()
		var tw0 := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw0.tween_property(model_root, "rotation:z", deg_to_rad(88.0), 0.45)
	Audio.play_at(&"enemy_death", global_position, 0.1, -4.0)
	_bar.visible = false
	_label.visible = false
	if _aura:
		_aura.queue_free()
	var xp := int(data.xp * TIER_XP[tier] * (1.0 + (level - 1) * 0.08) * 1.15)
	GameState.add_xp(xp)
	GameState.kills += 1
	Bestiary.record_kill(data.id, data.family)
	Vfx.damage_number(global_position + Vector3.UP * (data.health_bar_height + 0.4), "+%d опыта" % xp, Color(0.75, 0.55, 1.0))
	EventBus.enemy_killed.emit(data.id, data.family, global_position, level, tier)
	_drop_loot()
	_on_died()
	if spawner and spawner.has_method("on_enemy_died"):
		spawner.call("on_enemy_died", self)
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(self, "position:y", position.y - 2.0, 1.5)
	tw.tween_callback(queue_free)


func _on_died() -> void:
	pass


func _drop_loot() -> void:
	var stats := GameState.get_stats()
	var result := LootGenerator.roll_table(data.loot_table, level, tier, float(stats.get(Stats.MAGIC_FIND, 0.0)), float(stats.get(Stats.GOLD_FIND, 0.0)), data.gold)
	var origin := global_position + Vector3.UP * 0.8
	last_gold = int(result["gold"])
	if last_gold > 0:
		LootDrop.spawn_gold(origin, last_gold)
	if bonus_drop != &"" and GameState.inventory.count(bonus_drop) == 0:
		var key := ItemInstance.make(bonus_drop, 1)
		if key:
			result["items"].append(key)
	for it: ItemInstance in result["items"]:
		last_drops.append(it)
		LootDrop.spawn_item(origin, it)


# ------------------------------------------------------------------ visuals
func _anim_name(key: String) -> StringName:
	return StringName(data.anims.get(key, ""))


func _play_loop(anim_name: StringName, speed := 1.0) -> void:
	if anim == null or anim_name == &"" or not anim.has_animation(anim_name):
		return
	if _current_loop == anim_name and anim.is_playing():
		return
	if state == State.ATTACK or state == State.DEAD:
		return
	if state in [State.HURT, State.ALERT, State.SPAWN] and anim.is_playing() and anim.current_animation_position < anim.current_animation_length * 0.9:
		return
	_current_loop = anim_name
	anim.play(anim_name, 0.2, speed)


func _play_action(anim_name: StringName, speed := 1.0) -> void:
	if anim == null or anim_name == &"" or not anim.has_animation(anim_name):
		return
	_current_loop = &""
	anim.play(anim_name, 0.1, speed)
	anim.seek(0.0, true)


func _update_bar(delta: float) -> void:
	if _bar == null:
		return
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	_chip = move_toward(_chip, ratio, delta * 0.6) if _chip > ratio else ratio
	var p := _player()
	var targeted := p != null and p.combat != null and p.combat.target == self
	var show := state != State.DEAD and (targeted or _now() < _bar_visible_until or ratio < 1.0 or tier >= 2)
	_bar.visible = show and not data.is_boss
	_label.visible = state != State.DEAD and (tier >= 2 or targeted) and not data.is_boss
	if _bar.visible:
		_bar.set_instance_shader_parameter(&"ratio", ratio)
		_bar.set_instance_shader_parameter(&"chip", _chip)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
