class_name BattleEngine
extends RefCounted
## The single authoritative rules implementation. Gameplay, previews and tests all call these
## static functions. Nothing here touches nodes, timers, animation or frame rate.
##
## Typical flow:
##   var r := BattleEngine.create_battle(content, party_ids, encounter_id, options)
##   BattleEngine.start_round(state)            # Energy, intents revealed once
##   BattleEngine.preview_plan(state, plan)     # same resolver on a deep copy
##   BattleEngine.resolve_round(state, plan)    # mutates state, returns events
##   BattleEngine.choose_replacement(...)       # if state.phase == "replacement"
##
## Plan format:
##   {"actions": {uid: {"kind": "move"|"strike"|"guard"|"switch", "move": id,
##                      "target_slot": int, "switch_to": uid}},
##    "power": {"id": "mend"|"haste", "target": uid}}   # power optional / {}

const MAX_ENERGY := 5
const MAX_CHARGE := 3
const START_ENERGY := 1
const ACTIVE_SLOTS := 2
const DEFAULT_ROUND_CAP := 60


# ------------------------------------------------------------------ creation

static func full_gauntlet(defs: Array) -> bool:
	if defs.size() != 6:
		return false
	var seen := {}
	for d in defs:
		seen[(d as CharacterDef).affinity] = true
	return seen.size() == 6


## Returns {"state": BattleState or null, "errors": Array[String]}.
static func create_battle(content: ContentDB, party_ids: Array, encounter_id: String, options: Dictionary = {}) -> Dictionary:
	var errors: Array[String] = []
	if content == null or not content.is_valid():
		errors.append("Content is invalid; fix content errors before starting a battle.")
		return {"state": null, "errors": errors}
	if party_ids.is_empty() or party_ids.size() > 6:
		errors.append("Party must have 1-6 Humanmons (got %d)." % party_ids.size())
	var seen := {}
	var party_defs: Array = []
	for pid in party_ids:
		var id := str(pid)
		if seen.has(id):
			errors.append("Humanmon '%s' appears twice in the party." % id)
			continue
		seen[id] = true
		if not content.characters.has(id):
			errors.append("Unknown Humanmon id '%s'." % id)
			continue
		var d: CharacterDef = content.characters[id]
		if d.kind != "humanmon":
			errors.append("'%s' is not a Humanmon and cannot join the party." % id)
			continue
		party_defs.append(d)
	if not content.encounters.has(encounter_id):
		errors.append("Unknown encounter id '%s'." % encounter_id)
	if not errors.is_empty():
		return {"state": null, "errors": errors}

	var enc: EncounterDef = content.encounters[encounter_id]
	var s := BattleState.new()
	s.content = content
	s.encounter_id = encounter_id
	s.round_cap = int(options.get("round_cap", DEFAULT_ROUND_CAP))
	var powers: Variant = options.get("powers", enc.powers)
	for p in powers:
		if BattleState.POWERS.has(str(p)):
			s.powers_unlocked.append(str(p))
		else:
			errors.append("Unknown Gauntlet Power '%s'." % str(p))
	for i in party_defs.size():
		var c := _make_combatant(party_defs[i], 0, i, "P%d_%s" % [i + 1, (party_defs[i] as CharacterDef).id])
		s.combatants.append(c)
		s.by_uid[c.uid] = c
	for i in enc.enemy_ids.size():
		var ed: CharacterDef = content.characters[enc.enemy_ids[i]]
		var c := _make_combatant(ed, 1, i, "E%d_%s" % [i + 1, ed.id])
		s.combatants.append(c)
		s.by_uid[c.uid] = c
	for side in [0, 1]:
		var members := s.side_members(side)
		var row: Array = []
		for i in mini(ACTIVE_SLOTS, members.size()):
			row.append((members[i] as Combatant).uid)
		s.active[side] = row
	s.charge = 1 if full_gauntlet(party_defs) else 0
	s.phase = "setup"
	if not errors.is_empty():
		return {"state": null, "errors": errors}
	return {"state": s, "errors": errors}


static func _make_combatant(d: CharacterDef, side: int, index: int, uid: String) -> Combatant:
	var c := Combatant.new()
	c.def = d
	c.side = side
	c.party_index = index
	c.uid = uid
	c.hp = d.hp
	c.energy = START_ENERGY if d.uses_energy else 0
	return c


# ------------------------------------------------------------------ events

static func _emit(state: BattleState, ev: Array, type: String, data: Dictionary, text: String = "") -> Dictionary:
	data["type"] = type
	data["round"] = state.round_no
	data["text"] = text
	if state.current_action != "" and not data.has("action_id"):
		data["action_id"] = state.current_action
	ev.append(data)
	return data


static func _n(c: Combatant) -> String:
	return c.def.name if c != null else "?"


# ------------------------------------------------------------------ round start

static func start_round(state: BattleState) -> Array:
	var ev: Array = []
	if state.result != "":
		return ev
	if not state.pending_replacements.is_empty():
		push_error("start_round: replacements are still pending")
		_emit(state, ev, "error", {"errors": ["Choose replacements before the next round."]}, "Choose replacements first.")
		return ev
	state.round_no += 1
	state.first_action_done = false
	state.haste_uid = ""
	state.current_action = ""
	state.damage_last_round = state.damage_this_round
	state.damage_this_round = {}
	_emit(state, ev, "round_started", {}, "--- Round %d ---" % state.round_no)
	for c in state.combatants:
		var cc: Combatant = c
		if cc.alive() and cc.def.uses_energy:
			_gain_energy(state, cc, 1, "round start", ev, false)
	_generate_intents(state, ev)
	state.phase = "planning"
	return ev


# ------------------------------------------------------------------ enemy intents

static func _generate_intents(state: BattleState, ev: Array) -> void:
	state.intents = []
	for slot in (state.active[1] as Array).size():
		var e := state.active_at(1, slot)
		if e == null or not e.alive():
			continue
		if e.def.is_boss():
			_boss_intents(state, e)
		else:
			_enemy_intent(state, e)
	var lines: Array[String] = []
	for it in state.intents:
		lines.append(describe_intent(state, it))
	_emit(state, ev, "intents_revealed", {"intents": state.intents.duplicate(true)}, "Intents: " + "; ".join(lines))


static func _add_intent(state: BattleState, actor: Combatant, kind: String, move_id: String, target_slot: int, target_side: int, rule: String) -> void:
	var order := 0
	for it in state.intents:
		if str(it["actor"]) == actor.uid:
			order += 1
	state.intents.append({
		"id": state.next_intent_id, "actor": actor.uid, "kind": kind, "move": move_id,
		"target_slot": target_slot, "target_side": target_side, "rule": rule, "order": order,
	})
	state.next_intent_id += 1


