class_name Hud
extends Control
## In-game HUD: hero frame (HP/MP/buffs), XP bar, minimap, gold, quest
## tracker, target frame, boss bar, skill/attack buttons with cooldowns,
## potions, interaction prompt, virtual joystick, notifications, loot feed,
## level-up and area banners, low-health vignette.

var game_ui: Node
var world: Node
var player: Player

var _hp_bar: ProgressBar
var _hp_text: Label
var _mp_bar: ProgressBar
var _mp_text: Label
var _hp_chip: ProgressBar
var _name_label: Label
var _level_label: Label
var _portrait: IconView
var _buffs: HBoxContainer
var _xp_bar: ProgressBar
var _xp_text: Label
var _gold_label: Label
var _minimap: Minimap
var _quest_box: VBoxContainer
var _target_panel: PanelContainer
var _target_name: Label
var _target_bar: ProgressBar
var _boss_panel: PanelContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _hinted: Array[ActionButton] = []     ## buttons whose key hint follows the key bindings
var _menu_buttons: Array[Button] = []
var _boss_phase: Label
var _boss: Node
var _prompt: PanelContainer
var _prompt_label: Label
var _interact_btn: ActionButton
var _skill_buttons: Array[ActionButton] = []
var _attack_btn: ActionButton
var _potion_hp: ActionButton
var _potion_mp: ActionButton
var _joystick: TouchJoystick
var _touch_only: Array[Control] = []
var _notify_box: VBoxContainer
var _loot_box: VBoxContainer
var _banner: Label
var _banner_sub: Label
var _vignette: ColorRect
var _fps: Label
var _look_index := -1
var _chip_value := 1.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(ui: Node, p_world: Node) -> void:
	game_ui = ui
	world = p_world
	player = world.get("player")
	_build()
	EventBus.player_hp_changed.connect(_on_hp)
	EventBus.player_mp_changed.connect(_on_mp)
	EventBus.xp_changed.connect(func(_x: int, _n: int) -> void: _refresh_xp())
	EventBus.level_up.connect(_on_level_up)
	EventBus.gold_changed.connect(func(g: int) -> void: _gold_label.text = _fmt_gold(g))
	EventBus.notify.connect(_on_notify)
	EventBus.item_looted.connect(_on_item_looted)
	EventBus.interact_prompt.connect(_on_prompt)
	EventBus.target_changed.connect(_on_target)
	EventBus.boss_engaged.connect(_on_boss_engaged)
	EventBus.boss_phase.connect(_on_boss_phase)
	EventBus.boss_defeated.connect(func(_id: StringName, _r: Array) -> void: _hide_boss())
	EventBus.area_discovered.connect(_on_area)
	EventBus.quest_updated.connect(func(_q: StringName) -> void: _refresh_quests())
	EventBus.quest_completed.connect(func(_q: StringName) -> void: _refresh_quests())
	EventBus.quest_updated.connect(func(_q: StringName) -> void: _refresh_menu_dots())
	EventBus.quest_completed.connect(func(_q: StringName) -> void: _refresh_menu_dots())
	EventBus.equipment_changed.connect(_refresh_frame)
	EventBus.stats_changed.connect(_refresh_frame)
	Settings.changed.connect(_apply_settings)
	_refresh_frame()
	_refresh_xp()
	_refresh_quests()
	_apply_settings()


