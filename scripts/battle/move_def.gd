class_name MoveDef
extends RefCounted
## One attack. Read-only after loading.
## pp = how many times it can be used per battle (0 only for the built-in Wild Swing, which never runs out).

const WILD_SWING := "wild_swing"

var id := ""
var name := ""
var full_name := ""
var turn_trait := ""
var stone := ""
var power := 0
var accuracy := 100
var status := ""
var chance := 0
var pp := 0
var description := ""


static func from_dict(d: Dictionary, errors: Array[String], source: String) -> MoveDef:
	var m := MoveDef.new()
	m.id = str(d.get("id", ""))
	var where := "%s: move '%s'" % [source, m.id]
	if m.id == "":
		errors.append("%s: a move is missing its id" % source)
		return null
	for f in ["name", "stone", "power", "pp", "description"]:
		if not d.has(f):
			errors.append("%s is missing '%s'" % [where, f])
			return null
	m.name = str(d["name"])
	m.full_name = str(d.get("full_name", m.name))
	m.turn_trait = str(d.get("turn_trait", ""))
	if m.turn_trait not in ["", "brace", "counter"]:
		errors.append("%s has an unknown turn_trait" % where)
	m.stone = str(d["stone"])
	m.accuracy = _percent(d.get("accuracy", 100), where + " accuracy", errors)
	if d.has("effect"):
		var effect: Variant = d["effect"]
		if effect is Dictionary and effect.get("status") in ["burn", "stun"]:
			m.status = effect["status"]
			m.chance = _percent(effect.get("chance"), where + " effect chance", errors)
		else:
			errors.append(where + " has an unknown status effect")
	m.power = int(d["power"])
	m.pp = int(d["pp"])
	m.description = str(d["description"])
	if not Stones.is_move_stone(m.stone):
		errors.append("%s has unknown stone '%s'" % [where, m.stone])
	if m.power < 1 or m.power > 200:
		errors.append("%s power must be 1-200 (got %d)" % [where, m.power])
	if m.id == WILD_SWING:
		if m.pp != 0:
			errors.append("%s must have pp 0 (it never runs out)" % where)
	elif m.pp < 1 or m.pp > 40:
		errors.append("%s pp must be 1-40 (got %d)" % [where, m.pp])
	if m.name.length() > 12:
		errors.append("%s name '%s' is longer than 12 letters (keep names short)" % [where, m.name])
	return m


static func _percent(value: Variant, label: String, errors: Array[String]) -> int:
	if typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 1 and value <= 100 and value == int(value):
		return int(value)
	errors.append(label + " must be an integer from 1 to 100")
	return 100
