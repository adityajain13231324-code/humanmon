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
## Like Pokemon, a hero carries at most MOVE_SLOTS (4) moves. Its FIGHT moves and its SPECIAL MOVES (the 1 PP
## signature attacks) share the four slots; the save keeps the four in "moves" on the hero's record. A fifth move
## asks which one to forget (or to skip it), and a forgotten move can be learned again at the Move Reminder.
## ULTIMATE (the meter super), Transform, REWIND and a Shinobi's signature JUTSU are powers, not moves, and take no slot.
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
const MOVE_SLOTS := 4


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


## Every move a hero has learned by `level` (FIGHT moves and, with `arts`, its SPECIAL MOVES), in the order it
## learned them: [{"id", "level", "art"}]. Moves learned at the same level keep the data order, FIGHT moves first.
static func learned_at(d: CharacterDef, content: ContentDB, level: int, arts := true) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in d.moves.size():
		if level >= d.move_level(i):
			rows.append({"id": d.moves[i], "level": d.move_level(i), "art": false, "order": i})
	if arts and d.kind == "humanmon":
		var specials: Array = content.specials_of(d.id)
		for i in specials.size():
			if level >= ContentDB.art_level(i):
				rows.append({"id": str(specials[i]), "level": ContentDB.art_level(i), "art": true, "order": 100 + i})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["level"]) < int(b["level"]) or (int(a["level"]) == int(b["level"]) and int(a["order"]) < int(b["order"])))
	return rows


## The ids of every move a hero can know at `level` (what the Move Reminder can teach back).
static func learnable_ids(d: CharacterDef, content: ContentDB, level: int, arts := true) -> Array[String]:
	var out: Array[String] = []
	for r in learned_at(d, content, level, arts):
		out.append(str(r["id"]))
	return out


## Is `mid` one of this hero's SPECIAL MOVES (shown under SPECIAL, 1 PP) rather than a FIGHT move?
static func is_special_move(d: CharacterDef, content: ContentDB, mid: String) -> bool:
	return content.specials_of(d.id).has(mid)


## The four moves a hero knows when nobody chose them (a new recruit, a wild hero, an enemy trainer's team, an old
## save from before the four-move rule): its newest SPECIAL MOVE, if it has one, and the FIGHT moves it learned most
## recently. With fewer than three FIGHT moves, older SPECIAL MOVES fill the rest. Listed FIGHT moves first.
static func default_moveset(d: CharacterDef, content: ContentDB, level: int, arts := true) -> Array[String]:
	var normal: Array[Dictionary] = []
	var specials: Array[Dictionary] = []
	for r in learned_at(d, content, level, arts):
		(specials if bool(r["art"]) else normal).append(r)
	var keep_specials := mini(specials.size(), 1)
	var keep_normal := mini(normal.size(), MOVE_SLOTS - keep_specials)
	keep_specials = mini(specials.size(), MOVE_SLOTS - keep_normal)
	var picked := {}
	for r in normal.slice(normal.size() - keep_normal):
		picked[str(r["id"])] = true
	for r in specials.slice(specials.size() - keep_specials):
		picked[str(r["id"])] = true
	return _in_kit_order(d, content, picked.keys())


## `ids` in the hero's own order: FIGHT moves as the data lists them, then SPECIAL MOVES.
static func _in_kit_order(d: CharacterDef, content: ContentDB, ids: Array) -> Array[String]:
	var out: Array[String] = []
	for mid in d.moves:
		if ids.has(mid):
			out.append(mid)
	for mid in content.specials_of(d.id):
		if ids.has(str(mid)) and not out.has(str(mid)):
			out.append(str(mid))
	return out


## The moves a hero knows at `level`, from what the save keeps (`stored`, the player's own order). Anything the hero
## can't know at that level, a repeat or a move that no longer exists is dropped; if that leaves an empty slot (an old
## save, or a move removed from the game), it's filled from default_moveset. Never more than MOVE_SLOTS.
static func resolve_moveset(d: CharacterDef, content: ContentDB, level: int, stored: Variant) -> Array[String]:
	var can := learnable_ids(d, content, level)
	var out: Array[String] = []
	if stored is Array:
		for mid in stored:
			if mid is String and can.has(mid) and not out.has(mid) and out.size() < MOVE_SLOTS:
				out.append(mid)
	if out.size() < MOVE_SLOTS:
		for mid in default_moveset(d, content, level):
			if not out.has(mid) and out.size() < MOVE_SLOTS:
				out.append(mid)
	return out


## The four moves hero `id` knows in this save (progress = the Arena save or the story).
static func moveset_of(progress: Dictionary, content: ContentDB, id: String) -> Array[String]:
	var d := content.get_character(id)
	var rec: Dictionary = (progress.get("humanmons", {}) as Dictionary).get(id, {})
	return resolve_moveset(d, content, battle_level_of(progress, id), rec.get("moves"))


## Moves hero `id` has learned but doesn't know right now (the Move Reminder teaches these back), oldest first.
static func forgotten_moves(progress: Dictionary, content: ContentDB, id: String) -> Array[String]:
	var d := content.get_character(id)
	var known := moveset_of(progress, content, id)
	var out: Array[String] = []
	for mid in learnable_ids(d, content, battle_level_of(progress, id)):
		if not known.has(mid):
			out.append(mid)
	return out


