extends Control
## Field journal for the Story roster. Does not read or mutate Arena progression.

signal closed
const FIELD_PATH := "res://data/story/wild_humanmons.json"
const ROWS := 9
const LIST := Rect2(14, 54, 238, 278)
const ENTRY := Rect2(264, 54, 362, 278)
const BACK := Rect2(541, 12, 85, 28)
const FORM := Rect2(494, 66, 119, 22)
const FILTERS := ["All", "Seen", "Linked"]
var main: Node
var story: Dictionary
var _db: ContentDB
var _catalog: Array[String] = []
var _source_names: Dictionary = {}
var _visible: Array[String] = []
var _filter := 0
var _selected := 0
var _scroll := 0
var _form := false
var _sprite: FighterSprite
var _born := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_born = Engine.get_process_frames()
	_db = main.get("content")
	var field: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIELD_PATH))
	for id in Story.STARTERS:
		_add_entry(id, "Hale Lab (starter)")
	# Heroes who join by trust rather than in the grass (docs/CHAPTER1_SIX_STONES.md)
	_add_entry("spider_man", "Kogane Shrine (trust test)")
	_add_entry("kratos", "Route 1 Pedestals")
	if field is Dictionary:
		for area in field.get("areas", {}).values():
			for candidate in area.get("pool", []):
				_add_entry(str(candidate.get("id", "")), str(area.get("name", "Wild")))
	_refresh()


func _add_entry(id: String, where: String) -> void:
	var spec := _db.get_character(id)
	if spec == null or spec.kind != "humanmon":
		return
	if not _catalog.has(id):
		_catalog.append(id)
	var spots: Array = _source_names.get_or_add(id, [])
	if not spots.has(where):
		spots.append(where)


func observed(id: String) -> int:
	# Read legacy Story ownership as evidence. New sightings are stored per species.
	if (story.get("party", []) as Array).has(id) or (story.get("caught", []) as Array).has(id) or (story.get("humanmons", {}) as Dictionary).has(id):
		return 2
	return 1 if (story.get("field_seen", []) as Array).has(id) else 0


func _refresh() -> void:
	_visible.clear()
	for id in _catalog:
		if observed(id) >= _filter:
			_visible.append(id)
	_selected = clampi(_selected, 0, maxi(0, _visible.size() - 1))
	_scroll = clampi(_scroll, 0, maxi(0, _visible.size() - ROWS))
	_sync_sprite()
	queue_redraw()


func _current() -> String:
	return _visible[_selected] if not _visible.is_empty() else ""


func _select(i: int) -> void:
	if i == _selected or i < 0 or i >= _visible.size():
		return
	_selected = i
	_scroll = clampi(_scroll, maxi(0, i - ROWS + 1), i)
	_form = false
	main.call("sfx", "menu_move")
	_sync_sprite()
	queue_redraw()


func _set_filter(i: int) -> void:
	if i == _filter:
		return
	_filter = i
	_selected = 0
	_scroll = 0
	_form = false
	main.call("sfx", "pocket_switch")
	_refresh()


func _has_form() -> bool:
	var id := _current()
	if id == "" or observed(id) != 2:
		return false
	var d := _db.get_character(id)
	return d.sheet_transform != "" and d.transform_name != ""


func _toggle_form() -> void:
	if not _has_form():
		return
	_form = not _form
	main.call("sfx", "menu_select")
	_sync_sprite()
	queue_redraw()


func _sync_sprite() -> void:
	if is_instance_valid(_sprite):
		_sprite.hide()
		_sprite.queue_free()
		_sprite = null
	var id := _current()
	if id == "" or observed(id) == 0:
		return
	var spec := _db.get_character(id)
	var art := spec.sheet_transform if _form else spec.sheet
	if not ResourceLoader.exists(art):
		return
	_sprite = FighterSprite.new()
	_sprite.set_sheet(load(art))
	_sprite.size = Vector2(112, 112)
	_sprite.position = Vector2(279, 68)
	_sprite.still_idle = bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sprite)
	_sprite.play("idle")


func _filter_at(i: int) -> Rect2:
	return Rect2(25 + i * 74, 64, 70, 22)


func _row(i: int) -> Rect2:
	return Rect2(25, 94 + 23 * i, 215, 21)


