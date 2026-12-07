class_name PlayerCombat
extends Node
## Hero combat: basic combo, heavy attack, 6 skills + ultimate, cooldowns,
## mana costs, targeting (auto + cycle) and potions. Skill effects are
## resolved by SkillExecutor at the animation's impact moment.

signal cooldowns_changed

const COMBO_WINDOW := 0.75
const TARGET_RANGE := 18.0
const POTION_COOLDOWN := 1.5
## Slot order: skills 1-4, the ultimate (index 4, kept there for old code and
## saves), then skills 5 and 6 (added in update 1.7).
const SKILL_INPUTS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4", &"ultimate", &"skill_5", &"skill_6"]
const ULT_SLOT := 4

var player: Player
var target: Node3D
var cooldowns: Dictionary = {}       ## skill id -> remaining seconds
var cooldown_totals: Dictionary = {} ## skill id -> full duration (for HUD sweep)
var potion_cd := 0.0

var _combo_index := 0
var _combo_timer := 0.0
var _attack_until := 0.0
var _pending: Array[Dictionary] = []   ## {time, skill, target}
var _current_skill: SkillData
var _queued_attack := false
var _ring: MeshInstance3D
var _blocking_until := 0.0


func _ready() -> void:
	player = get_parent() as Player
	_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.4, 2.4)
	_ring.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = Vfx.RING_SHADER
	mat.set_shader_parameter(&"color", Color(1.0, 0.3, 0.2, 0.9))
	mat.set_shader_parameter(&"progress", 0.5)
	mat.set_shader_parameter(&"thickness", 0.1)
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


## Skills on the 7 skill buttons: regular skills in slots 0-3 and 5-6, the
## ultimate in slot 4 (null = none).
func skill_slots() -> Array[SkillData]:
	var out: Array[SkillData] = [null, null, null, null, null, null, null]
	var cd := GameState.class_data()
	if cd == null:
		return out
	var open_slots: Array[int] = [0, 1, 2, 3, 5, 6]
	var i := 0
	for s in cd.skills:
		if s.is_ultimate:
			out[ULT_SLOT] = s
		elif i < open_slots.size():
			out[open_slots[i]] = s
			i += 1
	return out


func _process(delta: float) -> void:
	for id: StringName in cooldowns.keys():
		cooldowns[id] = float(cooldowns[id]) - delta
		if float(cooldowns[id]) <= 0.0:
			cooldowns.erase(id)
	potion_cd = maxf(potion_cd - delta, 0.0)
	_combo_timer = maxf(_combo_timer - delta, 0.0)
	if _combo_timer <= 0.0:
		_combo_index = 0
	# resolve pending impacts
	var now := _now()
	for i in range(_pending.size() - 1, -1, -1):
		var p: Dictionary = _pending[i]
		if now >= float(p["time"]):
			_pending.remove_at(i)
			if player.is_dead():
				continue
			var tgt: Node3D = p["target"] if is_instance_valid(p["target"]) else null
			SkillExecutor.execute(p["skill"], player, tgt)
	_validate_target()
	_update_ring()
	if player.is_dead():
		return
	if InputState.ui_blocking:
		_fight_behind_menu()
		return
	_read_input()


## With a window open (and the world running) the hero keeps hitting the target
## he was fighting, as long as it is alive and in reach. Auto-battle and a
## clicked attack order steer him on their own.
func _fight_behind_menu() -> void:
	if GameState.auto_hunt or player.state != Player.State.NORMAL or player.status.is_disabled() or is_attacking():
		return
	if player.click_mover and player.click_mover.order != ClickMover.Order.NONE:
		return
	var t := target as Enemy
	if t == null or not is_instance_valid(t) or t.is_dead() or not t.is_inside_tree():
		return
	if t.global_position.distance_to(player.global_position) > player.auto_hunt.attack_range(t) + 0.3:
		return
	basic_attack()


