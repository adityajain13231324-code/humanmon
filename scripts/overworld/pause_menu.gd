class_name PauseMenu
extends Control
## The Story Mode menu (Esc while walking). Drawn at 640x360.
## Main list: TEAM, BAG, SAVE, OPTIONS, TITLE, CLOSE. TEAM and BAG open their own pages.
## Keys: Up/Down + Z, Esc/X goes back. Mouse: point and click, right click goes back.
## `await menu.finished` gives "" (closed) or "title" (the player chose to go back to the title screen).

signal finished(result: String)

const ITEMS := ["TEAM", "BAG", "SAVE", "OPTIONS", "TITLE", "CLOSE"]
const ICON_COLORS := [Color("e05050"), Color("d89a1c"), Color("4a90d8"), Color("7a8494"), Color("8a58c0"), Color("5a6474")]
const LIST := Rect2(474, 10, 156, 214)
const INFO := Rect2(10, 10, 262, 86)
const INK := Color("343444")
const GOLD := Color("d8a020")
const ITEM_H := 32.0

var main: Node
var ow: Node                 # the OverworldScreen (for its save)
var story: Dictionary
var page := "main"           # main, team, bag, confirm_title, confirm_save
var index := 0
var _sub := 0                # cursor on the team / bag / yes-no page
var _font: Font
var _t := 0.0
var _slide := 0.0            # 0 -> 1 when opening
var _toast := ""
var _toast_t := 0.0
var _opened_frame := 0
var _sprites: Array = []
var _settings_open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	_opened_frame = Engine.get_process_frames()
	main.call("sfx", "menu_open")
	main.call("sfx", "menu_select")
	var tw := create_tween()
	tw.tween_property(self, "_slide", 1.0, 0.0 if _reduced() else 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _process(delta: float) -> void:
	_t += delta
	if _toast_t > 0.0:
		_toast_t -= delta
	queue_redraw()


# ================================================================== input

func _input(event: InputEvent) -> void:
	if _settings_open or not is_visible_in_tree() or Engine.get_process_frames() == _opened_frame:
		return
	if event is InputEventMouseMotion:
		var i := _hit(event.position)
		if i >= 0 and i != _cursor():
			_set_cursor(i)
			main.call("sfx", "menu_move")
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_back()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var i := _hit(event.position)
			if i >= 0:
				_set_cursor(i)
				_accept()
			elif page in ["team", "bag"]:
				_back()
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_up", true):
		_move(-1)
	elif event.is_action_pressed("ui_down", true):
		_move(1)
	elif event.is_action_pressed("ui_left", true) and page.begins_with("confirm"):
		_move(-1)
	elif event.is_action_pressed("ui_right", true) and page.begins_with("confirm"):
		_move(1)
	elif event.is_action_pressed("ui_accept"):
		_accept()
	elif event.is_action_pressed("ui_cancel"):
		_back()


func _count() -> int:
	match page:
		"main":
			return ITEMS.size()
		"team":
			return maxi(1, _party().size())
		"bag":
			return maxi(1, _bag_ids().size())
	return 2


func _cursor() -> int:
	return index if page == "main" else _sub


func _set_cursor(i: int) -> void:
	if page == "main":
		index = i
	else:
		_sub = i


func _move(d: int) -> void:
	var n := _count()
	_set_cursor((_cursor() + d + n) % n)
	main.call("sfx", "menu_move")


func _accept() -> void:
	match page:
		"main":
			main.call("sfx", "menu_select")
			match ITEMS[index]:
				"TEAM":
					_open_page("team")
				"BAG":
					main.call("sfx", "bag_open")
					_open_page("bag")
				"SAVE":
					page = "confirm_save"
					_sub = 0
				"OPTIONS":
					_open_settings()
				"TITLE":
					page = "confirm_title"
					_sub = 1
				"CLOSE":
					_close("")
		"team", "bag":
			_back()
		"confirm_save":
			if _sub == 0:
				ow.call("_save")
				main.call("sfx", "save")
				main.call("jingle", "save_jingle")
				_toast = "Your progress was saved!"
				_toast_t = 2.2
			else:
				main.call("sfx", "menu_select")
			page = "main"
		"confirm_title":
			main.call("sfx", "menu_select")
			if _sub == 0:
				_close("title")
			else:
				page = "main"


func _back() -> void:
	main.call("sfx", "menu_back")
	if page == "main":
		_close("")
	else:
		_clear_sprites()
		page = "main"


func _close(result: String) -> void:
	main.call("sfx", "menu_close")
	_clear_sprites()
	finished.emit(result)
	queue_free()


func _open_settings() -> void:
	_settings_open = true
	var scr: SettingsScreen = main.call("open_settings", null)
	await scr.closed
	_settings_open = false
	_opened_frame = Engine.get_process_frames()


func _open_page(p: String) -> void:
	page = p
	_sub = 0
	_clear_sprites()
	if p == "team":
		var content: ContentDB = main.get("content")
		var party := _party()
		for i in party.size():
			var d: CharacterDef = content.characters[str(party[i])]
			if d.sheet != "" and ResourceLoader.exists(d.sheet):
				var fs := FighterSprite.new()
				fs.set_sheet(load(d.sheet))
				fs.stretch_mode = TextureRect.STRETCH_SCALE
				fs.size = Vector2(96, 96)
				fs.position = _team_card(i).position + Vector2(6, -6)
				add_child(fs)
				fs.play("idle")
				_sprites.append(fs)


func _clear_sprites() -> void:
	for s in _sprites:
		if is_instance_valid(s):
			(s as Node).queue_free()
	_sprites.clear()


## Which entry is under the mouse on the current page (-1 = none).
func _hit(p: Vector2) -> int:
	var local := get_global_transform_with_canvas().affine_inverse() * p
	match page:
		"main":
			for i in ITEMS.size():
				if _item_rect(i).has_point(local):
					return i
		"team":
			for i in _party().size():
				if _team_card(i).has_point(local):
					return i
		"bag":
			for i in _bag_ids().size():
				if _bag_row(i).has_point(local):
					return i
		_:
			for i in 2:
				if _yes_no_rect(i).has_point(local):
					return i
	return -1


# ================================================================== data

func _party() -> Array:
	return story.get("party", [])


func _bag_ids() -> Array:
	return (story.get("bag", {}) as Dictionary).keys()


# ================================================================== layout

func _item_rect(i: int) -> Rect2:
	var off := (1.0 - _slide) * 180.0
	return Rect2(LIST.position.x + 8 + off, LIST.position.y + 10 + i * ITEM_H, LIST.size.x - 16, ITEM_H - 4)


func _team_card(i: int) -> Rect2:
	return Rect2(28, 52 + i * 98, 584, 90)


func _bag_row(i: int) -> Rect2:
	return Rect2(36, 62 + i * 28, 280, 24)


func _yes_no_rect(i: int) -> Rect2:
	return Rect2(392 + i * 80, 262 - 44, 70, 30)


# ================================================================== drawing

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.04, 0.05, 0.10, 0.30 * _slide if page == "main" or page.begins_with("confirm") else 0.6))
	match page:
		"team":
			_draw_team()
		"bag":
			_draw_bag()
		_:
			_draw_main()
			if page.begins_with("confirm"):
				_draw_confirm()
	if _toast_t > 0.0:
		var a := clampf(_toast_t * 2.0, 0.0, 1.0)
		var r := Rect2(170, 300, 300, 34)
		_panel(r, Color(1, 1, 1, a), Color(0.29, 0.35, 0.44, a))
		draw_string(_font, r.position + Vector2(0, 22), _toast, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Color(INK, a))


