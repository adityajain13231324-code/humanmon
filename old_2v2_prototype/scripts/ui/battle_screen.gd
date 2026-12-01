extends Control
## Battle presentation. Reads BattleState, builds a plan, asks BattleEngine to preview/resolve.
## It never decides damage, order or outcomes itself; playback only replays returned events.

var main: Node
var party_ids: Array = []
var encounter_id := ""
var powers: Array = []

var content: ContentDB
var state: BattleState
var plan: Dictionary = {"actions": {}, "power": {}}
var preview: Dictionary = {}          # full-plan preview (same resolver on a copy) once every action is chosen
var mode := "action"                  # action | target | switch | power | power_target | review | resolving | replacement | finished
var editing_uid := ""
var pending_move := ""
var pending_power := ""
var power_return := "action"
var resolving := false
var skip := false
var display_hp: Dictionary = {}       # playback-only HP overrides
var display_active: Array = []        # playback-only slot overrides
var log_lines: Array[String] = []
var debug_lines: Array[String] = []

var _round_label: Label
var _charge_pips: HBoxContainer
var _reserve_box: HBoxContainer
var _order_label: Label
var _enemy_ui: Array = []
var _player_ui: Array = []
var _cmd_header: Label
var _cmd_grid: GridContainer
var _info: RichTextLabel
var _overlay: Control
var _overlay_kind := ""
var _log_rich: RichTextLabel
var _log_debug := false
var _last_focus: Control


func _ready() -> void:
	content = main.get("content")
	_build_ui()
	var r := BattleEngine.create_battle(content, party_ids, encounter_id, {"powers": powers})
	if r["state"] == null:
		_cmd_header.text = "Cannot start battle:"
		_info.text = "\n".join((r["errors"] as Array).map(func(e): return str(e)))
		var back := _cmd("Back to Arena", func(): main.call("show_arena"))
		back.grab_focus()
		return
	state = r["state"]
	_record_all(BattleEngine.start_round(state))
	_begin_planning()


# ================================================================== layout

func _build_ui() -> void:
	_round_label = UIKit.label("", 8)
	_round_label.position = Vector2(3, 0)
	add_child(_round_label)
	var cl := UIKit.label("Charge", 7)
	cl.position = Vector2(62, 1)
	add_child(cl)
	_charge_pips = UIKit.pips(0, 3, Color("8e4fc9"), 5)
	_charge_pips.position = Vector2(92, 3)
	add_child(_charge_pips)
	var rl := UIKit.label("Reserves", 7)
	rl.position = Vector2(176, 1)
	add_child(rl)
	_reserve_box = HBoxContainer.new()
	_reserve_box.position = Vector2(212, 1)
	_reserve_box.add_theme_constant_override("separation", 1)
	add_child(_reserve_box)
	_order_label = UIKit.label("", 6)
	_order_label.position = Vector2(3, 9)
	_order_label.size = Vector2(314, 8)
	_order_label.clip_text = true
	add_child(_order_label)
	for slot in 2:
		_enemy_ui.append(_unit_panel(Vector2(2 + slot * 162, 17), Vector2(154, 45), 1, slot))
	for slot in 2:
		_player_ui.append(_unit_panel(Vector2(2 + slot * 162, 63), Vector2(154, 46), 0, slot))
	var cp := Panel.new()
	cp.position = Vector2(2, 111)
	cp.size = Vector2(200, 67)
	add_child(cp)
	_cmd_header = UIKit.label("", 7)
	_cmd_header.position = Vector2(3, 1)
	_cmd_header.size = Vector2(194, 9)
	_cmd_header.clip_text = true
	cp.add_child(_cmd_header)
	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 2
	_cmd_grid.position = Vector2(2, 11)
	_cmd_grid.size = Vector2(196, 54)
	cp.add_child(_cmd_grid)
	var ip := Panel.new()
	ip.position = Vector2(204, 111)
	ip.size = Vector2(114, 67)
	add_child(ip)
	_info = UIKit.rich(6)
	_info.position = Vector2(3, 1)
	_info.size = Vector2(109, 65)
	_info.scroll_active = false
	ip.add_child(_info)


func _unit_panel(pos: Vector2, sz: Vector2, side: int, slot: int) -> Dictionary:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	add_child(p)
	var tag := PanelContainer.new()
	tag.position = Vector2(2, 2)
	tag.custom_minimum_size = Vector2(17, 8)
	var tl := UIKit.label("", 6)
	tag.add_child(tl)
	p.add_child(tag)
	var nm := UIKit.label("", 7)
	nm.position = Vector2(22, 0)
	nm.size = Vector2(110, 10)
	nm.clip_text = true
	p.add_child(nm)
	var sl := UIKit.label("L" if slot == 0 else "R", 6, UIKit.MUTED)
	sl.position = Vector2(sz.x - 9, 1)
	p.add_child(sl)
	var hb := ColorRect.new()
	hb.position = Vector2(3, 12)
	hb.size = Vector2(60, 3)
	hb.color = Color("d0d4d0")
	p.add_child(hb)
	var hf := ColorRect.new()
	hf.position = Vector2(3, 12)
	hf.size = Vector2(60, 3)
	p.add_child(hf)
	var hl := UIKit.label("", 6)
	hl.position = Vector2(66, 9)
	p.add_child(hl)
	var en := UIKit.pips(0, 5, Color("3c78d8"), 3)
	en.position = Vector2(118, 12)
	p.add_child(en)
	var lines: Array = []
	for i in 3:
		var l := UIKit.label("", 6)
		l.position = Vector2(3, 17 + i * 9)
		l.size = Vector2(sz.x - 6, 9)
		l.clip_text = true
		p.add_child(l)
		lines.append(l)
	if side == 0:
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_edit_slot(slot))
	return {"panel": p, "tag": tag, "tag_label": tl, "name": nm, "hp_fill": hf, "hp_label": hl, "en": en, "lines": lines, "uid": ""}


