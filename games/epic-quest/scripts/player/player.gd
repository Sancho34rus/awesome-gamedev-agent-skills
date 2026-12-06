class_name Player
extends CharacterBody3D
## Third-person hero controller: movement, jump, dodge, damage, death,
## buffs and the physical side of skills (dash / leap / blink).
## Combat decisions live in PlayerCombat, visuals in HeroModel.

enum State { NORMAL, DODGE, DASH, LEAP, DEAD }

const GRAVITY := 24.0
const JUMP_VELOCITY := 8.6
const BASE_SPEED := 6.0
const DODGE_SPEED := 13.0
const DODGE_TIME := 0.42
const DODGE_COST := 0.0
const DODGE_COOLDOWN := 0.65
const TURN_SPEED := 14.0

var model: HeroModel
var camera_rig: CameraRig
var status: StatusEffects
var combat: PlayerCombat
var auto_hunt: AutoHunt
var click_mover: ClickMover
var state: State = State.NORMAL
var spawn_point := Vector3.ZERO
var invulnerable_until := 0.0
var stealth_until := 0.0
var in_combat_until := 0.0

var _facing := Vector3.FORWARD
var _state_time := 0.0
var _move_dir := Vector3.ZERO
var _dash_velocity := Vector3.ZERO
var _dash_time := 0.0
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_duration := 0.5
var _dodge_cd := 0.0
var _was_on_floor := true
var _step_timer := 0.0
var _last_safe := Vector3.ZERO
var _safe_timer := 0.0
var _buffs: Dictionary = {}        ## id -> {time, stats, fx}
var _regen_acc := 0.0
var _interact_target: Node3D
var _stealthed_visual := false


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.9
	shape.shape = cap
	shape.position = Vector3(0, 0.95, 0)
	add_child(shape)

	model = HeroModel.new()
	model.name = "HeroModel"
	add_child(model)
	model.scale = Vector3.ONE * 0.82
	model.build(GameState.appearance, GameState.class_id, GameState.equipment)
	Vfx.contact_shadow(self, 0.75)

	status = StatusEffects.new()
	status.name = "Status"
	add_child(status)

	combat = PlayerCombat.new()
	combat.name = "Combat"
	add_child(combat)

	auto_hunt = AutoHunt.new()
	auto_hunt.name = "AutoHunt"
	add_child(auto_hunt)
	click_mover = ClickMover.new()
	click_mover.name = "ClickMover"
	add_child(click_mover)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = self
	add_child(camera_rig)

	EventBus.equipment_changed.connect(_on_equipment_changed)
	EventBus.level_up.connect(_on_level_up)
	SaveManager.position_provider = func() -> Vector3: return global_position
	_last_safe = global_position
	apply_blessings(false)
	if GameState.hp <= 0.0:
		GameState.hp = GameState.get_stat(Stats.MAX_HP)
	_emit_resources()


## Turns the saved town blessings (GameState.blessings: id -> seconds left)
## into live buffs. announce=false on load so the screen is not spammed.
func apply_blessings(announce := true) -> void:
	for id: StringName in GameState.blessings.keys():
		var left := float(GameState.blessings[id])
		if not Blessings.is_blessing(id) or left <= 0.0:
			GameState.blessings.erase(id)
			continue
		add_buff(id, Blessings.stats_for(id), left, Blessings.DEFS[id]["color"], announce)


## Grants one blessing for a full hour (refreshes the timer and the bonus).
func bless(id: StringName) -> void:
	if not Blessings.is_blessing(id):
		return
	GameState.blessings[id] = Blessings.DURATION
	add_buff(id, Blessings.stats_for(id), Blessings.DURATION, Blessings.DEFS[id]["color"])
	Vfx.pillar(global_position, Blessings.DEFS[id]["color"], 1.0, 5.0, 0.9)


