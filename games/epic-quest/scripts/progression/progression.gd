class_name Progression
extends RefCounted
## Experience curve and attribute conversion rules.

const MAX_LEVEL := 300
const TALENT_POINTS_PER_LEVEL := 1

## Secondary stats granted by one point of each attribute.
const ATTRIBUTE_RULES := {
	&"strength": {&"attack": 1.2, &"armor": 0.4},
	&"agility": {&"attack": 0.7, &"crit_chance": 0.0008, &"dodge": 0.0004},
	&"intellect": {&"spell_power": 1.4, &"max_mp": 3.0, &"mp_regen": 0.03},
	&"vitality": {&"max_hp": 12.0, &"hp_regen": 0.05},
}
const CAPS := {&"crit_chance": 0.75, &"dodge": 0.5, &"cooldown_reduction": 0.5, &"fire_res": 0.75,
	&"ice_res": 0.75, &"lightning_res": 0.75, &"poison_res": 0.75, &"lifesteal": 0.25, &"attack_speed": 1.0, &"move_speed": 0.6}


static func xp_to_next(level: int) -> int:
	if level >= MAX_LEVEL:
		return 0
	return int(120.0 * pow(float(level), 1.55) + 60.0 * level)


static func monster_xp(base_xp: int, monster_level: int, player_level: int, tier: int) -> int:
	var diff := monster_level - player_level
	var mult := clampf(1.0 + diff * 0.12, 0.15, 1.6)
	var tiers: Array[float] = [1.0, 1.6, 3.0, 5.0]
	var tier_mult := tiers[clampi(tier, 0, 3)]
	return maxi(1, int(base_xp * (1.0 + monster_level * 0.35) * mult * tier_mult))


static func finalize(stats: Dictionary, primary: StringName) -> Dictionary:
	var out := stats.duplicate()
	for attr in ATTRIBUTE_RULES:
		var pts := float(out.get(attr, 0.0))
		var rules: Dictionary = ATTRIBUTE_RULES[attr]
		for k in rules:
			out[k] = float(out.get(k, 0.0)) + pts * float(rules[k])
	var prim := float(out.get(primary, 0.0))
	if primary == &"intellect":
		out[&"spell_power"] = float(out.get(&"spell_power", 0.0)) + prim * 0.5
	else:
		out[&"attack"] = float(out.get(&"attack", 0.0)) + prim * 0.5
	for k in CAPS:
		if out.has(k):
			out[k] = minf(float(out[k]), float(CAPS[k]))
	out[&"max_hp"] = maxf(1.0, float(out.get(&"max_hp", 100.0)))
	out[&"max_mp"] = maxf(0.0, float(out.get(&"max_mp", 50.0)))
	return out
