extends Control
## Test Arena at 640x360: pick your team (the order matters: #1 fights first) and a fight.
## Left: the roster, with the six gauntlet stones showing your team order. Middle: the focused
## Humanmon (animated sprite, level, XP, moves). Right: the fights and START BATTLE.
## The roster rows and fight cards are real Buttons made invisible; _draw() paints them.

const BG_PATH := "res://assets/battle/backgrounds/hopewell_background.png"
const LEFT := Rect2(10, 42, 250, 286)
const MID := Rect2(268, 42, 172, 286)
const RIGHT := Rect2(448, 42, 182, 286)
const ROW_Y := 106.0
const ROW_GAP := 21.0
const PAGE_SIZE := 9
const PAGE_Y := 301.0
const START_LEVELS := [1, 5, 10, 20, 30]
const DEFAULT_START_LEVEL := 10

var main: Node
var training_picker := false
var _train_enter: Button
var party: Array = []
var encounter_id := ""
var _rows: Array = []          # [{"id", "main": Button, "up": Button}]
var _roster_page := 0
var _page_prev: Button
var _page_next: Button
var _page_label: Label
var _enc_buttons: Dictionary = {}
var _enc_desc: Label
var _char_desc: Label
var _start: Button
var _specials: Button
var _reset: Button
var _level_choice: Button
var _start_level := DEFAULT_START_LEVEL
var _reset_armed := false
var _bg: Texture2D
var _t := 0.0
var _hl := Rect2()
var _shown_id := ""
var _sprite: FighterSprite
var _sprite_k := 0.0
var _preview_light: GradientTexture2D
var _field_preview: Texture2D


