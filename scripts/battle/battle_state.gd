class_name BattleState
extends RefCounted
## Everything about one battle in progress. Only BattleEngine changes it.

var content: ContentDB
var encounter_id := ""
var turn := 1
var teams: Array = [[], []]   # [player fighters, enemy fighters]
var active: Array = [0, 0]    # index of the fighter out on each side
var phase := "choose"         # choose (pick an action) | replace (pick who goes next) | over
var result := ""              # "" | victory | defeat | draw
## Specials the player has unlocked for this battle (e.g. ["transform"]). Locked at the start of the game.
var specials: Array = []
## The player's bag for this battle: item id -> how many are left.
var bag: Dictionary = {}


func fighter(side: int) -> Fighter:
	return teams[side][active[side]]


func alive_count(side: int) -> int:
	var n := 0
	for f in teams[side]:
		if (f as Fighter).alive():
			n += 1
	return n


func get_by_uid(uid: String) -> Fighter:
	for side in 2:
		for f in teams[side]:
			if (f as Fighter).uid == uid:
				return f
	return null


func clone() -> BattleState:
	var s := BattleState.new()
	s.content = content
	s.encounter_id = encounter_id
	s.turn = turn
	s.teams = [[], []]
	for side in 2:
		for f in teams[side]:
			s.teams[side].append((f as Fighter).clone())
	s.active = active.duplicate()
	s.phase = phase
	s.result = result
	s.specials = specials.duplicate()
	s.bag = bag.duplicate()
	return s


## Plain-data copy, used by tests to compare states.
func snapshot() -> Dictionary:
	var t := [[], []]
	for side in 2:
		for f in teams[side]:
			var ff: Fighter = f
			t[side].append({"uid": ff.uid, "hp": ff.hp, "pp": ff.pp.duplicate(), "guard": ff.last_guard_turn, "dodge": ff.last_dodge_turn, "charging": ff.charging, "transformed": ff.transformed, "level": ff.level})
	return {"turn": turn, "teams": t, "active": active.duplicate(), "phase": phase, "result": result, "bag": bag.duplicate()}