func _panel(r: Rect2, bg := Color("f8f8f4"), border := Color("4a5870")) -> void:
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.22 * bg.a))
	draw_rect(r, bg)
	draw_rect(r, border, false, 3.0)
	draw_rect(r.grow(-5), Color(0.66, 0.77, 0.86, bg.a), false, 2.0)


func _header(r: Rect2, title: String, hint: String) -> void:
	var head := Rect2(r.position + Vector2(6, 6), Vector2(r.size.x - 12, 28))
	draw_rect(head, Color("4a5870"))
	draw_rect(Rect2(head.position + Vector2(0, head.size.y - 3), Vector2(head.size.x, 3)), Color("2c3444"))
	draw_string(_font, head.position + Vector2(12, 20), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("f8f8f8"))
	draw_string(_font, head.position + Vector2(0, 19), hint, HORIZONTAL_ALIGNMENT_RIGHT, head.size.x - 12, 11, Color("c8d4e4"))


func _draw_main() -> void:
	# the player card: name, day, time and weather
	var off := (1.0 - _slide) * -300.0
	var info := Rect2(INFO.position + Vector2(off, 0), INFO.size)
	_panel(info)
	var st: Dictionary = main.get("settings")
	var minute := WorldTime.now(story, st)
	var w := WorldTime.weather(story, st)
	draw_string(_font, info.position + Vector2(16, 30), str(story.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
	draw_string(_font, info.position + Vector2(16, 52), "Day %d    %s" % [int(story.get("day", 1)), WorldTime.clock_text(minute)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("4a5870"))
	var dark := WorldTime.night_amount(minute) > 0.5
	OverworldHud.weather_icon(self, info.position + Vector2(info.size.x - 34, 26), w, _t, 1.0, dark)
	draw_string(_font, info.position + Vector2(16, 72), "%s   -   %s" % [WorldTime.weather_name(w, dark), _team_summary()], HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 30, 12, Color("6a7080"))
	# the list
	var list := Rect2(LIST.position + Vector2((1.0 - _slide) * 180.0, 0), LIST.size)
	_panel(list)
	for i in ITEMS.size():
		var r := _item_rect(i)
		var sel := i == index and page == "main"
		if sel:
			draw_rect(r, Color("fff4cc"))
			draw_rect(r, GOLD.lerp(Color("f0c040"), 0.5 + 0.5 * sin(_t * 5.0)), false, 2.0)
		var ic := r.position + Vector2(16, r.size.y * 0.5)
		draw_circle(ic + Vector2(1, 1), 8, Color(0, 0, 0, 0.2))
		draw_circle(ic, 8, ICON_COLORS[i])
		draw_circle(ic + Vector2(-2.5, -2.5), 3, Color(1, 1, 1, 0.55))
		draw_string(_font, r.position + Vector2(32, 20), ITEMS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
		if sel:
			draw_string(_font, r.position + Vector2(0, 20), ">", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 16, Color("d84838"))
	var hint := "Arrows/mouse: choose    Z/click: open    Esc: close"
	draw_string(_font, Vector2(0, 352), hint, HORIZONTAL_ALIGNMENT_CENTER, 640, 11, Color(1, 1, 1, 0.75 * _slide))


func _team_summary() -> String:
	var party := _party()
	if party.is_empty():
		return "No partner yet"
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.characters[str(party[0])]
	return "%s Lv%d" % [d.name, Progression.level_of(story, str(party[0]))]


func _draw_confirm() -> void:
	var r := Rect2(300, 196, 330, 120)
	_panel(r)
	var q := "Save your progress?" if page == "confirm_save" else "Go back to the title screen?"
	draw_string(_font, r.position + Vector2(18, 30), q, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30, 16, INK)
	if page == "confirm_title":
		draw_string(_font, r.position + Vector2(18, 50), "Your progress is saved first.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("6a7080"))
	for i in 2:
		var b := _yes_no_rect(i)
		var sel := i == _sub
		draw_rect(b, Color("fff4cc") if sel else Color("eef0f4"))
		draw_rect(b, GOLD if sel else Color("8890a0"), false, 2.0)
		draw_string(_font, b.position + Vector2(0, 21), ["YES", "NO"][i], HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 16, INK)


func _draw_team() -> void:
	var r := Rect2(16, 10, 608, 340)
	_panel(r)
	_header(r, "TEAM", "Esc / click: back")
	var party := _party()
	if party.is_empty():
		draw_string(_font, Vector2(0, 180), "You don't have a partner yet. Professor Hale might know something...", HORIZONTAL_ALIGNMENT_CENTER, 640, 15, INK)
		return
	var content: ContentDB = main.get("content")
	for i in party.size():
		var id := str(party[i])
		var d: CharacterDef = content.characters[id]
		var card := _team_card(i)
		var sel := i == _sub
		draw_rect(card, Color("fffaf0") if sel else Color("f0f2f6"))
		draw_rect(card, GOLD if sel else Color("b8c0cc"), false, 2.0)
		var sc := Stones.color(d.stone)
		draw_rect(Rect2(card.position, Vector2(6, card.size.y)), sc)
		var lv := Progression.level_of(story, id)
		var max_hp := Progression.grow(d.hp, lv)
		var hp := clampi(int((story.get("hp", {}) as Dictionary).get(id, max_hp)), 0, max_hp)
		var rec: Dictionary = (story.get("humanmons", {}) as Dictionary).get(id, {})
		var x := card.position.x + 116
		draw_string(_font, Vector2(x, card.position.y + 22), d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
		draw_string(_font, Vector2(x + 190, card.position.y + 22), "Lv %d" % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
		# stone tag
		var tag := Rect2(x + 226, card.position.y + 8, 92, 18)
		draw_rect(tag, sc)
		draw_string(_font, tag.position + Vector2(0, 14), Stones.display_name(d.stone).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 12,
			Color("202028") if UIKit.DARK_TEXT_STONES.has(d.stone) else Color.WHITE)
		# HP and XP bars
		_bar(Vector2(x, card.position.y + 34), 220, float(hp) / float(maxi(1, max_hp)), "HP", "%d / %d" % [hp, max_hp], true)
		var need := Progression.xp_to_next(lv)
		var xpk: float = 1.0 if lv >= Progression.MAX_LEVEL else float(int(rec.get("xp", 0))) / float(maxi(1, need))
		_bar(Vector2(x, card.position.y + 54), 220, xpk, "XP", "MAX" if lv >= Progression.MAX_LEVEL else "%d / %d" % [int(rec.get("xp", 0)), need], false)
		# moves, 2 x 2
		var moves := Progression.moves_at(d, lv)
		for m in moves.size():
			var mv := content.get_move(moves[m])
			var mr := Rect2(x + 226 + (m % 2) * 116, card.position.y + 32 + (m / 2) * 24, 110, 20)
			draw_rect(mr, Color("ffffff"))
			draw_rect(Rect2(mr.position, Vector2(5, mr.size.y)), Stones.color(mv.stone))
			draw_rect(mr, Color("c0c6d0"), false, 1.0)
			draw_string(_font, mr.position + Vector2(10, 15), mv.name, HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 12, 12, INK)


func _bar(p: Vector2, w: float, k: float, label: String, txt: String, hp: bool) -> void:
	draw_string(_font, p + Vector2(0, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("6a7080"))
	var r := Rect2(p + Vector2(26, 3), Vector2(w - 26 - 70, 10))
	draw_rect(r, Color("2c3444"))
	var fill := Color("48c060")
	if hp:
		fill = Color("48c060") if k > 0.5 else (Color("e0b030") if k > 0.2 else Color("e05040"))
	else:
		fill = Color("4a90d8")
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clampf(k, 0.0, 1.0), r.size.y - 2)), fill)
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clampf(k, 0.0, 1.0), 2)), Color(1, 1, 1, 0.35))
	draw_string(_font, Vector2(r.end.x + 6, p.y + 13), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)


func _draw_bag() -> void:
	var r := Rect2(16, 10, 608, 340)
	_panel(r)
	_header(r, "BAG", "Items are used in battle from ITEMS    Esc: back")
	var ids := _bag_ids()
	var bag: Dictionary = story.get("bag", {})
	if ids.is_empty():
		draw_string(_font, Vector2(0, 180), "Your bag is empty.", HORIZONTAL_ALIGNMENT_CENTER, 640, 16, INK)
		return
	var content: ContentDB = main.get("content")
	for i in ids.size():
		var row := _bag_row(i)
		var sel := i == _sub
		if sel:
			draw_rect(row, Color("fff4cc"))
			draw_rect(row, GOLD, false, 2.0)
		var it: ItemDef = content.get_item(str(ids[i]))
		draw_circle(row.position + Vector2(14, 12), 6, Color("e05050") if it.kind == "heal" else (Color("d8a020") if it.kind == "revive" else Color("4a90d8")))
		draw_string(_font, row.position + Vector2(28, 17), it.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
		draw_string(_font, row.position + Vector2(0, 17), "x%d" % int(bag[ids[i]]), HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 8, 15, INK)
	var it2: ItemDef = content.get_item(str(ids[clampi(_sub, 0, ids.size() - 1)]))
	var box := Rect2(336, 62, 268, 120)
	draw_rect(box, Color("eef2f6"))
	draw_rect(box, Color("b8c0cc"), false, 2.0)
	draw_string(_font, box.position + Vector2(12, 24), it2.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
	draw_multiline_string(_font, box.position + Vector2(12, 48), it2.description, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 24, 13, -1, Color("4a5870"))
