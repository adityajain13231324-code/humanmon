extends Control
## Test Arena: pick your team (the order matters: #1 fights first) and a fight.

var main: Node
var party: Array = []
var encounter_id := ""
var _rows: Array = []          # [{"id", "main": Button, "up": Button}]
var _enc_buttons: Dictionary = {}
var _enc_desc: Label
var _char_desc: Label
var _start: Button
var _specials: Button
var _reset: Button
var _reset_armed := false


func _ready() -> void:
	var content: ContentDB = main.get("content")
	var choice: Dictionary = main.get("arena_choice")
	party = (choice["party"] as Array).duplicate()
	encounter_id = str(choice["encounter"])

	var title := UIKit.label("TEST ARENA", 10)
	title.position = Vector2(4, 1)
	add_child(title)
	var back := UIKit.button("Back (Esc)", 7)
	back.position = Vector2(266, 2)
	back.custom_minimum_size = Vector2(50, 11)
	back.pressed.connect(func(): main.call("show_launch"))
	add_child(back)
	# Test switch: in the story, Transform is locked at the start. Here you can turn it on or off.
	_specials = UIKit.button("", 7)
	_specials.position = Vector2(176, 2)
	_specials.custom_minimum_size = Vector2(86, 11)
	_specials.tooltip_text = "Test switch: is SPECIAL -> Transform unlocked in arena battles?"
	_specials.pressed.connect(func():
		var flags: Dictionary = (main.get("progress") as Dictionary).get_or_add("flags", {})
		flags["transform_unlocked"] = not bool(flags.get("transform_unlocked", false))
		main.call("save_now")
		_refresh())
	add_child(_specials)

	# ---- team (left)
	var lp := PanelContainer.new()
	lp.position = Vector2(2, 15)
	lp.size = Vector2(160, 150)
	add_child(lp)
	var lv := VBoxContainer.new()
	lp.add_child(lv)
	lv.add_child(UIKit.label("1. YOUR TEAM", 8))
	lv.add_child(UIKit.label("Press a name to add/remove. #1 fights first.", 6, UIKit.MUTED))
	for id in ContentDB.PROTOTYPE_SIX:
		var d: CharacterDef = content.get_character(id)
		if d == null:
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 1)
		var tag := UIKit.stone_tag(d.stone)
		tag.custom_minimum_size = Vector2(26, 0)
		h.add_child(tag)
		var b := UIKit.button("", 7)
		b.custom_minimum_size = Vector2(110, 13)
		b.pressed.connect(_toggle.bind(id))
		b.focus_entered.connect(_show_char.bind(id))
		b.mouse_entered.connect(_show_char.bind(id))
		h.add_child(b)
		var up := UIKit.button("^", 7)
		up.custom_minimum_size = Vector2(13, 13)
		up.alignment = HORIZONTAL_ALIGNMENT_CENTER
		up.tooltip_text = "Move up in the order"
		up.pressed.connect(_move_up.bind(id))
		h.add_child(up)
		lv.add_child(h)
		_rows.append({"id": id, "main": b, "up": up})
	_char_desc = UIKit.label("", 6)
	_char_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_char_desc.custom_minimum_size = Vector2(150, 34)
	lv.add_child(_char_desc)

	# ---- fights (right)
	var rp := PanelContainer.new()
	rp.position = Vector2(164, 15)
	rp.size = Vector2(154, 150)
	add_child(rp)
	var rv := VBoxContainer.new()
	rp.add_child(rv)
	rv.add_child(UIKit.label("2. PICK A FIGHT", 8))
	for eid in content.encounter_order:
		var e: EncounterDef = content.get_encounter(eid)
		var b := UIKit.button(e.name, 7)
		b.custom_minimum_size = Vector2(146, 13)
		b.toggle_mode = true
		b.pressed.connect(_pick_encounter.bind(eid))
		b.focus_entered.connect(_show_enc.bind(eid))
		b.mouse_entered.connect(_show_enc.bind(eid))
		rv.add_child(b)
		_enc_buttons[eid] = b
	_enc_desc = UIKit.label("", 6)
	_enc_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enc_desc.custom_minimum_size = Vector2(146, 30)
	rv.add_child(_enc_desc)
	_start = UIKit.button("3. START BATTLE", 8)
	_start.custom_minimum_size = Vector2(146, 16)
	_start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start.pressed.connect(_on_start)
	rv.add_child(_start)

	var foot := UIKit.label("Arrows/WASD move - Enter/Z select - Esc/X back", 6)
	foot.position = Vector2(4, 168)
	add_child(foot)
	_reset = UIKit.button("Reset levels", 6)
	_reset.position = Vector2(236, 166)
	_reset.custom_minimum_size = Vector2(80, 11)
	_reset.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reset.tooltip_text = "Start again from level 1 (asks twice)"
	_reset.pressed.connect(_on_reset)
	add_child(_reset)
	_refresh()
	_start.grab_focus()


