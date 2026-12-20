class_name MoveReminderScreen
extends Control
## The Move Reminder at a Center counter (640x360, gold look), like Pokemon's: a hero carries 4 moves
## (Progression.MOVE_SLOTS), and any move it has learned and forgotten (or never made room for) can come back.
## Three steps: pick a hero from the team, pick a move it can remember, pick which of its 4 moves to forget for it.
## Free of charge. The moves live in the story save (Progression.teach_move); a forgotten move's spent uses go with it.
## Real Buttons (made invisible with GoldDialog.ghost) handle keys, mouse and the tests; _draw paints everything.

signal finished

const LIST := Rect2(18, 64, 300, 266)
const INFO := Rect2(330, 64, 292, 266)
const ROW_Y := 104.0
const ROW_H := 32.0
const MAX_ROWS := 6

var main: Node
var story: Dictionary

var step := "hero"           # "hero" -> "move" -> "slot"
var hero := ""
var learn := ""              # the move being remembered
var rows: Array[Button] = []
var _items: Array = []        # what the rows stand for (hero ids, move ids)
var _sel := 0
var _first := 0
var _note := ""
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GauntletUI.menu_enter(self, main)
	for i in MAX_ROWS:
		var r := GoldDialog.ghost(Button.new())
		r.name = "Row%d" % i
		r.position = Vector2(LIST.position.x + 10, ROW_Y + i * ROW_H)
		r.size = Vector2(LIST.size.x - 20, ROW_H - 3)
		var k := i
		r.pressed.connect(func(): _pick(_first + k))
		r.focus_entered.connect(func(): _focus_row(_first + k))
		add_child(r)
		r.focus_neighbor_left = r.get_path()
		r.focus_neighbor_right = r.get_path()
		rows.append(r)
	_show_heroes()


func _content() -> ContentDB:
	return main.get("content")


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## The heroes in your team, then (step "move") what the chosen one can remember, then (step "slot") its four moves.
func _show_heroes(focus_id := "") -> void:
	step = "hero"
	learn = ""
	_items = (story.get("party", []) as Array).duplicate()
	_set_rows(maxi(0, _items.find(focus_id)))


func _show_moves() -> void:
	step = "move"
	_items = Progression.forgotten_moves(story, _content(), hero)
	_set_rows(0)


func _show_slots() -> void:
	step = "slot"
	_items = Progression.moveset_of(story, _content(), hero)
	_set_rows(0)


func _set_rows(select: int) -> void:
	_sel = clampi(select, 0, maxi(0, _items.size() - 1))
	_first = clampi(_sel - MAX_ROWS + 1, 0, maxi(0, _items.size() - MAX_ROWS))
	_sync_rows()
	if _items.is_empty():
		get_viewport().gui_release_focus()
	else:
		rows[_sel - _first].grab_focus()


func _sync_rows() -> void:
	for i in MAX_ROWS:
		var r: Button = rows[i]
		var has := _first + i < _items.size()
		r.visible = has
		r.disabled = not has
		r.focus_mode = Control.FOCUS_ALL if has else Control.FOCUS_NONE
		r.text = _row_label(_first + i) if has else ""
		r.focus_neighbor_top = r.get_path() if i == 0 else r.get_path_to(rows[i - 1])
		r.focus_neighbor_bottom = r.get_path() if i == MAX_ROWS - 1 or _first + i + 1 >= _items.size() else r.get_path_to(rows[i + 1])


func _row_label(i: int) -> String:
	if step == "hero":
		return _content().get_character(str(_items[i])).name
	return _content().get_move(str(_items[i])).name


func _focus_row(i: int) -> void:
	_sel = i


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
		return
	var d := 0
	if event.is_action_pressed("ui_down", true):
		d = 1
	elif event.is_action_pressed("ui_up", true):
		d = -1
	if d != 0 and not _items.is_empty():
		var to := clampi(_sel + d, 0, _items.size() - 1)
		if to < _first or to >= _first + MAX_ROWS:
			get_viewport().set_input_as_handled()
			_first = clampi(to - (MAX_ROWS - 1 if d > 0 else 0), 0, maxi(0, _items.size() - MAX_ROWS))
			_sel = to
			_sync_rows()
			rows[_sel - _first].grab_focus()


