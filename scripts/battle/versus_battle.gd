class_name VersusBattle
extends RefCounted
## Friend battles: two players, each with the team from their own save, fight over the online room.
##
## How it stays in step (lockstep): both games keep the same "canon" battle, written from the host's side (the
## player who sent the challenge is side 0, the friend is side 1). Each turn both players pick, the picks are
## swapped over the room, and both games play the turn with take_turn() below. Same seed, same picks, same code:
## the same result on both screens. What each player SEES is their own copy (view_of / sync_view), turned around so
## that they are always side 0 at the bottom left, the way every other battle looks.
##
## Friend battles change nothing in either save: no XP, no lost HP, no used items, no caught heroes.
## Rules: every hero fights at its own level, everyone may TRANSFORM once and fire an ULTIMATE, no items.

const MAX_TEAM := 6
const SPECIALS := ["transform", "ultimate"]
const KINDS := ["move", "special_move", "art", "guard", "switch", "transform", "ultimate"]
const ENCOUNTER := "versus"
const VERSION := 1   # bump when the rules below change: two games only battle when it matches


## A fingerprint of the heroes and moves: two games battle only when they have the same ones (same game version).
static func content_version(content: ContentDB) -> int:
	var heroes: Array = content.characters.keys()
	heroes.sort()
	var moves: Array = content.moves.keys()
	moves.sort()
	return hash(var_to_str([heroes, moves])) & 0x7fffffff


## What your save brings to a friend battle: your team (up to 6), their levels and the four moves each one knows.
static func team_spec(story: Dictionary, content: ContentDB = null) -> Dictionary:
	var ids: Array = []
	var lv := {}
	var mv := {}
	for id in story.get("party", []):
		if ids.size() >= MAX_TEAM:
			break
		ids.append(str(id))
		lv[str(id)] = Progression.battle_level_of(story, str(id))
		if content != null and content.characters.has(str(id)):
			mv[str(id)] = Array(Progression.moveset_of(story, content, str(id)))
	return {"ids": ids, "lv": lv, "mv": mv, "name": str(story.get("name", Story.DEFAULT_NAME))}


## A team spec from the network, checked: real, battle-ready heroes, no repeats, sane levels. {} if unusable.
static func clean_spec(content: ContentDB, spec: Variant) -> Dictionary:
	if typeof(spec) != TYPE_DICTIONARY:
		return {}
	var ids: Array = []
	var lv := {}
	var levels: Variant = (spec as Dictionary).get("lv", {})
	for id in (spec as Dictionary).get("ids", []):
		var sid := str(id)
		if ids.size() >= MAX_TEAM or ids.has(sid) or not content.characters.has(sid):
			continue
		var d := content.get_character(sid)
		if d.kind != "humanmon" or d.preview_only:
			continue
		ids.append(sid)
		var level := 1
		if typeof(levels) == TYPE_DICTIONARY:
			level = int((levels as Dictionary).get(sid, 1))
		lv[sid] = clampi(level, 1, Progression.MAX_LEVEL)
	if ids.is_empty():
		return {}
	# the four moves each hero knows (checked against what it can know at its level when the battle is made)
	var mv := {}
	var moves_in: Variant = (spec as Dictionary).get("mv", {})
	if typeof(moves_in) == TYPE_DICTIONARY:
		for sid in ids:
			var known: Variant = (moves_in as Dictionary).get(sid)
			if known is Array:
				var four: Array = []
				for mid in known:
					if typeof(mid) == TYPE_STRING and content.moves.has(mid) and not four.has(mid) and four.size() < Progression.MOVE_SLOTS:
						four.append(str(mid))
				mv[sid] = four
	var name := str((spec as Dictionary).get("name", "Friend")).strip_edges().left(12)
	return {"ids": ids, "lv": lv, "mv": mv, "name": name if name != "" else "Friend"}


