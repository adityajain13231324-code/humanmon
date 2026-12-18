class_name DoubleBattle
extends RefCounted
## Double battles (Pokemon style 2v2): two heroes out on each side at once.
##
## Each turn you pick an action for both of your heroes, and an attack also picks which foe it hits. The other side
## does the same. Then everyone acts, highest move priority first, then the fastest. A hero whose target has already
## gone down this turn hits the other foe instead. When a hero is knocked out, the next one in the team comes out in
## its place (the player's next hero is picked in team order); a side with one hero left fights on alone.
##
## Rules reuse BattleEngine's own pieces (damage, items, sleep, phases, the Clock Warden's rewind), so a move does the
## same in a double battle as in a single one. BattleState.slots holds who is out; BattleState.active is pointed at
## the hero acting (and its target) while each action is worked out, because the engine's helpers read it.
##
## A double battle is set with "double": true on an encounter (data/content/encounters.json). Wild battles, trust
## tests and Training are always single.

## What a hero may do in a double battle (others, like switching or catching, are single-battle only).
const KINDS := ["move", "special_move", "ultimate", "guard", "item"]


static func setup(s: BattleState, ev: Array) -> void:
	var mine := _alive_indices(s, 0)
	var theirs := _alive_indices(s, 1)
	if mine.size() < 2 or theirs.size() < 2:
		return   # not enough heroes for two each: it stays a single battle
	s.double = true
	s.slots = [[s.active[0], -1], [s.active[1], -1]]
	for i in mine:
		if i != s.active[0]:
			s.slots[0][1] = i
			break
	for i in theirs:
		if i != s.active[1]:
			s.slots[1][1] = i
			break
	var foe: Fighter = s.teams[1][s.slots[1][1]]
	var buddy: Fighter = s.teams[0][s.slots[0][1]]
	buddy.fought = true
	var who := s.trainer_name if s.trainer_name != "" else "The other side"
	ev.append(BattleEngine._ev("send_out", "%s %s out %s too!" % [who, "send" if who.contains(" and ") else "sends", foe.def.name], {"side": 1, "uid": foe.uid, "slot": 1}))
	ev.append(BattleEngine._ev("send_out", "Go, %s!" % buddy.def.name, {"side": 0, "uid": buddy.uid, "slot": 1}))
	ev.append(BattleEngine._ev("tip", "A double battle! Two heroes fight on each side. Pick a move for each, and who it hits.", {}))


static func _alive_indices(s: BattleState, side: int) -> Array:
	var out: Array = []
	for f: Fighter in s.teams[side]:
		if f.alive():
			out.append(f.index)
	return out


## The hero in a place (0 or 1) on a side, or null.
static func in_slot(s: BattleState, side: int, slot: int) -> Fighter:
	var i := int(s.slots[side][slot])
	return null if i < 0 else s.teams[side][i]


## The places on a side that hold a hero who can still fight.
static func live_slots(s: BattleState, side: int) -> Array:
	var out: Array = []
	for slot in 2:
		var f := in_slot(s, side, slot)
		if f != null and f.alive():
			out.append(slot)
	return out


## The place a hero stands in, or -1.
static func slot_of(s: BattleState, f: Fighter) -> int:
	return (s.slots[f.side] as Array).find(f.index)


## Points `active` at a hero and its target so the engine's helpers (move lists, checks, the autopilot) see them.
static func focus(s: BattleState, actor: Fighter, target: Fighter) -> void:
	if actor != null:
		s.active[actor.side] = actor.index
	if target != null:
		s.active[target.side] = target.index


## The foe in place `slot` on the other side, or the other foe if that one is down.
static func target_in(s: BattleState, side: int, slot: int) -> Fighter:
	var t := in_slot(s, 1 - side, clampi(slot, 0, 1))
	if t != null and t.alive():
		return t
	t = in_slot(s, 1 - side, 1 - clampi(slot, 0, 1))
	return t if t != null and t.alive() else null


