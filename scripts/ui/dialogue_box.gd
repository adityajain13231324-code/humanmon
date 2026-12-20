class_name DialogueBox
extends Control
## FireRed-style text box for Story Mode (drawn at the full 640x360).
## Letters type out; Z / Enter / Space or a left click finishes the line, then goes to the next one.
## In a choice list you can also point at an option with the mouse and click it (right click = cancel).
## Text speed comes from main.settings["text_speed"] ("slow", "normal", "fast", "instant").
## Speakers with a picture in assets/portraits/<id>.png get it shown in a gold frame, and their short
## voice clip (assets/sfx/dialogue/<id>.wav) plays as each line starts. A line can begin with a face tag
## such as "[worried] " to use <id>_worried.png for that line.
## Use from code:   await box.say(["Hello!", "Bye!"], "Mom")
##                  var i: int = await box.choose(["YES", "NO"], 1)    # 1 = what Esc/X picks

signal _next
signal _picked(index: int)

const BOX_RECT := Rect2(8, 262, 624, 92)
const TEXT_COLOR := Color("343444")
const SHADOW_COLOR := Color("d4d4dc")
const CHARS_PER_SEC := 70.0
const SPEEDS := {"slow": 34.0, "normal": 70.0, "fast": 150.0, "instant": 100000.0}
## Holding Z / Enter / Space or the left mouse button speeds through talk: after HOLD_AFTER seconds the
## letters type HOLD_SPEED times faster, and a finished line moves on by itself after HOLD_PAUSE seconds.
## A quick tap works exactly as before, and a choice (YES/NO, a list) always waits for a fresh press.
const HOLD_AFTER := 0.3
const HOLD_SPEED := 4.0
const HOLD_PAUSE := 0.25

var active := false
var main: Node
var _panel: Panel
var _inner_style: StyleBoxFlat
var _label: Label
var _name_panel: PanelContainer
var _name_label: Label
var _arrow: Polygon2D   # FireRed's little red "more" triangle (was a letter v)
var _typing := false
var _shown := 0.0
var _choice_panel: PanelContainer
var _choice_labels: Array = []
var _choice_texts: Array = []
var _choice_index := 0
var _choice_cancel := -1
var _choosing := false
var _blink := 0.0
var _wait_frame := 0
var _aborted := false
var _hold_t := 0.0            # how long the advance key has been held down (0 when released)
var _line_hold_t := 0.0       # how long a finished line has been on screen while the key is held
var _face: TextureRect
var _face_frame: Panel
var _faces := {}              # speaker name -> portrait id (built on first use)
## The player's name before the story is saved (the opening cutscene sets this).
var player_name := ""
## Optional scene-local display-name -> asset-id mappings for a visiting character.
var portrait_overrides: Dictionary = {}

const PORTRAIT_DIR := "res://assets/portraits/"
const FACE_RECT := Rect2(14, 12, 68, 68)   # inside the box


static func box_style(bg := Color("f8f8f8"), border := Color("4a5870"), radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.18)
	s.shadow_size = 3
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


static func gold_style(selected := false) -> StyleBoxFlat:
	return box_style(Color("242b45") if selected else Color("172336"), GauntletUI.GOLD if selected else GauntletUI.GOLD_LO, 5)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = Panel.new()
	_panel.position = BOX_RECT.position
	_panel.size = BOX_RECT.size
	_panel.add_theme_stylebox_override("panel", box_style())
	add_child(_panel)
	var inner := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = Color("a8c4dc")
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	_inner_style = st
	inner.add_theme_stylebox_override("panel", _inner_style)
	inner.position = Vector2(4, 4)
	inner.size = BOX_RECT.size - Vector2(8, 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(inner)
	_label = Label.new()
	_label.position = Vector2(18, 12)
	_label.size = Vector2(BOX_RECT.size.x - 52, BOX_RECT.size.y - 20)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", TEXT_COLOR)
	_label.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.add_theme_constant_override("line_spacing", 4)
	_panel.add_child(_label)
	_face_frame = Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("26304a")
	fs.border_color = Color("e2b04a")
	fs.set_border_width_all(3)
	fs.set_corner_radius_all(4)
	fs.shadow_color = Color(0, 0, 0, 0.25)
	fs.shadow_size = 2
	_face_frame.add_theme_stylebox_override("panel", fs)
	_face_frame.position = FACE_RECT.position
	_face_frame.size = FACE_RECT.size
	_face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_face_frame)
	_face = TextureRect.new()
	_face.position = Vector2(4, 4)
	_face.size = FACE_RECT.size - Vector2(8, 8)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_SCALE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_frame.add_child(_face)
	_face_frame.visible = false
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(0, 0), Vector2(12, 0), Vector2(6, 7)])
	_arrow.color = Color("d84838")
	_arrow.position = Vector2(BOX_RECT.size.x - 28, BOX_RECT.size.y - 20)
	_arrow.visible = false
	_panel.add_child(_arrow)
	_name_panel = PanelContainer.new()
	_name_panel.add_theme_stylebox_override("panel", box_style(Color("4a5870"), Color("2c3444"), 4))
	_name_panel.position = Vector2(BOX_RECT.position.x + 10, BOX_RECT.position.y - 24)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color("f8f8f8"))
	_name_panel.add_child(_name_label)
	add_child(_name_panel)
	_choice_panel = PanelContainer.new()
	_choice_panel.add_theme_stylebox_override("panel", box_style())
	add_child(_choice_panel)
	_hide_all()


