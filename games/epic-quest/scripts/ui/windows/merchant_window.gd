extends UiWindow
## Merchant: buy (potions shop or rotating gear stock), sell from the bag
## (with "sell all junk"), and buy back recently sold items.

static var _stocks: Dictionary = {}     ## npc id -> {items, level, time}
static var _buyback: Array[ItemInstance] = []
static var _session := -1
const BUYBACK_MAX := 30

var npc: Npc
var kind: StringName = &"shop_gear"
var _tabs: TabBar
var _grid: GridContainer
var _slots: Array[ItemSlot] = []
var _details: RichTextLabel
var _actions: VBoxContainer
var _gold: Label
var _selected: ItemInstance
var _mode := 0   ## 0 buy, 1 sell, 2 buyback
var picked: Array[ItemInstance] = []   ## sell tab: every item the player ticked


func _init() -> void:
	super._init()
	panel_size = Vector2(1380, 820)


func _build(ctx: Variant) -> void:
	if _session != GameState.session_id:   # another hero: fresh stock, no buyback
		_session = GameState.session_id
		_stocks.clear()
		_buyback.clear()
	var d: Dictionary = ctx if ctx is Dictionary else {}
	npc = d.get("npc") as Npc
	kind = d.get("kind", &"shop_gear")
	title_label.text = (npc.display_name if npc else "Торговец") + (" — зелья и травы" if kind == &"shop_potions" else " — снаряжение")
	var top := UiTheme.hbox(10)
	body.add_child(top)
	_tabs = TabBar.new()
	_tabs.add_tab("Купить")
	_tabs.add_tab("Продать")
	_tabs.add_tab("Выкуп")
	_tabs.add_theme_font_size_override("font_size", UiTheme.fs(20))
	_tabs.tab_changed.connect(func(i: int) -> void:
		_mode = i
		_selected = null
		picked.clear()
		refresh())
	top.add_child(_tabs)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	if kind == &"shop_gear":
		top.add_child(UiTheme.button("Обновить товар (25 з.)", _reroll, Vector2(0, 44), 16))
	_gold = UiTheme.label("", 22, UiTheme.GOLD, &"bold")
	top.add_child(_gold)
	var h := UiTheme.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var gl: Array = UiWindow.item_grid(grid_columns(9, 470.0 + 110.0))
	h.add_child(gl[0])
	_grid = gl[1]
	var det := PanelContainer.new()
	det.custom_minimum_size.x = 470
	det.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_LIGHT, UiTheme.GOLD_DIM, 2, 10, 2, 12))
	h.add_child(det)
	var dv := UiTheme.vbox(8)
	det.add_child(dv)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dv.add_child(ds)
	_details = UiTheme.rich()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_details)
	_actions = UiTheme.vbox(8)
	dv.add_child(_actions)
	_ensure_stock()
	refresh()


func _stock_key() -> String:
	return String(npc.npc_id if npc else &"merchant") + ":" + String(kind)


func _ensure_stock(force := false) -> void:
	var key := _stock_key()
	var st: Dictionary = _stocks.get(key, {})
	var stale := st.is_empty() or int(st.get("level", 0)) != GameState.level or GameState.play_time - float(st.get("time", 0.0)) > 600.0
	if not force and not stale:
		return
	var items: Array[ItemInstance] = []
	if kind == &"shop_potions":
		for id in RecipeBook.POTION_STOCK:
			var it := ItemInstance.make(id, 1)
			if it:
				it.is_new = false
				items.append(it)
		var herb := ItemInstance.make(&"meadow_herb", 1)
		if herb:
			herb.is_new = false
			items.append(herb)
	else:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in 12:
			var d := LootGenerator.pick_equipment(GameState.level + rng.randi_range(0, 1))
			if d == null:
				continue
			var r := 0
			var roll := rng.randf()
			if roll > 0.55:
				r = 1
			if roll > 0.85:
				r = 2
			if roll > 0.97:
				r = 3
			var it2 := LootGenerator.create(d.id, GameState.level, clampi(r, d.min_rarity, d.max_rarity))
			if it2:
				it2.is_new = false
				items.append(it2)
		var ore := ItemInstance.make(&"iron_ore", 1)
		if ore:
			ore.is_new = false
			items.append(ore)
	_stocks[key] = {"items": items, "level": GameState.level, "time": GameState.play_time}


