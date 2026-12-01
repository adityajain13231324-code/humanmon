class_name BattleEngine
extends RefCounted
## All battle rules live here (1 vs 1, Pokemon-style). The screen only shows what this returns.
##
## A turn:
##   1. You pick FIGHT (a move), GUARD (Block / Dodge / Counter), SPECIAL (Transform), TEAM (switch) or ITEMS.
##      The enemy picks its move.
##   2. A switch, item or Transform happens first, then Guard, then attacks: the faster fighter (higher SPD) hits first.
##      If SPD is equal, your Humanmon goes first. A knocked-out fighter does not get to attack.
##   3. If the enemy is knocked out, the next enemy comes out. If yours is, you pick who goes next.
## Damage = power x ATK / DEF / 2, then x2 (super effective) or x0.5 (not very effective),
## then x1.5 if the move's Stone matches the user's Stone, then x1.5 if the user has transformed,
## then x0.5 if the target is guarding.
## Rounded to the nearest whole number, at least 1. No luck: the same choices always give the same result.

const TURN_CAP := 100
## Transform costs this percent of max HP (rounded to the nearest whole number) and needs more HP than that.
const TRANSFORM_COST_PERCENT := 20
## Every special the game knows (in menu order). Only "transform" exists so far.
const SPECIALS := ["transform"]


# ------------------------------------------------------------------ setup

## Returns {"state": BattleState or null, "errors": [...], "events": [...]}.
## options: {"specials": ["transform"], "bag": {"small_potion": 3, ...},
##           "levels": {"iron_man": 5, ...}, "enemy_level": 3}.
## Nothing is unlocked and the bag is empty by default. Without "levels" the battle is in free mode:
## every Humanmon is level 1 with all its moves and every GUARD style (used by tests).
## Enemies are level 1 unless "enemy_level" says otherwise.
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
	if not content.encounters.has(encounter_id):
		errors.append("Unknown fight '%s'." % encounter_id)
	for sp in options.get("specials", []):
		if not SPECIALS.has(str(sp)):
			errors.append("Unknown special '%s'." % sp)
	var bag: Dictionary = options.get("bag", {})
	for iid in bag:
		if not content.items.has(iid):
			errors.append("Unknown item '%s' in the bag." % iid)
	if not errors.is_empty():
		return {"state": null, "errors": errors, "events": []}
	var s := BattleState.new()
	s.content = content
	s.encounter_id = encounter_id
	s.specials = (options.get("specials", []) as Array).duplicate()
	for iid in bag:
		if int(bag[iid]) > 0:
			s.bag[str(iid)] = int(bag[iid])
	var free := not options.has("levels")
	var levels: Dictionary = options.get("levels", {})
	for i in party_ids.size():
		var pid := str(party_ids[i])
		s.teams[0].append(Fighter.create(content.get_character(pid), content, 0, i, clampi(int(levels.get(pid, 1)), 1, Progression.MAX_LEVEL), free))
	# "hp": HP carried over from an earlier battle (Story Mode). Always at least 1, never above max.
	var hp_in: Dictionary = options.get("hp", {})
	for f in s.teams[0]:
		if hp_in.has(f.def.id):
			f.hp = clampi(int(hp_in[f.def.id]), 1, f.max_hp)
	var enc := content.get_encounter(encounter_id)
	var elevel := clampi(int(options.get("enemy_level", 1)), 1, Progression.MAX_LEVEL)
	for i in enc.enemy_ids.size():
		s.teams[1].append(Fighter.create(content.get_character(enc.enemy_ids[i]), content, 1, i, elevel, true))
	var ev: Array = []
	ev.append(_ev("send_out", "%s appears!" % s.fighter(1).def.name, {"side": 1, "uid": s.fighter(1).uid}))
	ev.append(_ev("send_out", "Go, %s!" % s.fighter(0).def.name, {"side": 0, "uid": s.fighter(0).uid}))
	return {"state": s, "errors": errors, "events": ev}


