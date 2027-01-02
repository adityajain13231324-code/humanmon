class_name BattleEngine
extends RefCounted
## All battle rules live here (1 vs 1, Pokemon-style). The screen only shows what this returns.
##
## A turn:
##   1. You pick FIGHT (a move), GUARD (Block / Dodge / Counter), SPECIAL (Transform), TEAM (switch) or ITEMS.
##      The enemy picks its move.
##   2. A switch, item or Transform happens first, then Guard, then attacks: the faster fighter (higher SPD) hits first.
##      TRANSFORM is picked together with a move, so the new form attacks in the same turn.
##      If SPD is equal, your Humanmon goes first. A knocked-out fighter does not get to attack.
##   3. If the enemy is knocked out, the next enemy comes out. If yours is, you pick who goes next.
## Damage works like Pokemon (Gen 3+):
##   base = ((2 x level / 5 + 2) x power x ATK / DEF) / 50 + 2      (each step rounded down)
##   then x1.5 if the move's Stone matches the user's Stone (STAB), x2 super effective / x0.5 not very effective,
##   x1.5 if the user has transformed, x0.5 if the target is guarding,
##   x1.5 on a critical hit (1 in 24), and a random 85-100% roll.  At least 1.
## The critical hit and the roll are the only luck in an attack. They come from the battle's seed, so the same
## seed and choices replay exactly. Free mode (tests: no "levels" given) has no luck at all (roll 100%, no crits).
##
## Catching (wild Humanmon battles only): ITEMS -> an Infinity Stone. Each Stone works once per battle.
## The catch is the only roll of luck in a battle, and it uses the battle's seed, so it can be replayed.
## Chance = BASE x HP factor x Stone factor x level factor, kept between 5% and 95%:
##   HP factor    1.0 at full HP, up to 3.0 near 0 HP:  (3 x maxHP - 2 x HP) / maxHP
##   Stone factor x2.0 same Stone as the Humanmon, x1.4 a Stone that beats it on the wheel,
##                x0.6 a Stone it beats, x1.0 otherwise
##   level factor x1.0 at the same level as your Humanmon out now, -6% per level the wild one is above it,
##                +4% per level below it (between x0.5 and x1.3)

const TURN_CAP := 100
## Free mode (no "levels" in the options, used by tests) fights at this level so numbers are Pokemon-sized.
const FREE_LEVEL := 50
const CRIT_CHANCE := 24        # 1 in 24
const ROLL_MIN := 85           # damage roll 85-100%
const TRUST_HIT := 25          # trust tests: the most one enemy hit can take, in % of your max HP
const TRAINING_ENCOUNTER := "training_dummy"
const ROUTE1_SPAR := "route1_goku_spar"
const ROUTE1_SPARRING_FIGHTER := "goku"
const ROUTE1_SPAR_LEVEL := 20
const ROUTE1_SPAR_MOVES := ["instant_transmission_strike", "ki_blast_volley", "kamehameha", "meteor_rush"]
## Chapter 2: Valgrim's lesson on the Windline Ropeway. A fight you are meant to lose: one move a turn (an opener,
## his four supers, then Storm's End takes the whole team). His supers can knock heroes out, but the last one
## standing always holds on until Storm's End, so every lesson shows all of them. He never drops below
## STORM_HP_FLOOR % of his HP. Your GUARD halves what his hits take.
const STORM_LESSON := "ropeway_storm_lesson"
const STORM_GOD := "valgrim"
const STORM_LESSON_LEVEL := 50
const STORM_LESSON_MOVES := ["valgrim_storm_cleave", "valgrim_sky_splitter", "valgrim_thunder_rain", "valgrim_godfall",
	"valgrim_wolfwind_axe", "valgrim_storms_end"]
const STORM_FINALE := "valgrim_storms_end"
const STORM_HP_FLOOR := 55
const STORM_OPENER_HIT := 45     # % of the target's max HP
const STORM_SUPER_HIT := 70
## Transform costs this percent of max HP (rounded to the nearest whole number) and needs more HP than that.
const TRANSFORM_COST_PERCENT := 20
## Campaign unlock flags accepted by battle setup. Character-specific Special attacks use their own level gates.
const SPECIALS := ["transform", "scan", "ultimate", "teamup", "rewind"]
const ULTIMATE_MAX := 100
const ULTIMATE_PER_HIT := 25   # owner, 2026-12-20 (was 10: the meter almost never filled; see docs/BALANCE_ROSTER.md)
## Catching (see the top of this file).
const CATCH_BASE := 0.2
const CATCH_MIN := 0.05
const CATCH_MAX := 0.95
const CATCH_SAME_STONE := 2.0
const CATCH_STRONG_STONE := 1.4
const CATCH_WEAK_STONE := 0.6


# ------------------------------------------------------------------ setup

## Returns {"state": BattleState or null, "errors": [...], "events": [...]}.
## options: {"specials": ["transform"], "bag": {"small_potion": 3, ...},
##           "levels": {"iron_man": 5, ...}, "enemy_level": 3,
##           "wild": "spider_man", "stones": ["mind", ...], "seed": 1234}.
## With "wild" the encounter id is ignored: the one enemy is that Humanmon (moves unlocked by its level),
## and it can be caught with the "stones" the player carries.
## Nothing is unlocked and the bag is empty by default. Without "levels" the battle is in free mode:
## every Humanmon is level 1 with all its moves and every GUARD style (used by tests).
## Enemies are level 1 unless "enemy_level" says otherwise.
## Enemy SPECIAL MOVES (owner, 2026-12-20): a trainer's hero sometimes uses one. Each has 1 use per battle.
const ENEMY_SPECIAL_CHANCE := 8       # % per turn to use one when nothing else calls for it
const ENEMY_SPECIAL_LOW_HP := 40      # at or below this % HP an enemy hero may spend its special (half the time)
const SPECIAL_LESSON_HIT := 35        # Jun's lesson special takes at most this % of your hero's max HP
const SPECIAL_LESSON_TURN := 2


static func create_battle(content: ContentDB, party_ids: Array, encounter_id: String, options: Dictionary = {}) -> Dictionary:
	var errors: Array[String] = []
	if not content.is_valid():
		errors.append_array(content.errors)
	if party_ids.is_empty() or party_ids.size() > 6:
		errors.append("Pick 1 to 6 Humanmons.")
	var seen := {}
	for id in party_ids:
		if seen.has(id):
			errors.append("'%s' is in the team twice." % id)
		seen[id] = true
		if not content.characters.has(id) or (content.characters[id] as CharacterDef).kind != "humanmon":
			errors.append("'%s' is not a Humanmon." % id)
		elif (content.characters[id] as CharacterDef).preview_only:
			errors.append("%s is preview only." % id)
	var training := bool(options.get("training", false))
	if training and party_ids.size() != 1:
		errors.append("Pick one fighter for Training.")
	if training and not content.characters.has(TRAINING_ENCOUNTER):
		errors.append("The Training Dummy is missing.")
	var route_spar := not training and encounter_id == ROUTE1_SPAR
	var wild := "" if training or route_spar else str(options.get("wild", ""))
	if route_spar:
		if not content.characters.has(ROUTE1_SPARRING_FIGHTER):
			errors.append("Goku is missing from the roster.")
		for mid in ROUTE1_SPAR_MOVES:
			if not content.moves.has(mid):
				errors.append("The clearing spar is missing '%s'." % mid)
	for st in options.get("awake_stones", []):
		if not Stones.is_stone(str(st)):
			errors.append("Unknown awake Infinity Stone '%s'." % st)
	if wild != "":
		if not content.characters.has(wild) or (content.characters[wild] as CharacterDef).kind != "humanmon":
			errors.append("Wild '%s' is not a Humanmon." % wild)
		elif (content.characters[wild] as CharacterDef).preview_only:
			errors.append("%s is preview only." % wild)
		elif party_ids.has(wild):
			errors.append("'%s' is already in your team." % wild)
	elif not training and not route_spar and not content.encounters.has(encounter_id):
		errors.append("Unknown fight '%s'." % encounter_id)
	for st in options.get("stones", []):
		if not Stones.is_stone(str(st)):
			errors.append("Unknown Infinity Stone '%s'." % st)
	for sp in options.get("specials", []):
		if not SPECIALS.has(str(sp)):
			errors.append("Unknown special '%s'." % sp)
	var bag: Dictionary = {} if training else options.get("bag", {})
	for iid in bag:
		if not content.items.has(iid):
			errors.append("Unknown item '%s' in the bag." % iid)
	if not errors.is_empty():
		return {"state": null, "errors": errors, "events": []}
	var s := BattleState.new()
	s.content = content
	s.training = training
	s.trust = bool(options.get("trust", false))
	s.guardian = bool(options.get("guardian", false))
	s.tutorial = str(options.get("tutorial", ""))
	s.encounter_id = TRAINING_ENCOUNTER if training else encounter_id
	s.specials = ["transform"] if training else (options.get("specials", []) as Array).duplicate()
	for iid in bag:
		if int(bag[iid]) > 0:
			s.bag[str(iid)] = int(bag[iid])
	var free := training or not options.has("levels")
	var levels: Dictionary = {} if training else options.get("levels", {})
	var story := bool(options.get("story", false)) or wild != "" or route_spar
	for i in party_ids.size():
		var pid := str(party_ids[i])
		var hero := content.get_character(pid)
		var level := int(levels.get(pid, FREE_LEVEL if free else 1))
		var known: Variant = (options.get("moves", {}) as Dictionary).get(pid)
		s.teams[0].append(Fighter.create(hero, content, 0, i, level, free, not story and hero.special_group == "jutsu", known))
	# The Pagoda keeps fainted party members out until a revive or the keeper's tea.
	var hp_in: Dictionary = {} if training else options.get("hp", {})
	var minimum_hp := 0 if s.guardian else 1
	var first_healthy := -1
	for f: Fighter in s.teams[0]:
		if hp_in.has(f.def.id):
			f.hp = clampi(int(hp_in[f.def.id]), minimum_hp, f.max_hp)
		if first_healthy == -1 and f.alive():
			first_healthy = f.index
	# Pagoda guardians: moves keep the uses spent on the floors below (Pagoda.PP_KEY).
	var pp_in: Dictionary = {} if training else options.get("pp", {})
	s.pp_carries = not training and options.has("pp")
	for f: Fighter in s.teams[0]:
		var left: Variant = pp_in.get(f.def.id)
		if left is Dictionary:
			for mid in f.pp:
				if (left as Dictionary).has(mid):
					f.pp[mid] = clampi(int(left[mid]), 0, int(f.pp[mid]))
	if first_healthy >= 0:
		s.active[0] = first_healthy
	else:
		# Recovery normally prevents an all-fainted party from entering a fight.
		s.fighter(0).hp = 1
	var elevel := clampi(int(options.get("enemy_level", FREE_LEVEL if not options.has("levels") else 1)), 1, Progression.MAX_LEVEL)
	s.luck = options.has("levels") and not training
	(s.teams[0][s.active[0]] as Fighter).fought = true
	s.seed = int(options.get("seed", 0))
	s.box_room = bool(options.get("box_room", false))
	for st in options.get("stones", []):
		if not s.stones.has(str(st)):
			s.stones.append(str(st))
	var ev: Array = []
	if training:
		s.teams[1].append(Fighter.create(content.get_character(TRAINING_ENCOUNTER), content, 1, 0, s.fighter(0).level))
		ev.append(_ev("send_out", "Training: every move is unlocked. The dummy will not fight back.", {"side": 1, "uid": s.fighter(1).uid}))
	elif route_spar:
		var goku := Fighter.create(content.get_character(ROUTE1_SPARRING_FIGHTER), content, 1, 0, ROUTE1_SPAR_LEVEL, true)
		goku.moves.assign(ROUTE1_SPAR_MOVES)   # the four moves his spar is written around
		goku.pp.clear()
		for mid in goku.moves + goku.special_moves:
			goku.pp[mid] = content.get_move(mid).pp
		s.teams[1].append(goku)
		ev.append(_ev("send_out", "Goku wants to test you!", {"side": 1, "uid": s.fighter(1).uid}))
	elif wild != "":
		s.wild = wild
		s.encounter_id = "wild"
		if s.luck:
			var awake: Array = options.get("awake_stones", [])
			s.awake_stones = s.stones.filter(func(st: String) -> bool: return awake.has(st))
		s.teams[1].append(Fighter.create(content.get_character(wild), content, 1, 0, elevel, false))
		ev.append(_ev("send_out", "A wild %s appears!" % s.fighter(1).def.name, {"side": 1, "uid": s.fighter(1).uid, "wild": true}))
		if s.luck:
			_start_wild_mood(s, str(options.get("wild_mood", "")), ev)
	else:
		var enc := content.get_encounter(encounter_id)
		if enc.mirror:
			CreatorMirror.setup(s, enc, options)   # copies of your team, then the Creator himself
		else:
			var drawn := 0
			for i in enc.enemy_ids.size():
				if enc.enemy_ids[i] == LanternReflection.ID:   # the Lantern Warden's glass copy of one of your heroes
					s.teams[1].append(LanternReflection.copy(s, drawn, i, content))
					drawn += 1
					continue
				s.teams[1].append(Fighter.create(content.get_character(enc.enemy_ids[i]), content, 1, i, elevel, not enc.story_only))
		s.trust = s.trust or enc.trust
		s.trust_yields = enc.yields
		if not s.trust and s.teams[1].all(func(f: Fighter): return f.def.kind == "humanmon"):
			s.enemy_bag = enc.bag.duplicate()
			s.trainer_name = enc.trainer
		if enc.mirror:
			s.trainer_name = CreatorMirror.TRAINER
			s.enemy_bag = CreatorMirror.enemy_bag(bag)
		# Sable is an early optional lesson. Keep the arena version and the
		# Warden's identity, charge cycle, type chart and move power unchanged.
		if encounter_id == "boss" and bool(options.get("sable_warden", false)) and s.fighter(1).def.id == "ink_warden":
			var warden := s.fighter(1)
			warden.max_hp = warden.max_hp * 7 / 8
			warden.hp = warden.max_hp
			warden.atk = warden.atk * 7 / 12
		ev.append(_ev("send_out", _opponent_arrival(s), {"side": 1, "uid": s.fighter(1).uid}))
	ev.append(_ev("send_out", "Go, %s!" % s.fighter(0).def.name, {"side": 0, "uid": s.fighter(0).uid}))
	if not training and wild == "" and not route_spar and content.get_encounter(encounter_id).double:
		DoubleBattle.setup(s, ev)
	if s.tutorial == "transform" and not training:
		_transform_lesson_intro(s, ev)
	if not training and wild == "" and not route_spar and not s.mirror and not s.trust:
		s.special_lesson = bool(options.get("special_lesson", false))
		s.enemy_specials = s.special_lesson or bool(options.get("enemy_specials", false))
		if s.enemy_specials:
			_give_enemy_specials(s)
	return {"state": s, "errors": errors, "events": ev}


