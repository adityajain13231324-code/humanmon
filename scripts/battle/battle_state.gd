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
## Story wild battles: the PC box has room, so a hero caught with a full team of six goes there.
var box_room := false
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
## Enemy heroes in story battles can use their SPECIAL MOVES (1 use each) once Jun has shown them (owner, 2026-12-20).
var enemy_specials := false
## Jun's first fight: he uses a SPECIAL MOVE on you (holding back) and explains them.
var special_lesson := false
var special_lesson_done := false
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
## REWIND (earned by beating the Clock Warden): once per battle the player winds the whole field back to the start
## of the last turn. rewind_point is the field as it was then (BattleEngine saves it each turn); rewind_used stays
## true even when time goes back, so it really is once per battle.
## Story battles: move uses (PP) carry over from the last battle and only healing refills them (Story.PP_KEY),
## so the menus must not say "once per battle" there. Arena and Training battles start every move full.
var pp_carries := false
var rewind_used := false
## The Echo Warden (Chapter 6): the FIGHT move your hero used last turn ("" = none), and whether this turn's move
## repeats it.
var echo_last := ""
var echo_repeat := false
var plate_tip_given := false   # the Iron Warden's armour tip is said once a battle
var rewind_point: BattleState = null
## A friend battle (online PvP, scripts/battle/versus_battle.gd): both sides are real players. versus_need says which
## side must pick its next hero after a knock-out, and versus_names holds the two players' names, both in the
## battle's own order (side 0 first).
var versus := false
var versus_need: Array = [false, false]
var versus_names: Array = ["", ""]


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
	s.teams = [[], []]
	for side in 2:
		for f in teams[side]:
			s.teams[side].append((f as Fighter).clone())
	s._copy_fields(self)
	s.rewind_used = rewind_used
	return s


## REWIND: puts the field back the way `past` (a clone made earlier) had it. The Fighter objects stay the same ones,
## so the battle screen keeps its references; only their values go back. rewind_used is not wound back.
func restore(past: BattleState) -> void:
	for side in 2:
		for i in mini(teams[side].size(), past.teams[side].size()):
			var f: Fighter = teams[side][i]
			var fought := f.fought
			f.copy_from(past.teams[side][i])
			f.fought = f.fought or fought   # a hero who stepped in still earns their share of XP
	_copy_fields(past)


func _copy_fields(o: BattleState) -> void:
	encounter_id = o.encounter_id
	training = o.training
	pp_carries = o.pp_carries
	trust = o.trust
	guardian = o.guardian
	tutorial = o.tutorial
	tutorial_transformed = o.tutorial_transformed
	trust_yields = o.trust_yields
	turn = o.turn
	active = o.active.duplicate()
	phase = o.phase
	result = o.result
	specials = o.specials.duplicate()
	scan_used = o.scan_used.duplicate()
	teamup_used = o.teamup_used
	bag = o.bag.duplicate()
	enemy_bag = o.enemy_bag.duplicate()
	trainer_name = o.trainer_name
	trainer_switched = o.trainer_switched
	trainer_healed = o.trainer_healed.duplicate()
	wild = o.wild
	wild_mood = o.wild_mood
	stones = o.stones.duplicate()
	stones_used = o.stones_used.duplicate()
	box_room = o.box_room
	awake_stones = o.awake_stones.duplicate()
	seed = o.seed
	luck = o.luck
	hits = o.hits
	double = o.double
	mirror = o.mirror
	mirror_switches = o.mirror_switches
	slots = [(o.slots[0] as Array).duplicate(), (o.slots[1] as Array).duplicate()]
	echo_last = o.echo_last
	echo_repeat = o.echo_repeat
	plate_tip_given = o.plate_tip_given


## Plain-data copy, used by tests to compare states.
func snapshot() -> Dictionary:
	var t := [[], []]
	for side in 2:
		for f in teams[side]:
			var ff: Fighter = f
			t[side].append({"uid": ff.uid, "hp": ff.hp, "pp": ff.pp.duplicate(), "guard": ff.last_guard_turn, "dodge": ff.last_dodge_turn, "charging": ff.charging, "transformed": ff.transformed, "level": ff.level})
	return {"turn": turn, "teams": t, "active": active.duplicate(), "slots": slots.duplicate(true), "phase": phase, "result": result, "bag": bag.duplicate(), "stones_used": stones_used.duplicate()}
