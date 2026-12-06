class_name Vfx
extends RefCounted
## Procedural visual effects. Everything is spawned into the current scene and
## frees itself. Particle counts follow Settings.particle_density (mobile).

const RING_SHADER := preload("res://assets/shaders/fx_ring.gdshader")
const SLASH_SHADER := preload("res://assets/shaders/fx_slash.gdshader")
const GLOW_SHADER := preload("res://assets/shaders/fx_glow.gdshader")
const BEAM_SHADER := preload("res://assets/shaders/loot_beam.gdshader")
const CIRCLE_SHADER := preload("res://assets/shaders/fx_magic_circle.gdshader")

static var _particle_mat: StandardMaterial3D
static var _soft_tex: GradientTexture2D
static var _slash_meshes: Dictionary = {}
static var _sphere: SphereMesh
static var _shadow_mat: ShaderMaterial
static var _shadow_quad: QuadMesh
static var _quad: QuadMesh


static func scene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


static func _add(n: Node3D, pos: Vector3) -> Node3D:
	var root := scene()
	if root == null:
		n.free()
		return null
	root.add_child(n)
	n.global_position = pos
	return n


static func _free_after(n: Node, t: float) -> void:
	var tw := n.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(n.queue_free)


static func soft_texture() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(0.5, 0.0)
		_soft_tex.width = 64
		_soft_tex.height = 64
	return _soft_tex


static func particle_material() -> StandardMaterial3D:
	if _particle_mat == null:
		_particle_mat = StandardMaterial3D.new()
		_particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_particle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_particle_mat.vertex_color_use_as_albedo = true
		_particle_mat.albedo_texture = soft_texture()
		_particle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_particle_mat.no_depth_test = false
		_particle_mat.disable_receive_shadows = true
	return _particle_mat


## Soft contact shadow lying flat under a character (child of `parent`).
static func contact_shadow(parent: Node3D, radius: float) -> MeshInstance3D:
	if _shadow_mat == null:
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = load("res://assets/shaders/contact_shadow.gdshader")
		_shadow_quad = QuadMesh.new()
		_shadow_quad.size = Vector2(2, 2)
		_shadow_quad.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = _shadow_quad
	mi.material_override = _shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(radius, 1.0, radius)
	mi.position.y = 0.04
	parent.add_child(mi)
	return mi


static func glow_material(color: Color, power := 1.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"power", power)
	return m


## One-shot particle burst.
static func burst(pos: Vector3, color: Color, amount := 24, speed := 5.0, size := 0.25, life := 0.6, gravity := -6.0, spread := 180.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(4, int(amount * Settings.particle_density))
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = particle_material()
	p.mesh = q
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r * 1.5, color.g * 1.5, color.b * 1.5, 1))
	grad.set_color(1, Color(color.r, color.g, color.b, 0))
	p.color_ramp = grad
	if _add(p, pos):
		p.emitting = true
		_free_after(p, life + 0.3)


## Looping emitter attached to a node (auras, burning, trails).
static func emitter(parent: Node3D, color: Color, amount := 16, size := 0.2, life := 0.8, velocity := Vector3(0, 1.5, 0), box := Vector3(0.4, 0.4, 0.4)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(2, int(amount * Settings.particle_density))
	p.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = particle_material()
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = velocity.normalized() if velocity.length() > 0.0 else Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = velocity.length() * 0.6
	p.initial_velocity_max = velocity.length()
	p.gravity = Vector3.ZERO
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, 0.9))
	grad.set_color(1, Color(color.r, color.g, color.b, 0))
	p.color_ramp = grad
	parent.add_child(p)
	return p


