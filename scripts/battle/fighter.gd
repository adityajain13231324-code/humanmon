class_name Fighter
extends RefCounted
## One fighter in a battle (a Humanmon or an enemy). Changes during the battle.

var uid := ""
var def: CharacterDef
var side := 0               # 0 = player, 1 = enemy
var index := 0              # position in its team
var hp := 0
var pp: Dictionary = {}     # move id -> uses left
var guarding := false
var last_guard_turn := -10
var charging := false       # boss: gathered power last turn, big move comes this turn
var transformed := false    # SPECIAL -> Transform used: attack x1.5 for the rest of the battle


static func create(d: CharacterDef, content: ContentDB, side_: int, index_: int) -> Fighter:
	var f := Fighter.new()
	f.def = d
	f.side = side_
	f.index = index_
	f.uid = "%s%d_%s" % ["P" if side_ == 0 else "E", index_ + 1, d.id]
	f.hp = d.hp
	for mid in d.moves:
		f.pp[mid] = content.get_move(mid).pp
	return f


func alive() -> bool:
	return hp > 0


func out_of_moves() -> bool:
	for mid in pp:
		if int(pp[mid]) > 0:
			return false
	return true


func clone() -> Fighter:
	var f := Fighter.new()
	f.uid = uid
	f.def = def
	f.side = side
	f.index = index
	f.hp = hp
	f.pp = pp.duplicate()
	f.guarding = guarding
	f.last_guard_turn = last_guard_turn
	f.charging = charging
	f.transformed = transformed
	return f
