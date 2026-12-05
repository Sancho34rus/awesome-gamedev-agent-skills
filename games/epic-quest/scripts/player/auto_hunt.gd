class_name AutoHunt
extends Node
## Auto-hunt: while it is on, the hero looks for monsters around the place it
## was switched on, walks up to them, fights with basic attacks and the skills
## the player allowed (GameState.auto_skills), drinks potions when low and
## comes back when the area is clear. Any manual stick/keyboard movement takes
## over instantly and moves the hunting spot with the hero.

const SEARCH_RADIUS := 26.0     ## looks for monsters this far from the hero…
const LEASH := 38.0             ## …but never chases them farther than this from the spot
const HOME_SLACK := 5.0
const HP_POTION_AT := 0.38
const MP_POTION_AT := 0.18
const STUCK_TIME := 1.6
const BLACKLIST_TIME := 8.0
const THINK_EVERY := 0.12

var player: Player
var anchor := Vector3.INF
var move_dir := Vector3.ZERO     ## world-space wish direction (read by Player)
var foe: Node3D

var _think := 0.0
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _blacklist: Dictionary = {}  ## enemy instance id -> seconds left
var _rotation := 0               ## next skill slot to try
var _detour := Vector3.ZERO      ## sidestep around a fence / house when stuck
var _detour_t := 0.0
var _detours := 0
var _detour_foe := 0
var hold := false                ## farm dungeons: stand at the spot, monsters come by themselves
const HOLD_RADIUS := 7.0         ## hold mode: fight what comes this close…
const HOLD_SHOOTERS := 16.0      ## …or what already attacks from range


func _ready() -> void:
	player = get_parent() as Player
	EventBus.player_died.connect(func() -> void: set_active(false, false))
	if GameState.auto_hunt:
		anchor = player.global_position


static func is_active() -> bool:
	return GameState.auto_hunt


func set_active(on: bool, announce := true) -> void:
	if on == GameState.auto_hunt:
		return
	GameState.auto_hunt = on
	move_dir = Vector3.ZERO
	foe = null
	_blacklist.clear()
	if on:
		anchor = player.global_position
	if announce:
		EventBus.notify.emit("Автобой включён: навыки и бафы по очереди" if on else "Автобой выключен", Color(0.55, 1.0, 0.6) if on else Color(0.85, 0.8, 0.7))
		Audio.play(&"click", 0.0, -6.0)
	EventBus.auto_hunt_changed.emit(on)


## Re-centres the hunting spot on the hero (after a teleport).
func reanchor() -> void:
	anchor = player.global_position
	foe = null
	move_dir = Vector3.ZERO


func toggle() -> void:
	set_active(not GameState.auto_hunt)


## Can auto-hunt use this skill for this class at all? (Forward blinks would
## throw a ranged hero into the crowd, so those stay manual.)
static func supports(sk: SkillData, cd: CharacterClassData) -> bool:
	if sk == null:
		return false
	if sk.kind == SkillData.Kind.DASH and cd != null and cd.ranged and sk.reach > 0.0:
		return false
	return true


func _process(delta: float) -> void:
	if not InputState.ui_blocking and InputState.action_pressed(&"auto_hunt"):
		toggle()
	_detour_t = maxf(0.0, _detour_t - delta)
	for k: int in _blacklist.keys():
		_blacklist[k] = float(_blacklist[k]) - delta
		if float(_blacklist[k]) <= 0.0:
			_blacklist.erase(k)
	if not GameState.auto_hunt or player.is_dead():
		move_dir = Vector3.ZERO
		return
	if InputState.move_vector().length() > 0.15 or (player.click_mover and player.click_mover.order != ClickMover.Order.NONE):
		# the player steers: follow him, hunt around wherever he stops
		anchor = player.global_position
		move_dir = Vector3.ZERO
		_stuck = 0.0
		return
	if InputState.ui_blocking:
		move_dir = Vector3.ZERO
		return
	_think -= delta
	if _think > 0.0:
		_track_stuck(delta)
		return
	_think = THINK_EVERY
	_track_stuck(THINK_EVERY)
	_decide()


