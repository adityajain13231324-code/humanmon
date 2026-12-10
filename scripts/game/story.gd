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
const COMET_HOLLOW := "comet_hollow"
## Every map Story Mode can be on (data/maps/<id>.json). A save naming anything else goes back to town.
const MAPS := ["hopewell_town", "house_1f", "lab", "center", "mart",
		"bedroom", "neighbor_house", "cafe", "comics", "library", "school", "town_hall", COMET_HOLLOW,
		"route1", "route1_fork", "kogane_crossing", "kogane_clinic", "kogane_tea_stall", "kogane_mart",
		"sable_ink_cave", "windline_ridge"]
const LARGE_ROUTE_MAPS := ["route1", "route1_fork", "kogane_crossing", "sable_ink_cave", "windline_ridge"]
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
		"money": START_MONEY, "box": [],
	}


## Money (shown as G, "gold"): earned from trainer wins, spent and earned back at the Marts.
const START_MONEY := 300
const MAX_MONEY := 999999


static func money(story: Dictionary) -> int:
	return int(story.get("money", 0))


static func money_text(amount: int) -> String:
	return "G%d" % amount


static func add_money(story: Dictionary, amount: int) -> void:
	story["money"] = clampi(money(story) + amount, 0, MAX_MONEY)


## Spends money if there is enough. Returns false (and changes nothing) otherwise.
static func spend(story: Dictionary, amount: int) -> bool:
	if amount < 0 or money(story) < amount:
		return false
	story["money"] = money(story) - amount
	return true


## A hero who joins after a battle (Spider-Man, Kratos): into the team, or the Center PC box when the team is full.
## Returns "party", "box", or "" if they were already with you.
static func recruit(story: Dictionary, id: String, level: int) -> String:
	var party: Array = story.get_or_add("party", [])
	var box: Array = story.get_or_add("box", [])
	if party.has(id) or box.has(id):
		return ""
	(story.get_or_add("humanmons", {}) as Dictionary)[id] = {"level": clampi(level, 1, Progression.MAX_LEVEL), "xp": 0}
	(story.get_or_add("hp", {}) as Dictionary).erase(id)
	var caught: Array = story.get_or_add("caught", [])
	if not caught.has(id):
		caught.append(id)
	note_seen(story, id)
	if party.size() < MAX_PARTY:
		party.append(id)
		return "party"
	box.append(id)
	return "box"


## Swaps a team member with a Humanmon in the PC box (or deposits/withdraws when one side is empty).
static func box_swap(story: Dictionary, party_id: String, box_id: String) -> bool:
	var party: Array = story.get_or_add("party", [])
	var box: Array = story.get_or_add("box", [])
	if party_id != "" and not party.has(party_id):
		return false
	if box_id != "" and not box.has(box_id):
		return false
	if party_id != "" and box_id == "" and party.size() <= 1:
		return false          # always keep one partner
	if party_id == "" and box_id != "" and party.size() >= MAX_PARTY:
		return false
	if party_id != "":
		var i := party.find(party_id)
		if box_id != "":
			party[i] = box_id
		else:
			party.remove_at(i)
		box.erase(box_id)
		box.append(party_id)
		(story.get_or_add("hp", {}) as Dictionary).erase(party_id)
	else:
		box.erase(box_id)
		party.append(box_id)
	return true


static func has(story: Dictionary, flag: String) -> bool:
	return bool((story.get("flags", {}) as Dictionary).get(flag, false))


## Keep a compact, unique list of the Humanmons encountered in Story Mode.
static func note_seen(story: Dictionary, id: String) -> void:
	var seen: Array = story.get_or_add("field_seen", [])
	if not seen.has(id):
		seen.append(id)


## Remembers that the player has been on this map (the Town Map and Journal use it).
static func note_visit(story: Dictionary, map_id: String) -> void:
	if not MAPS.has(map_id):
		return
	var seen: Array = story.get_or_add("visited", [])
	if not seen.has(map_id):
		seen.append(map_id)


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


## Stones start dim. Beating a Warden awakens one (docs/CHAPTER1_SIX_STONES.md). Victory flag -> Stone.
const WARDEN_STONES := {"sable_ink_warden_defeated": "reality"}


static func stone_awake(story: Dictionary, stone: String) -> bool:
	return has(story, "stone_awake_" + stone)


## The awakened Stones, in gauntlet order.
static func awake_stones(story: Dictionary) -> Array:
	return ALL_STONES.filter(func(s): return stone_awake(story, s))


## Wakes a Stone. Returns false if it was already awake (or is not a Stone).
static func awaken_stone(story: Dictionary, stone: String) -> bool:
	if not ALL_STONES.has(stone) or stone_awake(story, stone):
		return false
	set_flag(story, "stone_awake_" + stone)
	set_flag(story, "stone_awake_any")
	return true


## After a victory flag is set: the Stone its Warden guards, if it just woke ("" otherwise).
static func awaken_for_flag(story: Dictionary, flag: String) -> String:
	var stone := str(WARDEN_STONES.get(flag, ""))
	return stone if stone != "" and awaken_stone(story, stone) else ""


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


