class_name Combatant
extends RefCounted
## Mutable per-battle instance of a CharacterDef. Holds no UI references.

var uid: String = ""              # stable instance id, e.g. "P1_iron_man" / "E2_ink_blot"
var def: CharacterDef
var side: int = 0                 # 0 = player, 1 = enemy
var party_index: int = 0
var hp: int = 0
var energy: int = 0
var ko: bool = false
var guarding: bool = false
var last_guard_round: int = -99
## status id -> {"from": int, "expires": int, "amount": int, "source": String, "seq": int}
## A status is active on round r when from <= r <= expires. Stagger uses expires = FOREVER until consumed.
var statuses: Dictionary = {}
var stagger_immune_until: int = -1
## Passive bookkeeping, e.g. {"spider_sense_used": true, "cap_used": true, "ee_round": 3}
var flags: Dictionary = {}
## Boss bookkeeping
var cooldowns: Dictionary = {}    # move id -> first round it may be chosen again
var charging: String = ""         # move id being charged, released next round
var phase: int = 0


func clone() -> Combatant:
	var c := Combatant.new()
	c.uid = uid
	c.def = def                     # immutable definition is shared
	c.side = side
	c.party_index = party_index
	c.hp = hp
	c.energy = energy
	c.ko = ko
	c.guarding = guarding
	c.last_guard_round = last_guard_round
	c.statuses = statuses.duplicate(true)
	c.stagger_immune_until = stagger_immune_until
	c.flags = flags.duplicate(true)
	c.cooldowns = cooldowns.duplicate(true)
	c.charging = charging
	c.phase = phase
	return c


func alive() -> bool:
	return not ko


func has_status(id: String, round_no: int) -> bool:
	if not statuses.has(id):
		return false
	var s: Dictionary = statuses[id]
	return int(s["from"]) <= round_no and round_no <= int(s["expires"])


func shield_amount(round_no: int) -> int:
	if not has_status("shield", round_no):
		return 0
	return int(statuses["shield"]["amount"])


func hp_pct_less_than(other: Combatant) -> bool:
	return hp * other.def.hp < other.hp * def.hp


func display_name() -> String:
	return def.name


func snapshot() -> Dictionary:
	return {
		"uid": uid, "hp": hp, "energy": energy, "ko": ko, "guarding": guarding,
		"last_guard_round": last_guard_round, "statuses": statuses.duplicate(true),
		"stagger_immune_until": stagger_immune_until, "flags": flags.duplicate(true),
		"cooldowns": cooldowns.duplicate(true), "charging": charging, "phase": phase,
	}