## Enemy heroes learn their SPECIAL MOVES at the same levels yours do (ContentDB.ART_LEVELS), 1 use each.
## Like yours, they carry four moves in all (Progression.MOVE_SLOTS): their default four, which holds their newest
## SPECIAL MOVE once they have one. In Jun's lesson his lead knows its first one whatever its level (in place of
## its oldest move).
static func _give_enemy_specials(s: BattleState) -> void:
	for f: Fighter in s.teams[1]:
		if f.def.kind != "humanmon":
			continue
		var four := Progression.default_moveset(f.def, s.content, f.level)
		var ids: Array = s.content.specials_of(f.def.id)
		if s.special_lesson and f.index == 0 and not ids.is_empty() and not four.has(str(ids[0])):
			if four.size() >= Progression.MOVE_SLOTS:
				four.remove_at(0)
			four.append(str(ids[0]))
		f.moves.clear()
		f.arts.clear()
		for mid in four:
			if Progression.is_special_move(f.def, s.content, mid):
				f.arts.append(mid)
			else:
				f.moves.append(mid)
		f.pp.clear()
		for mid in f.moves + f.special_moves + f.arts:
			f.pp[mid] = s.content.get_move(mid).pp


## The SPECIAL MOVE an enemy hero uses this turn, or "". Jun's lesson: his on turn 2. Otherwise one with a use left
## when it would knock your hero out, often when the enemy is low on HP, or now and then (ENEMY_SPECIAL_CHANCE).
static func _enemy_special(state: BattleState, e: Fighter, target: Fighter) -> String:
	if not state.enemy_specials or e.side != 1 or e.charging:
		return ""
	var ready: Array = e.arts.filter(func(mid: String) -> bool: return int(e.pp.get(mid, 0)) > 0)
	if ready.is_empty():
		return ""
	if state.special_lesson:
		return str(ready[0]) if not state.special_lesson_done and state.turn >= SPECIAL_LESSON_TURN else ""
	var best := ""
	var best_dmg := -1
	for mid: String in ready:
		var d := int(damage_against(state.content, e, mid, target)["damage"])
		if d > best_dmg:
			best_dmg = d
			best = mid
	if best_dmg >= target.hp:
		return best
	if e.hp * 100 <= e.max_hp * ENEMY_SPECIAL_LOW_HP and chance_roll(state, e, "ai_special_low", 50):
		return best
	if state.turn >= 2 and chance_roll(state, e, "ai_special", ENEMY_SPECIAL_CHANCE):
		return best
	return ""


## Jun's first fight teaches TRANSFORM (RivalScenes): his shard wakes the gauntlet, and the battle screen
## points at SPECIAL > TRANSFORM until you use it. The first one is free (transform_cost_now).
static func _transform_lesson_intro(s: BattleState, ev: Array) -> void:
	ev.append(_ev("lesson", "(Jun's shard flares cold white... and the Stones on your gauntlet answer with a warm pulse!)", {"lesson": "transform"}))
	if can_transform_now(s):
		ev.append(_ev("tip", "Tip: Your Stones are lending %s their power. Open SPECIAL and pick TRANSFORM! This first one is free." % s.fighter(0).def.name, {}))
	else:
		ev.append(_ev("tip", "Tip: A hero with a second form can TRANSFORM. Send one out with TEAM, then open SPECIAL.", {}))


## The Transform lesson is still waiting for you to transform.
static func transform_lesson_open(s: BattleState) -> bool:
	return s != null and s.tutorial == "transform" and not s.training and not s.tutorial_transformed and s.result == ""


static func can_transform_now(s: BattleState) -> bool:
	var f := s.fighter(0)
	return f.def.transform_name != "" and f.def.sheet_transform != "" and not f.transformed


# ------------------------------------------------------------------ damage

## Pure damage maths. Returns {"damage", "effect", "same_stone"}.
## Pure damage maths (see the top of this file). Returns {"damage", "effect", "same_stone", "crit"}.
## level = the attacker's level; roll = 85..100 (percent); crit = a critical hit.
static func compute(power: int, atk: int, def: int, move_stone: String, user_stone: String,
		target_stone: String, guarding: bool, transformed: bool = false, level: int = FREE_LEVEL,
		roll: int = 100, crit: bool = false) -> Dictionary:
	var eff := Stones.effect(move_stone, target_stone)
	var m := Stones.multiplier(eff)
	var dmg := (2 * level / 5 + 2) * power * atk / maxi(1, def) / 50 + 2
	if crit:
		dmg = dmg * 3 / 2
	dmg = dmg * clampi(roll, 1, 100) / 100
	var same := move_stone != Stones.NEUTRAL and move_stone == user_stone
	if same:
		dmg = dmg * 3 / 2
	dmg = dmg * m.x / m.y
	if transformed:
		dmg = dmg * 3 / 2
	if guarding:
		dmg = dmg / 2
	return {"damage": maxi(dmg, 1), "effect": eff, "same_stone": same, "crit": crit}


## The expected damage (no crit, a full 100% roll): what the enemy AI and previews use.
static func damage_against(content: ContentDB, attacker: Fighter, move_id: String, target: Fighter, roll: int = 100, crit: bool = false, ultimate := false) -> Dictionary:
	var m := content.get_move(move_id)
	if m.heal > 0:
		return {"damage": 0, "effect": Stones.NORMAL, "same_stone": false, "crit": false}
	var atk := Fighter.staged(attacker.atk, attacker.stage_of("atk"))
	var defense := Fighter.staged(target.def_stat, target.stage_of("def"))
	var power := m.power * 3 / 2 if ultimate else m.power
	return compute(power, maxi(1, atk / 2) if attacker.status == "burn" else atk, defense, m.stone, attacker.stone(), target.stone(), target.guarding,
		attacker.transformed, attacker.level, roll, crit)


## The luck for one attack, from the battle seed: {"roll": 85..100, "crit": bool}. Free mode: {100, false}.
static func chance_roll(state: BattleState, actor: Fighter, salt: String, percent: int) -> bool:
	if percent >= 100:
		return true
	if not state.luck or percent <= 0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([state.seed, state.turn, actor.uid, salt, state.hits])
	return rng.randi_range(1, 100) <= percent


static func attack_luck(state: BattleState, actor: Fighter, salt: String) -> Dictionary:
	if not state.luck:
		return {"roll": 100, "crit": false}
	var r := RandomNumberGenerator.new()
	r.seed = hash([state.seed, state.turn, actor.uid, salt, state.hits])
	state.hits += 1
	return {"roll": r.randi_range(ROLL_MIN, 100), "crit": r.randi_range(1, CRIT_CHANCE) == 1}


# ------------------------------------------------------------------ choices