func _list() -> Array[ItemInstance]:
	match _mode:
		0:
			var st: Dictionary = _stocks[_stock_key()]
			var arr: Array[ItemInstance] = []
			arr.assign(st["items"])
			return arr
		1:
			var out: Array[ItemInstance] = []
			for it in GameState.inventory.items:
				if it.data() and it.data().category != ItemData.Category.QUEST:
					out.append(it)
			return out
		_:
			return _buyback.duplicate()


func _price(it: ItemInstance) -> int:
	match _mode:
		0:
			return it.buy_price()
		1:
			return it.sell_price()
		_:
			return it.sell_price()


func refresh() -> void:
	var items := _list()
	var cells := maxi(items.size(), 36)
	while _slots.size() < cells:
		var s := ItemSlot.new(80.0)
		s.slot_pressed.connect(func(sl: ItemSlot) -> void:
			if sl.item:
				toggle_pick(sl.item)
				Audio.play(&"click", 0.05, -10.0)
				refresh())
		_grid.add_child(s)
		_slots.append(s)
	for i in _slots.size():
		var it: ItemInstance = items[i] if i < items.size() else null
		_slots[i].visible = i < cells
		_slots[i].set_item(it, _price(it) if it else -1)
		_slots[i].selected = it != null and (picked.has(it) if _mode == 1 else it == _selected)
	_gold.text = "Золото: %d" % GameState.gold
	if _selected and not items.has(_selected):
		_selected = null
	for p in picked.duplicate():
		if not items.has(p):
			picked.erase(p)
	_show_details()


func _show_details() -> void:
	for c in _actions.get_children():
		c.queue_free()
	if _mode == 1 and picked.size() > 0:
		_show_picked()
		return
	if _selected == null:
		var hint: String = ["Выберите товар, чтобы увидеть его свойства и цену.", "Выберите предмет из сумки, чтобы продать его.", "Здесь можно выкупить недавно проданные вещи."][_mode]
		_details.text = "[color=#b0a890]%s[/color]" % hint
		if _mode == 1:
			_details.text = "[color=#b0a890]Нажимайте на предметы в сумке, чтобы отметить сразу несколько, и продайте их одной кнопкой.[/color]"
			var junk := _junk()
			var bj := UiTheme.button("Продать хлам: %d шт. (+%d з.)" % [junk.size(), _total(junk)], _sell_junk, Vector2(0, 50), 17)
			bj.tooltip_text = "Обычное (серое) снаряжение"
			bj.disabled = junk.is_empty()
			_actions.add_child(bj)
			var extra := _unneeded()
			var bu := UiTheme.button("Продать ненужное: %d шт. (+%d з.)" % [extra.size(), _total(extra)], _sell_unneeded, Vector2(0, 50), 17)
			bu.tooltip_text = "Снаряжение хуже надетого или не подходящее классу.\nЛегендарные, сетовые и улучшенные вещи не продаются."
			bu.disabled = extra.is_empty()
			_actions.add_child(bu)
		return
	_details.text = ItemTooltip.describe(_selected, true)
	var price := _price(_selected)
	match _mode:
		0:
			var b := UiTheme.button("Купить за %d з." % price, func() -> void: _buy(1), Vector2(0, 52))
			b.disabled = GameState.gold < price
			_actions.add_child(b)
			if _selected.is_stackable():
				var b5 := UiTheme.button("Купить 5 шт. за %d з." % (price * 5), func() -> void: _buy(5), Vector2(0, 52))
				b5.disabled = GameState.gold < price * 5
				_actions.add_child(b5)
		1:
			_actions.add_child(UiTheme.button("Продать за %d з." % price, _sell, Vector2(0, 52)))
		2:
			var bb := UiTheme.button("Выкупить за %d з." % price, _buyback_selected, Vector2(0, 52))
			bb.disabled = GameState.gold < price
			_actions.add_child(bb)


## Sell tab: a tap ticks / unticks the item; other tabs select one item.
func toggle_pick(it: ItemInstance) -> void:
	if _mode != 1:
		_selected = it
		return
	if picked.has(it):
		picked.erase(it)
		_selected = picked.back() if picked.size() > 0 else null
	else:
		picked.append(it)
		_selected = it


