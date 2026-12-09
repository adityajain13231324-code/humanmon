class_name PcBoxScreen
extends Control
## The Center PC box (640x360, gold look): your team on the left, the box on the right.
## Pick one on either side, then one on the other side to swap them (or an empty slot to move it).
## Rules live in Story.box_swap (always keeps one partner; a team holds 6). Real Buttons (invisible) do the input.

signal finished

const TEAM := Rect2(20, 44, 290, 290)
const BOX := Rect2(330, 44, 290, 290)
const ROW_H := 36.0
const BOX_ROWS := 6

var main: Node
var story: Dictionary
var team_buttons: Array[Button] = []
var box_buttons: Array[Button] = []
var _held := {}                   # {"side": "team"/"box", "index": int}
var _box_top := 0
var _toast := ""
var _toast_t := 0.0
var _t := 0.0
var _in := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 6:
		var b := GoldDialog.ghost(Button.new())
		b.name = "Team%d" % i
		b.position = Vector2(TEAM.position.x + 12, TEAM.position.y + 40 + i * ROW_H)
		b.size = Vector2(TEAM.size.x - 24, ROW_H - 4)
		var k := i
		b.pressed.connect(func(): _pick("team", k))
		add_child(b)
		team_buttons.append(b)
	for i in BOX_ROWS:
		var b := GoldDialog.ghost(Button.new())
		b.name = "Box%d" % i
		b.position = Vector2(BOX.position.x + 12, BOX.position.y + 40 + i * ROW_H)
		b.size = Vector2(BOX.size.x - 24, ROW_H - 4)
		var k := i
		b.pressed.connect(func(): _pick("box", _box_top + k))
		add_child(b)
		box_buttons.append(b)
	for i in 6:
		team_buttons[i].focus_neighbor_right = box_buttons[mini(i, BOX_ROWS - 1)].get_path()
		box_buttons[mini(i, BOX_ROWS - 1)].focus_neighbor_left = team_buttons[i].get_path()
	team_buttons[0].grab_focus()


func _process(delta: float) -> void:
	_t += delta
	_in = minf(1.0, _in + delta * 6.0)
	_toast_t = maxf(0.0, _toast_t - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	# the box scrolls when the cursor pushes past its first or last visible row
	if box_buttons[BOX_ROWS - 1].has_focus() and event.is_action_pressed("ui_down", true) and _box_top + BOX_ROWS < _box().size() + 1:
		_box_top += 1
		get_viewport().set_input_as_handled()
		_sfx("menu_move")
		return
	if box_buttons[0].has_focus() and event.is_action_pressed("ui_up", true) and _box_top > 0:
		_box_top -= 1
		get_viewport().set_input_as_handled()
		_sfx("menu_move")
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if not _held.is_empty():
			_held = {}
			_sfx("menu_back")
		else:
			close()


func close() -> void:
	_sfx("menu_close")
	finished.emit()
	queue_free()


func _team() -> Array:
	return story.get("party", [])


func _box() -> Array:
	return story.get_or_add("box", [])


func _id_at(side: String, i: int) -> String:
	var list := _team() if side == "team" else _box()
	return str(list[i]) if i >= 0 and i < list.size() else ""


func _pick(side: String, i: int) -> void:
	if _held.is_empty():
		if _id_at(side, i) == "":
			_sfx("error")
			return
		_held = {"side": side, "index": i}
		_sfx("menu_select")
		return
	var from_side := str(_held["side"])
	var from_id := _id_at(from_side, int(_held["index"]))
	_held = {}
	if from_side == side:
		if side == "team" and _id_at(side, i) != "":
			# reorder the team: swap two members
			var team := _team()
			var a := team.find(from_id)
			team[a] = team[i]
			team[i] = from_id
			_sfx("stone_swap")
		return
	var team_id := from_id if from_side == "team" else _id_at("team", i)
	var box_id := from_id if from_side == "box" else _id_at("box", i)
	if Story.box_swap(story, team_id, box_id):
		_sfx("stone_socket")
		if team_id != "" and box_id != "":
			_say("%s went to the box. %s joined the team." % [_name(team_id), _name(box_id)])
		elif team_id != "":
			_say("%s is resting in the box." % _name(team_id))
		else:
			_say("%s joined the team!" % _name(box_id))
	else:
		_sfx("error")
		_say("You need at least one partner with you." if box_id == "" else "Your team is full. Pick someone to swap.")


func _name(id: String) -> String:
	var content: ContentDB = main.get("content") if main != null else null
	return content.get_character(id).name if content != null and content.characters.has(id) else id


func _say(s: String) -> void:
	_toast = s
	_toast_t = 2.6


func _sfx(n: String) -> void:
	if main != null:
		main.call("sfx", n)


func _draw() -> void:
	var a := _in
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.03, 0.08, 0.6 * a))
	_panel(TEAM, "YOUR TEAM", "team", _team(), team_buttons, 0, a)
	_panel(BOX, "PC BOX", "box", _box(), box_buttons, _box_top, a)
	var hint := "Z: pick up   Z again: swap / move   Esc: %s" % ("put down" if not _held.is_empty() else "close")
	GauntletUI.text(self, Vector2(0, 352), hint, 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 640, a)
	if _toast_t > 0.0:
		var k := minf(1.0, _toast_t * 3.0) * a
		var tr := Rect2(100, 300, 440, 30)
		GauntletUI.plate(self, tr, k, 0.0, false)
		GauntletUI.text(self, tr.position + Vector2(0, 20), _toast, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, k)


func _panel(r: Rect2, title: String, side: String, list: Array, buttons: Array[Button], top: int, a: float) -> void:
	GauntletUI.plate(self, r, a, 0.2 + 0.1 * sin(_t * 2.0))
	GauntletUI.ribbon(self, Rect2(r.position.x + 60, r.position.y - 10, r.size.x - 120, 24), title, 14, a)
	var content: ContentDB = main.get("content") if main != null else null
	GauntletUI.text(self, r.position + Vector2(0, 30), "%d / 6" % list.size() if side == "team" else "%d resting" % list.size(), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, a)
	for i in buttons.size():
		var b := buttons[i]
		var idx := top + i
		var rr := Rect2(b.position, b.size)
		var held := not _held.is_empty() and str(_held["side"]) == side and int(_held["index"]) == idx
		var sel := b.has_focus()
		GauntletUI.card(self, rr, sel or held, a, _t)
		if held:
			draw_rect(rr.grow(2), Color(GauntletUI.GOLD_HI, 0.6 + 0.4 * sin(_t * 8.0)), false, 2.0)
		var id := str(list[idx]) if idx < list.size() else ""
		if id == "" or content == null or not content.characters.has(id):
			GauntletUI.text(self, rr.position + Vector2(0, 21), "- empty -", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, a)
			continue
		var d: CharacterDef = content.characters[id]
		GauntletUI.gem(self, rr.position + Vector2(18, rr.size.y * 0.5), 8.0, Stones.color(d.stone), 1.0 if sel else 0.0, _t, a)
		var col := GauntletUI.GOLD_INK if sel or held else GauntletUI.TEXT
		GauntletUI.text(self, rr.position + Vector2(34, 21), d.name, 13, col, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		GauntletUI.text(self, rr.position + Vector2(0, 21), "Lv %d" % Progression.level_of(story, id), 12, col, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 10, a)