## The FIGHT menu: [{"move": MoveDef, "pp": int, "enabled": bool}]. Shows Wild Swing only when every move is used up.
## as_transformed: show what the moves become in the form (FIGHT after SPECIAL > TRANSFORM, before it happens).
static func move_options(state: BattleState, as_transformed := false) -> Array:
	var f := state.fighter(0)
	var out: Array = []
	if not state.training and f.out_of_moves():
		out.append({"move": state.content.get_move(MoveDef.WILD_SWING), "pp": -1, "enabled": true})
		return out
	for mid in f.moves:
		var o := {"move": state.content.get_move(mid), "pp": int(f.pp[mid]), "enabled": (state.training or int(f.pp[mid]) > 0)}
		var up := state.content.form_move(f.def.id, mid, f.transformed or as_transformed)
		if up != mid:
			o["as"] = state.content.get_move(up)   # shown in FIGHT while transformed; the button still sends mid
		out.append(o)
	return out


## Block (and Counter) can't be used two turns in a row.
static func can_guard(state: BattleState) -> bool:
	return state.fighter(0).last_guard_turn != state.turn - 1


## After a Dodge, wait this many turns before dodging again.
const DODGE_REST := 3
const GUARD_STYLES := ["block", "dodge", "counter"]
const GUARD_INFO := {
	"block": "Take half damage this turn. Not two turns in a row.",
	"dodge": "Take NO damage this turn, but only if you are faster than the enemy. Then rest 3 turns.",
	"counter": "Take the full hit, then hit back with half of the damage you took. Not two turns in a row.",
}


## The GUARD menu: [{"style", "name", "enabled", "reason", "info"}].
static func guard_options(state: BattleState) -> Array:
	var out: Array = []
	for st in GUARD_STYLES:
		var reason := check_action(state, {"kind": "guard", "style": st})
		out.append({"style": st, "name": str(st).to_upper(), "enabled": reason == "", "reason": reason, "info": GUARD_INFO[st]})
	return out


## The form's extra stats as menu text: ", DEF +1, SPD +1" ("" when it has none).
static func form_perk_text(content: ContentDB, hero_id: String) -> String:
	var perks: Dictionary = content.transform_of(hero_id).get("stats", {})
	var t := ""
	for stat_id in ["atk", "def", "spd"]:
		var n := int(perks.get(stat_id, 0))
		if n != 0:
			t += ", %s %s%d" % [stat_id.to_upper(), "+" if n > 0 else "", n]
	return t


## What Transform costs right now: nothing in training or the first time in a Transform lesson.
static func transform_cost_now(state: BattleState, f: Fighter) -> int:
	if state.training or (state.tutorial == "transform" and not state.tutorial_transformed):
		return 0
	return transform_cost(f)


static func transform_cost(f: Fighter) -> int:
	return (2 * f.max_hp * TRANSFORM_COST_PERCENT + 100) / 200   # round half up


## The SPECIAL menu: [{"id", "name", "enabled", "reason", "info"}].
static func scan_problem(state: BattleState, side: int) -> String:
	if state.training or not state.specials.has("scan"):
		return "SCAN is unavailable here."
	if state.phase != "choose" or state.result != "":
		return "Wait until you can choose an action."
	return "SCAN has already been used." if state.scan_used[side] else ""


static func scan(state: BattleState, side := 0) -> Array:
	var reason := scan_problem(state, side)
	if reason != "":
		return [_ev("error", reason, {})]
	state.scan_used[side] = true
	var foe := state.fighter(1 - side)
	var weak_to: Array[String] = []
	var strong_against: Array[String] = []
	for stone in Stones.WHEEL:
		if Stones.effect(stone, foe.stone()) == Stones.SUPER:
			weak_to.append(Stones.display_name(stone))
		if Stones.effect(foe.stone(), stone) == Stones.SUPER:
			strong_against.append(Stones.display_name(stone))
	return [_ev("scan", "", {"side": foe.side, "index": foe.index, "uid": foe.uid,
		"weak_to": weak_to, "strong_against": strong_against})]


static func ultimate_enabled(state: BattleState, fighter: Fighter) -> bool:
	return not state.training and state.specials.has("ultimate") and fighter.side == 0 and fighter.def.ultimate != ""


static func teamup_options(state: BattleState) -> Array:
	return team_options(state).filter(func(option: Dictionary): return bool(option["enabled"]))


static func _teamup_problem(state: BattleState) -> String:
	if state.training or not state.specials.has("teamup"):
		return "TEAM-UP is unavailable here."
	if state.teamup_used:
		return "TEAM-UP has already been used."
	if teamup_options(state).is_empty():
		return "You need a healthy benched partner."
	return ""


static func special_options(state: BattleState) -> Array:
	var out: Array = []
	var f := state.fighter(0)
	if f.def.special_group != "jutsu" or f.def.transform_name != "":
		var reason := check_action(state, {"kind": "transform"})
		var info := "Costs %d HP. Attack x1.5%s for the rest of the battle, and you still attack this turn. Once per battle." % [transform_cost_now(state, f), form_perk_text(state.content, f.def.id)]
		if f.def.transform_name != "":
			info = ("Becomes %s. " % f.def.transform_name) + info
		var name := "TRANSFORM"
		if state.training:
			name = "RESET FORM" if f.transformed else name
			info = "Return to the base look." if f.transformed else "Try %s with no HP cost. Reset the form here anytime." % f.def.transform_name
		out.append({"id": "transform", "name": name, "enabled": reason == "", "reason": reason, "info": info})
	if not f.def.special_moves.is_empty():
		if f.def.special_group == "batmobile":
			out.append({"id": "batmobile", "name": "BATMOBILE", "enabled": true, "reason": "", "info": "Deploy the Batmobile for one attack. Arkham Batman stays your fighter."})
		else:
			var info := "Use a signature technique. It has its own PP."
			if f.def.transform_name == "" or f.def.sheet_transform == "":
				info += " %s has no alternate form." % f.def.name
			out.append({"id": "jutsu", "name": "JUTSU", "enabled": true, "reason": "", "info": info})
	if not f.arts.is_empty():
		var n := f.arts.size()
		var left := 0
		for mid in f.arts:
			left += 1 if state.training or int(f.pp.get(mid, 0)) > 0 else 0
		out.append({"id": "arts", "name": "SPECIAL MOVES", "enabled": true, "reason": "",
			"info": ("%s's %s. Each has 1 use, and only healing your team gives it back (%d ready now)."
				if state.pp_carries else "%s's %s. Each one can be used once per battle (%d ready now).") % [f.def.name, "deadly signature attack" if n == 1 else "%d deadly signature attacks" % n, left]})
	if state.specials.has("scan") and not state.training:
		var reason := scan_problem(state, 0)
		out.append({"id": "scan", "name": "SCAN", "enabled": reason == "", "reason": reason,
			"info": "Inspect the opponent once per battle. Does not spend your turn."})
	if check_action(state, {"kind": "ultimate"}) == "":
		var move := state.content.get_move(f.def.ultimate)
		out.append({"id": "ultimate", "name": "ULTIMATE", "enabled": true, "reason": "",
			"info": "%s at 1.5× power. Uses your full meter and no PP." % move.full_name})
	if state.specials.has("teamup") and not state.training:
		var reason := _teamup_problem(state)
		out.append({"id": "teamup", "name": "TEAM-UP", "enabled": reason == "", "reason": reason,
			"info": "Once per battle, attack together with a healthy partner."})
	if rewind_offered(state):
		var reason := rewind_problem(state)
		out.append({"id": "rewind", "name": "REWIND", "enabled": reason == "", "reason": reason,
			"info": "Undo the last turn. Everything comes back. Once per battle."})
	return out


# ------------------------------------------------------------------ REWIND

## REWIND is the Clock Warden's power, earned when you beat it (flag clock_warden_defeated, see
## Progression.battle_options). Once per battle, the player winds the whole field back to the start of the last turn
## and chooses again. It is a free action: the opponent doesn't move. Luck is wound back too, so the same choice gives
## the same result; the point is to try something else. Off in training and in Valgrim's storm lesson (a story loss).
static func rewind_offered(state: BattleState) -> bool:
	return state.specials.has("rewind") and not state.training and not is_storm_lesson(state)


static func rewind_problem(state: BattleState) -> String:
	if not state.specials.has("rewind"):
		return "Beat the Clock Warden to earn REWIND."
	if state.training:
		return "REWIND is off in training."
	if is_storm_lesson(state):
		return "Nothing can rewind Valgrim's storm."
	if state.result != "" or state.phase not in ["choose", "replace"]:
		return "Not now."
	if state.rewind_used:
		return "REWIND is used up for this battle."
	if state.rewind_point == null:
		return "No turn to rewind yet."
	return ""


## Saved at the start of every turn while REWIND is still unused.
static func _save_rewind_point(state: BattleState) -> void:
	if rewind_offered(state) and not state.rewind_used:
		state.rewind_point = state.clone()


static func use_rewind(state: BattleState) -> Array:
	var problem := rewind_problem(state)
	if problem != "":
		return [_ev("error", problem, {})]
	var past := state.rewind_point
	var before := {}
	for side in 2:
		for f: Fighter in state.teams[side]:
			before[f.uid] = f.hp
	state.restore(past)
	state.rewind_used = true
	state.rewind_point = null
	var hp := {}
	for side in 2:
		for f: Fighter in state.teams[side]:
			hp[f.uid] = f.hp
	return [
		_ev("rewind_time", "REWIND! Time winds backwards...", {"hp_before": before, "hp_after": hp, "turn": state.turn}),
		_ev("tip", "The last turn never happened. Same moment, new choice: the same move gives the same result, so try something else!", {}),
	]


## Extra attacks spend their own PP and share standard attack ordering/damage.
static func special_move_options(state: BattleState) -> Array:
	var out: Array = []
	var f := state.fighter(0)
	for i in f.def.special_moves.size():
		var mid: String = f.def.special_moves[i]
		var reason := check_action(state, {"kind": "special_move", "move": mid})
		out.append({"move": state.content.get_move(mid), "pp": int(f.pp.get(mid, 0)), "level": f.def.special_move_level(i), "unlocked": f.special_moves.has(mid), "enabled": reason.is_empty(), "reason": reason})
	return out


## SPECIAL MOVES: [{"move", "pp", "level", "unlocked", "enabled", "reason"}] for the hero out now: the ones among its
## four moves (Training and free mode: all of them).
static func art_options(state: BattleState) -> Array:
	var out: Array = []
	var f := state.fighter(0)
	var ids: Array = state.content.specials_of(f.def.id)
	for i in ids.size():
		var mid := str(ids[i])
		if not f.arts.has(mid):
			continue
		var reason := check_action(state, {"kind": "art", "move": mid})
		out.append({"move": state.content.get_move(mid), "pp": int(f.pp.get(mid, 0)), "level": ContentDB.art_level(i),
			"unlocked": f.arts.has(mid), "enabled": reason.is_empty(), "reason": reason})
	return out


static func is_art(mid: String) -> bool:
	return mid.begins_with("art_")


## Can an Ether refill this move? Not SPECIAL MOVES or a shinobi's signature JUTSU: those 1-use moves only come
## back when the team is healed (owner, 2026-12-20).
static func ether_can_refill(f: Fighter, mid: String) -> bool:
	return not is_art(mid) and not (f.def.special_group == "jutsu" and f.def.special_moves.has(mid))


