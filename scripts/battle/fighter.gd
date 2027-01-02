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
var plates := 0           # armour plates left (the Iron Warden, CharacterDef.plates)
var stone_shift := ""      # the Stone it has rewritten itself in (the Unwritten, CharacterDef.shifts); "" = its own
var glass := false          # a Lantern Warden's Reflection: a glass copy of one of your heroes (drawn pale blue)
var fought := false         # player side: was sent into this battle (full XP; the bench gets half)


## `known`: the player's four moves from the save (Progression.resolve_moveset); null gives the default four.
## Free mode (tests, Training) knows every move. Everyone else carries at most Progression.MOVE_SLOTS, enemies too.
static func create(d: CharacterDef, content: ContentDB, side_: int, index_: int, level_: int = 1, free_: bool = true, all_moves := false, known: Variant = null) -> Fighter:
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
	f.hp = f.max_hp
	f.plates = d.plates
	if not d.shifts.is_empty():
		f.stone_shift = d.shifts[0]
	for i in d.special_moves.size():
		if free_ or all_moves or f.level >= d.special_move_level(i):
			f.special_moves.append(d.special_moves[i])
	if d.kind != "humanmon":
		f.moves = d.moves.duplicate()   # Blots and bosses: their data lists at most four (ContentDB checks)
	elif side_ == 1:
		# An enemy hero knows the four FIGHT moves it learned most recently, like a Pokemon trainer's team.
		f.moves = Progression.default_moveset(d, content, Progression.MAX_LEVEL if free_ or all_moves else f.level, false)
	elif free_:
		f.moves = d.moves.duplicate()
		for mid in content.specials_of(d.id):
			f.arts.append(str(mid))
	elif all_moves and known == null:
		f.moves = Progression.default_moveset(d, content, Progression.MAX_LEVEL, false)   # an Arena Shinobi: its four FIGHT moves
	else:
		for mid in Progression.resolve_moveset(d, content, Progression.MAX_LEVEL if all_moves else f.level, known):
			if Progression.is_special_move(d, content, mid):
				f.arts.append(mid)
			else:
				f.moves.append(mid)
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


## The Stone it fights as now: its own, or the one it has rewritten itself in (the Unwritten).
func stone() -> String:
	return stone_shift if stone_shift != "" else def.stone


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
	glass = o.glass
	plates = o.plates
	stone_shift = o.stone_shift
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
