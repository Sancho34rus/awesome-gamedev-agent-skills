extends Node
## Player settings and graphics quality presets (stored in user://settings.cfg).

signal changed

const PATH := "user://settings.cfg"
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


func _ready() -> void:
	if is_mobile():
		apply_preset(1, false)
	else:
		apply_preset(2, false)
	load_settings()
	apply()


static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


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
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.msaa_3d = Viewport.MSAA_2X if quality >= 2 else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	Engine.max_fps = fps_limit
	_set_bus(&"Master", master_volume)
	_set_bus(&"SFX", sfx_volume)
	_set_bus(&"Music", music_volume)
	changed.emit()


func _set_bus(bus_name: StringName, vol: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.0001)))
		AudioServer.set_bus_mute(idx, vol <= 0.001)


## Applies post-processing according to quality. Called by world scenes.
func configure_environment(env: Environment, sun: DirectionalLight3D) -> void:
	if env:
		var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
		env.glow_enabled = post_effects
		env.ssao_enabled = post_effects and forward_plus and quality >= 2
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = forward_plus and quality >= 3
		env.fog_enabled = true
	if sun:
		sun.shadow_enabled = shadows
		sun.directional_shadow_max_distance = 45.0 * view_distance
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality < 3 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in ["quality", "render_scale", "shadows", "vegetation_density", "particle_density", "view_distance",
			"post_effects", "fps_limit", "master_volume", "sfx_volume", "music_volume", "camera_sensitivity",
			"invert_y", "damage_numbers", "show_fps", "auto_pickup", "camera_shake"]:
		cfg.set_value("settings", key, get(key))
	cfg.save(PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key in cfg.get_section_keys("settings"):
		if key in self:
			set(key, cfg.get_value("settings", key))
