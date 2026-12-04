class_name SaveSlotsScreen
extends Control
## Story checkpoints only. Arena progress and game settings stay shared.
signal closed

const P := preload("res://scripts/ui/opening_palette.gd")
const PANEL := Rect2(16, 12, 608, 336)
const DETAILS := Rect2(382, 73, 225, 215)
const ROW_H := 30
const GAP := 33
const MOSS := Color("a3d3c5")
const MUTED := Color("aec0cd")

var main: Node
var mode := "load"
var slots: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _back: Button
var _selected := 0
var _preview: Texture2D
var _maps: Dictionary = {}
var _region := Rect2()
var _banner := ""
var _confirming := false
var _closing := false
var _born := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_born = Engine.get_process_frames()
	_rebuild()
	if not bool((main.get("settings") as Dictionary).get("reduced_motion", false)):
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func _rebuild(keep_id := -1) -> void:
	for old in _buttons:
		old.hide()
		remove_child(old)
		old.queue_free()
	_buttons.clear()
	if is_instance_valid(_back):
		_back.hide()
		remove_child(_back)
		_back.queue_free()
	slots.assign(main.call("list_story_slots"))
	var active: Array[Button] = []
	var preferred: Button
	var first_empty: Button
	for i in slots.size():
		var entry := slots[i]
		var b := Button.new()
		b.text = _title(entry)
		b.name = "Slot_%d" % int(entry["id"])
		b.position = _row(i).position
		b.size = _row(i).size
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.tooltip_text = "%s: %s" % [_title(entry), _summary(entry)]
		GoldDialog.ghost(b)
		b.disabled = (mode == "save" and int(entry["id"]) not in range(1, StorySlots.MANUAL_COUNT + 1)) or (mode == "load" and not _ready_slot(entry))
		if b.disabled:
			b.focus_mode = Control.FOCUS_NONE
		else:
			active.append(b)
			if keep_id == int(entry["id"]):
				preferred = b
			if mode == "save" and entry["status"] == "empty" and first_empty == null:
				first_empty = b
		b.mouse_entered.connect(func():
			if not _confirming and not _closing:
				if not b.disabled:
					b.grab_focus()
				else:
					_select(i))
		b.focus_entered.connect(_select.bind(i))
		b.pressed.connect(_use.bind(i))
		add_child(b)
		_buttons.append(b)
	_back = GoldDialog.gold_button("BACK", Rect2(489, 301, 118, 28))
	_back.name = "Back"
	_back.pressed.connect(_close)
	add_child(_back)
	active.append(_back)
	for i in active.size():
		var b := active[i]
		b.focus_neighbor_top = b.get_path_to(active[posmod(i - 1, active.size())])
		b.focus_neighbor_bottom = b.get_path_to(active[(i + 1) % active.size()])
		b.focus_neighbor_left = NodePath(".")
		b.focus_neighbor_right = b.get_path_to(_back)
	var focus := preferred if preferred != null else (first_empty if first_empty != null else active.front() as Button)
	focus.grab_focus()
	if focus == _back and not slots.is_empty():
		_select(0)
	queue_redraw()


func _row(index: int) -> Rect2:
	return Rect2(31, 73 + index * GAP, 334, ROW_H)


func _select(index: int) -> void:
	_selected = index
	_preview = null
	_region = Rect2()
	var entry := slots[index]
	if _ready_slot(entry):
		var s: Dictionary = entry["story"]
		var id := str(s.get("map", Story.TOWN))
		if not _maps.has(id):
			var map := TownMap.load_file("res://data/maps/%s.json" % id)
			var tex: Texture2D
			if map.errors.is_empty() and ResourceLoader.exists(map.ground_path):
				tex = load(map.ground_path) as Texture2D
			_maps[id] = {"tex": tex, "tile": map.tile}
		var preview: Dictionary = _maps[id]
		_preview = preview["tex"]
		if _preview != null:
			var dimensions := _preview.get_size()
			var width := minf(480.0, minf(dimensions.x, dimensions.y * 209.0 / 104.0))
			var size := Vector2(width, width * 104.0 / 209.0).floor()
			var pos: Array = s.get("pos", [])
			var centre := dimensions * 0.5
			if pos.size() == 2:
				centre = (Vector2(float(pos[0]), float(pos[1])) + Vector2(0.5, 0.5)) * int(preview["tile"])
			_region = Rect2((centre - size * 0.5).clamp(Vector2.ZERO, dimensions - size).floor(), size)
	queue_redraw()


