class_name SpellFx
extends RefCounted
## Element-specific spell visuals (1.10): living fire with smoke and embers,
## glassy ice crystals, branching flickering lightning, arcane rune orbs,
## nature thorn bolts, blink streaks and meteor craters. Everything is spawned
## into the current scene and frees itself; particle counts follow
## Settings.particle_density, lights are skipped on the lowest preset.

const FIRE_SHADER := preload("res://assets/shaders/fx_fire.gdshader")
const ICE_SHADER := preload("res://assets/shaders/fx_ice.gdshader")

## Element palettes: [main, hot/core].
const PALETTE := {
	"fire": [Color(1.0, 0.45, 0.1), Color(1.0, 0.9, 0.55)],
	"frost": [Color(0.5, 0.85, 1.0), Color(0.92, 0.98, 1.0)],
	"nature": [Color(0.42, 0.95, 0.3), Color(0.9, 1.0, 0.6)],
	"arcane": [Color(0.72, 0.42, 1.0), Color(0.95, 0.85, 1.0)],
	"lightning": [Color(0.55, 0.75, 1.0), Color(0.95, 0.97, 1.0)],
}

static var _smoke_mat: StandardMaterial3D
static var _scorch_mat: StandardMaterial3D
static var _crystal: CylinderMesh
static var _shard: PrismMesh
static var _sphere_hi: SphereMesh
static var _torus: TorusMesh


static func color_of(element: String) -> Color:
	return (PALETTE.get(element, PALETTE["arcane"]) as Array)[0]


static func core_of(element: String) -> Color:
	return (PALETTE.get(element, PALETTE["arcane"]) as Array)[1]


## Projectile visual name for a mage bolt/orb in the given element.
static func element_visual(base: StringName, element: String) -> StringName:
	if element == "" or not PALETTE.has(element):
		return base
	var size := "orb" if base == &"arcane_orb" else "bolt"
	return StringName("%s_%s" % [size, element])


static func _lights() -> bool:
	return Settings.quality >= 1


static func _n(amount: int, lo := 2) -> int:
	return maxi(lo, int(amount * Settings.particle_density))


static func _sphere() -> SphereMesh:
	if _sphere_hi == null:
		_sphere_hi = SphereMesh.new()
		_sphere_hi.radius = 0.5
		_sphere_hi.height = 1.0
		_sphere_hi.radial_segments = 20
		_sphere_hi.rings = 10
	return _sphere_hi


## Alpha-blended (not additive) particles: smoke, steam, dust, debris.
static func smoke_material() -> StandardMaterial3D:
	if _smoke_mat == null:
		_smoke_mat = StandardMaterial3D.new()
		_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_mat.vertex_color_use_as_albedo = true
		_smoke_mat.albedo_texture = Vfx.soft_texture()
		_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_smoke_mat.disable_receive_shadows = true
	return _smoke_mat


static func fire_material(intensity := 2.4, p_seed := 0.0, speed := 1.8) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FIRE_SHADER
	m.set_shader_parameter(&"intensity", intensity)
	m.set_shader_parameter(&"seed", p_seed if p_seed != 0.0 else randf() * 40.0)
	m.set_shader_parameter(&"speed", speed)
	return m


static func ice_material(tint := Color(0.62, 0.9, 1.0)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ICE_SHADER
	m.set_shader_parameter(&"tint", tint)
	return m


static func _mesh(mesh: Mesh, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _light(parent: Node3D, color: Color, energy: float, rng: float) -> OmniLight3D:
	if not _lights():
		return null
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func _gradient(stops: Array) -> Gradient:
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for st: Array in stops:
		offs.append(float(st[0]))
		cols.append(st[1] as Color)
	var g := Gradient.new()
	g.offsets = offs
	g.colors = cols
	return g


## Ground point just below `pos` (short ray, so tree tops and roofs are ignored).
static func ground(pos: Vector3) -> Vector3:
	var root := Vfx.scene()
	if root == null or not root.is_inside_tree() or root.get_viewport() == null:
		return pos
	var w := root.get_viewport().find_world_3d()
	if w == null:
		return pos
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.6, pos + Vector3.DOWN * 4.0, 1)
	var hit := w.direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3) if hit else pos


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	for p: Vector2 in points:
		c.add_point(p)
	return c