# =================================================================== layout
func _panel(bg := Color(0.035, 0.05, 0.12, 0.74)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(bg, Color(UiTheme.FRAME, 0.75), 2, 10, 6, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build() -> void:
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = "shader_type canvas_item;\nuniform float amount = 0.0;\nvoid fragment(){ float d = distance(UV, vec2(0.5)); COLOR = vec4(0.6, 0.0, 0.0, smoothstep(0.35, 0.85, d) * amount); }"
	vm.shader = vs
	_vignette.material = vm
	add_child(_vignette)
	_build_hero_frame()
	_build_top_right()
	_build_center_top()
	_build_bottom()
	_build_actions()
	_build_feeds()


func _build_hero_frame() -> void:
	# reference layout: big round portrait with a level badge, HP / MP pills
	# with heart and drop icons, quest card underneath
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_frame = frame
	frame.position = Vector2(16, 12)
	frame.custom_minimum_size = Vector2(440, 0)
	add_child(frame)
	var h := UiTheme.hbox(10)
	frame.add_child(h)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(116, 132)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(holder)
	var portrait_bg := PanelContainer.new()
	portrait_bg.position = Vector2(2, 0)
	portrait_bg.size = Vector2(112, 112)
	portrait_bg.add_theme_stylebox_override("panel", UiTheme.box(Color(0.12, 0.07, 0.26, 0.92), Color(0.86, 0.76, 1.0), 3, 56, 8, 3))
	portrait_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(portrait_bg)
	_portrait = IconView.new()
	portrait_bg.add_child(_portrait)
	var art := Portraits.view(GameState.class_id, String(GameState.appearance.get("gender", "female")), true)
	if art:   # painted portrait when the class has one, the class icon otherwise
		_portrait.visible = false
		portrait_bg.add_child(art)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiTheme.box(Color(0.10, 0.06, 0.22, 0.95), Color(0.86, 0.76, 1.0), 2, 14, 2, 10))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(14, 98)
	badge.custom_minimum_size = Vector2(88, 32)
	holder.add_child(badge)
	_level_label = UiTheme.label("", 19, UiTheme.TEXT, &"bold")
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(_level_label)
	var v := UiTheme.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	h.add_child(v)
	_name_label = UiTheme.label("", 20, UiTheme.TEXT, &"title")
	_name_label.add_theme_constant_override("outline_size", 6)
	_name_label.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.16, 0.9))
	_name_label.clip_text = true
	v.add_child(_name_label)
	var hp_row := UiTheme.hbox(6)
	v.add_child(hp_row)
	hp_row.add_child(UiIcon.make(&"heart", 30, Color(1.0, 0.28, 0.34)))
	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(0, 32)
	hp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(hp_stack)
	var hp_bg := Panel.new()
	hp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_bg.add_theme_stylebox_override("panel", UiTheme.box(Color(0.10, 0.04, 0.10, 0.82), Color(1, 1, 1, 0.35), 2, 16, 2, 0))
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_stack.add_child(hp_bg)
	_hp_chip = _pill_bar(Color(1, 0.85, 0.6, 0.85))
	hp_stack.add_child(_hp_chip)
	_hp_bar = _pill_bar(Color(0.88, 0.16, 0.24))
	hp_stack.add_child(_hp_bar)
	_hp_text = _bar_text(17)
	hp_stack.add_child(_hp_text)
	var mp_row := UiTheme.hbox(6)
	v.add_child(mp_row)
	mp_row.add_child(UiIcon.make(&"drop", 30, Color(0.36, 0.66, 1.0)))
	var mp_stack := Control.new()
	mp_stack.custom_minimum_size = Vector2(0, 30)
	mp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_row.add_child(mp_stack)
	var mp_bg := Panel.new()
	mp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mp_bg.add_theme_stylebox_override("panel", UiTheme.box(Color(0.04, 0.06, 0.14, 0.82), Color(1, 1, 1, 0.35), 2, 15, 2, 0))
	mp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_stack.add_child(mp_bg)
	_mp_bar = _pill_bar(Color(0.20, 0.52, 0.96))
	mp_stack.add_child(_mp_bar)
	_mp_text = _bar_text(16)
	mp_stack.add_child(_mp_text)
	_buffs = UiTheme.hbox(4)
	_buffs.position = Vector2(16, 150)
	add_child(_buffs)
	# quest tracker: glass card like the reference ("Главный квест")
	_quest_card = PanelContainer.new()
	_quest_card.add_theme_stylebox_override("panel", UiTheme.glass(14, 12, 0.62))
	_quest_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_card.position = Vector2(16, 190)
	_quest_card.custom_minimum_size = Vector2(380, 0)
	add_child(_quest_card)
	_quest_box = UiTheme.vbox(4)
	_quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_card.add_child(_quest_box)


func _pill_bar(col: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 3
	p.offset_top = 3
	p.offset_right = -3
	p.offset_bottom = -3
	var fill := UiTheme.box(col, col.lightened(0.35), 0, 13, 0, 0)
	fill.border_width_top = 2
	p.add_theme_stylebox_override("fill", fill)
	p.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _bar_text(fs: int) -> Label:
	var l := UiTheme.label("", fs, Color.WHITE, &"bold")
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 12
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.08, 0.9))
	return l


func _build_top_right() -> void:
	# reference layout: round menu buttons in a row left of the round
	# minimap, the region name above the map, quests / map buttons and gold
	# under it
	var row := UiTheme.hbox(10)
	_top_right_col = row
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -14
	row.offset_top = 10
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_menu_row = UiTheme.hbox(4)
	_menu_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_menu_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_menu_row)
	var col := UiTheme.vbox(6)
	_map_col = col
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var region := PanelContainer.new()
	region.add_theme_stylebox_override("panel", UiTheme.pill(Color(0.10, 0.07, 0.24, 0.85)))
	region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(region)
	_region_label = UiTheme.label(_region_title(), 18, UiTheme.TEXT, &"bold")
	_region_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region_label.clip_text = true
	_region_label.custom_minimum_size.x = 180
	region.add_child(_region_label)
	var mm_holder := Control.new()
	mm_holder.custom_minimum_size = Vector2(204, 204)
	mm_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(mm_holder)
	var mm_bg := Panel.new()
	mm_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mm_bg.add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.04, 0.12, 0.7), Color(0.86, 0.76, 1.0, 0.9), 4, 102, 8, 0))
	mm_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_holder.add_child(mm_bg)
	_minimap = Minimap.new()
	_minimap.world = world
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimap.offset_left = 4
	_minimap.offset_top = 4
	_minimap.offset_right = -4
	_minimap.offset_bottom = -4
	mm_holder.add_child(_minimap)
	var north := UiTheme.label("N", 16, UiTheme.TEXT, &"bold")
	north.add_theme_constant_override("outline_size", 5)
	north.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.16))
	north.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	north.offset_left = -8
	north.offset_right = 8
	north.offset_top = 2
	north.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	north.visible = false   # the minimap rotates with the camera; the "N" is drawn by the map itself
	mm_holder.add_child(north)
	var map_btn := Button.new()
	map_btn.flat = true
	map_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_btn.focus_mode = Control.FOCUS_NONE
	map_btn.tooltip_text = "Карта (M)"
	map_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	map_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	map_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	map_btn.pressed.connect(func() -> void: game_ui.call("open_window", &"map", null))
	mm_holder.add_child(map_btn)
	var gold_panel := PanelContainer.new()
	gold_panel.add_theme_stylebox_override("panel", UiTheme.pill(Color(0.10, 0.07, 0.24, 0.85)))
	gold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gold_panel)
	var gh := UiTheme.hbox(8)
	gold_panel.add_child(gh)
	gh.add_child(UiIcon.make(&"coin", 26))
	_gold_label = UiTheme.label(_fmt_gold(GameState.gold), 20, UiTheme.GOLD, &"bold")
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gh.add_child(_gold_label)
	var side := UiTheme.hbox(4)
	side.alignment = BoxContainer.ALIGNMENT_END
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(side)
	# top row (left of the map): skills, bag, hero, settings;  under the map: quests, map, menu
	for entry: Array in [["Умения", &"skills", &"menu_skills", &"sparkle", 0], ["Инвентарь", &"inventory", &"menu_inventory", &"bag", 0],
			["Персонаж", &"character", &"menu_character", &"person", 0], ["Настройки", &"settings", &"", &"gear", 0],
			["Задания", &"quests", &"menu_quests", &"scroll", 1], ["Карта", &"map", &"menu_map", &"pin", 1], ["Меню", &"pause", &"", &"exit", 1]]:
		var b := RoundMenuButton.new(entry[3], entry[0], 56.0 if int(entry[4]) == 0 else 50.0)
		var id: StringName = entry[1]
		b.name = "Menu_" + String(id)
		b.set_meta(&"label", entry[0])
		b.set_meta(&"action", entry[2])
		_menu_buttons.append(b)
		b.tooltip_text = "%s (%s)" % [entry[0], Settings.key_label(entry[2]) if entry[2] != &"" else "Esc"]
		b.pressed.connect(func() -> void: game_ui.call("open_window", id, null))
		if int(entry[4]) == 0:
			_menu_row.add_child(b)
		else:
			b.custom_minimum_size.x = 66
			side.add_child(b)
	_fps = UiTheme.label("", 16, UiTheme.TEXT_DIM)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_fps)