func _ready() -> void:
	var content: ContentDB = main.get("content")
	var choice: Dictionary = main.get("training_choice" if training_picker else "arena_choice")
	party = [str(choice["fighter"])] if training_picker else (choice["party"] as Array).duplicate()
	party = party.filter(func(id: String) -> bool: return _can_battle(id))
	encounter_id = str(choice.get("encounter", ""))
	if ResourceLoader.exists(BG_PATH):
		_bg = load(BG_PATH)
	var light := Gradient.new()
	light.offsets = PackedFloat32Array([0.0, 0.54, 1.0])
	light.colors = PackedColorArray([Color("415678"), Color("344663"), Color("34466300")])
	_preview_light = GradientTexture2D.new()
	_preview_light.width = 154
	_preview_light.height = 131
	_preview_light.gradient = light
	_preview_light.fill = GradientTexture2D.FILL_RADIAL
	_preview_light.fill_from = Vector2(0.5, 0.49)
	_preview_light.fill_to = Vector2(0.97, 0.49)

	var back := GoldDialog.gold_button("Arena (Esc)" if training_picker else "Back (Esc)", Rect2(536, 8, 94, 24))
	back.pressed.connect(func(): main.call("show_arena" if training_picker else "show_launch"))
	add_child(back)
	if not training_picker:
		_train_enter = GoldDialog.gold_button("Training", Rect2(420, 8, 105, 24))
		_train_enter.accessibility_name = "Open Training Mode"
		_train_enter.tooltip_text = "Test all moves against a passive dummy without spending PP or earning XP."
		_train_enter.pressed.connect(func(): main.call("show_training_picker", {"party": party, "encounter": encounter_id}))
		add_child(_train_enter)
		# Test switch: in the story, Transform is locked at the start. Here you can turn it on or off.
		_specials = GoldDialog.gold_button("", Rect2(10, 8, 160, 24))
		_specials.add_theme_font_size_override("font_size", 12)
		_specials.tooltip_text = "Test switch: is SPECIAL -> Transform unlocked in arena battles?"
		_specials.pressed.connect(func():
			var flags: Dictionary = (main.get("progress") as Dictionary).get_or_add("flags", {})
			flags["transform_unlocked"] = not bool(flags.get("transform_unlocked", false))
			main.call("save_now")
			_refresh())
		add_child(_specials)
		_level_choice = GoldDialog.gold_button("", Rect2(370, 327, 135, 22))
		_level_choice.add_theme_font_size_override("font_size", 12)
		_level_choice.tooltip_text = "Starting level for the Arena. Use Left or Right to change it."
		_level_choice.pressed.connect(_step_arena_level.bind(1))
		add_child(_level_choice)
		_load_arena_level()

	# ---- team (left)
	var i := 0
	for id in ContentDB.ROSTER:
		var d: CharacterDef = content.get_character(id)
		if d == null:
			continue
		var y := ROW_Y + (i % PAGE_SIZE) * ROW_GAP
		var b := GoldDialog.ghost(Button.new())
		b.position = Vector2(LEFT.position.x + 8, y)
		b.size = Vector2(204, ROW_GAP - 2)
		b.pressed.connect(_toggle.bind(id))
		b.focus_entered.connect(_show_char.bind(id))
		b.mouse_entered.connect(_show_char.bind(id))
		b.set_meta("id", id)
		b.accessibility_name = d.name + (" (preview only)" if d.preview_only else "")
		add_child(b)
		var up := GoldDialog.ghost(Button.new())
		up.text = ""
		up.accessibility_name = "Move %s up in the team" % d.name
		up.position = Vector2(LEFT.position.x + 218, y)
		up.size = Vector2(24, ROW_GAP - 2)
		up.tooltip_text = "Move up in the order"
		up.pressed.connect(_move_up.bind(id))
		add_child(up)
		_rows.append({"id": id, "main": b, "up": up})
		i += 1

	_page_prev = _make_pager_button(LEFT.position.x + 8, "Previous roster page (Page Up)")
	_page_next = _make_pager_button(LEFT.end.x - 78, "Next roster page (Page Down)")
	_page_prev.pressed.connect(func(): _set_roster_page(_roster_page - 1, true))
	_page_next.pressed.connect(func(): _set_roster_page(_roster_page + 1, true))
	add_child(_page_prev)
	add_child(_page_next)
	_page_label = GoldDialog.label("", Rect2(LEFT.position.x + 82, PAGE_Y, LEFT.size.x - 164, 19), 10, GauntletUI.TEXT_DIM)
	_page_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_label)

	_char_desc = GoldDialog.label("", Rect2(MID.position.x + 10, 222, MID.size.x - 20, 100), 11)
	_char_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_char_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_char_desc.add_theme_constant_override("outline_size", 2)
	_char_desc.max_lines_visible = 8
	_char_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_char_desc.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_char_desc)

	if training_picker:
		_enc_desc = GoldDialog.label("All available moves and forms unlocked.\n\nUnlimited PP. The dummy does not fight back or lose HP.\n\nNo XP or save changes.", Rect2(RIGHT.position.x + 12, 81, RIGHT.size.x - 24, 180), 13, GauntletUI.TEXT)
		_enc_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_enc_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		add_child(_enc_desc)
	else:
		# ---- fights (right)
		var j := 0
		for eid in content.encounter_order:
			var e: EncounterDef = content.get_encounter(eid)
			var b := GoldDialog.ghost(Button.new())
			b.text = e.name
			b.toggle_mode = true
			b.position = Vector2(RIGHT.position.x + 10, 73 + j * 26)
			b.size = Vector2(RIGHT.size.x - 20, 24)
			b.pressed.connect(_pick_encounter.bind(eid))
			b.focus_entered.connect(_show_enc.bind(eid))
			b.mouse_entered.connect(_show_enc.bind(eid))
			add_child(b)
			_enc_buttons[eid] = b
			j += 1
		_enc_desc = GoldDialog.label("", Rect2(RIGHT.position.x + 8, 78 + j * 26, RIGHT.size.x - 16, 278 - (78 + j * 26)), 10, GauntletUI.TEXT_DIM)
		_enc_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_enc_desc.max_lines_visible = 5
		_enc_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_enc_desc.add_theme_constant_override("outline_size", 2)
		add_child(_enc_desc)
	_start = GoldDialog.gold_button("START PRACTICE" if training_picker else "START BATTLE", Rect2(RIGHT.position.x + 10, 284, RIGHT.size.x - 20, 34))
	_start.add_theme_font_size_override("font_size", 16)
	_start.pressed.connect(_on_start)
	add_child(_start)

	if not training_picker:
		_reset = GoldDialog.gold_button("Reset levels", Rect2(520, 327, 110, 22))
		_reset.add_theme_font_size_override("font_size", 11)
		_reset.tooltip_text = "Reset Arena XP and the starting level to Lv 1 (asks twice)"
		_reset.pressed.connect(_on_reset)
		add_child(_reset)
	_refresh()
	_set_roster_page(int(choice.get("roster_page", 0)))
	_start.grab_focus()
	if (training_picker or _roster_page == 0) and not party.is_empty() and _row_is_visible(str(party[0])):
		_show_char(str(party[0]))


