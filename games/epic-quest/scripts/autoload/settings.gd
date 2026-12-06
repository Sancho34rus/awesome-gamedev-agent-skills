extends Node
## Player settings and graphics quality presets (stored in user://settings.cfg).

signal changed

var path := "user://settings.cfg"
const QUALITY_NAMES := ["Низкое", "Среднее", "Высокое", "Ультра"]

var quality := 2
var render_scale := 1.0
var shadows := true
var vegetation_density := 1.0
var particle_density := 1.0
var view_distance := 1.0
var post_effects := true
var fps_limit := 60
var master_volume := 0.8
var sfx_volume := 0.9
var music_volume := 0.55
var camera_sensitivity := 1.0
var invert_y := false
var damage_numbers := true
var show_fps := false
var auto_pickup := true
var camera_shake := true
var fullscreen := false
var vsync := true
var ui_scale := 1.0
## Multiplies every font size in menus and windows (phones default larger:
## the screen is small and held further from the eyes than it seems).
var text_scale := 1.0
var hud_frame_pos := 0      ## hero HP/MP panel: 0 top-left, 1 top-centre, 2 top-right (by the map)
## Enemy strength: 0 easy, 1 normal, 2 hard (see enemy_damage_mult & co.).
var difficulty := 1
var autosave := true
var vibration := true        ## short vibration on heavy hits (phones)
## Opening a window (bag, map, shop…) pauses the world. Off by default: the
## hero keeps fighting (auto-battle, the attacked target) while you look around.
var pause_in_menus := false
var seen_update := ""         ## last update whose «Что нового» notes were opened
## Auto-loot picks up equipment only from this rarity on (0 all, 1 green, 2 blue, 3 purple, 4 gold, 5 red).
## Gold, materials and potions are always picked up.
var pickup_min_rarity := 0
const PICKUP_NAMES := ["Всё (от серых)", "От зелёных", "От синих", "От фиолетовых", "От золотых (легендарные)", "Только красные (мифические)"]
## PC controls: 0 = mouse like Lineage 2 (left click: walk / attack / talk,
## hold right button: turn the camera), 1 = action (captured mouse, LMB attack).
var control_mode := 0:
	set(v):
		control_mode = clampi(int(v), 0, 1)
		InputState.click_mode = control_mode == 0 and not is_mobile()
const CONTROL_NAMES := ["Мышь (как Lineage 2)", "Экшен (захват мыши)"]
## Bumped when a default layout changes so old settings files pick it up.
const LAYOUT_VERSION := 2
const DIFFICULTY_NAMES := ["Лёгкая", "Обычная", "Сложная"]
const TEXT_SCALE_MIN := 0.9
const TEXT_SCALE_MAX := 1.4

## Keyboard actions the player can rebind, in the order shown in Settings.
const REBINDABLE: Array = [
	[&"move_forward", "Вперёд"], [&"move_back", "Назад"], [&"move_left", "Влево"], [&"move_right", "Вправо"],
	[&"jump", "Прыжок"], [&"dodge", "Перекат"], [&"attack", "Атака (кроме ЛКМ)"], [&"heavy_attack", "Сильная атака (кроме ПКМ)"],
	[&"skill_1", "Навык 1"], [&"skill_2", "Навык 2"], [&"skill_3", "Навык 3"], [&"skill_4", "Навык 4"], [&"skill_5", "Навык 5"], [&"skill_6", "Навык 6"],
	[&"ultimate", "Ультимейт"], [&"interact", "Взаимодействие"], [&"target_next", "Следующая цель"],
	[&"potion_hp", "Зелье здоровья"], [&"potion_mp", "Зелье маны"],
	[&"menu_inventory", "Сумка"], [&"menu_skills", "Навыки"], [&"menu_quests", "Задания"],
	[&"menu_map", "Карта"], [&"menu_character", "Герой"], [&"auto_hunt", "Автоохота вкл/выкл"],
]
## Keys that can never be bound: Esc opens the pause menu / cancels, Alt frees
## the mouse cursor, Meta belongs to the OS.
const RESERVED_KEYS: Array[Key] = [KEY_ESCAPE, KEY_ALT, KEY_META]
const KEY_NAMES := {"Space": "Пробел", "Escape": "Esc", "Enter": "Enter", "Kp Enter": "Num Enter", "Backspace": "Backspace",
	"Left": "←", "Right": "→", "Up": "↑", "Down": "↓", "Ctrl": "Ctrl", "Shift": "Shift", "Tab": "Tab", "Capslock": "Caps Lock"}
var key_binds := {}        ## action -> physical keycode the player chose (only changed ones)
var _default_keys := {}    ## action -> physical keycode from project.godot