static func is_route1_spar(state: BattleState) -> bool:
	return state.encounter_id == ROUTE1_SPAR and not state.training


static func is_storm_lesson(state: BattleState) -> bool:
	return state != null and state.encounter_id == STORM_LESSON and not state.training


## Valgrim's move for this turn in the lesson.
static func storm_lesson_move(turn: int) -> String:
	return STORM_LESSON_MOVES[clampi(turn - 1, 0, STORM_LESSON_MOVES.size() - 1)]


## The ITEMS menu: [{"item": ItemDef, "count": int}] for everything left in the bag (data order).
static func item_options(state: BattleState) -> Array:
	var out: Array = []
	for iid in state.content.items:
		if int(state.bag.get(iid, 0)) > 0:
			out.append({"item": state.content.items[iid], "count": int(state.bag[iid])})
	return out


## Who an item can be used on: [{"index", "fighter", "enabled", "reason"}].
static func item_targets(state: BattleState, item_id: String) -> Array:
	var out: Array = []
	var it := state.content.get_item(item_id)
	for f in state.teams[0]:
		var ff: Fighter = f
		var reason := _item_target_problem(state, it, ff)
		out.append({"index": ff.index, "fighter": ff, "enabled": reason == "", "reason": reason})
	return out


static func _item_target_problem(state: BattleState, it: ItemDef, f: Fighter) -> String:
	match it.kind:
		"heal":
			if not f.alive():
				return "knocked out"
			if f.hp >= f.max_hp and (not it.restore_all or f.status == ""):
				return "HP is full"
		"revive":
			if f.alive():
				return "not knocked out"
		"tonic":
			if f.index != state.active[0] or not f.alive():
				return "only the fighter out now"
			if f.stage_of(it.stat) >= 6:
				return "%s won't go any higher!" % it.stat.to_upper()
		"cure":
			if not f.alive():
				return "knocked out"
			if f.status == "":
				return "nothing to cure"
			if it.status != "any" and f.status != it.status:
				return {"burn": "not burned", "stun": "not stunned", "sleep": "not asleep"}.get(it.status, "nothing to cure")
		"restore_uses":
			if f.index != state.active[0]:
				return "not out now"
			var any_used := false
			for mid in f.pp:
				if ether_can_refill(f, mid) and int(f.pp[mid]) < state.content.get_move(mid).pp:
					any_used = true
			if not any_used:
				return "uses are full"
	return ""


## The TEAM menu: [{"index", "fighter", "enabled", "reason"}].
static func team_options(state: BattleState) -> Array:
	var out: Array = []
	for f in state.teams[0]:
		var ff: Fighter = f
		var reason := ""
		if ff.index == state.active[0]:
			reason = "out now"
		elif not ff.alive():
			reason = "knocked out"
		out.append({"index": ff.index, "fighter": ff, "enabled": reason == "", "reason": reason})
	return out


## "" if the action is allowed, otherwise a plain-language reason.
static func check_action(state: BattleState, action: Dictionary) -> String:
	if str(action.get("kind", "")) == "rewind":
		return rewind_problem(state)
	if state.phase != "choose":
		return "Not your turn to choose an action."
	var f := state.fighter(0)
	match str(action.get("kind", "")):
		"move":
			var mid := str(action.get("move", ""))
			if mid == MoveDef.WILD_SWING:
				return "" if not state.training and f.out_of_moves() else "Wild Swing is only for when every move is used up."
			if not f.moves.has(mid):
				return "%s doesn't know that move." % f.def.name
			if not state.training and int(f.pp[mid]) <= 0:
				return "%s has no uses left." % state.content.get_move(mid).name
			return ""
		"special_move":
			var mid := str(action.get("move", ""))
			var i := f.def.special_moves.find(mid)
			if i < 0:
				return "%s doesn't have that Special attack." % f.def.name
			var m := state.content.get_move(mid)
			if not f.special_moves.has(mid):
				return "%s unlocks at level %d." % [m.name, f.def.special_move_level(i)]
			if not state.training and int(f.pp[mid]) <= 0:
				return "%s has no uses left." % m.name
			return ""
		"art":
			var mid := str(action.get("move", ""))
			var ids: Array = state.content.specials_of(f.def.id)
			var i := ids.find(mid)
			if i < 0:
				return "%s doesn't have that SPECIAL MOVE." % f.def.name
			var m := state.content.get_move(mid)
			if not f.arts.has(mid):
				if f.level >= ContentDB.art_level(i):
					return "%s isn't one of %s's %d moves." % [m.name, f.def.name, Progression.MOVE_SLOTS]
				return "%s unlocks at level %d." % [m.name, ContentDB.art_level(i)]
			if not state.training and int(f.pp.get(mid, 0)) <= 0:
				return ("%s is used up. Heal your team to get it back." if state.pp_carries else "%s is used up for this battle.") % m.name
			return ""
		"guard":
			var style := str(action.get("style", "block"))
			if not GUARD_STYLES.has(style):
				return "Unknown guard."
			if not f.knows_guard(style):
				return "%s unlocks at level %d." % [style.capitalize(), Progression.guard_level(style)]
			if style == "dodge":
				if state.turn - f.last_dodge_turn <= DODGE_REST:
					return "Dodge needs a rest (%d more turn%s)." % [DODGE_REST - (state.turn - f.last_dodge_turn) + 1, "" if DODGE_REST - (state.turn - f.last_dodge_turn) + 1 == 1 else "s"]
				var foe := state.fighter(1)
				if f.effective_speed() <= foe.effective_speed():
					return "Too slow to dodge %s (needs more SPD than %d)." % [foe.def.name, foe.effective_speed()]
				return ""
			return "" if can_guard(state) else "Can't %s two turns in a row." % style.capitalize()
		"teamup":
			var problem := _teamup_problem(state)
			if problem != "":
				return problem
			var index := int(action.get("to", -1))
			if not teamup_options(state).any(func(option: Dictionary): return int(option["index"]) == index):
				return "Pick a healthy benched partner."
			return ""
		"ultimate":
			if not ultimate_enabled(state, f):
				return "ULTIMATE is unavailable here."
			return "" if f.ultimate_meter == ULTIMATE_MAX else "The ULTIMATE meter is still charging."
		"transform":
			if f.def.transform_name == "" or f.def.sheet_transform == "":
				return "%s can't transform. No alternate form is available." % f.def.name
			if not state.specials.has("transform"):
				return "Transform isn't unlocked yet."
			if state.training:
				return ""
			if f.transformed:
				return "%s has already transformed." % f.def.name
			if f.hp <= transform_cost_now(state, f):
				return "Not enough HP to transform (needs more than %d)." % transform_cost_now(state, f)
			if action.has("move"):
				# TRANSFORM rides along with an attack: the move is checked like a normal FIGHT pick
				return check_action(state, {"kind": "move", "move": action["move"]})
			return ""
		"item":
			var iid := str(action.get("item", ""))
			if not state.content.items.has(iid):
				return "Unknown item."
			var it := state.content.get_item(iid)
			if int(state.bag.get(iid, 0)) <= 0:
				return "You don't have any %s left." % it.name
			var ti := int(action.get("target", -1))
			if ti < 0 or ti >= state.teams[0].size():
				return "Pick who to use it on."
			var tf: Fighter = state.teams[0][ti]
			var problem := _item_target_problem(state, it, tf)
			if problem != "":
				return "Can't use %s on %s (%s)." % [it.name, tf.def.name, problem]
			if it.kind == "restore_uses":
				var mid := str(action.get("move", ""))
				if not tf.pp.has(mid) or not ether_can_refill(tf, mid):
					return "Pick one of %s's moves." % tf.def.name
				if int(tf.pp[mid]) >= state.content.get_move(mid).pp:
					return "%s still has all its uses." % state.content.get_move(mid).name
			return ""
		"catch":
			return catch_problem(state, str(action.get("stone", "")))
		"switch":
			var i := int(action.get("to", -1))
			if i < 0 or i >= state.teams[0].size():
				return "Pick someone from your team."
			if i == state.active[0]:
				return "%s is already fighting." % f.def.name
			if not (state.teams[0][i] as Fighter).alive():
				return "%s is knocked out." % (state.teams[0][i] as Fighter).def.name
			return ""
	return "Unknown action."


## What the enemy will do this turn. Simple and predictable:
## a boss alternates normal attacks with "gather power" + big attack; otherwise use the move that hurts most.
static func enemy_action(state: BattleState) -> Dictionary:
	var e := state.fighter(1)
	if state.mirror:
		return CreatorMirror.enemy_action(state)
	if is_storm_lesson(state):
		return {"kind": "move", "move": storm_lesson_move(state.turn)}
	if is_route1_spar(state):
		# Start with a measured opener, teach the charge tell, then fight normally.
		if e.charging:
			return {"kind": "move", "move": "kamehameha", "charged": true}
		if state.turn == 1:
			return {"kind": "move", "move": "instant_transmission_strike"}
		if state.turn % 5 == 2:
			return {"kind": "charge"}
		return {"kind": "move", "move": "ki_blast_volley" if state.turn % 2 == 0 else "meteor_rush"}
	if e.def.kind == "boss":
		if e.charging:
			return {"kind": "move", "move": e.def.charge_move, "charged": true}
		var every := e.def.charge_every
		if e.def.charge_every_hurt >= 2 and not e.phases_used.is_empty():
			every = e.def.charge_every_hurt   # the Lantern Warden's cracked glass: it draws more often
		if state.turn % every == 0:
			return {"kind": "charge"}
		if e.def.echo:
			var copy := echo_move(state)
			if copy != "":
				return {"kind": "move", "move": copy, "echo": true}
	var target := state.fighter(0)
	var special := _enemy_special(state, e, target)
	if special != "":
		return {"kind": "move", "move": special}
	if state.trainer_name != "":
		var finish := _priority_finisher(state, e, target)
		if finish != "":
			return {"kind": "move", "move": finish}
		var response := _trainer_support(state, e, target)
		if not response.is_empty():
			return response
	var best := ""
	var best_score := -1
	var status_move := ""
	var status_score := -1
	var tactical := state.wild.is_empty() and (e.def.kind in ["humanmon","boss"] or state.encounter_id in ["route1_mara","route1_kenji"])
	for mid in e.moves:
		var move := state.content.get_move(mid)
		if move.heal > 0:
			continue
		if tactical and move.status == "sleep" and target.status != "":
			continue
		var recipient := e if move.effect_target == "self" else target
		var stage := recipient.stage_of(move.stat)
		if move.stages > 0 and move.effect_target == "self" and stage == 6:
			continue
		var damage := int(damage_against(state.content, e, mid, target)["damage"])
		var score := damage * (move.accuracy if tactical and state.luck else 100)
		if tactical and move.stat != "" and stage != 6 * signi(move.stages):
			var early_raise := move.stages > 0 and state.turn <= 4 and e.hp * 2 > e.max_hp
			if state.luck or move.chance >= 100:
				score += damage * move.chance / (3 if early_raise else 6)
		if score > best_score:
			best_score = score
			best = mid
		if not move.status.is_empty() and score > status_score:
			status_score = score
			status_move = mid
	if tactical and target.status.is_empty() and status_score * 100 >= best_score * 85 and chance_roll(state, e, "ai_status", 30):
		best = status_move
	return {"kind": "move", "move": best if best != "" else MoveDef.WILD_SWING}