func _region_title() -> String:
	if world and world.get("map_title") != null:
		return str(world.get("map_title"))
	var rd := GameDB.get_region(GameState.current_region)
	return rd.display_name if rd else "Этерия"


## Red dots on the quest / skills buttons (ready quests, spare talent points).
func _refresh_menu_dots() -> void:
	for b in _menu_buttons:
		var rb := b as RoundMenuButton
		if rb == null:
			continue
		match String(rb.name):
			"Menu_quests":
				rb.dot = UiWindow._any_quest_ready()
			"Menu_skills":
				rb.dot = GameState.talent_points > 0


func _build_center_top() -> void:
	var top := UiTheme.vbox(6)
	_center_top = top
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.offset_top = 14
	top.offset_left = -330
	top.offset_right = 330
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_boss_panel = _panel(Color(0.08, 0.03, 0.03, 0.82))
	_boss_panel.visible = false
	top.add_child(_boss_panel)
	var bv := UiTheme.vbox(4)
	_boss_panel.add_child(bv)
	var bh := UiTheme.hbox(10)
	bv.add_child(bh)
	_boss_name = UiTheme.label("", 26, Color(1, 0.55, 0.3), &"title")
	_boss_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(_boss_name)
	_boss_phase = UiTheme.label("", 18, UiTheme.GOLD, &"bold")
	bh.add_child(_boss_phase)
	_boss_bar = UiTheme.bar(Color(0.8, 0.12, 0.08), 22)
	bv.add_child(_boss_bar)
	_target_panel = _panel()
	_target_panel.visible = false
	top.add_child(_target_panel)
	var tv := UiTheme.vbox(2)
	_target_panel.add_child(tv)
	_target_name = UiTheme.label("", 18, UiTheme.TEXT, &"bold")
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(_target_name)
	_target_bar = UiTheme.bar(Color(0.85, 0.2, 0.15), 12)
	tv.add_child(_target_bar)
	_banner = UiTheme.title("", 46)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 150
	_banner.offset_left = -600
	_banner.offset_right = 600
	_banner.modulate.a = 0.0
	add_child(_banner)
	_banner_sub = UiTheme.label("", 22, UiTheme.TEXT, &"title")
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_sub.offset_top = 212
	_banner_sub.offset_left = -600
	_banner_sub.offset_right = 600
	_banner_sub.modulate.a = 0.0
	add_child(_banner_sub)


func _build_bottom() -> void:
	var xp_holder := Control.new()
	xp_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	xp_holder.offset_top = -16
	xp_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(xp_holder)
	_xp_bar = UiTheme.bar(UiTheme.XP, 12)
	_xp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_xp_bar.offset_left = 380
	_xp_bar.offset_right = -380
	_xp_bar.offset_bottom = -4
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_holder.add_child(_xp_bar)
	_xp_text = UiTheme.label("", 14, UiTheme.TEXT, &"bold")
	_xp_text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_xp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_text.offset_top = -40
	_xp_text.offset_bottom = -18
	add_child(_xp_text)
	_prompt = _panel(Color(0.05, 0.05, 0.06, 0.85))
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -170
	_prompt.offset_bottom = -120
	_prompt.offset_left = -200
	_prompt.offset_right = 200
	_prompt.visible = false
	add_child(_prompt)
	_prompt_label = UiTheme.label("", 22, UiTheme.TEXT, &"bold")
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_child(_prompt_label)
	_joystick = TouchJoystick.new()
	_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_top = -430
	_joystick.offset_right = 460
	_joystick.offset_bottom = -20
	add_child(_joystick)
	_touch_only.append(_joystick)