func _make_pager_button(x: float, label: String) -> Button:
	# Written onto the same canvas as the rows to avoid the default theme's
	# minimum height pushing the actual click area outside the roster card.
	var b := GoldDialog.ghost(Button.new())
	b.position = Vector2(x, PAGE_Y)
	b.size = Vector2(70, 19)
	b.accessibility_name = label
	b.tooltip_text = label
	return b


func _page_count() -> int:
	return maxi(1, (_rows.size() + PAGE_SIZE - 1) / PAGE_SIZE)


func _row_is_visible(id: String) -> bool:
	for row in _rows:
		if str(row["id"]) == id:
			return (row["main"] as Button).visible
	return false


func _set_roster_page(page: int, focus_row := false) -> void:
	_roster_page = clampi(page, 0, _page_count() - 1)
	(main.get("training_choice" if training_picker else "arena_choice") as Dictionary)["roster_page"] = _roster_page
	var first := _roster_page * PAGE_SIZE
	var end := mini(first + PAGE_SIZE, _rows.size())
	var has_pages := _page_count() > 1
	_page_prev.visible = has_pages
	_page_next.visible = has_pages
	_page_label.visible = has_pages
	_page_prev.disabled = _roster_page == 0
	_page_next.disabled = _roster_page >= _page_count() - 1
	_page_label.text = "Page %d / %d" % [_roster_page + 1, _page_count()]
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var on_page := i >= first and i < end
		(row["main"] as Button).visible = on_page
		(row["up"] as Button).visible = on_page and not training_picker
	if first < end:
		var first_button: Button = _rows[first]["main"]
		var last_button: Button = _rows[end - 1]["main"]
		if has_pages:
			var to: Button = _page_prev if _page_next.disabled else _page_next
			last_button.focus_neighbor_bottom = last_button.get_path_to(to)
			_page_prev.focus_neighbor_top = _page_prev.get_path_to(last_button)
			_page_next.focus_neighbor_top = _page_next.get_path_to(last_button)
		if focus_row:
			first_button.grab_focus()
		elif not _row_is_visible(_shown_id):
			_show_char(str(_rows[first]["id"]))
	queue_redraw()


func _can_battle(id: String) -> bool:
	var db: ContentDB = main.get("content")
	var fighter: CharacterDef = db.get_character(id)
	return fighter != null and not fighter.preview_only


func _toggle(id: String) -> void:
	if not _can_battle(id):
		_show_char(id)
		if training_picker:
			party.clear()
			_refresh()
		return
	if training_picker:
		party = [id]
		(main.get("training_choice") as Dictionary)["fighter"] = id
		_show_char(id)
		_refresh()
		return
	if party.has(id):
		party.erase(id)
	elif party.size() < 6:
		party.append(id)
	else:
		main.call("sfx", "error")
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
		_reset.text = "Sure? Again"
		return
	_reset_armed = false
	_reset.text = "Reset levels"
	main.call("reset_progress")
	_set_arena_level(1)


func _arena_settings_path() -> String:
	return str(main.get("save_path")) + ".arena.cfg"


func _load_arena_level() -> void:
	var config := ConfigFile.new()
	if config.load(_arena_settings_path()) == OK:
		var saved: Variant = config.get_value("arena", "start_level", DEFAULT_START_LEVEL)
		if saved in START_LEVELS:
			_start_level = int(saved)


func _set_arena_level(level: int) -> void:
	_start_level = level
	var config := ConfigFile.new()
	config.set_value("arena", "start_level", level)
	if config.save(_arena_settings_path()) != OK:
		push_warning("Couldn't save the Arena starting level.")
	_refresh()


func _step_arena_level(step: int) -> void:
	_set_arena_level(START_LEVELS[posmod(START_LEVELS.find(_start_level) + step, START_LEVELS.size())])


func _level(id: String) -> int:
	return maxi(Progression.level_of(main.get("progress"), id), _start_level if not training_picker else 1)


