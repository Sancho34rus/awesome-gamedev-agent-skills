class_name ItemSlot
extends Button
## Square slot that shows an item (icon, rarity frame, quantity, +upgrade,
## "new" dot) or an empty placeholder icon for equipment slots.

signal slot_pressed(slot: ItemSlot)

var item: ItemInstance
var slot_id: StringName = &""          ## equipment slot, empty for bag cells
var placeholder: StringName = &""      ## icon id shown when empty
var selected := false:
	set(v):
		selected = v
		_refresh_style()
var _icon: IconView
var _qty: Label
var _upg: Label
var _new_dot: ColorRect
var _price: Label


func _init(cell_size := 76.0) -> void:
	custom_minimum_size = Vector2(cell_size, cell_size)
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	_icon = IconView.new()
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_icon)
	_qty = UiTheme.label("", 16, Color.WHITE, &"bold")
	_qty.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_qty.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_qty.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_qty.offset_right = -5
	_qty.offset_bottom = -1
	_qty.add_theme_constant_override("outline_size", 4)
	_qty.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_qty)
	_upg = UiTheme.label("", 15, UiTheme.GOLD, &"bold")
	_upg.position = Vector2(5, 1)
	_upg.add_theme_constant_override("outline_size", 4)
	_upg.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_upg)
	_price = UiTheme.label("", 14, UiTheme.GOLD, &"bold")
	_price.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.add_theme_constant_override("outline_size", 4)
	_price.add_theme_color_override("font_outline_color", Color.BLACK)
	_price.visible = false
	add_child(_price)
	_new_dot = ColorRect.new()
	_new_dot.color = Color(1, 0.85, 0.2)
	_new_dot.size = Vector2(9, 9)
	_new_dot.position = Vector2(cell_size - 14, 5)
	_new_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_new_dot)
	for c in get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	pressed.connect(func() -> void: slot_pressed.emit(self))
	set_item(null)


func set_item(it: ItemInstance, price := -1) -> void:
	item = it
	if it == null or it.data() == null:
		_icon.icon_id = placeholder
		_icon.tint = Color(1, 1, 1, 0.18)
		_icon.rarity = -1
		_icon.rank = 1
		_qty.text = ""
		_upg.text = ""
		_new_dot.visible = false
		_price.visible = false
		tooltip_text = GameState.SLOT_NAMES.get(slot_id, "") if slot_id != &"" else ""
	else:
		var d := it.data()
		_icon.icon_id = d.icon
		_icon.tint = d.tint if d.tint != Color.WHITE else Rarity.color(it.rarity).lerp(Color.WHITE, 0.5)
		_icon.rarity = it.rarity
		_icon.rank = d.rank
		_qty.text = str(it.quantity) if it.quantity > 1 else ""
		_upg.text = "+%d" % it.upgrade if it.upgrade > 0 else ""
		_new_dot.visible = it.is_new
		_price.visible = price >= 0
		_price.text = "%d з." % price
		_icon.dim = d.is_equipment() and GameState.level < d.required_level
		tooltip_text = ""
	_refresh_style()


func _refresh_style() -> void:
	var border := UiTheme.GOLD_DIM
	var bg := Color(0.05, 0.075, 0.17, 0.94)
	var w := 2
	if item and item.data():
		border = Rarity.color(item.rarity)
		w = 2 if item.rarity < 3 else 3
	if selected:
		border = Color(1, 1, 1)
		w = 3
	var sb := UiTheme.box(bg, border, w, 8, 2, 0)
	add_theme_stylebox_override("normal", sb)
	var hv := UiTheme.box(bg.lightened(0.08), border.lightened(0.25), w, 8, 3, 0)
	add_theme_stylebox_override("hover", hv)
	add_theme_stylebox_override("pressed", hv)
	add_theme_stylebox_override("focus", sb)
