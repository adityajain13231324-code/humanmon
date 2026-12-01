class_name Stones
extends RefCounted
## The six-Stone wheel. Pure data + lookups, no state.
## Wheel (clockwise): Soul -> Time -> Mind -> Space -> Power -> Reality -> Soul.
## A Stone is STRONG (x1.5) vs the next two, WEAK (x0.75) vs the previous two,
## NEUTRAL (x1.0) vs itself and the Stone directly opposite.
## "neutral" is a MOVE TAG only (Strike). It is never a character affinity.

const WHEEL: Array[String] = ["soul", "time", "mind", "space", "power", "reality"]
const NEUTRAL := "neutral"

const NAMES := {
	"soul": "Soul", "time": "Time", "mind": "Mind", "space": "Space",
	"power": "Power", "reality": "Reality", "neutral": "Neutral",
}
## Short codes so the Stone is never shown by color alone.
const CODES := {
	"soul": "SOU", "time": "TIM", "mind": "MND", "space": "SPC",
	"power": "PWR", "reality": "REA", "neutral": "NEU",
}
const COLORS := {
	"soul": Color("e8862a"), "time": Color("3fae5a"), "mind": Color("e6c229"),
	"space": Color("3c78d8"), "power": Color("8e4fc9"), "reality": Color("d23c3c"),
	"neutral": Color("9a9a9a"),
}

const STRONG := "STRONG"
const WEAK := "WEAK"
const EVEN := "NEUTRAL"


static func is_stone(id: String) -> bool:
	return WHEEL.has(id)


static func is_move_affinity(id: String) -> bool:
	return WHEEL.has(id) or id == NEUTRAL


## Matchup multiplier as an exact fraction: Vector2i(numerator, denominator).
static func matchup(move_affinity: String, defender_affinity: String) -> Vector2i:
	if move_affinity == NEUTRAL:
		return Vector2i(1, 1)
	var a := WHEEL.find(move_affinity)
	var d := WHEEL.find(defender_affinity)
	if a < 0 or d < 0:
		push_error("Stones.matchup: unknown affinity '%s' vs '%s'" % [move_affinity, defender_affinity])
		return Vector2i(1, 1)
	var diff := posmod(d - a, 6)
	if diff == 1 or diff == 2:
		return Vector2i(3, 2)
	if diff == 4 or diff == 5:
		return Vector2i(3, 4)
	return Vector2i(1, 1)


static func matchup_float(move_affinity: String, defender_affinity: String) -> float:
	var m := matchup(move_affinity, defender_affinity)
	return float(m.x) / float(m.y)


static func label(move_affinity: String, defender_affinity: String) -> String:
	var m := matchup(move_affinity, defender_affinity)
	if m == Vector2i(3, 2):
		return STRONG
	if m == Vector2i(3, 4):
		return WEAK
	return EVEN


static func opposite(id: String) -> String:
	var i := WHEEL.find(id)
	if i < 0:
		return ""
	return WHEEL[(i + 3) % 6]


static func code(id: String) -> String:
	return CODES.get(id, "???")


static func display_name(id: String) -> String:
	return NAMES.get(id, id)


static func color(id: String) -> Color:
	return COLORS.get(id, Color.GRAY)