static func _cooldown_ready(state: BattleState, c: Combatant, m: MoveDef) -> bool:
	return int(c.cooldowns.get(m.id, 0)) <= state.round_no


static func _enemy_intent(state: BattleState, e: Combatant) -> void:
	for entry in e.def.ai:
		var m: MoveDef = state.content.get_move(str(entry["move"]))
		if m == null:
			continue
		var need := int(entry.get("min_energy", m.cost))
		if e.def.uses_energy and (e.energy < m.cost or e.energy < need):
			continue
		if not _cooldown_ready(state, e, m):
			continue
		var rule := str(entry.get("target", "lowest_hp_pct"))
		var t := _pick_target(state, e, m, rule)
		if t.x == -2:
			continue
		if m.cooldown > 0:
			e.cooldowns[m.id] = state.round_no + m.cooldown
		_add_intent(state, e, "move", m.id, t.x, t.y, rule)
		return
	var strike: MoveDef = state.content.get_move("strike")
	var ts := _pick_target(state, e, strike, e.def.strike_target)
	_add_intent(state, e, "strike", "strike", ts.x, ts.y, e.def.strike_target)


static func _boss_intents(state: BattleState, b: Combatant) -> void:
	var n := int(b.def.boss.get("actions_per_round", 1))
	var used: Array[String] = []
	if b.charging != "":
		var cm: MoveDef = state.content.get_move(b.charging)
		var rule := str(b.flags.get("charge_rule", "lowest_hp_pct"))
		var t := _pick_target(state, b, cm, rule)
		if t.x != -2:
			_add_intent(state, b, "release", cm.id, t.x, t.y, rule)
		used.append(b.charging)
		b.charging = ""
	var phases: Array = b.def.boss["phases"]
	var pattern: Array = (phases[clampi(b.phase, 0, phases.size() - 1)] as Dictionary)["pattern"]
	for entry in pattern:
		if state.intents.filter(func(x): return str(x["actor"]) == b.uid).size() >= n:
			break
		var mid := str(entry["move"])
		if used.has(mid):
			continue
		var m: MoveDef = state.content.get_move(mid)
		if m == null or not _cooldown_ready(state, b, m):
			continue
		var rule := str(entry.get("target", "lowest_hp_pct"))
		var t := _pick_target(state, b, m, rule)
		if t.x == -2:
			continue
		used.append(mid)
		if m.cooldown > 0:
			b.cooldowns[mid] = state.round_no + m.cooldown
		if m.charged:
			b.flags["charge_rule"] = rule
			_add_intent(state, b, "charge", mid, t.x, t.y, rule)
		else:
			_add_intent(state, b, "move", mid, t.x, t.y, rule)
	while state.intents.filter(func(x): return str(x["actor"]) == b.uid).size() < n:
		var strike: MoveDef = state.content.get_move("strike")
		var ts := _pick_target(state, b, strike, b.def.strike_target)
		if ts.x == -2:
			break
		_add_intent(state, b, "strike", "strike", ts.x, ts.y, b.def.strike_target)


## Returns Vector2i(slot, side). slot -1 = spread/no slot, -2 = no valid target.
static func _pick_target(state: BattleState, actor: Combatant, m: MoveDef, rule: String) -> Vector2i:
	var own := actor.side
	var opp := 1 - actor.side
	if m.target == "all_enemies":
		return Vector2i(-1, opp) if not state.living_active(opp).is_empty() else Vector2i(-2, opp)
	if m.target == "self" or m.target == "self_or_ally" or m.target == "ally":
		return Vector2i(state.slot_of(actor.uid), own)
	var cands: Array = []   # slots with living occupants, left to right
	for slot in (state.active[opp] as Array).size():
		var c := state.active_at(opp, slot)
		if c != null and c.alive():
			cands.append(slot)
	if cands.is_empty():
		return Vector2i(-2, opp)
	var best: int = cands[0]
	match rule:
		"left":
			best = cands[0]
		"right":
			best = cands[cands.size() - 1]
		"highest_atk":
			best = _best_slot(state, opp, cands, func(c: Combatant): return c.def.atk)
		"most_damage_last_round":
			var dm: Dictionary = state.damage_last_round.get(actor.uid, {})
			var top := -1
			var top_slot := -1
			for slot in cands:
				var c := state.active_at(opp, slot)
				var d := int(dm.get(c.uid, 0))
				if d > top:
					top = d
					top_slot = slot
			if top > 0:
				best = top_slot
			else:
				best = _best_slot(state, opp, cands, func(c: Combatant): return c.def.atk)
		"best_matchup":
			best = _best_slot(state, opp, cands, func(c: Combatant): return int(_compute_hit(state, actor, c, m, true)["damage"]) if m.power > 0 else 0)
		_:
			# lowest_hp_pct (default)
			best = cands[0]
			for slot in cands:
				var c := state.active_at(opp, slot)
				var cb := state.active_at(opp, best)
				if c.hp_pct_less_than(cb):
					best = slot
	return Vector2i(best, opp)


## Highest score wins; ties go to the leftmost slot.
static func _best_slot(state: BattleState, side: int, cands: Array, score: Callable) -> int:
	var best: int = cands[0]
	var best_score: int = int(score.call(state.active_at(side, best)))
	for slot in cands:
		var sc: int = int(score.call(state.active_at(side, slot)))
		if sc > best_score:
			best = slot
			best_score = sc
	return best


# ------------------------------------------------------------------ planning queries

static func actors_needing_orders(state: BattleState) -> Array:
	return state.living_active(0)


static func move_target_slots(state: BattleState, actor: Combatant, m: MoveDef) -> Array:
	## Valid target slots at planning time.
	var out: Array = []
	match m.target:
		"enemy":
			for slot in (state.active[1] as Array).size():
				var c := state.active_at(1, slot)
				if c != null and c.alive():
					out.append(slot)
		"ally":
			for slot in (state.active[actor.side] as Array).size():
				var c := state.active_at(actor.side, slot)
				if c != null and c.alive() and c.uid != actor.uid:
					out.append(slot)
		"self_or_ally":
			for slot in (state.active[actor.side] as Array).size():
				var c := state.active_at(actor.side, slot)
				if c != null and c.alive():
					out.append(slot)
		_:
			out.append(-1)
	return out


