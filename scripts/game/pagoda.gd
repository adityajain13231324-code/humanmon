class_name Pagoda
extends RefCounted
## The Pagoda Trial in Kogane Crossing (docs/PAGODA_TRIAL_AND_KOGANE_ROOMS_PLAN.md).
##
## Five guardian floors and a roof. Guardians can't be caught. A loss, the stairs down or quitting the game
## start the climb again from the first floor, or from the fourth once floor 3's guardian is beaten (MILESTONE). After floor 5 the keeper heals
## your team once. Win on the roof and the final hero (Minato) joins you.
##
## The climb's progress lives in flags that start with "pagoda_climb_". They only ever exist while you are
## inside: leaving, losing and loading a save all clear them (see reset / clean).

const OPEN_FLAG := "sable_ink_warden_defeated"   # the doors open once the Ink Warden is beaten
const CLEARED_FLAG := "pagoda_cleared"           # the roof is won: the final hero has joined
const CLIMB := "pagoda_climb_"
const HEALED_FLAG := "pagoda_climb_healed"
const TOWN := "kogane_crossing"
const DOOR_SPAWN := "from_pagoda"
const DOOR_POS := [33, 46]                       # the tile in front of the Pagoda door, outside
const HEAL_AFTER := 4                            # floor index (0-based) after which the keeper pours tea
## Move uses (PP) carry from battle to battle everywhere now and only healing refills them (Story.PP_KEY,
## owner 2026-12-20), so in the Pagoda they carry from floor to floor until the keeper's tea, a loss or a heal.
const PP_KEY := Story.PP_KEY
## One entry per floor, bottom to top. The last one is the roof and its hero joins you.
const FLOORS := [
	{"map": "pagoda_floor_1", "hall": "Hall of Stone", "stone": "power", "hero": "hulk", "level": 11},
	{"map": "pagoda_floor_2", "hall": "Hall of Distance", "stone": "space", "hero": "boba_fett", "level": 12},
	{"map": "pagoda_floor_3", "hall": "Hall of Mirrors", "stone": "reality", "hero": "loki", "level": 12},
	{"map": "pagoda_floor_4", "hall": "Hall of Embers", "stone": "soul", "hero": "darth_vader", "level": 12},
	{"map": "pagoda_floor_5", "hall": "Hall of Still Water", "stone": "mind", "hero": "itachi", "level": 13},
	{"map": "pagoda_roof", "hall": "The Sky Platform", "stone": "time", "hero": "minato", "level": 20},
]
const MAPS := ["pagoda_floor_1", "pagoda_floor_2", "pagoda_floor_3", "pagoda_floor_4", "pagoda_floor_5", "pagoda_roof"]
const ENTER_ASK := "Leaving or losing restarts at the first floor until you beat the third guardian. Begin the climb?"
const LEAVE_ASK := "Leave the Pagoda? Your climb will start again from the first floor."
## Floor 3 is a milestone (playtest review, Dec 21 2026: the full climb was a big wall before Chapter 2): once its
## guardian is beaten, a lost or left climb picks up on floor 4 with the first three lanterns still lit.
const MILESTONE := 2
const MILESTONE_FLAG := "pagoda_halfway"
const ENTER_ASK_HALFWAY := "Your first three lanterns stay lit: you pick up on the fourth floor. Begin the climb?"
const LEAVE_ASK_HALFWAY := "Leave the Pagoda? Your climb will pick up again on the fourth floor."
const NO_SAVE := "You can't save during the climb."
const NO_CATCH := "This guardian answers to the Pagoda, not to your Stone."


static func is_inside(map_id: String) -> bool:
	return MAPS.has(map_id)


## 0 for the first floor ... 5 for the roof, or -1 when the map isn't part of the Pagoda.
static func floor_index(map_id: String) -> int:
	return MAPS.find(map_id)


static func is_roof(map_id: String) -> bool:
	return floor_index(map_id) == MAPS.size() - 1


## The flag a floor's win sets. The roof's win is the lasting "cleared" flag.
static func floor_flag(i: int) -> String:
	return CLEARED_FLAG if i == MAPS.size() - 1 else CLIMB + "f%d" % (i + 1)


## Once the roof is won every floor counts as won (all six lanterns burn), even though the climb flags are gone.
static func floor_won(story: Dictionary, i: int) -> bool:
	return i >= 0 and i < MAPS.size() and (Story.has(story, floor_flag(i)) or Story.has(story, CLEARED_FLAG))


## How many of the six lanterns are lit.
static func lit_count(story: Dictionary) -> int:
	var n := 0
	for i in MAPS.size():
		if floor_won(story, i):
			n += 1
	return n


static func is_open(story: Dictionary) -> bool:
	return Story.has(story, OPEN_FLAG) and not Story.has(story, CLEARED_FLAG)