## Touch layout of the action buttons, relative to the attack button centre
## (bottom-right corner). Skills sit on an arc around the attack button with a
## guaranteed gap between neighbours; utility buttons form a second ring to the
## left, so nothing overlaps and the thumb reaches the skills without stretching.
const ATTACK_CENTER := Vector2(-125, -125)
const SKILL_ARC_RADIUS := 170.0
const SKILL_ANGLES: Array[float] = [190.0, 152.0, 114.0, 76.0]
## Skills 5 and 6 (update 1.7) form an outer row above the skill arc, still
## within thumb reach and clear of the utility ring.
const SKILL_EXTRA_SPOTS: Array[Vector2] = [Vector2(-215, -300), Vector2(-75, -322)]
const ACTION_SPOTS := {
	&"ultimate": Vector2(-290, -78), &"heavy_attack": Vector2(-285, 55), &"dodge": Vector2(-415, 45),
	&"jump": Vector2(-415, -60), &"target_next": Vector2(-435, -165), &"interact": Vector2(-295, -205),
	&"potion_hp": Vector2(-555, 50), &"potion_mp": Vector2(-640, 50), &"auto_hunt": Vector2(-555, -128),
}
## On a PC these actions live on keys/mouse only (H, Tab, Space, Shift, R, RMB):
## their round buttons are shown on phones, where there is no keyboard.
const TOUCH_ONLY_ACTIONS: Array[StringName] = [&"auto_hunt", &"target_next", &"jump", &"dodge", &"ultimate", &"heavy_attack"]
## Potions sit in one row along the bottom edge (phone spots are in ACTION_SPOTS).
const DESKTOP_POTION_SPOTS := {&"potion_hp": Vector2(-295, 68), &"potion_mp": Vector2(-380, 68)}
const LOOT_FEED_MAX := 4
var _actions_anchor: Control
var _hero_frame: Control
var _center_top: Control
var _auto_btn: ActionButton
var _top_right_col: Control
var _menu_row: HBoxContainer
var _map_col: VBoxContainer
var _region_label: Label
var _quest_card: PanelContainer


func _build_actions() -> void:
	var anchor := Control.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	_actions_anchor = anchor
	var a0 := ATTACK_CENTER
	_attack_btn = _action(anchor, &"attack", &"sword", 72.0, a0, "ЛКМ")
	# tap / click = auto-battle on/off (all skills and buffs in turn), hold = manual attacks
	_attack_btn.tap_toggle = true
	_attack_btn.quick_tapped.connect(func() -> void:
		if player and is_instance_valid(player):
			player.auto_hunt.toggle())
	var cd := GameState.class_data()
	if cd and cd.basic_attack:
		_attack_btn.icon_id = cd.basic_attack.icon
	var heavy := _action(anchor, &"heavy_attack", &"greatsword", 40.0, a0 + ACTION_SPOTS[&"heavy_attack"], "ПКМ")
	if cd and cd.heavy_attack:
		heavy.icon_id = cd.heavy_attack.icon
	var keys := ["1", "2", "3", "4", "R"]
	var actions: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4", &"ultimate"]
	for i in 4:
		var ang := deg_to_rad(SKILL_ANGLES[i])
		var b := _action(anchor, actions[i], &"sword", 44.0, a0 + Vector2(cos(ang), -sin(ang)) * SKILL_ARC_RADIUS, keys[i])
		_skill_buttons.append(b)
	var ult := _action(anchor, &"ultimate", &"holy", 50.0, a0 + ACTION_SPOTS[&"ultimate"], "R")
	ult.accent = Color(1.0, 0.55, 0.2)
	_skill_buttons.append(ult)
	for j in 2:   # slots 5 and 6 (keys 5, 6)
		var b2 := _action(anchor, [&"skill_5", &"skill_6"][j], &"sword", 42.0, a0 + SKILL_EXTRA_SPOTS[j], str(5 + j))
		_skill_buttons.append(b2)
	var dodge := _action(anchor, &"dodge", &"roll", 38.0, a0 + ACTION_SPOTS[&"dodge"], "Shift")
	dodge.accent = Color(0.7, 0.85, 1.0)
	var jump := _action(anchor, &"jump", &"leap", 34.0, a0 + ACTION_SPOTS[&"jump"], "Пробел")
	jump.accent = Color(0.7, 0.85, 1.0)
	var target := _action(anchor, &"target_next", &"crit", 32.0, a0 + ACTION_SPOTS[&"target_next"], "Tab")
	target.accent = Color(1, 0.5, 0.4)
	_potion_hp = _action(anchor, &"potion_hp", &"potion_red", 34.0, a0 + ACTION_SPOTS[&"potion_hp"], "Q")
	_potion_mp = _action(anchor, &"potion_mp", &"potion_blue", 34.0, a0 + ACTION_SPOTS[&"potion_mp"], "F")
	_interact_btn = _action(anchor, &"interact", &"key", 40.0, a0 + ACTION_SPOTS[&"interact"], "E")
	_auto_btn = _action(anchor, &"auto_hunt", &"crit", 36.0, a0 + ACTION_SPOTS[&"auto_hunt"], "H")
	_auto_btn.caption = "АВТО"
	_auto_btn.accent = Color(0.6, 0.9, 0.65)
	_auto_btn.toggled_on = GameState.auto_hunt
	EventBus.auto_hunt_changed.connect(_on_auto_hunt)
	_attack_btn.toggled_on = GameState.auto_hunt
	_interact_btn.visible = false
	_interact_btn.accent = Color(0.5, 1.0, 0.6)
	resized.connect(_layout_actions)
	resized.connect(_place_hero_frame)
	_layout_actions.call_deferred()


