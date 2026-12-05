class_name HudFormat
extends RefCounted
## Number formatting shared by HUD bars, so a value never reads above its
## maximum (e.g. "493 / 492" from rounding the two numbers differently).


## "current / max": both rounded the same way. A living character never
## shows 0 and a full bar shows exactly max.
static func pair(value: float, max_value: float) -> String:
	var mx := maxi(1, roundi(max_value))
	var v := clampi(roundi(value), 0, mx)
	if value > 0.0 and v == 0:
		v = 1
	return "%d / %d" % [v, mx]


## Compact remaining time for buff icons: "42м", "15с".
static func short_time(sec: float) -> String:
	var s := maxi(0, ceili(sec))
	if s >= 60:
		return "%dм" % ceili(s / 60.0)
	return "%dс" % s