func _xp_k(id: String) -> float:
	var lv := _level(id)
	if lv >= Progression.MAX_LEVEL:
		return 1.0
	var rec: Dictionary = ((main.get("progress") as Dictionary).get("humanmons", {}) as Dictionary).get(id, {})
	if int(rec.get("level", 1)) < lv:
		return 0.0
	return clampf(float(rec.get("xp", 0)) / maxf(1.0, float(Progression.xp_to_next(lv))), 0.0, 1.0)


func _show_char(id: String) -> void:
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.get_character(id)
	var lv := _level(id)
	var names: Array = []
	for i in d.moves.size():
		var nm := content.get_move(d.moves[i]).name
		names.append(nm if training_picker or d.special_group == "jutsu" or lv >= d.move_level(i) else "%s (Lv%d)" % [nm, d.move_level(i)])
	_char_desc.text = d.description if d.preview_only else "%s\nMoves: %s" % [d.description, ", ".join(names)]
	if d.special_group == "jutsu" and not d.special_moves.is_empty():
		_char_desc.text += "\nJutsu: %s" % content.get_move(d.special_moves[0]).name
	_char_desc.tooltip_text = _char_desc.text
	if id != _shown_id:
		_shown_id = id
		_field_preview = load(d.field_sheet) as Texture2D if not d.field_sheet.is_empty() else null
		if _sprite != null and is_instance_valid(_sprite):
			_sprite.queue_free()
		_sprite = null
		if d.sheet != "" and ResourceLoader.exists(d.sheet):
			_sprite = FighterSprite.new()
			var sheet := load(d.sheet) as Texture2D
			_sprite.set_sheet(sheet)
			# Nearest-neighbor at 112x112 was discarding detail from the HD frames.
			var edge := 128.0 if sheet != null and sheet.get_width() == FighterSprite.SHEET_SIZE_HD.x else 112.0
			_sprite.size = Vector2(edge, edge)
			_sprite.position = Vector2(MID.get_center().x - edge * 0.5, 108.0 - edge * 0.5)
			_sprite.still_idle = bool((main.get("settings") as Dictionary).get("reduced_motion", false))
			add_child(_sprite)
			_sprite.play("idle")
			_sprite_k = 0.0


func _show_enc(eid: String) -> void:
	var lv := Progression.arena_enemy_level(main.get("progress"), party, _start_level)
	var description := (main.get("content") as ContentDB).get_encounter(eid).description
	_enc_desc.text = "Enemy Lv. %d (team average)\n%s" % [lv, description]
	_enc_desc.tooltip_text = _enc_desc.text
	_enc_desc.mouse_filter = Control.MOUSE_FILTER_PASS


func _refresh() -> void:
	var content: ContentDB = main.get("content")
	for r in _rows:
		var id := str(r["id"])
		var d: CharacterDef = content.get_character(id)
		var i := party.find(id)
		var b: Button = r["main"]
		# (the text isn't shown - _draw paints the row - but keeps the screen readable for the tests)
		b.text = ("%s: %s" % ["Selected" if i >= 0 else "Choose", d.name]) if training_picker else (("#%d  %s  Lv%d" % [i + 1, d.name, _level(id)]) if i >= 0 else ("--  %s  Lv%d" % [d.name, _level(id)]))
		if d.preview_only:
			b.text = "%s (preview only)" % d.name
		(r["up"] as Button).disabled = i <= 0
	for eid in _enc_buttons:
		(_enc_buttons[eid] as Button).button_pressed = eid == encounter_id
	if encounter_id != "":
		_show_enc(encounter_id)
	_start.disabled = party.is_empty() or (not training_picker and encounter_id == "")
	if training_picker:
		queue_redraw()
		return
	var unlocked := bool(((main.get("progress") as Dictionary).get("flags", {}) as Dictionary).get("transform_unlocked", false))
	_specials.text = "Transform: %s" % ("ON" if unlocked else "LOCKED")
	_level_choice.text = "<  Start Lv %d  >" % _start_level
	_level_choice.accessibility_name = "Arena starting level %d. Use Left or Right to change." % _start_level
	if not _shown_id.is_empty():
		_show_char(_shown_id)
	if party.is_empty():
		_char_desc.text = "Add at least one Humanmon to your team."
	queue_redraw()


func _on_start() -> void:
	if training_picker:
		if not party.is_empty():
			main.call("start_training", str(party[0]))
		return
	if party.is_empty() or encounter_id == "":
		return
	(main.get("progress") as Dictionary)["arena_start_level"] = _start_level
	main.call("start_battle", party, encounter_id)


