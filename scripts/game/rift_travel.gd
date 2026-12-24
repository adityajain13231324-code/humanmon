extends RefCounted
## RIFT travel: once the Rift Warden is beaten (end of Chapter 2), the Town Map lets you click a place you have
## been to and step through the Rift straight there. Pure rules over the story save; the Town Map draws them and
## OverworldScreen.rift_travel() does the trip.
##
## Each place in data/story/world_map.json names its landing spot in "rift_spawn" (a spawn on that place's map).
## Use it with: const RIFT := preload("res://scripts/game/rift_travel.gd")

const UNLOCK_FLAG := "rift_warden_defeated"
const MAP_PATH := "res://data/maps/%s.json"
const USED_FLAG := "used_rift_travel"
## Maps the Rift never opens from, though their doors lead home: the Creator's Margin (the hidden boss's world).
const NO_RIFT_MAPS := ["the_margin"]

static var _landings: Dictionary = {}   # place id -> landing (map files don't change while the game runs)


## True once the Rift Warden has fallen.
static func unlocked(story: Dictionary) -> bool:
	return Story.has(story, UNLOCK_FLAG)


## Why you can't open the Rift from this map ("" = you can). The Pagoda climb is done in one go, and maps that
## belong to no place on the Town Map (the Creator's Margin, for one) are outside the world the Rift knows.
static func leave_block(map_id: String) -> String:
	if NO_RIFT_MAPS.has(map_id):
		return "The Rift can't find you here."
	if Pagoda.is_inside(map_id):
		return "The Pagoda's paper charms hold the Rift shut. Walk back down first."
	if Journal.region_of(map_id) == "":
		return "The Rift can't find you here."
	return ""


## Why the Rift can't take you to `place_id` from `map_id` ("" = it can). Only places you have been to count
## (Journal.visited: maps you walked onto, rooms count for their town, and old saves fill in from story flags).
static func blocked_reason(story: Dictionary, map_id: String, place_id: String) -> String:
	if not unlocked(story):
		return "Beat the Rift Warden to open the Rift."
	var p := Journal.place(place_id)
	if p.is_empty():
		return "Nowhere to go."
	if p.has("locked") and not Story.has(story, str(p["locked"])):
		return "Somewhere you can't reach yet."
	if p.has("rift_needs") and not Story.has(story, str(p["rift_needs"])):
		return "Light its spirit lantern with GLOW, and the Rift can find it."   # a Mirror Grove floor (Chapter 4)
	if not Journal.visited(story).has(place_id):
		return "Not visited yet. The Rift only opens onto places you've been."
	var leave := leave_block(map_id)
	if leave != "":
		return leave
	if map_id == place_id:
		return "You are already here."
	if landing(place_id).is_empty():
		return "The Rift can't find solid ground there."
	return ""


static func can_go(story: Dictionary, map_id: String, place_id: String) -> bool:
	return blocked_reason(story, map_id, place_id) == ""


## Every place the Rift can take you to right now, in Town Map order.
static func targets(story: Dictionary, map_id: String) -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in Journal.places():
		var id := str(p.get("id", ""))
		if can_go(story, map_id, id):
			out.append(id)
	return out


## Where you land: {"map", "x", "y", "facing"}, or {} if the place's map or spawn is missing.
static func landing(place_id: String) -> Dictionary:
	if not _landings.has(place_id):
		_landings[place_id] = _find_landing(place_id)
	return (_landings[place_id] as Dictionary).duplicate()


static func _find_landing(place_id: String) -> Dictionary:
	var p := Journal.place(place_id)
	if p.is_empty() or not Story.MAPS.has(place_id):
		return {}
	var spawn_name := str(p.get("rift_spawn", "entrance"))
	var m := TownMap.load_file(MAP_PATH % place_id)
	if not m.errors.is_empty() or not m.spawns.has(spawn_name):
		return {}
	var sp: Array = m.spawn(spawn_name)
	var cell := Vector2i(int(sp[0]), int(sp[1]))
	if not m.in_bounds(cell) or m.is_blocked(cell):
		return {}
	return {"map": place_id, "x": cell.x, "y": cell.y, "facing": str(sp[2]) if sp.size() > 2 else "down"}


## Moves the save to the landing spot. Returns false (and changes nothing) if the trip isn't allowed.
static func apply(story: Dictionary, map_id: String, place_id: String) -> bool:
	if not can_go(story, map_id, place_id):
		return false
	var land := landing(place_id)
	story["map"] = str(land["map"])
	Story.note_visit(story, str(land["map"]))
	story["pos"] = [int(land["x"]), int(land["y"])]
	story["facing"] = str(land["facing"])
	Story.set_flag(story, USED_FLAG)
	return true