## The canon battle (host = side 0). Both games build exactly the same one from the same two specs and seed.
static func create(content: ContentDB, host_spec: Dictionary, guest_spec: Dictionary, seed: int) -> BattleState:
	var s := BattleState.new()
	s.content = content
	s.encounter_id = ENCOUNTER
	s.versus = true
	s.specials = SPECIALS.duplicate()
	s.luck = true
	s.seed = seed
	s.versus_names = [str(host_spec.get("name", "Friend")), str(guest_spec.get("name", "Friend"))]
	s.trainer_name = s.versus_names[1]
	var specs := [host_spec, guest_spec]
	for side in 2:
		var spec: Dictionary = specs[side]
		var ids: Array = spec["ids"]
		for i in ids.size():
			var d := content.get_character(str(ids[i]))
			var known: Variant = (spec.get("mv", {}) as Dictionary).get(str(ids[i]))
			# both players' heroes are made the way your own team is (their own four moves), then placed on their side
			var f := Fighter.create(d, content, 0, i, int((spec["lv"] as Dictionary).get(str(ids[i]), 1)), false, false, known)
			if side == 1:
				f.side = 1
				f.uid = swap_uid(f.uid)
			s.teams[side].append(f)
	s.fighter(0).fought = true
	s.fighter(1).fought = true
	return s


## The opening lines, for the player on `viewer` (0 = host, 1 = guest), in that player's own view (they are side 0).
static func opening(canon: BattleState, viewer: int) -> Array:
	var foe_name := str(canon.versus_names[1 - viewer])
	var mine: Fighter = canon.teams[viewer][0]
	var theirs: Fighter = canon.teams[1 - viewer][0]
	return [
		BattleEngine._ev("send_out", "%s wants to battle! %s sends out %s!" % [foe_name, foe_name, theirs.def.name],
				{"side": 1, "uid": swap_uid(theirs.uid) if viewer == 1 else theirs.uid}),
		BattleEngine._ev("send_out", "Go, %s!" % mine.def.name, {"side": 0, "uid": swap_uid(mine.uid) if viewer == 1 else mine.uid}),
	]


# ------------------------------------------------------------------ one turn

## Plays one turn of the canon battle with both picks (acts[0] = host's, acts[1] = guest's). Returns the canon events.
## Every event about a player's own side reads from that player's point of view in "text"/"text_other" (see view_events).
static func take_turn(s: BattleState, acts: Array) -> Array:
	var ev: Array = []
	var plan: Array = [clean_action(s, 0, acts[0]), clean_action(s, 1, acts[1])]
	for side in 2:
		for f: Fighter in s.teams[side]:
			f.guarding = false
			f.dodging = false
			f.countering = false
	# 1. Switches (host's first, then the guest's: the same order on both screens)
	for side in 2:
		if str(plan[side]["kind"]) == "switch":
			var old := s.fighter(side)
			old.stages.clear()
			s.active[side] = int(plan[side]["to"])
			var nf := s.fighter(side)
			nf.fought = true
			ev.append(_pair("switch", side, "Come back, %s! Go, %s!" % [old.def.name, nf.def.name],
					"%s calls back %s and sends out %s!" % [s.versus_names[side], old.def.name, nf.def.name],
					{"side": side, "uid": nf.uid, "out": old.uid}))
	# 2. Transform
	for side in 2:
		if str(plan[side]["kind"]) == "transform" and BattleEngine._can_act_through_sleep(s.fighter(side), ev):
			var tf := s.fighter(side)
			var cost := BattleEngine.transform_cost(tf)
			tf.hp -= cost
			tf.transformed = true
			var form := tf.def.transform_name
			ev.append(BattleEngine._ev("transform", "%s transforms! %s!" % [tf.def.name, form], {"side": side, "uid": tf.uid,
					"hp_after": tf.hp, "cost": cost, "form": form, "title": str(s.content.transform_of(tf.def.id).get("title", ""))}))
			var perks: Dictionary = s.content.transform_of(tf.def.id).get("stats", {})
			for stat_id in ["atk", "def", "spd"]:
				if perks.has(stat_id) and int(perks[stat_id]) != 0:
					BattleEngine._change_stage(tf, stat_id, int(perks[stat_id]), ev)
			ev.append(BattleEngine._ev("transform_info", "It cost %d HP. %s's attack is way up for the rest of the battle!" % [cost, tf.def.name], {}))
			if (plan[side] as Dictionary).has("move"):
				plan[side] = {"kind": "move", "move": str(plan[side]["move"])}   # the new form attacks this same turn
	# 3. Guard
	for side in 2:
		var kind := str(plan[side]["kind"])
		var g := s.fighter(side)
		if kind == "guard" and BattleEngine._can_act_through_sleep(g, ev):
			match str(plan[side].get("style", "block")):
				"dodge":
					g.dodging = true
					g.last_dodge_turn = s.turn
					ev.append(BattleEngine._ev("guard", "%s gets ready to dodge!" % g.def.name, {"side": side, "uid": g.uid, "style": "dodge"}))
				"counter":
					g.countering = true
					g.last_guard_turn = s.turn
					ev.append(BattleEngine._ev("guard", "%s gets ready to counter!" % g.def.name, {"side": side, "uid": g.uid, "style": "counter"}))
				_:
					g.guarding = true
					g.last_guard_turn = s.turn
					ev.append(BattleEngine._ev("guard", "%s is guarding! Damage is cut in half this turn." % g.def.name, {"side": side, "uid": g.uid, "style": "block"}))
		elif kind in ["move", "special_move", "art"] and (g.status != "sleep" or g.sleep_turns == 0):
			var tech := s.content.get_move(str(plan[side]["move"]))
			if tech.turn_trait == "brace":
				g.guarding = true
				g.last_guard_turn = s.turn
			elif tech.turn_trait == "counter":
				g.countering = true
				g.last_guard_turn = s.turn
	# 4. Attacks: higher priority first, then the faster hero, then a coin from the seed (never "host wins ties")
	var order: Array = []
	for side in 2:
		if str(plan[side]["kind"]) in ["move", "special_move", "art", "ultimate"]:
			order.append(side)
	if order.size() == 2:
		var pr := [_priority(s, plan[0]), _priority(s, plan[1])]
		var sp := [s.fighter(0).effective_speed(), s.fighter(1).effective_speed()]
		var guest_first: bool = pr[1] > pr[0] or (pr[1] == pr[0] and (sp[1] > sp[0] or (sp[1] == sp[0] and _coin(s))))
		if guest_first:
			order = [1, 0]
	for side: int in order:
		var actor := s.fighter(side)
		if not actor.alive() or s.result != "":
			continue
		if not BattleEngine._can_act_through_sleep(actor, ev):
			continue
		var target := s.fighter(1 - side)
		if not target.alive():
			continue
		var kind := str(plan[side]["kind"])
		var ult := kind == "ultimate"
		var mid := actor.def.ultimate if ult else str(plan[side]["move"])
		_spend(s, actor, mid, ult)
		BattleEngine._use_move(s, actor, mid, target, false, ev, ult)
	# 5. Burn, knock-outs, the end
	for side in 2:
		var f := s.fighter(side)
		if f.alive() and f.status == "burn":
			var lost := mini(f.hp, maxi(1, f.max_hp / 16))
			f.hp -= lost
			ev.append(BattleEngine._ev("burn", "%s lost %d HP to burn." % [f.def.name, lost], {"uid": f.uid, "side": side, "hp_after": f.hp, "hp_lost": lost}))
			if not f.alive():
				ev.append(BattleEngine._ev("ko", "%s was knocked out!" % f.def.name, {"side": side, "uid": f.uid}))
	_after(s, ev)
	s.turn += 1
	return ev