## Generic trail/burst particle system with full control (world-space particles).
static func particles(parent: Node, amount: int, life: float, size: float, ramp: Gradient, smoke := false,
		velocity := Vector3.ZERO, spread := 30.0, gravity := Vector3.ZERO, box := Vector3(0.1, 0.1, 0.1),
		grow := false, one_shot := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = _n(amount)
	p.lifetime = life
	p.one_shot = one_shot
	p.explosiveness = 0.9 if one_shot else 0.0
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = smoke_material() if smoke else Vfx.particle_material()
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = velocity.normalized() if velocity.length() > 0.001 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = velocity.length() * 0.5
	p.initial_velocity_max = velocity.length()
	p.gravity = gravity
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.6)]) if grow else _curve([Vector2(0, 1), Vector2(1, 0)])
	p.color_ramp = ramp
	parent.add_child(p)
	if one_shot:
		p.emitting = true
	return p


static func _spawn(n: Node3D, pos: Vector3, life: float) -> Node3D:
	var root := Vfx.scene()
	if root == null:
		n.free()
		return null
	root.add_child(n)
	n.global_position = pos
	var tw := n.create_tween()
	tw.tween_interval(life)
	tw.tween_callback(n.queue_free)
	return n


# ------------------------------------------------------------------ fire
## Fireball body: white-hot core, two counter-scrolling flame shells, flickering light.
static func fire_orb(radius := 0.45, light := true) -> Node3D:
	var root := Node3D.new()
	root.name = "FireOrb"
	var core := _mesh(_sphere(), Vfx.glow_material(Color(1.0, 0.85, 0.5), 0.5), root)
	core.scale = Vector3.ONE * radius * 0.9
	var inner := _mesh(_sphere(), fire_material(2.6, 0.0, 2.2), root)
	inner.scale = Vector3.ONE * radius * 1.7
	var outer := _mesh(_sphere(), fire_material(1.5, 0.0, 1.4), root)
	outer.scale = Vector3.ONE * radius * 2.5
	(outer.material_override as ShaderMaterial).set_shader_parameter(&"scale", 1.2)
	var halo := _mesh(_sphere(), Vfx.glow_material(Color(1.0, 0.35, 0.05, 0.55), 2.6), root)
	halo.scale = Vector3.ONE * radius * 4.0
	if light:
		var l := _light(root, Color(1.0, 0.55, 0.2), 2.4, 6.0)
		if l:
			var tw := l.create_tween().set_loops()
			tw.tween_property(l, "light_energy", 1.7, 0.07)
			tw.tween_property(l, "light_energy", 2.8, 0.09)
	var spin := inner.create_tween().set_loops()
	spin.tween_property(inner, "rotation:y", TAU, 0.9).as_relative()
	return root


## Flame, smoke and ember trail behind a moving fire projectile.
static func fire_trail(parent: Node3D, size := 1.0) -> void:
	particles(parent, 34, 0.42, 0.55 * size, _gradient([
		[0.0, Color(1.6, 1.3, 0.7, 1.0)], [0.35, Color(1.4, 0.55, 0.12, 0.9)], [1.0, Color(0.5, 0.08, 0.02, 0.0)]]),
		false, Vector3(0, 0.8, 0), 40.0, Vector3(0, 1.5, 0), Vector3.ONE * 0.15 * size)
	particles(parent, 18, 1.1, 0.7 * size, _gradient([
		[0.0, Color(0.25, 0.2, 0.18, 0.0)], [0.2, Color(0.22, 0.19, 0.17, 0.5)], [1.0, Color(0.3, 0.3, 0.3, 0.0)]]),
		true, Vector3(0, 1.0, 0), 50.0, Vector3(0, 1.2, 0), Vector3.ONE * 0.18 * size, true)
	particles(parent, 14, 0.7, 0.09 * size, _gradient([
		[0.0, Color(2.0, 1.4, 0.6, 1.0)], [1.0, Color(1.2, 0.3, 0.05, 0.0)]]),
		false, Vector3(0, 2.2, 0), 120.0, Vector3(0, -3.0, 0), Vector3.ONE * 0.2 * size)


