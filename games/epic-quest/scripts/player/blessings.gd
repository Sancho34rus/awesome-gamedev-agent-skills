class_name Blessings
extends RefCounted
## Town blessings sold by the priestess: long (one hour of play time) buffs.
## The remaining time lives in GameState.blessings, so they survive saving,
## dying and loading. The player node turns them into ordinary buffs.

const DURATION := 3600.0

## id -> definition. "stats" grow with the hero level via scale().
const DEFS := {
	&"bless_might": {"icon": &"rage", "name": "Благословение силы", "desc": "+12% к атаке и силе заклинаний",
		"color": Color(1.0, 0.55, 0.3), "price": 40, "pct": {&"attack": 0.12, &"spell_power": 0.12}},
	&"bless_ward": {"icon": &"shield", "name": "Благословение стойкости", "desc": "+15% к здоровью и броне",
		"color": Color(0.55, 0.8, 1.0), "price": 40, "pct": {&"max_hp": 0.15, &"armor": 0.15}},
	&"bless_swift": {"icon": &"charge", "name": "Благословение ветра", "desc": "+8% к скорости атаки и бега",
		"color": Color(0.6, 1.0, 0.7), "price": 35, "flat": {&"attack_speed": 0.08, &"move_speed": 0.08}},
	&"bless_wisdom": {"icon": &"arcane", "name": "Благословение мудрости", "desc": "+20% к мане и её восстановлению",
		"color": Color(0.75, 0.6, 1.0), "price": 35, "pct": {&"max_mp": 0.2, &"mp_regen": 0.2}},
	&"bless_fortune": {"icon": &"crit", "name": "Благословение удачи", "desc": "+5% крит. шанса, +15% золота и редких вещей",
		"color": Color(1.0, 0.85, 0.35), "price": 50, "flat": {&"crit_chance": 0.05, &"gold_find": 0.15, &"magic_find": 0.15}},
}


static func is_blessing(id: StringName) -> bool:
	return DEFS.has(id)


static func icon(id: StringName) -> StringName:
	return DEFS[id].get("icon", &"holy") if DEFS.has(id) else &"holy"


static func display_name(id: StringName) -> String:
	return String(DEFS[id]["name"]) if DEFS.has(id) else String(id)


## Price in gold for the current hero level.
static func price(id: StringName, level: int) -> int:
	if not DEFS.has(id):
		return 0
	return int(DEFS[id]["price"]) + 6 * (level - 1)


static func price_all(level: int) -> int:
	var t := 0
	for id: StringName in DEFS:
		t += price(id, level)
	return int(t * 0.8)


## Stat bonus for the hero right now: percentage parts are taken from the
## stats without buffs, so the bonus keeps up with new gear and levels.
static func stats_for(id: StringName) -> Dictionary:
	var out := {}
	if not DEFS.has(id):
		return out
	var def: Dictionary = DEFS[id]
	var gs: Node = Engine.get_main_loop().root.get_node_or_null(^"/root/GameState") if Engine.get_main_loop() else null
	var base: Dictionary = gs.call("compute_stats", false) if gs else {}
	var pct: Dictionary = def.get("pct", {})
	for s: StringName in pct:
		out[s] = maxf(1.0, float(base.get(s, 0.0)) * float(pct[s])) if s != &"mp_regen" else maxf(0.5, float(base.get(s, 0.0)) * float(pct[s]))
	var flat: Dictionary = def.get("flat", {})
	for s: StringName in flat:
		out[s] = float(flat[s])
	return out


static func format_time(sec: float) -> String:
	var s := maxi(0, ceili(sec))
	if s >= 60:
		return "%d мин" % ceili(s / 60.0)
	return "%d с" % s
