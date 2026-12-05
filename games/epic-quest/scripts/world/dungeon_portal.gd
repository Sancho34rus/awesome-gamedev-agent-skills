class_name DungeonPortal
extends Interactable
## Swirling stone arch: in towns it opens the list of farm dungeons, inside a
## dungeon it is the way out (and lets you switch to another tier).

@export var is_exit := false
@export var accent := Color(0.7, 0.5, 1.0)

var _swirl: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	interact_radius = 3.2
	prompt = "Покинуть подземелье" if is_exit else "Врата подземелий"
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.36, 0.35, 0.38)
	stone.roughness = 0.85
	# two pillars and a lintel
	for sx: float in [-1.55, 1.55]:
		var p := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 3.6, 0.7)
		p.mesh = bm
		p.material_override = stone
		p.position = Vector3(sx, 1.8, 0)
		add_child(p)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(4.0, 0.6, 0.9)
	top.mesh = tm
	top.material_override = stone
	top.position.y = 3.85
	add_child(top)
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.4
	cm.bottom_radius = 2.6
	cm.height = 0.25
	cm.radial_segments = 16
	base.mesh = cm
	base.material_override = stone
	base.position.y = 0.12
	add_child(base)
	# glowing runes on the lintel
	var rune := StandardMaterial3D.new()
	rune.albedo_color = accent
	rune.emission_enabled = true
	rune.emission = accent
	rune.emission_energy_multiplier = 2.2
	var rm := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(2.6, 0.18, 0.95)
	rm.mesh = rbm
	rm.material_override = rune
	rm.position.y = 3.85
	add_child(rm)
	# portal surface
	_swirl = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.4, 3.3)
	_swirl.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(accent.r, accent.g, accent.b, 0.55)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.emission_enabled = true
	sm.emission = accent
	sm.emission_energy_multiplier = 1.6
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_swirl.material_override = sm
	_swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swirl.position.y = 1.85
	add_child(_swirl)
	var e := Vfx.emitter(self, accent.lerp(Color.WHITE, 0.3), 16, 0.1, 1.6, Vector3(0, 0.6, 0), Vector3(1.0, 1.4, 0.2))
	if e:
		e.position.y = 1.6
	if Settings.quality >= 1:
		var l := OmniLight3D.new()
		l.light_color = accent
		l.light_energy = 1.4
		l.omni_range = 7.0
		l.position = Vector3(0, 2.0, 0.8)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40.0
		l.distance_fade_length = 10.0
		add_child(l)
	# collision: pillars only, the hero may stand right in front
	var body := StaticBody3D.new()
	for sx2: float in [-1.55, 1.55]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.8, 3.6, 0.8)
		cs.shape = box
		cs.position = Vector3(sx2, 1.8, 0)
		body.add_child(cs)
	add_child(body)
	var lbl := Label3D.new()
	lbl.text = "Выход" if is_exit else "Подземелья"
	lbl.font_size = 72
	lbl.outline_size = 16
	lbl.pixel_size = 0.007
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = accent.lerp(Color.WHITE, 0.45)
	lbl.position.y = 4.8
	add_child(lbl)


func _process(delta: float) -> void:
	_t += delta
	if _swirl:
		var sm := _swirl.material_override as StandardMaterial3D
		sm.emission_energy_multiplier = 1.4 + sin(_t * 2.5) * 0.4
		_swirl.scale = Vector3(1.0 + sin(_t * 1.7) * 0.03, 1.0, 1.0)


func interact(_p: Node3D) -> void:
	Audio.play(&"ui_open")
	EventBus.open_ui.emit(&"dungeons", self)
