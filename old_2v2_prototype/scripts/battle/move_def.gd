class_name MoveDef
extends RefCounted
## Immutable move definition loaded from data/moves/*.json.

const TARGETS := ["enemy", "all_enemies", "self", "ally", "self_or_ally"]
## The only effect types the engine understands. Anything else is a content error.
const EFFECT_TYPES := ["status", "status_next_round", "shield", "energy", "stagger", "quicken_ally"]

var id: String = ""
var name: String = ""
var affinity: String = ""        # a Stone id, or "neutral" (Strike)
var cost: int = 0
var power: int = 0               # 0 = non-damaging (status) move
var target: String = "enemy"
var quick: bool = false
var cooldown: int = 0            # boss pattern only
var charged: bool = false        # boss: one-round warning, then the hit
var effects: Array = []          # Array of Dictionary
var description: String = ""


func is_damaging() -> bool:
	return power > 0


func is_spread() -> bool:
	return target == "all_enemies"


func is_single_target_attack() -> bool:
	return target == "enemy" and power > 0


func targets_allies() -> bool:
	return target == "ally" or target == "self_or_ally" or target == "self"


static func from_dict(d: Dictionary, errors: Array, source: String) -> MoveDef:
	var m := MoveDef.new()
	var where := "%s: move '%s'" % [source, str(d.get("id", "?"))]
	for key in ["id", "name", "affinity", "cost", "power", "target"]:
		if not d.has(key):
			errors.append("%s is missing required field '%s'" % [where, key])
			return null
	m.id = str(d["id"])
	m.name = str(d["name"])
	m.affinity = str(d["affinity"])
	m.cost = int(d["cost"])
	m.power = int(d["power"])
	m.target = str(d["target"])
	m.quick = bool(d.get("quick", false))
	m.cooldown = int(d.get("cooldown", 0))
	m.charged = bool(d.get("charged", false))
	m.description = str(d.get("description", ""))
	var fx: Variant = d.get("effects", [])
	if typeof(fx) != TYPE_ARRAY:
		errors.append("%s: 'effects' must be a list" % where)
		return null
	m.effects = (fx as Array).duplicate(true)
	if not Stones.is_move_affinity(m.affinity):
		errors.append("%s has unknown affinity '%s' (use a Stone or 'neutral')" % [where, m.affinity])
	if m.cost < 0 or m.cost > 5:
		errors.append("%s cost %d is outside 0-5" % [where, m.cost])
	if m.power < 0:
		errors.append("%s power must be >= 0" % where)
	if not TARGETS.has(m.target):
		errors.append("%s has unknown target '%s' (allowed: %s)" % [where, m.target, ", ".join(TARGETS)])
	if m.power > 0 and m.targets_allies():
		errors.append("%s is damaging but targets allies" % where)
	if m.affinity == Stones.NEUTRAL and m.id != "strike":
		errors.append("%s: only Strike may be tagged neutral in this prototype" % where)
	for e in m.effects:
		if typeof(e) != TYPE_DICTIONARY or not (e as Dictionary).has("type"):
			errors.append("%s has an effect without a 'type'" % where)
			continue
		var t := str(e["type"])
		if not EFFECT_TYPES.has(t):
			errors.append("%s has unsupported effect type '%s'" % [where, t])
			continue
		if t == "status" or t == "status_next_round":
			var s := str(e.get("status", ""))
			if not BattleState.STATUSES.has(s) or s == "shield" or s == "stagger":
				errors.append("%s effect uses unknown/unsupported status '%s'" % [where, s])
			if int(e.get("rounds", 0)) <= 0:
				errors.append("%s effect '%s' needs rounds > 0" % [where, s])
		if t == "shield" and int(e.get("amount", 0)) <= 0:
			errors.append("%s shield effect needs amount > 0" % where)
		if t == "energy" and int(e.get("amount", 0)) == 0:
			errors.append("%s energy effect needs a non-zero amount" % where)
		var on := str(e.get("on", "target"))
		if on != "target" and on != "self":
			errors.append("%s effect 'on' must be 'target' or 'self'" % where)
	if m.power == 0 and m.effects.is_empty():
		errors.append("%s does nothing (power 0 and no effects)" % where)
	return m
