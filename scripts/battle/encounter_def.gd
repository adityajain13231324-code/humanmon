class_name EncounterDef
extends RefCounted
## A fight: the enemies come out one at a time, in this order.

var id := ""
var name := ""
var description := ""
var story_only := false
var trainer := ""
var trust := false
## Trust tests only: false means the hero fights on to 0 HP instead of yielding at half HP.
var yields := true
var phases: Array[Dictionary] = []
var bag: Dictionary = {}
var enemy_ids: Array[String] = []
## A double battle: two heroes out on each side at once (when both teams have two who can fight).
var double := false
## The hidden Creator (scripts/battle/creator_mirror.gd): his team is drawn from yours when the battle starts, and
## `enemies` is only who comes out after your copies fall.
var mirror := false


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
	if d.has("double") and not d["double"] is bool:
		errors.append("%s double must be a boolean" % where)
	else:
		e.double = d.get("double", false)
	if d.has("mirror") and not d["mirror"] is bool:
		errors.append("%s mirror must be a boolean" % where)
	else:
		e.mirror = d.get("mirror", false)
	if d.has("trust") and not d["trust"] is bool:
		errors.append("%s trust must be a boolean" % where)
	else:
		e.trust = d.get("trust", false)
	if d.has("yields") and not d["yields"] is bool:
		errors.append("%s yields must be a boolean" % where)
	else:
		e.yields = d.get("yields", true)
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
	var raw_phases: Variant = d.get("phases", [])
	if not raw_phases is Array:
		errors.append("%s phases must be an array" % where)
	else:
		var seen := {}
		for entry in raw_phases:
			var phase := _read_phase(entry, where, errors)
			if not phase.is_empty():
				var key := "%s@%d" % [phase["enemy"], phase["at_hp"]]
				if seen.has(key):
					errors.append("%s repeats phase threshold %d" % [where, phase["at_hp"]])
				else:
					seen[key] = true
					e.phases.append(phase)
	return e


static func _read_phase(entry: Variant, where: String, errors: Array[String]) -> Dictionary:
	if not entry is Dictionary:
		errors.append("%s each phase must be an object" % where)
		return {}
	var hp: Variant = entry.get("at_hp")
	var line: Variant = entry.get("text")
	var effect: Variant = entry.get("effect")
	if typeof(hp) not in [TYPE_INT, TYPE_FLOAT] or hp != int(hp) or hp < 1 or hp >= 100:
		errors.append("%s phase at_hp must be a whole percent from 1 to 99" % where)
		return {}
	if not line is String or line.strip_edges().is_empty():
		errors.append("%s phase needs text" % where)
		return {}
	# Optional: the phase rewrites the boss into another Stone (the Unwritten, CharacterDef.shifts). Such a phase
	# may leave out "effect"; every other phase changes one of the boss's own stats.
	var shift := str(entry.get("shift", ""))
	if entry.has("shift") and not Stones.is_stone(shift):
		errors.append("%s phase shift must be a Stone" % where)
		return {}
	if shift != "" and effect == null:
		return _with_enemy({"at_hp": int(hp), "text": line, "stat": "", "stages": 0, "enemy": "", "shift": shift}, entry, where, errors)
	if not effect is Dictionary or effect.has("status") or effect.get("stat") not in ["atk", "def", "spd"] or effect.get("target") != "self":
		errors.append("%s phase effect must change its own atk, def or spd" % where)
		return {}
	var stages: Variant = effect.get("stages")
	if typeof(stages) not in [TYPE_INT, TYPE_FLOAT] or stages != int(stages) or int(stages) not in [-2, -1, 1, 2]:
		errors.append("%s phase stages must be -2, -1, 1 or 2" % where)
		return {}
	var phase := {"at_hp": int(hp), "text": line, "stat": effect["stat"], "stages": int(stages), "enemy": "", "shift": shift}
	return _with_enemy(phase, entry, where, errors)


static func _with_enemy(phase: Dictionary, entry: Dictionary, where: String, errors: Array[String]) -> Dictionary:
	# Optional: the phase belongs to one enemy of a team (the hidden Creator's two forms each have their own).
	if entry.has("enemy"):
		if not entry["enemy"] is String or str(entry["enemy"]).strip_edges() == "":
			errors.append("%s phase enemy must be an enemy id" % where)
			return {}
		phase["enemy"] = str(entry["enemy"])
	return phase