## Why an action can't be used in a double battle ("" when it can). `slot` is the hero's place.
static func check_action(s: BattleState, slot: int, action: Dictionary) -> String:
	var actor := in_slot(s, 0, slot)
	if actor == null or not actor.alive():
		return "That hero can't fight."
	if not KINDS.has(str(action.get("kind", ""))):
		return "In a double battle you can FIGHT, GUARD, use an ITEM or an ULTIMATE."
	focus(s, actor, target_in(s, 0, int(action.get("target", 0))))
	return BattleEngine.check_action(s, action)


## The other side's plan for its hero in `slot`: it picks the target it can hurt most.
static func _enemy_plan(s: BattleState, slot: int) -> Dictionary:
	var e := in_slot(s, 1, slot)
	var best_plan := {}
	var best_slot := 0
	var best_dmg := -1
	var switched := s.trainer_switched
	s.trainer_switched = true   # no switching in a double battle
	for ts in live_slots(s, 0):
		var t := in_slot(s, 0, ts)
		focus(s, e, t)
		var plan := BattleEngine.enemy_action(s)
		var dmg := 0
		if str(plan.get("kind", "")) == "move":
			dmg = int(BattleEngine.damage_against(s.content, e, str(plan["move"]), t)["damage"])
			# a little variety: the same two foes don't always pile on one hero
			if BattleEngine.chance_roll(s, e, "double_target_%d" % ts, 25):
				dmg += t.max_hp / 6
			if dmg >= t.hp:
				dmg += 1000   # finish one off
		if dmg > best_dmg:
			best_dmg = dmg
			best_plan = plan
			best_slot = ts
	s.trainer_switched = switched
	if best_plan.is_empty():
		best_plan = {"kind": "move", "move": MoveDef.WILD_SWING}
	if str(best_plan.get("kind", "")) == "switch":
		best_plan = {"kind": "move", "move": MoveDef.WILD_SWING}
	best_plan["target"] = best_slot
	return best_plan


