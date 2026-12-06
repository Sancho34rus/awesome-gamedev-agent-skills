class_name EnemySpawner
extends Node3D
## Keeps a group of monsters alive around a point. Respawns killed monsters
## after a delay while the player is not watching up close. Tier chances
## create strong, elite and rare variants.

@export var monsters: PackedStringArray = []     ## monster ids, picked in order / randomly
@export var count := 4
@export var radius := 8.0
@export var level_min := 1
@export var level_max := 2
@export var strong_chance := 0.12
@export var elite_chance := 0.04
@export var rare_chance := 0.02
@export var fixed_tier := -1
@export var respawn_time := 45.0
@export var unique := false                       ## e.g. named elites: never more than `count`
@export var boss := false
@export var bonus_drop: StringName = &""
## Farm mode (dungeons): monsters come back after `respawn_time` even while the
## hero is close, appear at one of `gates` (offsets from the spawner) and go
## straight for the hero, so he can stand in one spot and fight.
@export var farm := false
@export var gates: PackedVector3Array = []
## Farm halls: rune circles on the floor where monsters are summoned too.
@export var summon_points: PackedVector3Array = []
var _summon_flash := false
@export var hunt_radius := 40.0
var condition: Callable

var terrain: TerrainBuilder
var _alive: Array[Enemy] = []
var _timers: Array[float] = []
var spawned := 0   ## total monsters created (tests, dungeon stats)


func _ready() -> void:
	add_to_group(&"spawners")
	await get_tree().process_frame
	if farm:
		# the first wave walks in one by one instead of all at once
		for i in count:
			_timers.append(1.2 + i * 0.6)
		return
	for i in count:
		_spawn(i)


func _physics_process(delta: float) -> void:
	for i in range(_timers.size() - 1, -1, -1):
		_timers[i] -= delta
		if _timers[i] <= 0.0:
			var p := get_tree().get_first_node_in_group(&"player") as Node3D
			if not farm and p and p.global_position.distance_to(global_position) < radius + 14.0:
				_timers[i] = 5.0   # don't pop monsters in front of the player
				continue
			_timers.remove_at(i)
			_spawn(_alive.size())


func _spawn(i: int) -> void:
	if condition.is_valid() and not bool(condition.call()):
		return
	if monsters.is_empty():
		return
	var id := StringName(monsters[i % monsters.size()])
	var md := GameDB.get_monster(id)
	if md == null:
		push_warning("Spawner: unknown monster " + id)
		return
	var tier := fixed_tier
	if tier < 0:
		var r := randf()
		tier = 3 if r < rare_chance else (2 if r < rare_chance + elite_chance else (1 if r < rare_chance + elite_chance + strong_chance else 0))
	var e: Enemy = Boss.new() if boss else Enemy.new()
	var ang := randf() * TAU
	var off := Vector3(cos(ang), 0, sin(ang)) * (randf_range(0.0, radius) if count > 1 else 0.0)
	var home := Vector3.INF
	if farm and gates.size() > 0:
		# step out of a random gate; home stays at the arena centre so the
		# leash never pulls them back while the hero is inside
		var side := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * 1.2
		off = gates[randi() % gates.size()] + side
		home = global_position
		if summon_points.size() > 0 and randf() < 0.5:
			off = summon_points[randi() % summon_points.size()] + side
			_summon_flash = true
	var pos := global_position + off
	pos.y = (terrain.sample(pos.x, pos.z) if terrain else global_position.y) + 0.3
	if home == Vector3.INF:
		home = pos
	e.setup(md, randi_range(level_min, level_max), tier, home)
	e.spawner = self
	e.bonus_drop = bonus_drop
	e.wander_radius = minf(radius, 7.0)
	if farm:
		e.hunt_radius = hunt_radius
	get_parent().add_child(e)
	e.global_position = pos
	if _summon_flash:
		_summon_flash = false
		Vfx.burst(pos + Vector3.UP * 0.3, Color(0.75, 0.55, 1.0), 14, 2.2, 0.3, 0.6, -0.5)
	_alive.append(e)
	spawned += 1


func on_enemy_died(e: Enemy) -> void:
	_alive.erase(e)
	if boss:
		return
	if farm:
		_timers.append(respawn_time * (1.6 if e.tier >= 2 else 1.0) * randf_range(0.85, 1.15))
		return
	_timers.append(respawn_time * (3.0 if e.tier >= 2 else 1.0))


func alive() -> Array[Enemy]:
	return _alive
