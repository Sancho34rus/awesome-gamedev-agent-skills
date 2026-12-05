class_name Waystone
extends Interactable
## Teleport stone. Walking up to it attunes the hero (remembered in the save);
## using it opens the travel window: any attuned stone of this region, or the
## hub stone of every unlocked region.

@export var stone_id: StringName = &""
@export var display_name := ""
@export var region_id: StringName = &""

const ATTUNE_RADIUS := 7.0

var _crystal: Node3D
var _light: OmniLight3D
var _t := 0.0
var _check := 0.0


func _ready() -> void:
	super._ready()
	add_to_group(&"waystone")
	interact_radius = 3.2
	prompt = "Камень телепортации"
	_build_visual()


func key() -> StringName:
	return StringName("%s/%s" % [region_id, stone_id])


func is_attuned() -> bool:
	return GameState.waystones.has(key())


func _build_visual() -> void:
	# stone base
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.35
	cyl.height = 0.45
	cyl.radial_segments = 8
	base.mesh = cyl
	base.position.y = 0.22
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.45, 0.47, 0.52)
	sm.roughness = 0.9
	base.material_override = sm
	add_child(base)
	# runic pillar
	var pillar := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.7, 2.2, 0.5)
	pillar.mesh = pm
	pillar.position.y = 1.5
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.36, 0.38, 0.45)
	pmat.roughness = 0.75
	pmat.emission_enabled = true
	pmat.emission = Color(0.25, 0.6, 1.0)
	pmat.emission_energy_multiplier = 0.35
	pillar.material_override = pmat
	add_child(pillar)
	# floating crystal
	_crystal = Node3D.new()
	_crystal.position.y = 3.2
	add_child(_crystal)
	var cm := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.32
	sph.height = 0.9
	sph.radial_segments = 6
	sph.rings = 2
	cm.mesh = sph
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.5, 0.85, 1.0, 0.85)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.emission_enabled = true
	cmat.emission = Color(0.35, 0.75, 1.0)
	cmat.emission_energy_multiplier = 2.5
	cmat.metallic = 0.3
	cmat.roughness = 0.15
	cm.material_override = cmat
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystal.add_child(cm)
	if Settings.quality >= 1:
		_light = OmniLight3D.new()
		_light.light_color = Color(0.45, 0.75, 1.0)
		_light.light_energy = 1.2
		_light.omni_range = 6.0
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 40.0
		_light.distance_fade_length = 10.0
		_crystal.add_child(_light)
	var e := Vfx.emitter(self, Color(0.5, 0.85, 1.0), 12, 0.1, 2.0, Vector3(0, 0.8, 0), Vector3(0.9, 0.2, 0.9))
	if e:
		e.position.y = 0.5
		e.gravity = Vector3(0, 0.6, 0)
	# collision so the hero walks around it
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.9
	shape.height = 2.6
	cs.shape = shape
	cs.position.y = 1.3
	body.add_child(cs)
	add_child(body)
	var lbl := Label3D.new()
	lbl.text = display_name
	lbl.font_size = 64
	lbl.outline_size = 14
	lbl.pixel_size = 0.006
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.modulate = Color(0.75, 0.9, 1.0)
	lbl.position.y = 4.1
	add_child(lbl)


func _process(delta: float) -> void:
	_t += delta
	if _crystal:
		_crystal.rotation.y += delta * 1.2
		_crystal.position.y = 3.2 + sin(_t * 2.0) * 0.12
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	if is_attuned():
		return
	var pl := get_tree().get_first_node_in_group(&"player") as Node3D
	if pl and pl.global_position.distance_to(global_position) < ATTUNE_RADIUS:
		attune()


func attune() -> void:
	if is_attuned():
		return
	GameState.waystones.append(key())
	GameState.mark_dirty()
	Audio.play(&"buff")
	Vfx.pillar(global_position, Color(0.45, 0.8, 1.0), 1.2, 7.0, 1.0)
	EventBus.notify.emit("Камень телепортации активирован: %s" % display_name, Color(0.55, 0.85, 1.0))


func interact(_p: Node3D) -> void:
	attune()
	Audio.play(&"ui_open")
	EventBus.open_ui.emit(&"teleport", self)
