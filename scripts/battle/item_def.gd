class_name ItemDef
extends RefCounted
## One bag item. Read-only after loading. Using an item takes your turn (like Pokemon's BAG).
##   heal          - give back `amount` HP to a Humanmon that can still fight (not above max HP)
##   revive        - bring back a knocked-out Humanmon with `amount` percent of its max HP
##   restore_uses  - refill one move of the Humanmon that is out now, to its full uses

const KINDS := ["heal", "revive", "restore_uses"]

var id := ""
var name := ""
var kind := ""
var amount := 0
var description := ""


static func from_dict(d: Dictionary, errors: Array[String], source: String) -> ItemDef:
	var it := ItemDef.new()
	it.id = str(d.get("id", ""))
	var where := "%s: item '%s'" % [source, it.id]
	if it.id == "":
		errors.append("%s: an item is missing its id" % source)
		return null
	for f in ["name", "kind", "description"]:
		if not d.has(f):
			errors.append("%s is missing '%s'" % [where, f])
			return null
	it.name = str(d["name"])
	it.kind = str(d["kind"])
	it.amount = int(d.get("amount", 0))
	it.description = str(d["description"])
	if not KINDS.has(it.kind):
		errors.append("%s has unknown kind '%s' (use %s)" % [where, it.kind, ", ".join(KINDS)])
	if it.kind == "heal" and it.amount < 1:
		errors.append("%s heals, so it needs an 'amount' of 1 or more" % where)
	if it.kind == "revive" and (it.amount < 1 or it.amount > 100):
		errors.append("%s revives, so its 'amount' must be a percent from 1 to 100" % where)
	if it.name.length() > 12:
		errors.append("%s name '%s' is longer than 12 letters (keep names short)" % [where, it.name])
	return it
