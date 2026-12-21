class_name WildRules
extends RefCounted
## Who can be out in the grass right now (data/story/wild_humanmons.json pools). Pure rules, tested in
## tests/wild_moods_test.gd; the map (overworld_screen.gd) does the walking.
##
## A pool entry: {"id", "weight", optional "when": "day" | "night" | "rain", optional "mood": "shy" | "proud" | "sleepy",
## optional "visitor": true (not the hero's home area; tools/spread_wild_heroes.py, the Humandex lists home first)}
## - "when" limits the hero to that time (night = the clock's dark hours, rain = rain or a storm).
## - Sleepy heroes nap at night only, even without "when".
## - shy: steps away if you walk straight at it (come from the side or behind).
##   proud: walks up to you and starts the battle.   sleepy: doesn't wander; you can walk right up.

const MOODS := ["", "shy", "proud", "sleepy"]
const WHENS := ["", "day", "night", "rain"]


## True if a pool entry may appear now.
static func fits_now(entry: Dictionary, night: bool, weather: String) -> bool:
	var when := str(entry.get("when", ""))
	if when == "" and str(entry.get("mood", "")) == "sleepy":
		when = "night"
	match when:
		"day":
			return not night
		"night":
			return night
		"rain":
			return weather == "rain" or weather == "storm"
	return true


## The pool entries that can appear now: not in your team, not already out, and right for the time/weather.
static func eligible(pool: Array, party: Array, out_ids: Array, night: bool, weather: String) -> Array:
	var out: Array = []
	for p in pool:
		var id := str(p.get("id", ""))
		if party.has(id) or out_ids.has(id):
			continue
		if fits_now(p, night, weather):
			out.append(p)
	return out


## Weighted pick from eligible entries. `roll` is 1..total weight (the caller's seeded RNG).
static func total_weight(pool: Array) -> int:
	var total := 0
	for p in pool:
		total += maxi(1, int(p.get("weight", 1)))
	return total


static func pick(pool: Array, roll: int) -> Dictionary:
	for p in pool:
		roll -= maxi(1, int(p.get("weight", 1)))
		if roll <= 0:
			return p
	return pool.back() if not pool.is_empty() else {}


## Shy heroes notice you when you're close and facing them along a row or column.
static func sees_you_coming(hero: Vector2i, player: Vector2i, facing: Vector2i, reach := 3) -> bool:
	var gap := hero - player
	if absi(gap.x) + absi(gap.y) > reach or gap == Vector2i.ZERO:
		return false
	# straight ahead (or one tile off the line) in the direction you face
	if facing.x != 0:
		return signi(gap.x) == facing.x and absi(gap.y) <= 1
	return signi(gap.y) == facing.y and absi(gap.x) <= 1


## Problems in the wild data (checked by the test, so a typo can't slip into a pool).
static func validate(areas: Dictionary, known_ids: Array) -> Array:
	var errors: Array = []
	for aid in areas:
		for p in (areas[aid] as Dictionary).get("pool", []):
			var id := str(p.get("id", ""))
			if not known_ids.has(id):
				errors.append("%s: unknown hero %s" % [aid, id])
			if not MOODS.has(str(p.get("mood", ""))):
				errors.append("%s: %s has an unknown mood %s" % [aid, id, p.get("mood")])
			if not WHENS.has(str(p.get("when", ""))):
				errors.append("%s: %s has an unknown time %s" % [aid, id, p.get("when")])
	return errors
