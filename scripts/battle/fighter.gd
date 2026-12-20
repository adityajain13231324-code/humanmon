class_name Fighter
extends RefCounted
## One fighter in a battle (a Humanmon or an enemy). Changes during the battle.

var uid := ""
var def: CharacterDef
var side := 0               # 0 = player, 1 = enemy
var index := 0              # position in its team
var level := 1
## Free mode (no progression given, used by tests): every move and every GUARD style is unlocked.
var free := true
var max_hp := 0
var atk := 0
var def_stat := 0
var spd := 0
var moves: Array[String] = []   # moves this fighter knows (unlocked by level)
var special_moves: Array[String] = []  # currently unlocked, shown in SPECIAL only
var arts: Array[String] = []    # SPECIAL MOVES unlocked (1 PP each, SPECIAL -> SPECIAL MOVES)
var status := ""
var sleep_turns := 0
var heal_moves_used := 0
var ultimate_meter := 0
var phases_used: Array[int] = []
var stages: Dictionary = {}
var hp := 0
var pp: Dictionary = {}     # move id -> uses left
var guarding := false
var last_guard_turn := -10   # last turn it used Block or Counter
var last_dodge_turn := -10
var dodging := false          # this turn: dodges the enemy's attack
var countering := false       # this turn: hits back with half the damage it takes
var charging := false       # boss: gathered power last turn, big move comes this turn
var transformed := false    # SPECIAL -> Transform used: attack x1.5 for the rest of the battle
var fought := false         # player side: was sent into this battle (full XP; the bench gets half)


static func create(d: CharacterDef, content: ContentDB, side_: int, index_: int, level_: int = 1, free_: bool = true, all_moves := false) -> Fighter:
	var f := Fighter.new()
	f.def = d
	f.side = side_
	f.index = index_
	f.uid = "%s%d_%s" % ["P" if side_ == 0 else "E", index_ + 1, d.id]
	f.level = clampi(level_, 1, Progression.MAX_LEVEL)
	f.free = free_
	f.max_hp = Progression.hp_at(d.hp, f.level)
	f.atk = Progression.stat_at(d.atk, f.level)
	f.def_stat = Progression.stat_at(d.def, f.level)
	f.spd = Progression.stat_at(d.spd, f.level)
	f.moves = d.moves.duplicate() if free_ or all_moves or d.kind != "humanmon" else Progression.moves_at(d, f.level)
	f.hp = f.max_hp
	for i in d.special_moves.size():
		if free_ or all_moves or f.level >= d.special_move_level(i):
			f.special_moves.append(d.special_moves[i])
	var specials: Array = content.specials_of(d.id) if side_ == 0 else []
	for i in specials.size():
		if free_ or all_moves or f.level >= ContentDB.art_level(i):
			f.arts.append(str(specials[i]))
	for mid in f.moves + f.special_moves + f.arts:
		f.pp[mid] = content.get_move(mid).pp
	return f


## Is this GUARD style (block / dodge / counter) unlocked for this fighter?
func knows_guard(style: String) -> bool:
	return free or level >= Progression.guard_level(style)


static func staged(base: int, stage: int) -> int:
	return maxi(1, base * (2 + stage) / 2 if stage >= 0 else base * 2 / (2 - stage))


func effective_speed() -> int:
	var speed := staged(spd, stage_of("spd"))
	return maxi(1, speed / 2) if status == "stun" else speed


func stage_of(stat: String) -> int:
	return int(stages.get(stat, 0))


func alive() -> bool:
	return hp > 0


func out_of_moves() -> bool:
	for mid in moves:
		if int(pp[mid]) > 0:
			return false
	return true


func clone() -> Fighter:
	var f := Fighter.new()
	f.copy_from(self)
	return f


## Takes every value from `o` (REWIND puts a fighter back the way it was).
func copy_from(o: Fighter) -> void:
	uid = o.uid
	def = o.def
	side = o.side
	index = o.index
	level = o.level
	free = o.free
	max_hp = o.max_hp
	atk = o.atk
	def_stat = o.def_stat
	spd = o.spd
	moves = o.moves.duplicate()
	special_moves = o.special_moves.duplicate()
	arts = o.arts.duplicate()
	hp = o.hp
	pp = o.pp.duplicate()
	last_dodge_turn = o.last_dodge_turn
	dodging = o.dodging
	countering = o.countering
	guarding = o.guarding
	last_guard_turn = o.last_guard_turn
	charging = o.charging
	transformed = o.transformed
	fought = o.fought
	status = o.status
	sleep_turns = o.sleep_turns
	heal_moves_used = o.heal_moves_used
	ultimate_meter = o.ultimate_meter
	phases_used = o.phases_used.duplicate()
	stages = o.stages.duplicate()
