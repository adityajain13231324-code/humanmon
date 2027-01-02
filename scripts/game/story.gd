class_name Story
extends RefCounted
## Story Mode save data (kept in the save file under "story"). Pure data helpers, no screens.
##
## {
##   "version": 1, "name": "Max", "map": "hopewell_town", "pos": [8, 19], "facing": "down",
##   "hp": {"iron_man": 31},   (HP left after battles; missing = full. The Center and Mom heal.)
##   "pp": {"iron_man": {"repulsor_blast": 3}},   (move uses left; missing = full. Only healing refills them.)
##   "flags": {"intro_done": true, "has_starter": true, ...},
##   "party": ["iron_man"], "humanmons": {"iron_man": {"level": 5, "xp": 0}}, "bag": {"small_potion": 3}
## }
## Story levels are separate from the Test Arena's. Progression's functions work on this dictionary too,
## because it has the same "humanmons" and "flags" keys.

const MAX_NAME := 10
## Move uses (PP) left after battles: story["pp"] = {hero id: {move id: uses left}}. Like HP they carry from
## battle to battle, and only healing the team (the Center, Mom, the Inn, a heal after a loss...) refills them
## (owner, 2026-12-20). A move missing from the list is full.
const PP_KEY := "pp"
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
		"kogane_home_1", "kogane_home_3", "kogane_home_10", "kogane_inn", "kogane_dojo", "kogane_bathhouse", "kogane_shrine_hall",
		"sable_ink_cave", "windline_ridge", "kogane_bamboo_grove", "kogane_gatehouse", "kogane_approach",
		"windline_cable_trail", "skystep_haven", "skysteps",
		"north_rail", "clockspire", "clockspire_clockshop", "clockspire_bakery", "stopped_tower", "stopped_tower_top", "clockspire_old_quarter", "haven_workshop", "haven_lodge",
		"library_atrium", "library_stacks", "library_hidden", "library_observatory",
		"pagoda_floor_1", "pagoda_floor_2", "pagoda_floor_3", "pagoda_floor_4", "pagoda_floor_5", "pagoda_roof",
		"the_margin", "mire_path", "lanternwick", "lanternwick_hall", "lanternwick_inn", "lanternwick_sedge",
		"lanternwick_clinic", "lanternwick_mart", "lanternwick_juniper", "lanternwick_ferry", "lantern_lagoon", "mirror_grove_maze", "mirror_grove_hall", "mirror_grove_pool", "kogane_wheel_cave",
		"scrap_canyon", "ironmouth", "ironmouth_center", "ironmouth_mart", "ironmouth_garage", "ironmouth_office", "dead_foundry", "foundry_crucible", "echo_archive", "echo_stacks", "fading_road", "hollowmere", "the_blank"]
const LARGE_ROUTE_MAPS := ["route1", "route1_fork", "kogane_crossing", "sable_ink_cave", "windline_ridge",
		"kogane_bamboo_grove", "kogane_approach", "windline_cable_trail", "skystep_haven", "skysteps", "north_rail", "clockspire", "stopped_tower", "clockspire_old_quarter", "mire_path", "lanternwick", "lantern_lagoon", "mirror_grove_maze", "mirror_grove_hall", "mirror_grove_pool",
		"scrap_canyon", "ironmouth", "dead_foundry", "foundry_crucible", "echo_archive", "echo_stacks", "fading_road", "hollowmere", "the_blank"]
const FACINGS := ["down", "up", "left", "right"]
## The six Infinity Stones (used to catch wild Humanmons). Professor Hale explains them with the starter.
const ALL_STONES := ["soul", "time", "mind", "space", "power", "reality"]
const MAX_PARTY := 6
const BOX_COUNT := 8
const BOX_SIZE := 30
const BOX_NAME_LIMIT := 10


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
const START_MONEY := 500   # owner, 2026-12-18 (was 300)
const MAX_MONEY := 999999
const MAX_PLAY_SECONDS := 35999999.0


static func money(story: Dictionary) -> int:
	return int(story.get("money", 0))