static func _arc_mesh(angle_deg: float) -> ArrayMesh:
	var key := clampi(int(angle_deg / 10.0), 1, 36)
	if _slash_meshes.has(key):
		return _slash_meshes[key]
	var half := deg_to_rad(key * 10.0) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 20
	for i in seg:
		var a0 := lerpf(-half, half, float(i) / seg)
		var a1 := lerpf(-half, half, float(i + 1) / seg)
		var p := func(a: float, r: float) -> Vector3: return Vector3(sin(a), 0, cos(a)) * r
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var verts := [[p.call(a0, 0.55), Vector2(u0, 0)], [p.call(a0, 1.0), Vector2(u0, 1)], [p.call(a1, 0.55), Vector2(u1, 0)],
			[p.call(a1, 0.55), Vector2(u1, 0)], [p.call(a0, 1.0), Vector2(u0, 1)], [p.call(a1, 1.0), Vector2(u1, 1)]]
		for v: Array in verts:
			st.set_uv(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var m := st.commit()
	_slash_meshes[key] = m
	return m


## Weapon swing arc in front of an attacker.
static func slash(pos: Vector3, forward: Vector3, color: Color, radius := 2.4, angle_deg := 140.0, tilt_deg := 0.0, dur := 0.25) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _arc_mesh(angle_deg)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SLASH_SHADER
	mat.set_shader_parameter(&"color", color)
	mi.material_override = mat
	if _add(mi, pos) == null:
		return
	var f := Vector3(forward.x, 0, forward.z).normalized()
	if f.length() < 0.1:
		f = Vector3.FORWARD
	mi.basis = (Basis.looking_at(-f, Vector3.UP) * Basis(Vector3.BACK, deg_to_rad(tilt_deg))).scaled(Vector3.ONE * radius)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)


static func _quad_flat(size: float) -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * size
	return pm


## Expanding ring on the ground.
static func ring(pos: Vector3, color: Color, radius := 3.0, dur := 0.45) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_flat(2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = RING_SHADER
	mat.set_shader_parameter(&"color", color)
	mi.material_override = mat
	if _add(mi, pos + Vector3.UP * 0.08) == null:
		return
	mi.scale = Vector3.ONE * radius
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), 0.05, 1.0, dur)
	tw.tween_callback(mi.queue_free)


## Danger zone that fills up until the attack lands.
static func telegraph(pos: Vector3, radius: float, dur: float, color := Color(1, 0.25, 0.1, 0.9)) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_flat(2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = RING_SHADER
	mat.set_shader_parameter(&"color", color)
	mat.set_shader_parameter(&"filled", true)
	mi.material_override = mat
	if _add(mi, pos + Vector3.UP * 0.1) == null:
		return null
	mi.scale = Vector3.ONE * radius
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)
	return mi


static func glow_ball(color: Color, radius := 0.3, light := true) -> Node3D:
	var root := Node3D.new()
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 12
		_sphere.rings = 6
	var core := MeshInstance3D.new()
	core.mesh = _sphere
	core.scale = Vector3.ONE * radius * 1.2
	core.material_override = glow_material(Color(1, 1, 1, 1).lerp(color, 0.4), 0.6)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var halo := MeshInstance3D.new()
	halo.mesh = _sphere
	halo.scale = Vector3.ONE * radius * 2.6
	halo.material_override = glow_material(color, 2.2)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	if light and Settings.quality >= 1:
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = 1.6
		l.omni_range = 4.0
		l.shadow_enabled = false
		root.add_child(l)
	return root


## Vertical light column (holy strikes, level up).
static func pillar(pos: Vector3, color: Color, radius := 1.5, height := 12.0, dur := 0.9) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	mat.set_shader_parameter(&"beam_color", color)
	mat.set_shader_parameter(&"intensity", 1.6)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _add(mi, pos + Vector3.UP * height * 0.5) == null:
		return
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1, 1, 1), dur * 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"intensity", v), 1.6, 0.0, dur * 0.75)
	tw.tween_callback(mi.queue_free)