func _ready() -> void:
	for entry: Array in REBINDABLE:
		var ev := _key_event(entry[0])
		if ev:
			_default_keys[entry[0]] = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	if is_mobile():
		apply_preset(1, false)
		ui_scale = 1.15
		text_scale = 1.2
	else:
		apply_preset(2, false)
	control_mode = control_mode   # mouse binds for the default control scheme
	load_settings()
	apply()


## True on phones/tablets. `-- --mobile-ui` on the command line forces the
## mobile UI on desktop (for testing touch layouts).
static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") \
		or OS.get_cmdline_user_args().has("--mobile-ui")


func apply_preset(q: int, emit := true) -> void:
	quality = clampi(q, 0, 3)
	match quality:
		0:
			render_scale = 0.7; shadows = false; vegetation_density = 0.35; particle_density = 0.35; view_distance = 0.6; post_effects = false
		1:
			render_scale = 0.85; shadows = true; vegetation_density = 0.6; particle_density = 0.6; view_distance = 0.8; post_effects = false
		2:
			render_scale = 1.0; shadows = true; vegetation_density = 1.0; particle_density = 1.0; view_distance = 1.0; post_effects = true
		3:
			render_scale = 1.0; shadows = true; vegetation_density = 1.4; particle_density = 1.3; view_distance = 1.4; post_effects = true
	if emit:
		apply()


func apply() -> void:
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = render_scale
		# FSR 1 keeps edges sharp when the 3D image is rendered below native size
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 0.99 and _fsr_supported() else Viewport.SCALING_3D_MODE_BILINEAR
		vp.fsr_sharpness = 0.35
		# real multisampling from "medium" up (cheap on tile-based phone GPUs)
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][clampi(quality, 0, 3)]
		vp.use_debanding = quality >= 2
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		# characters are smooth subdivided meshes; keep their detail until far away
		vp.mesh_lod_threshold = [2.5, 1.5, 1.0, 0.75][clampi(quality, 0, 3)]
	Engine.max_fps = fps_limit
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	_apply_key_binds()
	var root := get_tree().root if is_inside_tree() else null
	if root:
		root.content_scale_factor = clampf(ui_scale, 0.8, 1.25)
		if not is_mobile() and DisplayServer.get_name() != "headless":
			var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
			var cur := DisplayServer.window_get_mode()
			var is_full := cur == DisplayServer.WINDOW_MODE_FULLSCREEN or cur == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
			if fullscreen != is_full:
				DisplayServer.window_set_mode(want)
	_set_bus(&"Master", master_volume)
	_set_bus(&"SFX", sfx_volume)
	_set_bus(&"Music", music_volume)
	changed.emit()


func _set_bus(bus_name: StringName, vol: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.0001)))
		AudioServer.set_bus_mute(idx, vol <= 0.001)


## FSR upscaling needs a RenderingDevice renderer (not Compatibility).
static func _fsr_supported() -> bool:
	return RenderingServer.get_current_rendering_method() in ["forward_plus", "mobile"]


## Applies post-processing according to quality. Called by world scenes.
func configure_environment(env: Environment, sun: DirectionalLight3D) -> void:
	if env:
		var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
		env.glow_enabled = post_effects or quality >= 1
		env.ssao_enabled = post_effects and forward_plus and quality >= 2
		env.ssil_enabled = post_effects and forward_plus and quality >= 2
		env.ssr_enabled = post_effects and forward_plus and quality >= 3
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = forward_plus and quality >= 2
		env.fog_enabled = true
	if sun:
		sun.shadow_enabled = shadows
		sun.directional_shadow_max_distance = 45.0 * view_distance
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_blend_splits = quality >= 2
		# a soft penumbra (PCSS) only on the highest preset
		sun.light_angular_distance = 0.6 if quality >= 3 else 0.0


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in ["quality", "render_scale", "shadows", "vegetation_density", "particle_density", "view_distance",
			"post_effects", "fps_limit", "master_volume", "sfx_volume", "music_volume", "camera_sensitivity",
			"invert_y", "damage_numbers", "show_fps", "auto_pickup", "camera_shake", "fullscreen", "vsync", "ui_scale", "text_scale", "hud_frame_pos",
			"difficulty", "autosave", "vibration", "pickup_min_rarity", "control_mode", "pause_in_menus", "seen_update"]:
		cfg.set_value("settings", key, get(key))
	cfg.set_value("settings", "layout_version", LAYOUT_VERSION)
	for action: StringName in key_binds:
		cfg.set_value("keys", String(action), int(key_binds[action]))
	cfg.save(path)