## Shrinks the action cluster when the screen is short (high UI scale, wide
## phones) so it never reaches the minimap/menu column above it.
func _layout_actions() -> void:
	if _actions_anchor == null or _top_right_col == null:
		return
	var top := 0.0
	var left := 0.0
	for c in _actions_anchor.get_children():
		var ctl := c as Control
		if not ctl.visible:
			continue
		top = minf(top, ctl.position.y)
		left = minf(left, ctl.position.x)
	var col_bottom := _top_right_col.position.y + _top_right_col.get_combined_minimum_size().y
	var avail := size.y - col_bottom - 14.0
	var s := clampf(avail / maxf(1.0, -top), 0.6, 1.0)
	s = minf(s, clampf((size.x - 480.0) / maxf(1.0, -left), 0.6, 1.0))   # keep clear of the joystick zone
	_actions_anchor.scale = Vector2.ONE * s


## Screen rectangles of every visible, tappable HUD control (for layout tests).
func tappable_rects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in _actions_anchor.get_children():
		var b := c as ActionButton
		if b and b.visible:
			var center := b.get_global_rect().get_center()
			out.append({"name": String(b.action), "center": center, "radius": b.radius * _actions_anchor.scale.x, "rect": b.get_global_rect()})
	for b in _menu_buttons:
		if b.is_visible_in_tree():
			out.append({"name": String(b.get_meta(&"label")), "rect": b.get_global_rect()})
	return out


func _action(parent: Control, action: StringName, icon: StringName, r: float, center: Vector2, key: String) -> ActionButton:
	var b := ActionButton.new(action, icon, r)
	b.key_hint = key
	_hinted.append(b)
	b.key_hint = _hint_for(action)
	b.position = center - Vector2.ONE * r
	parent.add_child(b)
	return b


func _build_feeds() -> void:
	_notify_box = UiTheme.vbox(4)
	_notify_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notify_box.offset_top = -260
	_notify_box.offset_left = -400
	_notify_box.offset_right = 400
	_notify_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_notify_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notify_box)
	# the loot feed lives on the left under the quest tracker: on the right it
	# covered the menu buttons, in the centre it hid the fight
	_loot_box = UiTheme.vbox(2)
	_loot_box.position = Vector2(18, 300)
	_loot_box.custom_minimum_size = Vector2(0, 0)
	_loot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loot_box)


# =================================================================== updates
func _process(delta: float) -> void:
	# touch mode can be switched from anywhere (game UI start-up on phones, first
	# touch, keyboard use); keep the touch-only controls in sync with it
	if _touch_shown != (1 if InputState.touch_mode else 0):
		_update_touch_visibility()
	_quest_card.visible = _quest_box.get_child_count() > 0
	_loot_box.position.y = _quest_card.position.y + (_quest_card.size.y + 12.0 if _quest_card.visible else 0.0)
	if player == null or not is_instance_valid(player):
		return
	# HP chip lag
	var target_v := _hp_bar.value / maxf(1.0, _hp_bar.max_value)
	_chip_value = move_toward(_chip_value, target_v, delta * 0.35) if _chip_value > target_v else target_v
	_hp_chip.max_value = 1.0
	_hp_chip.value = _chip_value
	var hp_ratio := target_v
	var vm := _vignette.material as ShaderMaterial
	vm.set_shader_parameter(&"amount", clampf((0.3 - hp_ratio) / 0.3, 0.0, 1.0) * (0.65 + 0.2 * sin(Time.get_ticks_msec() * 0.006)) if hp_ratio < 0.3 and not player.is_dead() else 0.0)
	# skills
	var slots := player.combat.skill_slots()
	for i in _skill_buttons.size():
		var b := _skill_buttons[i]
		var sk: SkillData = slots[i] if i < slots.size() else null
		if sk == null or (b.action in TOUCH_ONLY_ACTIONS and not InputState.touch_mode):
			b.visible = false   # on PC the ultimate is on the R key only
			continue
		b.visible = true
		b.icon_id = sk.icon
		b.icon_tint = sk.color
		var unlocked := GameState.is_skill_unlocked(sk)
		b.locked = not unlocked
		b.lock_text = "ур.%d" % sk.unlock_level
		b.cooldown = float(player.combat.cooldowns.get(sk.id, 0.0))
		b.cooldown_total = float(player.combat.cooldown_totals.get(sk.id, sk.cooldown))
		b.unaffordable = unlocked and GameState.mp < sk.cost
	var hp_n := GameState.inventory.count(&"potion_health_small") + GameState.inventory.count(&"potion_health")
	var mp_n := GameState.inventory.count(&"potion_mana_small")
	_potion_hp.count_text = str(hp_n)
	_potion_mp.count_text = str(mp_n)
	_potion_hp.unaffordable = hp_n == 0
	_potion_mp.unaffordable = mp_n == 0
	_potion_hp.cooldown = player.combat.potion_cd
	_potion_hp.cooldown_total = PlayerCombat.POTION_COOLDOWN
	_potion_mp.cooldown = player.combat.potion_cd
	_potion_mp.cooldown_total = PlayerCombat.POTION_COOLDOWN
	# target & boss bars
	var t := player.combat.target
	if t and is_instance_valid(t) and not t.is_in_group(&"bosses") and "hp" in t:
		_target_panel.visible = true
		_target_bar.max_value = float(t.get("max_hp"))
		_target_bar.value = float(t.get("hp"))
		var tier := int(t.get("tier"))
		var tier_names := ["", " · Сильный", " · Элита", " · Редкий"]
		_target_name.text = "%s  [%d]%s" % [t.get("display_name"), int(t.get("level")), tier_names[clampi(tier, 0, 3)]]
		_target_name.add_theme_color_override("font_color", [UiTheme.TEXT, Color(0.6, 0.85, 1.0), Color(1, 0.75, 0.3), Color(1, 0.5, 0.9)][clampi(tier, 0, 3)])
	else:
		_target_panel.visible = false
	if _boss and is_instance_valid(_boss):
		_boss_bar.max_value = float(_boss.get("max_hp"))
		_boss_bar.value = float(_boss.get("hp"))
		if not bool(_boss.get("engaged")):
			_hide_boss()
	elif _boss_panel.visible:
		_hide_boss()
	# buffs
	_refresh_buffs()
	if _fps.visible:
		_fps.text = "FPS %d" % Engine.get_frames_per_second()
	_interact_btn.visible = _prompt.visible and InputState.touch_mode


