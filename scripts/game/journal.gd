class_name Journal
extends RefCounted
## The Journal's rules (data/story/journal.json): which story step is next, which side quests are open,
## and which areas count as visited. Pure functions over the story save; the screen only draws them.

const PATH := "res://data/story/journal.json"
const WORLD_PATH := "res://data/story/world_map.json"
const MAP_PATH := "res://data/maps/%s.json"

static var _data: Dictionary = {}
static var _world: Dictionary = {}
static var _regions: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = _load(PATH)
	return _data


static func world() -> Dictionary:
	if _world.is_empty():
		_world = _load(WORLD_PATH)
	return _world


static func _load(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}


## The areas shown on the Town Map, in file order.
static func places() -> Array:
	return world().get("places", [])


static func place(id: String) -> Dictionary:
	for p: Dictionary in places():
		if str(p.get("id", "")) == id:
			return p
	return {}


## The outdoor area a map belongs to: a room maps to the town or route its door opens onto.
static func region_of(map_id: String) -> String:
	if not place(map_id).is_empty():
		return map_id
	if _regions.has(map_id):
		return str(_regions[map_id])
	var found := ""
	var queue: Array[String] = [map_id]
	var seen := {map_id: true}
	while not queue.is_empty() and found == "":
		var current: String = queue.pop_front()
		var d := _load(MAP_PATH % current)
		for w: Dictionary in d.get("warps", []):
			var to := str(w.get("to", ""))
			if not place(to).is_empty():
				found = to
				break
			if to != "" and not seen.has(to):
				seen[to] = true
				queue.append(to)
	_regions[map_id] = found
	return found


## Areas the player has been to. Saves from before the Town Map are filled in from story flags.
static func visited(story: Dictionary) -> Array:
	var out: Array = []
	var add := func(id: String) -> void:
		var region := region_of(id)
		if region != "" and not out.has(region):
			out.append(region)
	if Story.has(story, "intro_done") or Story.has(story, "has_starter"):
		add.call("hopewell_town")
	for id in story.get("visited", []):
		add.call(str(id))
	add.call(str(story.get("map", "")))
	var inferred := {
		"route1_spar_complete": ["route1", "route1_fork"],
		"route1_mara_won": ["route1"], "route1_kenji_won": ["route1"],
		"spider_man_trusted": ["route1", "route1_fork", "kogane_crossing"],
		"kogane_kaito_won": ["route1", "route1_fork", "kogane_crossing"],
		"sable_ink_warden_defeated": ["route1", "route1_fork", "sable_ink_cave"],
		"kratos_joined": ["route1"],
		"comet_hollow_seen": ["comet_hollow"],
	}
	for flag in inferred:
		if Story.has(story, flag):
			for id in inferred[flag]:
				add.call(str(id))
	return out


## One condition: "flag", "!flag", "a|b", "visited:<map>" or "awake:<n>".
static func check(story: Dictionary, cond: String) -> bool:
	cond = cond.strip_edges()
	if cond == "":
		return true
	if cond.contains("|"):
		for part in cond.split("|"):
			if check(story, part):
				return true
		return false
	if cond.begins_with("!"):
		return not check(story, cond.substr(1))
	if cond.begins_with("visited:"):
		return visited(story).has(region_of(cond.trim_prefix("visited:")))
	if cond.begins_with("awake:"):
		return Story.awake_stones(story).size() >= int(cond.trim_prefix("awake:"))
	return Story.has(story, cond)


static func all_true(story: Dictionary, conds: Variant) -> bool:
	if not conds is Array:
		return true
	for c in conds:
		if not check(story, str(c)):
			return false
	return true


## The chapter being played: the first one with a visible step that isn't done yet.
static func chapter(story: Dictionary) -> Dictionary:
	var chapters: Array = data().get("chapters", [])
	for ch: Dictionary in chapters:
		for step: Dictionary in ch.get("steps", []):
			if bool(step.get("end", false)) or not all_true(story, step.get("done", [])):
				return ch
	return chapters.back() if not chapters.is_empty() else {}


## The chapter's steps with a state each: "done", "current" or "later" (not shown, so nothing is spoiled).
static func steps(story: Dictionary) -> Array:
	var out: Array = []
	var current_found := false
	for step: Dictionary in chapter(story).get("steps", []):
		var done := not bool(step.get("end", false)) and all_true(story, step.get("done", []))
		var state := "done" if done else "later"
		if not done and not current_found and all_true(story, step.get("show", [])):
			state = "current"
			current_found = true
		var entry := step.duplicate()
		entry["state"] = state
		out.append(entry)
	return out


## The one line the player should do next: {"goal", "where", "end"}.
static func next_step(story: Dictionary) -> Dictionary:
	for step: Dictionary in steps(story):
		if step["state"] == "current":
			return step
	return {}


## Side quests that have started: {"title", "goal", "where", "done", "progress", "total", "reward"}.
static func side_quests(story: Dictionary) -> Array:
	var out: Array = []
	for q: Dictionary in data().get("side_quests", []):
		if not all_true(story, q.get("show", [])):
			continue
		var quest_steps: Array = q.get("steps", [])
		var finished := 0
		var goal := ""
		var where := ""
		for step: Dictionary in quest_steps:
			if all_true(story, step.get("done", [])):
				finished += 1
			elif goal == "":
				goal = str(step.get("goal", ""))
				where = str(step.get("where", ""))
		out.append({"id": str(q.get("id", "")), "title": str(q.get("title", "")), "goal": goal, "where": where,
			"done": finished == quest_steps.size(), "progress": finished, "total": quest_steps.size(),
			"reward": str(q.get("reward", ""))})
	return out


## Fills {name} and {hero} (your first partner).
static func fill(line: String, story: Dictionary, content: ContentDB) -> String:
	var hero := "your partner"
	var starter := str(story.get("starter", ""))
	if starter == "":
		for id in story.get("party", []):
			if Story.STARTERS.has(id):
				starter = str(id)
				break
	if starter != "" and content != null and content.get_character(starter) != null:
		hero = content.get_character(starter).name
	return line.replace("{name}", str(story.get("name", ""))).replace("{hero}", hero)