## After a knock-out: each side that has to (versus_need) sends out the hero it picked (picks[side] = team index).
static func take_picks(s: BattleState, picks: Array) -> Array:
	var ev: Array = []
	for side in 2:
		if not bool(s.versus_need[side]):
			continue
		var i := int(picks[side]) if picks[side] != null else -1
		if i < 0 or i >= s.teams[side].size() or not (s.teams[side][i] as Fighter).alive():
			i = _first_alive(s, side)
		s.active[side] = i
		var f := s.fighter(side)
		f.fought = true
		ev.append(_pair("send_out", side, "Go, %s!" % f.def.name, "%s sends out %s!" % [s.versus_names[side], f.def.name], {"side": side, "uid": f.uid}))
	s.versus_need = [false, false]
	return ev


## A player left or gave up: the other one wins. `loser` is the side that left.
static func forfeit(s: BattleState, loser: int, left := false) -> Array:
	if s.result != "":
		return []
	s.result = "victory" if loser == 1 else "defeat"
	s.phase = "over"
	s.versus_need = [false, false]
	var name := str(s.versus_names[loser])
	var why := "%s left the room." % name if left else "%s gave up." % name
	var mine := "You left the battle." if left else "You gave up the battle."
	var ev := [_pair("victory" if loser == 1 else "defeat", loser, mine, why + " You won the battle!", {})]
	# the winner's line is "text_other" of the loser's own event: make the canon pair right for both players
	if loser == 1:
		ev[0]["text"] = why + " You won the battle!"
		ev[0]["text_other"] = mine
	return ev


