class_name PcBoxScreen
extends Control
## The clinic storage terminal. Buttons own input and the shared kit paints their cards.

signal finished

const TEAM := Rect2(10, 42, 145, 289)
const BOX := Rect2(162, 42, 298, 289)
const DETAILS := Rect2(467, 42, 163, 289)
const THEME_NAMES := ["Meadow", "River", "Night sky", "Blossom", "Sand", "Stone", "Ink", "Gold"]
const THEME_COLORS := [
	Color("283e38"), Color("263d50"), Color("272947"), Color("463549"),
	Color("463c31"), Color("363b49"), Color("352941"), Color("494037"),
]
const SORT_NAMES := ["Level", "Name", "Stone"]
const ACTION_RECT := Rect2(231, 113, 178, 130)
const RENAME_RECT := Rect2(199, 125, 242, 102)

var main: Node
var story: Dictionary
var team_buttons: Array[Button] = []
var box_buttons: Array[Button] = []
var box_index := 0

var _pages: Array
var _names: Array
var _db: ContentDB
var _controls := Control.new()
var _modal := Control.new()
var _headers: Array[Button] = []
var _focus := Vector2i(-1, 0)
var _held := Vector2i(-2, -1)
var _origin: Button
var _summary: PauseMenu
var _name_input: LineEdit
var _action_buttons: Array[Button] = []
var _sort_index := -1
var _toast := ""
var _toast_t := 0.0
var _t := 0.0
var _closing := false
var _preview_id := ""
var _preview_atlas: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_NEAREST
	_db = main.get("content")
	_pages = Story.box_layout(story)
	_names = Story.box_names(story)
	_controls.mouse_filter = MOUSE_FILTER_IGNORE
	_modal.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_controls)
	add_child(_modal)
	for i in Story.MAX_PARTY:
		var b := _ghost(_team_rect(i), _pick.bind("team", i), _controls)
		b.focus_entered.connect(_select.bind(-1, i))
		team_buttons.append(b)
	for i in Story.BOX_SIZE:
		var b := _ghost(_box_rect(i), _pick.bind("box", i), _controls)
		b.focus_entered.connect(func(): _select(box_index, i))
		box_buttons.append(b)
	_headers.append(_ghost(Rect2(171, 48, 24, 25), _change_box.bind(-1), _controls))
	_headers.append(_ghost(Rect2(197, 48, 145, 25), _show_rename, _controls))
	_headers.append(_ghost(Rect2(344, 48, 24, 25), _change_box.bind(1), _controls))
	_headers.append(_ghost(Rect2(374, 48, 76, 25), _sort_box, _controls))
	for i in _headers.size():
		_headers[i].focus_entered.connect(func(): _sfx("menu_move"))
		_link(_headers[i], "left", _headers[posmod(i - 1, _headers.size())])
		_link(_headers[i], "right", _headers[(i + 1) % _headers.size()])
		_link(_headers[i], "bottom", box_buttons[mini(5, i * 2)])
	for i in team_buttons.size():
		_link(team_buttons[i], "top", team_buttons[maxi(0, i - 1)])
		_link(team_buttons[i], "bottom", team_buttons[mini(5, i + 1)])
		_link(team_buttons[i], "right", box_buttons[mini(4, i) * 6])
		_link(team_buttons[i], "left", team_buttons[i])
	for i in box_buttons.size():
		var column := i % 6
		_link(box_buttons[i], "left", team_buttons[i / 6] if column == 0 else box_buttons[i - 1])
		_link(box_buttons[i], "right", box_buttons[i] if column == 5 else box_buttons[i + 1])
		_link(box_buttons[i], "top", _headers[1] if i < 6 else box_buttons[i - 6])
		_link(box_buttons[i], "bottom", box_buttons[i] if i >= 24 else box_buttons[i + 6])
	var leave := GoldDialog.gold_button("Back (Esc)", Rect2(532, 8, 96, 27))
	leave.pressed.connect(_cancel)
	_controls.add_child(leave)
	_refresh_accessibility()
	team_buttons[0].grab_focus()
	GauntletUI.menu_enter(self, main)


func _ghost(rect: Rect2, action: Callable, parent: Control) -> Button:
	var button := GoldDialog.ghost(Button.new())
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _link(button: Button, side: String, target: Button) -> void:
	button.set("focus_neighbor_" + side, button.get_path_to(target))