## Team check at the door (a warning only: you can still climb). From the climb simulation
## (tests/pagoda_climb_sim.gd): four heroes around Lv 13 always reached the roof, three made it a quarter to half
## of the time, one or two never did, and a team of one Stone colour met a floor it couldn't beat.
const TEAM_MIN := 3
const TEAM_LEVEL_GAP := 1            # warn when your strongest hero is more than this below the first guardian
const TEAM_WARN_HEAD := "A paper charm is pinned to the door, in the keeper's neat hand:"
const TEAM_WARN := {
	"small": "\"Six guardians, one cup of tea. Climbers with fewer than three heroes do not reach the top.\"",
	"one_stone": "\"Every floor answers to a different Stone. A team of one colour will meet a floor it cannot beat.\"",
	"low": "\"The first guardian is Lv %d. Train a little more before you climb.\"",
}


## The reasons to warn about this team ("small", "one_stone", "low"), in that order. [] when it looks ready.
static func team_warnings(story: Dictionary, db: ContentDB) -> Array[String]:
	var out: Array[String] = []
	var party: Array = story.get("party", [])
	if party.size() < TEAM_MIN:
		out.append("small")
	var stones := {}
	var best := 0
	for id: String in party:
		var def := db.get_character(id) if db != null else null
		if def != null and def.stone != "":
			stones[def.stone] = true
		best = maxi(best, Progression.level_of(story, id))
	if party.size() > 1 and stones.size() == 1:
		out.append("one_stone")
	if best < int(FLOORS[0]["level"]) - TEAM_LEVEL_GAP:
		out.append("low")
	return out


## The charm's lines for these warnings ([] when there is nothing to say).
static func team_warning_lines(warnings: Array) -> Array:
	if warnings.is_empty():
		return []
	var lines: Array = [TEAM_WARN_HEAD]
	for w: String in warnings:
		var line := str(TEAM_WARN.get(w, ""))
		lines.append(line % int(FLOORS[0]["level"]) if w == "low" else line)
	return lines


## Forgets the climb (the lasting "cleared" flag stays). A hero knocked out on the way stands back up with 1 HP,
## as everywhere outside the Pagoda (HP 0 only exists during a climb; a reload did this already, so a save made
## right after the roof and the game you play on now no longer disagree).
static func reset(story: Dictionary) -> void:
	var hp: Dictionary = story.get("hp", {})
	for id in hp:
		if int(hp[id]) <= 0:
			hp[id] = 1
	var flags: Dictionary = story.get("flags", {})
	for k in flags.keys():
		if str(k).begins_with(CLIMB):
			flags.erase(k)
	if Story.has(story, MILESTONE_FLAG) and not Story.has(story, CLEARED_FLAG):
		for i in MILESTONE + 1:
			Story.set_flag(story, floor_flag(i))


## What the Pagoda door asks before the climb, and the stairs down during it.
static func enter_ask(story: Dictionary) -> String:
	return ENTER_ASK_HALFWAY if Story.has(story, MILESTONE_FLAG) else ENTER_ASK


static func leave_ask(story: Dictionary) -> String:
	return LEAVE_ASK_HALFWAY if Story.has(story, MILESTONE_FLAG) else LEAVE_ASK


## Puts the player outside, in front of the Pagoda door.
static func send_outside(story: Dictionary) -> void:
	story["map"] = TOWN
	story["pos"] = DOOR_POS.duplicate()
	story["facing"] = "down"


## For loaded saves: a climb never survives a reload. Inside the Pagoda -> back outside the door.
static func clean(story: Dictionary) -> void:
	if is_inside(str(story.get("map", ""))):
		send_outside(story)
	reset(story)


## Called after a guardian battle is won. Returns the lines to say (the keeper's tea after floor 5).
static func after_win(story: Dictionary, i: int) -> Array:
	if i == MILESTONE:
		Story.set_flag(story, MILESTONE_FLAG)
	if i == HEAL_AFTER and not Story.has(story, HEALED_FLAG):
		Story.set_flag(story, HEALED_FLAG)
		Story.clear_party_hp(story)   # HP and move uses
		return ["The Pagoda keeper climbs up with a tray of tea.",
			"Keeper: One cup each, as the old rule says. Drink. The roof does not forgive tired hands.",
			"Your team drank the tea and is fully healed!"]
	if i == MAPS.size() - 1:
		reset(story)
	return []


## Called after a guardian battle is lost: the climb is over. You wake at the door, healed.
static func after_loss(story: Dictionary) -> Array:
	reset(story)
	send_outside(story)
	Story.clear_party_hp(story)
	return ["You wake on the steps outside the Pagoda. The keeper has tended your team.",
		"Keeper: The tower is patient. When you are ready, the climb begins again at the first floor."]


## The battle background for a floor: the Pagoda's own painting when it exists, else the shrine's.
static func background(i: int) -> String:
	var want := "pagoda_roof" if i == MAPS.size() - 1 else "pagoda_hall"
	if ResourceLoader.exists("res://assets/battle/backgrounds/%s_background.png" % want):
		return want
	return "kogane_shrine"
