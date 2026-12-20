class_name CharacterCreator
extends Control
## The Custom Hero screen (title menu -> "Custom Hero"): build your own player, then play the normal
## story as them. Only the player's look changes (map sprite, dialogue face, battle intro); nothing
## else in the game does.
##
## Left: the hero walking and turning, their face and their battle pose. Right: one row per part
## (Left/Right or the arrows change it). Enter on a row opens its colors below the list: ready-made
## swatches, plus Hue / Shade / Light buttons for any color at all. The looks and parts come from
## assets/avatar/parts.json (AvatarLook); the pictures are painted by AvatarPainter.

signal finished(look: Dictionary)
signal cancelled
## SAVE (only when there is a story to save to): keeps this look on your current story, no new game.
signal saved(look: Dictionary)

const PREVIEW := Rect2(14, 40, 228, 280)
const LIST := Rect2(252, 40, 374, 238)
const ROW_H := 16.0
const COLORS := Rect2(252, 282, 374, 38)
const SW := 11.0         # swatch size
const SW_PITCH := 13.0
const ADJ := ["hue", "sat", "val"]
const ADJ_NAME := {"hue": "HUE", "sat": "SHADE", "val": "LIGHT"}
const DIR_ROWS := [0, 2, 1, 3]   # down, left, up, right: the order the preview turns

var main: Node
var look: Dictionary = {}
var confirm_text := "START STORY"
var can_save := false               # a story exists: SAVE puts this look on it (main.save_custom_look)

var rows: Array[Button] = []        # one per slot
var swatches: Array[Button] = []    # the color strip of the selected row
var bottom: Array[Button] = []      # RANDOM, RESET, BACK, (SAVE,) START STORY: the story button is always last
var _slot_ids: Array = []
var _sel := 0
var _sw_meta: Array = []            # per swatch: [channel, "preset"|"hue"|"sat"|"val", hex]
var _walk: Texture2D
var _face: Texture2D
var _pose: Texture2D
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	if look.is_empty():
		look = AvatarLook.default_look()
	look = AvatarLook.clean(look)
	_rng.randomize()
	for s: Dictionary in AvatarLook.slots():
		_slot_ids.append(str(s["id"]))
	for i: int in _slot_ids.size():
		var b := GoldDialog.ghost(Button.new())
		b.name = "Row_" + str(_slot_ids[i])
		b.text = str(AvatarLook.slot(_slot_ids[i]).get("name", ""))
		b.position = Vector2(LIST.position.x + 4, LIST.position.y + 6 + i * ROW_H)
		b.size = Vector2(LIST.size.x - 8, ROW_H)
		b.focus_mode = Control.FOCUS_ALL
		var idx := i
		b.focus_entered.connect(func(): _select(idx))
		b.gui_input.connect(func(e: InputEvent): _row_input(idx, e))
		b.pressed.connect(func(): _open_colors(idx))
		add_child(b)
		rows.append(b)
	for i in rows.size():
		var b := rows[i]
		b.focus_neighbor_left = NodePath(".")
		b.focus_neighbor_right = NodePath(".")
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(rows[i - 1])
	var labels := ["RANDOM", "RESET", "BACK", confirm_text]
	var widths := [86.0, 78.0, 78.0, 124.0]
	if can_save:
		labels = ["RANDOM", "RESET", "BACK", "SAVE", "NEW STORY"]
		widths = [70.0, 60.0, 56.0, 76.0, 106.0]
	var x := LIST.position.x
	for i in labels.size():
		var b := GoldDialog.gold_button(str(labels[i]), Rect2(x, 326, widths[i], 26))
		b.name = "Btn_" + str(labels[i]).replace(" ", "_")
		b.add_theme_font_size_override("font_size", 13)
		add_child(b)
		bottom.append(b)
		x += widths[i] + 4
	bottom[0].pressed.connect(randomize_look)
	bottom[1].pressed.connect(reset_look)
	bottom[2].pressed.connect(func(): cancelled.emit())
	if can_save:
		bottom[3].pressed.connect(func(): saved.emit(AvatarLook.clean(look)))
	bottom[-1].pressed.connect(func(): finished.emit(AvatarLook.clean(look)))
	for i in bottom.size():
		var b := bottom[i]
		b.focus_neighbor_top = b.get_path_to(rows[-1])
		b.focus_neighbor_bottom = NodePath(".")
		if i > 0:
			b.focus_neighbor_left = b.get_path_to(bottom[i - 1])
		if i < bottom.size() - 1:
			b.focus_neighbor_right = b.get_path_to(bottom[i + 1])
	rows[-1].focus_neighbor_bottom = rows[-1].get_path_to(bottom[-1])
	rows[0].focus_neighbor_top = rows[0].get_path_to(bottom[-1])
	_refresh()
	rows[0].grab_focus()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		var f := get_viewport().gui_get_focus_owner()
		if f in swatches:
			rows[_sel].grab_focus()
		else:
			cancelled.emit()