## Teaches hero `id` the move `mid`: into an empty slot, or in place of `forget` (the new move takes its slot).
## Returns "" when done, or why it can't be done (the save is left as it was).
static func teach_move(progress: Dictionary, content: ContentDB, id: String, mid: String, forget := "") -> String:
	if not content.characters.has(id):
		return "Unknown hero."
	var d := content.get_character(id)
	var known := moveset_of(progress, content, id)
	if known.has(mid):
		return "%s already knows %s." % [d.name, content.get_move(mid).name]
	if not learnable_ids(d, content, battle_level_of(progress, id)).has(mid):
		return "%s can't learn that move yet." % d.name
	if forget == "":
		if known.size() >= MOVE_SLOTS:
			return "%s already knows %d moves." % [d.name, MOVE_SLOTS]
		known.append(mid)
	else:
		var at := known.find(forget)
		if at < 0:
			return "%s doesn't know that move." % d.name
		known[at] = mid
	_record(progress, id)["moves"] = known
	return ""


## Swaps two of hero `id`'s moves (the order they show in FIGHT and SUMMARY).
static func swap_moves(progress: Dictionary, content: ContentDB, id: String, a: int, b: int) -> bool:
	var known := moveset_of(progress, content, id)
	if a < 0 or b < 0 or a >= known.size() or b >= known.size() or a == b:
		return false
	var t := known[a]
	known[a] = known[b]
	known[b] = t
	_record(progress, id)["moves"] = known
	return true


static func _record(progress: Dictionary, id: String) -> Dictionary:
	var h: Dictionary = progress.get_or_add("humanmons", {})
	return h.get_or_add(id, {"level": 1, "xp": 0})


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
##   {kind "move", id, text, move}                          a move learned into an empty slot (or a JUTSU / Batmobile attack)
##   {kind "learn", id, text, move, special}               a new move while the hero already knows 4: the battle
##                                                          screen asks which move to forget (Progression.teach_move)
##                                                          or whether to give the new one up. Until then it isn't known.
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
		# The four moves it knows now, kept in the save from here on (an old save gets its default four).
		var known := resolve_moveset(d, content, level, rec.get("moves"))
		rec["moves"] = known
		out.append(gain)
		var share := xp if fought == null or (fought as Array).has(str(id)) else maxi(1, xp * BENCH_XP_PERCENT / 100)
		gain["xp"] = share
		var have := saved_xp + share
		while level < MAX_LEVEL and have >= xp_to_next(level):
			have -= xp_to_next(level)
			level += 1
			out.append({"kind": "level", "id": str(id), "text": "%s grew to level %d!" % [d.name, level], "level": level,
				"before": stats_at(d, level - 1), "after": stats_at(d, level)})
			for r in learned_at(d, content, level):
				if int(r["level"]) != level or known.has(str(r["id"])):
					continue
				var m := content.get_move(str(r["id"]))
				var art := bool(r["art"])
				if known.size() < MOVE_SLOTS:
					known.append(m.id)
					out.append({"kind": "move", "id": str(id), "move": m.id, "special": art,
						"text": ("%s learned the SPECIAL MOVE %s!" if art else "%s learned %s!") % [d.name, m.name]})
				else:
					out.append({"kind": "learn", "id": str(id), "move": m.id, "special": art,
						"text": "%s wants to learn %s%s." % [d.name, "the SPECIAL MOVE " if art else "", m.name]})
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
		rec["moves"] = known
		gain["to_level"] = level
		gain["to_xp"] = have
	return out


## A Humanmon's stats at a level, as the stat box shows them.
static func stats_at(d: CharacterDef, level: int) -> Dictionary:
	return {"HP": hp_at(d.hp, level), "ATK": stat_at(d.atk, level), "DEF": stat_at(d.def, level), "SPD": stat_at(d.spd, level)}


## Arena can raise the starting level without discarding levels the player already earned.
static func battle_level_of(progress: Dictionary, id: String) -> int:
	return maxi(level_of(progress, id), int(progress.get("arena_start_level", 1)))


## Battle options for a team from a save: {"levels": {id: level}, "moves": {id: [its 4 moves]}, "specials": [...]}.
## "moves" only lists heroes whose save keeps their moves; the battle gives the others their default four.
static func battle_options(progress: Dictionary, party: Array) -> Dictionary:
	var levels := {}
	var known := {}
	for id in party:
		levels[str(id)] = battle_level_of(progress, str(id))
		var rec: Variant = (progress.get("humanmons", {}) as Dictionary).get(str(id))
		if rec is Dictionary and (rec as Dictionary).get("moves") is Array:
			known[str(id)] = ((rec as Dictionary)["moves"] as Array).duplicate()
	var flags: Dictionary = progress.get("flags", {})
	# Story saves already record the Warden victory. Arena uses its own toggle.
	var can_transform := bool(flags.get("transform_unlocked", false)) or bool(flags.get("sable_ink_warden_defeated", false))
	var specials: Array = ["transform"] if can_transform else []
	# REWIND: the Clock Warden's power, once per battle, after you beat it (Chapter 3)
	if bool(flags.get("clock_warden_defeated", false)):
		specials.append("rewind")
	return {
		"levels": levels,
		"moves": known,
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
