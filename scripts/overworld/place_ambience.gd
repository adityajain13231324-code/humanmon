class_name PlaceAmbience
extends RefCounted
## Place sounds (town crowds, Clockspire's clocks, ropeway wind...): one extra loop per map, layered over the
## weather sound. The table is data/audio/place_ambience.json; the files are assets/ambience/places/<loop>.ogg.
## Atmosphere.update_sound plays the result in main's "place" ambience slot.

const PATH := "res://data/audio/place_ambience.json"
const RAIN_DB := -6.0          # rain and storms cover the place sound a little

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
	return _data


## {"track": "places/<loop>" or "", "db": float} for this map, story, time (night 0..1) and weather.
static func pick(map_id: String, story: Dictionary, night: float, weather: String) -> Dictionary:
	var entry: Dictionary = (data().get("maps", {}) as Dictionary).get(map_id, {})
	if entry.is_empty():
		return {"track": "", "db": 0.0}
	var after: Dictionary = entry.get("after", {})
	if not after.is_empty() and Story.has(story, str(after.get("flag", ""))):
		entry = after
	var is_night := night > 0.5
	var loop := str(entry.get("day", ""))
	if is_night and entry.has("night"):
		loop = str(entry["night"])
	var db := float(entry.get("db", 0.0))
	if is_night and entry.has("night_db"):
		db = float(entry["night_db"])
	if weather in ["rain", "storm"]:
		db += RAIN_DB
	return {"track": ("places/" + loop) if loop != "" else "", "db": db}


## The loop for the cable car ride (scripts/story/ropeway_ride.gd).
static func ride() -> Dictionary:
	var r: Dictionary = data().get("ropeway_ride", {})
	var loop := str(r.get("loop", ""))
	return {"track": ("places/" + loop) if loop != "" else "", "db": float(r.get("db", 0.0))}


## Every loop the table names (for the tests).
static func all_loops() -> Array:
	var out: Array = []
	for e in (data().get("maps", {}) as Dictionary).values():
		for part in [e, (e as Dictionary).get("after", {})]:
			for k in ["day", "night"]:
				var n := str((part as Dictionary).get(k, ""))
				if n != "" and not out.has(n):
					out.append(n)
	var rl := str((data().get("ropeway_ride", {}) as Dictionary).get("loop", ""))
	if rl != "" and not out.has(rl):
		out.append(rl)
	return out