func place_at(pos: Vector3, yaw_deg: float) -> void:
	global_position = pos
	_last_safe = pos
	rotation = Vector3.ZERO
	_facing = Vector3(-sin(deg_to_rad(yaw_deg)), 0, -cos(deg_to_rad(yaw_deg)))
	model.rotation.y = atan2(_facing.x, _facing.z)
	camera_rig.snap_behind(yaw_deg)


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	_state_time += delta
	_dodge_cd = maxf(_dodge_cd - delta, 0.0)
	_tick_buffs(delta)
	_regen(delta)
	match state:
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			velocity.y -= GRAVITY * delta
			move_and_slide()
			return
		State.DODGE:
			_process_dodge(delta)
		State.DASH:
			_process_dash(delta)
		State.LEAP:
			_process_leap(delta)
		_:
			_process_normal(delta)
	_post_move(delta)


func _process_normal(delta: float) -> void:
	var input := InputState.move_vector()
	var disabled := status.is_disabled()
	if disabled:
		input = Vector2.ZERO
	var cam_f := camera_rig.flat_forward()
	var cam_r := camera_rig.flat_right()
	_move_dir = (cam_r * input.x - cam_f * input.y)
	if _move_dir.length() > 1.0:
		_move_dir = _move_dir.normalized()
	if input.length() < 0.05 and not disabled and click_mover.move_dir.length() > 0.1:
		_move_dir = click_mover.move_dir   # mouse order (Lineage-2 controls)
		input = Vector2(0.0, -1.0)
	elif input.length() < 0.05 and not disabled and auto_hunt.move_dir.length() > 0.1:
		_move_dir = auto_hunt.move_dir   # auto-hunt walks the hero
		input = Vector2(0.0, -1.0)
	var speed := move_speed()
	var acting := combat.is_attacking()
	if acting:
		speed *= combat.move_penalty()
	var target_vel := _move_dir * speed
	var accel := 40.0 if is_on_floor() else 12.0
	velocity.x = move_toward(velocity.x, target_vel.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif not disabled and not acting and InputState.action_pressed(&"jump"):
		velocity.y = JUMP_VELOCITY
		model.play_action(&"Jump_Start", 1.4)
		Audio.play_at(&"equip", global_position, 0.1, -8.0)
	if not disabled and InputState.action_pressed(&"dodge"):
		start_dodge()
	# facing
	if acting:
		_face(combat.aim_direction(), delta, 2.0)
	elif _move_dir.length() > 0.1:
		_face(_move_dir, delta)
	_update_locomotion_anim(input.length())


func _face(dir: Vector3, delta: float, mult := 1.0) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	_facing = CombatMath.turn_towards(_facing, dir, TURN_SPEED * mult * delta)
	model.rotation.y = atan2(_facing.x, _facing.z)


func face_now(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	_facing = dir.normalized()
	model.rotation.y = atan2(_facing.x, _facing.z)


func _update_locomotion_anim(input_len: float) -> void:
	if model.is_in_action():
		return
	var cd := GameState.class_data()
	if not is_on_floor():
		model.play_loop(&"Jump_Idle", 0.2)
		return
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if hspeed > 0.4 and input_len > 0.05:
		if input_len < 0.55:
			model.play_loop(cd.walk_anim if cd else &"Walking_A", 0.2, clampf(hspeed / 2.6, 0.6, 1.6))
		else:
			model.play_loop(cd.run_anim if cd else &"Running_A", 0.15, clampf(hspeed / 6.0, 0.8, 1.5))
	else:
		var idle := (cd.combat_idle_anim if cd else &"Idle") if is_in_combat() else (cd.idle_anim if cd else &"Idle")
		model.play_loop(idle, 0.25)


func _post_move(delta: float) -> void:
	move_and_slide()
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and state == State.NORMAL:
		model.play_action(&"Jump_Land", 1.6)
		Audio.play_at(&"footstep", global_position, 0.1, -4.0)
	_was_on_floor = on_floor
	# footsteps
	if on_floor and Vector2(velocity.x, velocity.z).length() > 3.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.34
			Audio.play_at(&"footstep", global_position, 0.12, -10.0)
	# remember safe ground, recover from falling out of the world
	_safe_timer -= delta
	if on_floor and _safe_timer <= 0.0:
		_safe_timer = 1.0
		_last_safe = global_position
	if global_position.y < -40.0:
		global_position = _last_safe + Vector3.UP
		velocity = Vector3.ZERO
	_update_interact()
	_update_stealth_visual()


# ------------------------------------------------------------------ dodge / dash / leap
func start_dodge() -> void:
	if state != State.NORMAL or _dodge_cd > 0.0 or not is_on_floor():
		return
	var dir := _move_dir if _move_dir.length() > 0.1 else -_facing
	dir.y = 0.0
	dir = dir.normalized()
	combat.cancel()
	click_mover.cancel()
	state = State.DODGE
	_state_time = 0.0
	_dodge_cd = DODGE_COOLDOWN
	_dash_velocity = dir * DODGE_SPEED
	invulnerable_until = _now() + DODGE_TIME * 0.85
	# pick the roll animation matching the dodge direction relative to facing
	var local := dir.rotated(Vector3.UP, -atan2(_facing.x, _facing.z))
	# the roll is a forward roll: forward and sideways dodges turn the body
	# into the roll (only visually, the hero keeps facing the target);
	# straight back is a hop back
	var anim := &"Dodge_Forward"
	if local.z < 0.0 and absf(local.z) >= absf(local.x):
		anim = &"Dodge_Backward"
	else:
		model.rotation.y = atan2(dir.x, dir.z)
		if absf(local.x) > absf(local.z):
			anim = &"Dodge_Left" if local.x > 0.0 else &"Dodge_Right"
	# fit the whole clip into the dodge (slightly longer, it ends in a stand)
	var rate := 1.5
	if model.has_anim(anim):
		rate = clampf(model.anim.get_animation(anim).length / (DODGE_TIME + 0.12), 1.0, 3.0)
	model.play_action(anim, rate)
	Audio.play_at(&"dash", global_position, 0.1, -6.0)
	Vfx.burst(global_position + Vector3.UP * 0.2, Color(0.85, 0.8, 0.7), 10, 2.0, 0.3, 0.5, -1.0)


func _process_dodge(delta: float) -> void:
	var t := _state_time / DODGE_TIME
	velocity.x = _dash_velocity.x * (1.0 - t * 0.6)
	velocity.z = _dash_velocity.z * (1.0 - t * 0.6)
	velocity.y -= GRAVITY * delta
	if _state_time >= DODGE_TIME:
		state = State.NORMAL
		model.cancel_action()
		model.rotation.y = atan2(_facing.x, _facing.z)


## Moves the hero quickly along `dir`. time = 0 teleports (blink). Returns the end position.
func dash_to(dir: Vector3, dist: float, time: float) -> Vector3:
	dir.y = 0.0
	dir = dir.normalized()
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist, 1)
	var hit := space.intersect_ray(q)
	var safe_dist := dist
	if hit:
		safe_dist = maxf(0.0, from.distance_to(hit["position"]) - 0.6)
	invulnerable_until = maxf(invulnerable_until, _now() + maxf(time, 0.1) + 0.1)
	face_now(dir if dist >= 0.0 else -dir)
	if time <= 0.0:
		var end := global_position + dir * safe_dist
		end.y = CombatMath.ground_height(get_world_3d(), end, end.y)
		global_position = end
		velocity = Vector3.ZERO
		return end
	state = State.DASH
	_state_time = 0.0
	_dash_time = time
	_dash_velocity = dir * (safe_dist / time)
	return global_position + dir * safe_dist


func _process_dash(_delta: float) -> void:
	velocity = Vector3(_dash_velocity.x, -2.0, _dash_velocity.z)
	if _state_time >= _dash_time:
		state = State.NORMAL
		velocity = Vector3(_dash_velocity.x * 0.15, 0.0, _dash_velocity.z * 0.15)


func leap_to(dest: Vector3, time: float) -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, dest + Vector3.UP, 1))
	if hit:
		dest = (hit["position"] as Vector3) - (dest - global_position).normalized() * 0.8
	dest.y = CombatMath.ground_height(get_world_3d(), dest, global_position.y)
	state = State.LEAP
	_state_time = 0.0
	_leap_from = global_position
	_leap_to = dest
	_leap_duration = maxf(time, 0.2)
	invulnerable_until = maxf(invulnerable_until, _now() + time)
	face_now(dest - global_position)


