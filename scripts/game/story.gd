class_name Story
extends RefCounted
## Story Mode save data (kept in the save file under "story"). Pure data helpers, no screens.
##
## {
##   "version": 1, "name": "Max", "map": "hopewell_town", "pos": [8, 19], "facing": "down",
##   "hp": {"iron_man": 31},   (HP left after battles; missing = full. The Center and Mom heal.)
##   "flags": {"intro_done": true, "has_starter": true, ...},
##   "party": ["iron_man"], "humanmons": {"iron_man": {"level": 5, "xp": 0}}, "bag": {"small_potion": 3}
## }
## Story levels are separate from the Test Arena's. Progression's functions work on this dictionary too,
## because it has the same "humanmons" and "flags" keys.

const MAX_NAME := 10
const DEFAULT_NAME := "Max"
const STARTERS := ["iron_man", "captain_america", "thor"]
const STARTER_LEVEL := 5
const STARTER_BAG := {"small_potion": 3}
const HOME := [8, 19]
const TOWN := "hopewell_town"
## Every map Story Mode can be on (data/maps/<id>.json). A save naming anything else goes back to town.
const MAPS := ["hopewell_town", "house_1f", "lab", "center", "mart",
		"bedroom", "neighbor_house", "cafe", "comics", "library", "school", "town_hall"]
const FACINGS := ["down", "up", "left", "right"]
## The six Infinity Stones (used to catch wild Humanmons). Professor Hale explains them with the starter.
const ALL_STONES := ["soul", "time", "mind", "space", "power", "reality"]
const MAX_PARTY := 6


static func clean_name(n: String) -> String:
	var out := ""
	for ch in n.strip_edges():
		if out.length() >= MAX_NAME:
			break
		if ch.unicode_at(0) >= 32:
			out += ch
	return out if out != "" else DEFAULT_NAME


static func new_story(player_name: String) -> Dictionary:
	return {
		"version": 1, "name": clean_name(player_name), "map": "hopewell_town",
		"pos": HOME.duplicate(), "facing": "down", "flags": {}, "party": [], "humanmons": {}, "bag": {},
	}


static func has(story: Dictionary, flag: String) -> bool:
	return bool((story.get("flags", {}) as Dictionary).get(flag, false))


static func set_flag(story: Dictionary, flag: String, on := true) -> void:
	var f: Dictionary = story.get_or_add("flags", {})
	if on:
		f[flag] = true
	else:
		f.erase(flag)


## Gives the starter: joins the team at level 5 with a few potions.
static func give_starter(story: Dictionary, id: String) -> void:
	story["party"] = [id]
	(story.get_or_add("humanmons", {}) as Dictionary)[id] = {"level": STARTER_LEVEL, "xp": 0}
	var bag: Dictionary = story.get_or_add("bag", {})
	for k in STARTER_BAG:
		bag[k] = int(bag.get(k, 0)) + int(STARTER_BAG[k])
	set_flag(story, "has_starter")
	set_flag(story, "stones")
	story["starter"] = id


## The Infinity Stones the player carries: all six once they have a partner (the "stones" flag).
static func stones(story: Dictionary) -> Array:
	return ALL_STONES.duplicate() if has(story, "stones") else []


## A caught Humanmon joins the team at its level, with the HP it had left. Returns false if the team is full.
static func add_caught(story: Dictionary, id: String, level: int, hp: int) -> bool:
	var party: Array = story.get_or_add("party", [])
	if party.has(id) or party.size() >= MAX_PARTY:
		return false
	party.append(id)
	(story.get_or_add("humanmons", {}) as Dictionary)[id] = {"level": clampi(level, 1, Progression.MAX_LEVEL), "xp": 0}
	(story.get_or_add("hp", {}) as Dictionary)[id] = maxi(1, hp)
	var caught: Array = story.get_or_add("caught", [])
	if not caught.has(id):
		caught.append(id)
	return true


## Makes loaded story data safe: known Humanmons only, levels 1-50, sane position and facing.
## Returns {} if there is no usable story.
static func clean(data: Variant, content: ContentDB) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = data
	var out := new_story(str(d.get("name", DEFAULT_NAME)))
	var pos: Variant = d.get("pos")
	if MAPS.has(str(d.get("map", TOWN))):
		out["map"] = str(d.get("map", TOWN))
	else:
		pos = null   # unknown map: start again in front of home
	if typeof(pos) == TYPE_ARRAY and (pos as Array).size() == 2:
		out["pos"] = [clampi(int(pos[0]), 0, 999), clampi(int(pos[1]), 0, 999)]
	if FACINGS.has(str(d.get("facing", ""))):
		out["facing"] = str(d["facing"])
	if typeof(d.get("flags")) == TYPE_DICTIONARY:
		for k in d["flags"]:
			if bool(d["flags"][k]):
				out["flags"][str(k)] = true
	if typeof(d.get("humanmons")) == TYPE_DICTIONARY:
		for id in d["humanmons"]:
			if content.characters.has(str(id)) and (content.characters[str(id)] as CharacterDef).kind == "humanmon" and typeof(d["humanmons"][id]) == TYPE_DICTIONARY:
				var rec: Dictionary = d["humanmons"][id]
				out["humanmons"][str(id)] = {
					"level": clampi(int(rec.get("level", 1)), 1, Progression.MAX_LEVEL),
					"xp": maxi(0, int(rec.get("xp", 0))),
				}
	if typeof(d.get("party")) == TYPE_ARRAY:
		for id in d["party"]:
			if out["humanmons"].has(str(id)) and not (out["party"] as Array).has(str(id)) and (out["party"] as Array).size() < 6:
				out["party"].append(str(id))
	if typeof(d.get("bag")) == TYPE_DICTIONARY:
		for k in d["bag"]:
			if content.items.has(str(k)) and int(d["bag"][k]) > 0:
				out["bag"][str(k)] = mini(int(d["bag"][k]), 99)
	if typeof(d.get("hp")) == TYPE_DICTIONARY:
		var hp := {}
		for id in d["hp"]:
			if (out["party"] as Array).has(str(id)):
				hp[str(id)] = maxi(1, int(d["hp"][id]))
		if not hp.is_empty():
			out["hp"] = hp
	if STARTERS.has(str(d.get("starter", ""))):
		out["starter"] = str(d["starter"])
	if typeof(d.get("caught")) == TYPE_ARRAY:
		var caught: Array = []
		for id in d["caught"]:
			if content.characters.has(str(id)) and not caught.has(str(id)):
				caught.append(str(id))
		out["caught"] = caught
	# saves from before the Infinity Stones: a player with a partner already has them
	if has(out, "has_starter"):
		set_flag(out, "stones")
	# a starter flag without a team (hand-edited save) is undone, so the story can be replayed
	if has(out, "has_starter") and (out["party"] as Array).is_empty():
		set_flag(out, "has_starter", false)
	return out