func _show_picked() -> void:
	var total := _total(picked)
	if picked.size() == 1:
		_details.text = ItemTooltip.describe(picked[0], true)
	else:
		var names: Array[String] = []
		for it in picked:
			names.append("[color=#%s]%s[/color]  [color=#f5cc6a]%d з.[/color]" % [Rarity.color(it.rarity).to_html(false), it.display_name(), it.sell_price()])
		_details.text = "[b]Отмечено предметов: %d[/b]\n\n%s" % [picked.size(), "\n".join(names)]
	var b := UiTheme.button("Продать отмеченное: %d шт. (+%d з.)" % [picked.size(), total], sell_picked, Vector2(0, 52), 17)
	b.name = "SellPicked"
	_actions.add_child(b)
	var row := UiTheme.hbox(8)
	_actions.add_child(row)
	var ball := UiTheme.button("Отметить всё", func() -> void:
		for it: ItemInstance in GameState.inventory.items:
			if not picked.has(it) and not GameState.equipment.values().has(it):
				picked.append(it)
		refresh(), Vector2(0, 46), 16)
	ball.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ball)
	var bclr := UiTheme.button("Снять отметки", func() -> void:
		picked.clear()
		_selected = null
		refresh(), Vector2(0, 46), 16)
	bclr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bclr)


func sell_picked() -> void:
	var items := picked.duplicate()
	picked.clear()
	_selected = null
	_sell_many(items, "Ничего не отмечено")


func _buy(qty: int) -> void:
	var price := _selected.buy_price() * qty
	if GameState.gold < price:
		notify("Недостаточно золота")
		return
	var it: ItemInstance
	if _selected.is_stackable():
		it = ItemInstance.make(_selected.base_id, qty)
	else:
		it = _selected
	if not GameState.inventory.add(it):
		notify("Инвентарь переполнен")
		return
	GameState.add_gold(-price)
	if not _selected.is_stackable():
		var st: Dictionary = _stocks[_stock_key()]
		(st["items"] as Array).erase(_selected)
		_selected = null
	Audio.play(&"coin")
	EventBus.item_looted.emit(it)
	refresh()


func _sell() -> void:
	var it := _selected
	var price := it.sell_price()
	GameState.inventory.remove(it)
	GameState.add_gold(price)
	_buyback.push_front(it)
	if _buyback.size() > BUYBACK_MAX:
		_buyback.pop_back()
	Audio.play(&"coin")
	notify("Продано: %s (+%d з.)" % [it.display_name(), price], UiTheme.GOLD)
	_selected = null
	refresh()


## Common (grey) equipment.
func _junk() -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for it: ItemInstance in GameState.inventory.items:
		var d := it.data()
		if d and d.is_equipment() and it.rarity == Rarity.COMMON and d.set_id == &"" and it.upgrade == 0:
			out.append(it)
	return out


## Everything GameState.is_unneeded() says the hero can do without.
func _unneeded() -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for it: ItemInstance in GameState.inventory.items:
		if GameState.is_unneeded(it):
			out.append(it)
	return out


static func _total(items: Array[ItemInstance]) -> int:
	var t := 0
	for it in items:
		t += it.sell_price()
	return t


func _sell_junk() -> void:
	_sell_many(_junk(), "Обычных предметов нет")


func _sell_unneeded() -> void:
	_sell_many(_unneeded(), "Ненужных предметов нет")


func _sell_many(items: Array[ItemInstance], none_msg: String) -> void:
	if items.is_empty():
		notify(none_msg, UiTheme.TEXT_DIM)
		return
	var total := 0
	for it in items:
		total += it.sell_price()
		GameState.inventory.remove(it)
		_buyback.push_front(it)
	while _buyback.size() > BUYBACK_MAX:
		_buyback.pop_back()
	GameState.add_gold(total)
	Audio.play(&"coin")
	notify("Продано предметов: %d (+%d з.)" % [items.size(), total], UiTheme.GOLD)
	refresh()


func _buyback_selected() -> void:
	var price := _selected.sell_price()
	if GameState.gold < price:
		return
	if not GameState.inventory.add(_selected):
		notify("Инвентарь переполнен")
		return
	GameState.add_gold(-price)
	_buyback.erase(_selected)
	_selected = null
	Audio.play(&"coin")
	refresh()


func _reroll() -> void:
	if GameState.gold < 25:
		notify("Недостаточно золота")
		return
	GameState.add_gold(-25)
	_ensure_stock(true)
	_selected = null
	Audio.play(&"coin")
	refresh()