static func _after(s: BattleState, ev: Array) -> void:
	var out := [s.alive_count(0) == 0, s.alive_count(1) == 0]
	if out[0] and out[1]:
		s.result = "draw"
		ev.append(BattleEngine._ev("draw", "Both teams are knocked out. It's a draw!", {}))
	elif out[1]:
		s.result = "victory"
		ev.append({"type": "victory", "text": "You won the battle!", "text_other": "All your Humanmons are knocked out... %s wins!" % s.versus_names[0]})
	elif out[0]:
		s.result = "defeat"
		ev.append({"type": "defeat", "text": "All your Humanmons are knocked out... %s wins!" % s.versus_names[1], "text_other": "You won the battle!"})
	elif s.turn >= BattleEngine.TURN_CAP:
		s.result = "draw"
		ev.append(BattleEngine._ev("draw", "The battle went on too long. It's a draw.", {}))
	if s.result != "":
		s.phase = "over"
		s.versus_need = [false, false]
		for team: Array in s.teams:
			for f: Fighter in team:
				f.status = ""
				f.sleep_turns = 0
				f.stages.clear()
				f.ultimate_meter = 0
		return
	s.versus_need = [not s.fighter(0).alive(), not s.fighter(1).alive()]


## Spends the move's use for side 1 the way BattleEngine._use_move already does for side 0 (so both sides pay).
## Not when the hero is about to be stunned in place: that roll is the same one _use_move makes next.
static func _spend(s: BattleState, actor: Fighter, mid: String, ult: bool) -> void:
	if actor.side != 1 or ult or mid == MoveDef.WILD_SWING or not actor.pp.has(mid):
		return
	if s.content.get_move(mid).heal > 0:
		return   # _use_move spends heals for every side itself
	if actor.status == "stun" and BattleEngine.chance_roll(s, actor, "stun_skip", 25):
		return
	actor.pp[mid] = maxi(0, int(actor.pp[mid]) - 1)


static func _priority(s: BattleState, plan: Dictionary) -> int:
	if str(plan["kind"]) == "ultimate":
		return 0
	return s.content.get_move(str(plan["move"])).priority


static func _coin(s: BattleState) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s.seed, s.turn, "versus_tie"])
	return rng.randi_range(0, 1) == 1


static func _first_alive(s: BattleState, side: int) -> int:
	for f: Fighter in s.teams[side]:
		if f.alive():
			return f.index
	return 0


## A pick from the network, made safe: anything odd becomes the hero's first usable move (or Wild Swing).
## Both games clean the same way, so they stay in step even if a pick is broken.
static func clean_action(s: BattleState, side: int, raw: Variant) -> Dictionary:
	var a: Dictionary = raw if typeof(raw) == TYPE_DICTIONARY else {}
	var f := s.fighter(side)
	var kind := str(a.get("kind", ""))
	match kind:
		"move":
			var mid := str(a.get("move", ""))
			if mid == MoveDef.WILD_SWING and f.out_of_moves():
				return {"kind": "move", "move": mid}
			if f.moves.has(mid) and int(f.pp.get(mid, 0)) > 0:
				return {"kind": "move", "move": mid}
		"special_move":
			var mid := str(a.get("move", ""))
			if f.special_moves.has(mid) and int(f.pp.get(mid, 0)) > 0:
				return {"kind": "special_move", "move": mid}
		"art":
			var mid := str(a.get("move", ""))
			if f.arts.has(mid) and int(f.pp.get(mid, 0)) > 0:
				return {"kind": "art", "move": mid}
		"guard":
			var style := str(a.get("style", "block"))
			if BattleEngine.GUARD_STYLES.has(style) and f.knows_guard(style):
				if style == "dodge" and s.turn - f.last_dodge_turn > BattleEngine.DODGE_REST and f.effective_speed() > s.fighter(1 - side).effective_speed():
					return {"kind": "guard", "style": "dodge"}
				if style != "dodge" and f.last_guard_turn != s.turn - 1:
					return {"kind": "guard", "style": style}
		"switch":
			var to := int(a.get("to", -1))
			if to >= 0 and to < s.teams[side].size() and to != s.active[side] and (s.teams[side][to] as Fighter).alive():
				return {"kind": "switch", "to": to}
		"transform":
			if f.def.transform_name != "" and f.def.sheet_transform != "" and not f.transformed and f.hp > BattleEngine.transform_cost(f):
				var tmid := str(a.get("move", ""))
				if f.moves.has(tmid) and int(f.pp.get(tmid, 0)) > 0:
					return {"kind": "transform", "move": tmid}   # the new form attacks the same turn
				return {"kind": "transform"}
		"ultimate":
			if f.def.ultimate != "" and f.ultimate_meter == BattleEngine.ULTIMATE_MAX:
				return {"kind": "ultimate"}
	for mid in f.moves:
		if int(f.pp.get(mid, 0)) > 0:
			return {"kind": "move", "move": mid}
	return {"kind": "move", "move": MoveDef.WILD_SWING}


