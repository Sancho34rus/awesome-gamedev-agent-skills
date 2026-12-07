class_name RiftEvent
extends Node3D
## 2.0 world event «Разлом бездны». Every few minutes a tear opens next to
## one of the region's monster packs (shown on the minimap and the world map).
## Walking up to it starts three waves of empowered monsters (one or two
## levels higher, many strong / elite ones) and a rare «Страж разлома» in the
## last wave. Closing the rift drops guaranteed rare+ gear, gold and a burst
## of experience; ignored rifts fade after a while.

const FIRST_DELAY := 75.0
const INTERVAL := Vector2(200.0, 300.0)
const LIFETIME := 180.0
const ENGAGE_RADIUS := 15.0
const LEASH := 70.0
const WAVES := 3
const COLOR := Color(0.78, 0.38, 1.0)

enum State { IDLE, OPEN, FIGHT }

var state := State.IDLE
var world: WorldBase
var closed := 0                       ## rifts sealed this session (tests)
var wave := 0
var _timer := FIRST_DELAY
var _away := 0.0
var _source: EnemySpawner
var _level := 1
var _wave_spawners: Array[EnemySpawner] = []
var _visual: Node3D
var _ring: MeshInstance3D
var _poi: Dictionary = {}


func _ready() -> void:
	world = get_parent() as WorldBase
	add_to_group(&"rifts")


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	if _visual:
		_visual.rotate_y(delta * 0.6)
		if _ring:
			_ring.rotate_object_local(Vector3.UP, delta * 2.2)
	var dist := world.player.global_position.distance_to(global_position)
	match state:
		State.IDLE:
			_timer -= delta
			if _timer <= 0.0 and not open_rift():
				_timer = 30.0
		State.OPEN:
			_timer -= delta
			if _timer <= 0.0:
				_collapse(false)
			elif dist < ENGAGE_RADIUS:
				_start_fight()
		State.FIGHT:
			_away = _away + delta if dist > LEASH else 0.0
			if _away > 20.0:
				_collapse(false)
			elif _wave_cleared():
				if wave >= WAVES:
					_seal()
				else:
					_next_wave()


## Opens a rift near a random monster pack (or at `at`). False if no pack fits.
func open_rift(at := Vector3.INF) -> bool:
	if state != State.IDLE:
		return false
	var p := world.player.global_position
	var picks: Array[EnemySpawner] = []
	for n in get_tree().get_nodes_in_group(&"spawners"):
		var s := n as EnemySpawner
		if s == null or s.boss or s.farm or s.unique or s.monsters.is_empty() or s.condition.is_valid():
			continue
		var d := s.global_position.distance_to(p)
		if at != Vector3.INF or (d > 35.0 and d < 160.0):
			picks.append(s)
	if picks.is_empty():
		return false
	_source = picks[randi() % picks.size()]
	if at != Vector3.INF:
		var best := INF
		for s2 in picks:
			var d2 := s2.global_position.distance_to(at)
			if d2 < best:
				best = d2
				_source = s2
	var pos := _source.global_position + Vector3(randf_range(-6.0, 6.0), 0.0, randf_range(-6.0, 6.0)) if at == Vector3.INF else at
	pos.y = world.ground(pos.x, pos.z)
	global_position = pos
	_level = _source.level_max + 1
	_build_visual()
	_poi = {"pos": Vector2(pos.x, pos.z), "name": "Разлом бездны · ур. %d" % (_level + 1), "kind": &"danger"}
	world.map_pois.append(_poi)
	EventBus.notify.emit("Открылся разлом бездны! Он отмечен на карте — закройте его, пока он не исчез.", COLOR)
	state = State.OPEN
	_timer = LIFETIME
	wave = 0
	return true


func _start_fight() -> void:
	state = State.FIGHT
	_away = 0.0
	EventBus.notify.emit("Из разлома лезут чудовища! Выстойте три волны.", COLOR)
	_next_wave()