func _process_leap(_delta: float) -> void:
	var t := clampf(_state_time / _leap_duration, 0.0, 1.0)
	var p := _leap_from.lerp(_leap_to, t)
	p.y += sin(t * PI) * clampf(_leap_from.distance_to(_leap_to) * 0.35, 1.5, 4.0)
	velocity = Vector3.ZERO
	global_position = p
	if t >= 1.0:
		state = State.NORMAL


# ------------------------------------------------------------------ stats / resources
func move_speed() -> float:
	var s := BASE_SPEED * (1.0 + GameState.get_stat(Stats.MOVE_SPEED))
	return s * status.speed_mult()


func is_dead() -> bool:
	return state == State.DEAD


func is_in_combat() -> bool:
	return _now() < in_combat_until


func is_stealthed() -> bool:
	return _now() < stealth_until


func mark_combat() -> void:
	in_combat_until = _now() + 6.0


func enter_stealth(duration: float) -> void:
	stealth_until = _now() + duration
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e.has_method("lose_target"):
			e.call("lose_target", self)


func break_stealth() -> void:
	stealth_until = 0.0


func _update_stealth_visual() -> void:
	var s := is_stealthed()
	if s == _stealthed_visual:
		return
	_stealthed_visual = s
	for mi in ModelLibrary.meshes(model):
		mi.transparency = 0.65 if s else 0.0