# ================================================================== helpers

func _short(c: Combatant) -> String:
	if c == null:
		return "?"
	var n := c.def.name
	if n.begins_with("The "):
		n = n.substr(4)
	var w := n.split(" ")[0]
	if w == "Captain":
		return "Cap"
	return w.substr(0, 9)


func _occupant(side: int, slot: int) -> Combatant:
	if not display_active.is_empty():
		var row: Array = display_active[side]
		return state.get_c(str(row[slot])) if slot < row.size() else null
	return state.active_at(side, slot)


func _hp_of(c: Combatant) -> int:
	return int(display_hp.get(c.uid, c.hp))


func _slot_name(side: int, slot: int) -> String:
	var c := state.active_at(side, slot)
	return "%s %s" % ["L" if slot == 0 else "R", _short(c)]


func _status_text(c: Combatant) -> String:
	var parts: Array[String] = []
	for id in BattleState.STATUSES:
		if not c.statuses.has(id):
			continue
		var s: Dictionary = c.statuses[id]
		var code: String = BattleState.STATUS_CODES[id]
		if id == "stagger":
			parts.append("STG")
		elif int(s["from"]) > state.round_no:
			parts.append("%s(next rd)" % code)
		elif id == "shield":
			parts.append("SHD%d" % int(s["amount"]))
		else:
			parts.append("%s%d" % [code, int(s["expires"]) - state.round_no + 1])
	if c.stagger_immune_until >= state.round_no and not c.statuses.has("stagger"):
		parts.append("stg-immune")
	if c.guarding:
		parts.append("GUARD")
	return " ".join(parts)


func _all_set() -> bool:
	for c in state.living_active(0):
		if not (plan["actions"] as Dictionary).has((c as Combatant).uid):
			return false
	return true


func _action_text(uid: String) -> String:
	var acts: Dictionary = plan["actions"]
	if not acts.has(uid):
		return "(choosing...)" if uid == editing_uid else "(no action yet)"
	var a: Dictionary = acts[uid]
	var c := state.get_c(uid)
	match str(a["kind"]):
		"strike":
			return "Strike > %s" % _slot_name(1, int(a["target_slot"]))
		"guard":
			return "Guard"
		"switch":
			return "Switch > %s" % _short(state.get_c(str(a["switch_to"])))
		"move":
			var m: MoveDef = content.get_move(str(a["move"]))
			var t := ""
			match m.target:
				"enemy":
					t = _slot_name(1, int(a["target_slot"]))
				"all_enemies":
					t = "both foes"
				"self":
					t = "self"
				_:
					t = _slot_name(c.side, int(a["target_slot"]))
			return "%s > %s" % [m.name, t]
	return "?"


## Summarize what one action did in a preview/resolution event list.
func _outcome(events: Array, aid: String, compact: bool = false) -> String:
	var parts: Array[String] = []
	for e in events:
		if str(e.get("action_id", "")) != aid:
			continue
		match str(e["type"]):
			"action_canceled":
				return "CANCELED (%s)" % str(e["cause"])
			"action_fizzled":
				return "FIZZLES (%s)" % str(e["cause"])
			"action_delayed":
				parts.append("delayed to round end")
			"action_started":
				if bool(e.get("charge", false)):
					parts.append("starts charging")
				elif str(e.get("redirect", "")) != "":
					parts.append("[%s]" % str(e["redirect"]))
			"damage_resolved":
				var t := state.get_c(str(e["target"]))
				var strong := str(e["label"]) == Stones.STRONG
				var sh := ""
				if int(e["absorbed"]) > 0:
					sh = (" (%d shd)" if compact else " (%d shielded)") % int(e["absorbed"])
				parts.append("%s %d%s%s%s" % [_short(t), int(e["damage"]), ("!" if compact else " STRONG") if strong else "", sh,
					" KO" if int(e["hp_after"]) == 0 else ""])
			"status_changed":
				if str(e["change"]) in ["applied", "refreshed"]:
					parts.append("%s +%s" % [_short(state.get_c(str(e["target"]))), BattleState.STATUS_CODES[str(e["status"])]])
				elif str(e["change"]) == "immune":
					parts.append("immune")
			"energy_changed":
				if str(e.get("text", "")) != "" and str(e["cause"]) != "Strike" and str(e["cause"]) != "Guard":
					parts.append("%s +EN" % _short(state.get_c(str(e["target"]))))
	if parts.is_empty():
		return "ok"
	return ("= " if compact else "-> ") + ", ".join(parts)


func _forecast_text(it: Dictionary) -> String:
	if str(it["kind"]) == "charge":
		return "(hits next rd)"
	var rows := BattleEngine.forecast_targets(state, str(it["actor"]), str(it["move"]), int(it["target_slot"]))
	if rows.is_empty():
		return "-> no target"
	var bits: Array[String] = []
	for r in rows:
		var t := state.get_c(str(r["target"]))
		var m: MoveDef = content.get_move(str(it["move"]))
		if m.is_damaging():
			var lab := ""
			if str(r["label"]) == Stones.STRONG:
				lab = "!"
			bits.append("%s %d%s*" % [_short(t), int(r["hp_loss"]), lab])
		else:
			bits.append(_short(t))
	return "-> " + ", ".join(bits)