static func play_time_text(story: Dictionary) -> String:
	var seconds := int(story.get("play_seconds", 0.0))
	return "%d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]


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
	clear_pp(story, [id])
	var caught: Array = story.get_or_add("caught", [])
	if not caught.has(id):
		caught.append(id)
	note_seen(story, id)
	if party.size() < MAX_PARTY:
		party.append(id)
		return "party"
	var pages := box_layout(story)
	var empty := box_address(pages, "")
	pages[empty.x][empty.y] = id
	sync_box(story, pages)
	return "box"


## A legacy or inconsistent layout is rebuilt from the authoritative flat list.
static func box_layout(story: Dictionary) -> Array:
	var flat: Array = story.get("box", [])
	var pages: Variant = story.get("box_slots")
	if pages is Array and pages.size() == BOX_COUNT:
		var ids := []
		var valid := true
		for page in pages:
			if not page is Array or page.size() != BOX_SIZE:
				valid = false
				break
			for id in page:
				if not id is String:
					valid = false
					break
				if id != "":
					ids.append(id)
		if valid and ids == flat:
			return pages
	var rebuilt := []
	for b in BOX_COUNT:
		var page := []
		page.resize(BOX_SIZE)
		page.fill("")
		for i in BOX_SIZE:
			var index := b * BOX_SIZE + i
			if index < flat.size():
				page[i] = flat[index]
		rebuilt.append(page)
	return rebuilt


static func sync_box(story: Dictionary, pages: Array) -> void:
	var flat := []
	for page: Array in pages:
		for id: String in page:
			if id != "":
				flat.append(id)
	story["box_slots"] = pages
	story["box"] = flat


static func box_address(pages: Array, id: String) -> Vector2i:
	for b in pages.size():
		var index: int = pages[b].find(id)
		if index >= 0:
			return Vector2i(b, index)
	return Vector2i(-1, -1)


static func box_name(raw: Variant, index: int) -> String:
	var out := ""
	if raw is String:
		for ch: String in raw.strip_edges():
			var code := ch.unicode_at(0)
			if code >= 32 and code != 127 and code != 0x2028 and code != 0x2029:
				out += ch
			if out.length() == BOX_NAME_LIMIT:
				break
	return out if not out.is_empty() else "BOX %d" % (index + 1)


static func box_names(story: Dictionary) -> Array:
	var raw: Variant = story.get("box_names")
	var names := []
	for i in BOX_COUNT:
		names.append(box_name(raw[i] if raw is Array and i < raw.size() else "", i))
	return names


## An address of (-1, slot) is on the team. Other addresses are (box, slot).
static func box_move(story: Dictionary, source: Vector2i, dest: Vector2i) -> bool:
	if source == dest or not _box_position_valid(source) or not _box_position_valid(dest):
		return false
	var party: Array = story.get_or_add("party", [])
	var pages := box_layout(story)
	var from_team := source.x == -1
	var to_team := dest.x == -1
	var moving: String = str(party[source.y]) if from_team and source.y < party.size() else ("" if from_team else pages[source.x][source.y])
	var displaced: String = str(party[dest.y]) if to_team and dest.y < party.size() else ("" if to_team else pages[dest.x][dest.y])
	if moving.is_empty() or (from_team and not to_team and displaced.is_empty() and party.size() == 1):
		return false
	if from_team and to_team:
		if displaced.is_empty():
			return false
		party[source.y] = displaced
		party[dest.y] = moving
	elif from_team:
		if displaced.is_empty():
			party.remove_at(source.y)
		else:
			party[source.y] = displaced
		pages[dest.x][dest.y] = moving
	elif to_team:
		if displaced.is_empty():
			party.append(moving)
		else:
			party[dest.y] = moving
		pages[source.x][source.y] = displaced
	else:
		pages[source.x][source.y] = displaced
		pages[dest.x][dest.y] = moving
	sync_box(story, pages)
	return true


static func _box_position_valid(p: Vector2i) -> bool:
	return p.y >= 0 and p.x >= -1 and p.x < BOX_COUNT and p.y < (MAX_PARTY if p.x == -1 else BOX_SIZE)


