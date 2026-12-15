class_name DojoSpar
extends RefCounted
## Daily sparring at the Kogane Dojo. Pure rules, no screens (the map asks and starts the battle).
##
## After you beat Aki and Jo once, each will spar again once a day for an entry fee. The numbers:
##   - Fee G100, purse G200: a win nets G100 (one Small Potion), a loss costs G100. Two students, so at most
##     G200 a day. The first wins paid G220 / G240 with no fee and the Pagoda roof pays G2000, so the dojo helps
##     but is never the best way to get rich. (Wild battles pay nothing; trainers pay only the first time.)
##   - Your partner rises with you: Aki fights at your strongest hero's level, Jo one above, never below their
##     first match (11 / 12), at most Lv 40. A trainer's hero gives 100 x level / 7 x 1.5 XP (Progression),
##     so a win is worth about half a level around Lv 13 and a third of one around Lv 20, to the hero who fought
##     (the rest of the team gets half).
##   - "A day" is the game clock's day; on the PC clock or always-noon (where that day never moves) it is
##     today's real date. Sleeping at the Kogane Inn moves the game day on, as it should.
## Paying the fee uses up today's spar, win or lose; NOT YET costs nothing.

const FEE := 100
const PURSE := 200
const MAX_LEVEL := 40
## student id -> [first-match win flag, levels above your strongest hero, lowest level]
const STUDENTS := {
	"kogane_dojo_student_a": ["kogane_dojo_aki_won", 0, 11],
	"kogane_dojo_student_b": ["kogane_dojo_jo_won", 1, 12],
}


static func is_student(id: String) -> bool:
	return STUDENTS.has(id)


## Which day it is for the dojo's "once a day".
static func day_key(story: Dictionary, settings: Dictionary) -> String:
	if WorldTime.mode(settings) == "game":
		return "day %d" % int(story.get("day", 1))
	return Time.get_date_string_from_system()


## True when this student will spar again today: you've beaten them once and haven't sparred them today.
static func ready(story: Dictionary, settings: Dictionary, id: String) -> bool:
	if not STUDENTS.has(id) or not Story.has(story, str(STUDENTS[id][0])):
		return false
	return str((story.get("dojo_spar", {}) as Dictionary).get(id, "")) != day_key(story, settings)


## Their level for today's spar.
static func level(story: Dictionary, id: String) -> int:
	var best := 1
	for hero: String in story.get("party", []):
		best = maxi(best, Progression.level_of(story, hero))
	var s: Array = STUDENTS.get(id, ["", 0, 1])
	return clampi(best + int(s[1]), int(s[2]), MAX_LEVEL)


## Pays the fee and uses up today's spar with this student. False (nothing changes) if you can't afford it.
static func pay(story: Dictionary, settings: Dictionary, id: String) -> bool:
	if not ready(story, settings, id) or not Story.spend(story, FEE):
		return false
	(story.get_or_add("dojo_spar", {}) as Dictionary)[id] = day_key(story, settings)
	return true