# ------------------------------------------------------------------ changing the look

func change(slot_id: String, dir: int) -> void:
	AvatarLook.cycle(look, slot_id, dir)
	_sfx("menu_move")
	_refresh()


func set_channel(ch: String, c: Color) -> void:
	AvatarLook.set_color(look, ch, c)
	_refresh()


func randomize_look() -> void:
	look = AvatarLook.random_look(_rng)
	_sfx("menu_select")
	_build_swatches()
	_refresh()


func reset_look() -> void:
	look = AvatarLook.default_look()
	_sfx("menu_back")
	_build_swatches()
	_refresh()


func _refresh() -> void:
	_walk = AvatarPainter.texture(look, "walk")
	_face = AvatarPainter.texture(look, "portrait")
	_pose = AvatarPainter.texture(look, "summon")


func _sfx(n: String) -> void:
	if main != null and main.has_method("sfx"):
		main.call("sfx", n)


# ------------------------------------------------------------------ rows

func _select(i: int) -> void:
	if _sel != i or swatches.is_empty():
		_sel = i
		_build_swatches()


func _row_input(i: int, e: InputEvent) -> void:
	if e.is_action_pressed("ui_left", true):
		change(_slot_ids[i], -1)
		accept_event()
	elif e.is_action_pressed("ui_right", true):
		change(_slot_ids[i], 1)
		accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var x := (e as InputEventMouseButton).position.x
		var r := _arrow_rects(i)
		if x < r[0].end.x - rows[i].position.x + 4:
			change(_slot_ids[i], -1)
			accept_event()
		elif x > r[1].position.x - rows[i].position.x - 4:
			change(_slot_ids[i], 1)
			accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
		change(_slot_ids[i], -1)
		accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
		change(_slot_ids[i], 1)
		accept_event()


## [left arrow, right arrow] of a row, in screen space.
func _arrow_rects(i: int) -> Array:
	var y := LIST.position.y + 6 + i * ROW_H
	return [Rect2(LIST.position.x + 112, y + 2, 12, ROW_H - 4), Rect2(LIST.end.x - 92, y + 2, 12, ROW_H - 4)]


func _open_colors(i: int) -> void:
	_select(i)
	if not swatches.is_empty():
		swatches[0].grab_focus()
		_sfx("menu_select")


# ------------------------------------------------------------------ the color strip

func _channels_of(i: int) -> Array:
	return AvatarLook.slot(_slot_ids[i]).get("colors", [])


func _build_swatches() -> void:
	for b in swatches:
		b.queue_free()
	swatches.clear()
	_sw_meta.clear()
	var chans := _channels_of(_sel)
	var lines: Array = []
	for li: int in mini(chans.size(), 2):
		var ch := str(chans[li])
		var line: Array[Button] = []
		var y := COLORS.position.y + 4 + li * 17
		var x := COLORS.position.x + 82
		var pool := AvatarLook.presets(ch).slice(0, 14)
		for hex in pool:
			line.append(_swatch(Rect2(x, y, SW, SW), [ch, "preset", str(hex)]))
			x += SW_PITCH
		x = COLORS.end.x - 3 * 30
		for a in ADJ:
			line.append(_swatch(Rect2(x, y - 1, 28, SW + 2), [ch, a, ""]))
			x += 30
		lines.append(line)
	for li in lines.size():
		var line: Array = lines[li]
		for k in line.size():
			var b: Button = line[k]
			b.focus_neighbor_left = b.get_path_to(line[k - 1]) if k > 0 else NodePath(".")
			b.focus_neighbor_right = b.get_path_to(line[k + 1]) if k < line.size() - 1 else NodePath(".")
			var other: Array = lines[1 - li] if lines.size() > 1 else []
			if not other.is_empty():
				var j := mini(k, other.size() - 1)
				if li == 0:
					b.focus_neighbor_bottom = b.get_path_to(other[j])
				else:
					b.focus_neighbor_top = b.get_path_to(other[j])
			if li == 0:
				b.focus_neighbor_top = b.get_path_to(rows[_sel])
			if li == lines.size() - 1:
				b.focus_neighbor_bottom = b.get_path_to(bottom[-1])


