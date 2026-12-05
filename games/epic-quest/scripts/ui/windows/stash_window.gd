extends UiWindow
## Village storage: tap an item to move it between the bag and the stash.

var _bag_grid: GridContainer
var _stash_grid: GridContainer
var _bag_slots: Array[ItemSlot] = []
var _stash_slots: Array[ItemSlot] = []
var _bag_label: Label
var _stash_label: Label


func _init() -> void:
	super._init()
	window_title = "Склад Дубравы"
	panel_size = Vector2(1460, 800)


func _build(_ctx: Variant) -> void:
	var hint := UiTheme.label("Нажмите на предмет, чтобы переложить его. Склад общий для всех путешествий и сохраняется.", 17, UiTheme.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(hint)
	var h := UiTheme.hbox(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var lv := UiTheme.vbox(6)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lv)
	_bag_label = UiTheme.label("", 22, UiTheme.GOLD, &"title")
	lv.add_child(_bag_label)
	var g1: Array = UiWindow.item_grid(clampi(int((available_width() - 120.0) * 0.5 / 82.0), 4, 8))
	lv.add_child(g1[0])
	_bag_grid = g1[1]
	var rv := UiTheme.vbox(6)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rv)
	_stash_label = UiTheme.label("", 22, UiTheme.GOLD, &"title")
	rv.add_child(_stash_label)
	var g2: Array = UiWindow.item_grid(clampi(int((available_width() - 120.0) * 0.5 / 82.0), 4, 8))
	rv.add_child(g2[0])
	_stash_grid = g2[1]
	var foot := UiTheme.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(foot)
	foot.add_child(UiTheme.button("Сложить все материалы на склад", _deposit_materials, Vector2(0, 48), 17))
	foot.add_child(UiTheme.button("Сортировать склад", func() -> void:
		GameState.stash.sort(0)
		refresh(), Vector2(0, 48), 17))
	refresh()


func _fill(grid: GridContainer, slots: Array[ItemSlot], items: Array[ItemInstance], cap: int, from_bag: bool) -> void:
	while slots.size() < cap:
		var s := ItemSlot.new(72.0)
		s.slot_pressed.connect(func(sl: ItemSlot) -> void: _move(sl.item, from_bag))
		grid.add_child(s)
		slots.append(s)
	for i in slots.size():
		slots[i].set_item(items[i] if i < items.size() else null)
		slots[i].tooltip_text = items[i].display_name() if i < items.size() else ""


func refresh() -> void:
	_fill(_bag_grid, _bag_slots, GameState.inventory.items, GameState.inventory.capacity, true)
	_fill(_stash_grid, _stash_slots, GameState.stash.items, GameState.stash.capacity, false)
	_bag_label.text = "Сумка  %d/%d" % [GameState.inventory.items.size(), GameState.inventory.capacity]
	_stash_label.text = "Склад  %d/%d" % [GameState.stash.items.size(), GameState.stash.capacity]


func _move(it: ItemInstance, from_bag: bool) -> void:
	if it == null:
		return
	var src := GameState.inventory if from_bag else GameState.stash
	var dst := GameState.stash if from_bag else GameState.inventory
	src.remove(it)
	if not dst.add(it):
		src.add(it)
		notify("Нет места")
	else:
		Audio.play(&"pickup", 0.05, -8.0)
	refresh()


func _deposit_materials() -> void:
	var n := 0
	for it: ItemInstance in GameState.inventory.items.duplicate():
		if it.data() and it.data().category == ItemData.Category.MATERIAL:
			GameState.inventory.remove(it)
			if GameState.stash.add(it):
				n += 1
			else:
				GameState.inventory.add(it)
	notify("Перенесено материалов: %d" % n, UiTheme.GOOD if n > 0 else UiTheme.TEXT_DIM)
	refresh()