func _input(event: InputEvent) -> void:
	if _level_choice != null and _level_choice.has_focus():
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			_step_arena_level(1 if event.is_action_pressed("ui_right") else -1)
			get_viewport().set_input_as_handled()
			return
	if _page_count() <= 1:
		return
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_PAGEUP:
			step = -1
		elif event.keycode == KEY_PAGEDOWN:
			step = 1
	elif event is InputEventJoypadButton and event.is_pressed():
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	elif event is InputEventMouseButton and event.pressed:
		if LEFT.has_point(get_global_transform_with_canvas().affine_inverse() * event.position):
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				step = -1
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				step = 1
	if step != 0:
		if clampi(_roster_page + step, 0, _page_count() - 1) != _roster_page:
			_set_roster_page(_roster_page + step, true)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.call("show_arena" if training_picker else "show_launch")


func _process(delta: float) -> void:
	_t += delta
	_sprite_k = minf(1.0, _sprite_k + delta * 5.0)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.modulate.a = _sprite_k
	var fo := get_viewport().gui_get_focus_owner()
	if fo is Button and (fo as Button).flat and fo.get_parent() == self:
		var target := Rect2((fo as Control).position, (fo as Control).size)
		_hl = target if _hl.size == Vector2.ZERO or absf(_hl.position.x - target.position.x) > 120 else Rect2(_hl.position.lerp(target.position, minf(1.0, delta * 18.0)), target.size)
	else:
		_hl = Rect2()
	queue_redraw()


func _draw_pager_button(button: Button, caption: String) -> void:
	var r := Rect2(button.position, button.size)
	var alpha := 0.4 if button.disabled else 1.0
	GauntletUI.card(self, r, button.has_focus(), alpha)
	GauntletUI.text(self, r.position + Vector2(0, 13), caption, 11, GauntletUI.GOLD_HI if button.has_focus() else GauntletUI.TEXT,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, alpha)