func _swatch(r: Rect2, meta: Array) -> Button:
	var b := GoldDialog.ghost(Button.new())
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	var i := swatches.size()
	b.pressed.connect(func(): _use_swatch(i, 1))
	b.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			_use_swatch(i, -1)
			accept_event())
	add_child(b)
	swatches.append(b)
	_sw_meta.append(meta)
	return b


## A swatch sets its color; HUE / SHADE / LIGHT step the channel's color (dir -1 = right mouse button).
func _use_swatch(i: int, dir: int) -> void:
	var meta: Array = _sw_meta[i]
	var ch := str(meta[0])
	var kind := str(meta[1])
	if kind == "preset":
		set_channel(ch, Color.html(str(meta[2])))
		_sfx("menu_move")
		return
	var c := AvatarLook.color(look, ch)
	var h := c.h
	var s := c.s
	var v := c.v
	if kind == "hue":
		h = fposmod(h + dir / 24.0, 1.0)
		if s < 0.15:
			s = 0.5   # grey has no hue to turn: give it some color first
	elif kind == "sat":
		s = fposmod(s + dir * 0.125 + 0.0001, 1.125)
		s = clampf(s, 0.0, 1.0)
	else:
		v = fposmod(v + dir * 0.1 + 0.0001, 1.1)
		v = clampf(v, 0.08, 1.0)
	set_channel(ch, Color.from_hsv(h, s, v))
	_sfx("menu_move")


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	GauntletUI.backdrop(self, _t)
	GauntletUI.ribbon(self, Rect2(220, 6, 200, 24), "CUSTOM HERO", 15)
	_draw_preview()
	_draw_list()
	_draw_colors()


func _draw_preview() -> void:
	GauntletUI.plate(self, PREVIEW, 0.96, 0.2)
	# the hero walks on the spot and turns every couple of seconds
	var dir_i: int = DIR_ROWS[int(_t / 2.2) % 4]
	var step: int = [0, 1, 0, 2][int(_t * 6.0) % 4]
	var floor_y := PREVIEW.position.y + 236.0
	draw_set_transform(Vector2.ZERO)
	var sz := Vector2(32, 48) * 4.0
	var pos := Vector2(PREVIEW.position.x + 12, floor_y - sz.y)
	draw_rect(Rect2(pos.x + 18, floor_y - 10, sz.x - 36, 12), Color(0, 0, 0, 0.25))
	if _walk != null:
		draw_texture_rect_region(_walk, Rect2(pos, sz), Rect2(step * 32, dir_i * 48, 32, 48))
	# face
	var face_r := Rect2(PREVIEW.end.x - 80, PREVIEW.position.y + 12, 68, 68)
	draw_rect(face_r, GauntletUI.GOLD_LO)
	draw_rect(face_r.grow(-2), Color("2b3150"))
	if _face != null:
		draw_texture_rect(_face, face_r.grow(-2), false)
	# battle pose (from behind, raising the gauntlet), half size
	var pose_r := Rect2(PREVIEW.end.x - 86, PREVIEW.position.y + 100, 80, 80)
	draw_rect(pose_r, Color(0, 0, 0, 0.2))
	if _pose != null:
		var fr := int(_t * 1.5) % 4
		draw_texture_rect_region(_pose, pose_r, Rect2(fr * 160, 0, 160, 160))
	GauntletUI.text(self, Vector2(PREVIEW.position.x + 10, PREVIEW.end.y - 30), "Only your look changes.", 11, GauntletUI.TEXT_DIM)
	GauntletUI.text(self, Vector2(PREVIEW.position.x + 10, PREVIEW.end.y - 16), "The story stays the same.", 11, GauntletUI.TEXT_DIM)