## Every choice for one active Humanmon with enabled flag and a plain-language reason.
static func action_options(state: BattleState, uid: String) -> Array:
	var out: Array = []
	var c := state.get_c(uid)
	if c == null:
		return out
	for mid in c.def.move_ids:
		var m: MoveDef = state.content.get_move(mid)
		var opt := {"kind": "move", "move": mid, "cost": m.cost, "enabled": true, "reason": ""}
		if c.energy < m.cost:
			opt["enabled"] = false
			opt["reason"] = "Needs %d Energy (has %d)." % [m.cost, c.energy]
		elif move_target_slots(state, c, m).is_empty():
			opt["enabled"] = false
			opt["reason"] = "No valid target." if m.target == "enemy" else "No active ally to target."
		out.append(opt)
	out.append({"kind": "strike", "move": "strike", "cost": 0, "enabled": true, "reason": ""})
	var g := {"kind": "guard", "move": "", "cost": 0, "enabled": true, "reason": ""}
	if c.last_guard_round == state.round_no - 1:
		g["enabled"] = false
		g["reason"] = "Guarded last round (no Guard two rounds in a row)."
	out.append(g)
	var sw := {"kind": "switch", "move": "", "cost": 0, "enabled": true, "reason": ""}
	if state.living_reserves(0).is_empty():
		sw["enabled"] = false
		sw["reason"] = "No living reserves."
	out.append(sw)
	return out


static func power_options(state: BattleState) -> Array:
	var out: Array = []
	for pid in state.powers_unlocked:
		var p: Dictionary = BattleState.POWERS[pid]
		var ok := state.charge >= int(p["cost"])
		out.append({"id": pid, "name": p["name"], "cost": p["cost"], "enabled": ok,
			"reason": "" if ok else "Needs %d Charge (have %d)." % [p["cost"], state.charge], "text": p["text"]})
	return out


