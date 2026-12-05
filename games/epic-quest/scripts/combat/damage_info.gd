class_name DamageInfo
extends RefCounted
## One hit travelling from an attacker to a target.

var amount := 0.0
var type: StringName = &"physical"
var is_crit := false
var source: Node3D
var knockback := 0.0
var direction := Vector3.ZERO
var status: StringName = &""
var status_chance := 0.0
var status_duration := 0.0
var status_power := 0.0
var is_dot := false
var skill_id: StringName = &""


static func make(p_amount: float, p_type: StringName, p_source: Node3D) -> DamageInfo:
	var d := DamageInfo.new()
	d.amount = p_amount
	d.type = p_type
	d.source = p_source
	return d


func with_status(s: StringName, chance: float, dur: float, power := 0.0) -> DamageInfo:
	status = s
	status_chance = chance
	status_duration = dur
	status_power = power
	return self