func _decide() -> void:
	var combat := player.combat
	var w := get_tree().current_scene
	hold = w != null and w.get("is_dungeon") == true
	_use_potions(combat)
	if not _valid(foe):
		foe = _find_foe()
	if foe == null:
		if combat.target and not _valid(combat.target):
			combat.set_target(null)
		_go_home()
		return
	combat.set_target(foe)
	var to := foe.global_position - player.global_position
	to.y = 0.0
	var dist := to.length()
	var reach := attack_range(foe)
	if player.state != Player.State.NORMAL or player.status.is_disabled():
		move_dir = Vector3.ZERO
		return
	if not combat.is_attacking() and _try_skill(combat, dist):
		move_dir = Vector3.ZERO
		return
	if dist > reach:
		move_dir = to.normalized()
		if _detour_t > 0.0 and _detour_foe == foe.get_instance_id():
			move_dir = (move_dir * 0.3 + _detour).normalized()
		return
	move_dir = Vector3.ZERO
	if not combat.is_attacking():
		combat.basic_attack()


## How close the hero needs to be for his basic attack to land on `e`.
func attack_range(e: Node3D) -> float:
	var cd := GameState.class_data()
	var r := 0.0
	if e and e.get("ring_radius") != null:
		r = float(e.get("ring_radius")) * 0.45
	if cd and cd.ranged:
		return minf(cd.basic_attack.reach if cd.basic_attack else 14.0, 14.0)
	var reach := cd.basic_attack.reach if cd and cd.basic_attack else 2.5
	return maxf(1.6, reach + r - 0.35)


func _valid(e: Node3D) -> bool:
	if e == null or not is_instance_valid(e) or not e.is_inside_tree():
		return false
	if e.has_method("is_dead") and e.call("is_dead"):
		return false
	if _blacklist.has(e.get_instance_id()):
		return false
	var st: Variant = e.get("state")
	if st != null and int(st) in [Enemy.State.RETURN, Enemy.State.SPAWN]:
		return false   # leashing monsters heal up and ignore hits: not worth chasing
	if hold:
		return _hold_ok(e, st)
	return _leashed(e.global_position)


## Hold mode: only monsters that reached the spot (or shoot at the hero) count.
func _hold_ok(e: Node3D, st: Variant) -> bool:
	var a := anchor if anchor != Vector3.INF else player.global_position
	var d := Vector2(e.global_position.x - a.x, e.global_position.z - a.z).length()
	var cd := GameState.class_data()
	var r := HOLD_RADIUS
	if cd and cd.ranged:
		r = maxf(r, attack_range(e) - 1.0)
	if d <= r:
		return true
	return st != null and int(st) == Enemy.State.ATTACK and d <= HOLD_SHOOTERS


func _leashed(p: Vector3) -> bool:
	var a := anchor if anchor != Vector3.INF else player.global_position
	return Vector2(p.x - a.x, p.z - a.z).length() <= LEASH


func _find_foe() -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var me := player.global_position
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var en := e as Node3D
		if not _valid(en):
			continue
		var d := Vector2(en.global_position.x - me.x, en.global_position.z - me.z).length()
		if d > SEARCH_RADIUS:
			continue
		# monsters already fighting the hero come first
		var score := d
		var st: Variant = en.get("state")
		if st != null and int(st) in [Enemy.State.CHASE, Enemy.State.ATTACK]:
			score -= 8.0
		if score < best_score:
			best_score = score
			best = en
	return best


func _go_home() -> void:
	if anchor == Vector3.INF:
		anchor = player.global_position
	var to := anchor - player.global_position
	to.y = 0.0
	move_dir = to.normalized() if to.length() > (1.2 if hold else HOME_SLACK) else Vector3.ZERO