# ------------------------------------------------------------------ damage

## Pure damage maths. Returns {"damage", "effect", "same_stone"}.
static func compute(power: int, atk: int, def: int, move_stone: String, user_stone: String,
		target_stone: String, guarding: bool, transformed: bool = false) -> Dictionary:
	var eff := Stones.effect(move_stone, target_stone)
	var m := Stones.multiplier(eff)
	var top := power * atk * m.x
	var bottom := def * 2 * m.y
	var same := move_stone != Stones.NEUTRAL and move_stone == user_stone
	if same:
		top *= 3
		bottom *= 2
	if transformed:
		top *= 3
		bottom *= 2
	if guarding:
		bottom *= 2
	var dmg := (2 * top + bottom) / (2 * bottom)   # round half up
	return {"damage": maxi(dmg, 1), "effect": eff, "same_stone": same}


static func damage_against(content: ContentDB, attacker: Fighter, move_id: String, target: Fighter) -> Dictionary:
	var m := content.get_move(move_id)
	return compute(m.power, attacker.atk, target.def_stat, m.stone, attacker.def.stone, target.def.stone, target.guarding, attacker.transformed)


# ------------------------------------------------------------------ choices

## The FIGHT menu: [{"move": MoveDef, "pp": int, "enabled": bool}]. Shows Wild Swing only when every move is used up.
static func move_options(state: BattleState) -> Array:
	var f := state.fighter(0)
	var out: Array = []
	if f.out_of_moves():
		out.append({"move": state.content.get_move(MoveDef.WILD_SWING), "pp": -1, "enabled": true})
		return out
	for mid in f.moves:
		out.append({"move": state.content.get_move(mid), "pp": int(f.pp[mid]), "enabled": int(f.pp[mid]) > 0})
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


static func transform_cost(f: Fighter) -> int:
	return (2 * f.max_hp * TRANSFORM_COST_PERCENT + 100) / 200   # round half up


## The SPECIAL menu: [{"id", "name", "enabled", "reason", "info"}].
static func special_options(state: BattleState) -> Array:
	var out: Array = []
	var f := state.fighter(0)
	var reason := check_action(state, {"kind": "transform"})
	var info := "Costs %d HP. Attack x1.5 for the rest of the battle. Once per battle." % transform_cost(f)
	if f.def.transform_name != "":
		info = ("Becomes %s. " % f.def.transform_name) + info
	out.append({"id": "transform", "name": "TRANSFORM", "enabled": reason == "", "reason": reason, "info": info})
	return out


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
			if f.hp >= f.max_hp:
				return "HP is full"
		"revive":
			if f.alive():
				return "not knocked out"
		"restore_uses":
			if f.index != state.active[0]:
				return "not out now"
			var any_used := false
			for mid in f.pp:
				if int(f.pp[mid]) < state.content.get_move(mid).pp:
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
	if state.phase != "choose":
		return "Not your turn to choose an action."
	var f := state.fighter(0)
	match str(action.get("kind", "")):
		"move":
			var mid := str(action.get("move", ""))
			if mid == MoveDef.WILD_SWING:
				return "" if f.out_of_moves() else "Wild Swing is only for when every move is used up."
			if not f.pp.has(mid):
				return "%s doesn't know that move." % f.def.name
			if int(f.pp[mid]) <= 0:
				return "%s has no uses left." % state.content.get_move(mid).name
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
				if f.spd <= foe.spd:
					return "Too slow to dodge %s (needs more SPD than %d)." % [foe.def.name, foe.spd]
				return ""
			return "" if can_guard(state) else "Can't %s two turns in a row." % style.capitalize()
		"transform":
			if not state.specials.has("transform"):
				return "Transform isn't unlocked yet."
			if f.def.transform_name == "":
				return "%s can't transform." % f.def.name
			if f.transformed:
				return "%s has already transformed." % f.def.name
			if f.hp <= transform_cost(f):
				return "Not enough HP to transform (needs more than %d)." % transform_cost(f)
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
				if not tf.pp.has(mid):
					return "Pick one of %s's moves." % tf.def.name
				if int(tf.pp[mid]) >= state.content.get_move(mid).pp:
					return "%s still has all its uses." % state.content.get_move(mid).name
			return ""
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
	if e.def.kind == "boss":
		if e.charging:
			return {"kind": "move", "move": e.def.charge_move, "charged": true}
		if state.turn % e.def.charge_every == 0:
			return {"kind": "charge"}
	var target := state.fighter(0)
	var best := ""
	var best_dmg := -1
	for mid in e.moves:
		var d := int(damage_against(state.content, e, mid, target)["damage"])
		if d > best_dmg:
			best_dmg = d
			best = mid
	return {"kind": "move", "move": best}


