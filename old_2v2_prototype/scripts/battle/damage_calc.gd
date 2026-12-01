class_name DamageCalc
extends RefCounted
## Damage = round_half_up(power * ATK / DEF * matchup * attunement * modifiers)
## Computed with exact integer fractions (no floats), rounded ONCE at the end.
## Minimum 1 for a valid damaging hit (power > 0). Non-damaging moves never call this.

const ATTUNEMENT := Vector2i(6, 5)        # x1.2
const EMPOWER := Vector2i(5, 4)           # attacker deals x1.25
const WEAKEN := Vector2i(3, 4)            # attacker deals x0.75
const EXPOSE := Vector2i(5, 4)            # defender takes x1.25
const FORTIFY := Vector2i(3, 4)           # defender takes x0.75
const GUARD := Vector2i(1, 2)             # defender takes x0.5
const SPIDER_SENSE := Vector2i(1, 2)      # first single-target hit on Spider-Man


## Exact round-half-up of num/den for non-negative num and positive den.
@warning_ignore("integer_division")
static func round_half_up(num: int, den: int) -> int:
	assert(den > 0, "round_half_up: denominator must be positive")
	assert(num >= 0, "round_half_up: numerator must be non-negative")
	return (2 * num + den) / (2 * den)


## Percent of a max value, rounded half up (used by heals, Burn).
static func percent_of(value: int, percent: int) -> int:
	return round_half_up(value * percent, 100)


## modifiers: Array of {"name": String, "f": Vector2i}
## Returns a Dictionary: damage, matchup (Vector2i), label, attuned, num, den, mods (names), exact (float, debug only), error.
static func compute(power: int, atk: int, def: int, move_affinity: String,
		user_affinity: String, defender_affinity: String, modifiers: Array = []) -> Dictionary:
	if def <= 0:
		push_error("DamageCalc: defender DEF must be positive (got %d)" % def)
		return {"damage": 0, "error": "DEF must be positive"}
	if power <= 0:
		push_error("DamageCalc: compute() called for a non-damaging move (power %d)" % power)
		return {"damage": 0, "error": "power must be positive"}
	if atk < 0:
		return {"damage": 0, "error": "ATK must be non-negative"}
	var m := Stones.matchup(move_affinity, defender_affinity)
	var attuned := move_affinity != Stones.NEUTRAL and move_affinity == user_affinity
	var num := power * atk * m.x
	var den := def * m.y
	if attuned:
		num *= ATTUNEMENT.x
		den *= ATTUNEMENT.y
	var names: Array[String] = []
	for mod in modifiers:
		var f: Vector2i = mod["f"]
		num *= f.x
		den *= f.y
		names.append(String(mod["name"]))
	var dmg := round_half_up(num, den)
	if dmg < 1:
		dmg = 1
	return {
		"damage": dmg,
		"matchup": m,
		"label": Stones.label(move_affinity, defender_affinity),
		"attuned": attuned,
		"num": num,
		"den": den,
		"mods": names,
		"exact": float(num) / float(den),
		"error": "",
	}