func _hide_all() -> void:
	_panel.visible = false
	_name_panel.visible = false
	_choice_panel.visible = false
	visible = false


## Shows each line in turn. A line starting with "Name: " shows Name in the tag instead of `speaker`.
## A cutscene being skipped: every line shows at once and moves on by itself (a choice still waits for you).
var fast_forward := false
signal line_started(text: String)
signal choice_started


func say(lines: Array, speaker := "") -> void:
	active = true
	visible = true
	_panel.visible = true
	var last_speaker := ""
	for raw in lines:
		var line := KeyBindings.fill(str(raw))   # "{talk}" names the player's own talk key (Space unless changed)
		var who := speaker
		var colon := line.find(": ")
		if colon > 0 and colon <= 14 and not line.begins_with("(") and line.substr(0, colon).strip_edges() != "":
			who = line.substr(0, colon)
			line = line.substr(colon + 2)
		var tag := ""
		if line.begins_with("[") and line.find("] ") > 1 and line.find("] ") < 14:
			tag = line.substr(1, line.find("] ") - 1)
			line = line.substr(line.find("] ") + 2)
		_name_label.text = who
		_name_panel.visible = who != ""
		_show_face(_face_id(who), tag)
		_label.text = line
		line_started.emit(line)
		_label.visible_characters = 0
		_shown = 0.0
		if who != last_speaker and _face_frame.visible:
			_voice(_face_id(who))
		last_speaker = who
		_typing = true
		_arrow.visible = false
		_line_hold_t = 0.0
		_wait_frame = Engine.get_process_frames()
		await _next
		if _aborted:
			break
	_aborted = false
	_hide_all()
	active = false


## Keeps the last line on screen and shows a choice list. Returns the picked index.
func choose(options: Array, cancel_index := -1, prompt := "", speaker := "", at := Vector2(-1, -1), gold := false) -> int:
	active = true
	visible = true
	choice_started.emit()
	if gold:
		_panel.add_theme_stylebox_override("panel", gold_style())
		_choice_panel.add_theme_stylebox_override("panel", gold_style(true))
		_inner_style.border_color = GauntletUI.GOLD_LO.darkened(0.25)
		_label.add_theme_color_override("font_color", GauntletUI.TEXT)
		_label.add_theme_color_override("font_shadow_color", Color("11182a"))
	if prompt != "":
		_panel.visible = true
		_name_label.text = speaker
		_name_panel.visible = speaker != ""
		_show_face(_face_id(speaker), "")
		_label.text = KeyBindings.fill(prompt)
		_label.visible_characters = -1
		_typing = false
		_arrow.visible = false
	for ch in _choice_panel.get_children():
		ch.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_choice_panel.add_child(v)
	_choice_labels.clear()
	_choice_texts = options.duplicate()
	var widest := 0.0
	for o in options:
		var l := Label.new()
		l.text = "   " + str(o)
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", GauntletUI.TEXT if gold else TEXT_COLOR)
		v.add_child(l)
		_choice_labels.append(l)
		widest = maxf(widest, str(o).length() * 11.0 + 40)
	var h := options.size() * 27 + 12
	_choice_panel.size = Vector2(maxf(120, widest), h)
	_choice_panel.position = Vector2(BOX_RECT.end.x - _choice_panel.size.x, BOX_RECT.position.y - h - 4)
	if at.x >= 0:
		_choice_panel.position = at
	_choice_panel.visible = true
	_choice_index = 0
	_choice_cancel = cancel_index
	_choosing = true
	_wait_frame = Engine.get_process_frames()
	_draw_choice()
	var picked: int = await _picked
	_choosing = false
	_hide_all()
	active = false
	if gold:
		_panel.add_theme_stylebox_override("panel", box_style())
		_choice_panel.add_theme_stylebox_override("panel", box_style())
		_inner_style.border_color = Color("a8c4dc")
		_label.add_theme_color_override("font_color", TEXT_COLOR)
		_label.add_theme_color_override("font_shadow_color", SHADOW_COLOR)
	return picked


## Ends whatever is showing right away (used when a cutscene is skipped).
func abort() -> void:
	if not active:
		return
	if _choosing:
		_picked.emit(_choice_cancel)
	else:
		_aborted = true
		_next.emit()


func _draw_choice() -> void:
	for i in _choice_labels.size():
		(_choice_labels[i] as Label).text = ("> " if i == _choice_index else "   ") + str(_choice_texts[i])


