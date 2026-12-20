class_name Progression
extends RefCounted
## Levels, XP and unlocks (M3). Pure rules, no screens. Numbers in one place so they're easy to tune.
##
## Stats at a level work like Pokemon (Gen 3+ formulas, no IVs/EVs/natures):
##   HP          = base_hp x level / 50 + level + 10
##   ATK/DEF/SPD = 2 x (base x STAT_SCALE) x level / 100 + 5
## Every stat grows with level, DEF included, so a level gap really matters: a level-20 trainer is
## about three times as tough as a level-5 one and hits about three times as hard.
## The data files keep their small numbers (ATK 11-14 etc.); STAT_SCALE turns them into Pokemon-sized bases
## (ATK 14 -> 98), and data "hp" (90-122) is already a Pokemon-sized base.
##
## Moves unlock at the levels in each Humanmon's "move_levels" (default: all at level 1).
## GUARD: Block from the start, Dodge at level 8, Counter at level 15.
## XP (Pokemon style): a knocked-out enemy gives BASE_XP x its level / 7, x1.5 from a trainer, x3 for a boss.
## Humanmons that fought get all of it; the rest of the team (the "XP Share") gets half.
## Levels follow the "medium fast" curve: reaching level L takes L^3 XP in total.

const MAX_LEVEL := 50
const DODGE_LEVEL := 8
const COUNTER_LEVEL := 15
const STAT_SCALE := 7
const BASE_XP := 100
const BOSS_XP_FACTOR := 3
const TRAINER_XP_PERCENT := 150
const BENCH_XP_PERCENT := 50


static func hp_at(base_hp: int, level: int) -> int:
	return base_hp * level / 50 + level + 10


static func stat_at(base: int, level: int) -> int:
	return 2 * base * STAT_SCALE * level / 100 + 5


## XP needed to go from `level` to the next one: (L+1)^3 - L^3.
static func xp_to_next(level: int) -> int:
	return 3 * level * level + 3 * level + 1


static func moves_at(d: CharacterDef, level: int) -> Array[String]:
	var out: Array[String] = []
	for i in d.moves.size():
		if level >= d.move_level(i):
			out.append(d.moves[i])
	return out


static func guard_level(style: String) -> int:
	match style:
		"dodge":
			return DODGE_LEVEL
		"counter":
			return COUNTER_LEVEL
	return 1


## XP for winning, before the XP Share split: BASE_XP x level / 7 per enemy, x1.5 trainer, x3 boss.
static func xp_for_win(state: BattleState) -> int:
	if state.result == "wild_fled":
		return 0
	var total := 0
	for f in state.teams[1]:
		var ff: Fighter = f
		var xp := BASE_XP * ff.level / 7
		if ff.def.kind == "boss":
			xp *= BOSS_XP_FACTOR
		if state.wild == "":
			xp = xp * TRAINER_XP_PERCENT / 100
		total += xp
	return maxi(total, 1)


## The ids of the Humanmons that went into battle (they get full XP; the others get half).
static func fought_ids(state: BattleState) -> Array:
	var out: Array = []
	for f in state.teams[0]:
		var ff: Fighter = f
		if ff.fought:
			out.append(ff.def.id)
	return out


## A fresh save. Transform starts unlocked in the Test Arena until the story exists to unlock it.
static func new_progress(content: ContentDB) -> Dictionary:
	var h := {}
	for id in content.characters:
		if (content.characters[id] as CharacterDef).kind == "humanmon":
			h[id] = {"level": 1, "xp": 0}
	return {"version": 1, "humanmons": h, "flags": {"transform_unlocked": true}}


static func level_of(progress: Dictionary, id: String) -> int:
	var h: Dictionary = progress.get("humanmons", {})
	return int((h.get(id, {}) as Dictionary).get("level", 1))


## Gives `xp` to every id in `party`. Changes `progress` and returns plain messages in order
## ("Iron Man grew to level 2!", "Iron Man learned Missiles!", "Spider-Man can now DODGE!").
static func give_xp(progress: Dictionary, content: ContentDB, party: Array, xp: int, fought: Variant = null) -> Array[String]:
	var msgs: Array[String] = []
	for e: Dictionary in give_xp_events(progress, content, party, xp, fought):
		if str(e.get("text", "")) != "":
			msgs.append(str(e["text"]))
	return msgs


