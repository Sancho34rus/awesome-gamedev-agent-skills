class_name HeroPlate
extends HBoxContainer
## Round hero portrait with a level badge, the hero name (optionally
## renamable with the pencil button) and HP / resource bars — the top-left
## plate of the character window in the reference art.

var editable := false
var portrait_px := 92.0
var bar_w := 300.0
var _name: Label
var _edit: LineEdit
var _lvl: Label
var _hp: ProgressBar
var _hp_text: Label
var _mp: ProgressBar
var _mp_text: Label
var _icon: IconView


func _init(p_editable := false, p_portrait := 92.0, p_bar_w := 300.0) -> void:
	editable = p_editable
	portrait_px = p_portrait
	bar_w = p_bar_w
	name = "HeroPlate"
	add_theme_constant_override("separation", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_child(portrait(portrait_px))
	var v := UiTheme.vbox(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(v)
	var name_row := UiTheme.hbox(8)
	v.add_child(name_row)
	_name = UiTheme.label("", 26, UiTheme.TEXT, &"title")
	_name.add_theme_constant_override("outline_size", 5)
	_name.add_theme_color_override("font_outline_color", Color(0.10, 0.04, 0.20, 0.9))
	name_row.add_child(_name)
	if editable:
		_edit = LineEdit.new()
		_edit.name = "NameEdit"
		_edit.max_length = 16
		_edit.custom_minimum_size = Vector2(220, 40)
		_edit.visible = false
		_edit.add_theme_font_size_override("font_size", UiTheme.fs(20))
		_edit.text_submitted.connect(func(_t: String) -> void: _apply_name())
		_edit.focus_exited.connect(_apply_name)
		name_row.add_child(_edit)
		var pen := UiTheme.button("", _start_edit, Vector2(38, 36), 16)
		pen.name = "RenameButton"
		pen.tooltip_text = "Изменить имя героя"
		pen.add_theme_stylebox_override("normal", UiTheme.box(Color(0.2, 0.14, 0.4, 0.6), Color(0.6, 0.5, 0.9, 0.5), 1, 10, 0, 4))
		var pi := UiIcon.make(&"pencil", 22, Color(0.86, 0.80, 1.0))
		pi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pi.offset_left = 8
		pi.offset_top = 7
		pi.offset_right = -8
		pi.offset_bottom = -7
		pen.add_child(pi)
		name_row.add_child(pen)
	var hp_row := _bar_row(&"heart", UiTheme.HP)
	_hp = hp_row[1]
	_hp_text = hp_row[2]
	v.add_child(hp_row[0])
	var mp_row := _bar_row(&"drop", UiTheme.MP)
	_mp = mp_row[1]
	_mp_text = mp_row[2]
	v.add_child(mp_row[0])
	EventBus.player_hp_changed.connect(_on_hp)
	EventBus.player_mp_changed.connect(_on_mp)
	EventBus.level_up.connect(_on_level)
	EventBus.stats_changed.connect(refresh)
	refresh()


## Round portrait (painted art, or the class icon) with an "Ур. N" badge.
func portrait(px: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px + 12.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Panel.new()
	ring.size = Vector2(px, px)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.14, 0.42)
	sb.border_color = Color(0.86, 0.78, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(px))
	sb.shadow_color = Color(0.6, 0.4, 1.0, 0.55)
	sb.shadow_size = 10
	sb.anti_aliasing = true
	ring.add_theme_stylebox_override("panel", sb)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ring)
	var gender := String(GameState.appearance.get("gender", "female"))
	var art := Portraits.view(GameState.class_id, gender, true)
	if art:
		art.position = Vector2(4, 4)
		art.size = Vector2(px - 8, px - 8)
		holder.add_child(art)
	else:
		_icon = IconView.new()
		_icon.position = Vector2(px * 0.15, px * 0.15)
		_icon.size = Vector2(px * 0.7, px * 0.7)
		var cd := GameState.class_data()
		if cd:
			_icon.icon_id = cd.icon
			_icon.tint = cd.color
		holder.add_child(_icon)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiTheme.pill(Color(0.18, 0.12, 0.36, 0.96), Color(0.80, 0.70, 1.0)))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvl = UiTheme.label("", 17, UiTheme.TEXT, &"bold")
	badge.add_child(_lvl)
	holder.add_child(badge)
	badge.resized.connect(func() -> void: badge.position = Vector2((px - badge.size.x) * 0.5, px - 16.0))
	return holder


func _bar_row(icon: StringName, col: Color) -> Array:
	var h := UiTheme.hbox(6)
	var ic := UiIcon.make(icon, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(bar_w, 28)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(stack)
	var bar := UiTheme.bar(col, 28)
	bar.add_theme_stylebox_override("fill", UiTheme.box(col, Color(1, 1, 1, 0.25), 1, 14, 0, 0))
	bar.add_theme_stylebox_override("background", UiTheme.box(Color(0.06, 0.03, 0.12, 0.85), Color(0.6, 0.5, 0.9, 0.6), 2, 14, 0, 0))
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(bar)
	var t := UiTheme.label("", 17, Color.WHITE, &"bold")
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_left = 12
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 4)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	stack.add_child(t)
	return [h, bar, t]


func refresh() -> void:
	if _name == null:
		return
	_name.text = GameState.hero_name
	_lvl.text = "Ур. %d" % GameState.level
	_on_hp(GameState.hp, GameState.get_stat(Stats.MAX_HP))
	_on_mp(GameState.mp, GameState.get_stat(Stats.MAX_MP))


func _on_level(_l: int) -> void:
	refresh()


func _on_hp(hp: float, max_hp: float) -> void:
	_hp.max_value = maxf(1.0, max_hp)
	_hp.value = clampf(hp, 0.0, _hp.max_value)
	_hp_text.text = "HP   %s" % HudFormat.pair(hp, max_hp)


func _on_mp(mp: float, max_mp: float) -> void:
	_mp.max_value = maxf(1.0, max_mp)
	_mp.value = clampf(mp, 0.0, _mp.max_value)
	var cd := GameState.class_data()
	var short := "MP" if cd == null or cd.resource_label == "Мана" else cd.resource_label
	_mp_text.text = "%s   %s" % [short, HudFormat.pair(mp, max_mp)]


func _start_edit() -> void:
	if _edit == null:
		return
	_edit.text = GameState.hero_name
	_name.visible = false
	_edit.visible = true
	_edit.grab_focus()
	_edit.select_all()


func _apply_name() -> void:
	if _edit == null or not _edit.visible:
		return
	var t := _edit.text.strip_edges()
	_edit.visible = false
	_name.visible = true
	if t.length() >= 2 and t != GameState.hero_name:
		GameState.hero_name = t
		EventBus.notify.emit("Имя героя: " + t, UiTheme.GOLD)
		EventBus.stats_changed.emit()
	elif t.length() < 2:
		EventBus.notify.emit("Имя должно быть не короче 2 букв", UiTheme.BAD)
	refresh()