func _read_input() -> void:
	if InputState.action_pressed(&"target_next"):
		cycle_target()
	if InputState.action_pressed(&"potion_hp"):
		use_potion(true)
	if InputState.action_pressed(&"potion_mp"):
		use_potion(false)
	if player.state != Player.State.NORMAL or player.status.is_disabled():
		return
	if InputState.action_pressed(&"attack") or (InputState.action_held(&"attack") and not is_attacking()):
		basic_attack()
	if InputState.action_pressed(&"heavy_attack"):
		heavy_attack()
	var slots := skill_slots()
	for i in SKILL_INPUTS.size():
		if InputState.action_pressed(SKILL_INPUTS[i]) and slots[i]:
			use_skill(slots[i])


# ------------------------------------------------------------------ actions
func is_attacking() -> bool:
	return _now() < _attack_until


func is_blocking() -> bool:
	return _now() < _blocking_until


func move_penalty() -> float:
	if _current_skill and _current_skill.kind in [SkillData.Kind.AOE_SELF] and _current_skill.duration > 0.0:
		return 0.75   # spinning skills let the hero keep moving
	return 0.2


func cancel() -> void:
	_attack_until = 0.0
	_pending.clear()
	_current_skill = null


func attack_speed_mult() -> float:
	return 1.0 + GameState.get_stat(Stats.ATTACK_SPEED)


func basic_attack() -> void:
	var cd := GameState.class_data()
	if cd == null or cd.basic_attack == null:
		return
	if is_attacking():
		_queued_attack = true
		return
	var skill := cd.basic_attack
	var anim := skill.animation
	if cd.basic_combo.size() > 0:
		anim = StringName(cd.basic_combo[_combo_index % cd.basic_combo.size()])
	var finisher := cd.basic_combo.size() > 1 and _combo_index % cd.basic_combo.size() == cd.basic_combo.size() - 1
	_combo_index += 1
	_combo_timer = COMBO_WINDOW + 0.5
	_perform(skill, anim, 1.25 if finisher else 1.0)


func heavy_attack() -> void:
	var cd := GameState.class_data()
	if cd == null or cd.heavy_attack == null:
		return
	use_skill(cd.heavy_attack)


func use_skill(skill: SkillData) -> bool:
	if skill == null or is_attacking():
		return false
	if not GameState.is_skill_unlocked(skill):
		EventBus.notify.emit("Навык откроется на %d уровне" % skill.unlock_level, Color(1, 0.6, 0.4))
		return false
	if cooldowns.has(skill.id):
		return false
	if skill.cost > 0.0 and not player.spend_mana(skill.cost):
		EventBus.notify.emit("Недостаточно: " + (GameState.class_data().resource_label if GameState.class_data() else "мана"), Color(0.5, 0.7, 1.0))
		Audio.play(&"ui_click", 0.0, -6.0)
		return false
	if skill.cooldown > 0.0:
		var total := skill.cooldown * (1.0 - clampf(GameState.get_stat(Stats.CDR), 0.0, 0.5))
		cooldowns[skill.id] = total
		cooldown_totals[skill.id] = total
		EventBus.skill_used.emit(skill.id, total)
		cooldowns_changed.emit()
	_perform(skill, skill.animation, 1.0)
	return true


