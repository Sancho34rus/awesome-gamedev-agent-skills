class_name Rarity
extends RefCounted
## Item rarity tiers: colours, roll multipliers and loot-beam style.

enum { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, MYTHIC }

const NAMES := ["Обычный", "Необычный", "Редкий", "Эпический", "Легендарный", "Мифический"]
const COLORS := [
	Color(0.72, 0.72, 0.72), Color(0.30, 0.90, 0.35), Color(0.30, 0.55, 1.0),
	Color(0.72, 0.35, 1.0), Color(1.0, 0.58, 0.12), Color(1.0, 0.18, 0.22),
]
## Multiplier applied to base stat rolls.
const STAT_MULT := [1.0, 1.15, 1.35, 1.6, 1.95, 2.4]
## Number of random bonus properties.
const AFFIXES := [0, 1, 2, 3, 4, 5]
## Sell price multiplier.
const PRICE_MULT := [1.0, 2.0, 4.0, 9.0, 20.0, 45.0]
## Base drop weights (before magic find / tier bonuses).
const WEIGHTS := [600.0, 260.0, 95.0, 30.0, 6.0, 0.6]


static func color(r: int) -> Color:
	return COLORS[clampi(r, 0, 5)]


static func display_name(r: int) -> String:
	return NAMES[clampi(r, 0, 5)]


static func bbcode(text: String, r: int) -> String:
	return "[color=#%s]%s[/color]" % [color(r).to_html(false), text]