func _process(delta: float) -> void:
	if not _reduced():
		_t += delta
	_toast_t = maxf(0.0, _toast_t - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _closing or is_instance_valid(_summary):
		return
	if is_instance_valid(_name_input):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_dismiss_modal()
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		_cancel()
		return
	if not _action_buttons.is_empty():
		return
	var direction := 0
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q or event.keycode == KEY_Q:
			direction = -1
		elif event.physical_keycode == KEY_E or event.keycode == KEY_E:
			direction = 1
		elif event.physical_keycode == KEY_S or event.keycode == KEY_S:
			get_viewport().set_input_as_handled()
			_sort_box()
			return
	if _headers[1].has_focus() and direction == 0:
		if event.is_action_pressed("ui_left", true):
			direction = -1
		elif event.is_action_pressed("ui_right", true):
			direction = 1
	if direction != 0:
		get_viewport().set_input_as_handled()
		_change_box(direction)


func _cancel() -> void:
	if not _action_buttons.is_empty():
		_dismiss_modal()
	elif _holding():
		_held = Vector2i(-2, -1)
		_sfx("menu_back")
	else:
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	_sfx("menu_close")
	GauntletUI.menu_exit(self, main)
	finished.emit()


func _holding() -> bool:
	return _held.x >= -1


func _select(page: int, slot: int) -> void:
	var pos := Vector2i(page, slot)
	if pos != _focus:
		_focus = pos
		_sfx("menu_move")


func _team() -> Array:
	return story.get("party", [])


func _id_at(pos: Vector2i) -> String:
	if pos.x == -1:
		return str(_team()[pos.y]) if pos.y < _team().size() else ""
	return str(_pages[pos.x][pos.y])


func _pick(side: String, i: int) -> void:
	var page := -1 if side == "team" else box_index
	var pos := Vector2i(page, i)
	_select(page, i)
	if not _holding():
		if _id_at(pos).is_empty():
			_sfx("error")
		else:
			_show_actions(pos)
		return
	if pos == _held:
		_cancel()
		return
	var id := _id_at(_held)
	if not Story.box_move(story, _held, pos):
		_sfx("error")
		_say("Keep at least one hero on your team." if _team().size() == 1 else "Choose an occupied team slot to swap.")
		return
	_held = Vector2i(-2, -1)
	_pages = story["box_slots"]
	_refresh_accessibility()
	_sfx("menu_select")
	var destination := "the team" if pos.x == -1 else str(_names[pos.x])
	main.call("toast", "%s moved to %s" % [_db.get_character(id).name, destination])


func _show_actions(pos: Vector2i) -> void:
	_origin = team_buttons[pos.y] if pos.x == -1 else box_buttons[pos.y]
	_controls.hide()
	var callbacks := [
		_begin_carry.bind(pos),
		func(): _show_summary(_id_at(pos)),
		_dismiss_modal,
	]
	for i in callbacks.size():
		var b := GoldDialog.gold_button(["Move", "Summary", "Cancel"][i], Rect2(243, 145 + 28 * i, 154, 25))
		b.pressed.connect(callbacks[i])
		_modal.add_child(b)
		_action_buttons.append(b)
	_action_buttons[0].grab_focus()
	_sfx("menu_select")


func _begin_carry(pos: Vector2i) -> void:
	_held = pos
	_dismiss_modal(false)
	_sfx("menu_select")


func _dismiss_modal(sound := true) -> void:
	for child in _modal.get_children():
		_modal.remove_child(child)
		child.queue_free()
	_action_buttons.clear()
	_name_input = null
	_controls.show()
	if is_instance_valid(_origin):
		_origin.grab_focus()
	if sound:
		_sfx("menu_back")


func _show_summary(id: String) -> void:
	_dismiss_modal(false)
	_controls.hide()
	_summary = PauseMenu.new()
	_summary.main = main
	_summary.story = story
	_summary.summary_override = [id]
	_summary.page = "summary"
	add_child(_summary)
	_summary.finished.connect(func(_reason: String):
		_summary = null
		_controls.show()
		_origin.grab_focus())


func _show_rename() -> void:
	_origin = _headers[1]
	_controls.hide()
	_name_input = LineEdit.new()
	_name_input.position = RENAME_RECT.position + Vector2(16, 37)
	_name_input.size = Vector2(RENAME_RECT.size.x - 32, 31)
	_name_input.max_length = Story.BOX_NAME_LIMIT
	_name_input.text = str(_names[box_index])
	_name_input.placeholder_text = "Box name"
	_name_input.text_submitted.connect(_rename_box)
	_modal.add_child(_name_input)
	_name_input.grab_focus()
	_name_input.select_all()


func _rename_box(label: String) -> void:
	_names[box_index] = Story.box_name(label, box_index)
	story["box_names"] = _names
	_refresh_accessibility()
	_dismiss_modal(false)
	_sfx("menu_select")
	_say("Box renamed.")


func _change_box(direction: int) -> void:
	box_index = posmod(box_index + direction, Story.BOX_COUNT)
	if _focus.x >= 0:
		_focus.x = box_index
	_refresh_accessibility()
	_sfx("menu_move")


func _sort_box() -> void:
	if _holding():
		_sfx("error")
		_say("Put the hero down before sorting.")
		return
	_sort_index = (_sort_index + 1) % SORT_NAMES.size()
	var ids: Array = _pages[box_index].filter(func(id: String) -> bool: return not id.is_empty())
	ids.sort_custom(_sort_before)
	for i in Story.BOX_SIZE:
		_pages[box_index][i] = ids[i] if i < ids.size() else ""
	Story.sync_box(story, _pages)
	_refresh_accessibility()
	_sfx("menu_select")
	_say("Sorted by %s." % SORT_NAMES[_sort_index].to_lower())


func _sort_before(a: String, b: String) -> bool:
	var first := _db.get_character(a)
	var second := _db.get_character(b)
	if _sort_index == 0:
		var lv := Progression.level_of(story, a)
		var other := Progression.level_of(story, b)
		if lv != other:
			return lv > other
	if _sort_index == 2 and first.stone != second.stone:
		return Story.ALL_STONES.find(first.stone) < Story.ALL_STONES.find(second.stone)
	return first.name.nocasecmp_to(second.name) < 0


func _refresh_accessibility() -> void:
	for i in team_buttons.size():
		_set_slot_caption(team_buttons[i], Vector2i(-1, i))
	for i in box_buttons.size():
		_set_slot_caption(box_buttons[i], Vector2i(box_index, i))
	_headers[0].accessibility_name = "Previous box"
	_headers[1].accessibility_name = "Rename box " + str(_names[box_index])
	_headers[2].accessibility_name = "Next box"
	_headers[3].accessibility_name = "Sort current box"


func _set_slot_caption(button: Button, pos: Vector2i) -> void:
	var id := _id_at(pos)
	button.accessibility_name = "%s slot %d, %s" % ["Team" if pos.x == -1 else str(_names[pos.x]), pos.y + 1,
		"empty" if id.is_empty() else _db.get_character(id).name]


func _say(note: String) -> void:
	_toast = note
	_toast_t = 2.0


func _sfx(sound: String) -> void:
	main.call("sfx", sound)


func _reduced() -> bool:
	return bool(main.get("settings").get("reduced_motion", false))


func _team_rect(i: int) -> Rect2:
	return Rect2(18, 71 + i * 41, 129, 38)


func _box_rect(i: int) -> Rect2:
	return Rect2(172 + (i % 6) * 46, 94 + (i / 6) * 43, 43, 40)


func _hp(id: String) -> Vector2i:
	var max_hp := Progression.hp_at(_db.get_character(id).hp, Progression.level_of(story, id))
	return Vector2i(int(story.get("hp", {}).get(id, max_hp)), max_hp)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("121626"))
	GauntletUI.ribbon(self, Rect2(12, 7, 184, 27), "PC STORAGE")
	for panel in [TEAM, BOX, DETAILS]:
		GauntletUI.plate(self, panel, 1.0, 0.0, false)
	GauntletUI.text(self, Vector2(19, 62), "YOUR TEAM", 13, GauntletUI.GOLD_HI)
	GauntletUI.text(self, Vector2(19, 62), "%d / 6" % _team().size(), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 125)
	_draw_team()
	_draw_box()
	_draw_details(_id_at(_focus))
	if _controls.visible:
		_draw_hand()
	if _toast_t > 0.0:
		GauntletUI.text(self, Vector2(203, 25), _toast, 12, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, 313)
	var help := "%s  Actions     Q/E  Boxes     S  Sort     Esc  Back" % KeyBindings.hint("ui_accept")
	if _holding():
		help = "%s  Put down or swap     Q/E  Boxes     Esc  Put back" % KeyBindings.hint("ui_accept")
	GauntletUI.text(self, Vector2(15, 350), help, 11, GauntletUI.TEXT_DIM)
	if not _action_buttons.is_empty():
		draw_rect(Rect2(0, 0, 640, 360), Color("0b0b1480"))
		GauntletUI.plate(self, ACTION_RECT)
		GauntletUI.text(self, Vector2(ACTION_RECT.position.x + 14, ACTION_RECT.position.y + 23), "HERO ACTIONS", 13, GauntletUI.GOLD_HI)
	elif is_instance_valid(_name_input):
		draw_rect(Rect2(0, 0, 640, 360), Color("0b0b1480"))
		GauntletUI.plate(self, RENAME_RECT)
		GauntletUI.text(self, RENAME_RECT.position + Vector2(16, 24), "RENAME BOX", 14, GauntletUI.GOLD_HI)
		GauntletUI.text(self, RENAME_RECT.position + Vector2(16, 86), "Enter  Save      Esc  Cancel", 11, GauntletUI.TEXT_DIM)


