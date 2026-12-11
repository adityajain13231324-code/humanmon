class_name ItemDef
extends RefCounted
## One bag item. Read-only after loading. Using an item takes your turn (like Pokemon's BAG).
##   heal          - give back `amount` HP to a Humanmon that can still fight (not above max HP)
##   revive        - bring back a knocked-out Humanmon with `amount` percent of its max HP
##   restore_uses  - refill one move of the Humanmon that is out now, to its full uses
##   cure          - clear a status: `status` is "burn", "stun", "sleep" or "any" (battle only; statuses end with the battle)

const KINDS := ["heal", "revive", "restore_uses", "cure", "tonic"]
const CURES := ["burn", "stun", "sleep", "any"]

var id := ""
var name := ""
var kind := ""
var amount := 0
var stat := ""
var restore_all := false
const STAT_NAMES := {"atk": "Attack", "def": "Defense", "spd": "Speed"}
var status := ""          # cure items: which status it clears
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
	it.status = str(d.get("status", ""))
	it.stat = str(d.get("stat", ""))
	if it.kind == "tonic" and not STAT_NAMES.has(it.stat):
		errors.append("%s tonic stat must be atk, def or spd" % where)
	if d.has("restore_all"):
		if not d["restore_all"] is bool or it.kind != "heal":
			errors.append("%s restore_all needs a boolean on a heal item" % where)
		else:
			it.restore_all = d["restore_all"]
	if not KINDS.has(it.kind):
		errors.append("%s has unknown kind '%s' (use %s)" % [where, it.kind, ", ".join(KINDS)])
	if it.kind == "heal" and it.amount < 1:
		errors.append("%s heals, so it needs an 'amount' of 1 or more" % where)
	if it.kind == "revive" and (it.amount < 1 or it.amount > 100):
		errors.append("%s revives, so its 'amount' must be a percent from 1 to 100" % where)
	if it.kind == "cure" and not CURES.has(it.status):
		errors.append("%s cures, so it needs a 'status' of %s (got '%s')" % [where, ", ".join(CURES), it.status])
	if it.kind != "cure" and it.status != "":
		errors.append("%s has a 'status' but only cure items use one" % where)
	if it.name.length() > 12:
		errors.append("%s name '%s' is longer than 12 letters (keep names short)" % [where, it.name])
	return it
