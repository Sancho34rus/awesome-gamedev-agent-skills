class_name Boss
extends Enemy
## Multi-phase boss built on Enemy. Phases unlock new attacks (attack
## dictionaries carry a "phase" key). Phase changes are brief invulnerable
## roars. Adds fire breath, meteor rain, summons and a fire nova.

signal phase_changed(phase: int)

const PHASE_THRESHOLDS: Array[float] = [1.0, 0.66, 0.33]

var phase := 1
var engaged := false
var arena_center := Vector3.ZERO
var arena_radius := 26.0
var _invuln_until := 0.0
var _breath_left := 0
var _breath_timer := 0.0
var _summons: Array[Node] = []


## Bosses hit harder and last longer than their data says (players asked for
## real boss fights); their guards and summons are ordinary enemies.
const BOSS_HP_MULT := 1.8
const BOSS_DMG_MULT := 1.45


func compute_stats() -> void:
	super.compute_stats()
	max_hp *= BOSS_HP_MULT
	hp = max_hp
	damage *= BOSS_DMG_MULT


func _ready() -> void:
	super._ready()
	add_to_group(&"bosses")
	arena_center = home
	ring_radius = 3.2


func _attack_allowed(a: Dictionary) -> bool:
	return int(a.get("phase", 1)) <= phase


func engage(p: Node3D) -> void:
	var first := not engaged
	engaged = true
	super.engage(p)
	if first:
		EventBus.boss_engaged.emit(self)
		Audio.play(&"dragon_roar")
		Audio.play_music(&"music_boss", 1.0)
		var pl := p as Player
		if pl:
			pl.shake(0.6)


func lose_target(_who: Node3D) -> void:
	pass   # bosses are not fooled by stealth for long


func _do_chase(delta: float) -> void:
	# the boss never leaves its arena
	var p := target as Player
	if p == null or p.is_dead():
		_reset_fight()
		return
	if p.global_position.distance_to(arena_center) > arena_radius + 12.0:
		_reset_fight()
		return
	super._do_chase(delta)
	var from_center := global_position - arena_center
	from_center.y = 0.0
	if from_center.length() > arena_radius:
		velocity -= from_center.normalized() * 3.0


func _reset_fight() -> void:
	if not engaged:
		return
	engaged = false
	target = null
	hp = max_hp
	phase = 1
	for s in _summons:
		if is_instance_valid(s):
			s.queue_free()
	_summons.clear()
	_set_state(State.RETURN)
	EventBus.boss_engaged.emit(null)
	Audio.play_music(&"music_meadow", 2.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	# hovering motion for flying bosses
	if model_root and data.anims.get("idle", "") == "Flying_Idle":
		model_root.position.y = 0.4 + sin(Time.get_ticks_msec() / 1000.0 * 1.6) * 0.25
	if _breath_left > 0:
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = 0.12
			_breath_left -= 1
			_breath_tick()


func _modify_incoming(amount: float, _info: DamageInfo) -> float:
	if _now() < _invuln_until:
		return 0.0
	return amount


func take_damage(info: DamageInfo) -> void:
	if not engaged and is_instance_valid(info.source):
		engage(info.source)
	super.take_damage(info)
	if state == State.DEAD:
		return
	var ratio := hp / max_hp
	var new_phase := 1
	for i in PHASE_THRESHOLDS.size():
		if ratio <= PHASE_THRESHOLDS[i]:
			new_phase = i + 1
	if new_phase > phase:
		_enter_phase(new_phase)


func _enter_phase(p: int) -> void:
	phase = p
	_invuln_until = _now() + 2.0
	_breath_left = 0
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_set_state(State.ALERT)
	_play_action(_anim_name("taunt"), 1.0)
	Audio.play(&"dragon_roar")
	Vfx.ring(global_position, Color(1, 0.4, 0.1), 10.0, 0.8)
	Vfx.burst(global_position + Vector3.UP * 2.0, Color(1, 0.5, 0.1), 60, 9.0, 0.5, 0.8, 0.0)
	var pl := _player()
	if pl:
		pl.shake(0.7)
	if _overlay:
		_overlay.set_shader_parameter(&"rim", 0.4 * p)
		_overlay.set_shader_parameter(&"rim_color", Color(1, 0.35, 0.1))
	damage *= 1.12
	EventBus.boss_phase.emit(self, p)
	EventBus.notify.emit("%s впадает в ярость! Фаза %d" % [display_name, p], Color(1, 0.45, 0.2))
	phase_changed.emit(p)


func _do_alert(delta: float) -> void:
	_halt(delta)
	if target:
		_face_towards(target.global_position, delta)
	if _state_time > (1.6 if phase > 1 and _now() < _invuln_until else 0.8):
		_set_state(State.CHASE)


func _on_attack_started(kind: String) -> void:
	if kind == "breath":
		Audio.play_at(&"dragon_roar", global_position, 0.05, -6.0)
		var mouth := _mouth_pos()
		Vfx.burst(mouth, Color(1, 0.6, 0.2), 16, 1.5, 0.3, float(_attack.get("windup", 1.0)), 0.0)
	elif kind == "meteor":
		Audio.play_at(&"cast_heavy", global_position)
	elif kind == "summon":
		Vfx.ring(global_position, Color(0.4, 1.0, 0.4), 6.0, 0.8)


func _mouth_pos() -> Vector3:
	return global_position + Vector3.UP * data.collision_height * 0.75 + _facing * data.collision_radius * 1.8


func _strike_special(kind: String, mult: float, r: float, rng: float) -> void:
	match kind:
		"breath":
			_breath_left = int(_attack.get("count", 8))
			_breath_timer = 0.0
			_attack["recover"] = 0.12 * _breath_left + 0.3
		"meteor":
			var n := int(_attack.get("count", 5))
			var pl := _player()
			for i in n:
				var center := pl.global_position if pl else global_position
				var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.0, 7.0)
				if i == 0:
					off = Vector3.ZERO
				var land := center + off
				land.y = CombatMath.ground_height(get_world_3d(), land, center.y)
				var delay := 0.25 * i
				var tg := Vfx.telegraph(land, r, 1.0 + delay, Color(1, 0.35, 0.05, 0.9))
				get_tree().create_timer(delay + 0.35).timeout.connect(_drop_meteor.bind(land, r, mult))
		"summon":
			var mid := StringName(_attack.get("summon", "emerald_slime"))
			var md := GameDB.get_monster(mid)
			if md == null:
				return
			_summons = _summons.filter(func(s: Node) -> bool: return is_instance_valid(s) and not (s as Enemy).is_dead())
			for i in int(_attack.get("count", 2)):
				if _summons.size() >= 6:
					break
				var e := Enemy.new()
				var pos := global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(4.0, 7.0)
				pos.y = CombatMath.ground_height(get_world_3d(), pos, global_position.y) + 0.2
				e.setup(md, maxi(1, level - 1), 0, pos)
				get_parent().add_child(e)
				e.global_position = pos
				_summons.append(e)
				Vfx.burst(pos + Vector3.UP * 0.5, Color(0.5, 1.0, 0.4), 20, 4.0, 0.3, 0.6)
				if target:
					e.engage(target)
		"nova":
			# expanding fire ring: hurts everything inside the radius
			var c := global_position
			Vfx.ring(c, _attack.get("color", Color(1, 0.45, 0.1)), r, 0.6)
			Vfx.burst(c + Vector3.UP, _attack.get("color", Color(1, 0.5, 0.1)), 80, 14.0, 0.5, 0.7, 0.0)
			Audio.play_at(&"fire", c)
			_damage_area(c, r, mult)
			var pl2 := _player()
			if pl2:
				pl2.shake(0.6)


