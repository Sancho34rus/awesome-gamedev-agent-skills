class_name CharacterPreview
extends SubViewportContainer
## Isolated 3D stage that shows the hero with the current equipment.
## Drag to rotate; used by the inventory and the character creator.

var viewport: SubViewport
var model: HeroModel
var camera: Camera3D
var pedestal: MeshInstance3D
var _yaw := 0.0
var _target_yaw := 0.0
var _dragging := false
var _idle_timer := 0.0
var zoom := 1.0:
	set(v):
		zoom = v
		_place_camera()


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X if not Settings.is_mobile() else Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.62)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -30, 0)
	key.light_energy = 1.3
	key.light_color = Color(1.0, 0.95, 0.88)
	viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_energy = 1.0
	rim.light_color = Color(0.55, 0.7, 1.0)
	viewport.add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 0.4, 2.0)
	fill.light_energy = 0.5
	fill.omni_range = 5.0
	fill.light_color = Color(1.0, 0.8, 0.6)
	viewport.add_child(fill)
	# glowing rune pedestal
	pedestal = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.82
	cyl.height = 0.12
	cyl.radial_segments = 48
	pedestal.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.16, 0.13, 0.12)
	pm.roughness = 0.5
	pm.metallic = 0.3
	pedestal.material_override = pm
	pedestal.position.y = -0.06
	viewport.add_child(pedestal)
	var glow := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.72
	ring.outer_radius = 0.78
	ring.rings = 48
	glow.mesh = ring
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.75, 0.3)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.7, 0.25)
	glow.material_override = gm
	glow.position.y = 0.0
	glow.scale.y = 0.3
	viewport.add_child(glow)
	camera = Camera3D.new()
	camera.fov = 30.0
	viewport.add_child(camera)
	_place_camera()


func _place_camera() -> void:
	if camera == null:
		return
	# the 1.8 heroes are ~1.65 m: frame them with room for raised staves
	var dist := 4.9 / zoom
	var look_y := 0.92 + (zoom - 1.0) * 0.5
	var pos := Vector3(0, look_y + 0.2, dist)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, look_y, 0) - pos, Vector3.UP), pos)


func show_hero(look: Dictionary, class_id: StringName, equipment: Dictionary) -> void:
	if model == null:
		model = HeroModel.new()
		viewport.add_child(model)
		model.scale = Vector3.ONE * 0.82
		model.build(look, class_id, equipment)
	elif model.appearance != look or model.class_id != class_id:
		model.build(look, class_id, equipment)
	else:
		model.refresh_equipment(equipment)


func refresh_equipment(equipment: Dictionary) -> void:
	if model:
		model.refresh_equipment(equipment)


func play(anim_name: StringName) -> void:
	if model and model.has_anim(anim_name):
		model.play_action(anim_name, 1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom = clampf(zoom + 0.1, 0.8, 1.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom = clampf(zoom - 0.1, 0.8, 1.8)
	elif event is InputEventScreenTouch:
		_dragging = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseMotion and _dragging:
		_target_yaw += (event as InputEventMouseMotion).relative.x * 0.012
		_idle_timer = 0.0
	elif event is InputEventScreenDrag:
		_target_yaw += (event as InputEventScreenDrag).relative.x * 0.012
		_idle_timer = 0.0


func _process(delta: float) -> void:
	if model == null or not is_visible_in_tree():
		return
	_idle_timer += delta
	if _idle_timer > 4.0 and not _dragging:
		_target_yaw = lerp_angle(_target_yaw, 0.0, delta * 0.8)
	_yaw = lerp_angle(_yaw, _target_yaw, minf(1.0, delta * 10.0))
	model.rotation.y = _yaw