## Jagged lightning between two points.
static func bolt(a: Vector3, b: Vector3, color: Color, dur := 0.25) -> void:
	var root := Node3D.new()
	if _add(root, a) == null:
		return
	var pts: Array[Vector3] = [a]
	var segs := 7
	for i in range(1, segs):
		var p := a.lerp(b, float(i) / segs)
		p += Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
		pts.append(p)
	pts.append(b)
	var mat := glow_material(color, 0.8)
	for i in pts.size() - 1:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		var seg_len := pts[i].distance_to(pts[i + 1])
		box.size = Vector3(0.09, 0.09, seg_len)
		mi.mesh = box
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var mid := (pts[i] + pts[i + 1]) * 0.5
		mi.global_position = mid
		if seg_len > 0.01:
			mi.look_at(pts[i + 1], Vector3.UP if absf((pts[i + 1] - pts[i]).normalized().y) < 0.95 else Vector3.RIGHT)
	burst(b, color, 10, 4.0, 0.2, 0.3)
	_free_after(root, dur)


## At most this many floating numbers at once: in a big fight the oldest
## ordinary ones give way, so the screen never fills up with text.
const MAX_NUMBERS := 12


static func damage_number(pos: Vector3, text: String, color: Color, big := false) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		var live := tree.get_nodes_in_group(&"float_numbers")
		if live.size() >= MAX_NUMBERS:
			if not big:
				return
			var oldest := live[0] as Node
			oldest.remove_from_group(&"float_numbers")
			oldest.queue_free()
	var l := Label3D.new()
	l.add_to_group(&"float_numbers")
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00085 if big else 0.00062
	l.font_size = 64
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.render_priority = 10
	l.outline_render_priority = 9
	if _add(l, pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))) == null:
		return
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + (1.6 if big else 1.1), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if big:
		l.scale = Vector3.ONE * 1.4
		tw.tween_property(l, "scale", Vector3.ONE, 0.25)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


## Hit flash on every mesh under `root` using the overlay shader.
static func flash(root: Node, color := Color(1, 1, 1), strength := 0.8) -> void:
	for mi in ModelLibrary.meshes(root):
		var mat := mi.material_overlay as ShaderMaterial
		if mat == null:
			mat = ShaderMaterial.new()
			mat.shader = preload("res://assets/shaders/overlay_fx.gdshader")
			mi.material_overlay = mat
		mat.set_shader_parameter(&"flash_color", color)
		var tw := mi.create_tween()
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"flash", v), strength, 0.0, 0.18)


## Spinning rune circle that follows `parent` (the casting hero) for `dur`
## seconds, fading in and out. `complexity` 0 gives a plain double ring.
static func cast_circle(parent: Node3D, color: Color, radius := 1.6, dur := 0.6, complexity := 1.0) -> Node3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_flat(2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = CIRCLE_SHADER
	mat.set_shader_parameter(&"color", color)
	mat.set_shader_parameter(&"complexity", complexity)
	mat.set_shader_parameter(&"alpha", 0.0)
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = Vector3.UP * 0.07
	mi.scale = Vector3.ONE * radius * 0.6
	var total := maxf(dur, 0.35)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"spin", v), 0.0, TAU * 0.35 * total + 1.2, total)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"alpha", v), 0.0, 1.0, 0.15)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"alpha", v), 1.0, 0.0, 0.25).set_delay(total - 0.25)
	tw.chain().tween_callback(mi.queue_free)
	return mi


## Glowing orb + sparks on a hand / weapon for the wind-up of a skill.
static func hand_glow(hand: Node3D, color: Color, dur := 0.5, size := 0.18) -> void:
	if hand == null or not hand.is_inside_tree():
		return
	var g := glow_ball(color, size, Settings.quality >= 2)
	hand.add_child(g)
	g.scale = Vector3.ONE * 0.2
	var em := emitter(g, color, 12, 0.08, 0.35, Vector3(0, 1.2, 0), Vector3(0.15, 0.15, 0.15))
	em.emitting = true
	var tw := g.create_tween()
	tw.tween_property(g, "scale", Vector3.ONE, 0.12)
	tw.tween_interval(maxf(0.05, dur - 0.24))
	tw.tween_property(g, "scale", Vector3.ONE * 0.01, 0.12)
	tw.tween_callback(g.queue_free)


## Swirl of sparks rising around the caster.
static func aura_rise(pos: Vector3, color: Color, radius := 1.0, amount := 26) -> void:
	var n := maxi(4, int(amount * Settings.particle_density))
	for i in n:
		var a := TAU * float(i) / n
		var p := pos + Vector3(cos(a), 0.15, sin(a)) * radius
		burst(p, color, 1, 2.6, 0.14, 0.55, 4.5, 15.0)


