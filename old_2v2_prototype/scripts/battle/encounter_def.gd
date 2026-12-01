class_name EncounterDef
extends RefCounted
## Immutable encounter definition: which enemies appear, in which order.
## The first two enemies start active; the rest wait as enemy reserves and fill empty slots at end of round.

var id: String = ""
var name: String = ""
var description: String = ""
var enemy_ids: Array[String] = []
var category: String = "regular"   # regular | test | boss
var powers: Array[String] = ["mend", "haste"]


static func from_dict(d: Dictionary, errors: Array, source: String) -> EncounterDef:
	var e := EncounterDef.new()
	var where := "%s: encounter '%s'" % [source, str(d.get("id", "?"))]
	for key in ["id", "name", "enemies"]:
		if not d.has(key):
			errors.append("%s is missing required field '%s'" % [where, key])
			return null
	e.id = str(d["id"])
	e.name = str(d["name"])
	e.description = str(d.get("description", ""))
	e.category = str(d.get("category", "regular"))
	var en: Variant = d["enemies"]
	if typeof(en) != TYPE_ARRAY or (en as Array).is_empty():
		errors.append("%s needs a non-empty 'enemies' list" % where)
		return null
	for x in en:
		e.enemy_ids.append(str(x))
	if d.has("powers"):
		e.powers.clear()
		for p in d["powers"]:
			e.powers.append(str(p))
	for p in e.powers:
		if not BattleState.POWERS.has(p):
			errors.append("%s lists unknown Gauntlet Power '%s'" % [where, p])
	return e