## Plays one whole double-battle turn. `actions` holds the player's action for place 0 and place 1 (each may carry
## "target": the foe's place). Returns the events, like BattleEngine.take_turn.
static func take_turn(s: BattleState, actions: Array) -> Array:
	var ev: Array = []
	for side in 2:
		for f: Fighter in s.teams[side]:
			f.guarding = false
			f.dodging = false
			f.countering = false
	var hp_before := {}
	for f: Fighter in s.teams[1]:
		hp_before[f.uid] = f.hp
	# the player's plans (a missing or unusable one falls back to the autopilot's best move)
	var plans: Array = []   # {"fighter", "plan", "target"}
	for slot in 2:
		var actor := in_slot(s, 0, slot)
		if actor == null or not actor.alive():
			continue
		var a: Dictionary = (actions[slot] as Dictionary).duplicate() if slot < actions.size() and actions[slot] is Dictionary else {}
		if a.is_empty() or check_action(s, slot, a) != "":
			focus(s, actor, target_in(s, 0, 0))
			a = BattleEngine.auto_action(s)
			a["target"] = slot_of(s, s.fighter(1)) if s.fighter(1) != null else 0
		if str(a["kind"]) == "ultimate":
			a = {"kind": "ultimate", "move": actor.def.ultimate, "target": int(a.get("target", 0))}
		plans.append({"fighter": actor, "plan": a, "target": int(a.get("target", 0))})
	for slot in 2:
		var e := in_slot(s, 1, slot)
		if e == null or not e.alive():
			continue
		var p := _enemy_plan(s, slot)
		plans.append({"fighter": e, "plan": p, "target": int(p["target"])})
	# items and guards first, in team order
	for entry in plans:
		var actor: Fighter = entry["fighter"]
		var plan: Dictionary = entry["plan"]
		match str(plan.get("kind", "")):
			"item":
				focus(s, actor, null)
				if actor.side == 1:
					s.trainer_healed.append(actor.uid)
				BattleEngine._use_item(s, plan, ev)
			"guard":
				if BattleEngine._can_act_through_sleep(actor, ev):
					_guard(s, actor, str(plan.get("style", "block")), ev)
			"move", "special_move":
				var tech := s.content.get_move(str(plan["move"]))
				if (actor.status != "sleep" or actor.sleep_turns == 0) and tech.turn_trait == "brace":
					actor.guarding = true
					actor.last_guard_turn = s.turn
				elif (actor.status != "sleep" or actor.sleep_turns == 0) and tech.turn_trait == "counter":
					actor.countering = true
					actor.last_guard_turn = s.turn
	# attacks: highest priority first, then the fastest (the player's side first on a tie)
	var order: Array = plans.filter(func(en: Dictionary) -> bool:
		return str(en["plan"].get("kind", "")) in ["move", "special_move", "ultimate", "charge"])
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := _priority(s, a["plan"])
		var pb := _priority(s, b["plan"])
		if pa != pb:
			return pa > pb
		var sa := (a["fighter"] as Fighter).effective_speed()
		var sb := (b["fighter"] as Fighter).effective_speed()
		if sa != sb:
			return sa > sb
		return (a["fighter"] as Fighter).side < (b["fighter"] as Fighter).side)
	for entry in order:
		var actor: Fighter = entry["fighter"]
		if not actor.alive() or s.result != "" or slot_of(s, actor) < 0:
			continue
		var plan: Dictionary = entry["plan"]
		if not BattleEngine._can_act_through_sleep(actor, ev):
			continue
		if str(plan["kind"]) == "charge":
			actor.charging = true
			ev.append(BattleEngine._ev("charge", "%s is gathering power!" % actor.def.name, {"side": actor.side, "uid": actor.uid}))
			ev.append(BattleEngine._ev("tip", "A huge attack is coming next turn. Tip: GUARD to take half damage!", {}))
			continue
		var target := target_in(s, actor.side, int(entry["target"]))
		if target == null:
			continue
		focus(s, actor, target)
		BattleEngine._use_move(s, actor, str(plan["move"]), target, bool(plan.get("charged", false)), ev, str(plan["kind"]) == "ultimate")
		if live_slots(s, 0).is_empty() or live_slots(s, 1).is_empty():
			if s.alive_count(0) == 0 or s.alive_count(1) == 0:
				break
	# burns, boss phases and the rewind, then knock-outs and who comes out next
	for side in 2:
		for slot in live_slots(s, side):
			var f := in_slot(s, side, slot)
			if f.status == "burn":
				var lost := mini(f.hp, maxi(1, f.max_hp / 16))
				f.hp -= lost
				ev.append(BattleEngine._ev("burn", "%s lost %d HP to burn." % [f.def.name, lost], {"uid": f.uid, "side": side, "hp_after": f.hp, "hp_lost": lost}))
				if BattleEngine._trust_surrender(s, f, ev):
					continue
				if not f.alive():
					ev.append(BattleEngine._ev("ko", "%s was knocked out!" % f.def.name, {"side": side, "uid": f.uid}))
	for slot in live_slots(s, 1):
		var foe := in_slot(s, 1, slot)
		focus(s, null, foe)
		BattleEngine._check_phases(s, foe, int(hp_before.get(foe.uid, foe.hp)), ev)
		BattleEngine._rewind(s, foe, int(hp_before.get(foe.uid, foe.hp)), ev)
	_after_attacks(s, ev)
	for team: Array in s.teams:
		for f: Fighter in team:
			if not f.alive() or s.result != "":
				f.status = ""
				f.sleep_turns = 0
				f.stages.clear()
			if s.result != "":
				f.ultimate_meter = 0
	_point_active(s)
	s.turn += 1
	return ev


static func _priority(s: BattleState, plan: Dictionary) -> int:
	if str(plan.get("kind", "")) in ["move", "special_move", "ultimate"] and s.content.moves.has(str(plan.get("move", ""))):
		return s.content.get_move(str(plan["move"])).priority
	return 0