func _ready_slot(entry: Dictionary) -> bool:
	return entry["status"] in ["ready", "recovered"]


func _title(entry: Dictionary) -> String:
	match int(entry["id"]):
		StorySlots.AUTO:
			return "Autosave"
		StorySlots.PREVIOUS:
			return "Previous Story"
		_:
			return "Manual Slot %02d" % int(entry["id"])


func _summary(entry: Dictionary) -> String:
	match str(entry["status"]):
		"empty":
			return "Empty"
		"damaged":
			return "Unreadable • no usable backup"
	var s: Dictionary = entry["story"]
	var area := str(entry.get("area", ""))
	var prefix := "Recovered • " if entry["status"] == "recovered" else ""
	return "%s%s  /  %s" % [prefix, str(s.get("name", Story.DEFAULT_NAME)), area]


func _use(index: int) -> void:
	if _closing or _confirming or Engine.get_process_frames() == _born:
		return
	var entry := slots[index]
	var id := int(entry["id"])
	if mode == "save":
		if entry["status"] == "empty":
			_save(id)
		else:
			var msg := "Replace this manual checkpoint? Your autosave and other slots stay unchanged."
			if entry["status"] == "damaged":
				msg = "Replace this unreadable manual slot with your current story?"
			_ask("OVERWRITE MANUAL SLOT?", msg, _save.bind(id), _buttons[index])
	elif _ready_slot(entry):
		if id == StorySlots.AUTO and not bool(main.call("is_story_in_field")):
			_load(id)
		else:
			var copy := "This becomes your active story. Manual slots stay unchanged."
			if main.call("has_active_story"):
				copy += " The current game moves to Previous Story."
			_ask("LOAD THIS CHECKPOINT?", copy, _load.bind(id), _buttons[index])


func _ask(title: String, message: String, proceed: Callable, origin: Button) -> void:
	_confirming = true
	var d := GoldDialog.new()
	d.name = "SlotConfirm"
	d.title = title
	d.box = Rect2(115, 103, 410, 154)
	d.add_child(GoldDialog.label(message, Rect2(138, 133, 364, 65), 14))
	var no := GoldDialog.gold_button("CANCEL", Rect2(174, 213, 118, 27))
	var yes := GoldDialog.gold_button("CONFIRM", Rect2(348, 213, 118, 27))
	no.name = "Cancel"
	yes.name = "Confirm"
	d.add_child(no)
	d.add_child(yes)
	no.focus_neighbor_right = no.get_path_to(yes)
	yes.focus_neighbor_left = yes.get_path_to(no)
	for button: Button in [no, yes]:
		button.focus_neighbor_top = NodePath(".")
		button.focus_neighbor_bottom = NodePath(".")
	var cancel := func():
		_confirming = false
		d.hide()
		d.queue_free()
		origin.grab_focus()
	no.pressed.connect(cancel)
	d.on_cancel = cancel
	yes.pressed.connect(func():
		cancel.call()
		proceed.call())
	add_child(d)
	main.call("sfx", "confirm_box")
	no.grab_focus()


func _save(id: int) -> void:
	var failure := str(main.call("write_story_slot", id))
	if not failure.is_empty():
		_banner = "Couldn't save. The existing checkpoint was kept."
		main.call("sfx", "error")
		queue_redraw()
		return
	_banner = "Saved to Manual Slot %02d." % id
	main.call("sfx", "save")
	main.call("jingle", "save_jingle")
	_rebuild(id)


func _load(id: int) -> void:
	var failure := str(main.call("load_story_slot", id))
	if not failure.is_empty():
		_banner = "Couldn't load. Your current story was kept."
		main.call("sfx", "error")
		queue_redraw()
		return
	_close()


func _unhandled_input(event: InputEvent) -> void:
	if _confirming or _closing or Engine.get_process_frames() == _born:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	hide()
	closed.emit()
	queue_free()