## Existing callers can still swap by id. Deposits pick the first empty slot.
static func box_swap(story: Dictionary, party_id: String, box_id: String) -> bool:
	if party_id == "" and box_id == "":
		return false
	var party: Array = story.get_or_add("party", [])
	var team_slot := party.size() if party_id.is_empty() else party.find(party_id)
	var slot := box_address(box_layout(story), box_id)
	if slot.x < 0:
		return false
	var team := Vector2i(-1, team_slot)
	return box_move(story, slot, team) if party_id.is_empty() else box_move(story, team, slot)


## Heals the team: full HP and every move's uses (PP) back to full.
static func clear_party_hp(story: Dictionary) -> void:
	var hp: Dictionary = story.get("hp", {})
	for id: String in story.get("party", []):
		hp.erase(id)
	if hp.is_empty():
		story.erase("hp")
	clear_pp(story, story.get("party", []))


## A forgotten move loses its spent uses: learned again later, it comes back full.
static func forget_pp(story: Dictionary, id: String, mid: String) -> void:
	var pp: Dictionary = story.get(PP_KEY, {})
	if pp.get(id) is Dictionary:
		(pp[id] as Dictionary).erase(mid)
		if (pp[id] as Dictionary).is_empty():
			pp.erase(id)
	if pp.is_empty():
		story.erase(PP_KEY)


## Refills every move of these heroes (PP_KEY).
static func clear_pp(story: Dictionary, ids: Array) -> void:
	var pp: Dictionary = story.get(PP_KEY, {})
	for id in ids:
		pp.erase(str(id))
	if pp.is_empty():
		story.erase(PP_KEY)


## Remembers the uses left after a battle (only moves that aren't full). fighters = the player's team.
static func keep_pp(story: Dictionary, fighters: Array, content: ContentDB) -> void:
	var pp: Dictionary = story.get(PP_KEY, {})
	for f: Fighter in fighters:
		var spent := {}
		# a move forgotten at a level-up after the battle (a hero keeps four) leaves its spent uses behind
		var known := Progression.moveset_of(story, content, f.def.id) if f.side == 0 and f.def.kind == "humanmon" else []
		var learnable := Progression.learnable_ids(f.def, content, Progression.MAX_LEVEL) if not known.is_empty() else []
		for mid in f.pp:
			if learnable.has(str(mid)) and not known.has(str(mid)):
				continue
			var m := content.get_move(str(mid))
			if m != null and m.pp > 0 and int(f.pp[mid]) < m.pp:
				spent[str(mid)] = maxi(0, int(f.pp[mid]))
		if spent.is_empty():
			pp.erase(f.def.id)
		else:
			pp[f.def.id] = spent
	if pp.is_empty():
		story.erase(PP_KEY)
	else:
		story[PP_KEY] = pp


static func has(story: Dictionary, flag: String) -> bool:
	return bool((story.get("flags", {}) as Dictionary).get(flag, false))


## Keep a compact, unique list of the Humanmons encountered in Story Mode.
## `place` (optional) is where you first saw it; the Humandex shows it as "Seen near ..." until you link it.
static func note_seen(story: Dictionary, id: String, place := "") -> void:
	var seen: Array = story.get_or_add("field_seen", [])
	if not seen.has(id):
		seen.append(id)
	if place != "":
		var where: Dictionary = story.get_or_add("seen_where", {})
		if not where.has(id):
			where[id] = place


## A place name from a save, kept short and plain (letters, numbers, spaces and a little punctuation).
static func clean_place(p: String) -> String:
	var out := ""
	for ch in p.strip_edges().left(32):
		if ch.unicode_at(0) >= 32 and ch != "\\":
			out += ch
	return out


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
const WARDEN_STONES := {"sable_ink_warden_defeated": "reality", "rift_warden_defeated": "space", "clock_warden_defeated": "time", "lantern_warden_defeated": "soul",
		"iron_warden_defeated": "power", "echo_warden_defeated": "mind"}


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