func _regen(delta: float) -> void:
	if state == State.DEAD:
		return
	_regen_acc += delta
	if _regen_acc < 0.25:
		return
	var dt := _regen_acc
	_regen_acc = 0.0
	var out_of_combat := 1.0 if is_in_combat() else 4.0
	var max_hp := GameState.get_stat(Stats.MAX_HP)
	var max_mp := GameState.get_stat(Stats.MAX_MP)
	var hp0 := GameState.hp
	var mp0 := GameState.mp
	GameState.hp = minf(max_hp, GameState.hp + GameState.get_stat(Stats.HP_REGEN) * out_of_combat * dt)
	GameState.mp = minf(max_mp, GameState.mp + (GameState.get_stat(Stats.MP_REGEN) * 1.5 + max_mp * 0.01) * out_of_combat * dt)
	if not is_equal_approx(hp0, GameState.hp) or not is_equal_approx(mp0, GameState.mp):
		_emit_resources()


func _emit_resources() -> void:
	EventBus.player_hp_changed.emit(GameState.hp, GameState.get_stat(Stats.MAX_HP))
	EventBus.player_mp_changed.emit(GameState.mp, GameState.get_stat(Stats.MAX_MP))


func spend_mana(amount: float) -> bool:
	if GameState.mp < amount:
		return false
	GameState.mp -= amount
	_emit_resources()
	return true


func heal(amount: float, show_number := true) -> void:
	if state == State.DEAD or amount <= 0.0:
		return
	var max_hp := GameState.get_stat(Stats.MAX_HP)
	var before := GameState.hp
	GameState.hp = minf(max_hp, GameState.hp + amount)
	if show_number and GameState.hp - before >= 1.0:
		Vfx.damage_number(global_position + Vector3.UP * 2.2, "+%d" % int(GameState.hp - before), Color(0.4, 1.0, 0.45))
	_emit_resources()


func heal_percent(p: float) -> void:
	heal(GameState.get_stat(Stats.MAX_HP) * p)
	Vfx.burst(global_position + Vector3.UP, Color(0.4, 1.0, 0.5), 20, 2.5, 0.25, 0.8, 1.5)


func restore_mana(amount: float) -> void:
	GameState.mp = minf(GameState.get_stat(Stats.MAX_MP), GameState.mp + amount)
	_emit_resources()


## Life steal hook called by PlayerCombat when our hits land.
func on_damage_dealt(amount: float) -> void:
	mark_combat()
	var ls := GameState.get_stat(Stats.LIFESTEAL)
	if ls > 0.0:
		heal(amount * ls, false)