# ------------------------------------------------------------------ each player's own view

## Who must act now, for one player: "choose", "replace" (pick your next hero), "wait" (your friend is picking) or "over".
static func phase_for(s: BattleState, viewer: int) -> String:
	if s.result != "":
		return "over"
	if bool(s.versus_need[viewer]):
		return "replace"
	if bool(s.versus_need[1 - viewer]):
		return "wait"
	return "choose"


## "P1_goku" <-> "E1_goku": the same hero seen from the other player's side.
static func swap_uid(uid: String) -> String:
	if uid.length() > 1 and uid[0] in ["P", "E"] and uid[1].is_valid_int():
		return ("E" if uid[0] == "P" else "P") + uid.substr(1)
	return uid


## A fresh view of the canon for one player (the guest's is turned around). The host's view is the canon itself.
static func view_of(canon: BattleState, viewer: int) -> BattleState:
	if viewer == 0:
		canon.phase = phase_for(canon, 0)
		return canon
	var v := BattleState.new()
	v.content = canon.content
	v.teams = [[], []]
	for side in 2:
		for f: Fighter in canon.teams[side]:
			v.teams[1 - side].append(f.clone())
	v.encounter_id = ENCOUNTER
	v.versus = true
	v.specials = SPECIALS.duplicate()
	v.luck = true
	v.seed = canon.seed
	sync_view(canon, v, 1)
	return v


## Copies the canon into a player's own view (turned around for the guest), after every step.
static func sync_view(canon: BattleState, v: BattleState, viewer: int) -> void:
	if viewer == 0:
		canon.phase = phase_for(canon, 0)
		return
	for side in 2:
		for i in canon.teams[side].size():
			var f: Fighter = v.teams[1 - side][i]
			f.copy_from(canon.teams[side][i])
			f.side = 1 - side
			f.uid = swap_uid(f.uid)
	v.turn = canon.turn
	v.active = [canon.active[1], canon.active[0]]
	v.result = {"victory": "defeat", "defeat": "victory"}.get(canon.result, canon.result)
	v.hits = canon.hits
	v.versus_need = [canon.versus_need[1], canon.versus_need[0]]
	v.versus_names = [canon.versus_names[1], canon.versus_names[0]]
	v.trainer_name = str(canon.versus_names[0])
	v.phase = phase_for(canon, 1)


## The canon events as one player sees them: the guest's are turned around (sides, uids, who won) and read their own
## lines ("text_other"). The host reads "text".
static func view_events(events: Array, viewer: int) -> Array:
	var out: Array = []
	for e: Dictionary in events:
		var c := e.duplicate(true)
		if viewer == 1:
			if c.has("text_other"):
				c["text"] = c["text_other"]
			for k in c.keys():
				var val: Variant = c[k]
				if k in ["side", "by_side"] and typeof(val) == TYPE_INT:
					c[k] = 1 - int(val)
				elif typeof(val) == TYPE_STRING and k != "text":
					c[k] = swap_uid(str(val))
			c["type"] = {"victory": "defeat", "defeat": "victory"}.get(str(c["type"]), str(c["type"]))
		c.erase("text_other")
		out.append(c)
	return out


## An event about `side` with a line for each player: `own` for the player whose side it is, `other` for the friend.
static func _pair(type: String, side: int, own: String, other: String, extra: Dictionary) -> Dictionary:
	var e := {"type": type, "text": own if side == 0 else other, "text_other": other if side == 0 else own}
	e.merge(extra)
	return e


## A short fingerprint of the battle, swapped with every pick: if two games ever disagree, they find out at once.
static func checksum(s: BattleState) -> int:
	var parts: Array = [s.turn, s.active, s.result, s.hits, s.versus_need]
	for side in 2:
		for f: Fighter in s.teams[side]:
			parts.append([f.hp, f.status, f.sleep_turns, f.transformed, f.ultimate_meter, f.stages, f.pp])
	return hash(var_to_str(parts))