# ------------------------------------------------------------------ the turn

## Plays one whole turn. Returns the list of messages/events in order.
static func take_turn(state: BattleState, action: Dictionary) -> Array:
	var ev: Array = []
	var err := check_action(state, action)
	if err != "":
		ev.append(_ev("error", err, {}))
		return ev
	var enemy_plan := enemy_action(state)
	for side in 2:
		for f in state.teams[side]:
			(f as Fighter).guarding = false
			(f as Fighter).dodging = false
			(f as Fighter).countering = false
	var kind := str(action["kind"])
	# 1. Switch first.
	if kind == "switch":
		var old := state.fighter(0)
		state.active[0] = int(action["to"])
		var nf := state.fighter(0)
		ev.append(_ev("switch", "Come back, %s! Go, %s!" % [old.def.name, nf.def.name], {"side": 0, "uid": nf.uid, "out": old.uid}))
	if kind == "item":
		_use_item(state, action, ev)
	if kind == "transform":
		var tf := state.fighter(0)
		var cost := transform_cost(tf)
		tf.hp -= cost
		tf.transformed = true
		ev.append(_ev("transform", "%s transforms! %s!" % [tf.def.name, tf.def.transform_name],
			{"side": 0, "uid": tf.uid, "hp_after": tf.hp, "cost": cost, "form": tf.def.transform_name}))
		ev.append(_ev("transform_info", "It cost %d HP. %s's attack is way up for the rest of the battle!" % [cost, tf.def.name], {}))
	# 2. Guard next.
	if kind == "guard":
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
	# 3. Attacks, faster first.
	var order: Array = []
	if kind == "move":
		order.append({"side": 0, "fighter": state.fighter(0), "plan": action})
	order.append({"side": 1, "fighter": state.fighter(1), "plan": enemy_plan})
	if order.size() == 2:
		var p: Fighter = order[0]["fighter"]
		var e: Fighter = order[1]["fighter"]
		if e.spd > p.spd:
			order.reverse()
	for entry in order:
		var actor: Fighter = entry["fighter"]
		if not actor.alive() or state.result != "":
			continue
		var plan: Dictionary = entry["plan"]
		if str(plan["kind"]) == "charge":
			actor.charging = true
			ev.append(_ev("charge", "%s is gathering power!" % actor.def.name, {"side": actor.side, "uid": actor.uid}))
			ev.append(_ev("tip", "A huge attack is coming next turn. Tip: GUARD to take half damage!", {}))
			continue
		var target := state.fighter(1 - actor.side)
		if not target.alive():
			continue
		_use_move(state, actor, str(plan["move"]), target, bool(plan.get("charged", false)), ev)
	# 4. Knock-outs, next fighters, end of battle.
	_after_attacks(state, ev)
	state.turn += 1
	return ev


