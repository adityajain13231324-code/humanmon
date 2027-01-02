class_name StoryText
extends RefCounted
## Story Mode text from data/story/<map>_dialogue.json (people, signs, doors, the intro cutscene).

const DEFAULT_PATH := "res://data/story/hopewell_dialogue.json"

var data: Dictionary = {}
var errors: Array[String] = []


static func load_file(path: String = DEFAULT_PATH) -> StoryText:
	var s := StoryText.new()
	if not FileAccess.file_exists(path):
		s.errors.append("Dialogue file missing: %s" % path)
		return s
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		s.errors.append("Dialogue file is not valid JSON: %s (line %d)" % [path, json.get_error_line()])
		return s
	s.data = json.data
	if path == DEFAULT_PATH:
		for addon in ["route1_dialogue", "route1_destinations_dialogue", "chapter3_dialogue", "chapter4_dialogue", "creator_dialogue",
				"chapter5_dialogue", "chapter6_dialogue", "chapter7_dialogue"]:
			var extra_path := "res://data/story/%s.json" % addon
			if not FileAccess.file_exists(extra_path):
				continue
			var extra := load_file(extra_path)
			s.errors.append_array(extra.errors)
			for key in ["npcs", "signs", "doors", "echoes"]:
				if not s.data.has(key) or typeof(s.data[key]) != TYPE_DICTIONARY:
					s.data[key] = {}
				s.section(key).merge(extra.section(key), false)
	return s


## Replaces {name}, {hero}, {stone} and friends.
static func fill(line: String, vars: Dictionary) -> String:
	var out := line
	for k in vars:
		out = out.replace("{%s}" % k, str(vars[k]))
	return out


static func fill_all(lines: Array, vars: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for l in lines:
		out.append(fill(str(l), vars))
	return out


func section(key: String) -> Dictionary:
	var v: Variant = data.get(key, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}


func lines(key: String) -> Array:
	var v: Variant = data.get(key, [])
	return v if typeof(v) == TYPE_ARRAY else []


func npc_name(npc_id: String) -> String:
	return str((section("npcs").get(npc_id, {}) as Dictionary).get("name", ""))


## The first talk entry whose flags match, or {} if the person has nothing to say.
func pick_talk(npc_id: String, flags: Dictionary) -> Dictionary:
	var person: Dictionary = section("npcs").get(npc_id, {})
	for entry in person.get("talk", []):
		if conditions_met(entry.get("if", []), flags):
			return entry
	return {}


static func conditions_met(conds: Array, flags: Dictionary) -> bool:
	for c in conds:
		var s := str(c)
		if s.begins_with("!"):
			if bool(flags.get(s.substr(1), false)):
				return false
		elif not bool(flags.get(s, false)):
			return false
	return true


## Checks every person, sign and door on a map has text. Returns problems (empty = fine).
func check_map(map: TownMap) -> Array[String]:
	var out: Array[String] = []
	for n in map.npcs:
		var person: Dictionary = section("npcs").get(str(n["id"]), {})
		if person.is_empty() or (person.get("talk", []) as Array).is_empty():
			out.append("Person '%s' has no dialogue." % n["id"])
			continue
		var last: Dictionary = (person["talk"] as Array).back()
		if not (last.get("if", []) as Array).is_empty():
			out.append("Person '%s': the last talk entry should have no 'if' (so they always say something)." % n["id"])
		for e in person["talk"]:
			if (e.get("lines", []) as Array).is_empty():
				out.append("Person '%s' has an empty talk entry." % n["id"])
	for s in map.signs:
		if not section("signs").has(str(s["id"])):
			out.append("Sign '%s' has no text." % s["id"])
	for b in map.buildings:
		if not section("doors").has(str(b["id"])):
			out.append("Building '%s' has no door text." % b["id"])
	return out
