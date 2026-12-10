class_name EncounterDef
extends RefCounted
## A fight: the enemies come out one at a time, in this order.

var id := ""
var name := ""
var description := ""
var story_only := false
var trainer := ""
var bag: Dictionary = {}
var enemy_ids: Array[String] = []


static func from_dict(d: Dictionary, errors: Array[String], source: String) -> EncounterDef:
	var e := EncounterDef.new()
	e.id = str(d.get("id", ""))
	var where := "%s: encounter '%s'" % [source, e.id]
	if e.id == "":
		errors.append("%s: an encounter is missing its id" % source)
		return null
	for f in ["name", "enemies"]:
		if not d.has(f):
			errors.append("%s is missing '%s'" % [where, f])
			return null
	e.name = str(d["name"])
	e.description = str(d.get("description", ""))
	e.story_only = bool(d.get("story_only", false))
	if d.has("trainer"):
		if not d["trainer"] is String or d["trainer"].strip_edges().is_empty():
			errors.append("%s trainer must be a non-empty display name" % where)
		else:
			e.trainer = d["trainer"].strip_edges()
	var raw_bag: Variant = d.get("bag", {})
	if not raw_bag is Dictionary:
		errors.append("%s bag must be an item-to-count object" % where)
	else:
		for id in raw_bag:
			var n: Variant = raw_bag[id]
			if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n != int(n) or n < 1 or n > 99:
				errors.append("%s bag count for '%s' must be a whole number from 1 to 99" % [where, id])
			else:
				e.bag[str(id)] = int(n)
	for x in d["enemies"]:
		e.enemy_ids.append(str(x))
	if e.enemy_ids.is_empty() or e.enemy_ids.size() > 6:
		errors.append("%s must have 1-6 enemies" % where)
	return e