func _incoming_text(uid: String) -> String:
	var c := state.get_c(uid)
	if c == null or c.ko:
		return ""
	if not preview.is_empty():
		var total := 0
		var any := false
		for e in preview["events"]:
			if str(e["type"]) == "damage_resolved" and str(e["target"]) == uid and str(e.get("action_id", "")).begins_with("E:"):
				total += int(e["hp_loss"])
				any = true
		if not any:
			return "Plan: takes no hits"
		var after := (preview["state"] as BattleState).get_c(uid).hp
		return "Plan: takes %d -> HP %d%s" % [total, after, " (KO!)" if after == 0 else ""]
	var total2 := 0
	var names: Array[String] = []
	for it in state.intents:
		if str(it["kind"]) == "charge":
			continue
		for r in BattleEngine.forecast_targets(state, str(it["actor"]), str(it["move"]), int(it["target_slot"])):
			if str(r["target"]) == uid and int(r["damage"]) > 0:
				total2 += int(r["hp_loss"])
				names.append(content.get_move(str(it["move"])).name)
	if names.is_empty():
		return "Incoming*: none"
	return "Incoming*: %d (%s)" % [total2, ", ".join(names)]


# ================================================================== refresh

func _refresh() -> void:
	_refresh_top()
	_refresh_panels()


func _refresh_top() -> void:
	_round_label.text = "Round %d" % state.round_no
	UIKit.set_pips(_charge_pips, state.charge, Color("8e4fc9"))
	for ch in _reserve_box.get_children():
		ch.queue_free()
	for c in state.side_members(0):
		var cc: Combatant = c
		if state.is_active(cc.uid):
			continue
		var tag := UIKit.stone_tag(cc.def.affinity, 5)
		(tag.get_child(0) as Label).text = _short(cc).substr(0, 3)
		if cc.ko:
			tag.modulate = Color(1, 1, 1, 0.35)
		tag.tooltip_text = "%s HP %d/%d EN %d" % [cc.def.name, cc.hp, cc.def.hp, cc.energy]
		_reserve_box.add_child(tag)
	var order: Array[String] = []
	var star := ""
	if not preview.is_empty():
		for e in preview["events"]:
			var t := str(e["type"])
			if t in ["action_started", "action_canceled", "action_fizzled", "action_delayed"] and str(e.get("action_id", "")) != "POWER":
				var c := state.get_c(str(e["actor"]))
				var mark := ""
				if t == "action_canceled":
					mark = "(x)"
				elif t == "action_fizzled":
					mark = "(fizzle)"
				elif t == "action_delayed":
					mark = "(delayed)"
				order.append(_short(c) + mark)
	else:
		star = "*"
		for e in BattleEngine.provisional_order(state, plan):
			order.append(_short(state.get_c(str(e["actor"]))))
	var head := "Order: " if star == "" else "Order so far*: "
	_order_label.text = head + " > ".join(order) + "    [Tab] chart  [L] log"


func _refresh_panels() -> void:
	for side in 2:
		var uis: Array = _enemy_ui if side == 1 else _player_ui
		for slot in 2:
			var ui: Dictionary = uis[slot]
			var p: Panel = ui["panel"]
			var c := _occupant(side, slot)
			var lines: Array = ui["lines"]
			if c == null:
				p.visible = false
				continue
			p.visible = true
			ui["uid"] = c.uid
			var tag: PanelContainer = ui["tag"]
			tag.add_theme_stylebox_override("panel", UIKit.box(Stones.color(c.def.affinity), UIKit.INK, 1, 1, 0))
			var tl: Label = ui["tag_label"]
			tl.text = Stones.code(c.def.affinity)
			tl.add_theme_color_override("font_color", UIKit.INK if UIKit.DARK_TEXT_STONES.has(c.def.affinity) else Color.WHITE)
			var hp := _hp_of(c)
			(ui["name"] as Label).text = c.def.name + ("  [KO]" if hp <= 0 else "")
			var hf: ColorRect = ui["hp_fill"]
			hf.size = Vector2(60.0 * float(hp) / float(c.def.hp), 3)
			hf.color = UIKit.hp_color(hp, c.def.hp)
			(ui["hp_label"] as Label).text = "HP %d/%d" % [hp, c.def.hp]
			var en: HBoxContainer = ui["en"]
			en.visible = c.def.uses_energy
			UIKit.set_pips(en, c.energy, Color("3c78d8"))
			p.modulate = Color(1, 1, 1, 0.55) if hp <= 0 else Color.WHITE
			var st := _status_text(c)
			(lines[0] as Label).text = ("EN %d  " % c.energy if c.def.uses_energy else "BOSS  ") + st
			if side == 1:
				var ils: Array[String] = []
				for it in state.intents:
					if str(it["actor"]) != c.uid:
						continue
					var m: MoveDef = content.get_move(str(it["move"]))
					var head := ""
					if str(it["kind"]) == "charge":
						head = "CHARGING "
					elif str(it["kind"]) == "release":
						head = "RELEASE "
					var res := _outcome(preview["events"], "E:%d" % int(it["id"]), true) if not preview.is_empty() else _forecast_text(it)
					ils.append("> %s%s %s %s" % [head, m.name, Stones.code(m.affinity), res])
				(lines[1] as Label).text = ils[0] if ils.size() > 0 else ("(no action)" if hp > 0 else "")
				(lines[2] as Label).text = ils[1] if ils.size() > 1 else ""
				for i in [1, 2]:
					(lines[i] as Label).add_theme_color_override("font_color", Color("8a2a20") if preview.is_empty() else UIKit.INK)
			else:
				var act := "Plan: " + _action_text(c.uid)
				if not preview.is_empty() and (plan["actions"] as Dictionary).has(c.uid):
					act += " " + _outcome(preview["events"], "P:" + c.uid, true)
				(lines[1] as Label).text = act if hp > 0 else ""
				(lines[2] as Label).text = _incoming_text(c.uid) if hp > 0 and mode != "resolving" else ""
				var editing := c.uid == editing_uid and mode in ["action", "target", "switch"]
				p.add_theme_stylebox_override("panel", UIKit.box(Color("fff4cc") if editing else UIKit.PAPER, UIKit.INK, 1))


