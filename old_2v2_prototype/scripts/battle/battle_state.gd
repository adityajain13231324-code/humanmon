class_name BattleState
extends RefCounted
## Complete authoritative battle state. Pure data; cloned for previews.

const STATUSES := ["empower", "fortify", "shield", "taunt", "weaken", "expose", "slow", "burn", "stagger"]
const BUFFS := ["empower", "fortify", "shield", "taunt"]
## Mend removes ONE debuff, the first present in this fixed priority order.
const DEBUFF_PRIORITY := ["stagger", "burn", "weaken", "expose", "slow"]
const STATUS_CODES := {
	"empower": "EMP", "fortify": "FOR", "shield": "SHD", "taunt": "TAU", "weaken": "WKN",
	"expose": "EXP", "slow": "SLW", "burn": "BRN", "stagger": "STG",
}
const POWERS := {
	"mend": {"name": "Mend", "cost": 2, "stone": "soul", "text": "Heal one active ally 30% max HP and remove 1 debuff. Resolves first."},
	"haste": {"name": "Haste", "cost": 1, "stone": "time", "text": "One active ally acts first this round, before Quick moves."},
}
const FOREVER := 1 << 30

var round_no: int = 0
## "setup" | "planning" | "round_over" | "replacement" | "finished"
var phase: String = "planning"
var result: String = ""                  # "" | "victory" | "defeat" | "stalemate"
var encounter_id: String = ""
var combatants: Array = []               # Array[Combatant], player party order first, then enemies
var by_uid: Dictionary = {}              # uid -> Combatant
var active: Array = [[], []]             # active[side][slot] = uid ("" if empty)
var charge: int = 0
var charge_strong_round: int = -1        # last round a STRONG hit granted Charge
var powers_unlocked: Array[String] = []
var intents: Array = []                  # locked enemy intents for the current round
var haste_uid: String = ""               # set during resolution only
var first_action_done: bool = false
var damage_this_round: Dictionary = {}   # target uid -> {attacker uid: damage}
var damage_last_round: Dictionary = {}
var pending_replacements: Array = []     # player slots waiting for a free replacement
var seq: int = 0
var next_intent_id: int = 1
var round_cap: int = 60
var content: ContentDB                   # immutable definitions, shared by clones
var current_action: String = ""          # transient: action id stamped onto events


func clone() -> BattleState:
	var s := BattleState.new()
	s.round_no = round_no
	s.phase = phase
	s.result = result
	s.encounter_id = encounter_id
	for c in combatants:
		var cc: Combatant = (c as Combatant).clone()
		s.combatants.append(cc)
		s.by_uid[cc.uid] = cc
	s.active = [(active[0] as Array).duplicate(), (active[1] as Array).duplicate()]
	s.charge = charge
	s.charge_strong_round = charge_strong_round
	s.powers_unlocked = powers_unlocked.duplicate()
	s.intents = intents.duplicate(true)
	s.haste_uid = haste_uid
	s.first_action_done = first_action_done
	s.damage_this_round = damage_this_round.duplicate(true)
	s.damage_last_round = damage_last_round.duplicate(true)
	s.pending_replacements = pending_replacements.duplicate()
	s.seq = seq
	s.next_intent_id = next_intent_id
	s.round_cap = round_cap
	s.content = content
	return s


func get_c(uid: String) -> Combatant:
	if uid == "" or not by_uid.has(uid):
		return null
	return by_uid[uid]


func side_members(side: int) -> Array:
	var out: Array = []
	for c in combatants:
		if (c as Combatant).side == side:
			out.append(c)
	return out


func active_at(side: int, slot: int) -> Combatant:
	var row: Array = active[side]
	if slot < 0 or slot >= row.size():
		return null
	return get_c(str(row[slot]))


func slot_of(uid: String) -> int:
	var c := get_c(uid)
	if c == null:
		return -1
	return (active[c.side] as Array).find(uid)


func is_active(uid: String) -> bool:
	return slot_of(uid) >= 0


## Living active combatants of a side, in slot order.
func living_active(side: int) -> Array:
	var out: Array = []
	for uid in active[side]:
		var c := get_c(str(uid))
		if c != null and c.alive():
			out.append(c)
	return out


func living_reserves(side: int) -> Array:
	var out: Array = []
	for c in side_members(side):
		var cc: Combatant = c
		if cc.alive() and not is_active(cc.uid):
			out.append(cc)
	return out


func side_wiped(side: int) -> bool:
	for c in side_members(side):
		if (c as Combatant).alive():
			return false
	return true


func snapshot() -> Dictionary:
	var cs: Array = []
	for c in combatants:
		cs.append((c as Combatant).snapshot())
	return {
		"round": round_no, "phase": phase, "result": result, "active": active.duplicate(true),
		"charge": charge, "charge_strong_round": charge_strong_round, "intents": intents.duplicate(true),
		"combatants": cs, "pending": pending_replacements.duplicate(),
		"dmg_this": damage_this_round.duplicate(true), "dmg_last": damage_last_round.duplicate(true),
		"seq": seq, "next_intent_id": next_intent_id,
	}
