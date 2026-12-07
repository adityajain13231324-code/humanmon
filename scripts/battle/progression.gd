class_name Progression
extends RefCounted
## Levels, XP and unlocks (M3). Pure rules, no screens. Numbers in one place so they're easy to tune.
##
## Stats at a level: HP, ATK and SPD grow by 10% of the level-1 value per level (rounded);
## DEF stays the same. So when both fighters are the same level, a fight takes about as many hits
## as at level 1, and a higher level means hitting harder, lasting longer and moving first.
## Level 1 = exactly the numbers in data/characters/*.json.
##
## Moves unlock at the levels in each Humanmon's "move_levels" (default: all at level 1).
## GUARD: Block from the start, Dodge at level 8, Counter at level 15.
## XP: each knocked-out enemy gives 10 x its level (bosses x3). Every Humanmon in the team gets all of it.
## Going from level L to L+1 needs 20 x L XP.

const MAX_LEVEL := 50
const DODGE_LEVEL := 8
const COUNTER_LEVEL := 15
const XP_PER_ENEMY_LEVEL := 10
const BOSS_XP_FACTOR := 3
const XP_PER_LEVEL_STEP := 20


## A stat that grows with level: base x (level + 9) / 10, rounded to the nearest whole number.
static func grow(base: int, level: int) -> int:
	return (2 * base * (level + 9) + 10) / 20


static func xp_to_next(level: int) -> int:
	return XP_PER_LEVEL_STEP * level


## Moves a Humanmon knows at this level, in data order.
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


## XP for winning: 10 x level per enemy, x3 for a boss.
static func xp_for_win(state: BattleState) -> int:
	var total := 0
	for f in state.teams[1]:
		var ff: Fighter = f
		total += XP_PER_ENEMY_LEVEL * ff.level * (BOSS_XP_FACTOR if ff.def.kind == "boss" else 1)
	return total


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
static func give_xp(progress: Dictionary, content: ContentDB, party: Array, xp: int) -> Array[String]:
	var msgs: Array[String] = []
	for e: Dictionary in give_xp_events(progress, content, party, xp):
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
static func give_xp_events(progress: Dictionary, content: ContentDB, party: Array, xp: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if xp <= 0:
		return out
	out.append({"kind": "xp", "text": "Your team got %d XP!" % xp, "xp": xp})
	var h: Dictionary = progress.get_or_add("humanmons", {})
	for id in party:
		var d := content.get_character(str(id))
		var rec: Dictionary = h.get_or_add(str(id), {"level": 1, "xp": 0})
		var level := int(rec.get("level", 1))
		var gain := {"kind": "gain", "id": str(id), "from_level": level, "from_xp": int(rec.get("xp", 0))}
		out.append(gain)
		var have := int(rec.get("xp", 0)) + xp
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
	return {"HP": grow(d.hp, level), "ATK": grow(d.atk, level), "DEF": d.def, "SPD": grow(d.spd, level)}


## Battle options for a team from a save: {"levels": {id: level}, "specials": [...]}.
static func battle_options(progress: Dictionary, party: Array) -> Dictionary:
	var levels := {}
	for id in party:
		levels[str(id)] = level_of(progress, str(id))
	var flags: Dictionary = progress.get("flags", {})
	return {
		"levels": levels,
		"specials": ["transform"] if bool(flags.get("transform_unlocked", false)) else [],
	}


## Enemies in the Test Arena match your team: the average level, rounded.
static func arena_enemy_level(progress: Dictionary, party: Array) -> int:
	if party.is_empty():
		return 1
	var total := 0
	for id in party:
		total += level_of(progress, str(id))
	return maxi(1, (2 * total + party.size()) / (2 * party.size()))