## The Echo Warden's copy of your last FIGHT move ("" when there is nothing it can throw back: no move yet, a heal,
## a SPECIAL MOVE or an ULTIMATE).
static func echo_move(state: BattleState) -> String:
	var mid := state.echo_last
	if mid == "" or not state.content.moves.has(mid) or is_art(mid):
		return ""
	return mid if state.content.get_move(mid).heal == 0 else ""


static func _priority_finisher(state: BattleState, actor: Fighter, target: Fighter) -> String:
	var best := ""
	var priority := 0
	for mid in actor.moves:
		var move := state.content.get_move(mid)
		if move.priority > priority and int(damage_against(state.content, actor, mid, target, ROLL_MIN if state.luck else 100)["damage"]) >= target.hp:
			best = mid
			priority = move.priority
	return best


static func _trainer_support(state: BattleState, actor: Fighter, target: Fighter) -> Dictionary:
	if not actor.alive():
		return {}
	if actor.hp * 10 < actor.max_hp * 3 and target.hp * 5 > target.max_hp and not state.trainer_healed.has(actor.uid):
		for id in state.enemy_bag:
			if int(state.enemy_bag[id]) > 0 and state.content.get_item(id).kind == "heal":
				return {"kind": "item", "item": id, "target": actor.index, "side": 1}
	if actor.hp * 10 < actor.max_hp * 3 and target.hp * 5 > target.max_hp and actor.heal_moves_used < 2:
		for mid in actor.moves:
			if state.content.get_move(mid).heal > 0 and int(actor.pp.get(mid, 0)) > 0:
				return {"kind": "move", "move": mid}
	if not state.trainer_switched and Stones.effect(target.stone(), actor.stone()) == Stones.SUPER:
		for teammate: Fighter in state.teams[1]:
			if teammate != actor and teammate.alive() and teammate.hp * 2 >= teammate.max_hp and Stones.effect(target.stone(), teammate.stone()) != Stones.SUPER:
				return {"kind": "switch", "to": teammate.index}
	return {}


# ------------------------------------------------------------------ the turn

## Plays one whole turn. Returns the list of messages/events in order.
static func take_turn(state: BattleState, action: Dictionary) -> Array:
	if str(action.get("kind", "")) == "rewind":
		return use_rewind(state)
	if state.double:
		# a double battle is played by DoubleBattle; one action here is for the hero acting now, the other
		# hero takes the autopilot's best move
		var acts: Array = [{}, {}]
		var slot := maxi(0, (state.slots[0] as Array).find(state.active[0]))
		acts[slot] = action
		return DoubleBattle.take_turn(state, acts)
	var ev: Array = []
	var err := check_action(state, action)
	if err != "":
		ev.append(_ev("error", err, {}))
		return ev
	_save_rewind_point(state)
	var opposing := state.fighter(1)
	var hp_before := opposing.hp
	var enemy_plan := {} if state.training else enemy_action(state)
	for side in 2:
		for f in state.teams[side]:
			(f as Fighter).guarding = false
			(f as Fighter).dodging = false
			(f as Fighter).countering = false
	var kind := str(action["kind"])
	if kind == "ultimate":
		action = {"kind": "ultimate", "move": state.fighter(0).def.ultimate}
	# 1. Switch first.
	if kind == "switch":
		var old := state.fighter(0)
		old.stages.clear()
		state.active[0] = int(action["to"])
		var nf := state.fighter(0)
		nf.fought = true
		ev.append(_ev("switch", "Come back, %s! Go, %s!" % [old.def.name, nf.def.name], {"side": 0, "uid": nf.uid, "out": old.uid}))
	if str(enemy_plan.get("kind", "")) == "switch":
		var old := state.fighter(1)
		old.stages.clear()
		state.active[1] = int(enemy_plan["to"])
		state.trainer_switched = true
		var next := state.fighter(1)
		ev.append(_ev("switch", _opponent_arrival(state), {"side": 1, "uid": next.uid, "out": old.uid}))
	if kind == "item":
		_use_item(state, action, ev)
	if str(enemy_plan.get("kind", "")) == "item":
		state.trainer_healed.append(state.fighter(1).uid)
		_use_item(state, enemy_plan, ev)
	if kind == "catch":
		if _try_catch(state, str(action["stone"]), ev):
			state.turn += 1
			return ev   # caught: the battle ends before anyone attacks
	if kind == "transform" and _can_act_through_sleep(state.fighter(0), ev):
		var tf := state.fighter(0)
		var cost := transform_cost_now(state, tf)
		var lesson := state.tutorial == "transform" and not state.training and not state.tutorial_transformed
		tf.hp -= cost
		tf.transformed = not tf.transformed if state.training else true
		if lesson:
			state.tutorial_transformed = true
		var form := tf.def.transform_name if tf.transformed else "Base Form"
		var msg := "%s transforms! %s!" % [tf.def.name, form] if tf.transformed else "%s returned to base form." % tf.def.name
		ev.append(_ev("transform", msg, {"side": 0, "uid": tf.uid, "hp_after": tf.hp, "cost": cost, "form": form,
			"title": str(state.content.transform_of(tf.def.id).get("title", ""))}))
		if tf.transformed:
			# The form's own stats (data/moves/hero_new_moves.json hero_transforms).
			var perks: Dictionary = state.content.transform_of(tf.def.id).get("stats", {})
			for stat_id in ["atk", "def", "spd"]:
				if perks.has(stat_id) and int(perks[stat_id]) != 0:
					_change_stage(tf, stat_id, int(perks[stat_id]), ev)
		if not state.training:
			var paid := "The Stone paid for it this time." if lesson else "It cost %d HP." % cost
			ev.append(_ev("transform_info", "%s %s's attack is way up for the rest of the battle!" % [paid, tf.def.name], {}))
		if lesson:
			var perks := form_perk_text(state.content, tf.def.id).trim_prefix(", ")
			if perks != "":
				ev.append(_ev("tip", "Tip: %s also brings its own power: %s." % [tf.def.transform_name, perks], {}))
			ev.append(_ev("tip", "Tip: From now on TRANSFORM costs %d%% of max HP and works once per battle. You still attack the same turn." % TRANSFORM_COST_PERCENT, {}))
		if action.has("move") and not state.training:
			kind = "move"   # the form strikes right away with the move picked alongside TRANSFORM
	# 2. Guard next.
	if kind == "guard" and _can_act_through_sleep(state.fighter(0), ev):
		var g := state.fighter(0)
		match str(action.get("style", "block")):
			"dodge":
				g.dodging = true
				g.last_dodge_turn = state.turn
				ev.append(_ev("guard", "%s gets ready to dodge!" % g.def.name, {"side": 0, "uid": g.uid, "style": "dodge"}))
			"counter":
				g.countering = true
				g.last_guard_turn = state.turn
				ev.append(_ev("guard", "%s gets ready to counter!" % g.def.name, {"side": 0, "uid": g.uid, "style": "counter"}))
			_:
				g.guarding = true
				g.last_guard_turn = state.turn
				ev.append(_ev("guard", "%s is guarding! Damage is cut in half this turn." % g.def.name, {"side": 0, "uid": g.uid, "style": "block"}))
	if str(enemy_plan.get("kind", "")) == "guard" and _can_act_through_sleep(state.fighter(1), ev):
		var eg := state.fighter(1)
		eg.guarding = true
		eg.last_guard_turn = state.turn
		ev.append(_ev("guard", "%s is guarding! Damage is cut in half this turn." % eg.def.name, {"side": 1, "uid": eg.uid, "style": "block"}))
	if kind in ["move", "special_move"]:
		var tech := state.content.get_move(str(action["move"]))
		var actor := state.fighter(0)
		# Defensive jutsu prime the existing one-turn stance before the speed
		# comparison, so slower protectors can use them against fast opponents.
		if (actor.status != "sleep" or actor.sleep_turns == 0) and tech.turn_trait == "brace":
			actor.guarding = true
			actor.last_guard_turn = state.turn
		elif (actor.status != "sleep" or actor.sleep_turns == 0) and tech.turn_trait == "counter":
			actor.countering = true
			actor.last_guard_turn = state.turn

	# The Echo Warden remembers the FIGHT move you pick: next turn it throws it back, and picking it twice in a row
	# means it saw it coming (half damage).
	var echo_used := str(action.get("move", "")) if kind == "move" else ""
	state.echo_repeat = echo_used != "" and echo_used == state.echo_last
	# 3. Attacks, faster first.
	var order: Array = []
	if kind in ["move", "special_move", "art", "ultimate", "teamup"]:
		order.append({"side": 0, "fighter": state.fighter(0), "plan": action})
	if not state.training and str(enemy_plan.get("kind")) in ["move", "charge", "ultimate"]:
		order.append({"side": 1, "fighter": state.fighter(1), "plan": enemy_plan})
	if order.size() == 2:
		var p: Fighter = order[0]["fighter"]
		var e: Fighter = order[1]["fighter"]
		var player_priority := 0 if kind == "teamup" else state.content.get_move(str(action["move"])).priority
		var enemy_priority := 0
		if enemy_plan["kind"] in ["move", "ultimate"]:
			enemy_priority = state.content.get_move(str(enemy_plan["move"])).priority
		if enemy_priority > player_priority or (enemy_priority == player_priority and e.effective_speed() > p.effective_speed()):
			order.reverse()
	for entry in order:
		var actor: Fighter = entry["fighter"]
		if not actor.alive() or state.result != "":
			continue
		var plan: Dictionary = entry["plan"]
		if not _can_act_through_sleep(actor, ev):
			continue
		if str(plan["kind"]) == "charge":
			actor.charging = true
			ev.append(_ev("charge", "%s is gathering power!" % actor.def.name, {"side": actor.side, "uid": actor.uid}))
			ev.append(_ev("tip", "A huge attack is coming next turn. Tip: GUARD to take half damage!", {}))
			continue
		var target := state.fighter(1 - actor.side)
		if not target.alive():
			continue
		if bool(plan.get("echo", false)):
			ev.append(_ev("phase", "The %s throws your %s back at you!" % [actor.def.name, state.content.get_move(str(plan["move"])).full_name],
				{"side": actor.side, "uid": actor.uid}))
		if plan["kind"] == "teamup":
			_use_teamup(state, actor, state.teams[0][int(plan["to"])], target, ev)
		else:
			_use_move(state, actor, str(plan["move"]), target, bool(plan.get("charged", false)), ev, plan["kind"] == "ultimate")
	state.echo_last = echo_used
	if state.mirror:
		CreatorMirror.hand(state, ev)   # the Creator's own pen: Final Draft every 5th turn while his copies fight
	# 4. Knock-outs, next fighters, end of battle.
	if not state.training:
		for side in 2:
			var f := state.fighter(side)
			if f.alive() and f.status == "burn":
				var lost := mini(f.hp, maxi(1, f.max_hp / 16))
				f.hp -= lost
				ev.append(_ev("burn", "%s lost %d HP to burn." % [f.def.name, lost], {"uid":f.uid, "side":side, "hp_after":f.hp, "hp_lost":lost}))
				if _trust_surrender(state, f, ev):
					continue
				if not f.alive():
					ev.append(_ev("ko", "%s was knocked out!" % f.def.name, {"side":side, "uid":f.uid}))
		_check_phases(state, opposing, hp_before, ev)
		_rewind(state, opposing, hp_before, ev)
		_fade(state, ev)
		_after_attacks(state, ev)
		for team: Array in state.teams:
			for f: Fighter in team:
				if not f.alive() or state.result != "":
					f.status = ""
					f.sleep_turns = 0
					f.stages.clear()
				if state.result != "":
					f.ultimate_meter = 0
	if state.turn == 2 and transform_lesson_open(state) and can_transform_now(state):
		ev.append(_ev("tip", "Tip: Your gauntlet is still glowing. Open SPECIAL and pick TRANSFORM!", {}))
	state.turn += 1
	return ev