## Fiery explosion: expanding burning shell, flash light, sparks, smoke, scorch.
static func explosion(at: Vector3, radius := 3.0, big := false) -> void:
	var pos := ground(at)
	var root := _spawn(Node3D.new(), pos, 2.6) as Node3D
	if root == null:
		return
	var shell := _mesh(_sphere(), fire_material(3.0, 0.0, 3.0), root)
	shell.position.y = radius * 0.25
	shell.scale = Vector3.ONE * radius * 0.3
	var mat := shell.material_override as ShaderMaterial
	var tw := shell.create_tween().set_parallel(true)
	tw.tween_property(shell, "scale", Vector3.ONE * radius * 1.35, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"dissolve", v), 0.0, 1.0, 0.6).set_ease(Tween.EASE_IN)
	var flash := _mesh(_sphere(), Vfx.glow_material(Color(1.0, 0.9, 0.6), 0.4), root)
	flash.position.y = radius * 0.2
	flash.scale = Vector3.ONE * radius * 0.6
	var tf := flash.create_tween()
	tf.tween_property(flash, "scale", Vector3.ONE * 0.01, 0.18)
	var l := _light(root, Color(1.0, 0.55, 0.2), 6.0 if big else 4.0, radius * 3.0)
	if l:
		l.position.y = 1.0
		l.create_tween().tween_property(l, "light_energy", 0.0, 0.5)
	particles(root, 40 if big else 26, 0.8, 0.14, _gradient([
		[0.0, Color(2.0, 1.5, 0.7, 1.0)], [1.0, Color(1.3, 0.3, 0.05, 0.0)]]),
		false, Vector3(0, radius * 3.0, 0), 75.0, Vector3(0, -9.0, 0), Vector3.ONE * 0.3, false, true)
	particles(root, 22 if big else 14, 1.8, radius * 0.7, _gradient([
		[0.0, Color(0.18, 0.15, 0.13, 0.0)], [0.15, Color(0.2, 0.17, 0.15, 0.55)], [1.0, Color(0.35, 0.34, 0.33, 0.0)]]),
		true, Vector3(0, 1.6, 0), 80.0, Vector3(0, 0.8, 0), Vector3(radius * 0.4, 0.3, radius * 0.4), true, true)
	Vfx.ring(pos, Color(1.0, 0.55, 0.2), radius * 1.1, 0.4)
	scorch(pos, radius * (0.75 if big else 0.6), 5.0 if big else 3.0)


## Burnt ground mark that fades out.
static func scorch(pos: Vector3, radius: float, dur := 3.0) -> void:
	if _scorch_mat == null:
		_scorch_mat = StandardMaterial3D.new()
		_scorch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_scorch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_scorch_mat.albedo_texture = Vfx.soft_texture()
		_scorch_mat.vertex_color_use_as_albedo = true
		_scorch_mat.disable_receive_shadows = true
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := _scorch_mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(0.05, 0.03, 0.02, 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _spawn(mi, ground(pos) + Vector3.UP * 0.06, dur + 0.1) == null:
		return
	mi.scale = Vector3(radius, 1, radius)
	mi.rotation.y = randf() * TAU
	var tw := mi.create_tween()
	tw.tween_interval(dur * 0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, dur * 0.5)


# ------------------------------------------------------------------ meteor
## Meteor body: dark rock in a burning shell with a long flame/smoke tail.
static func meteor_body(parent: Node3D) -> void:
	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.8
	sm.radial_segments = 7
	sm.rings = 4
	rock.mesh = sm
	rock.material_override = MeshKit.material(Color(0.12, 0.08, 0.07), 0.0, 0.9)
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rock)
	var tw := rock.create_tween().set_loops()
	tw.tween_property(rock, "rotation", Vector3(TAU, TAU * 0.6, 0), 0.8).as_relative()
	parent.add_child(fire_orb(0.55))
	fire_trail(parent, 1.6)