# ================================================================== commands

func _clear_cmds() -> void:
	_cmd_grid.columns = 2
	for ch in _cmd_grid.get_children():
		_cmd_grid.remove_child(ch)
		ch.queue_free()


func _cmd(text: String, cb: Callable, enabled: bool = true, info: Callable = Callable()) -> Button:
	var b := UIKit.button(text, 7)
	b.custom_minimum_size = Vector2(196 if _cmd_grid.columns == 1 else 97, 12)
	b.clip_text = true
	b.disabled = not enabled
	b.pressed.connect(func():
		if resolving:
			return
		cb.call())
	if info.is_valid():
		b.focus_entered.connect(func(): _last_focus = b; info.call())
		b.mouse_entered.connect(info)
	else:
		b.focus_entered.connect(func(): _last_focus = b)
	_cmd_grid.add_child(b)
	return b


func _focus_first(prefer: String = "") -> void:
	var target: Button = null
	for ch in _cmd_grid.get_children():
		var b := ch as Button
		if b == null:
			continue
		if prefer != "" and b.text.begins_with(prefer):
			target = b
			break
		if target == null and not b.disabled:
			target = b
	if target == null and _cmd_grid.get_child_count() > 0:
		target = _cmd_grid.get_child(0) as Button
	if target != null:
		target.call_deferred("grab_focus")


func _rebuild() -> void:
	_clear_cmds()
	match mode:
		"action":
			_build_action()
		"target":
			_build_target()
		"switch":
			_build_switch()
		"power":
			_build_power()
		"power_target":
			_build_power_target()
		"review":
			_build_review()
		"replacement":
			_build_replacement()
		"finished":
			_build_finished()
		"resolving":
			_cmd_header.text = "Resolving...  (Enter or Esc to skip)"
	_refresh()


func _build_action() -> void:
	var c := state.get_c(editing_uid)
	_cmd_header.text = "%s (slot %s): choose an action" % [c.def.name, "L" if state.slot_of(c.uid) == 0 else "R"]
	for opt in BattleEngine.action_options(state, c.uid):
		var o: Dictionary = opt
		match str(o["kind"]):
			"move":
				var m: MoveDef = content.get_move(str(o["move"]))
				_cmd("%s  %dEN" % [m.name, m.cost], _choose_move.bind(m.id), bool(o["enabled"]), _info_move.bind(c.uid, m.id, str(o["reason"])))
			"strike":
				_cmd("Strike  0EN (+1)", _choose_move.bind("strike"), true, _info_move.bind(c.uid, "strike", ""))
			"guard":
				_cmd("Guard  (+1EN)", _choose_guard, bool(o["enabled"]), _info_guard.bind(c.uid, str(o["reason"])))
			"switch":
				_cmd("Switch out", func(): mode = "switch"; _rebuild(), bool(o["enabled"]), _info_switch.bind(c.uid, str(o["reason"])))
	if not state.powers_unlocked.is_empty():
		var p: Dictionary = plan["power"]
		var label := "Gauntlet Power" if p.is_empty() else "Power: %s" % BattleState.POWERS[str(p["id"])]["name"]
		_cmd(label, func(): power_return = "action"; mode = "power"; _rebuild(), true, _info_power_overview)
	else:
		_cmd("Stone chart (Tab)", func(): _toggle_overlay("matchup"), true)
	_focus_first()


func _choose_move(mid: String) -> void:
	var c := state.get_c(editing_uid)
	var m: MoveDef = content.get_move(mid)
	var slots := BattleEngine.move_target_slots(state, c, m)
	if slots.is_empty():
		return
	var kind := "strike" if mid == "strike" else "move"
	if slots.size() == 1:
		_set_action(c.uid, {"kind": kind, "move": mid, "target_slot": int(slots[0])})
	else:
		pending_move = mid
		mode = "target"
		_rebuild()


func _choose_guard() -> void:
	_set_action(editing_uid, {"kind": "guard"})


func _set_action(uid: String, action: Dictionary) -> void:
	# A reserve can only be chosen by one switch; clear a conflicting earlier choice explicitly.
	(plan["actions"] as Dictionary)[uid] = action
	_update_preview()
	var next := ""
	for c in state.living_active(0):
		if not (plan["actions"] as Dictionary).has((c as Combatant).uid):
			next = (c as Combatant).uid
			break
	if next != "":
		editing_uid = next
		mode = "action"
	else:
		editing_uid = ""
		mode = "review"
	_rebuild()


func _update_preview() -> void:
	preview = {}
	if _all_set() and BattleEngine.validate_plan(state, plan).is_empty():
		preview = BattleEngine.preview_plan(state, plan)


