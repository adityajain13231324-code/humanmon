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
const ROW_GAP := 24.0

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
var _bg: Texture2D
var _t := 0.0
var _hl := Rect2()
var _shown_id := ""
var _sprite: FighterSprite
var _sprite_k := 0.0


func _ready() -> void:
	var content: ContentDB = main.get("content")
	var choice: Dictionary = main.get("arena_choice")
	party = (choice["party"] as Array).duplicate()
	encounter_id = str(choice["encounter"])
	if ResourceLoader.exists(BG_PATH):
		_bg = load(BG_PATH)

	var back := GoldDialog.gold_button("Back (Esc)", Rect2(536, 8, 94, 24))
	back.pressed.connect(func(): main.call("show_launch"))
	add_child(back)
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

	# ---- team (left)
	var i := 0
	for id in ContentDB.ROSTER:
		var d: CharacterDef = content.get_character(id)
		if d == null:
			continue
		var y := ROW_Y + i * ROW_GAP
		var b := GoldDialog.ghost(Button.new())
		b.position = Vector2(LEFT.position.x + 8, y)
		b.size = Vector2(204, ROW_GAP - 2)
		b.pressed.connect(_toggle.bind(id))
		b.focus_entered.connect(_show_char.bind(id))
		b.mouse_entered.connect(_show_char.bind(id))
		b.set_meta("id", id)
		add_child(b)
		var up := GoldDialog.ghost(Button.new())
		up.text = "^"
		up.position = Vector2(LEFT.position.x + 218, y)
		up.size = Vector2(24, ROW_GAP - 2)
		up.tooltip_text = "Move up in the order"
		up.pressed.connect(_move_up.bind(id))
		add_child(up)
		_rows.append({"id": id, "main": b, "up": up})
		i += 1
	_char_desc = GoldDialog.label("", Rect2(MID.position.x + 10, 222, MID.size.x - 20, 100), 11)
	_char_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_char_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_char_desc.add_theme_constant_override("outline_size", 2)
	add_child(_char_desc)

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
	_start = GoldDialog.gold_button("START BATTLE", Rect2(RIGHT.position.x + 10, 284, RIGHT.size.x - 20, 34))
	_start.add_theme_font_size_override("font_size", 16)
	_start.pressed.connect(_on_start)
	add_child(_start)

	_reset = GoldDialog.gold_button("Reset levels", Rect2(520, 327, 110, 22))
	_reset.add_theme_font_size_override("font_size", 11)
	_reset.tooltip_text = "Start again from level 1 (asks twice)"
	_reset.pressed.connect(_on_reset)
	add_child(_reset)
	_refresh()
	_start.grab_focus()
	if not party.is_empty():
		_show_char(str(party[0]))


func _toggle(id: String) -> void:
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
	_refresh()


func _level(id: String) -> int:
	return Progression.level_of(main.get("progress"), id)


func _xp_k(id: String) -> float:
	var lv := _level(id)
	if lv >= Progression.MAX_LEVEL:
		return 1.0
	var rec: Dictionary = ((main.get("progress") as Dictionary).get("humanmons", {}) as Dictionary).get(id, {})
	return clampf(float(rec.get("xp", 0)) / maxf(1.0, float(Progression.xp_to_next(lv))), 0.0, 1.0)


func _show_char(id: String) -> void:
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.get_character(id)
	var lv := _level(id)
	var names: Array = []
	for i in d.moves.size():
		var nm := content.get_move(d.moves[i]).name
		names.append(nm if lv >= d.move_level(i) else "%s (Lv%d)" % [nm, d.move_level(i)])
	_char_desc.text = "%s\nMoves: %s" % [d.description, ", ".join(names)]
	if id != _shown_id:
		_shown_id = id
		if _sprite != null and is_instance_valid(_sprite):
			_sprite.queue_free()
		_sprite = null
		if d.sheet != "" and ResourceLoader.exists(d.sheet):
			_sprite = FighterSprite.new()
			_sprite.set_sheet(load(d.sheet))
			_sprite.size = Vector2(112, 112)
			_sprite.position = Vector2(MID.get_center().x - 56, 52)
			_sprite.still_idle = bool((main.get("settings") as Dictionary).get("reduced_motion", false))
			add_child(_sprite)
			_sprite.play("idle")
			_sprite_k = 0.0


func _show_enc(eid: String) -> void:
	var lv := Progression.arena_enemy_level(main.get("progress"), party)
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
		b.text = ("#%d  %s  Lv%d" % [i + 1, d.name, _level(id)]) if i >= 0 else ("--  %s  Lv%d" % [d.name, _level(id)])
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
	queue_redraw()