func _process(delta: float) -> void:
	if not active:
		return
	_hold_t = _hold_t + delta if _advance_held() else 0.0
	var holding := _hold_t >= HOLD_AFTER
	if fast_forward and not _choosing:
		if _typing:
			_label.visible_characters = -1
			_typing = false
		elif _panel.visible and Engine.get_process_frames() != _wait_frame:
			_next.emit()
		return
	if _typing:
		var speed := _speed() * (HOLD_SPEED if holding else 1.0)
		_shown += delta * speed
		_label.visible_characters = int(_shown)
		if _label.visible_characters >= _label.get_total_character_count():
			_label.visible_characters = -1
			_typing = false
	elif _panel.visible and not _choosing:
		_blink += delta
		_arrow.visible = fmod(_blink, 0.8) < 0.5
		_line_hold_t = _line_hold_t + delta if holding else 0.0
		if _line_hold_t >= HOLD_PAUSE:
			_line_hold_t = 0.0
			_next.emit()


## Z / Enter / Space or the left mouse button is being held down.
func _advance_held() -> bool:
	return Input.is_action_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _speed() -> float:
	if main == null:
		return CHARS_PER_SEC
	var st: Variant = main.get("settings")
	if typeof(st) != TYPE_DICTIONARY:
		return CHARS_PER_SEC
	return float(SPEEDS.get(str((st as Dictionary).get("text_speed", "normal")), CHARS_PER_SEC))


## The mouse is handled here, before any screen behind the box can swallow the click.
func _input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree() or Engine.get_process_frames() == _wait_frame:
		return
	if _choosing:
		if event is InputEventMouseMotion:
			var i := _choice_under(event.position)
			if i >= 0 and i != _choice_index:
				_choice_index = i
				_draw_choice()
				_sfx("menu_move")
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var i := _choice_under(event.position)
				if i >= 0:
					get_viewport().set_input_as_handled()
					_sfx("menu_select")
					_picked.emit(i)
			elif event.button_index == MOUSE_BUTTON_RIGHT and _choice_cancel >= 0:
				get_viewport().set_input_as_handled()
				_sfx("menu_back")
				_picked.emit(_choice_cancel)
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		_advance()


func _choice_under(screen_pos: Vector2) -> int:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pos
	for i in _choice_labels.size():
		var l: Label = _choice_labels[i]
		var r := Rect2(l.global_position - global_position, l.size).grow_individual(6, 1, 6, 1)
		r.size.x = maxf(r.size.x, _choice_panel.size.x)
		r.position.x = _choice_panel.position.x
		if r.has_point(local):
			return i
	return -1


func _advance() -> void:
	if _typing:
		_label.visible_characters = -1
		_typing = false
	else:
		_next.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not active or Engine.get_process_frames() == _wait_frame:
		return
	if _choosing:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			var n := _choice_labels.size()
			_choice_index = (_choice_index + (1 if event.is_action_pressed("ui_down") else -1) + n) % n
			_draw_choice()
			_sfx("menu_move")
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept"):
			_sfx("menu_select")
			get_viewport().set_input_as_handled()
			_picked.emit(_choice_index)
		elif event.is_action_pressed("ui_cancel") and _choice_cancel >= 0:
			get_viewport().set_input_as_handled()
			_picked.emit(_choice_cancel)
		return
	var go: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		go = true
	if go:
		get_viewport().set_input_as_handled()
		_advance()


func _sfx(n: String) -> void:
	if main != null and main.has_method("sfx"):
		main.call("sfx", n)


## Which portrait belongs to a speaker's name: the player's own name -> "player", an NPC's display
## name (data/story) -> their id. "" when there is no picture.
func _face_id(who: String) -> String:
	if who == "":
		return ""
	if portrait_overrides.has(who):
		return str(portrait_overrides[who])
	if _faces.is_empty():
		var npcs := StoryText.load_file().section("npcs")
		for id in npcs:
			_faces[str((npcs[id] as Dictionary).get("name", ""))] = str(id)
	if player_name != "" and who == player_name:
		return "player"
	if main != null:
		var prog: Variant = main.get("progress")
		if typeof(prog) == TYPE_DICTIONARY and str(((prog as Dictionary).get("story", {}) as Dictionary).get("name", "")) == who:
			return "player"
	return str(_faces.get(who, ""))


func _show_face(id: String, tag: String) -> void:
	var path := ""
	if id != "":
		if tag != "" and ResourceLoader.exists(PORTRAIT_DIR + id + "_" + tag + ".png"):
			path = PORTRAIT_DIR + id + "_" + tag + ".png"
		elif ResourceLoader.exists(PORTRAIT_DIR + id + ".png"):
			path = PORTRAIT_DIR + id + ".png"
	var custom: Texture2D = AvatarPainter.player_portrait(tag) if id == "player" else null
	var has := path != "" or custom != null
	_face_frame.visible = has
	if custom != null:
		_face.texture = custom
	elif has:
		_face.texture = load(path)
	# the words move right to make room for the picture
	var left := FACE_RECT.end.x + 12 if has else 18.0
	_label.position.x = left
	_label.size.x = BOX_RECT.size.x - left - 34
	_name_panel.position.x = BOX_RECT.position.x + (FACE_RECT.end.x + 6 if has else 10)


func _voice(id: String) -> bool:
	if id == "" or main == null or not main.has_method("voice"):
		return false
	return bool(main.call("voice", id))