## A caught Humanmon joins the team at its level, with the HP it had left, keeping the moves it fought with
## (`moves`, its four). With six in the team it goes to the PC box instead, like Pokemon (healed, as the box does).
## Returns "party", "box", or "" if it couldn't be added (already yours, or the box is full too).
static func add_caught(story: Dictionary, id: String, level: int, hp: int, moves: Array = []) -> String:
	var party: Array = story.get_or_add("party", [])
	var box: Array = story.get_or_add("box", [])
	if party.has(id) or box.has(id):
		return ""
	var pages: Array = []
	var empty := Vector2i(-1, -1)
	if party.size() >= MAX_PARTY:
		pages = box_layout(story)
		empty = box_address(pages, "")
		if empty.x < 0:
			return ""
	var rec := {"level": clampi(level, 1, Progression.MAX_LEVEL), "xp": 0}
	if not moves.is_empty():
		rec["moves"] = moves.duplicate()
	(story.get_or_add("humanmons", {}) as Dictionary)[id] = rec
	clear_pp(story, [id])
	var caught: Array = story.get_or_add("caught", [])
	if not caught.has(id):
		caught.append(id)
	if empty.x >= 0:
		(story.get_or_add("hp", {}) as Dictionary).erase(id)
		pages[empty.x][empty.y] = id
		sync_box(story, pages)
		return "box"
	party.append(id)
	(story.get_or_add("hp", {}) as Dictionary)[id] = maxi(1, hp)
	return "party"


## Is there an empty PC box slot (a hero caught with a full team goes there)?
static func box_has_room(story: Dictionary) -> bool:
	return box_address(box_layout(story), "").x >= 0


## JSON numbers decode as floats; verify type and clamp before converting to int.
static func bounded_int(value: Variant, fallback: int, minimum: int, maximum: int) -> int:
	if typeof(value) == TYPE_INT:
		return clampi(int(value), minimum, maximum)
	if typeof(value) == TYPE_FLOAT and is_finite(float(value)):
		return int(clampf(float(value), float(minimum), float(maximum)))
	return fallback


