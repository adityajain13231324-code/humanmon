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
var priority := 0
var heal := 0
var accuracy := 100
var status := ""
var chance := 0
var stat := ""
var stages := 0
var effect_target := ""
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
		if not effect is Dictionary:
			errors.append(where + " effect must be an object")
		elif effect.has("stat"):
			if effect.has("status") or effect.get("stat") not in ["atk", "def", "spd"]:
				errors.append(where + " needs exactly one effect with stat atk, def or spd")
			var n: Variant = effect.get("stages")
			if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n != int(n) or int(n) not in [-2, -1, 1, 2]:
				errors.append(where + " stat stages must be -2, -1, 1 or 2")
			else:
				m.stages = int(n)
			if effect.get("target") not in ["self", "foe"]:
				errors.append(where + " stat effect target must be self or foe")
			m.stat = str(effect.get("stat"))
			m.effect_target = str(effect.get("target"))
			m.chance = _percent(effect.get("chance"), where + " effect chance", errors)
		elif effect.get("status") in ["burn", "stun", "sleep"]:
			m.status = effect["status"]
			m.chance = _percent(effect.get("chance"), where + " effect chance", errors)
		else:
			errors.append(where + " has an unknown status effect")
	m.power = int(d["power"])
	m.priority = _integer(d.get("priority", 0), -1, 2, where + " priority", errors)
	if d.has("heal"):
		m.heal = _integer(d["heal"], 1, 50, where + " heal", errors)
		if d["power"] != 0:
			errors.append(where + " must have power 0 when it heals")
		if d.has("effect"):
			errors.append(where + " cannot combine healing with an attack effect")
	m.pp = int(d["pp"])
	m.description = str(d["description"])
	if not Stones.is_move_stone(m.stone):
		errors.append("%s has unknown stone '%s'" % [where, m.stone])
	if m.heal == 0 and (m.power < 1 or m.power > 200):
		errors.append("%s power must be 1-200 (got %d)" % [where, m.power])
	if m.id == WILD_SWING:
		if m.pp != 0:
			errors.append("%s must have pp 0 (it never runs out)" % where)
	elif m.pp < 1 or m.pp > 40:
		errors.append("%s pp must be 1-40 (got %d)" % [where, m.pp])
	if m.name.length() > 12:
		errors.append("%s name '%s' is longer than 12 letters (keep names short)" % [where, m.name])
	return m


static func _integer(value: Variant, minimum: int, maximum: int, label: String, errors: Array[String]) -> int:
	if typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= minimum and value <= maximum and value == int(value):
		return int(value)
	errors.append("%s must be an integer from %d to %d" % [label, minimum, maximum])
	return 0


static func _percent(value: Variant, label: String, errors: Array[String]) -> int:
	if typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 1 and value <= 100 and value == int(value):
		return int(value)
	errors.append(label + " must be an integer from 1 to 100")
	return 100
