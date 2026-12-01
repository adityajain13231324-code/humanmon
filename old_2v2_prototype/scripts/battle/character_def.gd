class_name CharacterDef
extends RefCounted
## Immutable character definition (Humanmon, enemy, or boss) loaded from data/characters/*.json.

const KINDS := ["humanmon", "enemy", "boss"]
const PASSIVES := ["", "adaptive_armor", "storm_surge", "i_can_do_this_all_day",
	"spider_sense", "equivalent_exchange", "speed_force", "spartan_rage"]
const TARGET_RULES := ["lowest_hp_pct", "highest_atk", "most_damage_last_round",
	"best_matchup", "left", "right", "self", "all"]

var id: String = ""
var name: String = ""
var kind: String = "humanmon"
var affinity: String = ""
var role: String = ""
var hp: int = 1
var atk: int = 1
var def: int = 1
var spd: int = 1
var move_ids: Array[String] = []
var passive: String = ""
var passive_name: String = ""
var passive_text: String = ""
var uses_energy: bool = true
## Regular enemy AI: ordered list of {"move": id, "target": rule}; first affordable entry is used.
var ai: Array = []
var strike_target: String = "lowest_hp_pct"
## Boss data: {"actions_per_round": int, "phases": [{"hp_pct_at_or_below": int, "pattern": [{"move","target"}]}]}
var boss: Dictionary = {}
var art: Dictionary = {}
var prototype_stats: bool = false   # true = placeholder numbers written for this prototype
var notes: String = ""


func is_boss() -> bool:
	return kind == "boss"


static func from_dict(d: Dictionary, errors: Array, source: String) -> CharacterDef:
	var c := CharacterDef.new()
	var where := "%s: character '%s'" % [source, str(d.get("id", "?"))]
	for key in ["id", "name", "kind", "affinity", "hp", "atk", "def", "spd", "moves"]:
		if not d.has(key):
			errors.append("%s is missing required field '%s'" % [where, key])
			return null
	c.id = str(d["id"])
	c.name = str(d["name"])
	c.kind = str(d["kind"])
	c.affinity = str(d["affinity"])
	c.role = str(d.get("role", ""))
	c.hp = int(d["hp"])
	c.atk = int(d["atk"])
	c.def = int(d["def"])
	c.spd = int(d["spd"])
	c.passive = str(d.get("passive", ""))
	c.passive_name = str(d.get("passive_name", ""))
	c.passive_text = str(d.get("passive_text", ""))
	c.uses_energy = bool(d.get("uses_energy", c.kind != "boss"))
	c.strike_target = str(d.get("strike_target", "lowest_hp_pct"))
	c.prototype_stats = bool(d.get("prototype_stats", false))
	c.notes = str(d.get("notes", ""))
	var art_v: Variant = d.get("art", {})
	if typeof(art_v) == TYPE_DICTIONARY:
		c.art = (art_v as Dictionary).duplicate(true)
	var mv: Variant = d["moves"]
	if typeof(mv) != TYPE_ARRAY:
		errors.append("%s: 'moves' must be a list" % where)
		return null
	for m in mv:
		c.move_ids.append(str(m))
	var ai_v: Variant = d.get("ai", [])
	if typeof(ai_v) == TYPE_ARRAY:
		c.ai = (ai_v as Array).duplicate(true)
	var boss_v: Variant = d.get("boss", {})
	if typeof(boss_v) == TYPE_DICTIONARY:
		c.boss = (boss_v as Dictionary).duplicate(true)

	if not KINDS.has(c.kind):
		errors.append("%s has unknown kind '%s'" % [where, c.kind])
	if not Stones.is_stone(c.affinity):
		errors.append("%s has invalid affinity '%s' (characters must have one of the six Stones; 'neutral' is a move tag only)" % [where, c.affinity])
	if c.hp <= 0:
		errors.append("%s HP must be positive" % where)
	if c.def <= 0:
		errors.append("%s DEF must be positive (damage divides by DEF)" % where)
	if c.atk < 0 or c.spd < 0:
		errors.append("%s ATK/SPD must be non-negative" % where)
	if not PASSIVES.has(c.passive):
		errors.append("%s has unknown passive '%s'" % [where, c.passive])
	if c.move_ids.is_empty() or c.move_ids.size() > 4:
		errors.append("%s must have 1-4 moves (has %d)" % [where, c.move_ids.size()])
	if not TARGET_RULES.has(c.strike_target):
		errors.append("%s has unknown strike_target '%s'" % [where, c.strike_target])
	if c.kind == "enemy":
		if c.ai.is_empty():
			errors.append("%s is an enemy but has no 'ai' list" % where)
		for entry in c.ai:
			_check_pattern_entry(entry, c, where, errors)
	if c.kind == "boss":
		if int(c.boss.get("actions_per_round", 0)) < 1:
			errors.append("%s boss needs actions_per_round >= 1" % where)
		var phases: Variant = c.boss.get("phases", [])
		if typeof(phases) != TYPE_ARRAY or (phases as Array).is_empty():
			errors.append("%s boss needs at least one phase" % where)
		else:
			for ph in phases:
				if typeof(ph) != TYPE_DICTIONARY or not (ph as Dictionary).has("pattern"):
					errors.append("%s boss phase is missing 'pattern'" % where)
					continue
				for entry in ph["pattern"]:
					_check_pattern_entry(entry, c, where, errors)
	return c


static func _check_pattern_entry(entry: Variant, c: CharacterDef, where: String, errors: Array) -> void:
	if typeof(entry) != TYPE_DICTIONARY or not (entry as Dictionary).has("move"):
		errors.append("%s has an AI entry without 'move'" % where)
		return
	var mid := str(entry["move"])
	if not c.move_ids.has(mid) and mid != "strike":
		errors.append("%s AI uses move '%s' that is not in its move list" % [where, mid])
	var rule := str(entry.get("target", "lowest_hp_pct"))
	if not TARGET_RULES.has(rule):
		errors.append("%s AI entry for '%s' has unknown target rule '%s'" % [where, mid, rule])