func _draw_list() -> void:
	GauntletUI.plate(self, LIST, 0.96, 0.2)
	var focus := get_viewport().gui_get_focus_owner()
	for i: int in rows.size():
		var y := LIST.position.y + 6 + i * ROW_H
		var row_r := Rect2(LIST.position.x + 4, y, LIST.size.x - 8, ROW_H)
		var on := i == _sel
		if on:
			GauntletUI.selection(self, row_r, 1.0 if focus == rows[i] else 0.45, _t, focus == rows[i])
		var id := str(_slot_ids[i])
		GauntletUI.text(self, Vector2(row_r.position.x + 16, y + 13), str(AvatarLook.slot(id).get("name", id)), 12,
				GauntletUI.choice_text(on))
		var ar: Array = _arrow_rects(i)
		_arrow(ar[0], -1, on)
		_arrow(ar[1], 1, on)
		var opt := AvatarLook.option_name(id, str(look.get(id, "")))
		var mid := Rect2((ar[0] as Rect2).end.x + 2, y, (ar[1] as Rect2).position.x - (ar[0] as Rect2).end.x - 4, ROW_H)
		GauntletUI.text(self, Vector2(mid.position.x, y + 13), opt, 12, GauntletUI.TEXT if on else GauntletUI.TEXT_DIM,
				HORIZONTAL_ALIGNMENT_CENTER, mid.size.x)
		# the colors this row uses
		var cx := LIST.end.x - 74
		for ch in _channels_of(i):
			var r := Rect2(cx, y + 4, 10, 10)
			draw_rect(r.grow(1), Color("10121e"))
			draw_rect(r, AvatarLook.color(look, str(ch)))
			cx += 14


func _arrow(r: Rect2, dir: int, on: bool) -> void:
	var c := GauntletUI.GOLD_HI if on else GauntletUI.GOLD_LO
	var mid := r.get_center()
	var pts := PackedVector2Array([mid + Vector2(-3 * dir, -4), mid + Vector2(3 * dir, 0), mid + Vector2(-3 * dir, 4)])
	draw_colored_polygon(pts, c)


func _draw_colors() -> void:
	GauntletUI.plate(self, COLORS, 0.96, 0.1)
	var chans := _channels_of(_sel)
	if chans.is_empty():
		GauntletUI.text(self, Vector2(COLORS.position.x + 10, COLORS.position.y + 22), "This part uses the colors of the others.", 11, GauntletUI.TEXT_DIM)
		return
	var focus := get_viewport().gui_get_focus_owner()
	for li: int in mini(chans.size(), 2):
		var ch := str(chans[li])
		var y := COLORS.position.y + 4 + li * 17
		GauntletUI.text(self, Vector2(COLORS.position.x + 8, y + 10), AvatarLook.channel_name(ch), 11, GauntletUI.TEXT)
		var cur := AvatarLook.color(look, ch)
		draw_rect(Rect2(COLORS.position.x + 66, y, SW, SW).grow(1), Color("10121e"))
		draw_rect(Rect2(COLORS.position.x + 66, y, SW, SW), cur)
	for i in swatches.size():
		var b := swatches[i]
		var meta: Array = _sw_meta[i]
		var r := Rect2(b.position, b.size)
		var focused := focus == b
		if str(meta[1]) == "preset":
			var c := Color.html(str(meta[2]))
			var chosen := AvatarLook.color(look, str(meta[0])).to_html(false) == c.to_html(false)
			draw_rect(r.grow(2 if focused else 1), GauntletUI.GOLD_HI if focused else (GauntletUI.GOLD if chosen else Color("10121e")))
			draw_rect(r, c)
		else:
			draw_rect(r, GauntletUI.SELECT_FILL if focused else GauntletUI.PLATE_HI)
			draw_rect(r, GauntletUI.GOLD_HI if focused else GauntletUI.GOLD_LO, false, 1.0)
			GauntletUI.text(self, Vector2(r.position.x, r.position.y + 10), str(ADJ_NAME[str(meta[1])]), 8,
					GauntletUI.SELECT_TEXT if focused else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