## Skill name that pops above the hero's head (MMO style).
static func skill_name(pos: Vector3, text: String, color: Color, big := false) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0012 if big else 0.00085
	l.font_size = 56
	l.outline_size = 16
	var f := UiTheme.font(&"title")
	if f:
		l.font = f
	l.modulate = color.lerp(Color.WHITE, 0.35)
	l.outline_modulate = Color(color.r * 0.25, color.g * 0.25, color.b * 0.3, 0.95)
	l.render_priority = 11
	l.outline_render_priority = 10
	if _add(l, pos) == null:
		return
	l.scale = Vector3.ONE * 0.6
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y + 0.7, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.8)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)


## Effect presets used by skills (keyed by SkillData.vfx).
static func skill_cast(vfx: StringName, pos: Vector3, forward: Vector3, color: Color, radius: float, angle: float) -> void:
	match vfx:
		&"slash", &"slash_dual":
			slash(pos + Vector3.UP * 1.0, forward, color, radius, angle, randf_range(-20, 20))
			if vfx == &"slash_dual":
				slash(pos + Vector3.UP * 1.1, forward, color, radius * 0.9, angle, randf_range(15, 30))
		&"slash_heavy", &"poison_slash":
			slash(pos + Vector3.UP * 0.9, forward, color, radius * 1.1, angle, -25.0, 0.3)
			slash(pos + Vector3.UP * 1.1, forward, color.lightened(0.3), radius * 0.95, angle, 20.0, 0.32)
		&"whirl":
			slash(pos + Vector3.UP * 0.9, forward, color, radius, 359.0, 0.0, 0.35)
			ring(pos, color, radius, 0.4)
		&"impact":
			burst(pos + Vector3.UP + forward * 1.4, color, 18, 6.0, 0.25, 0.4)
			ring(pos + forward * 1.4, color, 1.8, 0.3)
		&"shockwave":
			for i in 5:
				var p := pos + forward.normalized() * (1.4 * (i + 1))
				var tw := (Engine.get_main_loop() as SceneTree).create_timer(0.05 * i)
				tw.timeout.connect(func() -> void:
					burst(p, color, 12, 6.0, 0.35, 0.5, -10.0, 40.0)
					ring(p, color, 1.6, 0.35))
		&"frost_nova":
			ring(pos, color, radius, 0.5)
			ring(pos, Color.WHITE, radius * 0.7, 0.4)
			burst(pos + Vector3.UP * 0.5, color, 40, 9.0, 0.3, 0.6, -2.0, 90.0)
		&"holy", &"roar", &"rage", &"heal":
			ring(pos, color, 2.5, 0.6)
			burst(pos + Vector3.UP * 1.0, color, 30, 4.0, 0.3, 0.9, 2.0)
			if vfx == &"holy" or vfx == &"heal":
				pillar(pos, color, 1.0, 6.0, 0.8)
		&"bloom":
			ring(pos, color, radius, 0.8)
			ring(pos, Color(1, 0.8, 0.9), radius * 0.6, 0.6)
			burst(pos + Vector3.UP * 0.5, color, 60, 8.0, 0.35, 1.0, 1.0, 90.0)
			pillar(pos, color, 2.0, 8.0, 1.0)
		&"smoke":
			burst(pos + Vector3.UP * 0.8, Color(0.4, 0.4, 0.45), 50, 3.5, 0.9, 1.4, 0.5)
		&"ground_slam":
			ring(pos, color, radius, 0.45)
			burst(pos, Color(0.6, 0.5, 0.35), 40, 8.0, 0.35, 0.6, -14.0, 70.0)
		&"dash", &"shadow", &"blink":
			burst(pos + Vector3.UP, color, 24, 3.0, 0.3, 0.5, 0.0)
		_:
			burst(pos + Vector3.UP, color, 14, 3.0, 0.25, 0.4)
