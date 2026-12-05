extends Node
## Sound effects (pooled 2D/3D players) and music with cross-fade.

const SOUND_DIR := "res://assets/sounds/"
const POOL_2D := 10
const POOL_3D := 16
## Logical sound ids mapped to files (a random variant is played).
const ALIASES := {
	&"coin": ["k_handle_coins", "k_handle_coins_2"], &"pickup": ["k_cloth_belt"], &"equip": ["k_belt_handle_1", "k_cloth_1"],
	&"ui_open": ["k_book_open"], &"ui_close": ["k_book_close"], &"page": ["k_book_flip_1"], &"trap": ["k_metal_latch"],
	&"shield_hit": ["k_metal_pot_1"], &"stab": ["k_knife_slice", "k_knife_slice_2"], &"roots": ["k_creak_1"],
	&"chest_open": ["k_creak_2"], &"door": ["k_door_open_1"], &"draw": ["k_draw_knife_1"], &"drop": ["k_drop_leather"],
	&"footstep": ["k_footstep_0", "k_footstep_1", "k_footstep_2", "k_footstep_3"], &"forge": ["k_metal_pot_1", "k_metal_click"],
	&"chop": ["k_chop"], &"click": ["k_metal_click"],
}

var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _players_3d: Array[AudioStreamPlayer3D] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music := &""
var _last_play: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	for i in POOL_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = &"SFX"
		p3.unit_size = 8.0
		p3.max_distance = 45.0
		add_child(p3)
		_players_3d.append(p3)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.bus = &"Music"
		add_child(m)


func _exit_tree() -> void:
	# stop every stream before the audio server shuts down (clean exit)
	for p: Node in _players + _players_3d + [_music_a, _music_b]:
		if p and is_instance_valid(p):
			p.call(&"stop")
			p.set(&"stream", null)
	_cache.clear()


func _ensure_buses() -> void:
	for bus_name in [&"SFX", &"Music"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


func _get_stream(sound: StringName) -> AudioStream:
	var file := String(sound)
	if ALIASES.has(sound):
		var variants: Array = ALIASES[sound]
		file = String(variants[randi() % variants.size()])
	if _cache.has(file):
		return _cache[file]
	var s: AudioStream = null
	for ext: String in [".wav", ".ogg"]:
		var path := SOUND_DIR + file + ext
		if ResourceLoader.exists(path):
			s = load(path)
			break
	_cache[file] = s
	return s


func _throttled(sound: StringName) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound, -1000)) < 45:
		return true
	_last_play[sound] = now
	return false


func play(sound: StringName, pitch_jitter := 0.06, volume_db := 0.0) -> void:
	var s := _get_stream(sound)
	if s == null or _throttled(sound):
		return
	for p in _players:
		if not p.playing:
			p.stream = s
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.volume_db = volume_db
			p.play()
			return


func play_at(sound: StringName, pos: Vector3, pitch_jitter := 0.08, volume_db := 0.0) -> void:
	var s := _get_stream(sound)
	if s == null or _throttled(sound):
		return
	for p in _players_3d:
		if not p.playing:
			p.stream = s
			p.global_position = pos
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.volume_db = volume_db
			p.play()
			return


func play_music(track: StringName, fade := 1.5) -> void:
	if track == _current_music:
		return
	_current_music = track
	var s := _get_stream(track)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var old := _music_a if _music_a.playing else _music_b
	var new := _music_b if old == _music_a else _music_a
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, fade)
		tw.tween_callback(old.stop)
	if s:
		if s is AudioStreamWAV:
			(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(s as AudioStreamWAV).loop_end = int((s as AudioStreamWAV).get_length() * (s as AudioStreamWAV).mix_rate)
		new.stream = s
		new.volume_db = -40.0
		new.play()
		var tw2 := create_tween()
		tw2.tween_property(new, "volume_db", 0.0, fade)