static func meteor_impact(pos: Vector3, radius := 2.6) -> void:
	explosion(pos, radius, true)
	# flying rock chunks
	var root := _spawn(Node3D.new(), pos, 1.4) as Node3D
	if root == null:
		return
	var rm := MeshKit.material(Color(0.2, 0.14, 0.1), 0.0, 0.9)
	for i in _n(7, 3):
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * randf_range(0.12, 0.28)
		b.mesh = bm
		b.material_override = rm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(b)
		var a := randf() * TAU
		var d := Vector3(cos(a), 0, sin(a)) * randf_range(1.0, radius * 1.1)
		var t := randf_range(0.55, 0.9)
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "position:x", d.x, t)
		tw.tween_property(b, "position:z", d.z, t)
		tw.tween_property(b, "rotation", Vector3(randf() * 9, randf() * 9, 0), t)
		var up := b.create_tween()
		up.tween_property(b, "position:y", randf_range(1.0, 2.2), t * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		up.tween_property(b, "position:y", 0.05, t * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


# ------------------------------------------------------------------ frost
static func _crystal_mesh() -> CylinderMesh:
	if _crystal == null:
		_crystal = CylinderMesh.new()
		_crystal.top_radius = 0.0
		_crystal.bottom_radius = 0.5
		_crystal.height = 1.0
		_crystal.radial_segments = 5
		_crystal.rings = 1
	return _crystal


## Ring(s) of ice crystals bursting out of the ground, then shattering.
static func ice_nova(pos: Vector3, radius := 5.0) -> void:
	var root := _spawn(Node3D.new(), pos, 2.2) as Node3D
	if root == null:
		return
	var tint := Color(0.62, 0.9, 1.0)
	var rings := [[radius * 0.45, 7, 0.9], [radius * 0.8, 12, 1.25]]
	var k := 0
	for r: Array in rings:
		var count := maxi(5, int(int(r[1]) * clampf(Settings.particle_density, 0.5, 1.3)))
		for i in count:
			var a := TAU * (float(i) + randf_range(-0.3, 0.3)) / count + k * 0.3
			var dist := float(r[0]) * randf_range(0.85, 1.1)
			var c := _mesh(_crystal_mesh(), ice_material(tint.lerp(Color.WHITE, randf() * 0.3)), root)
			var h := float(r[2]) * randf_range(0.7, 1.35)
			var w := h * randf_range(0.22, 0.32)
			c.position = Vector3(cos(a) * dist, -h * 0.5, sin(a) * dist)
			# tilt outwards from the centre
			c.rotation = Vector3(0, -a, 0)
			c.rotate_object_local(Vector3.FORWARD, deg_to_rad(randf_range(18.0, 38.0)))
			c.scale = Vector3(w, h, w)
			var delay := 0.04 * k + dist / radius * 0.12
			var tw := c.create_tween()
			tw.tween_interval(delay)
			tw.tween_property(c, "position:y", h * 0.35, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.tween_interval(0.75 + randf() * 0.25)
			var m := c.material_override as ShaderMaterial
			tw.tween_method(func(v: float) -> void: m.set_shader_parameter(&"fade", v), 1.0, 0.0, 0.3)
			tw.parallel().tween_property(c, "scale", Vector3(w * 1.3, h * 0.6, w * 1.3), 0.3)
		k += 1
	# frosted ground disc, cold mist, snow sparkles, shatter shards
	var frost := _mesh(Vfx._quad_flat(2.0), Vfx.glow_material(Color(0.6, 0.85, 1.0, 0.35), 0.1), root)
	frost.position.y = 0.05
	frost.scale = Vector3.ONE * radius * 0.2
	var tf := frost.create_tween()
	tf.tween_property(frost, "scale", Vector3.ONE * radius * 0.9, 0.2).set_ease(Tween.EASE_OUT)
	tf.tween_interval(1.0)
	tf.tween_property(frost, "scale", Vector3.ONE * radius * 0.95, 0.4)
	tf.parallel().tween_property(frost, "transparency", 1.0, 0.4)
	particles(root, 30, 1.6, radius * 0.45, _gradient([
		[0.0, Color(0.85, 0.95, 1.0, 0.0)], [0.15, Color(0.85, 0.95, 1.0, 0.35)], [1.0, Color(0.9, 0.97, 1.0, 0.0)]]),
		true, Vector3(0, 0.6, 0), 90.0, Vector3(0, 0.3, 0), Vector3(radius * 0.6, 0.2, radius * 0.6), true, true)
	particles(root, 40, 1.2, 0.08, _gradient([
		[0.0, Color(1.6, 1.8, 2.0, 1.0)], [1.0, Color(0.6, 0.85, 1.0, 0.0)]]),
		false, Vector3(0, 2.5, 0), 70.0, Vector3(0, -1.5, 0), Vector3(radius * 0.7, 0.3, radius * 0.7), false, true)
	Vfx.ring(pos, Color(0.6, 0.88, 1.0), radius, 0.45)
	Vfx.ring(pos, Color.WHITE, radius * 0.6, 0.35)
	var l := _light(root, Color(0.6, 0.85, 1.0), 3.5, radius * 1.6)
	if l:
		l.position.y = 1.2
		l.create_tween().tween_property(l, "light_energy", 0.0, 0.9)


## Small ice spike projectile (frost basic attack).
static func ice_bolt(parent: Node3D, big := false) -> void:
	var s := 1.6 if big else 1.0
	var c := _mesh(_crystal_mesh(), ice_material(), parent)
	c.rotation_degrees = Vector3(-90, 0, 0)
	c.scale = Vector3(0.16, 0.7, 0.16) * s
	var c2 := _mesh(_crystal_mesh(), ice_material(Color(0.8, 0.95, 1.0)), parent)
	c2.rotation_degrees = Vector3(90, 0, 0)
	c2.position.z = 0.22 * s
	c2.scale = Vector3(0.12, 0.3, 0.12) * s
	parent.add_child(Vfx.glow_ball(color_of("frost"), 0.16 * s, big))
	var spin := c.create_tween().set_loops()
	spin.tween_property(c, "rotation:y", TAU, 0.5).as_relative()
	particles(parent, 20, 0.5, 0.12 * s, _gradient([
		[0.0, Color(1.4, 1.7, 2.0, 0.9)], [1.0, Color(0.5, 0.8, 1.0, 0.0)]]),
		false, Vector3.ZERO, 180.0, Vector3(0, -0.8, 0), Vector3.ONE * 0.08 * s)
	particles(parent, 8, 0.8, 0.35 * s, _gradient([
		[0.0, Color(0.85, 0.95, 1.0, 0.0)], [0.2, Color(0.85, 0.95, 1.0, 0.22)], [1.0, Color(0.9, 0.97, 1.0, 0.0)]]),
		true, Vector3.ZERO, 180.0, Vector3.ZERO, Vector3.ONE * 0.06, true)


static func ice_shatter(pos: Vector3, radius := 1.0) -> void:
	var root := _spawn(Node3D.new(), pos, 1.0) as Node3D
	if root == null:
		return
	if _shard == null:
		_shard = PrismMesh.new()
		_shard.size = Vector3(0.12, 0.22, 0.05)
	var m := ice_material(Color(0.75, 0.95, 1.0))
	for i in _n(8, 4):
		var s := _mesh(_shard, m, root)
		var d := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized() * radius * randf_range(0.6, 1.3)
		var tw := s.create_tween().set_parallel(true)
		tw.tween_property(s, "position", d, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(s, "rotation", Vector3(randf() * 8, randf() * 8, 0), 0.45)
		tw.tween_property(s, "scale", Vector3.ONE * 0.1, 0.5).set_delay(0.2)
	Vfx.burst(pos, Color(0.7, 0.92, 1.0), 14, 3.5, 0.18, 0.45, -3.0)


# ------------------------------------------------------------------ lightning
static func _zigzag(a: Vector3, b: Vector3, depth: int, jitter: float, out: Array[Vector3]) -> void:
	if depth <= 0:
		out.append(b)
		return
	var mid := (a + b) * 0.5
	var dir := (b - a)
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	mid += side * randf_range(-jitter, jitter) + up * randf_range(-jitter, jitter) * 0.6
	_zigzag(a, mid, depth - 1, jitter * 0.55, out)
	_zigzag(mid, b, depth - 1, jitter * 0.55, out)


static func _bolt_path(parent: Node3D, pts: Array[Vector3], core_mat: Material, glow_mat: Material, width: float) -> void:
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var seg := p0.distance_to(p1)
		if seg < 0.01:
			continue
		var mid := (p0 + p1) * 0.5
		var up := Vector3.UP if absf((p1 - p0).normalized().y) < 0.95 else Vector3.RIGHT
		for layer in 2:
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			var w := width if layer == 0 else width * 4.0
			box.size = Vector3(w, w, seg + w * 0.5)
			mi.mesh = box
			mi.material_override = core_mat if layer == 0 else glow_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
			mi.global_position = mid
			mi.look_at(p1, up)


## Branching lightning that re-strikes (flickers) a few times, with a light flash.
static func lightning(a: Vector3, b: Vector3, color: Color, dur := 0.32) -> void:
	var root := Node3D.new()
	if _spawn(root, a, dur + 0.05) == null:
		return
	var core_mat := Vfx.glow_material(Color(1.0, 1.0, 1.0), 0.3)
	var glow_mat := Vfx.glow_material(Color(color.r, color.g, color.b, 0.55), 1.6)
	var dist := a.distance_to(b)
	var strikes := 3
	for s in strikes:
		var holder := Node3D.new()
		holder.set_meta(&"strike", true)
		root.add_child(holder)
		holder.global_position = Vector3.ZERO
		holder.visible = s == 0
		var pts: Array[Vector3] = [a]
		_zigzag(a, b, 4, clampf(dist * 0.12, 0.25, 1.4), pts)
		_bolt_path(holder, pts, core_mat, glow_mat, 0.045)
		# side branches
		for j in 2:
			var from_i := randi_range(3, maxi(3, pts.size() - 4))
			var bp := pts[clampi(from_i, 0, pts.size() - 1)]
			var bdir := (b - a).normalized().rotated(Vector3.UP, randf_range(-1.1, 1.1)) + Vector3(0, randf_range(-0.6, 0.3), 0)
			var be := bp + bdir.normalized() * dist * randf_range(0.12, 0.25)
			var bpts: Array[Vector3] = [bp]
			_zigzag(bp, be, 3, dist * 0.04, bpts)
			_bolt_path(holder, bpts, core_mat, glow_mat, 0.025)
		var tw := holder.create_tween()
		tw.tween_interval(dur * float(s) / strikes)
		tw.tween_callback(func() -> void:
			for c in root.get_children():
				if c.has_meta(&"strike") and c != holder:
					(c as Node3D).visible = false
			holder.visible = true)
	var l := _light(root, color.lerp(Color.WHITE, 0.3), 5.0, 7.0)
	if l:
		l.global_position = b + Vector3.UP * 0.4
		var tl := l.create_tween().set_loops(strikes)
		tl.tween_property(l, "light_energy", 1.0, dur / strikes * 0.6)
		tl.tween_property(l, "light_energy", 5.0, dur / strikes * 0.4)
	var hit := _spawn(Node3D.new(), b, 0.8) as Node3D
	if hit:
		var flash := _mesh(_sphere(), Vfx.glow_material(color.lerp(Color.WHITE, 0.6), 0.5), hit)
		flash.scale = Vector3.ONE * 0.9
		flash.create_tween().tween_property(flash, "scale", Vector3.ONE * 0.05, 0.2)
		particles(hit, 16, 0.4, 0.07, _gradient([
			[0.0, Color(2.0, 2.0, 2.2, 1.0)], [1.0, Color(color.r, color.g, color.b, 0.0)]]),
			false, Vector3(0, 6.0, 0), 160.0, Vector3(0, -12.0, 0), Vector3.ONE * 0.1, false, true)


# ------------------------------------------------------------------ arcane / nature bolts
## Rune orb: bright core, two orbiting rings, sparkle trail.
static func arcane_orb(parent: Node3D, color: Color, big := false) -> void:
	var s := 1.7 if big else 1.0
	parent.add_child(Vfx.glow_ball(color, 0.24 * s, true))
	if _torus == null:
		_torus = TorusMesh.new()
		_torus.inner_radius = 0.42
		_torus.outer_radius = 0.5
		_torus.rings = 24
		_torus.ring_segments = 4
	var ring_mat := Vfx.glow_material(color.lerp(Color.WHITE, 0.35), 0.4)
	for i in 2:
		var piv := Node3D.new()
		parent.add_child(piv)
		piv.rotation = Vector3(0.9 if i == 0 else -0.6, 0, 0.5 if i == 0 else -0.9)
		var r := _mesh(_torus, ring_mat, piv)
		r.scale = Vector3.ONE * 0.75 * s
		var tw := piv.create_tween().set_loops()
		tw.tween_property(piv, "rotation:y", TAU * (1.0 if i == 0 else -1.0), 0.6 + i * 0.25).as_relative()
	particles(parent, 26, 0.5, 0.11 * s, _gradient([
		[0.0, Color(color.r * 2.0, color.g * 2.0, color.b * 2.0, 1.0)], [1.0, Color(color.r, color.g, color.b, 0.0)]]),
		false, Vector3.ZERO, 180.0, Vector3.ZERO, Vector3.ONE * 0.12 * s)
	particles(parent, 10, 0.35, 0.5 * s, _gradient([
		[0.0, Color(color.r, color.g, color.b, 0.7)], [1.0, Color(color.r, color.g, color.b, 0.0)]]),
		false, Vector3.ZERO, 0.0, Vector3.ZERO, Vector3.ONE * 0.02)


static func arcane_burst(pos: Vector3, color: Color, radius := 1.2) -> void:
	var root := _spawn(Node3D.new(), pos, 1.0) as Node3D
	if root == null:
		return
	var shell := _mesh(_sphere(), Vfx.glow_material(color, 1.4), root)
	shell.scale = Vector3.ONE * 0.2
	var tw := shell.create_tween().set_parallel(true)
	tw.tween_property(shell, "scale", Vector3.ONE * radius * 1.8, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(shell, "transparency", 1.0, 0.35)
	var l := _light(root, color, 3.0, radius * 3.0)
	if l:
		l.create_tween().tween_property(l, "light_energy", 0.0, 0.35)
	particles(root, 22, 0.55, 0.1, _gradient([
		[0.0, Color(2.0, 1.8, 2.2, 1.0)], [1.0, Color(color.r, color.g, color.b, 0.0)]]),
		false, Vector3(0, radius * 4.0, 0), 180.0, Vector3(0, -2.0, 0), Vector3.ONE * 0.1, false, true)
	Vfx.ring(ground(pos), color, radius * 1.4, 0.35)


## Thorny seed bolt with leaves swirling behind it.
static func nature_bolt(parent: Node3D, color: Color, big := false) -> void:
	var s := 1.6 if big else 1.0
	parent.add_child(Vfx.glow_ball(color, 0.18 * s, big))
	var thorn_mat := MeshKit.material(Color(0.3, 0.5, 0.15), 0.0, 0.6)
	for i in 3:
		var t := _mesh(_crystal_mesh(), thorn_mat, parent)
		t.rotation_degrees = Vector3(-90 + (i - 1) * 22, (i - 1) * 25, 0)
		t.scale = Vector3(0.09, 0.55, 0.09) * s
	particles(parent, 14, 0.9, 0.16 * s, _gradient([
		[0.0, Color(0.5, 1.2, 0.35, 1.0)], [1.0, Color(0.25, 0.6, 0.15, 0.0)]]),
		false, Vector3(0, 0.6, 0), 180.0, Vector3(0, -1.0, 0), Vector3.ONE * 0.12 * s)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.35, 0.7, 0.2)
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaves := CPUParticles3D.new()
	leaves.amount = _n(8)
	leaves.lifetime = 0.8
	leaves.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.07) * s
	q.material = leaf_mat
	leaves.mesh = q
	leaves.particle_flag_rotate_y = true
	leaves.angular_velocity_min = -360.0
	leaves.angular_velocity_max = 360.0
	leaves.spread = 180.0
	leaves.initial_velocity_min = 0.3
	leaves.initial_velocity_max = 1.0
	leaves.gravity = Vector3(0, -1.2, 0)
	leaves.scale_amount_curve = _curve([Vector2(0, 1), Vector2(1, 0)])
	parent.add_child(leaves)


static func nature_burst(pos: Vector3, color: Color, radius := 1.2) -> void:
	Vfx.burst(pos, color, 18, 4.0, 0.22, 0.6, -4.0)
	Vfx.burst(pos, Color(0.35, 0.65, 0.2), 10, 3.0, 0.14, 0.9, -6.0)
	Vfx.ring(ground(pos), color, radius * 1.3, 0.4)


# ------------------------------------------------------------------ blink
## Teleport: implosion at the start, streak, flash and shockwave at the arrival.
static func blink(from: Vector3, to: Vector3, color: Color) -> void:
	var a := _spawn(Node3D.new(), from + Vector3.UP, 0.7) as Node3D
	if a:
		var g := _mesh(_sphere(), Vfx.glow_material(color, 1.0), a)
		g.scale = Vector3(1.2, 2.2, 1.2)
		var tw := g.create_tween().set_parallel(true)
		tw.tween_property(g, "scale", Vector3(0.02, 2.8, 0.02), 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
		particles(a, 20, 0.45, 0.1, _gradient([
			[0.0, Color(color.r * 2, color.g * 2, color.b * 2, 1)], [1.0, Color(color.r, color.g, color.b, 0)]]),
			false, Vector3(0, 1.2, 0), 180.0, Vector3(0, 2.0, 0), Vector3(0.4, 0.8, 0.4), false, true)
	var span := from.distance_to(to)
	if span > 0.5:
		var s := _spawn(Node3D.new(), (from + to) * 0.5 + Vector3.UP, 0.5) as Node3D
		if s:
			var box := BoxMesh.new()
			box.size = Vector3(0.12, 0.12, span)
			var streak := _mesh(box, Vfx.glow_material(color.lerp(Color.WHITE, 0.4), 0.3), s)
			s.look_at(to + Vector3.UP, Vector3.UP)
			var ts := streak.create_tween()
			ts.tween_property(streak, "scale", Vector3(0.05, 0.05, 1.0), 0.3)
			ts.parallel().tween_property(streak, "transparency", 1.0, 0.3)
	var b := _spawn(Node3D.new(), to + Vector3.UP, 1.0) as Node3D
	if b:
		var flash := _mesh(_sphere(), Vfx.glow_material(color.lerp(Color.WHITE, 0.5), 0.6), b)
		flash.scale = Vector3(0.1, 2.4, 0.1)
		var tf := flash.create_tween()
		tf.tween_property(flash, "scale", Vector3(1.4, 2.4, 1.4), 0.1)
		tf.tween_property(flash, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
		var l := _light(b, color, 4.0, 6.0)
		if l:
			l.create_tween().tween_property(l, "light_energy", 0.0, 0.4)
		particles(b, 26, 0.6, 0.12, _gradient([
			[0.0, Color(color.r * 2, color.g * 2, color.b * 2, 1)], [1.0, Color(color.r, color.g, color.b, 0)]]),
			false, Vector3(0, 3.5, 0), 180.0, Vector3(0, -2.0, 0), Vector3(0.3, 0.6, 0.3), false, true)
	Vfx.ring(to, color, 2.4, 0.35)


# ------------------------------------------------------------------ projectile glue
## Builds the visual for spell projectiles. Returns false for unknown kinds.
static func build_projectile(kind: StringName, parent: Node3D, color: Color) -> bool:
	var k := String(kind)
	var big := k.begins_with("orb_") or kind == &"arcane_orb"
	match kind:
		&"fireball":
			parent.add_child(fire_orb(0.42))
			fire_trail(parent, 1.0)
			return true
		&"meteor":
			meteor_body(parent)
			return true
		&"arcane_bolt", &"arcane_orb":
			arcane_orb(parent, color, big)
			return true
		&"thorn", &"vine_orb":
			nature_bolt(parent, color, kind == &"vine_orb")
			return true
	if k.begins_with("bolt_") or k.begins_with("orb_"):
		var el := k.get_slice("_", 1)
		match el:
			"fire":
				parent.add_child(fire_orb(0.3 if big else 0.18, big))
				fire_trail(parent, 0.8 if big else 0.5)
			"frost":
				ice_bolt(parent, big)
			"nature":
				nature_bolt(parent, color, big)
			_:
				arcane_orb(parent, color, big)
		return true
	return false


## Impact visual for spell projectiles. Returns false for unknown kinds.
static func projectile_impact(kind: StringName, at: Vector3, color: Color, radius: float) -> bool:
	var k := String(kind)
	var r := maxf(radius, 1.0)
	match kind:
		&"fireball":
			explosion(at, maxf(radius, 2.0))
			return true
		&"meteor":
			return true   # handled by the meteor skill / boss (meteor_impact)
		&"arcane_bolt", &"arcane_orb":
			arcane_burst(at, color, r)
			return true
		&"thorn", &"vine_orb":
			nature_burst(at, color, r)
			return true
	if k.begins_with("bolt_") or k.begins_with("orb_"):
		match k.get_slice("_", 1):
			"fire":
				if radius > 1.5:
					explosion(at, radius)
				else:
					Vfx.burst(at, color, 16, 4.0, 0.25, 0.45, -4.0)
					scorch(at, 0.6, 1.5)
			"frost":
				ice_shatter(at, r)
			"nature":
				nature_burst(at, color, r)
			_:
				arcane_burst(at, color, r)
		return true
	return false