func _track_stuck(dt: float) -> void:
	if move_dir.length() < 0.1:
		_stuck = 0.0
		_last_pos = player.global_position
		return
	var moved := Vector2(player.global_position.x - _last_pos.x, player.global_position.z - _last_pos.z).length()
	_last_pos = player.global_position
	if moved < 0.6 * dt:
		_stuck += dt
	else:
		_stuck = maxf(0.0, _stuck - dt)
	if _stuck >= STUCK_TIME:
		_stuck = 0.0
		if foe:
			var fid := foe.get_instance_id()
			if _detour_foe != fid:
				_detour_foe = fid
				_detours = 0
			if _detours < 2:
				# walk along the obstacle (left, then right) before giving up
				var to := foe.global_position - player.global_position
				to.y = 0.0
				var side := Vector3(-to.z, 0.0, to.x).normalized()
				_detour = side if _detours == 0 else -side
				_detour_t = 1.1 if _detours == 0 else 2.2
				_detours += 1
				return
			_blacklist[fid] = BLACKLIST_TIME   # can't reach it: hunt something else
			_detours = 0
			_detour_t = 0.0
			foe = null
		elif player.is_on_floor():
			player.velocity.y = Player.JUMP_VELOCITY   # hop over a small obstacle on the way home


func _use_potions(combat: PlayerCombat) -> void:
	if combat.potion_cd > 0.0:
		return
	var max_hp := GameState.get_stat(Stats.MAX_HP)
	if max_hp > 0.0 and GameState.hp / max_hp < HP_POTION_AT \
			and (GameState.inventory.count(&"potion_health") + GameState.inventory.count(&"potion_health_small")) > 0:
		combat.use_potion(true)
		return
	var max_mp := GameState.get_stat(Stats.MAX_MP)
	if max_mp > 0.0 and GameState.mp / max_mp < MP_POTION_AT and GameState.inventory.count(&"potion_mana_small") > 0:
		combat.use_potion(false)


func _enemies_within(center: Vector3, radius: float) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var en := e as Node3D
		if en and not (en.has_method("is_dead") and en.call("is_dead")) \
				and Vector2(en.global_position.x - center.x, en.global_position.z - center.z).length() <= radius:
			n += 1
	return n


## Casts the next allowed skill in the rotation (skills and buffs take turns,
## so every one of them gets used). Returns true on a cast.
func _try_skill(combat: PlayerCombat, dist: float) -> bool:
	var cd := GameState.class_data()
	var hp_frac := GameState.hp / maxf(1.0, GameState.get_stat(Stats.MAX_HP))
	var slots := combat.skill_slots()
	for step in slots.size():
		var i := (_rotation + step) % slots.size()
		var sk := slots[i]
		if sk == null or not GameState.is_auto_skill(sk) or not supports(sk, cd):
			continue
		if not GameState.is_skill_unlocked(sk) or combat.cooldowns.has(sk.id) or GameState.mp < sk.cost:
			continue
		if _fits(sk, cd, dist, hp_frac) and combat.use_skill(sk):
			_rotation = (i + 1) % slots.size()
			return true
	return false


func _fits(sk: SkillData, cd: CharacterClassData, dist: float, hp_frac: float) -> bool:
	var near := _enemies_within(player.global_position, maxf(sk.radius, 3.0))
	match sk.kind:
		SkillData.Kind.HEAL:
			return hp_frac < 0.9 or dist < 12.0
		SkillData.Kind.BUFF:
			return dist < 12.0 and not player.has_buff(sk.id)
		SkillData.Kind.SUMMON, SkillData.Kind.TRAP:
			return dist < 12.0
		SkillData.Kind.AOE_SELF:
			if sk.stealth:
				return near >= 1
			return dist <= maxf(sk.radius, 2.5) + 0.5 and near >= 1
		SkillData.Kind.DASH, SkillData.Kind.LEAP:
			if sk.reach < 0.0:
				return dist < 4.0   # backward roll: out of melee
			return dist <= sk.reach + 0.5
		SkillData.Kind.MELEE_ARC:
			return dist <= maxf(sk.reach, 2.2) + 0.5
		_:
			var r := sk.reach if sk.reach > 0.0 else 12.0
			return dist <= minf(r, 18.0)