func _build_target() -> void:
	var c := state.get_c(editing_uid)
	var m: MoveDef = content.get_move(pending_move)
	_cmd_header.text = "%s: choose a target" % m.name
	for slot in BattleEngine.move_target_slots(state, c, m):
		var s := int(slot)
		var text := ""
		if m.target == "enemy":
			var t := state.active_at(1, s)
			var rows := BattleEngine.forecast_targets(state, c.uid, m.id, s)
			var dmg := ""
			if m.is_damaging() and not rows.is_empty():
				var r: Dictionary = rows[0]
				var redirected := str(r["target"]) != t.uid
				dmg = " %d%s%s" % [int(r["hp_loss"]), " " + str(r["label"]) if str(r["label"]) != Stones.EVEN else "",
					" KO" if int(r["hp_loss"]) >= state.get_c(str(r["target"])).hp else ""]
				if redirected:
					dmg += " (Taunt->%s)" % _short(state.get_c(str(r["target"])))
			text = "%s %s%s" % ["L" if s == 0 else "R", _short(t), dmg]
		else:
			var t2 := state.active_at(c.side, s)
			text = "%s %s HP %d/%d" % ["L" if s == 0 else "R", _short(t2), t2.hp, t2.def.hp]
		var kind := "strike" if m.id == "strike" else "move"
		_cmd(text, _set_action.bind(c.uid, {"kind": kind, "move": m.id, "target_slot": s}), true, _info_move.bind(c.uid, m.id, ""))
	_cmd("Back (Esc)", _back, true)
	_focus_first()


func _build_switch() -> void:
	var c := state.get_c(editing_uid)
	_cmd_header.text = "Switch %s out for:" % c.def.name
	var taken := {}
	for uid in plan["actions"]:
		var a: Dictionary = plan["actions"][uid]
		if str(a["kind"]) == "switch" and str(uid) != c.uid:
			taken[str(a["switch_to"])] = true
	for r in state.side_members(0):
		var rc: Combatant = r
		if state.is_active(rc.uid):
			continue
		var ok := not rc.ko and not taken.has(rc.uid)
		var why := "knocked out" if rc.ko else ("already switching in" if taken.has(rc.uid) else "")
		var text := "%s %s %d/%d EN%d" % [_short(rc), Stones.code(rc.def.affinity), rc.hp, rc.def.hp, rc.energy]
		if why != "":
			text = "%s (%s)" % [_short(rc), why]
		_cmd(text, _set_action.bind(c.uid, {"kind": "switch", "switch_to": rc.uid}), ok, _info_reserve.bind(rc.uid, why))
	_cmd("Back (Esc)", _back, true)
	_focus_first()


func _build_power() -> void:
	_cmd_header.text = "Gauntlet Power (Charge %d/3, max one per round)" % state.charge
	for po in BattleEngine.power_options(state):
		var o: Dictionary = po
		_cmd("%s  (%d Charge)" % [o["name"], o["cost"]], func(): pending_power = str(o["id"]); mode = "power_target"; _rebuild(),
			bool(o["enabled"]), func(): _info.text = "[b]%s[/b] (%d Charge)\n%s%s" % [o["name"], o["cost"], o["text"], ("\n[color=#c8423a]" + str(o["reason"]) + "[/color]") if not bool(o["enabled"]) else ""])
	_cmd("No Power this round", func(): plan["power"] = {}; _update_preview(); _return_from_power(), true,
		func(): _info.text = "Keep your Charge. Charge earned during this round can only be spent next round.")
	_cmd("Back (Esc)", _back, true)
	_focus_first()


func _build_power_target() -> void:
	var p: Dictionary = BattleState.POWERS[pending_power]
	_cmd_header.text = "%s: choose an active ally" % p["name"]
	for c in state.living_active(0):
		var cc: Combatant = c
		var why := ""
		if pending_power == "haste":
			var a: Dictionary = (plan["actions"] as Dictionary).get(cc.uid, {})
			if str(a.get("kind", "")) in ["switch", "guard"]:
				why = "is %s: Haste would be wasted" % str(a["kind"])
		var text := "%s HP %d/%d" % [_short(cc), cc.hp, cc.def.hp]
		if why != "":
			text = "%s (%s)" % [_short(cc), why]
		_cmd(text, func(): plan["power"] = {"id": pending_power, "target": cc.uid}; _update_preview(); _return_from_power(), why == "",
			func(): _info.text = "[b]%s -> %s[/b]\n%s\n%s" % [p["name"], cc.def.name, p["text"], _status_text(cc)])
	_cmd("Back (Esc)", _back, true)
	_focus_first()


func _return_from_power() -> void:
	mode = "review" if _all_set() else "action"
	if mode == "action" and editing_uid == "":
		for c in state.living_active(0):
			if not (plan["actions"] as Dictionary).has((c as Combatant).uid):
				editing_uid = (c as Combatant).uid
				break
	_rebuild()


func _build_review() -> void:
	_cmd_header.text = "Plan ready. Check the outcome, then confirm."
	_cmd_grid.columns = 1
	var errs := BattleEngine.validate_plan(state, plan)
	for c in state.living_active(0):
		var cc: Combatant = c
		_cmd("%s: %s" % [_short(cc), _action_text(cc.uid)], _edit_uid.bind(cc.uid), true, _info_review)
	if not state.powers_unlocked.is_empty():
		var p: Dictionary = plan["power"]
		var label := "Power: none" if p.is_empty() else "Power: %s > %s" % [BattleState.POWERS[str(p["id"])]["name"], _short(state.get_c(str(p["target"])))]
		_cmd(label, func(): power_return = "review"; mode = "power"; _rebuild(), true, _info_power_overview)
	var confirm := _cmd("CONFIRM ROUND", _confirm, errs.is_empty(), _info_review)
	confirm.add_theme_color_override("font_color", UIKit.INK)
	_focus_first("CONFIRM")


