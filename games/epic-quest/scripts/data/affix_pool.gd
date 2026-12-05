class_name AffixPool
extends Resource
## Random bonus properties. entries: {stat, min, max, per_level, groups: "weapon,armor,accessory"}

@export var entries: Array[Dictionary] = []


func for_group(group: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in entries:
		if group in String(e.get("groups", "")).split(","):
			out.append(e)
	return out
