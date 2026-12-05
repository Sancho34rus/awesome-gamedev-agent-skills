class_name RecipeBook
extends RefCounted
## Crafting / upgrade / salvage rules in one data table (balance lives here,
## not inside UI code). `station`: forge (blacksmith) or alchemy (alchemist).

const RECIPES: Array[Dictionary] = [
	{"id": &"iron_sword", "station": &"forge", "rarity": Vector2i(1, 2), "gold": 40, "mats": {&"iron_ore": 3}},
	{"id": &"round_shield", "station": &"forge", "rarity": Vector2i(1, 2), "gold": 35, "mats": {&"iron_ore": 3, &"orc_tusk": 1}},
	{"id": &"woodcutter_axe", "station": &"forge", "rarity": Vector2i(1, 2), "gold": 35, "mats": {&"iron_ore": 2, &"orc_tusk": 1}},
	{"id": &"iron_boots", "station": &"forge", "rarity": Vector2i(1, 2), "gold": 30, "mats": {&"iron_ore": 2, &"slime_gel": 2}},
	{"id": &"plate_gauntlets", "station": &"forge", "rarity": Vector2i(1, 3), "gold": 60, "mats": {&"iron_ore": 4, &"orc_tusk": 2}},
	{"id": &"brawler_ring", "station": &"forge", "rarity": Vector2i(2, 3), "gold": 80, "mats": {&"orc_tusk": 4, &"arcane_essence": 1}},
	{"id": &"bone_blade", "station": &"forge", "rarity": Vector2i(2, 3), "gold": 90, "mats": {&"bone_dust": 5, &"iron_ore": 3}},
	{"id": &"dragonslayer_helm", "station": &"forge", "rarity": Vector2i(3, 4), "gold": 250, "mats": {&"dragon_scale": 2, &"iron_ore": 6, &"arcane_essence": 2}},
	{"id": &"potion_health_small", "station": &"alchemy", "qty": 2, "gold": 4, "mats": {&"meadow_herb": 1}},
	{"id": &"potion_health", "station": &"alchemy", "qty": 1, "gold": 12, "mats": {&"meadow_herb": 2, &"slime_gel": 1}},
	{"id": &"potion_mana_small", "station": &"alchemy", "qty": 2, "gold": 6, "mats": {&"meadow_herb": 1, &"slime_gel": 1}},
	{"id": &"elixir_power", "station": &"alchemy", "qty": 1, "gold": 40, "mats": {&"meadow_herb": 3, &"arcane_essence": 1}},
	{"id": &"meadow_amulet", "station": &"alchemy", "rarity": Vector2i(1, 3), "gold": 70, "mats": {&"slime_gel": 3, &"meadow_herb": 2, &"arcane_essence": 1}},
]

const MAX_UPGRADE := 10
const POTION_STOCK: Array[StringName] = [&"potion_health_small", &"potion_health", &"potion_mana_small", &"elixir_power"]


static func for_station(station: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in RECIPES:
		if r["station"] == station and GameDB.get_item(r["id"]) != null:
			out.append(r)
	return out


static func can_afford(mats: Dictionary, gold: int) -> bool:
	if GameState.gold < gold:
		return false
	for m: StringName in mats:
		if GameState.inventory.count(m) < int(mats[m]):
			return false
	return true


static func pay(mats: Dictionary, gold: int) -> void:
	for m: StringName in mats:
		GameState.inventory.consume(m, int(mats[m]))
	GameState.add_gold(-gold)


## Cost to raise an item from +n to +(n+1).
static func upgrade_cost(it: ItemInstance) -> Dictionary:
	var n := it.upgrade
	var mats := {&"iron_ore": 1 + n}
	if n >= 4:
		mats[&"arcane_essence"] = 1 + (n - 4) / 2
	if n >= 8:
		mats[&"dragon_scale"] = 1
	return {"gold": int((20 + it.item_level * 6) * (1.0 + n * 0.6) * (1.0 + it.rarity * 0.35)), "mats": mats}


## Materials returned when an item is dismantled.
static func salvage_result(it: ItemInstance) -> Dictionary:
	var out := {&"iron_ore": 1 + it.rarity + it.upgrade / 2}
	if it.rarity >= 2:
		out[&"arcane_essence"] = it.rarity - 1
	if it.rarity >= 4:
		out[&"dragon_scale"] = 1
	return out


static func mats_text(mats: Dictionary, gold: int) -> String:
	var parts: Array[String] = []
	for m: StringName in mats:
		var d := GameDB.get_item(m)
		var have := GameState.inventory.count(m)
		var need := int(mats[m])
		parts.append("[color=#%s]%s %d/%d[/color]" % ["6fe86f" if have >= need else "ff6a60", d.display_name if d else String(m), have, need])
	if gold > 0:
		parts.append("[color=#%s]%d з.[/color]" % ["f5cc6a" if GameState.gold >= gold else "ff6a60", gold])
	return ",  ".join(parts)
