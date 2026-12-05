class_name Inventory
extends RefCounted
## Bag with stacking, sorting and filtering.

signal changed

enum SortMode { RARITY, TYPE, LEVEL, NEWEST }
const SORT_NAMES := ["По редкости", "По типу", "По уровню", "Новые"]

var capacity := 120
var items: Array[ItemInstance] = []


func is_full() -> bool:
	return items.size() >= capacity


func free_slots() -> int:
	return capacity - items.size()


## True when `item` would go in completely (a free slot, or room on a stack).
func can_fit(item: ItemInstance) -> bool:
	if item == null or item.data() == null:
		return false
	if not is_full():
		return true
	if item.is_stackable():
		var room := 0
		for it in items:
			if it.base_id == item.base_id:
				room += maxi(0, item.data().stack_max - it.quantity)
		return room >= item.quantity
	return false


## Adds an item (merging stacks). Returns false when there is no room.
func add(item: ItemInstance) -> bool:
	if item == null or item.data() == null:
		return false
	if item.is_stackable():
		var max_stack := item.data().stack_max
		for it in items:
			if it.base_id == item.base_id and it.quantity < max_stack:
				var moved := mini(max_stack - it.quantity, item.quantity)
				it.quantity += moved
				item.quantity -= moved
				if item.quantity <= 0:
					changed.emit()
					return true
	if is_full():
		changed.emit()
		return false
	items.append(item)
	changed.emit()
	return true


func remove(item: ItemInstance) -> void:
	items.erase(item)
	changed.emit()


func count(base_id: StringName) -> int:
	var n := 0
	for it in items:
		if it.base_id == base_id:
			n += it.quantity
	return n


## Removes qty units of a stackable item. Returns false (and removes nothing) if not enough.
func consume(base_id: StringName, qty := 1) -> bool:
	if count(base_id) < qty:
		return false
	var left := qty
	for it in items.duplicate():
		if left <= 0:
			break
		if it.base_id == base_id:
			var take := mini(it.quantity, left)
			it.quantity -= take
			left -= take
			if it.quantity <= 0:
				items.erase(it)
	changed.emit()
	return true


func find_uid(uid: int) -> ItemInstance:
	for it in items:
		if it.uid == uid:
			return it
	return null


## Joins split stacks of the same item (old saves kept potions in stacks of 20).
## Returns how many cells were freed.
func merge_stacks() -> int:
	var first := {}
	var freed: Array[ItemInstance] = []
	for it in items:
		if not it.is_stackable():
			continue
		var cap := maxi(1, it.data().stack_max)
		var head: ItemInstance = first.get(it.base_id)
		if head == null or head.quantity >= cap:
			first[it.base_id] = it
			continue
		var moved := mini(cap - head.quantity, it.quantity)
		head.quantity += moved
		it.quantity -= moved
		if it.quantity <= 0:
			freed.append(it)
		else:
			first[it.base_id] = it
	for it in freed:
		items.erase(it)
	return freed.size()


func sort(mode: int) -> void:
	merge_stacks()
	match mode:
		SortMode.RARITY:
			items.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool:
				if a.rarity != b.rarity: return a.rarity > b.rarity
				return a.power() > b.power())
		SortMode.TYPE:
			items.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool:
				var ca := int(a.data().category); var cb := int(b.data().category)
				if ca != cb: return ca < cb
				if a.data().slot != b.data().slot: return String(a.data().slot) < String(b.data().slot)
				return a.rarity > b.rarity)
		SortMode.LEVEL:
			items.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool:
				if a.item_level != b.item_level: return a.item_level > b.item_level
				return a.rarity > b.rarity)
		SortMode.NEWEST:
			items.sort_custom(func(a: ItemInstance, b: ItemInstance) -> bool:
				if a.is_new != b.is_new: return a.is_new
				return a.uid > b.uid)
	changed.emit()


## filter: "all", "weapon", "armor", "accessory", "consumable", "material"
func filtered(filter: String) -> Array[ItemInstance]:
	if filter == "all":
		return items.duplicate()
	var out: Array[ItemInstance] = []
	for it in items:
		var c := it.data().category
		var ok := false
		match filter:
			"weapon": ok = c == ItemData.Category.WEAPON
			"armor": ok = c == ItemData.Category.ARMOR
			"accessory": ok = c == ItemData.Category.ACCESSORY
			"consumable": ok = c == ItemData.Category.CONSUMABLE
			"material": ok = c == ItemData.Category.MATERIAL or c == ItemData.Category.QUEST
		if ok:
			out.append(it)
	return out


func to_array() -> Array:
	var arr: Array = []
	for it in items:
		arr.append(it.to_dict())
	return arr


func load_array(arr: Array) -> void:
	items.clear()
	for d in arr:
		if not d is Dictionary:
			continue
		var it := ItemInstance.from_dict(d)
		if it.data() != null:
			items.append(it)
	merge_stacks()
	changed.emit()