func _perform(skill: SkillData, anim: StringName, mult: float) -> void:
	_auto_target(skill)
	player.mark_combat()
	if not skill.stealth:
		player.break_stealth()
	var aim := aim_direction()
	player.face_now(aim)
	var speed := skill.anim_speed * (attack_speed_mult() if skill.cooldown <= 1.6 else 1.0)
	var rate := player.model.anim_rate(anim, skill.impact_delay)
	var dur := player.model.play_action(anim, speed * rate)
	if dur <= 0.0:
		dur = 0.6 / speed
	var impact := skill.impact_delay / maxf(speed, 0.1)
	var lock := minf(dur, impact + 0.35 / speed) if skill.kind != SkillData.Kind.LEAP else impact + 0.15
	if skill.kind == SkillData.Kind.AOE_SELF and skill.duration > 0.0 and skill.tick_interval > 0.0 and not skill.stealth:
		lock = skill.duration
		player.model.play_action(anim, speed * rate)
	_attack_until = _now() + lock
	_current_skill = skill
	_cast_fx(skill, lock, impact)
	if skill.kind == SkillData.Kind.MELEE_ARC and skill.status == &"stun" and skill.vfx == &"impact":
		_blocking_until = _now() + impact + 0.2   # shield bash raises the shield first
	var s := skill
	if mult != 1.0:
		s = skill.duplicate()
		s.damage_mult *= mult
		s.knockback = maxf(s.knockback, 3.0)
	_pending.append({"time": _now() + impact, "skill": s, "target": target})
	if skill.kind in [SkillData.Kind.MELEE_ARC, SkillData.Kind.DASH, SkillData.Kind.CHAIN]:
		Audio.play_at(&"swing" if skill.damage_mult < 2.0 else &"swing_heavy", player.global_position, 0.12, -6.0)
	# chain the next basic attack if the button was pressed during this one
	if _queued_attack:
		_queued_attack = false
		get_tree().create_timer(lock).timeout.connect(func() -> void:
			if InputState.action_held(&"attack"):
				basic_attack())


## Wind-up visuals: rune circle, glowing hands/weapon, rising sparks and the
## skill's name; ultimates add a light pillar, a flash and a camera kick.
func _cast_fx(skill: SkillData, lock: float, impact: float) -> void:
	var cd := GameState.class_data()
	if cd == null or skill == cd.basic_attack:
		return
	var col := skill.color
	var pos := player.global_position
	var el: String = player.model.spell_element() if player.model else ""
	if skill == cd.heavy_attack and el != "" and el != "arcane":
		col = SpellFx.color_of(el)
	if skill == cd.heavy_attack:
		Vfx.cast_circle(player, col, 1.1, impact + 0.25, 0.0)
		Vfx.hand_glow(player.model.hand(true), col, impact + 0.1, 0.12)
		return
	var both_hands := skill.uses_spell_power
	if skill.is_ultimate:
		Vfx.cast_circle(player, col, 3.2, maxf(lock, impact + 0.6), 1.0)
		Vfx.cast_circle(player, col.lerp(Color.WHITE, 0.4), 1.6, maxf(lock, impact + 0.6), 0.0)
		Vfx.pillar(pos, col, 1.1, 9.0, maxf(0.7, impact + 0.3))
		Vfx.aura_rise(pos, col, 1.6, 40)
		Vfx.flash(player.model, col, 0.55)
		Vfx.skill_name(pos + Vector3.UP * 2.7, skill.display_name + "!", col, true)
		if player.has_method("shake"):
			player.call("shake", 0.25)
		Audio.play_at(&"level_up", pos, 0.05, -10.0)
	else:
		Vfx.cast_circle(player, col, 1.7, maxf(lock, impact + 0.35), 1.0)
		Vfx.aura_rise(pos, col, 0.9, 18)
		Vfx.skill_name(pos + Vector3.UP * 2.5, skill.display_name, col)
	Vfx.hand_glow(player.model.hand(true), col, impact + 0.15, 0.16)
	if both_hands:
		Vfx.hand_glow(player.model.hand(false), col, impact + 0.15, 0.16)


# ------------------------------------------------------------------ targeting
func aim_direction() -> Vector3:
	if target and is_instance_valid(target):
		var d := target.global_position - player.global_position
		d.y = 0.0
		if d.length() > 0.1:
			return d.normalized()
	var mv := InputState.move_vector()
	if mv.length() > 0.2 and not is_attacking():
		var dir := player.camera_rig.flat_right() * mv.x - player.camera_rig.flat_forward() * mv.y
		return dir.normalized()
	return player.facing()


