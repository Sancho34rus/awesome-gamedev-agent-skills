class_name LootDrop
extends Node3D
## An item or gold lying in the world. Pops out of the enemy in an arc, then
## floats with a rarity-coloured light beam and name plate. Picked up by
## walking over it (auto-pickup setting) or with the interact button.

const PICKUP_RADIUS := 1.6
const GOLD_MAGNET := 4.5
## With auto-pickup on, everything that lands this close to the hero (i.e. what
## the monsters he just killed dropped) flies to him on its own.
const AUTO_LOOT_RANGE := 25.0
const AUTO_LOOT_DELAY := 0.3   ## seconds on the ground first, so the drop is seen
const FULL_WARN_EVERY := 4.0
static var _last_full_warn := -100.0

var item: ItemInstance
var gold := 0
var interact_radius := 2.2
var _visual: Node3D
var _label: Label3D
var _beam: MeshInstance3D
var _age := 0.0
var _landed := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 0.55
var _picked := false
var _base_y := 0.0
var no_auto_pickup := false   ## items the hero dropped on purpose
var _landed_at := 0.0
var _flying_home := false

static var _beam_shader: Shader
const HOVER := 0.6


## Thin glowing edge in the rarity colour around the item's own silhouette.
func _outline(root: Node3D, col: Color, rarity: int) -> void:
	var ov := ShaderMaterial.new()
	ov.shader = load("res://assets/shaders/overlay_fx.gdshader")
	ov.set_shader_parameter(&"flash", 0.0)
	ov.set_shader_parameter(&"rim_color", col.lerp(Color.WHITE, 0.15))
	ov.set_shader_parameter(&"rim", 0.35 + 0.12 * rarity)
	for mi in ModelLibrary.meshes(root):
		mi.material_overlay = ov
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


static func spawn_item(origin: Vector3, it: ItemInstance) -> LootDrop:
	var d := LootDrop.new()
	d.item = it
	_launch(d, origin)
	return d


static func spawn_gold(origin: Vector3, amount: int) -> LootDrop:
	var d := LootDrop.new()
	d.gold = amount
	_launch(d, origin)
	return d


static func _launch(d: LootDrop, origin: Vector3) -> void:
	var root := Vfx.scene()
	if root == null:
		return
	root.add_child(d)
	d.global_position = origin
	d._from = origin
	var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.8, 2.4)
	var land := origin + off
	land.y = CombatMath.ground_height(d.get_world_3d(), land, origin.y - 0.8) + 0.05
	d._to = land


func _ready() -> void:
	if item:
		add_to_group(&"interactable")
		add_to_group(&"loot")
		var dat := item.data()
		# the real item model, big enough to recognise from the game camera,
		# slightly tilted so a blade never shows only its edge
		_visual = ItemVisuals.build(dat, item.rarity, 1.05 if dat.is_equipment() else 0.62)
		ItemVisuals.apply_rank_finish(_visual, dat)
		add_child(_visual)
		_visual.position.y = HOVER
		(_visual.get_child(0) as Node3D).rotation.z = 0.32
		_outline(_visual, Rarity.color(item.rarity), item.rarity)
		if item.rarity >= Rarity.UNCOMMON:
			_make_beam(Rarity.color(item.rarity), item.rarity)
		if item.rarity >= Rarity.RARE:
			var sp := Vfx.emitter(self, Rarity.color(item.rarity), 6 + item.rarity * 2, 0.05, 1.4, Vector3(0, 0.6, 0), Vector3(0.35, 0.1, 0.35))
			if sp:
				sp.position.y = 0.1
		_label = Label3D.new()
		_label.text = item.display_name() + (" ×%d" % item.quantity if item.quantity > 1 else "")
		_label.modulate = Rarity.color(item.rarity)
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.pixel_size = 0.0045
		_label.font_size = 36
		_label.outline_size = 10
		_label.no_depth_test = true
		_label.position = Vector3(0, 1.25, 0)
		_label.visible = false
		add_child(_label)
	else:
		add_to_group(&"loot")
		_visual = Node3D.new()
		add_child(_visual)
		var coins := clampi(1 + gold / 15, 1, 5)
		for i in coins:
			var c := ModelLibrary.instance("res://assets/models/dungeon/coin.glb")
			if c == null:
				var cm := CylinderMesh.new()
				cm.top_radius = 0.12
				cm.bottom_radius = 0.12
				cm.height = 0.03
				var mi := MeshInstance3D.new()
				mi.mesh = cm
				mi.material_override = MeshKit.material(Color(1.0, 0.8, 0.25), 1.0, 0.25)
				c = mi
			_visual.add_child(c)
			c.position = Vector3(randf_range(-0.15, 0.15), 0.1 + i * 0.05, randf_range(-0.15, 0.15))
			c.rotation = Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))
			c.scale = Vector3.ONE * 0.9
		var sp2 := Vfx.emitter(_visual, Color(1.0, 0.85, 0.35), 4, 0.04, 0.9, Vector3(0, 0.5, 0), Vector3(0.2, 0.05, 0.2))
		if sp2:
			sp2.position.y = 0.15