func _refresh_buffs() -> void:
	var list: Array = player.buff_list()
	while _buffs.get_child_count() > list.size():
		var c := _buffs.get_child(_buffs.get_child_count() - 1)
		_buffs.remove_child(c)
		c.queue_free()
	while _buffs.get_child_count() < list.size():
		_buffs.add_child(_make_buff_icon())
	for i in list.size():
		var e: Dictionary = list[i]
		var cell := _buffs.get_child(i) as Control
		var col: Color = e.get("color", Color.WHITE)
		var icon := cell.get_node(^"Icon") as IconView
		icon.icon_id = e.get("icon", &"holy")
		icon.tint = col
		var ring := cell.get_node(^"Ring") as Panel
		var sb := ring.get_theme_stylebox(&"panel") as StyleBoxFlat
		sb.border_color = col
		var t := float(e.get("time", 0.0))
		(cell.get_node(^"Time") as Label).text = HudFormat.short_time(t)
		cell.tooltip_text = "%s — %s" % [e.get("name", ""), Blessings.format_time(t)]
		cell.set_meta(&"buff", e.get("id", &""))


## One small round buff icon with the remaining time over its lower edge (name in the tooltip).
func _make_buff_icon() -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(38, 40)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var ring := Panel.new()
	ring.name = "Ring"
	ring.position = Vector2(1, 0)
	ring.size = Vector2(36, 36)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.12, 0.85)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	ring.add_theme_stylebox_override(&"panel", sb)
	cell.add_child(ring)
	var icon := IconView.new()
	icon.name = "Icon"
	icon.position = Vector2(5, 2)
	icon.size = Vector2(28, 28)
	cell.add_child(icon)
	var time := UiTheme.label("", 12, Color.WHITE, &"bold")
	time.name = "Time"
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time.position = Vector2(-7, 24)
	time.size = Vector2(52, 16)
	time.add_theme_constant_override(&"outline_size", 4)
	time.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(time)
	return cell


func _refresh_frame() -> void:
	var cd := GameState.class_data()
	_name_label.text = GameState.hero_name
	_level_label.text = "Ур. %d" % GameState.level
	_refresh_menu_dots()
	if cd:
		_portrait.icon_id = cd.icon
		_portrait.tint = cd.color
	_on_hp(GameState.hp, GameState.get_stat(Stats.MAX_HP))
	_on_mp(GameState.mp, GameState.get_stat(Stats.MAX_MP))


func _on_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = maxf(1.0, max_hp)
	_hp_bar.value = maxf(0.0, hp)
	_hp_text.text = "HP   " + HudFormat.pair(hp, max_hp)


func _on_mp(mp: float, max_mp: float) -> void:
	_mp_bar.max_value = maxf(1.0, max_mp)
	_mp_bar.value = maxf(0.0, mp)
	var cd := GameState.class_data()
	_mp_text.text = "%s   %s" % ["MP" if cd == null or cd.resource_label == "Мана" else cd.resource_label, HudFormat.pair(mp, max_mp)]


func _refresh_xp() -> void:
	var need := Progression.xp_to_next(GameState.level)
	_xp_bar.max_value = maxf(1.0, need)
	_xp_bar.value = GameState.xp
	if GameState.level >= Progression.MAX_LEVEL:
		_xp_text.text = "Максимальный уровень"
		_xp_bar.value = _xp_bar.max_value
	else:
		_xp_text.text = "Уровень %d  ·  Опыт %d / %d" % [GameState.level, GameState.xp, need]