func _draw_team() -> void:
	for i in team_buttons.size():
		var r := _team_rect(i)
		var pos := Vector2i(-1, i)
		var id := _id_at(pos)
		var selected := team_buttons[i].has_focus()
		GauntletUI.card(self, r, selected, 1.0, _t, false)
		if id.is_empty():
			GauntletUI.text(self, r.position + Vector2(13, 23), "Empty slot", 11, GauntletUI.TEXT_DIM)
			continue
		if pos != _held:
			HeroIcon.draw(self, r.position + Vector2(1, -1), id, selected and int(_t * 3.0) % 2 == 1)
		var hero := _db.get_character(id)
		var hp := _hp(id)
		var caption := _fit_name(hero.name, 85, 10)
		GauntletUI.text(self, r.position + Vector2(40, 13), caption, 10, GauntletUI.choice_text(selected))
		GauntletUI.text(self, r.position + Vector2(40, 25), "Lv %d" % Progression.level_of(story, id), 10, GauntletUI.TEXT_DIM)
		GauntletUI.bar(self, Rect2(r.position + Vector2(40, 30), Vector2(82, 3)), float(hp.x) / hp.y)


func _fit_name(value: String, width: float, size: int) -> String:
	var font := GauntletUI.font()
	if font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return value
	var short := value
	while font.get_string_size(short + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		short = short.left(-1)
	return short + "…"


func _draw_box() -> void:
	var theme: Color = THEME_COLORS[box_index]
	var backdrop := Rect2(170, 89, 282, 219)
	draw_rect(backdrop, theme)
	# Each box has its own simple layered pixel landscape, visible through the slots.
	for band in 6:
		var x := backdrop.position.x + band * 47
		var y := 112.0 + posmod(band * 23 + box_index * 19, 56)
		var ridge := PackedVector2Array([Vector2(x, y), Vector2(x + 28, y + 25), Vector2(x + 47, y + 6),
			Vector2(x + 47, backdrop.end.y), Vector2(x, backdrop.end.y)])
		draw_colored_polygon(ridge, theme.lightened(0.07))
	for i in 25:
		var x := 177 + posmod(i * 37 + box_index * 9, 266)
		var y := 98 + posmod(i * 53, 199)
		_draw_wallpaper_mark(Vector2(x, y), theme.lightened(0.19))
	for i in _headers.size():
		var b := _headers[i]
		var r := Rect2(b.position, b.size)
		GauntletUI.card(self, r, b.has_focus(), 1.0, _t)
		GauntletUI.text(self, r.position + Vector2(0, 17), ["<", _names[box_index], ">", "Sort (S)"][i],
			12, GauntletUI.choice_text(b.has_focus()), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for i in box_buttons.size():
		var r := _box_rect(i)
		var pos := Vector2i(box_index, i)
		var id := _id_at(pos)
		draw_rect(r, Color("0b101b65"))
		draw_rect(r, Color("7582a23b"), false)
		if box_buttons[i].has_focus():
			GauntletUI.selection(self, r, 1.0, _t, false)
		if not id.is_empty() and pos != _held:
			HeroIcon.draw(self, r.position + Vector2(2, 0), id, box_buttons[i].has_focus() and int(_t * 3.0) % 2 == 1)
	var occupied: int = _pages[box_index].count("")
	GauntletUI.text(self, Vector2(173, 323), "%d / %d  •  %s" % [box_index + 1, Story.BOX_COUNT, THEME_NAMES[box_index]], 10, GauntletUI.TEXT_DIM)
	GauntletUI.text(self, Vector2(173, 323), "%d / 30 stored" % (Story.BOX_SIZE - occupied), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 276)


func _draw_wallpaper_mark(p: Vector2, c: Color) -> void:
	match box_index:
		0:
			draw_line(p, p + Vector2(2, -4), c)
			draw_line(p, p + Vector2(-2, -3), c)
		1, 4:
			draw_rect(Rect2(p, Vector2(11, 1)), c)
		2, 7:
			draw_rect(Rect2(p - Vector2(1, 0), Vector2(3, 1)), c)
			draw_rect(Rect2(p - Vector2(0, 1), Vector2(1, 3)), c)
		3, 6:
			draw_circle(p, 2, c)
		5:
			draw_rect(Rect2(p, Vector2(6, 3)), c, false)


## The four moves the hero knows (SPECIAL MOVES marked), and with an empty slot, the level its next move comes at.
func _move_lines(hero: CharacterDef, level: int) -> Array[String]:
	var lines: Array[String] = []
	var rec: Variant = (story.get("humanmons", {}) as Dictionary).get(hero.id, {})
	var known := Progression.resolve_moveset(hero, _db, level, (rec as Dictionary).get("moves") if rec is Dictionary else null)
	for mid in known:
		lines.append(("SP " if Progression.is_special_move(hero, _db, mid) else "") + _db.get_move(mid).name)
	if known.size() < Progression.MOVE_SLOTS:
		for r in Progression.learned_at(hero, _db, Progression.MAX_LEVEL):
			if int(r["level"]) > level:
				lines.append("Opens at Lv %d" % int(r["level"]))
				break
	return lines


func _draw_details(id: String) -> void:
	GauntletUI.text(self, Vector2(477, 63), "DETAILS", 13, GauntletUI.GOLD_HI)
	if id.is_empty():
		GauntletUI.text(self, Vector2(477, 98), "Empty slot", 13, GauntletUI.TEXT_DIM)
		return
	var hero := _db.get_character(id)
	var level := Progression.level_of(story, id)
	var hp := _hp(id)
	var stats := Progression.stats_at(hero, level)
	draw_rect(Rect2(477, 70, 143, 105), Color("191e34"))
	if _preview_id != id:
		_preview_id = id
		_preview_atlas = load(hero.sheet) as Texture2D if ResourceLoader.exists(hero.sheet) else null
	if _preview_atlas != null:
		var edge := _preview_atlas.get_width() / FighterSprite.COLS
		# Native atlas pixels stay whole in the preview.
		var region := Rect2(0, 0, edge, edge)
		var pose := Rect2(Vector2(548.0 - edge * 0.5, 176 - edge).round(), region.size)
		draw_texture_rect_region(_preview_atlas, pose, region)
	else:
		HeroIcon.draw(self, Vector2(528, 104), id)
	GauntletUI.text(self, Vector2(477, 188), _fit_name(hero.name, 143, 13), 13, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, 143)
	GauntletUI.text(self, Vector2(477, 207), "Lv %d" % level, 11, GauntletUI.TEXT)
	GauntletUI.gem(self, Vector2(530, 202), 5, Stones.color(hero.stone))
	GauntletUI.text(self, Vector2(539, 207), Stones.display_name(hero.stone), 11, GauntletUI.TEXT)
	GauntletUI.text(self, Vector2(477, 222), "HP  %d / %d" % [hp.x, hp.y], 10, GauntletUI.TEXT)
	GauntletUI.bar(self, Rect2(477, 226, 143, 5), float(hp.x) / hp.y)
	GauntletUI.text(self, Vector2(477, 247), "ATK %d   DEF %d   SPD %d" % [stats["ATK"], stats["DEF"], stats["SPD"]], 10, GauntletUI.TEXT)
	var lines := _move_lines(hero, level)
	var step := 17 if lines.size() <= 4 else 15   # six moves use slimmer rows
	for i in lines.size():
		var r := Rect2(476, 253 + i * step, 144, step - 2)
		draw_rect(r, Color("333850"))
		GauntletUI.text(self, r.position + Vector2(6, step - 6), lines[i], 10,
			GauntletUI.TEXT if level >= hero.move_level(i) else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, 132)


func _draw_hand() -> void:
	var b := get_viewport().gui_get_focus_owner() as Button
	if b == null or b not in team_buttons and b not in box_buttons:
		return
	var r := Rect2(b.position, b.size)
	var base := (r.position + Vector2(4 if b in team_buttons else 15, -9 + int(_t * 4.0) % 2)).round()
	if _holding():
		HeroIcon.draw(self, r.position + Vector2(2, -4), _id_at(_held))
	var tip := 12 if not _holding() else 8
	var hand := PackedVector2Array([base + Vector2(2, 0), base + Vector2(9, 0), base + Vector2(9, 3),
		base + Vector2(11, 3), base + Vector2(11, 7), base + Vector2(7, 8), base + Vector2(6, tip),
		base + Vector2(3, tip), base + Vector2(3, 8), base + Vector2(0, 6), base + Vector2(0, 3)])

	draw_colored_polygon(hand, Color("fff0bf"))
	hand.append(hand[0])
	draw_polyline(hand, GauntletUI.GOLD_INK, 1)