static func validate_plan(state: BattleState, plan: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	if state.phase != "planning":
		errs.append("Not in planning (phase is '%s')." % state.phase)
		return errs
	var actions: Dictionary = plan.get("actions", {})
	var switch_targets := {}
	for c in state.living_active(0):
		if not actions.has((c as Combatant).uid):
			errs.append("%s has no action." % _n(c))
	for uid in actions:
		var c := state.get_c(str(uid))
		if c == null or c.side != 0:
			errs.append("Unknown actor '%s'." % str(uid))
			continue
		if not c.alive():
			errs.append("%s is knocked out and cannot act." % _n(c))
			continue
		if not state.is_active(c.uid):
			errs.append("%s is not active." % _n(c))
			continue
		var a: Dictionary = actions[uid]
		var kind := str(a.get("kind", ""))
		match kind:
			"strike":
				if (state.living_active(1)).is_empty():
					errs.append("No enemy to Strike.")
			"guard":
				if c.last_guard_round == state.round_no - 1:
					errs.append("%s guarded last round and cannot Guard again." % _n(c))
			"switch":
				var to := state.get_c(str(a.get("switch_to", "")))
				if to == null or to.side != 0:
					errs.append("%s: choose a reserve to switch in." % _n(c))
				elif not to.alive():
					errs.append("%s is knocked out and cannot switch in." % _n(to))
				elif state.is_active(to.uid):
					errs.append("%s is already active." % _n(to))
				elif switch_targets.has(to.uid):
					errs.append("%s cannot fill both slots." % _n(to))
				else:
					switch_targets[to.uid] = true
			"move":
				var mid := str(a.get("move", ""))
				if not c.def.move_ids.has(mid):
					errs.append("%s does not know move '%s'." % [_n(c), mid])
					continue
				var m: MoveDef = state.content.get_move(mid)
				if c.energy < m.cost:
					errs.append("%s needs %d Energy for %s (has %d)." % [_n(c), m.cost, m.name, c.energy])
				var slots := move_target_slots(state, c, m)
				if slots.is_empty():
					errs.append("%s has no valid target for %s." % [_n(c), m.name])
				elif not slots.has(-1) and not slots.has(int(a.get("target_slot", -9))):
					errs.append("%s: invalid target for %s." % [_n(c), m.name])
			_:
				errs.append("%s has an unknown action '%s'." % [_n(c), kind])
	var power: Dictionary = plan.get("power", {})
	if not power.is_empty():
		var pid := str(power.get("id", ""))
		if not state.powers_unlocked.has(pid):
			errs.append("Gauntlet Power '%s' is not unlocked." % pid)
		else:
			var cost := int(BattleState.POWERS[pid]["cost"])
			if state.charge < cost:
				errs.append("%s needs %d Charge (have %d)." % [BattleState.POWERS[pid]["name"], cost, state.charge])
			var t := state.get_c(str(power.get("target", "")))
			if t == null or t.side != 0 or not t.alive() or not state.is_active(t.uid):
				errs.append("%s needs a living active ally as its target." % BattleState.POWERS[pid]["name"])
			elif pid == "haste":
				var ta: Dictionary = actions.get(t.uid, {})
				var k := str(ta.get("kind", ""))
				if k == "switch" or k == "guard":
					errs.append("Haste would be wasted: %s is using %s (Haste only speeds up a move or Strike)." % [_n(t), k.capitalize()])
	return errs


# ------------------------------------------------------------------ resolution

static func resolve_round(state: BattleState, plan: Dictionary) -> Array:
	var ev: Array = []
	var errs := validate_plan(state, plan)
	if not errs.is_empty():
		_emit(state, ev, "error", {"errors": errs}, "Plan rejected: " + " ".join(errs))
		return ev
	var actions: Dictionary = plan.get("actions", {})
	var start_order: Array = (state.active[0] as Array).duplicate()

	# 1. Gauntlet Power
	var power: Dictionary = plan.get("power", {})
	if not power.is_empty():
		state.current_action = "POWER"
		_resolve_power(state, power, ev)
		state.current_action = ""

	# 2. Switches (player side, left slot first; enemies do not switch in this prototype)
	for slot in start_order.size():
		var uid := str(start_order[slot])
		if not actions.has(uid):
			continue
		var a: Dictionary = actions[uid]
		if str(a["kind"]) == "switch":
			state.current_action = "P:" + uid
			_do_switch(state, 0, slot, str(a["switch_to"]), "switch action", ev)
			state.current_action = ""

	# 3. Guard takes effect
	for uid in start_order:
		if not actions.has(uid):
			continue
		var a: Dictionary = actions[uid]
		if str(a["kind"]) == "guard":
			var c := state.get_c(str(uid))
			state.current_action = "P:" + str(uid)
			c.guarding = true
			c.last_guard_round = state.round_no
			_emit(state, ev, "guarded", {"actor": c.uid}, "%s braces (Guard: x0.5 damage this round)." % _n(c))
			_gain_energy(state, c, 1, "Guard", ev)
			state.current_action = ""

	# 4-6. Queue: Hasted ally, Quick moves, normal moves (re-sorted after every action)
	var entries: Array = []
	var idx := 0
	for uid in start_order:
		if not actions.has(uid):
			continue
		var a: Dictionary = actions[uid]
		var kind := str(a["kind"])
		if kind == "move" or kind == "strike":
			entries.append({"side": 0, "actor": str(uid), "kind": kind,
				"move": str(a.get("move", "strike")) if kind == "move" else "strike",
				"target_slot": int(a.get("target_slot", -1)), "quick_override": false,
				"index": idx, "action_id": "P:" + str(uid)})
			idx += 1
	for it in state.intents:
		entries.append({"side": 1, "actor": str(it["actor"]), "kind": str(it["kind"]),
			"move": str(it["move"]), "target_slot": int(it["target_slot"]), "quick_override": false,
			"index": idx, "action_id": "E:%d" % int(it["id"]), "intent_id": int(it["id"])})
		idx += 1
	if not power.is_empty() and str(power["id"]) == "haste":
		state.haste_uid = str(power["target"])
	var delayed: Array = []
	while not entries.is_empty() and state.result == "":
		sort_queue(state, entries)
		var e: Dictionary = entries.pop_front()
		_resolve_entry(state, e, entries, delayed, ev, false)
	state.current_action = ""
	_end_of_round(state, delayed, ev)
	return ev


## Sort key: [bracket, slowed, -SPD, side, slot, plan index]. Fully ordered => deterministic.
## bracket 0 = Hasted ally, 1 = Quick (move tag or Speed Lend), 2 = normal.
## Slow only reorders within a bracket; Haste ignores Slow.
static func order_key(state: BattleState, e: Dictionary) -> Array:
	var actor := state.get_c(str(e["actor"]))
	var m: MoveDef = state.content.get_move(str(e["move"]))
	var bracket := 2
	if int(e["side"]) == 0 and state.haste_uid != "" and state.haste_uid == str(e["actor"]):
		bracket = 0
	elif (m != null and m.quick and str(e["kind"]) != "charge") or bool(e.get("quick_override", false)):
		bracket = 1
	var slowed := 0
	if bracket != 0 and actor != null and actor.has_status("slow", state.round_no):
		slowed = 1
	var spd := actor.def.spd if actor != null else 0
	var slot := state.slot_of(str(e["actor"]))
	if slot < 0:
		slot = 9
	return [bracket, slowed, -spd, int(e["side"]), slot, int(e["index"])]


static func sort_queue(state: BattleState, entries: Array) -> void:
	entries.sort_custom(func(a, b): return _key_less(order_key(state, a), order_key(state, b)))


static func _key_less(ka: Array, kb: Array) -> bool:
	for i in ka.size():
		if ka[i] != kb[i]:
			return ka[i] < kb[i]
	return false


static func _resolve_entry(state: BattleState, e: Dictionary, pending: Array, delayed: Array, ev: Array, is_delayed: bool) -> void:
	var actor := state.get_c(str(e["actor"]))
	state.current_action = str(e["action_id"])
	var m: MoveDef = state.content.get_move(str(e["move"]))
	var mname := m.name if m != null else str(e["move"])
	if actor == null or actor.ko:
		_emit(state, ev, "action_canceled", {"actor": str(e["actor"]), "move": str(e["move"]), "cause": "knocked out before acting"},
			"%s is knocked out and cannot use %s." % [_n(actor), mname])
		return
	if not state.is_active(actor.uid):
		_emit(state, ev, "action_canceled", {"actor": actor.uid, "move": str(e["move"]), "cause": "not active"},
			"%s is no longer active; %s is canceled." % [_n(actor), mname])
		return
	if actor.statuses.has("stagger") and not is_delayed:
		actor.statuses.erase("stagger")
		actor.stagger_immune_until = state.round_no + 1
		_emit(state, ev, "status_changed", {"target": actor.uid, "status": "stagger", "change": "consumed"},
			"%s's Stagger is used up (immune to Stagger through round %d)." % [_n(actor), state.round_no + 1])
		if actor.def.is_boss():
			delayed.append(e)
			_emit(state, ev, "action_delayed", {"actor": actor.uid, "move": str(e["move"]), "cause": "Stagger (boss)"},
				"%s is Staggered: %s is delayed to the end of the round." % [_n(actor), mname])
		else:
			_emit(state, ev, "action_canceled", {"actor": actor.uid, "move": str(e["move"]), "cause": "Staggered"},
				"%s is Staggered and loses %s." % [_n(actor), mname])
		return
	if m == null:
		_emit(state, ev, "action_canceled", {"actor": actor.uid, "move": str(e["move"]), "cause": "missing move data"}, "Missing move data.")
		return
	if str(e["kind"]) == "charge":
		actor.charging = m.id
		_mark_first_action(state, actor, ev)
		_emit(state, ev, "action_started", {"actor": actor.uid, "move": m.id, "targets": [], "cost": 0, "charge": true},
			"%s begins charging %s! It will strike next round." % [_n(actor), m.name])
		return
	var tr := _resolve_targets(state, actor, m, int(e["target_slot"]))
	var targets: Array = tr["list"]
	if targets.is_empty():
		_emit(state, ev, "action_fizzled", {"actor": actor.uid, "move": m.id, "cause": str(tr["note"])},
			"%s's %s fizzles (%s)." % [_n(actor), m.name, str(tr["note"])])
		return
	var cost := 0
	if actor.def.uses_energy and str(e["kind"]) != "release":
		cost = m.cost
		if actor.energy < cost:
			_emit(state, ev, "action_canceled", {"actor": actor.uid, "move": m.id, "cause": "not enough Energy"},
				"%s lacks Energy for %s." % [_n(actor), m.name])
			return
		actor.energy -= cost
	var tnames: Array[String] = []
	var tuids: Array = []
	for t in targets:
		tnames.append(_n(t))
		tuids.append((t as Combatant).uid)
	var note := str(tr["note"])
	_emit(state, ev, "action_started", {"actor": actor.uid, "move": m.id, "targets": tuids, "cost": cost, "redirect": note},
		"%s uses %s -> %s%s." % [_n(actor), m.name, ", ".join(tnames), (" (" + note + ")") if note != "" else ""])
	_mark_first_action(state, actor, ev)
	var single := m.target == "enemy"
	for t in targets:
		var tc: Combatant = t
		if m.is_damaging():
			_deal_damage(state, actor, tc, m, single, ev)
			if state.result != "":
				return
		if tc.alive():
			_apply_effects(state, actor, tc, m, "target", pending, ev)
	if actor.alive():
		_apply_effects(state, actor, actor, m, "self", pending, ev)


static func _mark_first_action(state: BattleState, actor: Combatant, ev: Array) -> void:
	if state.first_action_done:
		return
	state.first_action_done = true
	if actor.def.passive == "speed_force":
		_gain_energy(state, actor, 1, "Speed Force (acted first)", ev)


## Returns {"list": Array[Combatant], "note": String}
static func _resolve_targets(state: BattleState, actor: Combatant, m: MoveDef, target_slot: int) -> Dictionary:
	var opp := 1 - actor.side
	match m.target:
		"enemy":
			var taunter := taunter_of(state, opp)
			if taunter != null:
				var note := ""
				if state.slot_of(taunter.uid) != target_slot:
					note = "redirected by %s's Taunt" % _n(taunter)
				return {"list": [taunter], "note": note}
			var t := state.active_at(opp, target_slot)
			if t != null and t.alive():
				return {"list": [t], "note": ""}
			var others := state.living_active(opp)
			if others.is_empty():
				return {"list": [], "note": "no target left"}
			return {"list": [others[0]], "note": "original target is down, retargeted"}
		"all_enemies":
			var all := state.living_active(opp)
			return {"list": all, "note": "" if not all.is_empty() else "no target left"}
		"self":
			return {"list": [actor], "note": ""}
		"ally", "self_or_ally":
			var t := state.active_at(actor.side, target_slot)
			if t == null or not t.alive():
				return {"list": [], "note": "ally slot is empty or knocked out"}
			if m.target == "ally" and t.uid == actor.uid:
				return {"list": [], "note": "needs another ally"}
			return {"list": [t], "note": ""}
	return {"list": [], "note": "unknown target type"}


## The Taunting combatant on a side, if any. Two Taunts: the most recently applied wins.
static func taunter_of(state: BattleState, side: int) -> Combatant:
	var best: Combatant = null
	var best_seq := -1
	for c in state.living_active(side):
		var cc: Combatant = c
		if cc.has_status("taunt", state.round_no):
			var sq := int(cc.statuses["taunt"]["seq"])
			if sq > best_seq:
				best = cc
				best_seq = sq
	return best


## Pure: computes one hit with every modifier but changes nothing.
static func _compute_hit(state: BattleState, attacker: Combatant, target: Combatant, m: MoveDef, single: bool) -> Dictionary:
	var r := state.round_no
	var mods: Array = []
	if attacker.has_status("empower", r):
		mods.append({"name": "Empower", "f": DamageCalc.EMPOWER})
	if attacker.has_status("weaken", r):
		mods.append({"name": "Weaken", "f": DamageCalc.WEAKEN})
	if target.has_status("expose", r):
		mods.append({"name": "Expose", "f": DamageCalc.EXPOSE})
	if target.has_status("fortify", r):
		mods.append({"name": "Fortify", "f": DamageCalc.FORTIFY})
	if target.guarding:
		mods.append({"name": "Guard", "f": DamageCalc.GUARD})
	var ss := single and target.def.passive == "spider_sense" and not bool(target.flags.get("spider_sense_used", false))
	if ss:
		mods.append({"name": "Spider-Sense", "f": DamageCalc.SPIDER_SENSE})
	var res := DamageCalc.compute(m.power, attacker.def.atk, target.def.def, m.affinity, attacker.def.affinity, target.def.affinity, mods)
	res["spider_sense"] = ss
	var sh := target.shield_amount(r)
	var dmg := int(res["damage"])
	res["absorbed"] = mini(sh, dmg)
	res["hp_loss"] = dmg - int(res["absorbed"])
	return res


static func _deal_damage(state: BattleState, attacker: Combatant, target: Combatant, m: MoveDef, single: bool, ev: Array) -> void:
	var res := _compute_hit(state, attacker, target, m, single)
	if bool(res["spider_sense"]):
		target.flags["spider_sense_used"] = true
	var dmg := int(res["damage"])
	var absorbed := int(res["absorbed"])
	var shield_src := ""
	if absorbed > 0:
		var sh: Dictionary = target.statuses["shield"]
		shield_src = str(sh["source"])
		sh["amount"] = int(sh["amount"]) - absorbed
	var hp_loss := dmg - absorbed
	target.hp = maxi(0, target.hp - hp_loss)
	var row: Dictionary = state.damage_this_round.get(target.uid, {})
	row[attacker.uid] = int(row.get(attacker.uid, 0)) + dmg
	state.damage_this_round[target.uid] = row
	var label := str(res["label"])
	var mods: Array = res["mods"]
	var extra := ""
	if absorbed > 0:
		extra = " (%d absorbed by Shield, %d to HP)" % [absorbed, hp_loss]
	_emit(state, ev, "damage_resolved", {"attacker": attacker.uid, "target": target.uid, "move": m.id,
		"damage": dmg, "absorbed": absorbed, "hp_loss": hp_loss, "label": label, "mods": mods,
		"attuned": res["attuned"], "hp_after": target.hp, "exact": res["exact"]},
		"%s takes %d%s%s. HP %d/%d." % [_n(target), dmg, "" if label == Stones.EVEN else " " + label, extra, target.hp, target.def.hp])
	if absorbed > 0:
		_emit(state, ev, "shield_absorbed", {"target": target.uid, "absorbed": absorbed, "source": shield_src,
			"remaining": int(target.statuses["shield"]["amount"])}, "Shield absorbs %d." % absorbed)
		if int(target.statuses["shield"]["amount"]) <= 0:
			target.statuses.erase("shield")
			_emit(state, ev, "status_changed", {"target": target.uid, "status": "shield", "change": "broken"}, "%s's Shield breaks." % _n(target))
		var owner := state.get_c(shield_src)
		if owner != null and owner.alive() and owner.def.passive == "equivalent_exchange" and int(owner.flags.get("ee_round", -1)) != state.round_no:
			owner.flags["ee_round"] = state.round_no
			_gain_energy(state, owner, 1, "Equivalent Exchange (their Shield absorbed damage)", ev)
	if attacker.side == 0 and label == Stones.STRONG and state.charge_strong_round != state.round_no:
		state.charge_strong_round = state.round_no
		_gain_charge(state, 1, "STRONG hit by " + _n(attacker), ev)
	if target.hp <= 0:
		_knock_out(state, target, attacker, ev, true)
		return
	if label == Stones.STRONG and target.def.passive == "adaptive_armor" and not bool(target.flags.get("adaptive_armor_used", false)):
		target.flags["adaptive_armor_used"] = true
		_emit(state, ev, "passive_triggered", {"target": target.uid, "passive": "adaptive_armor"}, "Adaptive Armor! %s adapts." % _n(target))
		_apply_status(state, target, "fortify", 2, target.uid, false, ev)
	_check_hp_threshold_passives(state, target, ev)


## Called after ANY HP loss (hits and Burn) while the character is still standing.
static func _check_hp_threshold_passives(state: BattleState, c: Combatant, ev: Array) -> void:
	if c.ko:
		return
	if c.def.passive == "i_can_do_this_all_day" and not bool(c.flags.get("cap_used", false)) and c.hp * 4 < c.def.hp:
		c.flags["cap_used"] = true
		_emit(state, ev, "passive_triggered", {"target": c.uid, "passive": "i_can_do_this_all_day"}, "\"I can do this all day.\" %s rallies!" % _n(c))
		_heal(state, c, DamageCalc.percent_of(c.def.hp, 25), "I Can Do This All Day", ev)
		_apply_status(state, c, "fortify", 2, c.uid, false, ev)
	if c.def.passive == "spartan_rage" and not bool(c.flags.get("rage_used", false)) and c.hp * 2 < c.def.hp:
		c.flags["rage_used"] = true
		_emit(state, ev, "passive_triggered", {"target": c.uid, "passive": "spartan_rage"}, "Spartan Rage! %s erupts." % _n(c))
		_apply_status(state, c, "empower", 3, c.uid, false, ev)
		_gain_energy(state, c, 2, "Spartan Rage", ev)


static func _knock_out(state: BattleState, target: Combatant, attacker: Combatant, ev: Array, check_end: bool) -> void:
	if target.ko:
		return
	target.ko = true
	target.hp = 0
	target.guarding = false
	target.statuses.clear()
	target.charging = ""
	_emit(state, ev, "knocked_out", {"target": target.uid, "by": attacker.uid if attacker != null else ""}, "%s is knocked out!" % _n(target))
	if target.side == 0:
		_gain_charge(state, 1, "ally knocked out (%s)" % _n(target), ev)
	if attacker != null and attacker.alive() and attacker.side != target.side and attacker.def.passive == "storm_surge":
		_emit(state, ev, "passive_triggered", {"target": attacker.uid, "passive": "storm_surge"}, "Storm Surge! %s crackles with power." % _n(attacker))
		_gain_energy(state, attacker, 2, "Storm Surge (knockout)", ev)
	if check_end:
		_check_end(state, ev)


static func _check_end(state: BattleState, ev: Array) -> void:
	if state.result != "":
		return
	var p := state.side_wiped(0)
	var e := state.side_wiped(1)
	if p:
		state.result = "defeat"     # a simultaneous wipe counts as defeat
	elif e:
		state.result = "victory"
	if state.result != "":
		state.phase = "finished"
		state.current_action = ""
		_emit(state, ev, "battle_finished", {"result": state.result}, "VICTORY!" if state.result == "victory" else "DEFEAT...")


static func _apply_effects(state: BattleState, actor: Combatant, target: Combatant, m: MoveDef, on_filter: String, pending: Array, ev: Array) -> void:
	for fx in m.effects:
		var f: Dictionary = fx
		if str(f.get("on", "target")) != on_filter:
			continue
		match str(f["type"]):
			"status":
				_apply_status(state, target, str(f["status"]), int(f["rounds"]), actor.uid, false, ev)
			"status_next_round":
				_apply_status(state, target, str(f["status"]), int(f["rounds"]), actor.uid, true, ev)
			"shield":
				_apply_shield(state, target, int(f["amount"]), int(f.get("rounds", 2)), actor.uid, ev)
			"energy":
				_gain_energy(state, target, int(f["amount"]), m.name, ev)
			"stagger":
				_apply_stagger(state, target, actor.uid, ev)
			"quicken_ally":
				var changed := false
				for p in pending:
					var pe: Dictionary = p
					if str(pe["actor"]) == target.uid and int(pe["side"]) == target.side:
						pe["quick_override"] = true
						changed = true
				if changed:
					_emit(state, ev, "priority_changed", {"target": target.uid, "cause": m.name}, "%s's action becomes Quick!" % _n(target))
				else:
					_emit(state, ev, "priority_changed", {"target": target.uid, "cause": m.name, "no_effect": true},
						"%s has no pending move to speed up." % _n(target))


## Statuses last "N rounds" = the current round plus N-1 more. Reapplying refreshes (later expiry wins) and never stacks.
static func _apply_status(state: BattleState, c: Combatant, id: String, rounds: int, source: String, next_round: bool, ev: Array) -> void:
	var from := state.round_no + (1 if next_round else 0)
	var expires := from + rounds - 1
	var change := "applied"
	if c.statuses.has(id):
		var old: Dictionary = c.statuses[id]
		if int(old["expires"]) >= state.round_no:
			change = "refreshed"
			from = mini(from, int(old["from"]))
			expires = maxi(expires, int(old["expires"]))
	state.seq += 1
	c.statuses[id] = {"from": from, "expires": expires, "amount": 0, "source": source, "seq": state.seq}
	var when := " from next round" if next_round else ""
	_emit(state, ev, "status_changed", {"target": c.uid, "status": id, "change": change, "from": from, "expires": expires},
		"%s %s %s%s (through round %d)." % [_n(c), "gains" if change == "applied" else "refreshes", BattleState.STATUS_CODES[id], when, expires])


static func _apply_shield(state: BattleState, c: Combatant, amount: int, rounds: int, source: String, ev: Array) -> void:
	var cur := c.shield_amount(state.round_no)
	if cur > amount:
		_emit(state, ev, "status_changed", {"target": c.uid, "status": "shield", "change": "kept_larger"},
			"%s keeps the larger Shield (%d > %d)." % [_n(c), cur, amount])
		return
	state.seq += 1
	c.statuses["shield"] = {"from": state.round_no, "expires": state.round_no + rounds - 1, "amount": amount, "source": source, "seq": state.seq}
	_emit(state, ev, "status_changed", {"target": c.uid, "status": "shield", "change": "applied", "amount": amount, "source": source},
		"%s gains Shield %d (through round %d)." % [_n(c), amount, state.round_no + rounds - 1])


static func _apply_stagger(state: BattleState, c: Combatant, source: String, ev: Array) -> void:
	if c.stagger_immune_until >= state.round_no:
		_emit(state, ev, "status_changed", {"target": c.uid, "status": "stagger", "change": "immune"},
			"%s is immune to Stagger right now." % _n(c))
		return
	if c.statuses.has("stagger"):
		_emit(state, ev, "status_changed", {"target": c.uid, "status": "stagger", "change": "already"},
			"%s is already Staggered." % _n(c))
		return
	state.seq += 1
	c.statuses["stagger"] = {"from": state.round_no, "expires": BattleState.FOREVER, "amount": 0, "source": source, "seq": state.seq}
	var what := "its next action is delayed to round end" if c.def.is_boss() else "it loses its next action"
	_emit(state, ev, "status_changed", {"target": c.uid, "status": "stagger", "change": "applied"}, "%s is Staggered: %s." % [_n(c), what])


static func _gain_energy(state: BattleState, c: Combatant, amount: int, cause: String, ev: Array, loud: bool = true) -> void:
	if c == null or c.ko or not c.def.uses_energy:
		return
	var old := c.energy
	c.energy = clampi(c.energy + amount, 0, MAX_ENERGY)
	var txt := ""
	if loud:
		txt = "%s Energy %d -> %d (%s)." % [_n(c), old, c.energy, cause]
	_emit(state, ev, "energy_changed", {"target": c.uid, "from": old, "to": c.energy, "cause": cause}, txt)


static func _gain_charge(state: BattleState, amount: int, cause: String, ev: Array) -> void:
	var old := state.charge
	state.charge = clampi(state.charge + amount, 0, MAX_CHARGE)
	_emit(state, ev, "charge_changed", {"from": old, "to": state.charge, "cause": cause},
		"Gauntlet Charge %d -> %d (%s)." % [old, state.charge, cause])


static func _heal(state: BattleState, c: Combatant, amount: int, cause: String, ev: Array) -> void:
	if c.ko:
		return
	var old := c.hp
	c.hp = mini(c.def.hp, c.hp + amount)
	_emit(state, ev, "healed", {"target": c.uid, "amount": c.hp - old, "cause": cause, "hp_after": c.hp},
		"%s recovers %d HP (%s). HP %d/%d." % [_n(c), c.hp - old, cause, c.hp, c.def.hp])


static func _do_switch(state: BattleState, side: int, slot: int, in_uid: String, cause: String, ev: Array) -> void:
	var out_uid := str(state.active[side][slot])
	state.active[side][slot] = in_uid
	var out_c := state.get_c(out_uid)
	var in_c := state.get_c(in_uid)
	_emit(state, ev, "switched", {"side": side, "slot": slot, "out": out_uid, "in": in_uid, "cause": cause},
		"%s%s takes slot %s (%s)." % [(_n(out_c) + " returns; ") if out_c != null else "", _n(in_c), "L" if slot == 0 else "R", cause])


static func _resolve_power(state: BattleState, power: Dictionary, ev: Array) -> void:
	var pid := str(power["id"])
	var p: Dictionary = BattleState.POWERS[pid]
	var t := state.get_c(str(power["target"]))
	_gain_charge(state, -int(p["cost"]), "spent on " + str(p["name"]), ev)
	_emit(state, ev, "power_used", {"power": pid, "target": t.uid}, "Gauntlet Power: %s on %s!" % [p["name"], _n(t)])
	if pid == "mend":
		_heal(state, t, DamageCalc.percent_of(t.def.hp, 30), "Mend", ev)
		for d in BattleState.DEBUFF_PRIORITY:
			if t.statuses.has(d) and (d == "stagger" or t.has_status(d, state.round_no) or int(t.statuses[d]["from"]) > state.round_no):
				t.statuses.erase(d)
				_emit(state, ev, "status_changed", {"target": t.uid, "status": d, "change": "removed", "cause": "Mend"},
					"Mend removes %s from %s." % [BattleState.STATUS_CODES[d], _n(t)])
				break
	elif pid == "haste":
		state.haste_uid = t.uid


static func _end_of_round(state: BattleState, delayed: Array, ev: Array) -> void:
	# Delayed (Staggered boss) actions resolve first.
	for e in delayed:
		if state.result != "":
			break
		_resolve_entry(state, e, [], [], ev, true)
	state.current_action = ""
	# Burn: active combatants only, player side then enemy side; all Burns land before the win/loss check.
	if state.result == "":
		for side in [0, 1]:
			for c in state.living_active(side):
				var cc: Combatant = c
				if cc.has_status("burn", state.round_no):
					var loss := maxi(1, DamageCalc.percent_of(cc.def.hp, 8))
					cc.hp = maxi(0, cc.hp - loss)
					_emit(state, ev, "damage_resolved", {"attacker": "", "target": cc.uid, "move": "burn", "damage": loss,
						"absorbed": 0, "hp_loss": loss, "label": "", "mods": [], "hp_after": cc.hp, "cause": "Burn"},
						"%s burns for %d. HP %d/%d." % [_n(cc), loss, cc.hp, cc.def.hp])
					if cc.hp <= 0:
						_knock_out(state, cc, null, ev, false)
					else:
						_check_hp_threshold_passives(state, cc, ev)
		_check_end(state, ev)
	# Expiry (absolute rounds, so reserves tick too) and Guard reset.
	for c in state.combatants:
		var cc: Combatant = c
		cc.guarding = false
		for id in cc.statuses.keys():
			if id == "stagger":
				continue
			if int(cc.statuses[id]["expires"]) <= state.round_no:
				cc.statuses.erase(id)
				_emit(state, ev, "status_changed", {"target": cc.uid, "status": id, "change": "expired"},
					"%s's %s wears off." % [_n(cc), BattleState.STATUS_CODES[id]])
	state.haste_uid = ""
	if state.result == "":
		# Boss phase checks
		for c in state.living_active(1):
			var b: Combatant = c
			if not b.def.is_boss():
				continue
			var phases: Array = b.def.boss["phases"]
			for i in range(b.phase + 1, phases.size()):
				var pct := int((phases[i] as Dictionary).get("hp_pct_at_or_below", 0))
				if b.hp * 100 <= b.def.hp * pct:
					b.phase = i
			if int(b.flags.get("announced_phase", 0)) != b.phase:
				b.flags["announced_phase"] = b.phase
				_emit(state, ev, "phase_changed", {"target": b.uid, "phase": b.phase + 1}, "%s enters phase %d!" % [_n(b), b.phase + 1])
		# Enemy replacements (automatic, party order)
		for slot in (state.active[1] as Array).size():
			var occ := state.active_at(1, slot)
			if occ == null or occ.ko:
				var res := state.living_reserves(1)
				if not res.is_empty():
					_do_switch(state, 1, slot, (res[0] as Combatant).uid, "replacement", ev)
		# Player replacements (free, chosen by the player)
		state.pending_replacements = []
		for slot in (state.active[0] as Array).size():
			var occ := state.active_at(0, slot)
			if occ == null or occ.ko:
				var avail := state.living_reserves(0).size()
				if avail > state.pending_replacements.size():
					state.pending_replacements.append(slot)
		if state.round_no >= state.round_cap:
			state.result = "stalemate"
			state.phase = "finished"
			_emit(state, ev, "battle_finished", {"result": "stalemate"}, "STALEMATE: round limit %d reached (not a win)." % state.round_cap)
	_emit(state, ev, "round_finished", {}, "End of round %d." % state.round_no)
	if state.result == "":
		state.phase = "replacement" if not state.pending_replacements.is_empty() else "round_over"


static func choose_replacement(state: BattleState, slot: int, uid: String) -> Array:
	var ev: Array = []
	var c := state.get_c(uid)
	var err := ""
	if state.phase != "replacement" or not state.pending_replacements.has(slot):
		err = "No replacement is needed for that slot."
	elif c == null or c.side != 0:
		err = "Unknown Humanmon."
	elif c.ko:
		err = "%s is knocked out and cannot be a replacement." % _n(c)
	elif state.is_active(c.uid):
		err = "%s is already active." % _n(c)
	if err != "":
		_emit(state, ev, "error", {"errors": [err]}, err)
		return ev
	_do_switch(state, 0, slot, uid, "free replacement", ev)
	state.pending_replacements.erase(slot)
	if state.pending_replacements.is_empty():
		state.phase = "round_over"
	return ev


static func auto_replacements(state: BattleState) -> Array:
	var ev: Array = []
	for slot in state.pending_replacements.duplicate():
		var res := state.living_reserves(0)
		if res.is_empty():
			break
		ev.append_array(choose_replacement(state, int(slot), (res[0] as Combatant).uid))
	return ev


# ------------------------------------------------------------------ previews (never mutate the live state)

## Full plan preview: the real resolver on a deep copy.
static func preview_plan(state: BattleState, plan: Dictionary) -> Dictionary:
	var copy := state.clone()
	var ev := resolve_round(copy, plan)
	return {"events": ev, "state": copy}


## Conditional forecast for one hit against the CURRENT state (no planned Guard/switch/buffs).
static func forecast_hit(state: BattleState, attacker_uid: String, target_uid: String, move_id: String) -> Dictionary:
	var a := state.get_c(attacker_uid)
	var t := state.get_c(target_uid)
	var m: MoveDef = state.content.get_move(move_id)
	if a == null or t == null or m == null or not m.is_damaging():
		return {}
	return _compute_hit(state, a, t, m, m.target == "enemy")


## Conditional forecast for an action or intent: who it would hit right now, and for how much.
## Returns Array of {"target": uid, "damage": int, "hp_loss": int, "absorbed": int, "label": String, "note": String}
static func forecast_targets(state: BattleState, actor_uid: String, move_id: String, target_slot: int) -> Array:
	var out: Array = []
	var a := state.get_c(actor_uid)
	var m: MoveDef = state.content.get_move(move_id)
	if a == null or m == null:
		return out
	var tr := _resolve_targets(state, a, m, target_slot)
	for t in tr["list"]:
		var tc: Combatant = t
		var row := {"target": tc.uid, "damage": 0, "hp_loss": 0, "absorbed": 0, "label": "", "note": str(tr["note"])}
		if m.is_damaging():
			var r := _compute_hit(state, a, tc, m, m.target == "enemy")
			row["damage"] = r["damage"]
			row["hp_loss"] = r["hp_loss"]
			row["absorbed"] = r["absorbed"]
			row["label"] = r["label"]
			row["spider_sense"] = r["spider_sense"]
		out.append(row)
	return out


## The order the queue would run in if nothing changed mid-round (Speed Lend, Slow and KOs can still change it).
static func provisional_order(state: BattleState, plan: Dictionary) -> Array:
	var entries: Array = []
	var idx := 0
	var actions: Dictionary = plan.get("actions", {})
	for uid in state.active[0]:
		if not actions.has(uid):
			continue
		var a: Dictionary = actions[uid]
		var kind := str(a.get("kind", ""))
		if kind == "move" or kind == "strike":
			entries.append({"side": 0, "actor": str(uid), "kind": kind, "move": str(a.get("move", "strike")) if kind == "move" else "strike",
				"target_slot": int(a.get("target_slot", -1)), "index": idx, "action_id": "P:" + str(uid)})
			idx += 1
	for it in state.intents:
		entries.append({"side": 1, "actor": str(it["actor"]), "kind": str(it["kind"]), "move": str(it["move"]),
			"target_slot": int(it["target_slot"]), "index": idx, "action_id": "E:%d" % int(it["id"])})
		idx += 1
	var saved := state.haste_uid
	var power: Dictionary = plan.get("power", {})
	if not power.is_empty() and str(power.get("id", "")) == "haste":
		state.haste_uid = str(power.get("target", ""))
	sort_queue(state, entries)
	state.haste_uid = saved
	return entries


# ------------------------------------------------------------------ text helpers

static func describe_intent(state: BattleState, it: Dictionary) -> String:
	var a := state.get_c(str(it["actor"]))
	var m: MoveDef = state.content.get_move(str(it["move"]))
	var tgt := "both"
	if int(it["target_slot"]) >= 0:
		if int(it["target_side"]) == a.side:
			tgt = "self"
		else:
			tgt = "slot " + ("L" if int(it["target_slot"]) == 0 else "R")
	var prefix := ""
	if str(it["kind"]) == "charge":
		prefix = "CHARGING "
	elif str(it["kind"]) == "release":
		prefix = "RELEASE "
	return "%s: %s%s -> %s" % [_n(a), prefix, m.name if m != null else "?", tgt]


# ------------------------------------------------------------------ simple deterministic autopilot (tests / simulations)

## Each living active uses its highest-forecast affordable damaging move (ties: earlier move, left target), else Strike.
static func auto_plan(state: BattleState) -> Dictionary:
	var actions := {}
	for c in state.living_active(0):
		var cc: Combatant = c
		var best_kind := "strike"
		var best_move := "strike"
		var best_slot := -1
		var best_score := -1
		var options: Array = cc.def.move_ids.duplicate()
		options.append("strike")
		for mid in options:
			var m: MoveDef = state.content.get_move(str(mid))
			if m == null or not m.is_damaging() or cc.energy < m.cost:
				continue
			for slot in move_target_slots(state, cc, m):
				var total := 0
				for row in forecast_targets(state, cc.uid, m.id, int(slot)):
					total += int(row["hp_loss"])
				if total > best_score:
					best_score = total
					best_move = m.id
					best_slot = int(slot)
					best_kind = "strike" if m.id == "strike" else "move"
		if best_slot < 0:
			var slots := move_target_slots(state, cc, state.content.get_move("strike"))
			best_slot = int(slots[0]) if not slots.is_empty() else 0
		actions[cc.uid] = {"kind": best_kind, "move": best_move, "target_slot": best_slot}
	return {"actions": actions, "power": {}}


## Runs a whole battle with a plan callable (state -> plan). Returns {"result","rounds","state","events"}.
## A battle that reaches the round cap ends as "stalemate", never as a win.
static func simulate(content: ContentDB, party_ids: Array, encounter_id: String, options: Dictionary = {}, planner: Callable = Callable()) -> Dictionary:
	var made := create_battle(content, party_ids, encounter_id, options)
	if made["state"] == null:
		return {"result": "error", "errors": made["errors"], "rounds": 0, "state": null, "events": []}
	var s: BattleState = made["state"]
	var all_ev: Array = []
	var guard_loops := 0
	while s.result == "" and guard_loops < 1000:
		guard_loops += 1
		all_ev.append_array(start_round(s))
		var plan: Dictionary = planner.call(s) if planner.is_valid() else auto_plan(s)
		var ev := resolve_round(s, plan)
		all_ev.append_array(ev)
		if not ev.is_empty() and str((ev[0] as Dictionary)["type"]) == "error":
			return {"result": "error", "errors": (ev[0] as Dictionary)["errors"], "rounds": s.round_no, "state": s, "events": all_ev}
		if s.phase == "replacement":
			all_ev.append_array(auto_replacements(s))
	return {"result": s.result, "rounds": s.round_no, "state": s, "events": all_ev}