func _edit_uid(uid: String) -> void:
	editing_uid = uid
	mode = "action"
	_rebuild()


func _edit_slot(slot: int) -> void:
	if resolving or _overlay != null or not (mode in ["action", "target", "switch", "power", "power_target", "review"]):
		return
	var c := state.active_at(0, slot)
	if c != null and c.alive():
		_edit_uid(c.uid)


func _build_replacement() -> void:
	var slot := int(state.pending_replacements[0])
	_cmd_header.text = "Free replacement for slot %s:" % ("L" if slot == 0 else "R")
	for r in state.side_members(0):
		var rc: Combatant = r
		if state.is_active(rc.uid):
			continue
		var text := "%s %s %d/%d EN%d" % [_short(rc), Stones.code(rc.def.affinity), rc.hp, rc.def.hp, rc.energy] if not rc.ko else "%s (knocked out)" % _short(rc)
		_cmd(text, _replace.bind(slot, rc.uid), not rc.ko, _info_reserve.bind(rc.uid, "knocked out" if rc.ko else ""))
	_info.text = "A knocked-out Humanmon is replaced for free at the end of the round. The newcomer can act next round."
	_focus_first()


func _replace(slot: int, uid: String) -> void:
	_record_all(BattleEngine.choose_replacement(state, slot, uid))
	if state.phase == "replacement":
		_rebuild()
	else:
		_next_round()


func _build_finished() -> void:
	var r := state.result
	_cmd_header.text = {"victory": "VICTORY! Every enemy is down.", "defeat": "DEFEAT. Your whole party is down.",
		"stalemate": "STALEMATE: round limit reached (not a win)."}.get(r, r)
	_cmd_header.add_theme_color_override("font_color", UIKit.GOOD if r == "victory" else UIKit.BAD)
	_cmd("Restart battle", func(): main.call("start_battle", party_ids, encounter_id, powers), true,
		func(): _info.text = "Starts this encounter again from scratch: HP, Energy, Charge, statuses, passives and intents all reset.")
	_cmd("Back to Arena", func(): main.call("show_arena"), true, func(): _info.text = "Change the party or encounter.")
	_cmd("Battle log (L)", func(): _toggle_overlay("log"), true)
	_focus_first()


# ================================================================== info panel

func _info_move(uid: String, mid: String, reason: String) -> void:
	var c := state.get_c(uid)
	var m: MoveDef = content.get_move(mid)
	var t := "[b]%s[/b] %s" % [m.name, UIKit.stone_bb(m.affinity)]
	if m.is_damaging():
		t += " pow %d" % m.power
	t += " cost %d%s\n" % [m.cost, " QUICK" if m.quick else ""]
	t += m.description + "\n"
	if reason != "":
		t += "[color=#c8423a]%s[/color]\n" % reason
	if m.is_damaging():
		if m.affinity == c.def.affinity:
			t += "Attuned x1.2\n"
		var slots := [-1] if m.is_spread() else BattleEngine.move_target_slots(state, c, m)
		for s in slots:
			for r in BattleEngine.forecast_targets(state, uid, mid, int(s)):
				var tc := state.get_c(str(r["target"]))
				var ko := int(r["hp_loss"]) >= tc.hp
				t += "vs %s: %d %s%s%s\n" % [_short(tc), int(r["hp_loss"]), str(r["label"]).to_lower() if str(r["label"]) != Stones.EVEN else "",
					" KO" if ko else "", " (shield)" if int(r["absorbed"]) > 0 else ""]
		t += "[color=#7c838c]* vs current state; Guard, buffs, switches and order can change it.[/color]"
	_info.text = t


func _info_guard(uid: String, reason: String) -> void:
	var t := "[b]Guard[/b]: take x0.5 damage this round. +1 Energy. Not two rounds in a row.\n"
	if reason != "":
		t += "[color=#c8423a]%s[/color]\n" % reason
	t += _incoming_text(uid)
	_info.text = t


func _info_switch(uid: String, reason: String) -> void:
	var t := "[b]Switch[/b]: uses this action. The newcomer takes hits aimed at this slot and cannot act this round.\n"
	if reason != "":
		t += "[color=#c8423a]%s[/color]\n" % reason
	for r in state.side_members(0):
		var rc: Combatant = r
		if not state.is_active(rc.uid):
			t += "%s %s %s\n" % [_short(rc), UIKit.stone_bb(rc.def.affinity), "KO" if rc.ko else "%d/%d EN%d" % [rc.hp, rc.def.hp, rc.energy]]
	_info.text = t


func _info_reserve(uid: String, why: String) -> void:
	var rc := state.get_c(uid)
	var t := "[b]%s[/b] %s %s\nHP %d/%d  EN %d  %s\n" % [rc.def.name, UIKit.stone_bb(rc.def.affinity), rc.def.role, rc.hp, rc.def.hp, rc.energy, _status_text(rc)]
	t += "Passive: %s" % rc.def.passive_name
	if why != "":
		t += "\n[color=#c8423a]Unavailable: %s[/color]" % why
	_info.text = t


