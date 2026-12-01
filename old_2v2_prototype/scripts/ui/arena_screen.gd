extends Control
## Test Arena: party setup (order = stones; first two start active), encounter / debug fixture
## selector, Gauntlet Power toggles. No campaign, saving or story unlocks.

var main: Node
var party: Array = []          # ordered character ids (1-6)
var encounter_id := ""
var powers: Array = []
var _rows: Array = []          # [{"id", "main": Button, "up": Button}]
var _enc_buttons: Dictionary = {}
var _enc_desc: Label
var _gauntlet_label: Label
var _power_buttons: Dictionary = {}
var _start: Button
var _status: Label


func _ready() -> void:
	var content: ContentDB = main.get("content")
	var choice: Dictionary = main.get("arena_choice")
	party = (choice["party"] as Array).duplicate()
	encounter_id = str(choice["encounter"])
	powers = (choice["powers"] as Array).duplicate()

	var title := UIKit.label("TEST ARENA", 10)
	title.position = Vector2(4, 1)
	add_child(title)
	var back := UIKit.button("Back (Esc)", 7)
	back.position = Vector2(266, 2)
	back.custom_minimum_size = Vector2(50, 11)
	back.pressed.connect(func(): main.call("show_launch"))
	add_child(back)

	# ---- party (left)
	var lp := PanelContainer.new()
	lp.position = Vector2(2, 15)
	lp.size = Vector2(160, 150)
	add_child(lp)
	var lv := VBoxContainer.new()
	lp.add_child(lv)
	lv.add_child(UIKit.label("PARTY  (press to add/remove, ^ moves up)", 7))
	lv.add_child(UIKit.label("1st = active L, 2nd = active R, rest = reserves", 6, UIKit.MUTED))
	for id in ContentDB.PROTOTYPE_SIX:
		var d: CharacterDef = content.get_character(id)
		if d == null:
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 1)
		var tag := UIKit.stone_tag(d.affinity)
		tag.custom_minimum_size = Vector2(17, 0)
		h.add_child(tag)
		var b := UIKit.button("", 7)
		b.custom_minimum_size = Vector2(118, 13)
		b.pressed.connect(_toggle.bind(id))
		b.focus_entered.connect(_show_char.bind(id))
		b.mouse_entered.connect(_show_char.bind(id))
		h.add_child(b)
		var up := UIKit.button("^", 7)
		up.custom_minimum_size = Vector2(13, 13)
		up.alignment = HORIZONTAL_ALIGNMENT_CENTER
		up.pressed.connect(_move_up.bind(id))
		h.add_child(up)
		lv.add_child(h)
		_rows.append({"id": id, "main": b, "up": up})
	_gauntlet_label = UIKit.label("", 7)
	lv.add_child(_gauntlet_label)
	_status = UIKit.label("", 6, UIKit.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(150, 24)
	lv.add_child(_status)

	# ---- encounters (right)
	var rp := PanelContainer.new()
	rp.position = Vector2(164, 15)
	rp.size = Vector2(154, 150)
	add_child(rp)
	var rv := VBoxContainer.new()
	rp.add_child(rv)
	rv.add_child(UIKit.label("ENCOUNTER / DEBUG FIXTURE", 7))
	for eid in content.encounter_order:
		var e: EncounterDef = content.get_encounter(eid)
		var b := UIKit.button(e.name, 7)
		b.custom_minimum_size = Vector2(146, 12)
		b.toggle_mode = true
		b.pressed.connect(_pick_encounter.bind(eid))
		b.focus_entered.connect(_show_enc.bind(eid))
		b.mouse_entered.connect(_show_enc.bind(eid))
		rv.add_child(b)
		_enc_buttons[eid] = b
	_enc_desc = UIKit.label("", 6)
	_enc_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enc_desc.custom_minimum_size = Vector2(146, 22)
	rv.add_child(_enc_desc)
	var ph := HBoxContainer.new()
	for pid in ["mend", "haste"]:
		var pb := UIKit.button("", 7)
		pb.custom_minimum_size = Vector2(72, 12)
		pb.pressed.connect(_toggle_power.bind(pid))
		ph.add_child(pb)
		_power_buttons[pid] = pb
	rv.add_child(ph)
	_start = UIKit.button("START BATTLE", 8)
	_start.custom_minimum_size = Vector2(146, 14)
	_start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start.pressed.connect(_on_start)
	rv.add_child(_start)

	var foot := UIKit.label("Arrows/WASD move - Enter/Z select - Esc/X back", 6)
	foot.position = Vector2(4, 168)
	add_child(foot)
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


func _toggle_power(pid: String) -> void:
	if powers.has(pid):
		powers.erase(pid)
	else:
		powers.append(pid)
	_refresh()


func _show_char(id: String) -> void:
	var d: CharacterDef = (main.get("content") as ContentDB).get_character(id)
	_status.text = "%s - %s %s. Passive: %s" % [d.name, Stones.display_name(d.affinity), d.role, d.passive_name]


func _show_enc(eid: String) -> void:
	var e: EncounterDef = (main.get("content") as ContentDB).get_encounter(eid)
	_enc_desc.text = e.description


func _refresh() -> void:
	var content: ContentDB = main.get("content")
	for r in _rows:
		var id := str(r["id"])
		var d: CharacterDef = content.get_character(id)
		var i := party.find(id)
		var slot := "--"
		if i == 0:
			slot = "L "
		elif i == 1:
			slot = "R "
		elif i > 1:
			slot = "R%d" % (i - 1)
		var b: Button = r["main"]
		b.text = "%s %s  %d/%d/%d/%d" % [slot, d.name, d.hp, d.atk, d.def, d.spd]
		b.modulate = Color.WHITE if i >= 0 else Color(1, 1, 1, 0.65)
		(r["up"] as Button).disabled = i <= 0
	var defs: Array = party.map(func(x): return content.get_character(str(x)))
	var full := BattleEngine.full_gauntlet(defs)
	_gauntlet_label.text = "Full Gauntlet: %s" % ("YES (+1 starting Charge)" if full else "no (needs 6 different Stones)")
	_gauntlet_label.add_theme_color_override("font_color", UIKit.GOOD if full else UIKit.MUTED)
	for eid in _enc_buttons:
		(_enc_buttons[eid] as Button).button_pressed = eid == encounter_id
	if encounter_id != "":
		_show_enc(encounter_id)
	for pid in _power_buttons:
		var on := powers.has(pid)
		(_power_buttons[pid] as Button).text = "[%s] %s (%d)" % ["x" if on else " ", BattleState.POWERS[pid]["name"], BattleState.POWERS[pid]["cost"]]
	_start.disabled = party.is_empty() or encounter_id == ""
	if party.is_empty():
		_status.text = "Add at least one Humanmon."


func _on_start() -> void:
	if party.is_empty() or encounter_id == "":
		return
	main.call("start_battle", party, encounter_id, powers)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.call("show_launch")