func _refresh_quests() -> void:
	for c in _quest_box.get_children():
		c.queue_free()
	var qs := Quests.active_quests()
	if qs.is_empty():
		var hint := UiTheme.rich(360)
		hint.add_theme_font_size_override("normal_font_size", UiTheme.fs(17))
		hint.add_theme_constant_override("outline_size", 4)
		hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var any_available := false
		for q: QuestData in GameDB.quests.values():
			if Quests.state(q.id) == "available":
				any_available = true
				break
		if any_available:
			hint.text = "[color=#f5cc6a]Нет активных заданий[/color]\n[color=#e8e0d0]• Ищите жителей со знаком [b]«!»[/b][/color]"
		elif Quests.completed.size() < GameDB.quests.size():
			hint.text = "[color=#f5cc6a]Нет активных заданий[/color]\n[color=#e8e0d0]• Наберитесь опыта — новые задания откроются позже[/color]"
		else:
			hint.free()   # everything done: no hint, and never leave it orphaned
			return
		_quest_box.add_child(hint)
		return
	var head := UiTheme.hbox(8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(UiIcon.make(&"events", 26, UiTheme.GOLD))
	head.add_child(UiTheme.label("Главный квест" if qs[0].story else "Задания", 20, UiTheme.GOLD, &"title"))
	_quest_box.add_child(head)
	var shown := 0
	for q in qs:
		if shown >= 4:
			break
		shown += 1
		var st := Quests.state(q.id)
		var r := UiTheme.rich(360)
		r.add_theme_font_size_override("normal_font_size", UiTheme.fs(17))
		r.add_theme_font_size_override("bold_font_size", UiTheme.fs(18))
		r.add_theme_constant_override("outline_size", 4)
		r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		var obj := q.objective
		if q.count > 1:
			obj += " (%d/%d)" % [mini(Quests.progress(q.id), q.count), q.count]
		if st == "ready":
			r.text = "[b][color=#f5cc6a]%s[/color][/b]\n[color=#6fe86f]✔ Вернитесь за наградой[/color]" % q.title
		else:
			r.text = "[b][color=#f5cc6a]%s[/color][/b]\n[color=#e8e0d0]• %s[/color]" % [q.title, obj]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quest_box.add_child(r)


func _on_level_up(lvl: int) -> void:
	_refresh_frame()
	_refresh_xp()
	_show_banner("Новый уровень: %d!" % lvl, "Получено очко таланта · характеристики выросли", UiTheme.GOLD)


func _on_area(_id: StringName, area_name: String) -> void:
	var rd := GameDB.get_region(GameState.current_region)
	_show_banner(area_name, rd.display_name if rd else "", Color(0.95, 0.92, 0.8))


func _show_banner(text: String, sub: String, col: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", col)
	_banner_sub.text = sub
	for n: Control in [_banner, _banner_sub]:
		var tw := n.create_tween()
		tw.tween_property(n, "modulate:a", 1.0, 0.4)
		tw.tween_interval(2.6)
		tw.tween_property(n, "modulate:a", 0.0, 0.8)


func _on_notify(text: String, col: Color) -> void:
	var l := UiTheme.label(text, 24, col, &"bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_notify_box.add_child(l)
	while _notify_box.get_child_count() > 4:
		_notify_box.get_child(0).queue_free()
		_notify_box.remove_child(_notify_box.get_child(0))
	var tw := l.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _on_item_looted(it: ItemInstance) -> void:
	var d := it.data()
	var key := "%s|%d" % [String(d.id) if d else it.display_name(), it.rarity]
	var qty := maxi(it.quantity, 1)
	# the same item picked up again while its row is still shown: count it up
	for c in _loot_box.get_children():
		if c.has_meta(&"feed_key") and String(c.get_meta(&"feed_key")) == key and not c.is_queued_for_deletion():
			var total := int(c.get_meta(&"feed_qty")) + qty
			c.set_meta(&"feed_qty", total)
			(c.get_meta(&"feed_label") as Label).text = it.display_name() + " ×%d" % total
			_loot_box.move_child(c, _loot_box.get_child_count() - 1)
			_fade_feed_row(c as Control)
			if it.rarity >= 4:
				game_ui.call("show_rare_item", it)
			return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.04, 0.04, 0.05, 0.5), Color(0, 0, 0, 0), 0, 8, 0, 6))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiTheme.hbox(6)
	p.add_child(h)
	var icon := IconView.new()
	icon.custom_minimum_size = Vector2(22, 22)
	if d:
		icon.icon_id = d.icon
		icon.tint = d.tint if d.tint != Color.WHITE else Rarity.color(it.rarity).lerp(Color.WHITE, 0.5)
		icon.rarity = it.rarity
	h.add_child(icon)
	var txt := it.display_name() + ((" ×%d" % qty) if qty > 1 else "")
	var l := UiTheme.label(txt, 14, Rarity.color(it.rarity), &"bold")
	h.add_child(l)
	p.set_meta(&"feed_key", key)
	p.set_meta(&"feed_qty", qty)
	p.set_meta(&"feed_label", l)
	_loot_box.add_child(p)
	while _loot_box.get_child_count() > LOOT_FEED_MAX:
		var first := _loot_box.get_child(0)
		_loot_box.remove_child(first)
		first.queue_free()
	p.modulate.a = 0.0
	_fade_feed_row(p)
	if it.rarity >= 4:
		game_ui.call("show_rare_item", it)


