class_name CreatorMirror
extends RefCounted
## The hidden Creator's fight (docs/CREATOR_BOSS.md): a mirror match. When the battle starts he draws an ink copy
## of every hero in your team, exactly as they are right now (same hero, level, moves, SPECIAL moves, ULTIMATE and
## the healing items in your bag), and fights you with them, but he plays better than any trainer: he finishes heroes he
## can knock out, saves his 1 PP specials for the moment they count, uses ULTIMATE when it's charged, GUARDs your
## charged ULTIMATE, switches out of a hit he can't survive and always sends in his best answer to your hero.
## While his copies fight, his own pen hits too: every 5th turn a Final Draft (warned the turn before; GUARD halves
## it, and it always leaves 1 HP). When the last copy falls, the Creator himself steps in: the void form with the
## player's own name, The End and UNDO.

const TRAINER := "The Creator"
const VOID := "creator_unmasked"
## His void form's level, from your strongest hero's: a boss's body is far tougher than a hero's, so he comes in
## below your level and still hits like your best (picked from tests/creator_boss_test.gd's win rates).
const VOID_LEVELS_ABOVE := -10
## Final Draft: every HAND_EVERY turns, a share of the max HP of the hero you have out (halved by GUARD).
const HAND_EVERY := 5
const HAND_PCT := 20
const MAX_SWITCHES := 2
## Tuning knobs for the balance test (the game uses the defaults).
static var hand_pct := HAND_PCT
static var void_levels := VOID_LEVELS_ABOVE
static var use_items := true
static var hand_every := HAND_EVERY
## He saves a 1 PP SPECIAL MOVE unless it knocks out, he's about to fall, or your hero is still healthy.
const ART_SAVE_HP := 40


static func setup(s: BattleState, enc: EncounterDef, options: Dictionary) -> void:
	s.mirror = true
	var content := s.content
	var top := 1
	for f: Fighter in s.teams[0]:
		var copy := Fighter.create(f.def, content, 1, s.teams[1].size(), f.level, false, true)
		copy.moves = f.moves.duplicate()
		copy.special_moves = f.special_moves.duplicate()
		copy.arts = f.arts.duplicate()
		copy.pp.clear()
		for mid in copy.moves + copy.special_moves + copy.arts:
			copy.pp[mid] = content.get_move(mid).pp
		s.teams[1].append(copy)
		top = maxi(top, f.level)
	for id: String in enc.enemy_ids:
		var def := content.get_character(id)
		var who := str(options.get("player_name", "")).strip_edges()
		if id == VOID and who != "":
			def = def.renamed(who)   # the void form is your shadow: he takes your name
		s.teams[1].append(Fighter.create(def, content, 1, s.teams[1].size(), clampi(top + void_levels, 1, Progression.MAX_LEVEL), false))
	s.active[1] = 0


## The items he copies from your bag: the healing ones (he uses each on a hero once, like a trainer).
static func enemy_bag(bag: Dictionary) -> Dictionary:
	return bag.duplicate() if use_items else {}


static func copies_left(s: BattleState) -> int:
	var n := 0
	for f: Fighter in s.teams[1]:
		if f.alive() and f.def.kind == "humanmon":
			n += 1
	return n


static func copies_total(s: BattleState) -> int:
	return s.teams[1].filter(func(f: Fighter): return f.def.kind == "humanmon").size()


## What a fighter can use this turn: its moves, SPECIAL moves and 1 PP specials with uses left.
static func _options(f: Fighter) -> Array:
	var out: Array = []
	for mid in f.moves + f.special_moves + f.arts:
		if not out.has(mid) and (not f.pp.has(mid) or int(f.pp[mid]) > 0 or (not BattleEngine.is_art(mid) and f.side == 1)):
			out.append(mid)
	return out