## Z on a row: choose the hero, the move to remember, or the move to forget for it.
func _pick(i: int) -> void:
	if i < 0 or i >= _items.size():
		return
	_note = ""
	var content := _content()
	match step:
		"hero":
			hero = str(_items[i])
			if Progression.forgotten_moves(story, content, hero).is_empty():
				_sfx("error")
				_note = "%s has no other move to remember yet." % content.get_character(hero).name
				return
			_sfx("menu_select")
			_show_moves()
		"move":
			learn = str(_items[i])
			_sfx("menu_select")
			if Progression.moveset_of(story, content, hero).size() < Progression.MOVE_SLOTS:
				_teach("")
			else:
				_show_slots()
		"slot":
			_teach(str(_items[i]))


func _teach(forget: String) -> void:
	var content := _content()
	var err := Progression.teach_move(story, content, hero, learn, forget)
	if err != "":
		_sfx("error")
		_note = err
		return
	if forget != "":
		Story.forget_pp(story, hero, forget)
	var d := content.get_character(hero)
	var m := content.get_move(learn)
	_note = ("%s forgot %s and remembered %s!" % [d.name, content.get_move(forget).name, m.name]) if forget != "" else "%s remembered %s!" % [d.name, m.name]
	if main != null and not bool(main.call("jingle", "move_jingle")):
		_sfx("level_up")
	_show_heroes(hero)


## Esc / X: one step back; from the team list, leave the counter.
func back() -> void:
	match step:
		"slot":
			_sfx("menu_back")
			_show_moves()
		"move":
			_sfx("menu_back")
			_show_heroes(hero)
		_:
			close()


func close() -> void:
	_sfx("menu_back")
	GauntletUI.menu_exit(self, main)
	finished.emit()


func _sfx(n: String) -> void:
	if main != null:
		main.call("sfx", n)


# ================================================================== drawing

func _draw() -> void:
	var content := _content()
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.04, 0.08, 0.95))
	GauntletUI.ribbon(self, Rect2(220, 16, 200, 26), "MOVE REMINDER", 15)
	GauntletUI.plate(self, LIST)
	GauntletUI.plate(self, INFO)
	var heading: String = {"hero": "Whose moves?", "move": "Remember which move?", "slot": "Forget which move for it?"}[step]
	GauntletUI.text(self, LIST.position + Vector2(16, 26), heading, 14, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, LIST.size.x - 32)
	if _items.is_empty():
		GauntletUI.text(self, LIST.position + Vector2(16, 62), "No one is in your team." if step == "hero" else "Nothing to remember.", 13, GauntletUI.TEXT_DIM)
	for i in mini(MAX_ROWS, _items.size() - _first):
		var idx := _first + i
		var r := Rect2(rows[i].position, rows[i].size)
		var on := idx == _sel and rows[i].has_focus()
		GauntletUI.card(self, r, on, 1.0, _t)
		if step == "hero":
			var d := content.get_character(str(_items[idx]))
			GauntletUI.gem(self, r.position + Vector2(16, r.size.y * 0.5), 6.0, Stones.color(d.stone), 0.8 if on else 0.0, _t)
			GauntletUI.text(self, r.position + Vector2(30, 20), d.name, 13, GauntletUI.choice_text(on), HORIZONTAL_ALIGNMENT_LEFT, 170)
			var n := Progression.forgotten_moves(story, content, d.id).size()
			GauntletUI.text(self, r.position + Vector2(0, 20), ("%d to remember" % n) if n > 0 else "-", 11, GauntletUI.GOLD if n > 0 else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10)
		else:
			var m := content.get_move(str(_items[idx]))
			GauntletUI.gem(self, r.position + Vector2(16, r.size.y * 0.5), 6.0, Stones.color(m.stone), 0.8 if on else 0.0, _t)
			GauntletUI.text(self, r.position + Vector2(30, 20), m.name, 13, GauntletUI.choice_text(on), HORIZONTAL_ALIGNMENT_LEFT, 170)
			var sp := Progression.is_special_move(content.get_character(hero), content, m.id)
			GauntletUI.text(self, r.position + Vector2(0, 20), "SPECIAL" if sp else "%d PP" % m.pp, 11, GauntletUI.GOLD if sp else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10)
	_draw_info(content)
	var help := ("%s: choose     Esc: back" if step != "hero" else "%s: choose a hero     Esc: leave") % KeyBindings.hint("ui_accept")
	GauntletUI.text(self, Vector2(0, 352), help, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 640)
	if _note != "":
		GauntletUI.card(self, Rect2(120, 300, 400, 30), true, 1.0, _t)
		GauntletUI.text(self, Vector2(120, 320), _note, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 400)