func _drop_meteor(land: Vector3, r: float, mult: float) -> void:
	if state == State.DEAD:
		return
	var start := land + Vector3(-5, 18, -3)
	var pr := Projectile.spawn(start, (land - start).normalized(), 30.0, null, 0, _attack.get("color", Color(1, 0.45, 0.1)), &"meteor")
	pr.max_distance = start.distance_to(land)
	var atk := _attack.duplicate()
	pr.on_impact = func(at: Vector3) -> void:
		Vfx.burst(at, Color(1, 0.5, 0.15), 30, 8.0, 0.45, 0.6)
		Vfx.ring(at, Color(1, 0.5, 0.15), r, 0.4)
		Audio.play_at(&"fire", at, 0.1, -2.0)
		if not is_instance_valid(self):
			return
		for t in CombatMath.overlap_sphere(get_world_3d(), at + Vector3.UP * 0.5, r, PLAYER_MASK):
			if t.has_method("take_damage"):
				var info := _hit_info(mult, atk)
				info.direction = (t.global_position - at).normalized()
				t.call("take_damage", info)


func _breath_tick() -> void:
	var mouth := _mouth_pos()
	var aim := _facing
	if target:
		var to := target.global_position - global_position
		to.y = 0.0
		aim = CombatMath.turn_towards(_facing, to, 0.25)
		_facing = aim
		_apply_facing()
	var rng := float(_attack.get("range", 12.0))
	for k in 3:
		var d := aim.rotated(Vector3.UP, randf_range(-0.25, 0.25))
		var bc: Color = _attack.get("color", Color(1, 0.45, 0.1))
		Vfx.burst(mouth + d * randf_range(0.5, rng), bc.lightened(randf_range(-0.1, 0.15)), 6, 2.5, 0.55, 0.45, 1.5)
	for t in CombatMath.overlap_arc(get_world_3d(), global_position + Vector3.UP, aim, rng, 40.0, PLAYER_MASK):
		if t.has_method("take_damage"):
			var info := _hit_info(float(_attack.get("mult", 0.45)), _attack)
			info.direction = aim
			t.call("take_damage", info)


func _on_died() -> void:
	engaged = false
	for s in _summons:
		if is_instance_valid(s) and s is Enemy and not (s as Enemy).is_dead():
			(s as Enemy).die(null)
	if not GameState.defeated_bosses.has(data.id):
		GameState.defeated_bosses.append(data.id)
	Audio.play(&"dragon_roar")
	var w := get_tree().current_scene
	Audio.play_music(StringName(w.get("music")) if w and w.get("music") != null else &"music_meadow", 3.0)
	Vfx.pillar(global_position, Color(1, 0.75, 0.3), 3.0, 20.0, 2.0)
	var rewards: Array = [{"gold": last_gold, "xp": int(data.xp)}]
	rewards.append_array(last_drops)
	EventBus.boss_defeated.emit(data.id, rewards)
	EventBus.boss_engaged.emit(null)
	SaveManager.save_game()