static func _guard(s: BattleState, g: Fighter, style: String, ev: Array) -> void:
	match style:
		"dodge":
			g.dodging = true
			g.last_dodge_turn = s.turn
			ev.append(BattleEngine._ev("guard", "%s gets ready to dodge!" % g.def.name, {"side": g.side, "uid": g.uid, "style": "dodge"}))
		"counter":
			g.countering = true
			g.last_guard_turn = s.turn
			ev.append(BattleEngine._ev("guard", "%s gets ready to counter!" % g.def.name, {"side": g.side, "uid": g.uid, "style": "counter"}))
		_:
			g.guarding = true
			g.last_guard_turn = s.turn
			ev.append(BattleEngine._ev("guard", "%s is guarding! Damage is cut in half this turn." % g.def.name, {"side": g.side, "uid": g.uid, "style": "block"}))


## Knock-outs: the battle ends when a side has no one left; otherwise the next hero in the team fills each empty place.
static func _after_attacks(s: BattleState, ev: Array) -> void:
	if s.alive_count(0) == 0:
		s.result = "defeat"
		s.phase = "over"
		ev.append(BattleEngine._ev("defeat", "All your Humanmons are knocked out... You lost.", {}))
		return
	if s.alive_count(1) == 0:
		s.result = "victory"
		s.phase = "over"
		ev.append(BattleEngine._ev("victory", "You won the battle!", {}))
		return
	for side in [1, 0]:
		for slot in 2:
			var f := in_slot(s, side, slot)
			if f != null and f.alive():
				continue
			var next: Fighter = null
			for c: Fighter in s.teams[side]:
				if c.alive() and not (s.slots[side] as Array).has(c.index):
					next = c
					break
			if next == null:
				s.slots[side][slot] = -1
				continue
			s.slots[side][slot] = next.index
			var line := ""
			if side == 1:
				line = ("%s %s out %s!" % [s.trainer_name, "send" if s.trainer_name.contains(" and ") else "sends", next.def.name]) if s.trainer_name != "" else ("%s steps in!" % next.def.name)
			else:
				next.fought = true
				line = "Go, %s!" % next.def.name
			ev.append(BattleEngine._ev("send_out", line, {"side": side, "uid": next.uid, "slot": slot}))
	if s.turn >= BattleEngine.TURN_CAP:
		s.result = "draw"
		s.phase = "over"
		ev.append(BattleEngine._ev("draw", "The battle went on too long. It's a draw.", {}))


## After a turn, `active` points at each side's first hero still standing (the screen and menus start there).
static func _point_active(s: BattleState) -> void:
	for side in 2:
		for slot in live_slots(s, side):
			s.active[side] = int(s.slots[side][slot])
			break


## The autopilot for tests: the best move for each of your heroes, on the foe it hurts most (GUARD a charged boss).
static func auto_actions(s: BattleState) -> Array:
	var out: Array = [{}, {}]
	for slot in live_slots(s, 0):
		var actor := in_slot(s, 0, slot)
		var best := {}
		var best_dmg := -1
		for ts in live_slots(s, 1):
			var t := in_slot(s, 1, ts)
			focus(s, actor, t)
			if t.charging and BattleEngine.can_guard(s):
				best = {"kind": "guard"}
				break
			var a := BattleEngine.auto_action(s)
			var dmg := int(BattleEngine.damage_against(s.content, actor, str(a.get("move", MoveDef.WILD_SWING)), t)["damage"]) if str(a["kind"]) == "move" else 0
			if dmg > best_dmg:
				best_dmg = dmg
				best = a
				best["target"] = ts
		out[slot] = best
	return out


## Plays a whole double battle with the autopilot (tests). Returns {"result", "turns"}.
static func simulate(content: ContentDB, party: Array, encounter_id: String, options: Dictionary = {}) -> Dictionary:
	var r := BattleEngine.create_battle(content, party, encounter_id, options)
	var s: BattleState = r["state"]
	if s == null:
		return {"result": "error", "turns": 0, "errors": r["errors"]}
	var turns := 0
	while s.result == "" and turns < 120:
		take_turn(s, auto_actions(s))
		turns += 1
	return {"result": s.result, "turns": turns, "state": s}