# ------------------------------------------------------------------ damage
func take_damage(info: DamageInfo) -> void:
	if state == State.DEAD:
		return
	mark_combat()
	if not info.is_dot and _now() < invulnerable_until:
		Vfx.damage_number(global_position + Vector3.UP * 2.0, "Уклонение", Color(0.8, 0.9, 1.0))
		return
	if not info.is_dot and randf() < GameState.get_stat(Stats.DODGE):
		Vfx.damage_number(global_position + Vector3.UP * 2.0, "Уклонение", Color(0.8, 0.9, 1.0))
		return
	var stats := GameState.get_stats()
	var amount := CombatMath.mitigate(info.amount * Settings.enemy_damage_mult(), info.type, float(stats.get(Stats.ARMOR, 0.0)), CombatMath.player_resist(info.type, stats), GameState.level)
	if combat.is_blocking():
		amount *= 0.35
	amount = maxf(1.0, round(amount))
	GameState.hp -= amount
	EventBus.damage_number.emit(global_position + Vector3.UP * 2.0, int(amount), info.is_crit, info.type, true)
	if Settings.damage_numbers:
		Vfx.damage_number(global_position + Vector3.UP * 2.0, str(int(amount)), Color(1.0, 0.3, 0.25), info.is_crit)
	if not info.is_dot:
		Vfx.flash(model, Color(1, 0.25, 0.2), 0.7)
		Audio.play_at(&"player_hurt", global_position, 0.1, -3.0)
		camera_rig.add_trauma(clampf(amount / maxf(GameState.get_stat(Stats.MAX_HP), 1.0) * 2.5, 0.12, 0.6))
		if info.status != &"" and randf() < info.status_chance:
			status.apply(info.status, info.status_duration, info.status_power, info.source, info.amount)
		if info.knockback > 0.0 and state == State.NORMAL:
			var kb := info.direction
			kb.y = 0.0
			velocity += kb.normalized() * info.knockback + Vector3.UP * minf(info.knockback * 0.4, 4.0)
		if amount > GameState.get_stat(Stats.MAX_HP) * 0.08:
			Settings.vibrate(40)
		if amount > GameState.get_stat(Stats.MAX_HP) * 0.12 and not combat.is_attacking() and state == State.NORMAL:
			model.play_action(&"Hit_A" if randf() < 0.5 else &"Hit_B", 1.4)
	_emit_resources()
	if GameState.hp <= 0.0:
		die()


func apply_status(s: StringName, dur: float, power: float, source: Node3D, base: float) -> void:
	status.apply(s, dur, power, source, base)


func die() -> void:
	if state == State.DEAD:
		return
	GameState.hp = 0.0
	state = State.DEAD
	combat.cancel()
	status.clear()
	model.cancel_action()
	model.play_action(&"Death_A", 1.0)
	Audio.play(&"player_hurt", 0.0, 0.0)
	EventBus.player_died.emit()
	_emit_resources()


func respawn(at: Vector3) -> void:
	state = State.NORMAL
	GameState.hp = GameState.get_stat(Stats.MAX_HP)
	GameState.mp = GameState.get_stat(Stats.MAX_MP)
	global_position = at
	velocity = Vector3.ZERO
	model.cancel_action()
	model.play_action(&"Spawn_Ground", 1.0)
	invulnerable_until = _now() + 3.0
	Vfx.pillar(at, Color(1, 0.9, 0.5), 1.2, 6.0, 1.0)
	EventBus.player_respawned.emit()
	_emit_resources()


# ------------------------------------------------------------------ buffs
func add_buff(id: StringName, stats: Dictionary, duration: float, color: Color, announce := true) -> void:
	if _buffs.has(id):
		var old: Dictionary = _buffs[id]
		var old_fx: Node = old.get("fx")
		if is_instance_valid(old_fx):
			old_fx.queue_free()
	var fx: Node = null if Blessings.is_blessing(id) else Vfx.emitter(self, color, 14, 0.18, 0.9, Vector3(0, 1.4, 0), Vector3(0.5, 0.9, 0.5))
	if fx:
		fx.position = Vector3(0, 1.0, 0)
	_buffs[id] = {"time": duration, "stats": stats, "fx": fx, "color": color}
	_rebuild_buffs()
	if announce:
		EventBus.notify.emit(_buff_name(id), color)