## The most `attacker` can do to `target` in one turn (expected, no crit), over its usable moves.
static func _best_damage(s: BattleState, attacker: Fighter, target: Fighter) -> int:
	var best := 0
	for mid in _options(attacker):
		var m := s.content.get_move(mid)
		if m.heal > 0:
			continue
		best = maxi(best, int(BattleEngine.damage_against(s.content, attacker, mid, target)["damage"]) * m.accuracy / 100)
	if attacker.def.ultimate != "" and attacker.ultimate_meter >= BattleEngine.ULTIMATE_MAX and s.specials.has("ultimate"):
		best = maxi(best, int(BattleEngine.damage_against(s.content, attacker, attacker.def.ultimate, target, 100, false, true)["damage"]))
	return best


static func _faster(a: Fighter, b: Fighter) -> bool:
	return a.effective_speed() > b.effective_speed()


static func enemy_action(s: BattleState) -> Dictionary:
	var e := s.fighter(1)
	if e.def.kind == "boss":
		if e.charging:
			return {"kind": "move", "move": e.def.charge_move, "charged": true}
		if s.turn % e.def.charge_every == 0:
			return {"kind": "charge"}
	return plan_for(s, 1)


## The smart play for one side (the Creator's copies are side 1; tests play side 0 the same way to keep it fair).
static func plan_for(s: BattleState, side: int) -> Dictionary:
	var e := s.fighter(side)
	var p := s.fighter(1 - side)
	var threat := _best_damage(s, p, e)
	var my_best := _best_damage(s, e, p)
	var can_finish := my_best * BattleEngine.ROLL_MIN / 100 >= p.hp
	var switches := s.mirror_switches if side == 1 else int(s.get_meta("player_switches", 0))
	# 1. Out of a hit it can't survive: switch to the teammate that takes the foe's best hit best (not the void form).
	if e.def.kind == "humanmon" and switches < MAX_SWITCHES and threat >= e.hp and not (can_finish and _faster(e, p)):
		var best_to := -1
		var best_left := -1
		for t: Fighter in s.teams[side]:
			if t == e or not t.alive() or t.def.kind != "humanmon":
				continue
			var left := t.hp - _best_damage(s, p, t)
			if left > best_left and left * 2 > t.max_hp:
				best_left = left
				best_to = t.index
		if best_to >= 0:
			if side == 1:
				s.mirror_switches += 1
				s.trainer_switched = true
			else:
				s.set_meta("player_switches", switches + 1)
			return {"kind": "switch", "to": best_to}
	# 2. Low and losing: heal with an item (the Creator: once per hero, like a trainer).
	if e.hp * 10 < e.max_hp * 3 and not can_finish:
		var bag: Dictionary = s.enemy_bag if side == 1 else s.bag
		if side == 0 or not s.trainer_healed.has(e.uid):
			for id in bag:
				if int(bag[id]) > 0 and s.content.get_item(id).kind == "heal":
					var use := {"kind": "item", "item": id, "target": e.index, "side": side}
					if side == 1 or BattleEngine.check_action(s, use) == "":
						return use
	# 3. The foe's ULTIMATE is charged and it can't be finished first: GUARD it.
	if p.ultimate_meter >= BattleEngine.ULTIMATE_MAX and s.specials.has("ultimate") and not (can_finish and _faster(e, p)) \
			and e.last_guard_turn < s.turn - 1 and threat * 10 >= e.hp * 4:
		return {"kind": "guard"} if side == 1 else {"kind": "guard", "style": "block"}
	# 4. Its own ULTIMATE when it's charged.
	if e.def.ultimate != "" and e.ultimate_meter >= BattleEngine.ULTIMATE_MAX and s.specials.has("ultimate") and e.def.kind == "humanmon":
		return {"kind": "ultimate", "move": e.def.ultimate}
	# 5. The best attack: a sure knock-out first (the fastest, most accurate one), else the most expected damage.
	var best := ""
	var best_score := -1
	for mid in _options(e):
		var m := s.content.get_move(mid)
		if m.heal > 0:
			continue
		var art := BattleEngine.is_art(mid)
		var dmg := int(BattleEngine.damage_against(s.content, e, mid, p)["damage"])
		var ko := dmg * BattleEngine.ROLL_MIN / 100 >= p.hp
		if art and not ko and e.hp * 100 > e.max_hp * ART_SAVE_HP and p.hp * 2 < p.max_hp:
			continue   # save the special for a better moment
		var score := dmg * m.accuracy
		if ko:
			score = 1000000 + m.accuracy * 1000 + (m.priority * 5000 if not _faster(e, p) else 0) - (5000 if art else 0)
		elif m.stat != "" and m.stages != 0:
			var who := e if m.effect_target == "self" else p
			var stage := who.stage_of(m.stat)
			if stage != 6 * signi(m.stages) and s.turn <= 3:
				score += dmg * m.chance / 4
		elif m.status != "" and p.status == "":
			score += dmg * m.chance / 3
		if score > best_score:
			best_score = score
			best = mid
	if best == "":
		best = MoveDef.WILD_SWING
	if side == 0 and BattleEngine.is_art(best):
		return {"kind": "art", "move": best}
	return {"kind": "move", "move": best}