func _toggle(id: String) -> void:
	if party.has(id):
		party.erase(id)
	elif party.size() < 6:
		party.append(id)
	_refresh()


func _move_up(id: String) -> void:
	var i := party.find(id)
	if i > 0:
		party[i] = party[i - 1]
		party[i - 1] = id
	_refresh()


func _pick_encounter(eid: String) -> void:
	encounter_id = eid
	_refresh()


func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset.text = "Sure? Press again"
		return
	_reset_armed = false
	_reset.text = "Reset levels"
	main.call("reset_progress")
	_refresh()


func _level(id: String) -> int:
	return Progression.level_of(main.get("progress"), id)


func _show_char(id: String) -> void:
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.get_character(id)
	var lv := _level(id)
	var rec: Dictionary = ((main.get("progress") as Dictionary).get("humanmons", {}) as Dictionary).get(id, {})
	var names: Array = []
	for i in d.moves.size():
		var nm := content.get_move(d.moves[i]).name
		names.append(nm if lv >= d.move_level(i) else "%s (Lv%d)" % [nm, d.move_level(i)])
	var xp_txt := "MAX" if lv >= Progression.MAX_LEVEL else "%d/%d XP" % [int(rec.get("xp", 0)), Progression.xp_to_next(lv)]
	_char_desc.text = "%s Lv%d (%s) %s\n%s\nMoves: %s" % [d.name, lv, Stones.display_name(d.stone), xp_txt, d.description, ", ".join(names)]


func _show_enc(eid: String) -> void:
	var lv := Progression.arena_enemy_level(main.get("progress"), party)
	_enc_desc.text = "%s\nEnemies are level %d (your team's average)." % [(main.get("content") as ContentDB).get_encounter(eid).description, lv]


func _refresh() -> void:
	var content: ContentDB = main.get("content")
	for r in _rows:
		var id := str(r["id"])
		var d: CharacterDef = content.get_character(id)
		var i := party.find(id)
		var b: Button = r["main"]
		b.text = ("#%d  %s  Lv%d" % [i + 1, d.name, _level(id)]) if i >= 0 else ("--  %s  Lv%d" % [d.name, _level(id)])
		b.modulate = Color.WHITE if i >= 0 else Color(1, 1, 1, 0.6)
		(r["up"] as Button).disabled = i <= 0
	for eid in _enc_buttons:
		(_enc_buttons[eid] as Button).button_pressed = eid == encounter_id
	if encounter_id != "":
		_show_enc(encounter_id)
	_start.disabled = party.is_empty() or encounter_id == ""
	var unlocked := bool(((main.get("progress") as Dictionary).get("flags", {}) as Dictionary).get("transform_unlocked", false))
	_specials.text = "Transform: %s" % ("ON" if unlocked else "LOCKED")
	if party.is_empty():
		_char_desc.text = "Add at least one Humanmon to your team."


func _on_start() -> void:
	if party.is_empty() or encounter_id == "":
		return
	main.call("start_battle", party, encounter_id)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.call("show_launch")