# ------------------------------------------------------------------ wild moods

static func _start_wild_mood(state: BattleState, mood: String, ev: Array) -> void:
	var foe := state.fighter(1)
	match mood:
		"shy":
			state.wild_mood = mood
		"proud":
			state.wild_mood = mood
			foe.stages["atk"] = 1
			ev.append(_ev("stat", "%s is fired up!" % foe.def.name, {
				"side": 1, "uid": foe.uid, "stat": "atk", "change": 1, "stage": 1,
			}))
		"sleepy":
			state.wild_mood = mood
			foe.status = "sleep"
			foe.sleep_turns = _sleep_duration(state, foe, "wild_sleepy")
			ev.append(_ev("status", "%s is fast asleep..." % foe.def.name, {
				"side": 1, "uid": foe.uid, "status": "sleep",
			}))


static func _check_shy_escape(state: BattleState, ev: Array) -> void:
	if not state.luck or state.turn < 2 or state.wild_mood != "shy" or state.result != "":
		return
	var foe := state.fighter(1)
	if foe.status == "sleep" or not chance_roll(state, foe, "wild_shy_flee", 20):
		return
	state.result = "wild_fled"
	state.phase = "over"
	ev.append(_ev("wild_fled", "%s ran away!" % foe.def.name, {"side": 1, "uid": foe.uid}))


# ------------------------------------------------------------------ catching

## "" if this Stone can be used now, otherwise why not (plain language).
static func catch_problem(state: BattleState, stone: String) -> String:
	var spar := is_route1_spar(state)
	if state.guardian:
		return Pagoda.NO_CATCH
	if is_storm_lesson(state):
		return "Valgrim swats the Stone aside. A god of storms is not caught today."
	if state.wild == "" and not spar:
		return "Only wild Humanmons can be caught."
	if not Stones.is_stone(stone):
		return "Unknown Infinity Stone."
	if not state.stones.has(stone):
		return "You don't have the %s Stone." % Stones.display_name(stone)
	if state.stones_used.has(stone):
		return "The %s Stone is still recharging. It works again after this battle." % Stones.display_name(stone)
	if not spar and state.teams[0].size() >= 6 and not state.box_room:
		return "Your team and PC boxes are all full."
	if not state.fighter(1).alive():
		return "There's nothing to catch."
	return ""


## How well a Stone matches a Humanmon: "same", "strong" (the Stone beats it), "weak" (it beats the Stone) or "".
static func stone_match(stone: String, target_stone: String) -> String:
	if stone == target_stone:
		return "same"
	var eff := Stones.effect(stone, target_stone)
	if eff == Stones.SUPER:
		return "strong"
	if eff == Stones.WEAK:
		return "weak"
	return ""


static func stone_factor(stone: String, target_stone: String) -> float:
	match stone_match(stone, target_stone):
		"same":
			return CATCH_SAME_STONE
		"strong":
			return CATCH_STRONG_STONE
		"weak":
			return CATCH_WEAK_STONE
	return 1.0


## The catch chance (0.05 to 0.95 in the wild, exactly zero in the clearing spar).
static func catch_chance(state: BattleState, stone: String) -> float:
	if is_route1_spar(state):
		return 0.0
	var t := state.fighter(1)
	var me := state.fighter(0)
	var hp_factor := float(3 * t.max_hp - 2 * t.hp) / float(maxi(1, t.max_hp))
	var diff := t.level - me.level
	var level_factor := clampf(1.0 - 0.06 * diff if diff > 0 else 1.0 - 0.04 * diff, 0.5, 1.3)
	var awake_factor := 1.25 if state.awake_stones.has(stone) else 1.0
	return clampf(CATCH_BASE * hp_factor * stone_factor(stone, t.def.stone) * level_factor * awake_factor, CATCH_MIN, CATCH_MAX)


