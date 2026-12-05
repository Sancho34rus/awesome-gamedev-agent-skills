class_name ItemInstance
extends RefCounted
## A concrete item with rolled stats. Serialised to plain dictionaries for saves.

const UPGRADE_STEP := 0.08     ## +8% of base stats per upgrade level

var uid: int = 0
var base_id: StringName
var rarity: int = 0
var item_level: int = 1
var stats: Dictionary = {}           ## rolled base stats
var affixes: Array[Dictionary] = []  ## {stat, value}
var upgrade: int = 0
var quantity: int = 1
var is_new := true


static func make(id: StringName, qty := 1) -> ItemInstance:
	var it := ItemInstance.new()
	it.uid = _new_uid()
	it.base_id = id
	it.quantity = qty
	var d := it.data()
	if d:
		it.item_level = d.item_level
		it.rarity = d.min_rarity
	return it


static func _new_uid() -> int:
	return (Time.get_ticks_usec() * 7919 + randi()) & 0x7FFFFFFFFFFF


func data() -> ItemData:
	return GameDB.get_item(base_id)


func display_name() -> String:
	var d := data()
	if d == null:
		return "???"
	var n := d.display_name
	if upgrade > 0:
		n += " +%d" % upgrade
	return n


func color() -> Color:
	return Rarity.color(rarity)


func is_stackable() -> bool:
	var d := data()
	return d != null and d.stack_max > 1


func total_stats() -> Dictionary:
	var out: Dictionary = {}
	var mult := 1.0 + UPGRADE_STEP * upgrade
	for k in stats:
		out[k] = float(stats[k]) * mult
	for a in affixes:
		var key: StringName = a["stat"]
		out[key] = float(out.get(key, 0.0)) + float(a["value"])
	return out


func power() -> float:
	var p := 0.0
	var t := total_stats()
	for k in t:
		p += float(t[k]) * float(Stats.WEIGHT.get(k, 1.0))
	return p


func sell_price() -> int:
	var d := data()
	if d == null:
		return 1
	var base := float(d.base_price) * (1.0 + item_level * 0.15)
	if d.is_equipment():
		base *= Rarity.PRICE_MULT[rarity] * (1.0 + upgrade * 0.25)
	return maxi(1, int(base * 0.35)) * quantity


func buy_price() -> int:
	var d := data()
	if d == null:
		return 1
	var base := float(d.base_price) * (1.0 + item_level * 0.15)
	if d.is_equipment():
		base *= Rarity.PRICE_MULT[rarity]
	return maxi(1, int(base))


func to_dict() -> Dictionary:
	var aff: Array = []
	for a in affixes:
		aff.append({"stat": String(a["stat"]), "value": a["value"]})
	var st := {}
	for k in stats:
		st[String(k)] = stats[k]
	return {"uid": uid, "id": String(base_id), "r": rarity, "lvl": item_level, "stats": st, "aff": aff,
		"up": upgrade, "qty": quantity, "new": is_new}


static func from_dict(d: Dictionary) -> ItemInstance:
	var it := ItemInstance.new()
	it.uid = SaveUtil.integer(d.get("uid"), 0)
	if it.uid <= 0:
		it.uid = _new_uid()
	it.base_id = StringName(SaveUtil.text(d.get("id")))
	var data := it.data()
	it.rarity = SaveUtil.integer(d.get("r"))
	if data:
		it.rarity = clampi(it.rarity, data.min_rarity, data.max_rarity)
	it.item_level = clampi(SaveUtil.integer(d.get("lvl"), 1), 1, 120)
	var st := SaveUtil.dict(d.get("stats"))
	for k in st:
		it.stats[StringName(str(k))] = SaveUtil.num(st[k])
	for a in SaveUtil.arr(d.get("aff")):
		var ad := SaveUtil.dict(a)
		if ad.has("stat") and ad.has("value"):
			it.affixes.append({"stat": StringName(SaveUtil.text(ad["stat"])), "value": SaveUtil.num(ad["value"])})
	it.upgrade = clampi(SaveUtil.integer(d.get("up")), 0, 10)
	it.quantity = maxi(1, SaveUtil.integer(d.get("qty"), 1))
	if data:
		it.quantity = mini(it.quantity, maxi(1, data.stack_max))
	it.is_new = SaveUtil.flag(d.get("new"))
	return it