## The right panel: the hero's four moves, with the move being remembered (or the one under the cursor) explained.
func _draw_info(content: ContentDB) -> void:
	var id := hero if step != "hero" else (str(_items[_sel]) if _sel < _items.size() else "")
	if id == "":
		return
	var d := content.get_character(id)
	GauntletUI.text(self, INFO.position + Vector2(16, 26), d.name, 15, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, 180)
	GauntletUI.text(self, INFO.position + Vector2(0, 26), "Lv %d" % Progression.level_of(story, id), 13, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, INFO.size.x - 16)
	GauntletUI.text(self, INFO.position + Vector2(16, 50), "MOVES (%d)" % Progression.MOVE_SLOTS, 11, GauntletUI.GOLD)
	var known := Progression.moveset_of(story, content, id)
	for i in Progression.MOVE_SLOTS:
		var r := Rect2(INFO.position.x + 12 + (i % 2) * 136, INFO.position.y + 58 + (i / 2) * 30, 130, 26)
		GauntletUI.card(self, r, step == "slot" and i < known.size() and i == _sel, 1.0, _t)
		if i < known.size():
			var m := content.get_move(known[i])
			GauntletUI.gem(self, r.position + Vector2(11, 13), 4.0, Stones.color(m.stone))
			GauntletUI.text(self, r.position + Vector2(20, 17), m.name, 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24)
		else:
			GauntletUI.text(self, r.position + Vector2(0, 17), "-", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var about := ""
	if step == "move" and _sel < _items.size():
		about = str(_items[_sel])
	elif step == "slot":
		about = learn
	if about == "":
		var n := Progression.forgotten_moves(story, content, id).size()
		var line := ("%s can remember %d move%s here." % [d.name, n, "" if n == 1 else "s"]) if n > 0 else "%s knows every move it has learned." % d.name
		draw_multiline_string(GauntletUI.font(), INFO.position + Vector2(16, 140), line, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 32, 12, -1, GauntletUI.TEXT)
		return
	var mv := content.get_move(about)
	var sp := Progression.is_special_move(d, content, about)
	GauntletUI.text(self, INFO.position + Vector2(16, 140), ("Remember: " if step == "slot" else "") + mv.full_name, 13, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 32)
	var stats := "%s  ·  %s  ·  %d PP" % [Stones.display_name(mv.stone), ("Heal %d%%" % mv.heal) if mv.heal > 0 else "Power %d" % mv.power, mv.pp]
	if sp:
		stats += "  ·  SPECIAL"
	GauntletUI.text(self, INFO.position + Vector2(16, 160), stats, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 32)
	draw_multiline_string(GauntletUI.font(), INFO.position + Vector2(16, 180), mv.description, HORIZONTAL_ALIGNMENT_LEFT, INFO.size.x - 32, 11, -1, GauntletUI.TEXT)
