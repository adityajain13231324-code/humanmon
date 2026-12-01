class_name Stones
extends RefCounted
## The six Stones work like Pokemon types.
## Wheel: Soul -> Time -> Mind -> Space -> Power -> Reality -> back to Soul.
## Each Stone is SUPER EFFECTIVE (x2) on the next two Stones on the wheel,
## NOT VERY EFFECTIVE (x0.5) on the two before it, and normal (x1) on itself and the one opposite.
## "neutral" is for plain moves like Punch: always x1.

const WHEEL: Array[String] = ["soul", "time", "mind", "space", "power", "reality"]
const NEUTRAL := "neutral"

const NAMES := {
	"soul": "Soul", "time": "Time", "mind": "Mind", "space": "Space",
	"power": "Power", "reality": "Reality", "neutral": "Plain",
}
const CODES := {
	"soul": "SOUL", "time": "TIME", "mind": "MIND", "space": "SPACE",
	"power": "POWER", "reality": "REAL", "neutral": "PLAIN",
}
const COLORS := {
	"soul": Color("e8862a"), "time": Color("3fae5a"), "mind": Color("e6c229"),
	"space": Color("3c78d8"), "power": Color("8e4fc9"), "reality": Color("d23c3c"),
	"neutral": Color("9a9a9a"),
}

const SUPER := "super"
const WEAK := "weak"
const NORMAL := "normal"


static func is_stone(id: String) -> bool:
	return WHEEL.has(id)


static func is_move_stone(id: String) -> bool:
	return WHEEL.has(id) or id == NEUTRAL


## SUPER, WEAK or NORMAL for a move of `move_stone` hitting a fighter of `target_stone`.
static func effect(move_stone: String, target_stone: String) -> String:
	if move_stone == NEUTRAL or not WHEEL.has(move_stone) or not WHEEL.has(target_stone):
		return NORMAL
	var d := posmod(WHEEL.find(target_stone) - WHEEL.find(move_stone), 6)
	if d == 1 or d == 2:
		return SUPER
	if d == 4 or d == 5:
		return WEAK
	return NORMAL


## Exact multiplier as a fraction: Vector2i(top, bottom).
static func multiplier(eff: String) -> Vector2i:
	if eff == SUPER:
		return Vector2i(2, 1)
	if eff == WEAK:
		return Vector2i(1, 2)
	return Vector2i(1, 1)


static func code(id: String) -> String:
	return CODES.get(id, "???")


static func display_name(id: String) -> String:
	return NAMES.get(id, id)


static func color(id: String) -> Color:
	return COLORS.get(id, Color.GRAY)