func _label(value: String, rect: Rect2, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, heavy := false) -> void:
	var font := P.BOLD if heavy else ThemeDB.fallback_font
	var text := TextLine.new()
	text.direction = TextServer.DIRECTION_AUTO
	text.add_string(value, font, size)
	text.width = rect.size.x
	text.alignment = align
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.draw(get_canvas_item(), rect.position, color)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.04, 0.08, 0.78))
	P.draw_plate(self, PANEL)
	draw_rect(Rect2(30, 25, 577, 35), Color("20364f"))
	draw_rect(Rect2(30, 58, 577, 2), Color("9a794d"))
	_label("SAVE GAME" if mode == "save" else "LOAD GAME", Rect2(42, 33, 218, 30), 19, P.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_label("HUMANMON  /  STORY CHECKPOINTS", Rect2(279, 37, 313, 24), 12, MOSS, HORIZONTAL_ALIGNMENT_RIGHT, true)
	for i in slots.size():
		var entry := slots[i]
		var r := _row(i)
		var selected := _selected == i
		draw_rect(r, Color("294452") if selected else Color("142638"))
		draw_rect(r, P.GOLD if selected else Color("385367"), false, 1.0)
		var accent := MOSS if entry["status"] == "ready" else (P.GOLD if entry["status"] == "recovered" else MUTED)
		draw_circle(r.position + Vector2(10, 15), 2.5, accent if entry["status"] != "empty" else Color("60758a"))
		_label(_title(entry), Rect2(r.position + Vector2(20, 7), Vector2(121, 18)), 12, P.GOLD if selected else P.TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
		_label(_summary(entry), Rect2(r.position + Vector2(143, 7), Vector2(183, 18)), 11, accent)
	_draw_detail()
	var low := _banner if not _banner.is_empty() else ("Manual slots never change as you play." if mode == "save" else "Autosave follows the active story.")
	_label(low, Rect2(31, 310, 447, 19), 12, MOSS if not _banner.is_empty() else MUTED)


func _draw_detail() -> void:
	draw_rect(DETAILS, Color("0e1f2e"))
	draw_rect(DETAILS, Color("496276"), false, 1.0)
	if slots.is_empty():
		return
	var entry := slots[_selected]
	var photo := Rect2(390, 81, 209, 104)
	draw_rect(photo, Color("182a3d"))
	if _preview != null and _region.has_area():
		draw_texture_rect_region(_preview, photo, _region)
		draw_rect(photo, Color("26393220"))
	else:
		_label("NO PREVIEW", Rect2(390, 124, 209, 20), 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
	draw_rect(photo, Color("72928b"), false, 1.0)
	_label(_title(entry), Rect2(392, 191, 202, 25), 14, P.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	if not _ready_slot(entry):
		_label("Ready for a new checkpoint." if entry["status"] == "empty" else "No usable copy was found.", Rect2(392, 225, 202, 20), 11, MUTED)
		_label("Choose a manual slot to save." if mode == "save" else "Choose a checkpoint to resume.", Rect2(392, 247, 202, 20), 11, MUTED)
		return
	var s: Dictionary = entry["story"]
	var badge := Rect2(396, 87, 59, 18)
	draw_rect(badge, Color("172735e8"))
	draw_rect(badge, MOSS, false, 1.0)
	_label("DAY %d" % int(s.get("day", 1)), Rect2(400, 89, 51, 13), 10, MOSS, HORIZONTAL_ALIGNMENT_CENTER, true)
	_label("%s  •  %s" % [s.get("name", ""), entry.get("area", "")], Rect2(392, 213, 204, 18), 11, P.TEXT)
	_label(str(entry.get("party_label", "")), Rect2(392, 232, 204, 18), 11, MOSS)
	var saved := int(entry.get("saved_at", 0))
	var date := "Save date unavailable"
	if saved > 0:
		var local := saved + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		date = Time.get_datetime_string_from_unix_time(local, true).left(16)
	_label("Saved " + date if saved > 0 else date, Rect2(392, 251, 204, 18), 10, MUTED)
	if entry["status"] == "recovered":
		_label("Loaded from its safety backup", Rect2(392, 270, 204, 16), 10, P.GOLD)
