class_name SaveUtil
extends RefCounted
## Type-safe readers for save data. A save can be truncated, hand-edited or
## come from another version, so every value is checked before it is used.


static func dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func arr(v: Variant) -> Array:
	return v if v is Array else []


static func num(v: Variant, def := 0.0) -> float:
	if v is int or v is float:
		var f := float(v)
		return f if is_finite(f) else def
	if v is String and (v as String).is_valid_float():
		return (v as String).to_float()
	return def


static func integer(v: Variant, def := 0) -> int:
	return int(num(v, float(def)))


static func text(v: Variant, def := "") -> String:
	return String(v) if v is String or v is StringName else def


static func flag(v: Variant, def := false) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return float(v) != 0.0
	return def


static func names(v: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	for e in arr(v):
		if e is String or e is StringName:
			out.append(StringName(e))
	return out