func _make_beam(col: Color, rarity: int) -> void:
	if _beam_shader == null:
		_beam_shader = load("res://assets/shaders/loot_beam.gdshader")
	_beam = MeshInstance3D.new()
	var quad := QuadMesh.new()
	var h := 2.2 + rarity * 1.0
	quad.size = Vector2(0.55 + rarity * 0.06, h)
	_beam.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = _beam_shader
	mat.set_shader_parameter(&"beam_color", col)
	mat.set_shader_parameter(&"intensity", 0.8 + rarity * 0.25)
	_beam.material_override = mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position.y = h * 0.5
	_beam.visible = false
	add_child(_beam)
	if rarity >= Rarity.RARE and Settings.quality >= 1:
		var light := OmniLight3D.new()
		light.light_color = col
		light.light_energy = 1.2
		light.omni_range = 3.5
		light.position.y = 0.8
		add_child(light)


func _process(delta: float) -> void:
	_age += delta
	if not _landed:
		var t := clampf(_age / _flight, 0.0, 1.0)
		var p := _from.lerp(_to, t)
		p.y += sin(t * PI) * 1.6
		global_position = p
		if _visual:
			_visual.rotation.y += delta * 12.0
		if t >= 1.0:
			_on_land()
		return
	if _visual:
		_visual.rotation.y += delta * 1.4
		_visual.position.y = (HOVER if item else 0.0) + sin(_age * 2.5) * 0.08
	var p2 := get_tree().get_first_node_in_group(&"player") as Player
	if p2 == null or p2.is_dead() or _picked:
		return
	var d := p2.global_position.distance_to(global_position)
	if _label:
		_label.visible = d < 12.0
	var home := p2.global_position + Vector3.UP * 0.7
	var auto := Settings.auto_pickup and not no_auto_pickup and _age - _landed_at >= AUTO_LOOT_DELAY
	if gold > 0:
		if d < GOLD_MAGNET or (auto and d < AUTO_LOOT_RANGE):
			global_position = global_position.move_toward(home, delta * (8.0 + d * 1.6))
		if d < 0.9:
			_pickup()
		return
	if not auto or not passes_pickup_filter(item):
		return
	if not _flying_home:
		if d >= AUTO_LOOT_RANGE:
			return
		if not GameState.inventory.can_fit(item):
			_warn_full()
			return
		_flying_home = true
	global_position = global_position.move_toward(home, delta * (9.0 + d * 1.6))
	if global_position.distance_to(home) < 0.6 or d < PICKUP_RADIUS * 0.6:
		_pickup()


## Auto-loot rarity filter from the settings: equipment below the chosen
## rarity stays on the ground (it can still be picked up by hand).
## Materials, potions and quest items always pass.
static func passes_pickup_filter(it: ItemInstance) -> bool:
	if it == null:
		return true
	var d := it.data()
	if d == null or not d.is_equipment():
		return true
	return it.rarity >= Settings.pickup_min_rarity


static func _warn_full() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_full_warn >= FULL_WARN_EVERY:
		_last_full_warn = now
		EventBus.notify.emit("Сумка переполнена! Продайте или выбросьте лишнее.", Color(1, 0.4, 0.3))


func _on_land() -> void:
	_landed = true
	_landed_at = _age
	global_position = _to
	_base_y = _to.y
	if _beam:
		_beam.visible = true
		var tw := _beam.create_tween()
		_beam.scale = Vector3(1, 0.01, 1)
		tw.tween_property(_beam, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	if item:
		Audio.play_at(&"drop", global_position, 0.1, -6.0)
		if item.rarity >= Rarity.LEGENDARY:
			Audio.play(&"loot_legendary")
			Vfx.burst(global_position + Vector3.UP * 0.5, Rarity.color(item.rarity), 40, 5.0, 0.3, 0.9, -2.0)
			EventBus.notify.emit("Выпал предмет: " + item.display_name(), Rarity.color(item.rarity))
		elif item.rarity >= Rarity.EPIC:
			Audio.play(&"loot_rare")
		Vfx.burst(global_position + Vector3.UP * 0.2, Rarity.color(item.rarity), 10, 2.0, 0.2, 0.5)
	else:
		Audio.play_at(&"coin", global_position, 0.1, -8.0)


func can_interact() -> bool:
	return item != null and _landed and not _picked


func prompt_text() -> String:
	return "Подобрать: " + item.display_name() if item else ""


func interact(_p: Node3D) -> void:
	_pickup()


func _pickup() -> void:
	if _picked:
		return
	if gold > 0:
		_picked = true
		GameState.add_gold(gold)
		Audio.play(&"coin", 0.1, -4.0)
		Vfx.damage_number(global_position + Vector3.UP, "+%d золота" % gold, Color(1.0, 0.85, 0.3))
		queue_free()
		return
	if not GameState.inventory.add(item):
		_flying_home = false
		_warn_full()
		return
	_picked = true
	remove_from_group(&"interactable")
	EventBus.item_looted.emit(item)
	Audio.play(&"pickup", 0.1, -2.0)
	if item.rarity >= Rarity.EPIC:
		Audio.play(&"loot_rare", 0.0, -4.0)
	Vfx.burst(global_position + Vector3.UP * 0.5, Rarity.color(item.rarity), 14, 3.0, 0.2, 0.4, 2.0)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(queue_free)