## The roll for this turn and Stone, from the battle's seed (0.0 to 1.0).
static func catch_roll(state: BattleState, stone: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d|%s" % [state.seed, state.turn, stone])
	return rng.randf()


## Plays the Stone throw. Returns true if the Humanmon was caught (the battle is then over).
static func _try_catch(state: BattleState, stone: String, ev: Array) -> bool:
	var t := state.fighter(1)
	var sname := Stones.display_name(stone)
	if is_route1_spar(state):
		var deflect := {"side": 0, "stone": stone, "uid": t.uid, "chance": 0.0}
		ev.append(_ev("catch_throw", "You raise the gauntlet... The %s Stone blazes!" % sname, deflect))
		ev.append(_ev("catch_deflect", "Goku flicks the Stone back. Not this time. I'm here to spar, not join up.", deflect))
		return false
	state.stones_used.append(stone)
	var chance := catch_chance(state, stone)
	var roll := catch_roll(state, stone)
	var caught := roll < chance
	# near misses wobble longer, like a ball in FireRed: 0-2 shakes on a miss, 3 on a catch
	var shakes := 3 if caught else clampi(int(3.0 * chance / maxf(roll, 0.001)), 0, 2)
	var info := {"side": 0, "stone": stone, "uid": t.uid, "chance": chance, "match": stone_match(stone, t.def.stone)}
	var throw_line := "The awake %s Stone blazes with light!" if state.awake_stones.has(stone) else "You raise the gauntlet... The %s Stone blazes!"
	ev.append(_ev("catch_throw", throw_line % sname, info))
	ev.append(_ev("catch_pull", "%s is pulled into the %s Stone!" % [t.def.name, sname], info))
	for i in shakes:
		ev.append(_ev("catch_shake", ["...", "... ...", "... ... ..."][i], {"stone": stone, "n": i + 1}))
	if caught:
		state.result = "caught"
		for team: Array in state.teams:
			for fighter: Fighter in team:
				fighter.status = ""
				fighter.sleep_turns = 0
				fighter.stages.clear()
				fighter.ultimate_meter = 0
		state.phase = "over"
		ev.append(_ev("caught", "Gotcha! %s was caught in the %s Stone!" % [t.def.name, sname], {"stone": stone, "uid": t.uid, "id": t.def.id}))
		return true
	var miss: String = ["Oh no! %s broke free!", "Aww! It looked like %s was caught!", "Argh! %s almost stayed in!"][shakes]
	ev.append(_ev("escaped", miss % t.def.name, {"stone": stone, "uid": t.uid, "id": t.def.id, "shakes": shakes}))
	return false


static func _use_item(state: BattleState, action: Dictionary, ev: Array) -> void:
	var it := state.content.get_item(str(action["item"]))
	var side := int(action.get("side", 0))
	var tf: Fighter = state.teams[side][int(action["target"])]
	var bag := state.bag if side == 0 else state.enemy_bag
	bag[it.id] = int(bag[it.id]) - 1
	if int(bag[it.id]) <= 0:
		bag.erase(it.id)
	var user := "You" if side == 0 else state.trainer_name
	ev.append(_ev("item", "%s used a %s on %s!" % [user, it.name, tf.def.name], {"item": it.id, "side": side, "uid": tf.uid}))
	match it.kind:
		"heal":
			var before := tf.hp
			tf.hp = tf.max_hp if it.restore_all else mini(tf.max_hp, tf.hp + it.amount)
			if tf.hp > before:
				ev.append(_ev("heal", "%s got back %d HP." % [tf.def.name, tf.hp - before], {"side": side, "uid": tf.uid, "hp_after": tf.hp}))
			if it.restore_all and tf.status != "":
				_cure(tf, ev)
		"tonic":
			_change_stage(tf, it.stat, 1, ev)
		"revive":
			tf.hp = maxi(1, (2 * tf.max_hp * it.amount + 100) / 200)
			ev.append(_ev("heal", "%s is back in the fight with %d HP!" % [tf.def.name, tf.hp], {"side": 0, "uid": tf.uid, "hp_after": tf.hp, "revived": true}))
		"restore_uses":
			var m := state.content.get_move(str(action["move"]))
			tf.pp[m.id] = m.pp
			ev.append(_ev("restore", "%s's uses are back to %d/%d." % [m.name, m.pp, m.pp], {"side": 0, "uid": tf.uid, "move": m.id}))
		"cure":
			_cure(tf, ev)


static func _cure(f: Fighter, events: Array) -> void:
	var was := f.status
	f.status = ""
	f.sleep_turns = 0
	var line: String = {"burn": "%s's burn is healed!", "stun": "%s can move freely again!", "sleep": "%s woke up!"}[was]
	events.append(_ev("cure", line % f.def.name, {"side": f.side, "uid": f.uid, "status": was}))


static func _sleep_duration(state: BattleState, actor: Fighter, salt: String) -> int:
	if not state.luck:
		return 2
	var duration := RandomNumberGenerator.new()
	duration.seed = hash([state.seed, state.turn, actor.uid, salt, state.hits])
	return duration.randi_range(1, 3)


static func _can_act_through_sleep(f: Fighter, ev: Array) -> bool:
	if f.status != "sleep":
		return true
	if f.sleep_turns > 0:
		f.sleep_turns -= 1
		ev.append(_ev("asleep", "%s is fast asleep." % f.def.name, {"side": f.side, "uid": f.uid}))
		return false
	f.status = ""
	ev.append(_ev("wake", "%s woke up!" % f.def.name, {"side": f.side, "uid": f.uid}))
	return true


static func _teamup_move(content: ContentDB, f: Fighter) -> String:
	var best := MoveDef.WILD_SWING
	var power := 0
	for mid in f.moves + f.special_moves:
		var move := content.get_move(mid)
		if move.power > power:
			best = mid
			power = move.power
	return best


static func _use_teamup(state: BattleState, actor: Fighter, partner: Fighter, target: Fighter, ev: Array) -> void:
	state.teamup_used = true
	var name := str(state.content.team_ups.get(ContentDB.teamup_key(actor.def.id, partner.def.id), ""))
	var line := "%s and %s team up!" % [actor.def.name, partner.def.name] if name == "" else "%s!" % name
	var scale := 100 if name == "" else 120
	ev.append(_ev("teamup", line, {"side": 0, "uid": actor.uid, "partner": partner.uid, "name": name}))
	_use_move(state, actor, _teamup_move(state.content, actor), target, false, ev, false, scale)
	if target.alive() and _can_act_through_sleep(partner, ev):
		ev.append(_ev("teamup_partner", "", {"uid": partner.uid}))
		_use_move(state, partner, _teamup_move(state.content, partner), target, false, ev, false, scale)
		ev.append(_ev("teamup_done", "", {}))


static func _use_move(state: BattleState, actor: Fighter, mid: String, target: Fighter, charged: bool, ev: Array, ultimate := false, teamup_scale := 0) -> void:
	var m := state.content.get_move(mid)
	if actor.status == "stun" and chance_roll(state, actor, "stun_skip", 25):
		ev.append(_ev("stunned", "%s is stunned and can't move!" % actor.def.name, {}))
		return
	if ultimate:
		actor.ultimate_meter = 0
		_ultimate_meter_event(actor, ev)
	elif teamup_scale == 0 and not state.training and (actor.side == 0 or m.heal > 0 or is_art(mid)) and mid != MoveDef.WILD_SWING:
		actor.pp[mid] = int(actor.pp[mid]) - 1
	# A transformed form can power a move up (it still spends the base move's uses, above).
	var up := state.content.form_move(actor.def.id, mid, actor.transformed)
	if up != mid and not ultimate:
		mid = up
		m = state.content.get_move(mid)
	if m.heal > 0:
		actor.heal_moves_used += 1
		if actor.hp == actor.max_hp:
			ev.append(_ev("heal_full", "%s's HP is full!" % actor.def.name, {}))
			return
		actor.hp = mini(actor.max_hp, actor.hp + maxi(1, actor.max_hp * m.heal / 100))
		ev.append(_ev("heal", "%s recovered health!" % actor.def.name,
			{"side": actor.side, "uid": actor.uid, "hp_after": actor.hp}))
		return
	if ultimate:
		ev.append(_ev("move", "%s unleashes %s!" % [actor.def.name, m.full_name],
			{"side": actor.side, "uid": actor.uid, "move": mid, "ultimate": true}))
	elif charged:
		actor.charging = false
		ev.append(_ev("move", "%s unleashes %s!" % [actor.def.name, m.full_name], {"side": actor.side, "uid": actor.uid, "move": mid}))
	else:
		ev.append(_ev("move", "%s used %s!" % [actor.def.name, m.full_name], {"side": actor.side, "uid": actor.uid, "move": mid}))
	var storm := is_storm_lesson(state)
	if target.dodging and storm and actor.side == 1:
		ev.append(_ev("effect", "The storm is too big to dodge!", {}))
	elif target.dodging:
		ev.append(_ev("dodged", "%s dodged it!" % target.def.name, {"side": target.side, "uid": target.uid}))
		return
	if state.luck and not ultimate and not chance_roll(state, actor, mid + ":accuracy", m.accuracy):
		ev.append(_ev("miss", "%s's attack missed!" % actor.def.name, {}))
		return
	var luck := attack_luck(state, actor, mid)
	var r := damage_against(state.content, actor, mid, target, int(luck["roll"]), bool(luck["crit"]), ultimate)
	var dmg := int(r["damage"])
	if teamup_scale > 0:
		dmg = maxi(1, dmg * teamup_scale / 100)
	if is_route1_spar(state) and actor.side == 1 and not charged:
		# A level-20 instructor pulls his normal punches (at most 45% of your HP, 60% on the opener so
		# the lesson starts with a real hit). Only the warned, charged Kamehameha lands at full power.
		dmg = mini(dmg, maxi(1, target.max_hp * (60 if state.turn == 1 else 45) / 100))
	if storm:
		dmg = _storm_lesson_damage(state, actor, mid, target, dmg)
	if state.special_lesson and actor.side == 1 and is_art(mid):
		dmg = mini(dmg, maxi(1, target.max_hp * SPECIAL_LESSON_HIT / 100))   # Jun shows it, he doesn't end it
	if state.trust and actor.side == 1:
		# A trust test: a far stronger hero holds back (at most TRUST_HIT % of your HP per hit).
		dmg = mini(dmg, maxi(1, target.max_hp * TRUST_HIT / 100))
	var plated := target.plates > 0 and not storm
	if plated:
		dmg = maxi(1, dmg / 2)   # the Iron Warden's armour plates: everything does half until they're off
	var echoed := target.def.echo and actor.side == 0 and state.echo_repeat and not ultimate and not storm
	if echoed:
		dmg = maxi(1, dmg / 2)   # the Echo Warden saw that move last turn
	var crit_txt := "A critical hit! " if bool(r["crit"]) else ""
	if str(r["effect"]) == Stones.SUPER:
		ev.append(_ev("effect", crit_txt + "It's super effective!", {"effect": Stones.SUPER, "crit": bool(r["crit"])}))
	elif str(r["effect"]) == Stones.WEAK:
		ev.append(_ev("effect", crit_txt + "It's not very effective...", {"effect": Stones.WEAK, "crit": bool(r["crit"])}))
	elif bool(r["crit"]):
		ev.append(_ev("effect", "A critical hit!", {"effect": "crit", "crit": true}))
	if state.training and target.side == 1:
		# Keep HP unchanged but give the real nominal hit number to dialogue and VFX.
		ev.append(_ev("damage", "Training hit: %d damage." % dmg, {"side": 1, "uid": target.uid, "amount": dmg, "hp_lost": dmg, "hp_after": target.hp, "effect": r["effect"]}))
		return
	var hp_lost := mini(dmg, target.hp)
	target.hp -= hp_lost
	var txt := "%s took %d damage." % [target.def.name, hp_lost]
	if target.guarding:
		txt = "%s guarded and took only %d damage." % [target.def.name, hp_lost]
	if storm and hp_lost == 0:
		txt = "%s shrugs it off!" % target.def.name if target.side == 1 else "%s refuses to fall!" % target.def.name
	elif storm and target.side == 0 and target.hp == 1 and mid != STORM_FINALE:
		txt = "%s took %d damage... and is still standing!" % [target.def.name, hp_lost]
	ev.append(_ev("damage", txt, {"side": target.side, "uid": target.uid, "amount": dmg, "hp_lost": hp_lost, "hp_after": target.hp, "effect": r["effect"], "crit": r["crit"]}))
	if echoed:
		ev.append(_ev("phase", "The %s saw that coming! It only took half." % target.def.name, {"side": target.side, "uid": target.uid, "sfx": "ch6_echo"}))
	elif plated and actor.side != target.side and hp_lost > 0:
		if m.stone == "power" or actor.def.stone == "power" or str(r["effect"]) == Stones.SUPER or ultimate:
			target.plates -= 1
			if target.plates > 0:
				ev.append(_ev("phase", "CRACK! An armour plate breaks off the %s! (%d left)" % [target.def.name, target.plates], {"side": target.side, "uid": target.uid, "sfx": "ch5_plate"}))
			else:
				ev.append(_ev("phase", "The last plate falls off the %s! Its armour is gone!" % target.def.name, {"side": target.side, "uid": target.uid, "sfx": "ch5_plate"}))
		elif not state.plate_tip_given:
			state.plate_tip_given = true
			ev.append(_ev("tip", "Tip: The armour halves every hit. A Power hero, or a super-effective hit, can crack a plate off.", {}))
	if state.special_lesson and actor.side == 1 and is_art(mid) and not state.special_lesson_done:
		state.special_lesson_done = true
		ev.append(_ev("special_lesson", "Jun: That's a SPECIAL MOVE. One use, and it only comes back when you heal.", {}))
		ev.append(_ev("tip", "Tip: Your heroes learn theirs at Lv 8, 14 and 26. Open SPECIAL, then SPECIAL MOVES. Save them for when it counts!", {}))
	_charge_ultimate(state, actor, target, hp_lost, ev, ultimate)
	if storm and mid == STORM_FINALE and actor.side == 1:
		_storm_wipe(state, target, ev)
	if target.alive() and target.status.is_empty() and not m.status.is_empty() and not (storm and target.side == 1) and chance_roll(state, actor, mid + ":status", m.chance):
		target.status = m.status
		if m.status == "sleep":
			target.sleep_turns = _sleep_duration(state, actor, mid + ":sleep")
		var line: String = {"burn": "%s is burned!", "stun": "%s is stunned!", "sleep": "%s fell asleep!"}[m.status]
		ev.append(_ev("status", line % target.def.name, {"uid":target.uid, "side":target.side, "status":m.status}))
	if m.stat != "" and chance_roll(state, actor, mid + ":stat", m.chance):
		var recipient := actor if m.effect_target == "self" else target
		if recipient.alive():
			_change_stage(recipient, m.stat, m.stages, ev)
	if _trust_surrender(state, target, ev):
		return
	if target.hp == 0:
		ev.append(_ev("ko", "%s was knocked out!" % target.def.name, {"side": target.side, "uid": target.uid}))
	elif target.countering:
		var back := maxi(1, (dmg + 1) / 2)   # half, rounded up
		var counter_loss := mini(back, actor.hp)
		if storm and actor.side == 1:
			counter_loss = mini(counter_loss, maxi(0, actor.hp - actor.max_hp * STORM_HP_FLOOR / 100))
		actor.hp -= counter_loss
		ev.append(_ev("counter", "%s hits back for %d damage!" % [target.def.name, counter_loss],
			{"side": actor.side, "uid": actor.uid, "by": target.uid, "by_side": target.side, "amount": back, "hp_lost": counter_loss, "hp_after": actor.hp}))
		_charge_ultimate(state, target, actor, counter_loss, ev)
		if actor.hp == 0:
			ev.append(_ev("ko", "%s was knocked out!" % actor.def.name, {"side": actor.side, "uid": actor.uid}))


## How much a hit takes in Valgrim's lesson. His supers take a fixed share of the target's max HP (halved by GUARD)
## but leave at least 1 HP until Storm's End; your hits can't push him under STORM_HP_FLOOR %.
static func _storm_lesson_damage(state: BattleState, actor: Fighter, mid: String, target: Fighter, dmg: int) -> int:
	if actor.side == 1:
		if mid == STORM_FINALE:
			return target.hp
		var pct := STORM_OPENER_HIT if mid == STORM_LESSON_MOVES[0] else STORM_SUPER_HIT
		if target.guarding:
			pct /= 2
		var hit := target.max_hp * pct / 100
		if state.alive_count(0) <= 1:
			hit = mini(hit, maxi(0, target.hp - 1))   # the last one standing holds on until Storm's End
		return hit
	return mini(dmg, maxi(0, target.hp - target.max_hp * STORM_HP_FLOOR / 100))


## Storm's End: everyone still standing on your side goes down with the one it hit.
static func _storm_wipe(state: BattleState, hit: Fighter, ev: Array) -> void:
	var others := 0
	for f: Fighter in state.teams[0]:
		if f != hit and f.alive():
			f.hp = 0
			others += 1
	if others > 0:
		ev.append(_ev("effect", "The storm swallows the whole team!", {"storm_wipe": true}))


static func _charge_ultimate(state: BattleState, source: Fighter, target: Fighter, lost: int, ev: Array, ultimate := false) -> void:
	if lost <= 0 or state.training or not state.specials.has("ultimate"):
		return
	for f: Fighter in [source, target]:
		if f == source and ultimate:
			continue
		var charged := mini(ULTIMATE_MAX, f.ultimate_meter + ULTIMATE_PER_HIT)
		if charged != f.ultimate_meter:
			f.ultimate_meter = charged
			_ultimate_meter_event(f, ev)


static func _ultimate_meter_event(f: Fighter, ev: Array) -> void:
	ev.append(_ev("ultimate_meter", "", {"side": f.side, "uid": f.uid, "value": f.ultimate_meter}))


static func _check_phases(state: BattleState, foe: Fighter, hp_before: int, ev: Array) -> void:
	if foe.def.kind != "boss" or not foe.alive() or state.alive_count(0) == 0:
		return
	var encounter: EncounterDef = state.content.encounters.get(state.encounter_id)
	if encounter == null:
		return
	for phase: Dictionary in encounter.phases:
		if str(phase.get("enemy", "")) not in ["", foe.def.id]:
			continue   # another enemy's phase (the Creator's forms)
		var threshold := int(phase["at_hp"])
		if foe.phases_used.has(threshold) or hp_before * 100 <= threshold * foe.max_hp or foe.hp * 100 > threshold * foe.max_hp:
			continue
		foe.phases_used.append(threshold)
		var shift := str(phase.get("shift", ""))
		if shift != "":
			foe.stone_shift = shift   # the Unwritten rewrites itself in another Stone
		var info := {"side": foe.side, "uid": foe.uid, "at_hp": threshold}
		if shift != "":
			info["shift"] = shift
			info["sfx"] = "ch7_rewrite"
		ev.append(_ev("phase", str(phase["text"]), info))
		if str(phase["stat"]) != "":
			_change_stage(foe, str(phase["stat"]), int(phase["stages"]), ev)


## A rewinding boss (the Clock Warden, `rewind_every`): on every Nth turn its HP winds back to what it had when the
## turn began, so big hits are wasted. The turn before, it warns you. A knock-out still sticks: it can't rewind that.
static func rewind_turn(state: BattleState) -> bool:
	var foe := state.fighter(1)
	return foe.def.rewind_every >= 2 and state.turn % foe.def.rewind_every == 0


static func _rewind(state: BattleState, foe: Fighter, hp_before: int, ev: Array) -> void:
	if foe.def.rewind_every < 2 or not foe.alive() or state.fighter(1) != foe or state.alive_count(0) == 0:
		return
	if state.turn % foe.def.rewind_every == 0:
		if foe.hp < hp_before:
			foe.hp = hp_before
			var undo := foe.def.rewind_text if foe.def.rewind_text != "" else "The %s's hands spin backwards! The last few seconds un-happen, and its wounds with them."
			ev.append(_ev("heal", undo % foe.def.name,
				{"side": foe.side, "uid": foe.uid, "hp_after": foe.hp, "rewind": true}))
		else:
			ev.append(_ev("tip", ("%s reaches for UNDO... but there was nothing to undo." if foe.def.rewind_text != "" else "The %s's hands spin backwards... but there was nothing to undo.") % foe.def.name, {}))
	elif (state.turn + 1) % foe.def.rewind_every == 0:
		var warn := foe.def.rewind_warn if foe.def.rewind_warn != "" else "The %s's hands start to spin backwards! Damage you do next turn will be wound back. Tip: GUARD, heal or power up instead."
		ev.append(_ev("tip", warn % foe.def.name, {"rewind_warn": true}))


## The Blank (the Unwritten, `fade_every`): every Nth turn the colour drains out of your hero and its Attack falls one
## stage. The turn before, the battle warns you. Switching out clears it (stages are cleared on a switch).
static func _fade(state: BattleState, ev: Array) -> void:
	var foe := state.fighter(1)
	var me := state.fighter(0)
	if foe.def.fade_every < 2 or not foe.alive() or not me.alive() or state.result != "":
		return
	if state.turn % foe.def.fade_every == 0:
		ev.append(_ev("phase", "The Blank drains the colour out of %s!" % me.def.name, {"side": 0, "uid": me.uid, "fade": true, "sfx": "ch7_fade"}))
		_change_stage(me, "atk", -1, ev)
	elif (state.turn + 1) % foe.def.fade_every == 0 and state.turn <= 3:
		ev.append(_ev("tip", "The white is creeping in. Every few turns it drains your hero's colour (Attack). Tip: switching out washes it off.", {}))


static func _change_stage(f: Fighter, stat_id: String, steps: int, ev: Array) -> void:
	var old := f.stage_of(stat_id)
	var stage := clampi(old + steps, -6, 6)
	var delta := stage - old
	f.stages[stat_id] = stage
	var stat: String = {"atk": "Attack", "def": "Defense", "spd": "Speed"}[stat_id]
	var message := "rose" if delta > 0 else "fell"
	if absi(delta) == 2:
		message = "sharply rose" if delta > 0 else "harshly fell"
	elif delta == 0:
		message = "won't go any higher" if steps > 0 else "won't go any lower"
	ev.append(_ev("stat", "%s's %s %s!" % [f.def.name, stat, message],
		{"side": f.side, "uid": f.uid, "stat": stat_id, "change": delta, "stage": stage}))


static func _trust_surrender(state: BattleState, target: Fighter, ev: Array) -> bool:
	if not state.trust or not state.trust_yields or target.side != 1 or target.hp * 2 > target.max_hp:
		return false
	ev.append(_ev("yield", "%s lowers their guard. You've earned their trust!" % target.def.name, {"side": 1, "uid": target.uid}))
	target.hp = 0
	ev.append(_ev("ko", "%s steps back from the fight." % target.def.name, {"side": 1, "uid": target.uid}))
	return true


static func _opponent_arrival(state: BattleState) -> String:
	var foe := state.fighter(1)
	if foe.def.id == STORM_GOD:
		return "Valgrim, the Storm Unbound, lands on the cable!"
	if foe.def.kind == "boss":
		if foe.def.arrival != "":
			return foe.def.arrival % foe.def.name
		return "The %s rises to fight!" % foe.def.name
	if state.trust:
		return "%s wants to test you!" % foe.def.name
	if state.mirror:
		return "The Creator draws %s in ink!" % foe.def.name
	if state.trainer_name != "":
		return "%s sends out %s!" % [state.trainer_name, foe.def.name]
	return "%s appears!" % foe.def.name


static func _after_attacks(state: BattleState, ev: Array) -> void:
	if not state.fighter(0).alive() and state.alive_count(0) == 0:
		state.result = "defeat"
		state.phase = "over"
		var line := "Goku calls the spar. Your team can rest now." if is_route1_spar(state) else "All your Humanmons are knocked out... You lost."
		if is_storm_lesson(state):
			line = "The storm has passed over your team..."
		ev.append(_ev("defeat", line, {}))
		return
	if not state.fighter(1).alive():
		if state.alive_count(1) == 0:
			state.result = "victory"
			state.phase = "over"
			ev.append(_ev("victory", "You won the battle!", {}))
			return
		for f in state.teams[1]:
			if (f as Fighter).alive():
				state.active[1] = (f as Fighter).index
				break
		if state.mirror:
			state.active[1] = CreatorMirror.next_fighter(state)   # his best answer to the hero you have out
		ev.append(_ev("send_out", _opponent_arrival(state), {"side": 1, "uid": state.fighter(1).uid}))
	_check_shy_escape(state, ev)
	if state.result != "":
		return
	if not state.fighter(0).alive():
		state.phase = "replace"
		ev.append(_ev("need_replacement", "Who will you send out next?", {}))
		return
	if state.turn >= TURN_CAP:
		state.result = "draw"
		state.phase = "over"
		ev.append(_ev("draw", "The battle went on too long. It's a draw.", {}))


## After a knock-out: send out team member `index`.
static func choose_replacement(state: BattleState, index: int) -> Array:
	var ev: Array = []
	if state.phase != "replace":
		ev.append(_ev("error", "No one needs replacing right now.", {}))
		return ev
	if index < 0 or index >= state.teams[0].size() or not (state.teams[0][index] as Fighter).alive():
		ev.append(_ev("error", "Pick a Humanmon who can still fight.", {}))
		return ev
	state.active[0] = index
	state.phase = "choose"
	state.fighter(0).fought = true
	ev.append(_ev("send_out", "Go, %s!" % state.fighter(0).def.name, {"side": 0, "uid": state.fighter(0).uid}))
	return ev


static func _ev(type: String, text: String, extra: Dictionary) -> Dictionary:
	var e := {"type": type, "text": text}
	e.merge(extra)
	return e


# ------------------------------------------------------------------ autopilot (tests)

## A simple player: Guard against a charged boss attack, otherwise use the move that hurts most.
static func auto_action(state: BattleState) -> Dictionary:
	if state.fighter(1).charging and can_guard(state):
		return {"kind": "guard"}
	if rewind_turn(state) and can_guard(state):
		return {"kind": "guard"}   # damage this turn would be wound back anyway
	var best := ""
	var best_dmg := -1
	for o in move_options(state):
		if not bool(o["enabled"]):
			continue
		var mid: String = (o["move"] as MoveDef).id
		var d := int(damage_against(state.content, state.fighter(0), mid, state.fighter(1))["damage"])
		if d > best_dmg:
			best_dmg = d
			best = mid
	return {"kind": "move", "move": best if best != "" else MoveDef.WILD_SWING}


static func auto_replacement(state: BattleState) -> int:
	for f in state.teams[0]:
		if (f as Fighter).alive():
			return (f as Fighter).index
	return -1


## Plays a whole battle with the autopilot. Returns {"result", "turns", "events"}.
static func simulate(content: ContentDB, party: Array, encounter_id: String) -> Dictionary:
	var r := create_battle(content, party, encounter_id)
	var s: BattleState = r["state"]
	var all: Array = r["events"]
	var guard := 0
	while s.result == "" and guard < 1000:
		guard += 1
		if s.phase == "replace":
			all.append_array(choose_replacement(s, auto_replacement(s)))
		else:
			all.append_array(take_turn(s, auto_action(s)))
	return {"result": s.result, "turns": s.turn - 1, "events": all}