func _info_power_overview() -> void:
	var t := "[b]Gauntlet Charge %d/3[/b]\n+1 per round for a STRONG hit; +1 when an ally is knocked out.\n" % state.charge
	for po in BattleEngine.power_options(state):
		t += "%s (%d): %s\n" % [po["name"], po["cost"], po["text"]]
	_info.text = t


func _info_review() -> void:
	var errs := BattleEngine.validate_plan(state, plan)
	if not errs.is_empty():
		_info.text = "[color=#c8423a]" + "\n".join(errs) + "[/color]"
		return
	if preview.is_empty():
		_info.text = "Choose every action to see the exact outcome."
		return
	var t := "[b]Planned outcome[/b] (exact):\n"
	var seen := {}
	for e in preview["events"]:
		var aid := str(e.get("action_id", ""))
		if aid == "" or seen.has(aid):
			continue
		if not (str(e["type"]) in ["action_started", "action_canceled", "action_fizzled", "action_delayed", "power_used", "switched", "guarded"]):
			continue
		seen[aid] = true
		var who := ""
		if aid == "POWER":
			who = "Power"
			t += "%s: %s\n" % [who, str(e["text"])]
			continue
		var actor := state.get_c(aid.substr(2)) if aid.begins_with("P:") else state.get_c(str(e.get("actor", "")))
		var mid := str(e.get("move", ""))
		var mname := content.get_move(mid).name if mid != "" and content.moves.has(mid) else str(e["type"]).capitalize()
		t += "%s %s %s\n" % [_short(actor), mname, _outcome(preview["events"], aid, true)]
	_info.text = t


# ================================================================== resolution + playback

func _confirm() -> void:
	if resolving or mode != "review":
		return
	var errs := BattleEngine.validate_plan(state, plan)
	if not errs.is_empty():
		_info.text = "[color=#c8423a]" + "\n".join(errs) + "[/color]"
		return
	resolving = true
	skip = false
	display_hp = {}
	for c in state.combatants:
		display_hp[(c as Combatant).uid] = (c as Combatant).hp
	display_active = [(state.active[0] as Array).duplicate(), (state.active[1] as Array).duplicate()]
	var ev := BattleEngine.resolve_round(state, plan)
	preview = {}
	mode = "resolving"
	_rebuild()
	await _play(ev)
	display_hp = {}
	display_active = []
	resolving = false
	_after_round()


func _play(ev: Array) -> void:
	var shown: Array[String] = []
	var reduced: bool = bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	for e in ev:
		_record(e)
		var t := str(e["type"])
		if t == "damage_resolved" or t == "healed":
			display_hp[str(e["target"])] = int(e["hp_after"])
		elif t == "knocked_out":
			display_hp[str(e["target"])] = 0
		elif t == "switched":
			(display_active[int(e["side"])] as Array)[int(e["slot"])] = str(e["in"])
		var txt := str(e.get("text", ""))
		if txt == "":
			continue
		shown.append(txt)
		if shown.size() > 7:
			shown.pop_front()
		_info.text = "\n".join(shown)
		_refresh_panels()
		if t == "damage_resolved" and not reduced and not skip:
			_flash(str(e["target"]))
		if not skip and is_inside_tree():
			await get_tree().create_timer(0.4).timeout


func _flash(uid: String) -> void:
	for ui in _enemy_ui + _player_ui:
		var d: Dictionary = ui
		if str(d["uid"]) == uid:
			var p: Panel = d["panel"]
			var tw := create_tween()
			tw.tween_property(p, "modulate", Color(1, 0.6, 0.6), 0.08)
			tw.tween_property(p, "modulate", Color.WHITE, 0.15)


func _after_round() -> void:
	if state.result != "":
		mode = "finished"
		_rebuild()
		return
	if state.phase == "replacement":
		mode = "replacement"
		_rebuild()
		return
	_next_round()


func _next_round() -> void:
	_record_all(BattleEngine.start_round(state))
	_begin_planning()


func _begin_planning() -> void:
	plan = {"actions": {}, "power": {}}
	preview = {}
	var first := state.living_active(0)
	editing_uid = (first[0] as Combatant).uid if not first.is_empty() else ""
	mode = "action"
	_rebuild()


func _record_all(ev: Array) -> void:
	for e in ev:
		_record(e)


func _record(e: Dictionary) -> void:
	var txt := str(e.get("text", ""))
	if txt != "":
		log_lines.append(txt)
	var d := e.duplicate()
	d.erase("text")
	debug_lines.append("[R%d] %s %s" % [int(e.get("round", 0)), str(e["type"]), JSON.stringify(d)])


# ================================================================== back / overlays / input

func _back() -> void:
	match mode:
		"target", "switch":
			mode = "action"
		"power":
			mode = power_return
			if mode == "action" and editing_uid == "":
				_return_from_power()
				return
		"power_target":
			mode = "power"
		"action":
			if _all_set():
				mode = "review"
			else:
				var actives := state.living_active(0)
				var idx := -1
				for i in actives.size():
					if (actives[i] as Combatant).uid == editing_uid:
						idx = i
				if idx > 0:
					editing_uid = (actives[idx - 1] as Combatant).uid
				else:
					_toggle_overlay("menu")
					return
		"review":
			var actives2 := state.living_active(0)
			editing_uid = (actives2[actives2.size() - 1] as Combatant).uid
			mode = "action"
		_:
			_toggle_overlay("menu")
			return
	_rebuild()