func _draw() -> void:
	var content: ContentDB = main.get("content")
	if _bg != null:
		draw_texture_rect(_bg, Rect2(0, 0, 640, 360), false)
	GauntletUI.backdrop(self, _t, 0.85)
	GauntletUI.ribbon(self, Rect2(230, 6, 180, 26), "TRAINING" if training_picker else "TEST ARENA", 15)

	# ---- left: your team
	GauntletUI.plate(self, LEFT, 0.95)
	GauntletUI.text(self, LEFT.position + Vector2(12, 20), ("1. PICK A FIGHTER" if training_picker else "1. YOUR TEAM"), 14, GauntletUI.GOLD_HI)
	GauntletUI.text(self, LEFT.position + Vector2(12, 20), ("Solo practice" if training_picker else "#1 fights first"), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, LEFT.size.x - 24)
	for s in (1 if training_picker else 6):
		var c := Vector2(LEFT.position.x + 30 + s * 38, 84)
		GauntletUI.socket(self, c, 13.0)
		if s < party.size():
			var d: CharacterDef = content.get_character(str(party[s]))
			GauntletUI.gem(self, c, 10.0, Stones.color(d.stone), 0.6 if s == 0 else 0.2, _t + s * 0.4)
		else:
			GauntletUI.gem(self, c, 10.0, Color.WHITE, 0.0, 0.0, 1.0, true)
		GauntletUI.text(self, c + Vector2(-10, 4), str(s + 1), 9, GauntletUI.GOLD_INK if s < party.size() else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 20)
	if _hl.size != Vector2.ZERO:
		draw_rect(_hl.grow(1), Color(GauntletUI.GOLD, 0.16))
		draw_rect(_hl.grow(1), GauntletUI.GOLD.lerp(GauntletUI.GOLD_HI, 0.5 + 0.5 * sin(_t * 5.0)), false, 1.5)
	for r in _rows:
		var b: Button = r["main"]
		if not b.visible:
			continue
		var id := str(r["id"])
		var d: CharacterDef = content.get_character(id)
		var idx := party.find(id)
		var y := b.position.y + 15
		var a := 1.0 if idx >= 0 else 0.55
		GauntletUI.gem(self, b.position + Vector2(10, 11), 6.0, Stones.color(d.stone), 0.3 if idx >= 0 else 0.0, _t, a)
		GauntletUI.text(self, Vector2(b.position.x + 22, y), ("#%d" % (idx + 1)) if idx >= 0 else "--", 11, GauntletUI.GOLD_HI if idx >= 0 else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		GauntletUI.text(self, Vector2(b.position.x + 46, y), d.name, 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 81, a)
		GauntletUI.text(self, Vector2(b.position.x, y), ("VIEW" if d.preview_only else ("ALL" if training_picker else "Lv%d" % _level(id))), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 4, a)

	for r in _rows:
		var up: Button = r["up"]
		if not up.visible:
			continue
		var ur := Rect2(up.position, up.size).grow(-2)
		var on := not up.disabled
		draw_rect(ur, Color(GauntletUI.PLATE_HI, 0.9 if on else 0.35))
		draw_rect(ur, Color(GauntletUI.GOLD_LO, 1.0 if on else 0.3), false, 1.0)
		var c := ur.get_center()
		var col := GauntletUI.GOLD_HI if on else Color(GauntletUI.TEXT_DIM, 0.35)
		draw_polyline(PackedVector2Array([c + Vector2(-5, 3), c + Vector2(0, -3), c + Vector2(5, 3)]), col, 2.0)

	if _page_count() > 1:
		_draw_pager_button(_page_prev, "< Prev")
		_draw_pager_button(_page_next, "Next >")

	# ---- middle: the Humanmon under the cursor
	GauntletUI.plate(self, MID, 0.95)
	# A quiet backing separates very dark hair and outlines without editing the source pixels.
	draw_texture_rect(_preview_light, Rect2(277, 45, 154, 131), false)
	draw_set_transform(Vector2(MID.get_center().x, 160), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 48.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	if _shown_id != "":
		var d: CharacterDef = content.get_character(_shown_id)
		if _field_preview != null:
			var field := Rect2(275, 113, 36, 51)
			draw_rect(field, Color("111b2a"))
			draw_rect(field, Color("43677a"), false, 1.0)
			draw_texture_rect_region(_field_preview, Rect2(277, 115, 32, 48), Rect2(0, 0, 32, 48))
			GauntletUI.text(self, Vector2(273, 174), "FIELD", 8, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 40)
		if _sprite == null:
			GauntletUI.gem(self, Vector2(MID.get_center().x, 108), 30.0, Stones.color(d.stone), 0.5, _t)
		GauntletUI.text(self, Vector2(MID.position.x, 184), d.name, 15, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, MID.size.x)
		GauntletUI.text(self, Vector2(MID.position.x + 12, 202), ("Preview only" if d.preview_only else ("All moves" if training_picker else "Lv%d" % _level(_shown_id))), 12, GauntletUI.TEXT)
		GauntletUI.stone_badge(self, Vector2(MID.end.x - 70, 191), d.stone)
		if not training_picker and not d.preview_only:
			GauntletUI.bar(self, Rect2(MID.position.x + 12, 208, MID.size.x - 24, 5), _xp_k(_shown_id), -1.0, GauntletUI.XP)

	# ---- right: the fights
	GauntletUI.plate(self, RIGHT, 0.95)
	GauntletUI.text(self, RIGHT.position + Vector2(12, 20), ("2. PRACTICE" if training_picker else "2. PICK A FIGHT"), 14, GauntletUI.GOLD_HI)
	var fo := get_viewport().gui_get_focus_owner()
	for eid in _enc_buttons:
		var b: Button = _enc_buttons[eid]
		var r := Rect2(b.position, b.size)
		var picked: bool = eid == encounter_id
		GauntletUI.card(self, r, picked or b == fo, 1.0, _t)
		var boss := str(eid) == "boss"
		GauntletUI.gem(self, r.position + Vector2(13, 13), 6.0, Color("e8483c") if boss else Color("8a8aa0"), 0.6 if picked else 0.0, _t)
		GauntletUI.text(self, r.position + Vector2(26, 18), b.text, 12, GauntletUI.GOLD_HI if picked else GauntletUI.TEXT)
		if picked:
			GauntletUI.text(self, r.position + Vector2(0, 18), "PICKED", 9, GauntletUI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8)

	var hints := "Z: choose fighter  -  Esc: Arena" if training_picker else "Z: add / remove  -  ^: move up  -  Esc: back"
	if _page_count() > 1:
		hints += "  -  PgUp / PgDn: roster"
	GauntletUI.text(self, Vector2(12, 350), hints, 11, Color("fff0c8"))