## The same as give_xp, as events the battle screen can stage the FireRed way (XP bar filling, level-up
## fanfare and stat box, move fanfare). In order:
##   {kind "xp", text, xp}                                  once, first
##   {kind "gain", id, from_level, from_xp, to_level, to_xp} per Humanmon, no text (drives the XP bar)
##   {kind "level", id, text, level, before, after}         before/after = {HP, ATK, DEF, SPD} at the old/new level
##   {kind "move", id, text, move}                          a move (or SPECIAL attack) unlocked at that level
##   {kind "guard", id, text, style}                        DODGE / COUNTER unlocked
## `fought`: ids that battled (full XP); others in `party` get BENCH_XP_PERCENT. null = everyone fought.
static func give_xp_events(progress: Dictionary, content: ContentDB, party: Array, xp: int, fought: Variant = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if xp <= 0:
		return out
	var text := "Your team got %d XP!" % xp
	if fought != null and party.any(func(id): return not (fought as Array).has(str(id))):
		text = "Your team got %d XP! The ones who sat out got %d." % [xp, maxi(1, xp * BENCH_XP_PERCENT / 100)]
	out.append({"kind": "xp", "text": text, "xp": xp})
	var h: Dictionary = progress.get_or_add("humanmons", {})
	for id in party:
		var d := content.get_character(str(id))
		var rec: Dictionary = h.get_or_add(str(id), {"level": 1, "xp": 0})
		var saved_level := int(rec.get("level", 1))
		var level := battle_level_of(progress, str(id))
		var saved_xp := int(rec.get("xp", 0)) if level == saved_level else 0
		var gain := {"kind": "gain", "id": str(id), "from_level": level, "from_xp": saved_xp}
		out.append(gain)
		var share := xp if fought == null or (fought as Array).has(str(id)) else maxi(1, xp * BENCH_XP_PERCENT / 100)
		gain["xp"] = share
		var have := saved_xp + share
		while level < MAX_LEVEL and have >= xp_to_next(level):
			have -= xp_to_next(level)
			level += 1
			out.append({"kind": "level", "id": str(id), "text": "%s grew to level %d!" % [d.name, level], "level": level,
				"before": stats_at(d, level - 1), "after": stats_at(d, level)})
			for i in d.moves.size():
				if d.move_level(i) == level:
					var m := content.get_move(d.moves[i])
					out.append({"kind": "move", "id": str(id), "text": "%s learned %s!" % [d.name, m.name], "move": m.id})
			for i in d.special_moves.size():
				if d.special_move_level(i) == level:
					var sm := content.get_move(d.special_moves[i])
					out.append({"kind": "move", "id": str(id), "text": "%s learned the SPECIAL attack %s!" % [d.name, sm.name], "move": sm.id})
			if level == DODGE_LEVEL:
				out.append({"kind": "guard", "id": str(id), "text": "%s can now DODGE!" % d.name, "style": "dodge"})
			if level == COUNTER_LEVEL:
				out.append({"kind": "guard", "id": str(id), "text": "%s can now COUNTER!" % d.name, "style": "counter"})
		if level >= MAX_LEVEL:
			have = 0
		rec["level"] = level
		rec["xp"] = have
		gain["to_level"] = level
		gain["to_xp"] = have
	return out


## A Humanmon's stats at a level, as the stat box shows them.
static func stats_at(d: CharacterDef, level: int) -> Dictionary:
	return {"HP": hp_at(d.hp, level), "ATK": stat_at(d.atk, level), "DEF": stat_at(d.def, level), "SPD": stat_at(d.spd, level)}


## Arena can raise the starting level without discarding levels the player already earned.
static func battle_level_of(progress: Dictionary, id: String) -> int:
	return maxi(level_of(progress, id), int(progress.get("arena_start_level", 1)))


## Battle options for a team from a save: {"levels": {id: level}, "specials": [...]}.
static func battle_options(progress: Dictionary, party: Array) -> Dictionary:
	var levels := {}
	for id in party:
		levels[str(id)] = battle_level_of(progress, str(id))
	var flags: Dictionary = progress.get("flags", {})
	# Story saves already record the Warden victory. Arena uses its own toggle.
	var can_transform := bool(flags.get("transform_unlocked", false)) or bool(flags.get("sable_ink_warden_defeated", false))
	var specials: Array = ["transform"] if can_transform else []
	# REWIND: the Clock Warden's power, once per battle, after you beat it (Chapter 3)
	if bool(flags.get("clock_warden_defeated", false)):
		specials.append("rewind")
	return {
		"levels": levels,
		"specials": specials,
	}


## Enemies in the Test Arena match your team: the average level, rounded.
static func arena_enemy_level(progress: Dictionary, party: Array, start_level := 0) -> int:
	var floor_level := int(progress.get("arena_start_level", 1)) if start_level == 0 else start_level
	if party.is_empty():
		return floor_level
	var total := 0
	for id in party:
		total += maxi(level_of(progress, str(id)), floor_level)
	return maxi(1, (2 * total + party.size()) / (2 * party.size()))