func _next_wave() -> void:
	wave += 1
	var last := wave >= WAVES
	var x := global_position.x
	var z := global_position.z
	_wave_spawners.clear()
	var s := world.add_spawner(_source.monsters, x, z, 2 + wave, 7.0, _level - 1 + (1 if last else 0), _level + (1 if last else 0),
		{"strong_chance": 0.35, "elite_chance": 0.1 + 0.08 * wave, "rare_chance": 0.02, "respawn_time": 1.0e6, "unique": true})
	_wave_spawners.append(s)
	if last:
		var champ := world.add_spawner(PackedStringArray([_source.monsters[randi() % _source.monsters.size()]]), x, z, 1, 2.0, _level + 1, _level + 1,
			{"fixed_tier": 3, "respawn_time": 1.0e6, "unique": true})
		_wave_spawners.append(champ)
	Vfx.burst(global_position + Vector3.UP * 2.0, COLOR, 30, 6.0, 0.3, 0.8, -2.0)
	Vfx.ring(global_position + Vector3.UP * 0.1, COLOR, 8.0, 0.6)
	if wave > 1:
		EventBus.notify.emit("Волна %d из %d%s" % [wave, WAVES, " — Страж разлома!" if last else ""], COLOR)


func _wave_cleared() -> bool:
	for s in _wave_spawners:
		if not is_instance_valid(s):
			continue
		if s.spawned < s.count or not s.alive().is_empty():
			return false
	return true


## Rewards: rare+ gear, gold and experience; then the rift closes.
func _seal() -> void:
	var origin := global_position + Vector3.UP * 1.2
	var stats := GameState.get_stats()
	var mf := float(stats.get(Stats.MAGIC_FIND, 0.0))
	for i in 3:
		var d := LootGenerator.pick_equipment(_level)
		if d:
			var it := LootGenerator.create(d.id, _level, LootGenerator.roll_rarity(mf, 1.0, Rarity.RARE if i < 2 else Rarity.EPIC), mf)
			if it:
				LootDrop.spawn_item(origin, it)
	LootDrop.spawn_gold(origin, 40 + _level * 18)
	var xp := 120 + _level * 45
	GameState.add_xp(xp)
	Vfx.damage_number(origin + Vector3.UP, "+%d опыта" % xp, Color(0.75, 0.55, 1.0), true)
	Vfx.pillar(global_position, COLOR, 2.2, 16.0, 1.4)
	EventBus.notify.emit("Разлом закрыт! Награда выпала у его основания.", Color(1.0, 0.85, 0.4))
	closed += 1
	_collapse(true)


func _collapse(sealed: bool) -> void:
	if not sealed and state != State.IDLE:
		EventBus.notify.emit("Разлом бездны закрылся сам.", Color(0.7, 0.65, 0.8))
	if _visual:
		Vfx.burst(global_position + Vector3.UP * 2.0, COLOR, 24, 4.0, 0.25, 0.6, -1.0)
		_visual.queue_free()
		_visual = null
		_ring = null
	world.map_pois.erase(_poi)
	_poi = {}
	_wave_spawners.clear()
	state = State.IDLE
	wave = 0
	_timer = randf_range(INTERVAL.x, INTERVAL.y)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.55
	tm.outer_radius = 1.8
	tm.rings = 32
	_ring.mesh = tm
	_ring.material_override = Vfx.glow_material(COLOR, 1.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.rotation.x = PI * 0.5
	_ring.position.y = 2.3
	_visual.add_child(_ring)
	var core := Vfx.glow_ball(COLOR.lerp(Color(0.1, 0.0, 0.2), 0.3), 0.9, true)
	core.position.y = 2.3
	_visual.add_child(core)
	# a beacon that can be seen from far away
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.25
	cyl.bottom_radius = 0.6
	cyl.height = 36.0
	cyl.radial_segments = 10
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.material_override = Vfx.glow_material(COLOR, 2.5)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 18.0
	_visual.add_child(beam)
	var e := Vfx.emitter(_visual, COLOR, 26, 0.14, 1.4, Vector3(0, 1.6, 0), Vector3(2.4, 0.6, 2.4))
	if e:
		e.position.y = 0.4
		e.gravity = Vector3.ZERO
	Vfx.pillar(global_position, COLOR, 1.6, 14.0, 1.0)