func _input(event: InputEvent) -> void:
	if _overlay_kind == "log" and UIKit.scroll_rich(_log_rich, event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("matchup_ref"):
		get_viewport().set_input_as_handled()
		_toggle_overlay("matchup")
	elif event.is_action_pressed("toggle_log"):
		get_viewport().set_input_as_handled()
		_toggle_overlay("log")
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _overlay != null:
			_close_overlay()
		elif resolving:
			skip = true
		elif state != null:
			_back()
	elif event.is_action_pressed("ui_accept") and resolving:
		get_viewport().set_input_as_handled()
		skip = true


func _toggle_overlay(kind: String) -> void:
	if _overlay != null:
		var same := _overlay_kind == kind
		_close_overlay()
		if same:
			return
	if state == null:
		return
	_overlay_kind = kind
	var p := PanelContainer.new()
	p.position = Vector2(4, 4)
	p.size = Vector2(312, 172)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay = p
	add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var close := UIKit.button("Close (Esc)", 7)
	close.custom_minimum_size = Vector2(70, 12)
	match kind:
		"matchup":
			_build_matchup(v)
		"log":
			v.add_child(UIKit.label("BATTLE LOG" + ("  (debug details)" if _log_debug else ""), 8))
			_log_rich = UIKit.rich(6)
			_log_rich.custom_minimum_size = Vector2(304, 136)
			_log_rich.scroll_active = true
			_log_rich.scroll_following = true
			_log_rich.mouse_filter = Control.MOUSE_FILTER_STOP
			_log_rich.bbcode_enabled = false
			_log_rich.text = "\n".join(debug_lines if _log_debug else log_lines)
			v.add_child(_log_rich)
			var h := HBoxContainer.new()
			var dbg := UIKit.button("Debug details: %s" % ("ON" if _log_debug else "OFF"), 7)
			dbg.custom_minimum_size = Vector2(100, 12)
			dbg.pressed.connect(func():
				_log_debug = not _log_debug
				_toggle_overlay("log")
				_toggle_overlay("log"))
			h.add_child(dbg)
			h.add_child(close)
			v.add_child(h)
			close.pressed.connect(_close_overlay)
			close.call_deferred("grab_focus")
			return
		"menu":
			v.add_child(UIKit.label("MENU", 8))
			var items := [
				["Resume", _close_overlay],
				["Restart battle", func(): main.call("start_battle", party_ids, encounter_id, powers)],
				["Back to Arena", func(): main.call("show_arena")],
				["Battle log (L)", func(): _toggle_overlay("log")],
				["Stone chart (Tab)", func(): _toggle_overlay("matchup")],
			]
			var first: Button = null
			for it in items:
				var b := UIKit.button(str(it[0]), 7)
				b.custom_minimum_size = Vector2(110, 12)
				b.pressed.connect(it[1])
				v.add_child(b)
				if first == null:
					first = b
			var rm := UIKit.button("", 7)
			rm.custom_minimum_size = Vector2(110, 12)
			var st: Dictionary = main.get("settings")
			rm.text = "Reduced motion: %s" % ("ON" if bool(st["reduced_motion"]) else "OFF")
			rm.pressed.connect(func():
				st["reduced_motion"] = not bool(st["reduced_motion"])
				rm.text = "Reduced motion: %s" % ("ON" if bool(st["reduced_motion"]) else "OFF"))
			v.add_child(rm)
			first.call_deferred("grab_focus")
			return
	v.add_child(close)
	close.pressed.connect(_close_overlay)
	close.call_deferred("grab_focus")


func _build_matchup(v: VBoxContainer) -> void:
	v.add_child(UIKit.label("STONE CHART  (row = move's Stone, column = defender)", 8))
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 1)
	g.add_theme_constant_override("v_separation", 1)
	v.add_child(g)
	var corner := UIKit.label("ATK\\DEF", 6)
	corner.custom_minimum_size = Vector2(40, 11)
	g.add_child(corner)
	for d in Stones.WHEEL:
		var tag := UIKit.stone_tag(d, 6)
		tag.custom_minimum_size = Vector2(40, 11)
		g.add_child(tag)
	for a in Stones.WHEEL:
		var tag := UIKit.stone_tag(a, 6)
		tag.custom_minimum_size = Vector2(40, 11)
		g.add_child(tag)
		for d in Stones.WHEEL:
			var lab := Stones.label(a, d)
			var cell := PanelContainer.new()
			var col := Color("cdeccd") if lab == Stones.STRONG else (Color("f2c9c4") if lab == Stones.WEAK else UIKit.PAPER)
			cell.add_theme_stylebox_override("panel", UIKit.box(col, Color("b0b4b0"), 1, 1, 0))
			cell.custom_minimum_size = Vector2(40, 11)
			var txt := "x1.5 STRONG" if lab == Stones.STRONG else ("x0.75 weak" if lab == Stones.WEAK else "x1")
			var l := UIKit.label(txt, 6)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(l)
			g.add_child(cell)
	var notes := UIKit.label("Wheel: SOU > TIM > MND > SPC > PWR > REA > SOU. Each beats the next two.\nOpposites are x1: SOU-SPC, TIM-PWR, MND-REA. Same Stone as user: x1.2.\nStrike is Neutral (x1 vs all, never attuned). Heals and statuses ignore Stones.", 6)
	v.add_child(notes)


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = null
	_overlay_kind = ""
	if _last_focus != null and is_instance_valid(_last_focus) and _last_focus.is_inside_tree():
		_last_focus.call_deferred("grab_focus")
	else:
		_focus_first()