## Who he sends in after a knock-out: the copy that does the most to your hero for the least back; the void
## form only when every copy is down.
static func next_fighter(s: BattleState) -> int:
	var p := s.fighter(0)
	var pick := -1
	var pick_score := -1000000
	for f: Fighter in s.teams[1]:
		if not f.alive() or f.def.kind != "humanmon":
			continue
		var score := _best_damage(s, f, p) * 2 - _best_damage(s, p, f) + (200 if _faster(f, p) else 0)
		if score > pick_score:
			pick_score = score
			pick = f.index
	if pick >= 0:
		return pick
	for f: Fighter in s.teams[1]:
		if f.alive():
			return f.index
	return s.active[1]


## The Creator's own pen while his copies fight: a warning, then a Final Draft on the hero you have out.
static func hand(s: BattleState, ev: Array) -> void:
	if s.result != "" or copies_left(s) == 0:
		return
	var p := s.fighter(0)
	if not p.alive():
		return
	if (s.turn + 1) % hand_every == 0:
		ev.append(BattleEngine._ev("tip", "The Creator lifts his pen over %s... A Final Draft is coming next turn! Tip: GUARD." % p.def.name,
			{"creator_hand": "warn"}))
	elif s.turn % hand_every == 0:
		var dmg := p.max_hp * hand_pct / 100
		if p.guarding:
			dmg /= 2
		dmg = mini(dmg, maxi(0, p.hp - 1))
		p.hp -= dmg
		ev.append(BattleEngine._ev("damage", "The Creator inks a Final Draft over %s! (%d damage)" % [p.def.name, dmg],
			{"side": 0, "uid": p.uid, "amount": dmg, "hp_lost": dmg, "hp_after": p.hp, "effect": Stones.NORMAL, "crit": false, "creator_hand": "hit"}))


## A player as smart as he is, for tests and balance: GUARD a Final Draft, a charged boss attack or the UNDO turn,
## then the same play he uses (plan_for). With `simple` true: the engine's plain autopilot plus ULTIMATE and GUARD.
static func smart_player(s: BattleState, simple := false) -> Dictionary:
	var foe := s.fighter(1)
	var hand_due := copies_left(s) > 0 and s.turn % hand_every == 0
	if (hand_due or foe.charging or BattleEngine.rewind_turn(s)) and BattleEngine.can_guard(s):
		return {"kind": "guard", "style": "block"}
	var me := s.fighter(0)
	if simple:
		if me.def.ultimate != "" and me.ultimate_meter >= BattleEngine.ULTIMATE_MAX and s.specials.has("ultimate"):
			return {"kind": "ultimate"}
		return BattleEngine.auto_action(s)
	var plan := plan_for(s, 0)
	if str(plan["kind"]) == "ultimate":
		plan = {"kind": "ultimate"}
	if BattleEngine.check_action(s, plan) != "":
		return BattleEngine.auto_action(s)
	return plan


## The player's replacement after a knock-out, picked the way he picks his (for tests and balance).
static func smart_replacement(s: BattleState) -> int:
	var foe := s.fighter(1)
	var pick := -1
	var pick_score := -1000000
	for f: Fighter in s.teams[0]:
		if not f.alive():
			continue
		var score := _best_damage(s, f, foe) * 2 - _best_damage(s, foe, f) + (200 if _faster(f, foe) else 0)
		if score > pick_score:
			pick_score = score
			pick = f.index
	return pick