func _exit() -> void:
	main.call("sfx", "menu_back")
	hide()
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not visible or _born == Engine.get_process_frames():
		return
	if event is InputEventMouseButton and event.pressed:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		get_viewport().set_input_as_handled()
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				_exit()
			MOUSE_BUTTON_WHEEL_UP:
				_select(_selected - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_select(_selected + 1)
			MOUSE_BUTTON_LEFT:
				if BACK.has_point(p):
					_exit()
					return
				if FORM.has_point(p):
					_toggle_form()
					return
				for i in FILTERS.size():
					if _filter_at(i).has_point(p):
						_set_filter(i)
						return
				for i in mini(ROWS, _visible.size() - _scroll):
					if _row(i).has_point(p):
						_select(i + _scroll)
						return
		return
	if event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		_exit()
	elif event.is_action_pressed("ui_left", true):
		_set_filter(posmod(_filter - 1, FILTERS.size()))
	elif event.is_action_pressed("ui_right", true):
		_set_filter(posmod(_filter + 1, FILTERS.size()))
	elif event.is_action_pressed("ui_up", true):
		_select(_selected - 1)
	elif event.is_action_pressed("ui_down", true):
		_select(_selected + 1)
	elif event.is_action_pressed("ui_accept"):
		_toggle_form()


func _caption(at: Vector2, words: String, size: int, tint := GauntletUI.TEXT) -> void:
	GauntletUI.text(self, at, words, size, tint)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("111524"))
	GauntletUI.ribbon(self, Rect2(14, 12, 238, 28), "HUMANDEX  /  FIELD FILE", 14)
	GauntletUI.card(self, BACK, false, 1.0, 0.0)
	_caption(BACK.position + Vector2(12, 18), "Back (Esc)", 12)
	var seen := 0
	var linked := 0
	for id in _catalog:
		seen += int(observed(id) > 0)
		linked += int(observed(id) == 2)
	_caption(Vector2(273, 30), "%d/%d observed • %d linked" % [seen, _catalog.size(), linked], 12, GauntletUI.GOLD_HI)
	GauntletUI.plate(self, LIST)
	GauntletUI.plate(self, ENTRY)
	for i in FILTERS.size():
		var tab := _filter_at(i)
		GauntletUI.card(self, tab, i == _filter, 1.0, 0.0)
		GauntletUI.text(self, tab.position + Vector2(0, 15), FILTERS[i], 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, tab.size.x)
	for i in mini(ROWS, _visible.size() - _scroll):
		var idx := _scroll + i
		var id := _visible[idx]
		var state := observed(id)
		var rect := _row(i)
		GauntletUI.card(self, rect, idx == _selected, 1.0, 0.0)
		var title := _db.get_character(id).name if state > 0 else "Unobserved"
		var code := "?" if state == 0 else ("Linked" if state == 2 else "Seen")
		_caption(rect.position + Vector2(6, 14), "%02d" % (_catalog.find(id) + 1), 9, GauntletUI.TEXT_DIM)
		_caption(rect.position + Vector2(29, 14), title, 11)
		GauntletUI.text(self, rect.position + Vector2(0, 14), code, 9, GauntletUI.GOOD if state == 2 else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 7)
	if _visible.is_empty():
		_caption(Vector2(45, 174), "No reports in this filter yet.", 12, GauntletUI.TEXT_DIM)
	_caption(Vector2(25, 318), "Left/Right: filter   Up/Down: entry", 9, GauntletUI.TEXT_DIM)
	_caption(Vector2(19, 349), "Story records only. Arena fighters do not change your field progress.", 10, GauntletUI.TEXT_DIM)
	_draw_entry()


func _draw_entry() -> void:
	var id := _current()
	if id == "" or observed(id) == 0:
		draw_circle(Vector2(445, 155), 43.0, Color("30314a"))
		GauntletUI.text(self, Vector2(405, 171), "?", 40, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 80)
		_caption(Vector2(309, 228), "No field report yet", 19, GauntletUI.GOLD_HI)
		_caption(Vector2(309, 253), "Meet a Humanmon in Story Mode", 13)
		_caption(Vector2(309, 273), "to reveal its identity and habitat.", 13)
		return
	var spec := _db.get_character(id)
	var state := observed(id)
	draw_circle(Vector2(335, 126), 48.0, Color(Stones.color(spec.stone), 0.19))
	draw_circle(Vector2(335, 126), 38.0, Color(Stones.color(spec.stone), 0.12))
	if _has_form():
		GauntletUI.card(self, FORM, _form, 1.0, 0.0)
		_caption(FORM.position + Vector2(8, 14), "Z: Base form" if _form else "Z: Alt form", 10)
	_caption(Vector2(402, 113), spec.name, 17, GauntletUI.GOLD_HI)
	_caption(Vector2(405, 135), "%s Stone • %s" % [Stones.display_name(spec.stone), "Linked" if state == 2 else "Seen"], 11, Stones.color(spec.stone).lightened(0.32))
	if _form:
		_caption(Vector2(405, 152), spec.transform_name, 10, GauntletUI.GOLD_HI)
	elif state == 2:
		_caption(Vector2(405, 152), "Story level %d" % Progression.level_of(story, id), 10)
	var spots := " / ".join(_source_names[id])
	_caption(Vector2(281, 196), "Encounter: " + spots, 11, GauntletUI.TEXT_DIM)
	if state == 1:
		draw_multiline_string(GauntletUI.font(), Vector2(281, 228), spec.description, HORIZONTAL_ALIGNMENT_LEFT, 321, 13, 3, GauntletUI.TEXT)
		_caption(Vector2(281, 310), "Link this Humanmon to see its moves and forms.", 11, GauntletUI.GOLD_HI)
		return
	_caption(Vector2(281, 215), "Base stats   HP %d   ATK %d   DEF %d   SPD %d" % [spec.hp, spec.atk, spec.def, spec.spd], 11)
	var level := Progression.level_of(story, id)
	for i in spec.moves.size():
		var move := _db.get_move(spec.moves[i])
		var y := 223 + i * 23
		var box := Rect2(279, y, 332, 21)
		GauntletUI.card(self, box, false, 1.0, 0.0)
		_caption(Vector2(286, y + 14), move.name, 11)
		_caption(Vector2(401, y + 14), "%d power · %d PP" % [move.power, move.pp], 10, GauntletUI.TEXT_DIM)
		_caption(Vector2(557, y + 14), "Ready" if spec.move_level(i) <= level else "Lv %d" % spec.move_level(i), 10, GauntletUI.GOOD if spec.move_level(i) <= level else GauntletUI.TEXT_DIM)