func _auto_target(skill: SkillData) -> void:
	var reach := maxf(skill.reach, 4.0) + 2.0
	if target and is_instance_valid(target) and player.global_position.distance_to(target.global_position) <= maxf(reach, TARGET_RANGE):
		return
	var best: Node3D = null
	var best_score := INF
	var fwd := player.facing()
	var mv := InputState.move_vector()
	if mv.length() > 0.2:
		fwd = (player.camera_rig.flat_right() * mv.x - player.camera_rig.flat_forward() * mv.y).normalized()
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var en := e as Node3D
		if en == null or (en.has_method("is_dead") and en.call("is_dead")):
			continue
		var to := en.global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d > maxf(reach, 6.0) + (8.0 if GameState.class_data() and GameState.class_data().ranged else 0.0):
			continue
		var ang := fwd.angle_to(to.normalized()) if d > 0.1 else 0.0
		var score := d + ang * 4.0
		if score < best_score:
			best_score = score
			best = en
	if best:
		set_target(best)


func cycle_target() -> void:
	var list: Array[Node3D] = []
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var en := e as Node3D
		if en and not (en.has_method("is_dead") and en.call("is_dead")) and en.global_position.distance_to(player.global_position) <= TARGET_RANGE:
			list.append(en)
	if list.is_empty():
		set_target(null)
		return
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	var idx := list.find(target)
	set_target(list[(idx + 1) % list.size()])


func set_target(t: Node3D) -> void:
	if t == target:
		return
	target = t
	EventBus.target_changed.emit(t)


func _validate_target() -> void:
	if target == null:
		return
	if not is_instance_valid(target) or (target.has_method("is_dead") and target.call("is_dead")) \
			or target.global_position.distance_to(player.global_position) > TARGET_RANGE * 1.6:
		set_target(null)


func _update_ring() -> void:
	if target and is_instance_valid(target):
		_ring.visible = true
		var r := float(target.get("ring_radius")) if target.get("ring_radius") != null else 1.0
		_ring.global_position = target.global_position + Vector3.UP * 0.06
		_ring.scale = Vector3.ONE * r
		_ring.rotate_y(0.02)
	else:
		_ring.visible = false


# ------------------------------------------------------------------ potions
func use_potion(health: bool) -> bool:
	if potion_cd > 0.0 or player.is_dead():
		return false
	var ids: Array[StringName] = [&"potion_mana_small"]
	if health:
		ids = [&"potion_health", &"potion_health_small"]
	for id in ids:
		if GameState.inventory.count(id) > 0:
			return consume_item(GameState.inventory.items[_index_of(id)])
	EventBus.notify.emit("Нет зелий " + ("здоровья" if health else "маны"), Color(1, 0.5, 0.4))
	return false


func _index_of(base_id: StringName) -> int:
	for i in GameState.inventory.items.size():
		if GameState.inventory.items[i].base_id == base_id:
			return i
	return -1


## Uses a consumable item (potions, elixirs). Returns true if consumed.
func consume_item(item: ItemInstance) -> bool:
	var d := item.data()
	if d == null or d.category != ItemData.Category.CONSUMABLE or potion_cd > 0.0:
		return false
	potion_cd = POTION_COOLDOWN
	if d.heal_amount > 0.0:
		player.heal(GameState.get_stat(Stats.MAX_HP) * d.heal_amount)
		Vfx.burst(player.global_position + Vector3.UP, Color(1, 0.3, 0.35), 16, 2.0, 0.2, 0.7, 1.0)
	if d.mana_amount > 0.0:
		player.restore_mana(GameState.get_stat(Stats.MAX_MP) * d.mana_amount)
		Vfx.burst(player.global_position + Vector3.UP, Color(0.35, 0.55, 1.0), 16, 2.0, 0.2, 0.7, 1.0)
	if d.id == &"elixir_power":
		player.add_buff(&"elixir_power", {&"attack": 20.0, &"spell_power": 20.0}, 60.0, Color(1, 0.8, 0.3))
	Audio.play(&"potion")
	GameState.inventory.consume(d.id, 1)
	return true


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