func _on_start() -> void:
	if party.is_empty() or encounter_id == "":
		return
	main.call("start_battle", party, encounter_id)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.call("show_launch")


func _process(delta: float) -> void:
	_t += delta
	_sprite_k = minf(1.0, _sprite_k + delta * 5.0)
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.modulate.a = _sprite_k
		_sprite.position.y = 52 + (1.0 - _sprite_k) * 10.0
	var fo := get_viewport().gui_get_focus_owner()
	if fo is Button and (fo as Button).flat and fo.get_parent() == self:
		var target := Rect2((fo as Control).position, (fo as Control).size)
		_hl = target if _hl.size == Vector2.ZERO or absf(_hl.position.x - target.position.x) > 120 else Rect2(_hl.position.lerp(target.position, minf(1.0, delta * 18.0)), target.size)
	else:
		_hl = Rect2()
	queue_redraw()


func _draw() -> void:
	var content: ContentDB = main.get("content")
	if _bg != null:
		draw_texture_rect(_bg, Rect2(0, 0, 640, 360), false)
	GauntletUI.backdrop(self, _t, 0.85)
	GauntletUI.ribbon(self, Rect2(230, 6, 180, 26), "TEST ARENA", 15)

	# ---- left: your team
	GauntletUI.plate(self, LEFT, 0.95)
	GauntletUI.text(self, LEFT.position + Vector2(12, 20), "1. YOUR TEAM", 14, GauntletUI.GOLD_HI)
	GauntletUI.text(self, LEFT.position + Vector2(12, 20), "#1 fights first", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, LEFT.size.x - 24)
	for s in 6:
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
		var id := str(r["id"])
		var d: CharacterDef = content.get_character(id)
		var idx := party.find(id)
		var y := b.position.y + 15
		var a := 1.0 if idx >= 0 else 0.55
		GauntletUI.gem(self, b.position + Vector2(10, 11), 6.0, Stones.color(d.stone), 0.3 if idx >= 0 else 0.0, _t, a)
		GauntletUI.text(self, Vector2(b.position.x + 22, y), ("#%d" % (idx + 1)) if idx >= 0 else "--", 11, GauntletUI.GOLD_HI if idx >= 0 else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		GauntletUI.text(self, Vector2(b.position.x + 46, y), d.name, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		GauntletUI.text(self, Vector2(b.position.x, y), "Lv%d" % _level(id), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - 4, a)

	for r in _rows:
		var up: Button = r["up"]
		var ur := Rect2(up.position, up.size).grow(-2)
		var on := not up.disabled
		draw_rect(ur, Color(GauntletUI.PLATE_HI, 0.9 if on else 0.35))
		draw_rect(ur, Color(GauntletUI.GOLD_LO, 1.0 if on else 0.3), false, 1.0)
		var c := ur.get_center()
		var col := GauntletUI.GOLD_HI if on else Color(GauntletUI.TEXT_DIM, 0.35)
		draw_polyline(PackedVector2Array([c + Vector2(-5, 3), c + Vector2(0, -3), c + Vector2(5, 3)]), col, 2.0)

	# ---- middle: the Humanmon under the cursor
	GauntletUI.plate(self, MID, 0.95)
	draw_set_transform(Vector2(MID.get_center().x, 160), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 48.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	if _shown_id != "":
		var d: CharacterDef = content.get_character(_shown_id)
		if _sprite == null:
			GauntletUI.gem(self, Vector2(MID.get_center().x, 108), 30.0, Stones.color(d.stone), 0.5, _t)
		GauntletUI.text(self, Vector2(MID.position.x, 184), d.name, 15, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, MID.size.x)
		GauntletUI.text(self, Vector2(MID.position.x + 12, 202), "Lv%d" % _level(_shown_id), 12, GauntletUI.TEXT)
		GauntletUI.stone_badge(self, Vector2(MID.end.x - 70, 191), d.stone)
		GauntletUI.bar(self, Rect2(MID.position.x + 12, 208, MID.size.x - 24, 5), _xp_k(_shown_id), -1.0, GauntletUI.XP)

	# ---- right: the fights
	GauntletUI.plate(self, RIGHT, 0.95)
	GauntletUI.text(self, RIGHT.position + Vector2(12, 20), "2. PICK A FIGHT", 14, GauntletUI.GOLD_HI)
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

	GauntletUI.text(self, Vector2(12, 350), "Z: add / remove a Humanmon   -   ^: move up   -   Esc: back", 11, Color("fff0c8"))