## JSON numbers decode as floats; verify type and clamp before converting to int.
static func bounded_int(value: Variant, fallback: int, minimum: int, maximum: int) -> int:
	if typeof(value) == TYPE_INT:
		return clampi(int(value), minimum, maximum)
	if typeof(value) == TYPE_FLOAT and is_finite(float(value)):
		return int(clampf(float(value), float(minimum), float(maximum)))
	return fallback


static func clean_progress_entry(record: Dictionary) -> Dictionary:
	return {
		"level": bounded_int(record.get("level"), 1, 1, Progression.MAX_LEVEL),
		"xp": bounded_int(record.get("xp"), 0, 0, 1000000),
	}


## Makes loaded story data safe: known Humanmons only, levels 1-50, sane position and facing.
## Returns {} if there is no usable story.
static func clean(data: Variant, content: ContentDB) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = data
	var name_value: Variant = d.get("name")
	var out := new_story(name_value if typeof(name_value) == TYPE_STRING else DEFAULT_NAME)
	var pos: Variant = d.get("pos")
	var map_id: Variant = d.get("map", TOWN)
	if typeof(map_id) == TYPE_STRING and MAPS.has(map_id):
		out["map"] = map_id
	else:
		pos = null # unknown map: start again in front of home
	if typeof(pos) == TYPE_ARRAY and (pos as Array).size() == 2:
		out["pos"] = [bounded_int(pos[0], HOME[0], 0, 999), bounded_int(pos[1], HOME[1], 0, 999)]
	var facing: Variant = d.get("facing")
	if typeof(facing) == TYPE_STRING and FACINGS.has(facing):
		out["facing"] = facing
	# The field clock drives lighting, ambience and deterministic weather. Keep
	# fractional minutes, but do not accept a string or unbounded clock/day.
	var clock_value: Variant = d.get("clock")
	if typeof(clock_value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(clock_value)):
		out["clock"] = clampf(float(clock_value), 0.0, 1439.99)
	var day_value := bounded_int(d.get("day"), 0, 1, 2147483647)
	if day_value > 0:
		out["day"] = day_value
	if typeof(d.get("flags")) == TYPE_DICTIONARY:
		for key in d["flags"]:
			if typeof(d["flags"][key]) == TYPE_BOOL and d["flags"][key]:
				out["flags"][str(key)] = true
	if typeof(d.get("humanmons")) == TYPE_DICTIONARY:
		for id in d["humanmons"]:
			if content.characters.has(id) and (content.characters[id] as CharacterDef).kind == "humanmon" and typeof(d["humanmons"][id]) == TYPE_DICTIONARY:
				out["humanmons"][id] = clean_progress_entry(d["humanmons"][id])
	if typeof(d.get("party")) == TYPE_ARRAY:
		for id in d["party"]:
			if typeof(id) == TYPE_STRING and out["humanmons"].has(id) and not (out["party"] as Array).has(id) and (out["party"] as Array).size() < MAX_PARTY:
				out["party"].append(id)
	out["money"] = bounded_int(d.get("money"), START_MONEY, 0, MAX_MONEY)
	if typeof(d.get("box")) == TYPE_ARRAY:
		for id in d["box"]:
			if typeof(id) == TYPE_STRING and out["humanmons"].has(id) and not (out["party"] as Array).has(id) and not (out["box"] as Array).has(id):
				out["box"].append(id)
	if typeof(d.get("bag")) == TYPE_DICTIONARY:
		for key in d["bag"]:
			var count := bounded_int(d["bag"][key], 0, 0, 99)
			if content.items.has(key) and count > 0:
				out["bag"][key] = count
	if typeof(d.get("hp")) == TYPE_DICTIONARY:
		var hp := {}
		for id in d["hp"]:
			if (out["party"] as Array).has(id):
				var limit := Progression.hp_at(content.get_character(id).hp, Progression.level_of(out, id))
				var value := bounded_int(d["hp"][id], 0, 1, limit)
				if value > 0:
					hp[id] = value
		if not hp.is_empty():
			out["hp"] = hp
	var starter: Variant = d.get("starter")
	if typeof(starter) == TYPE_STRING and STARTERS.has(starter):
		out["starter"] = starter
	if typeof(d.get("caught")) == TYPE_ARRAY:
		var caught: Array = []
		for id in d["caught"]:
			if typeof(id) == TYPE_STRING and content.characters.has(id) and not caught.has(id):
				caught.append(id)
		out["caught"] = caught
	if typeof(d.get("visited")) == TYPE_ARRAY:
		for map_visited in d["visited"]:
			if typeof(map_visited) == TYPE_STRING:
				note_visit(out, map_visited)
	if typeof(d.get("field_seen")) == TYPE_ARRAY:
		for id in d["field_seen"]:
			if typeof(id) == TYPE_STRING and content.characters.has(id) and content.get_character(id).kind == "humanmon":
				note_seen(out, id)
	# Saves from before Stones could awaken: a Warden already beaten has woken its Stone.
	for warden_flag in WARDEN_STONES:
		if has(out, warden_flag):
			awaken_stone(out, str(WARDEN_STONES[warden_flag]))
	# Saves from before Infinity Stones: a player with a partner already has them.
	if has(out, "has_starter"):
		if (out["party"] as Array).is_empty():
			set_flag(out, "has_starter", false)
		else:
			set_flag(out, "stones")
	return out