static func _use_item(state: BattleState, action: Dictionary, ev: Array) -> void:
	var it := state.content.get_item(str(action["item"]))
	var tf: Fighter = state.teams[0][int(action["target"])]
	state.bag[it.id] = int(state.bag[it.id]) - 1
	if int(state.bag[it.id]) <= 0:
		state.bag.erase(it.id)
	ev.append(_ev("item", "You used a %s on %s!" % [it.name, tf.def.name], {"item": it.id, "side": 0, "uid": tf.uid}))
	match it.kind:
		"heal":
			var before := tf.hp
			tf.hp = mini(tf.max_hp, tf.hp + it.amount)
			ev.append(_ev("heal", "%s got back %d HP." % [tf.def.name, tf.hp - before], {"side": 0, "uid": tf.uid, "hp_after": tf.hp}))
		"revive":
			tf.hp = maxi(1, (2 * tf.max_hp * it.amount + 100) / 200)
			ev.append(_ev("heal", "%s is back in the fight with %d HP!" % [tf.def.name, tf.hp], {"side": 0, "uid": tf.uid, "hp_after": tf.hp, "revived": true}))
		"restore_uses":
			var m := state.content.get_move(str(action["move"]))
			tf.pp[m.id] = m.pp
			ev.append(_ev("restore", "%s's uses are back to %d/%d." % [m.name, m.pp, m.pp], {"side": 0, "uid": tf.uid, "move": m.id}))


static func _use_move(state: BattleState, actor: Fighter, mid: String, target: Fighter, charged: bool, ev: Array) -> void:
	var m := state.content.get_move(mid)
	if actor.side == 0 and mid != MoveDef.WILD_SWING:
		actor.pp[mid] = int(actor.pp[mid]) - 1
	if charged:
		actor.charging = false
		ev.append(_ev("move", "%s unleashes %s!" % [actor.def.name, m.name], {"side": actor.side, "uid": actor.uid, "move": mid}))
	else:
		ev.append(_ev("move", "%s used %s!" % [actor.def.name, m.name], {"side": actor.side, "uid": actor.uid, "move": mid}))
	if target.dodging:
		ev.append(_ev("dodged", "%s dodged it!" % target.def.name, {"side": target.side, "uid": target.uid}))
		return
	var r := damage_against(state.content, actor, mid, target)
	var dmg := int(r["damage"])
	if str(r["effect"]) == Stones.SUPER:
		ev.append(_ev("effect", "It's super effective!", {"effect": Stones.SUPER}))
	elif str(r["effect"]) == Stones.WEAK:
		ev.append(_ev("effect", "It's not very effective...", {"effect": Stones.WEAK}))
	target.hp = maxi(0, target.hp - dmg)
	var txt := "%s took %d damage." % [target.def.name, dmg]
	if target.guarding:
		txt = "%s guarded and took only %d damage." % [target.def.name, dmg]
	ev.append(_ev("damage", txt, {"side": target.side, "uid": target.uid, "amount": dmg, "hp_after": target.hp, "effect": r["effect"]}))
	if target.hp == 0:
		ev.append(_ev("ko", "%s was knocked out!" % target.def.name, {"side": target.side, "uid": target.uid}))
	elif target.countering:
		var back := maxi(1, (dmg + 1) / 2)   # half, rounded up
		actor.hp = maxi(0, actor.hp - back)
		ev.append(_ev("counter", "%s hits back for %d damage!" % [target.def.name, back],
			{"side": actor.side, "uid": actor.uid, "by": target.uid, "by_side": target.side, "amount": back, "hp_after": actor.hp}))
		if actor.hp == 0:
			ev.append(_ev("ko", "%s was knocked out!" % actor.def.name, {"side": actor.side, "uid": actor.uid}))


static func _after_attacks(state: BattleState, ev: Array) -> void:
	if not state.fighter(0).alive() and state.alive_count(0) == 0:
		state.result = "defeat"
		state.phase = "over"
		ev.append(_ev("defeat", "All your Humanmons are knocked out... You lost.", {}))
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
		ev.append(_ev("send_out", "%s appears!" % state.fighter(1).def.name, {"side": 1, "uid": state.fighter(1).uid}))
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
	return {"kind": "move", "move": best}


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