## Shows a loot row, keeps it for a few seconds, then fades it out
## (restarted when the same item is picked up again).
func _fade_feed_row(p: Control) -> void:
	if p.has_meta(&"feed_tween"):
		var old := p.get_meta(&"feed_tween") as Tween
		if old and old.is_valid():
			old.kill()
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(3.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	p.set_meta(&"feed_tween", tw)


func _on_prompt(text: String, available: bool) -> void:
	_prompt.visible = available and text != ""
	_prompt_label.text = ("[%s]  " % Settings.key_label(&"interact") if not InputState.touch_mode else "") + text


## Attack buttons show the mouse button in the action controls; with the
## Lineage-2 mouse controls the mouse walks, so they show the key.
func _hint_for(action: StringName) -> String:
	if not InputState.click_mode:
		if action == &"attack":
			return "ЛКМ"
		if action == &"heavy_attack":
			return "ПКМ"
	return Settings.key_label(action)


## Key hints follow rebinding in Settings.
func _refresh_key_hints() -> void:
	for b in _hinted:
		if is_instance_valid(b):
			b.key_hint = _hint_for(b.action)
			b.queue_redraw()
	for b in _menu_buttons:
		if is_instance_valid(b):
			var a: StringName = b.get_meta(&"action")
			b.tooltip_text = "%s (%s)" % [b.get_meta(&"label"), Settings.key_label(a) if a != &"" else "Esc"]


func _on_target(t: Node) -> void:
	# the frame itself is filled every frame in _process; here it just "pops"
	# so switching targets (Tab / tap) is easy to notice
	if t == null or not is_instance_valid(t) or t.is_in_group(&"bosses"):
		return
	_target_panel.pivot_offset = _target_panel.size * 0.5
	_target_panel.scale = Vector2(1.08, 1.08)
	_target_panel.modulate.a = 0.55
	var tw := _target_panel.create_tween().set_parallel()
	tw.tween_property(_target_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_target_panel, "modulate:a", 1.0, 0.12)


func _on_boss_engaged(boss: Node) -> void:
	if boss == null:   # fight reset or boss died
		_hide_boss()
		return
	_boss = boss
	_boss_panel.visible = true
	_boss_name.text = String(boss.get("display_name"))
	_boss_phase.text = "Фаза 1"
	Audio.play_music(&"music_boss", 1.0)


func _on_boss_phase(_b: Node, phase: int) -> void:
	_boss_phase.text = "Фаза %d" % phase
	_show_banner("Фаза %d" % phase, "Дракон-Властелин впадает в ярость!", Color(1, 0.45, 0.25))


func _hide_boss() -> void:
	if _boss_panel.visible:
		_boss_panel.visible = false
		Audio.play_music(world.get("music") if world else &"music_meadow", 2.0)
	_boss = null


func _apply_settings() -> void:
	_refresh_key_hints()
	_place_hero_frame.call_deferred()
	_fps.visible = Settings.show_fps
	_update_touch_visibility()
	_layout_actions.call_deferred()


var _touch_shown := -1


## Puts the HP/MP panel where the player wants it (Settings.hud_frame_pos):
## 0 top-left (reference layout), 1 top centre, 2 right, under the menu row
## next to the minimap. The buffs, quest card and target/boss bars make room.
func _place_hero_frame() -> void:
	if _hero_frame == null or _top_right_col == null:
		return
	var w := maxf(_hero_frame.size.x, _hero_frame.get_combined_minimum_size().x)
	var h := maxf(_hero_frame.size.y, _hero_frame.get_combined_minimum_size().y)
	var col_w := _top_right_col.get_combined_minimum_size().x
	var map_w := _map_col.get_combined_minimum_size().x
	var row_h := _menu_row.get_combined_minimum_size().y + 10.0
	var row_left := size.x - 14.0 - col_w            # left edge of the menu buttons
	var map_left := size.x - 14.0 - map_w - 10.0     # left edge of the minimap column
	var pos := Vector2(16, 12)
	match Settings.hud_frame_pos:
		1:
			pos = Vector2((size.x - w) * 0.5, 12)
			if pos.x + w > row_left - 10.0:
				pos.y = row_h + 14.0
		2:
			pos = Vector2(map_left - 14.0 - w, row_h + 14.0)
	pos.x = maxf(16.0, pos.x)
	_hero_frame.position = pos
	_buffs.position = Vector2(pos.x + 4.0, pos.y + h + 4.0)
	var left_free := Settings.hud_frame_pos != 0
	_quest_card.position = Vector2(16, 12 if left_free else pos.y + h + 50.0)
	# target / boss bars: in the free strip at the top, or under the menu row
	var lo := 16.0 + 380.0 + 14.0 if left_free else pos.x + w + 14.0
	var hi := row_left - 14.0
	var top := 14.0
	if Settings.hud_frame_pos == 1:
		top = pos.y + h + 40.0
		hi = map_left - 14.0
	elif hi - lo < 360.0:
		hi = map_left - 14.0
		top = row_h + 14.0
		if Settings.hud_frame_pos == 2:
			hi = pos.x - 14.0
	var half := clampf((hi - lo) * 0.5, 180.0, 330.0)
	var cx := clampf(size.x * 0.5, lo + half, maxf(lo + half, hi - half))
	_center_top.offset_top = top
	_center_top.offset_left = cx - size.x * 0.5 - half
	_center_top.offset_right = cx - size.x * 0.5 + half
	if _region_label:
		_region_label.text = _region_title()


func _update_touch_visibility() -> void:
	_touch_shown = 1 if InputState.touch_mode else 0
	for c in _touch_only:
		c.visible = InputState.touch_mode
	if _actions_anchor:
		for c in _actions_anchor.get_children():
			var b := c as ActionButton
			if b == null:
				continue
			if b.action in TOUCH_ONLY_ACTIONS:
				b.visible = InputState.touch_mode and b != _auto_btn
			if DESKTOP_POTION_SPOTS.has(b.action):
				var spot: Vector2 = ATTACK_CENTER + (ACTION_SPOTS[b.action] if InputState.touch_mode else DESKTOP_POTION_SPOTS[b.action])
				b.position = spot - Vector2.ONE * b.radius
		_layout_actions.call_deferred()
	if _auto_btn:   # on phones the big attack button toggles auto-battle instead
		_auto_btn.visible = false
	if _attack_btn:
		_attack_btn.caption = "АВТО" if GameState.auto_hunt else ""


func _on_auto_hunt(on: bool) -> void:
	_auto_btn.toggled_on = on
	_attack_btn.toggled_on = on
	_attack_btn.caption = "АВТО" if on else ""


func _unhandled_input(event: InputEvent) -> void:
	# free touches (not on buttons / joystick) rotate the camera
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if not InputState.touch_mode:
			InputState.touch_mode = true
			_update_touch_visibility()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if t.pressed and _look_index == -1:
			_look_index = t.index
		elif not t.pressed and t.index == _look_index:
			_look_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _look_index:
			InputState.look += d.relative
	elif event is InputEventKey and InputState.touch_mode and not Settings.is_mobile():
		InputState.touch_mode = false
		_update_touch_visibility()


static func _fmt_gold(g: int) -> String:
	var s := str(g)
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = " " + out
	return out
