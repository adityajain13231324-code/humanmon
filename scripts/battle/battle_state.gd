class_name BattleState
extends RefCounted
## Everything about one battle in progress. Only BattleEngine changes it.

var content: ContentDB
var encounter_id := ""
var training := false
var turn := 1
var teams: Array = [[], []]   # [player fighters, enemy fighters]
var active: Array = [0, 0]    # index of the fighter out on each side
var phase := "choose"         # choose (pick an action) | replace (pick who goes next) | over
var result := ""              # "" | victory | defeat | draw | caught | wild_fled
## Specials the player has unlocked for this battle (e.g. ["transform"]). Locked at the start of the game.
var specials: Array = []
var scan_used: Array[bool] = [false, false]
var teamup_used := false
## The player's bag for this battle: item id -> how many are left.
var bag: Dictionary = {}
var enemy_bag: Dictionary = {}
var trainer_name := ""
var trainer_switched := false
var trainer_healed: Array[String] = []
## A wild Humanmon battle: the id of the wild Humanmon (it can be caught with an Infinity Stone). "" otherwise.
var wild := ""
var wild_mood := ""
## Infinity Stones the player carries (stone ids) and the ones already used in this battle (each recharges after the battle).
var stones: Array = []
var stones_used: Array = []
var awake_stones: Array = []
## Seed for the catch roll (the only luck in a battle). The same seed and choices always give the same result.
var seed := 0
## Leveled battles have Pokemon luck: damage rolls and critical hits (from the seed). Free mode has none.
var luck := false
## A trust test (a hero who joins if you win): they pull their hits and yield at half HP.
var trust := false
## A Pagoda guardian (scripts/game/pagoda.gd): an ordinary match, but no Stone can catch them.
var guardian := false
## A lesson inside a story battle (Jun's first fight teaches "transform"). "" = none. A lesson's first
## Transform costs no HP (see BattleEngine.transform_cost_now).
var tutorial := ""
var tutorial_transformed := false
## In a trust test, false means the hero never yields: you have to bring them to 0 HP (Kratos).
var trust_yields := true
var hits := 0                 # attacks so far: keeps each attack's roll different within a turn
## A double battle (two heroes out on each side, scripts/battle/double_battle.gd). slots holds the team index of the
## hero in each of the two places on each side (-1 = empty). In a double battle `active` is only who is acting or
## being looked at right now; slots is the field.
var double := false
## The hidden Creator's mirror match (scripts/battle/creator_mirror.gd): his copies of your team, his smarter play.
var mirror := false
var mirror_switches := 0
var slots: Array = [[0, -1], [0, -1]]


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
	s.training = training
	s.trust = trust
	s.guardian = guardian
	s.tutorial = tutorial
	s.tutorial_transformed = tutorial_transformed
	s.trust_yields = trust_yields
	s.turn = turn
	s.teams = [[], []]
	for side in 2:
		for f in teams[side]:
			s.teams[side].append((f as Fighter).clone())
	s.active = active.duplicate()
	s.phase = phase
	s.result = result
	s.specials = specials.duplicate()
	s.scan_used = scan_used.duplicate()
	s.teamup_used = teamup_used
	s.bag = bag.duplicate()
	s.enemy_bag = enemy_bag.duplicate()
	s.trainer_name = trainer_name
	s.trainer_switched = trainer_switched
	s.trainer_healed = trainer_healed.duplicate()
	s.wild = wild
	s.wild_mood = wild_mood
	s.stones = stones.duplicate()
	s.stones_used = stones_used.duplicate()
	s.awake_stones = awake_stones.duplicate()
	s.seed = seed
	s.luck = luck
	s.hits = hits
	s.double = double
	s.mirror = mirror
	s.mirror_switches = mirror_switches
	s.slots = [(slots[0] as Array).duplicate(), (slots[1] as Array).duplicate()]
	return s


## Plain-data copy, used by tests to compare states.
func snapshot() -> Dictionary:
	var t := [[], []]
	for side in 2:
		for f in teams[side]:
			var ff: Fighter = f
			t[side].append({"uid": ff.uid, "hp": ff.hp, "pp": ff.pp.duplicate(), "guard": ff.last_guard_turn, "dodge": ff.last_dodge_turn, "charging": ff.charging, "transformed": ff.transformed, "level": ff.level})
	return {"turn": turn, "teams": t, "active": active.duplicate(), "slots": slots.duplicate(true), "phase": phase, "result": result, "bag": bag.duplicate(), "stones_used": stones_used.duplicate()}