## Restores every option to the defaults for this device and saves them.
func reset_defaults() -> void:
	master_volume = 0.8
	sfx_volume = 0.9
	music_volume = 0.55
	camera_sensitivity = 1.0
	invert_y = false
	damage_numbers = true
	show_fps = false
	auto_pickup = true
	camera_shake = true
	fullscreen = false
	vsync = true
	key_binds.clear()
	ui_scale = 1.15 if is_mobile() else 1.0
	text_scale = 1.2 if is_mobile() else 1.0
	fps_limit = 60
	hud_frame_pos = 0
	difficulty = 1
	autosave = true
	vibration = true
	pause_in_menus = false
	pickup_min_rarity = 0
	control_mode = 0
	apply_preset(1 if is_mobile() else 2, false)
	apply()
	save_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	if cfg.has_section("settings"):
		for key in cfg.get_section_keys("settings"):
			if key in self and key != "path":
				set(key, cfg.get_value("settings", key))
	key_binds.clear()
	if cfg.has_section("keys"):
		for action: String in cfg.get_section_keys("keys"):
			var k := int(cfg.get_value("keys", action, 0))
			if _default_keys.has(StringName(action)) and k > 0 and not RESERVED_KEYS.has(k as Key):
				key_binds[StringName(action)] = k
	text_scale = clampf(text_scale, TEXT_SCALE_MIN, TEXT_SCALE_MAX)
	hud_frame_pos = clampi(int(hud_frame_pos), 0, 2)
	difficulty = clampi(int(difficulty), 0, 2)
	autosave = autosave == true
	vibration = vibration == true
	pickup_min_rarity = clampi(int(pickup_min_rarity), 0, PICKUP_NAMES.size() - 1)
	seen_update = str(seen_update)
	control_mode = control_mode   # re-applies the mouse binds
	# the HUD layout of version 2 follows the reference art: hero panel top-left
	if int(cfg.get_value("settings", "layout_version", 1)) < LAYOUT_VERSION:
		hud_frame_pos = 0


## Mouse-driven controls (click to move / attack, RMB camera) are active.
func click_controls() -> bool:
	return InputState.clicking()


func enemy_damage_mult() -> float:
	return [0.7, 1.0, 1.35][clampi(difficulty, 0, 2)]


func enemy_hp_mult() -> float:
	return [0.8, 1.0, 1.3][clampi(difficulty, 0, 2)]


func xp_mult() -> float:
	return [1.0, 1.0, 1.25][clampi(difficulty, 0, 2)]


## Short haptic pulse on phones (when enabled).
func vibrate(ms: int) -> void:
	if vibration and (OS.has_feature("android") or OS.has_feature("ios")):
		Input.vibrate_handheld(ms)


# ------------------------------------------------------------------ key bindings
func _key_event(action: StringName) -> InputEventKey:
	if not InputMap.has_action(action):
		return null
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return ev
	return null


## Physical keycode currently bound to `action` (its first keyboard key).
func key_of(action: StringName) -> Key:
	return int(key_binds.get(action, _default_keys.get(action, KEY_NONE))) as Key


func default_key_of(action: StringName) -> Key:
	return int(_default_keys.get(action, KEY_NONE)) as Key


## Readable name of a key for the current keyboard layout ("Пробел", "Q", "Tab").
static func key_name(k: Key) -> String:
	if k == KEY_NONE:
		return "—"
	var shown := k
	if DisplayServer.get_name() != "headless":
		var mapped := DisplayServer.keyboard_get_keycode_from_physical(k)
		if mapped != KEY_NONE:
			shown = mapped
	var n := OS.get_keycode_string(shown)
	return String(KEY_NAMES.get(n, n))


## Short key hint for HUD buttons/tooltips.
func key_label(action: StringName) -> String:
	return key_name(key_of(action))


## Binds `k` to `action`. If another action used that key, the two swap keys
## (so nothing is left unbound). Returns the action that was swapped, or &"".
func bind_key(action: StringName, k: Key) -> StringName:
	if not _default_keys.has(action) or RESERVED_KEYS.has(k) or k == KEY_NONE:
		return &""
	var old := key_of(action)
	var swapped: StringName = &""
	for entry: Array in REBINDABLE:
		var other: StringName = entry[0]
		if other != action and key_of(other) == k:
			_set_bind(other, old)
			swapped = other
			break
	_set_bind(action, k)
	_apply_key_binds()
	changed.emit()
	return swapped


func _set_bind(action: StringName, k: Key) -> void:
	if k == default_key_of(action):
		key_binds.erase(action)
	else:
		key_binds[action] = int(k)


func reset_key_binds() -> void:
	key_binds.clear()
	_apply_key_binds()
	changed.emit()


func action_title(action: StringName) -> String:
	for entry: Array in REBINDABLE:
		if entry[0] == action:
			return entry[1]
	return String(action)


## Rewrites the first keyboard event of every rebindable action in the InputMap.
func _apply_key_binds() -> void:
	for action: StringName in _default_keys:
		var ev := _key_event(action)
		if ev == null:
			continue
		ev.physical_keycode = key_of(action)
		ev.keycode = KEY_NONE
