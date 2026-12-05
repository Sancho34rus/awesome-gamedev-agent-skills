class_name StatusEffects
extends Node
## Burn, poison, freeze, stun and slow on any combatant. The owner must
## implement take_damage(info: DamageInfo) and may react to `changed`.

signal changed

const NAMES := {&"burn": "Горение", &"poison": "Яд", &"freeze": "Заморозка", &"stun": "Оглушение", &"slow": "Замедление"}
const COLORS := {&"burn": Color(1, 0.5, 0.1), &"poison": Color(0.45, 1, 0.3), &"freeze": Color(0.5, 0.85, 1), &"stun": Color(1, 0.95, 0.4), &"slow": Color(0.6, 0.7, 1)}

var effects: Dictionary = {}   ## name -> {time, power, tick, source}
var immune := false            ## bosses ignore hard control
var _icon: Label3D


## `base` is the damage of the hit that applied the effect; DoTs tick a share of it.
func apply(status: StringName, duration: float, power: float, source: Node3D, base := 10.0) -> void:
	if status == &"" or duration <= 0.0:
		return
	if immune and (status == &"stun" or status == &"freeze"):
		duration *= 0.25
	var cur: Dictionary = effects.get(status, {})
	effects[status] = {"time": maxf(duration, float(cur.get("time", 0.0))), "power": maxf(power, float(cur.get("power", 0.0))),
		"tick": float(cur.get("tick", 0.5)), "source": source, "base": maxf(base, float(cur.get("base", 0.0)))}
	changed.emit()


func clear() -> void:
	effects.clear()
	changed.emit()


func has(status: StringName) -> bool:
	return effects.has(status)


func is_disabled() -> bool:
	return effects.has(&"stun") or effects.has(&"freeze")


func speed_mult() -> float:
	var m := 1.0
	if effects.has(&"slow"):
		m *= 0.55
	if effects.has(&"freeze") or effects.has(&"stun"):
		m = 0.0
	return m


func _process(delta: float) -> void:
	if effects.is_empty():
		return
	var owner_node := get_parent()
	var expired: Array[StringName] = []
	for s: StringName in effects:
		var e: Dictionary = effects[s]
		e["time"] = float(e["time"]) - delta
		if s == &"burn" or s == &"poison":
			e["tick"] = float(e["tick"]) - delta
			if float(e["tick"]) <= 0.0:
				e["tick"] = 0.5
				if owner_node.has_method("take_damage"):
					var base := float(e.get("base", 10.0))
					var src: Node3D = e["source"] if is_instance_valid(e["source"]) else null
					var info := DamageInfo.make(maxf(1.0, base * maxf(float(e["power"]), 0.08) * 0.5), &"fire" if s == &"burn" else &"poison", src)
					info.is_dot = true
					owner_node.call("take_damage", info)
		if float(e["time"]) <= 0.0:
			expired.append(s)
	for s in expired:
		effects.erase(s)
	if not expired.is_empty():
		changed.emit()


func describe() -> String:
	var parts: PackedStringArray = []
	for s in effects:
		parts.append(NAMES.get(s, String(s)))
	return ", ".join(parts)


func dominant_color() -> Color:
	for s in [&"freeze", &"stun", &"burn", &"poison", &"slow"]:
		if effects.has(s):
			return COLORS[s]
	return Color.TRANSPARENT