static func clean_progress_entry(record: Dictionary) -> Dictionary:
	var out := {
		"level": bounded_int(record.get("level"), 1, 1, Progression.MAX_LEVEL),
		"xp": bounded_int(record.get("xp"), 0, 0, 1000000),
	}
	# The four moves it knows (Progression.MOVE_SLOTS): short move ids only. Whether the hero can know them is
	# checked when they're read (Progression.resolve_moveset); an old save without them gets its default four.
	if typeof(record.get("moves")) == TYPE_ARRAY:
		var moves: Array = []
		for mid in record["moves"]:
			if typeof(mid) == TYPE_STRING and str(mid).length() <= 60 and not moves.has(mid) and moves.size() < Progression.MOVE_SLOTS:
				moves.append(str(mid))
		out["moves"] = moves
	return out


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
				# A save from before the four-move rule has no "moves": the hero fights with its default four
				# (Progression.resolve_moveset) and the rest wait at the Move Reminder. They're written down the first
				# time it levels up or changes a move, so a save and load changes nothing.
				out["humanmons"][id] = clean_progress_entry(d["humanmons"][id])
	if typeof(d.get("party")) == TYPE_ARRAY:
		for id in d["party"]:
			if typeof(id) == TYPE_STRING and out["humanmons"].has(id) and not (out["party"] as Array).has(id) and (out["party"] as Array).size() < MAX_PARTY:
				out["party"].append(id)
	out["money"] = bounded_int(d.get("money"), START_MONEY, 0, MAX_MONEY)
	var elapsed: Variant = d.get("play_seconds", 0)
	if typeof(elapsed) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(elapsed)):
		out["play_seconds"] = clampf(float(elapsed), 0.0, MAX_PLAY_SECONDS)
	if typeof(d.get("box")) == TYPE_ARRAY:
		for id in d["box"]:
			if typeof(id) == TYPE_STRING and out["humanmons"].has(id) and not (out["party"] as Array).has(id) and not (out["box"] as Array).has(id):
				out["box"].append(id)
	out["box_slots"] = d.get("box_slots")
	sync_box(out, box_layout(out).duplicate(true))
	out["box_names"] = box_names(d)
	if typeof(d.get("bag")) == TYPE_DICTIONARY:
		for key in d["bag"]:
			var count := bounded_int(d["bag"][key], 0, 0, 99)
			if content.items.has(key) and count > 0:
				out["bag"][key] = count
	if typeof(d.get("hp")) == TYPE_DICTIONARY:
		var hp := {}
		for id in d["hp"]:
			if (out["party"] as Array).has(id) or (out["box"] as Array).has(id):
				var limit := Progression.hp_at(content.get_character(id).hp, Progression.level_of(out, id))
				var value := bounded_int(d["hp"][id], 0, 1, limit)
				if value > 0:
					hp[id] = value
		if not hp.is_empty():
			out["hp"] = hp
	if typeof(d.get(PP_KEY)) == TYPE_DICTIONARY:
		var pp := {}
		for id in d[PP_KEY]:
			if typeof(d[PP_KEY][id]) != TYPE_DICTIONARY or not ((out["party"] as Array).has(id) or (out["box"] as Array).has(id)):
				continue
			var left := {}
			for mid in d[PP_KEY][id]:
				var m := content.get_move(str(mid)) if content.moves.has(str(mid)) else null
				if m != null and m.pp > 0:
					var value := bounded_int(d[PP_KEY][id][mid], m.pp, 0, m.pp)
					if value < m.pp:
						left[str(mid)] = value
			if not left.is_empty():
				pp[str(id)] = left
		if not pp.is_empty():
			out[PP_KEY] = pp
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
		var where: Dictionary = d.get("seen_where", {}) if typeof(d.get("seen_where")) == TYPE_DICTIONARY else {}
		for id in d["field_seen"]:
			if typeof(id) == TYPE_STRING and content.characters.has(id) and content.get_character(id).kind == "humanmon":
				var place: Variant = where.get(id, "")
				note_seen(out, id, clean_place(str(place)) if typeof(place) == TYPE_STRING else "")
	# The Kogane Dojo's "sparred today" marks (scripts/game/dojo_spar.gd): student id -> which day.
	if typeof(d.get("dojo_spar")) == TYPE_DICTIONARY:
		var spar := {}
		for id in d["dojo_spar"]:
			if typeof(id) == TYPE_STRING and DojoSpar.is_student(id) and typeof(d["dojo_spar"][id]) == TYPE_STRING:
				spar[id] = str(d["dojo_spar"][id]).left(24)
		if not spar.is_empty():
			out["dojo_spar"] = spar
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
	# Fog of war for the map screens (scripts/game/fog.gd): map id -> base64 bits, or "*" when fully uncovered.
	if typeof(d.get("fog")) == TYPE_DICTIONARY:
		var fog := {}
		for id in d["fog"]:
			var v: Variant = d["fog"][id]
			if typeof(id) == TYPE_STRING and str(id).length() <= 40 and typeof(v) == TYPE_STRING and str(v).length() <= 4096 \
					and (str(v) == Fog.ALL or Marshalls.base64_to_raw(str(v)).size() > 0) and fog.size() < 300:
				fog[str(id)] = str(v)
		out["fog"] = fog
	# The last outdoor tile before going into a room: where the world map puts your marker while you're inside.
	if typeof(d.get("last_outdoor")) == TYPE_ARRAY and (d["last_outdoor"] as Array).size() == 3 and typeof(d["last_outdoor"][0]) == TYPE_STRING:
		var lo: Array = d["last_outdoor"]
		out["last_outdoor"] = [str(lo[0]).left(40), bounded_int(lo[1], 0, 0, 999), bounded_int(lo[2], 0, 0, 999)]
	# The Custom Hero's look (title menu -> Custom Hero). Only the player's pictures use it.
	if typeof(d.get("avatar")) == TYPE_DICTIONARY:
		out["avatar"] = AvatarLook.clean(d["avatar"])
	# A Pagoda climb never survives a reload: back outside the door, climb forgotten (scripts/game/pagoda.gd).
	Pagoda.clean(out)
	return out
