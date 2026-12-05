class_name SkillData
extends Resource
## One active ability. All numbers are tunable here, never in scripts.

enum Kind { MELEE_ARC, AOE_SELF, AOE_TARGET, PROJECTILE, MULTI_PROJECTILE, CHAIN, DASH, BUFF, HEAL, SUMMON, TRAP, LEAP }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var icon := &"sword"            ## procedural icon id (see IconPainter)
@export var color := Color(1, 0.8, 0.3)
@export var is_ultimate := false
@export var unlock_level := 1
@export var kind: Kind = Kind.MELEE_ARC
@export var cooldown := 6.0
@export var cost := 10.0
@export var damage_mult := 1.5          ## multiplier of attack / spell power
@export var flat_damage := 0.0
@export var uses_spell_power := false
@export var damage_type := &"physical"
@export var radius := 3.0
@export var reach := 3.0
@export var angle_deg := 120.0
@export var projectile_speed := 22.0
@export var count := 1                  ## projectiles, chain jumps, hits…
@export var duration := 0.0             ## buffs, zones, summons
@export var tick_interval := 0.5
@export var knockback := 0.0
@export var status := &""               ## burn, poison, freeze, stun, slow
@export var status_chance := 0.0
@export var status_duration := 0.0
@export var status_power := 0.0
@export var buff_stats := {}            ## stat -> value while the buff lasts
@export var heal_percent := 0.0         ## of max hp
@export var stealth := false
@export var summon_monster := &""
@export var animation := &"1H_Melee_Attack_Chop"
@export var anim_speed := 1.0
@export var impact_delay := 0.25        ## seconds into the animation when the effect happens
@export var vfx := &"slash"
@export var sound := &"swing"
@export var camera_shake := 0.0


func describe(stats: Dictionary) -> String:
	var power := float(stats.get(&"spell_power" if uses_spell_power else &"attack", 10.0))
	var dmg := int(power * damage_mult + flat_damage)
	var t := description.replace("{dmg}", str(dmg)).replace("{dur}", "%.0f" % duration)
	t = t.replace("{pct}", "%.0f" % (heal_percent * 100.0)).replace("{cnt}", str(count))
	return t