func _buff_name(id: StringName) -> String:
	if Blessings.is_blessing(id):
		return Blessings.display_name(id)
	var cd := GameState.class_data()
	if cd:
		for s in cd.skills:
			if s.id == id:
				return s.display_name
	var it := GameDB.get_item(id)
	return it.display_name if it else String(id)


func has_buff(id: StringName) -> bool:
	return _buffs.has(id)


func buff_list() -> Array:
	var out := []
	for id in _buffs:
		out.append({"id": id, "time": float(_buffs[id]["time"]), "name": _buff_name(id), "color": _buffs[id].get("color", Color.WHITE), "icon": _buff_icon(id)})
	return out


## Procedural icon (IconPainter id) shown for a buff in the HUD.
func _buff_icon(id: StringName) -> StringName:
	if Blessings.is_blessing(id):
		return Blessings.icon(id)
	var cd := GameState.class_data()
	if cd:
		for s in cd.skills:
			if s.id == id:
				return s.icon
	var it := GameDB.get_item(id)
	if it and it.icon != &"":
		return it.icon
	return &"holy"


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	var expired: Array[StringName] = []
	for id: StringName in _buffs:
		_buffs[id]["time"] = float(_buffs[id]["time"]) - delta
		if Blessings.is_blessing(id):
			GameState.blessings[id] = maxf(0.0, float(_buffs[id]["time"]))
		if float(_buffs[id]["time"]) <= 0.0:
			expired.append(id)
			GameState.blessings.erase(id)
	for id in expired:
		var fx: Node = _buffs[id].get("fx")
		if is_instance_valid(fx):
			fx.queue_free()
		_buffs.erase(id)
	if not expired.is_empty():
		_rebuild_buffs()


func _rebuild_buffs() -> void:
	var total := {}
	for id in _buffs:
		Stats.add_into(total, _buffs[id]["stats"])
	GameState.buffs = total
	GameState.mark_dirty()
	_emit_resources()


# ------------------------------------------------------------------ interaction
func _update_interact() -> void:
	var best: Node3D = null
	var best_d := INF
	if state != State.DEAD:
		for n in get_tree().get_nodes_in_group(&"interactable"):
			var node := n as Node3D
			if node == null or not node.is_visible_in_tree():
				continue
			if node.has_method("can_interact") and not node.call("can_interact"):
				continue
			var r := float(node.get("interact_radius")) if node.get("interact_radius") != null else 2.5
			var d := node.global_position.distance_to(global_position)
			if d < r and d < best_d:
				best_d = d
				best = node
	if best != _interact_target:
		_interact_target = best
		if best:
			EventBus.interact_prompt.emit(str(best.call("prompt_text")) if best.has_method("prompt_text") else "Взаимодействовать", true)
		else:
			EventBus.interact_prompt.emit("", false)
	if best and InputState.action_pressed(&"interact"):
		best.call("interact", self)
		_interact_target = null


func interact_now() -> void:
	if _interact_target and is_instance_valid(_interact_target):
		_interact_target.call("interact", self)
		_interact_target = null


# ------------------------------------------------------------------ feedback
func shake(amount: float) -> void:
	camera_rig.add_trauma(amount)


func hitstop(duration: float) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func aim_direction() -> Vector3:
	return combat.aim_direction()


func facing() -> Vector3:
	return _facing


func _on_equipment_changed() -> void:
	model.appearance["show_helmet"] = bool(GameState.appearance.get("show_helmet", true))
	model.refresh_equipment(GameState.equipment)
	Vfx.burst(global_position + Vector3.UP, Color(1, 0.9, 0.6), 12, 2.0, 0.2, 0.5, 0.0)


func _on_level_up(lvl: int) -> void:
	Vfx.pillar(global_position, Color(1.0, 0.85, 0.35), 1.4, 10.0, 1.4)
	Vfx.ring(global_position, Color(1.0, 0.85, 0.35), 4.0, 0.7)
	Audio.play(&"level_up")
	EventBus.notify.emit("Новый уровень: %d!" % lvl, Color(1.0, 0.85, 0.35))
	_emit_resources()


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
