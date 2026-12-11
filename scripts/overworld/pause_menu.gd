class_name PauseMenu
extends Control
## The Story Mode menu (Esc while walking), built around the Gauntlet. Drawn at 640x360.
## Story field menu; SAVE/LOAD use the shared checkpoint panel.
## GAUNTLET: the six sockets hold your six Humanmons (the big centre stone leads). Pick two to swap them.
## BAG: pockets (MEDICINE / KEY ITEMS); potions can be used here on a Humanmon in the Gauntlet.
## Keys: arrows + Z, Esc/X goes back. Mouse: point and click, right click goes back.
## `await menu.finished` gives "" (closed) or "title" (the player chose to go back to the title screen).

signal finished(result: String)

const ITEMS := ["TEAM", "JOURNAL", "BAG", "DEX", "SAVE", "OPTIONS", "TITLE", "LOAD", "CLOSE"]
const LABELS := ["GAUNTLET", "JOURNAL", "BAG", "HUMANDEX", "SAVE GAME", "OPTIONS", "TITLE", "LOAD GAME", "CLOSE"]
const SUBS := ["Your six stones", "What to do next", "Items you carry", "Story field notes", "Create a manual checkpoint", "Sound, text, display", "Back to the start", "Resume a checkpoint", "Back to the field"]
const ICONS := [Color("f0c040"), Color("e8d8a0"), Color("f09430"), Color("52bcbc"), Color("3c88e8"), Color("8a94a8"), Color("a050e0"), Color("559eae"), Color("58607a")]
const LIST := Rect2(416, 18, 210, 308)
const ROW_H := 29.0
const JOURNAL := preload("res://scripts/overworld/humandex_screen.gd")
const STORY_JOURNAL := preload("res://scripts/overworld/journal_screen.gd")
const WORLD_MAP := preload("res://scripts/overworld/world_map_screen.gd")
const POCKETS := ["SUPPLIES", "STONES", "KEY ITEMS"]
const BAG_ROWS := 6
const BAG_ACTION := Rect2(356, 286, 270, 44)

var main: Node
var ow: Node                 # the OverworldScreen (for its save)
var story: Dictionary
var page := "main"           # main, team, bag, bag_target, confirm_title
var index := 0
var _sub := 0                # cursor on the team / bag / yes-no page
var _pocket := 0
var _team_action := 0
const TEAM_ACTIONS := ["SUMMARY", "SWITCH ORDER", "CANCEL"]
var _swap_from := -1         # team page: the socket picked up for a swap
var _use_item := ""          # bag_target: the item being used
var _t := 0.0
var _slide := 0.0            # 0 -> 1 when opening
var _page_k := 1.0           # 0 -> 1 when a page opens (slides its panels in)
var _hl := Vector2.ZERO      # the smooth highlight position on the main list
var _toast := ""
var _toast_t := 0.0
var _opened_frame := 0
var _sprites: Array = []
var _sprite_for := ""
var _settings_open := false
var _journal_open := false
var _slots_open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_opened_frame = Engine.get_process_frames()
	main.call("sfx", "gauntlet_open")
	_hl = _item_rect(0).position
	var tw := create_tween()
	tw.tween_property(self, "_slide", 1.0, 0.0 if _reduced() else 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _process(delta: float) -> void:
	_t += delta
	if _toast_t > 0.0:
		_toast_t -= delta
	var target := _item_rect(index).position
	_hl = target if _reduced() else _hl.lerp(target, minf(1.0, delta * 18.0))
	if page in ["team", "team_actions", "summary", "bag_target"]:
		_sync_sprite()
	queue_redraw()


# ================================================================== input

func _input(event: InputEvent) -> void:
	if _settings_open or _journal_open or _slots_open or not is_visible_in_tree() or Engine.get_process_frames() == _opened_frame:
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
			if page == "bag":
				var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
				if BAG_ACTION.has_point(local) and _bag_can_use():
					_bag_use()
					return
				var tab := _tab_hit(local)
				if tab >= 0:
					_set_pocket(tab)
					return
			var i := _hit(event.position)
			if i >= 0:
				_set_cursor(i)
				_accept()
			elif page == "team":
				_back()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_move(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_move(1)
		return
	if event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_up", true):
		_nav(Vector2i(0, -1))
	elif event.is_action_pressed("ui_down", true):
		_nav(Vector2i(0, 1))
	elif event.is_action_pressed("ui_left", true):
		_nav(Vector2i(-1, 0))
	elif event.is_action_pressed("ui_right", true):
		_nav(Vector2i(1, 0))
	elif event.is_action_pressed("ui_accept"):
		_accept()
	elif event.is_action_pressed("ui_cancel") or (page == "main" and event.is_action_pressed("field_menu")):
		_back()


func _nav(d: Vector2i) -> void:
	match page:
		"main":
			if d.y != 0:
				_move(d.y)
		"summary":
			if d.x != 0:
				_move(d.x)
		"team", "bag_target":
			# the six sockets: 1..4 knuckles across the top, 5 thumb, 0 centre
			var grid := {0: [5, 0, 0, 1], 1: [5, 2, 0, 1], 2: [1, 3, 0, 2], 3: [2, 4, 0, 3], 4: [3, 4, 0, 4], 5: [5, 0, 5, 1]}
			var g: Array = grid[_sub]
			var nxt: int = _sub
			if d.x < 0:
				nxt = g[0]
			elif d.x > 0:
				nxt = g[1]
			elif d.y > 0:
				nxt = g[2]
			elif d.y < 0:
				nxt = g[3]
			if nxt != _sub:
				_sub = nxt
				main.call("sfx", "menu_move")
		"bag":
			if d.x != 0:
				_set_pocket((_pocket + d.x + POCKETS.size()) % POCKETS.size())
			elif d.y != 0:
				_move(d.y)
		_:
			if d.x != 0:
				_move(d.x)
			elif d.y != 0:
				_move(d.y)


func _set_pocket(p: int) -> void:
	if p == _pocket:
		return
	_pocket = p
	_toast_t = 0.0
	_sub = 0
	_page_k = 0.0
	create_tween().tween_property(self, "_page_k", 1.0, 0.0 if _reduced() else 0.18)
	main.call("sfx", "pocket_switch")


func _count() -> int:
	match page:
		"main":
			return ITEMS.size()
		"team", "bag_target":
			return 6
		"team_actions":
			return TEAM_ACTIONS.size()
		"summary":
			return maxi(1, _party().size())
		"bag":
			return maxi(1, _pocket_items().size())
	return 2


func _cursor() -> int:
	return index if page == "main" else (_team_action if page == "team_actions" else _sub)


func _set_cursor(i: int) -> void:
	if page == "main":
		index = i
	elif page == "team_actions":
		_team_action = i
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
				"JOURNAL":
					_open_story_journal()
				"DEX":
					_open_journal()
				"SAVE":
					_open_slots("save")
				"LOAD":
					_open_slots("load")
				"OPTIONS":
					_open_settings()
				"TITLE":
					page = "confirm_title"
					_sub = 1
				"CLOSE":
					_close("")
		"team":
			_team_pick()
		"team_actions":
			_confirm_team_action()
		"bag":
			_bag_use()
		"bag_target":
			_bag_apply()
		"confirm_title":
			main.call("sfx", "menu_select")
			if _sub == 0 and _save_progress():
				_close("title")
			else:
				page = "main"


func _save_progress() -> bool:
	if str(ow.call("_save")).is_empty():
		return true
	main.call("sfx", "error")
	_show_toast("Couldn't save. Try again.")
	return false


func _back() -> void:
	main.call("sfx", "menu_back")
	match page:
		"main":
			_close("")
		"team_actions", "summary":
			_clear_sprites()
			page = "team"
		"team":
			if _swap_from >= 0:
				_swap_from = -1
				return
			_clear_sprites()
			page = "main"
		"bag_target":
			_clear_sprites()
			page = "bag"
			_sub = maxi(0, _pocket_items().find(_use_item))
		_:
			_clear_sprites()
			page = "main"


func _close(result: String) -> void:
	main.call("sfx", "menu_close")
	_clear_sprites()
	finished.emit(result)
	queue_free()


func _open_journal() -> void:
	_journal_open = true
	var journal := JOURNAL.new()
	journal.main = main
	journal.story = story
	add_child(journal)
	await journal.closed
	_journal_open = false
	_opened_frame = Engine.get_process_frames()


func _open_story_journal() -> void:
	_journal_open = true
	var screen: Control = STORY_JOURNAL.new()
	screen.main = main
	screen.story = story
	add_child(screen)
	await screen.closed
	_journal_open = false
	_opened_frame = Engine.get_process_frames()


func _open_world_map() -> void:
	_journal_open = true
	var screen: Control = WORLD_MAP.new()
	screen.main = main
	screen.story = story
	add_child(screen)
	await screen.closed
	_journal_open = false
	_opened_frame = Engine.get_process_frames()


func _open_settings() -> void:
	_settings_open = true
	var scr: SettingsScreen = main.call("open_settings", null)
	await scr.closed
	_settings_open = false
	_opened_frame = Engine.get_process_frames()


func _open_slots(mode: String) -> void:
	_slots_open = true
	var panel: SaveSlotsScreen = main.call("open_story_slots", mode)
	await panel.closed
	_slots_open = false
	_opened_frame = Engine.get_process_frames()


func _open_page(p: String) -> void:
	page = p
	_sub = 0
	_swap_from = -1
	_page_k = 0.0
	create_tween().tween_property(self, "_page_k", 1.0, 0.0 if _reduced() else 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_clear_sprites()
	if p == "team":
		_sync_sprite()


func _show_toast(s: String) -> void:
	_toast = s
	_toast_t = 2.2


# ================================================================== team (the Gauntlet)

func _team_pick() -> void:
	var party := _party()
	if _sub >= party.size():
		main.call("sfx", "error")
		return
	if _swap_from < 0:
		page = "team_actions"
		_team_action = 0
		main.call("sfx", "menu_select")
		return
	if _swap_from != _sub:
		var a: Variant = party[_swap_from]
		party[_swap_from] = party[_sub]
		party[_sub] = a
		main.call("sfx", "stone_swap")
		var content: ContentDB = main.get("content")
		_show_toast("%s now leads the team!" % content.characters[str(party[0])].name if _swap_from == 0 or _sub == 0 else "Swapped!")
		_sprite_for = ""
	_swap_from = -1


func _confirm_team_action() -> void:
	match _team_action:
		0:
			_clear_sprites()
			page = "summary"
			main.call("sfx", "menu_select")
		1:
			page = "team"
			_swap_from = _sub
			main.call("sfx", "stone_socket")
		_:
			_back()


func _team_action_rect(i: int) -> Rect2:
	return Rect2(334, 209 + i * 34, 270, 30)


## One big animated sprite for the Humanmon under the cursor (the detail card on the right).
func _sync_sprite() -> void:
	var party := _party()
	var id := str(party[_sub]) if _sub < party.size() else ""
	if id == _sprite_for:
		return
	_clear_sprites()
	_sprite_for = id
	if id == "":
		return
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.characters[id]
	if d.sheet != "" and ResourceLoader.exists(d.sheet):
		var fs := FighterSprite.new()
		fs.set_sheet(load(d.sheet))
		fs.size = Vector2(160, 160) if page == "summary" else Vector2(128, 128)
		fs.position = Vector2(80, 132) if page == "summary" else Vector2(336, 40)
		fs.still_idle = _reduced()
		add_child(fs)
		fs.play("idle")
		_sprites.append(fs)


func _clear_sprites() -> void:
	for s in _sprites:
		if is_instance_valid(s):
			(s as Node).queue_free()
	_sprites.clear()
	_sprite_for = ""


# ================================================================== bag

func _pocket_items() -> Array:
	var content: ContentDB = main.get("content")
	var out: Array = []
	if _pocket == 0:
		for id in (story.get("bag", {}) as Dictionary).keys():
			if int(story["bag"][id]) > 0 and content.get_item(str(id)) != null:
				out.append(str(id))
		out.sort_custom(func(a: String, b: String) -> bool:
			var first := content.get_item(a)
			var second := content.get_item(b)
			if first.kind != second.kind:
				return ItemDef.KINDS.find(first.kind) < ItemDef.KINDS.find(second.kind)
			return first.amount < second.amount if first.amount != second.amount else first.name.naturalnocasecmp_to(second.name) < 0)
	elif _pocket == 1:
		for st in Story.stones(story):
			out.append("stone_" + str(st))
	else:
		out.append("gauntlet")
		if Story.has(story, "has_starter"):
			out.append("town_map")
	return out


func _bag_first() -> int:
	return maxi(0, _sub - BAG_ROWS + 1)


func _hp_for(id: String) -> Vector2i:
	var content: ContentDB = main.get("content")
	var max_hp := Progression.hp_at(content.get_character(id).hp, Progression.level_of(story, id))
	return Vector2i(clampi(int((story.get("hp", {}) as Dictionary).get(id, max_hp)), 0, max_hp), max_hp)


func _first_injured() -> int:
	var party := _party()
	for i in party.size():
		var hp := _hp_for(str(party[i]))
		if hp.x < hp.y:
			return i
	return -1


func _bag_can_use() -> bool:
	var ids := _pocket_items()
	if _pocket == 2 and _sub >= 0 and _sub < ids.size() and str(ids[_sub]) == "town_map":
		return true
	if _pocket != 0 or _sub < 0 or _sub >= ids.size():
		return false
	var content: ContentDB = main.get("content")
	return content.get_item(str(ids[_sub])).kind == "heal" and _first_injured() >= 0


func _bag_use() -> void:
	var ids := _pocket_items()
	if ids.is_empty() or _sub >= ids.size():
		main.call("sfx", "error")
		return
	var id := str(ids[_sub])
	if id == "town_map":
		main.call("sfx", "menu_select")
		_open_world_map()
		return
	if id == "gauntlet":
		main.call("sfx", "error")
		_show_toast("It hums softly. Six empty-looking sockets... waiting.")
		return
	if id.begins_with("stone_"):
		main.call("sfx", "error")
		_show_toast("Raise it in a battle with a wild Humanmon (ITEMS).")
		return
	var it: ItemDef = (main.get("content") as ContentDB).get_item(id)
	if it.kind != "heal":
		main.call("sfx", "error")
		_show_toast("Save the %s for a battle." % it.name)
		return
	if _party().is_empty():
		main.call("sfx", "error")
		_show_toast("You don't have a partner to use it on yet.")
		return
	var target := _first_injured()
	if target < 0:
		main.call("sfx", "error")
		_show_toast("Everyone is already at full HP.")
		return
	main.call("sfx", "menu_select")
	_use_item = id
	_toast_t = 0.0
	page = "bag_target"
	_sub = target
	_sync_sprite()


func _bag_apply() -> void:
	var party := _party()
	if _sub >= party.size():
		main.call("sfx", "error")
		return
	var content: ContentDB = main.get("content")
	var it: ItemDef = content.get_item(_use_item)
	if it == null or int((story.get("bag", {}) as Dictionary).get(_use_item, 0)) < 1:
		main.call("sfx", "error")
		_show_toast("There aren’t any left.")
		return
	var id := str(party[_sub])
	var d: CharacterDef = content.characters[id]
	var max_hp := Progression.hp_at(d.hp, Progression.level_of(story, id))
	var hps: Dictionary = story.get("hp", {})
	var hp := clampi(int(hps.get(id, max_hp)), 0, max_hp)
	if hp >= max_hp:
		main.call("sfx", "error")
		_show_toast("%s's HP is already full." % d.name)
		return
	var new_hp := mini(max_hp, hp + it.amount)
	hps[id] = new_hp
	story["hp"] = hps
	var bag: Dictionary = story.get("bag", {})
	bag[_use_item] = int(bag.get(_use_item, 0)) - 1
	if int(bag[_use_item]) <= 0:
		bag.erase(_use_item)
	main.call("sfx", "heal")
	_show_toast("%s got back %d HP!" % [d.name, new_hp - hp])
	if not bag.has(_use_item):
		_clear_sprites()
		page = "bag"
		_sub = 0


# ================================================================== hit testing

## Which entry is under the mouse on the current page (-1 = none).
func _hit(p: Vector2) -> int:
	var local := get_global_transform_with_canvas().affine_inverse() * p
	match page:
		"main":
			for i in ITEMS.size():
				if _item_rect(i).has_point(local):
					return i
		"summary":
			return -1
		"team_actions":
			for i in TEAM_ACTIONS.size():
				if _team_action_rect(i).has_point(local):
					return i
		"team", "bag_target":
			var pos := GauntletUI.gauntlet_sockets(_gauntlet_c(), _gauntlet_s())
			for i in 6:
				if local.distance_to(pos[i]) < (22.0 if i == 0 else 15.0):
					return i
		"bag":
			var first := _bag_first()
			for i in range(first, mini(first + BAG_ROWS, _pocket_items().size())):
				if _bag_row(i - first).has_point(local):
					return i
		_:
			for i in 2:
				if _yes_no_rect(i).has_point(local):
					return i
	return -1


func _tab_hit(p: Vector2) -> int:
	for i in POCKETS.size():
		if _tab_rect(i).has_point(p):
			return i
	return -1


# ================================================================== data

func _party() -> Array:
	return story.get("party", [])


func _stone_colors() -> Array:
	var content: ContentDB = main.get("content")
	var out: Array = []
	for i in 6:
		if i < _party().size():
			out.append(Stones.color(content.characters[str(_party()[i])].stone))
		else:
			out.append(Color.TRANSPARENT)
	return out


# ================================================================== layout

func _item_rect(i: int) -> Rect2:
	var off := (1.0 - _slide) * 240.0
	return Rect2(LIST.position.x + 12 + off, LIST.position.y + 38 + i * ROW_H, LIST.size.x - 24, ROW_H - 6)


func _bag_row(i: int) -> Rect2:
	return Rect2(28, 90 + i * 38, 300, 34)


func _tab_rect(i: int) -> Rect2:
	return Rect2(26 + i * 102, 50, 98, 28)


func _yes_no_rect(i: int) -> Rect2:
	return Rect2(440 + i * 90, 274, 80, 30)


func _gauntlet_c() -> Vector2:
	return Vector2(158, 198) if page != "main" else Vector2(206, 200)


func _gauntlet_s() -> float:
	return 1.45 if page != "main" else 1.3


# ================================================================== drawing

func _draw() -> void:
	GauntletUI.backdrop(self, _t, _slide)
	match page:
		"summary":
			_draw_summary()
		"team", "team_actions", "bag_target":
			_draw_team()
			if page == "team_actions":
				GauntletUI.plate(self, Rect2(324, 198, 290, 119))
				for i in TEAM_ACTIONS.size():
					var r := _team_action_rect(i)
					GauntletUI.card(self, r, i == _team_action, 1.0, _t)
					GauntletUI.text(self, r.position + Vector2(0, 20), TEAM_ACTIONS[i], 13, GauntletUI.GOLD_INK if i == _team_action else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"bag":
			_draw_bag()
		_:
			_draw_main()
			if page.begins_with("confirm"):
				_draw_confirm()
	if _toast_t > 0.0:
		var a := clampf(_toast_t * 2.0, 0.0, 1.0)
		var r := Rect2(140, 316, 360, 32)
		GauntletUI.plate(self, r, a, 0.0, false)
		GauntletUI.text(self, r.position + Vector2(0, 21), _toast, 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, a)


func _summary_access(d: CharacterDef, move_index: int, level: int) -> String:
	var unlock := d.move_level(move_index)
	return "Learns at Lv %d" % unlock if level < unlock else ""


const SUMMARY_FRAME := "res://assets/ui/summary_frame.png"   # Gemini pack 6 (a stage on the left, three panels)
var _summary_tex: Texture2D


func _draw_summary() -> void:
	var party := _party()
	if _sub >= party.size():
		return
	var content: ContentDB = main.get("content")
	var id := str(party[_sub])
	var d := content.get_character(id)
	var level := Progression.level_of(story, id)
	var stats := Progression.stats_at(d, level)
	var hp := _hp_for(id)
	var record: Dictionary = story.get("humanmons", {}).get(id, {})
	var xp := int(record.get("xp", 0))
	var target := Progression.xp_to_next(level)
	if _summary_tex == null and ResourceLoader.exists(SUMMARY_FRAME):
		_summary_tex = load(SUMMARY_FRAME)
	if _summary_tex != null:
		draw_texture_rect(_summary_tex, Rect2(0, 0, 640, 360), false)
	else:
		GauntletUI.plate(self, Rect2(34, 20, 252, 322))
		for r in [Rect2(321, 17, 286, 66), Rect2(321, 96, 286, 99), Rect2(321, 208, 286, 133)]:
			GauntletUI.plate(self, r)
	# the stage: name on top, the hero stands on the pedestal (the sprite is a child, see _show_sprite)
	GauntletUI.text(self, Vector2(44, 58), d.name, 18, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 232)
	GauntletUI.text(self, Vector2(96, 84), "Lv %d" % level, 14, GauntletUI.TEXT)
	GauntletUI.stone_badge(self, Vector2(146, 79), d.stone)
	# panel 1: HP and XP
	var max_level := level >= Progression.MAX_LEVEL
	GauntletUI.text(self, Vector2(337, 42), "HP", 13, GauntletUI.GOLD_HI)
	GauntletUI.text(self, Vector2(337, 42), "%d / %d" % [hp.x, hp.y], 13, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 118)
	GauntletUI.bar(self, Rect2(466, 35, 124, 7), float(hp.x) / maxi(hp.y, 1))
	GauntletUI.text(self, Vector2(337, 68), "XP", 13, GauntletUI.GOLD_HI)
	GauntletUI.text(self, Vector2(337, 68), "%d / %d" % [xp, target] if not max_level else "MAX", 13, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 118)
	GauntletUI.bar(self, Rect2(466, 61, 124, 7), 1.0 if max_level else float(xp) / maxi(target, 1), -1.0, GauntletUI.XP)
	# panel 2: stats and the big moves
	var cols := ["ATK", "DEF", "SPD"]
	for i in 3:
		GauntletUI.text(self, Vector2(337 + i * 90, 122), cols[i], 12, GauntletUI.GOLD_HI)
		GauntletUI.text(self, Vector2(372 + i * 90, 122), str(stats[cols[i]]), 14, GauntletUI.TEXT)
	var y := 148
	if d.transform_name != "":
		GauntletUI.text(self, Vector2(337, y), "TRANSFORM", 11, GauntletUI.GOLD_HI)
		GauntletUI.text(self, Vector2(420, y), d.transform_name, 12, GauntletUI.TEXT)
		y += 24
	if d.ultimate != "":
		GauntletUI.text(self, Vector2(337, y), "ULTIMATE", 11, GauntletUI.GOLD_HI)
		GauntletUI.text(self, Vector2(420, y), content.get_move(d.ultimate).full_name, 12, GauntletUI.TEXT)
		y += 24
	if y == 148 and not max_level:
		GauntletUI.text(self, Vector2(337, y), "%d XP to next level" % maxi(0, target - xp), 12, GauntletUI.TEXT_DIM)
	# panel 3: the four moves, two by two
	for i in d.moves.size():
		var move := content.get_move(d.moves[i])
		var cell := Rect2(330 + (i % 2) * 140, 216 + (i / 2) * 61, 134, 56)
		GauntletUI.card(self, cell, false)
		GauntletUI.gem(self, cell.position + Vector2(12, 14), 4, Stones.color(move.stone))
		GauntletUI.text(self, cell.position + Vector2(22, 18), move.name, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, cell.size.x - 26)
		var power := "Heal %d%%" % move.heal if move.heal > 0 else "Pow %d" % move.power
		GauntletUI.text(self, cell.position + Vector2(10, 34), "%s  •  %s  •  %d%%" % [Stones.display_name(move.stone), power, move.accuracy], 9, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, cell.size.x - 14)
		var access := _summary_access(d, i, level)
		if access != "":
			GauntletUI.text(self, cell.position + Vector2(10, 49), access, 9, GauntletUI.GOLD_HI)
	GauntletUI.text(self, Vector2(0, 356), "Left / Right: Team   %d / %d       Esc / X: Back" % [_sub + 1, party.size()], 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 640)


func _draw_main() -> void:
	var a := _slide
	# the player card
	var info := Rect2(14 - (1.0 - a) * 300.0, 14, 290, 64)
	GauntletUI.plate(self, info, a)
	var st: Dictionary = main.get("settings")
	var minute := WorldTime.now(story, st)
	var w := WorldTime.weather(story, st)
	var dark := WorldTime.night_amount(minute) > 0.5
	GauntletUI.text(self, info.position + Vector2(16, 28), str(story.get("name", "")), 19, GauntletUI.GOLD_HI)
	GauntletUI.text(self, info.position + Vector2(130, 28), Story.money_text(Story.money(story)), 15, GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 110)
	GauntletUI.text(self, info.position + Vector2(16, 50), "Day %d   %s   %s" % [int(story.get("day", 1)), WorldTime.clock_text(minute), WorldTime.weather_name(w, dark)], 13, GauntletUI.TEXT_DIM)
	OverworldHud.weather_icon(self, info.position + Vector2(info.size.x - 30, 32), w, _t, a, dark)
	# the Gauntlet with your team in its sockets
	var gc := _gauntlet_c() + Vector2(0, (1.0 - a) * 40.0)
	GauntletUI.gauntlet(self, gc, _gauntlet_s(), _stone_colors(), -1, _t, a)
	var n := _party().size()
	var awake := Story.awake_stones(story).size()
	var filled := "%d / 6 stones filled" % n if n > 0 else "The Gauntlet's sockets are empty..."
	if awake > 0:
		filled += "   •   %d / 6 awakened" % awake
	GauntletUI.text(self, Vector2(gc.x - 150, 352), filled, 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 300, a)
	# the menu list
	var list := Rect2(LIST.position + Vector2((1.0 - a) * 240.0, 0), LIST.size)
	GauntletUI.plate(self, list, a)
	GauntletUI.ribbon(self, Rect2(list.position.x + 30, list.position.y + 8, list.size.x - 60, 22), "MENU", 13, a)
	# the smooth highlight that glides between rows
	if page == "main":
		var hr := Rect2(_hl, _item_rect(0).size)
		draw_rect(hr, Color(GauntletUI.GOLD, 0.16 * a))
		draw_rect(hr, Color(GauntletUI.GOLD.lerp(GauntletUI.GOLD_HI, 0.5 + 0.5 * sin(_t * 5.0)), a), false, 2.0)
		draw_rect(Rect2(hr.position, Vector2(4, hr.size.y)), Color(GauntletUI.GOLD_HI, a))
	for i in ITEMS.size():
		var r := _item_rect(i)
		var sel := i == index and page == "main"
		var dx := 5.0 if sel else 0.0
		GauntletUI.gem(self, r.position + Vector2(22 + dx, r.size.y * 0.5), 8.0, ICONS[i], 1.0 if sel else 0.0, _t, a)
		GauntletUI.text(self, r.position + Vector2(42 + dx, 12), LABELS[i], 14, GauntletUI.GOLD_HI if sel else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		GauntletUI.text(self, r.position + Vector2(42 + dx, 23), SUBS[i], 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	GauntletUI.text(self, Vector2(LIST.position.x, 340), "Arrows / mouse   Z: open   Esc: close", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, LIST.size.x, a)


func _draw_confirm() -> void:
	var r := Rect2(410, 200, 222, 116)
	GauntletUI.plate(self, r, 1.0, 0.4)
	var q := "Back to the title screen?"
	GauntletUI.text(self, r.position + Vector2(0, 30), q, 15, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if page == "confirm_title":
		GauntletUI.text(self, r.position + Vector2(0, 50), "Your progress is saved first.", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for i in 2:
		var b := _yes_no_rect(i)
		GauntletUI.card(self, b, i == _sub, 1.0, _t)
		GauntletUI.text(self, b.position + Vector2(0, 21), ["YES", "NO"][i], 15, GauntletUI.GOLD_HI if i == _sub else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


func _draw_team() -> void:
	var k := _page_k
	var party := _party()
	var content: ContentDB = main.get("content")
	# title
	var head := "USE %s ON WHO?" % content.get_item(_use_item).name.to_upper() if page == "bag_target" else "THE GAUNTLET"
	GauntletUI.ribbon(self, Rect2(20, 12 - (1.0 - k) * 40.0, 276, 26), head, 15, k)
	var hint := "Z: pick, then Z on another to swap   Esc: back" if page == "team" else "Z: use   Esc: back"
	if _swap_from >= 0:
		hint = "Now pick where %s goes   Esc: cancel" % content.characters[str(party[_swap_from])].name
	# the Gauntlet
	var gc := _gauntlet_c() + Vector2(-(1.0 - k) * 60.0, 0)
	GauntletUI.gauntlet(self, gc, _gauntlet_s(), _stone_colors(), _sub, _t, k)
	# (the hint sits under the detail card, clear of the gauntlet's cuff)
	if page == "team":
		GauntletUI.text(self, Vector2(322, 353), hint, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	var pos := GauntletUI.gauntlet_sockets(gc, _gauntlet_s())
	if _swap_from >= 0:
		var p: Vector2 = pos[_swap_from] + Vector2(0, -26 - 3 * sin(_t * 6.0))
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(-7, -9), p + Vector2(7, -9)]), GauntletUI.GOLD_HI)
	# a dark tag so the word reads on the gold picture
	draw_rect(Rect2((pos[0] + Vector2(-18, 30)).round(), Vector2(36, 13)), Color(0.06, 0.07, 0.16, 0.85 * k))
	GauntletUI.text(self, pos[0] + Vector2(-60, 40), "LEAD", 10, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 120, k)
	# the detail card
	var card := Rect2(320 + (1.0 - k) * 320.0, 14, 306, 326)
	GauntletUI.plate(self, card, k)
	if _sub >= party.size():
		GauntletUI.text(self, card.position + Vector2(0, 150), "An empty socket.", 16, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, k)
		GauntletUI.text(self, card.position + Vector2(0, 172), "Earn a hero's trust to fill it.", 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, k)
		return
	var id := str(party[_sub])
	var d: CharacterDef = content.characters[id]
	var lv := Progression.level_of(story, id)
	var max_hp := Progression.hp_at(d.hp, lv)
	var hp := clampi(int((story.get("hp", {}) as Dictionary).get(id, max_hp)), 0, max_hp)
	var rec: Dictionary = (story.get("humanmons", {}) as Dictionary).get(id, {})
	var sc := Stones.color(d.stone)
	# a soft stone-coloured glow behind the sprite and a little stage
	for i in 4:
		draw_circle(card.position + Vector2(80, 108), 56.0 - i * 10.0, Color(sc, 0.06 * k))
	draw_set_transform(card.position + Vector2(80, 166), 0.0, Vector2(1, 0.28))
	draw_circle(Vector2.ZERO, 50, Color(0, 0, 0, 0.35 * k))
	draw_set_transform(Vector2.ZERO)
	for s in _sprites:
		(s as Control).position = card.position + Vector2(16, 40)
		(s as Control).modulate.a = k
	if _sprites.is_empty():
		GauntletUI.gem(self, card.position + Vector2(80, 108), 30.0, sc, 1.0, _t, k)
	var x := card.position.x + 156
	GauntletUI.text(self, Vector2(x, card.position.y + 34), d.name, 17, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 166, k)
	GauntletUI.text(self, Vector2(x, card.position.y + 56), "Lv %d" % lv, 14, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	GauntletUI.stone_badge(self, Vector2(x + 50, card.position.y + 51), d.stone, k)
	GauntletUI.text(self, Vector2(x, card.position.y + 82), "HP", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	GauntletUI.bar(self, Rect2(x + 24, card.position.y + 73, 112, 9), float(hp) / float(maxi(1, max_hp)), -1.0, Color.TRANSPARENT, k)
	GauntletUI.text(self, Vector2(x, card.position.y + 98), "%d / %d" % [hp, max_hp], 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 136, k)
	var need := Progression.xp_to_next(lv)
	var xpk: float = 1.0 if lv >= Progression.MAX_LEVEL else float(int(rec.get("xp", 0))) / float(maxi(1, need))
	GauntletUI.text(self, Vector2(x, card.position.y + 120), "XP", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	GauntletUI.bar(self, Rect2(x + 24, card.position.y + 112, 112, 6), xpk, -1.0, GauntletUI.XP, k)
	GauntletUI.text(self, Vector2(x, card.position.y + 136), "MAX" if lv >= Progression.MAX_LEVEL else "%d to next" % (need - int(rec.get("xp", 0))), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 136, k)
	if page == "bag_target":
		var item: ItemDef = content.get_item(_use_item)
		var gain := mini(max_hp - hp, item.amount)
		var preview := Rect2(card.position + Vector2(16, 184), Vector2(274, 117))
		GauntletUI.card(self, preview, false, k)
		GauntletUI.text(self, preview.position + Vector2(13, 22), "TREATMENT PREVIEW", 11, GauntletUI.GOLD_HI)
		GauntletUI.text(self, preview.position + Vector2(13, 47), "%d HP → %d HP" % [hp, hp + gain], 17, GauntletUI.TEXT)
		GauntletUI.text(self, preview.position + Vector2(13, 71), "+%d HP / costs one %s" % [gain, item.name] if gain > 0 else "Already at full health. Nothing spent.", 11, GauntletUI.GOOD if gain > 0 else GauntletUI.TEXT_DIM)
		GauntletUI.text(self, preview.position + Vector2(13, 96), "Z / Enter: confirm   Esc: cancel", 11, GauntletUI.TEXT_DIM)
		return
	# stats
	var sy := card.position.y + 184
	var stats := [["ATK", Progression.stat_at(d.atk, lv)], ["DEF", Progression.stat_at(d.def, lv)], ["SPD", Progression.stat_at(d.spd, lv)]]
	for i in 3:
		var sx := card.position.x + 18 + i * 96
		GauntletUI.card(self, Rect2(sx, sy - 16, 88, 24), false, k)
		GauntletUI.text(self, Vector2(sx + 8, sy + 1), str(stats[i][0]), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
		GauntletUI.text(self, Vector2(sx, sy + 1), str(stats[i][1]), 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 80, k)
	# moves (locked ones show the level they open at)
	GauntletUI.text(self, Vector2(card.position.x + 18, sy + 32), "MOVES", 11, GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	for m in d.moves.size():
		var mv := content.get_move(d.moves[m])
		var open := lv >= d.move_level(m)
		var mr := Rect2(card.position.x + 18 + (m % 2) * 138, sy + 40 + (m / 2) * 34, 132, 28)
		GauntletUI.card(self, mr, false, k)
		if open:
			GauntletUI.gem(self, mr.position + Vector2(13, 14), 6.0, Stones.color(mv.stone), 0.0, 0.0, k)
			GauntletUI.text(self, mr.position + Vector2(25, 13), mv.name, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 28, k)
			GauntletUI.text(self, mr.position + Vector2(25, 24), "%s  PWR %d" % [Stones.display_name(mv.stone), mv.power], 9, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
		else:
			GauntletUI.gem(self, mr.position + Vector2(13, 14), 6.0, Color.WHITE, 0.0, 0.0, k, true)
			GauntletUI.text(self, mr.position + Vector2(25, 18), "Opens at Lv %d" % d.move_level(m), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)


func _draw_bag() -> void:
	var k := _page_k
	var content: ContentDB = main.get("content")
	var panel := Rect2(14, 14, 330, 330)
	GauntletUI.plate(self, panel, _slide)
	GauntletUI.ribbon(self, Rect2(80, 20, 200, 24), "BAG", 15, _slide)
	for i in POCKETS.size():
		var tr := _tab_rect(i)
		GauntletUI.card(self, tr, i == _pocket, 1.0, _t)
		GauntletUI.text(self, tr.position + Vector2(0, 19), POCKETS[i], 13, GauntletUI.GOLD_HI if i == _pocket else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	GauntletUI.text(self, Vector2(28, 336), "Left/Right: pocket   ↑/↓: item   Esc: back", 10, GauntletUI.TEXT_DIM)
	var ids := _pocket_items()
	var bag: Dictionary = story.get("bag", {})
	if ids.is_empty():
		GauntletUI.text(self, Vector2(14, 178), "Nothing in this pocket.", 15, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 330)
		var hint := "Hale and the Mart offer supplies." if _pocket == 0 else "Choose a starter to unlock the Stones."
		GauntletUI.text(self, Vector2(14, 204), hint, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 330)
		return
	var first := _bag_first()
	for i in range(first, mini(first + BAG_ROWS, ids.size())):
		var row := _bag_row(i - first)
		row.position.x -= (1.0 - k) * 30.0
		var sel := i == _sub
		GauntletUI.card(self, row, sel, k, _t)
		var id := str(ids[i])
		if id == "gauntlet":
			if GauntletUI.icon_texture("gauntlet") != null:
				GauntletUI.item_icon(self, row.position + Vector2(20, 17), "gauntlet", 0.85, k)
			else:
				GauntletUI.gem(self, row.position + Vector2(20, 17), 9.0, GauntletUI.GOLD, 0.5, _t, k)
			GauntletUI.text(self, row.position + Vector2(40, 22), "The Gauntlet", 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
			continue
		if id == "town_map":
			if GauntletUI.icon_texture("item_town_map") != null:
				GauntletUI.item_icon(self, row.position + Vector2(20, 17), "item_town_map", 0.85, k)
			GauntletUI.text(self, row.position + Vector2(40, 22), "Town Map", 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
			continue
		if id.begins_with("stone_"):
			var st := id.trim_prefix("stone_")
			if GauntletUI.icon_texture("stone_" + st) != null:
				GauntletUI.item_icon(self, row.position + Vector2(20, 17 - (1.5 if sel else 0.0) * sin(_t * 5.0)), "stone_" + st, 0.85, k)
			else:
				GauntletUI.gem(self, row.position + Vector2(20, 17), 9.0, Stones.color(st), 0.6 if sel else 0.2, _t, k)
			GauntletUI.text(self, row.position + Vector2(40, 22), "%s Stone" % Stones.display_name(st), 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
			GauntletUI.text(self, row.position + Vector2(0, 22), "Ready", 11, GauntletUI.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 12, k)
			continue
		var it: ItemDef = content.get_item(id)
		GauntletUI.item_icon(self, row.position + Vector2(20, 18), _icon_kind(it), 0.85, k)
		GauntletUI.text(self, row.position + Vector2(40, 22), it.name, 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
		GauntletUI.text(self, row.position + Vector2(0, 22), "x%d" % int(bag.get(id, 0)), 14, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 12, k)
	# the detail plate
	var sel_id := str(ids[clampi(_sub, 0, ids.size() - 1)])
	var box := Rect2(356 + (1.0 - k) * 40.0, 60, 270, 220)
	GauntletUI.plate(self, box, k)
	var c := box.position + Vector2(box.size.x * 0.5, 66)
	for i in 3:
		draw_circle(c, 40.0 - i * 10.0, Color(GauntletUI.GOLD_HI, 0.05 * k))
	var bob := 0.0 if _reduced() else sin(_t * 2.4) * 3.0
	var nm := "The Gauntlet"
	var desc := "A gold gauntlet that appeared after the wish. Six sockets. Each stone holds a hero who trusts you."
	var tip := "Key item"
	if sel_id == "gauntlet":
		GauntletUI.gauntlet(self, c + Vector2(0, 6 + bob), 0.42, _stone_colors(), -1, _t, k)
	elif sel_id == "town_map":
		GauntletUI.item_icon(self, c + Vector2(0, bob), "item_town_map", 2.2, k)
		nm = "Town Map"
		desc = "A folding map of the region. Shows where you are and where the Journal's next step leads."
	elif sel_id.begins_with("stone_"):
		var st := sel_id.trim_prefix("stone_")
		for i in 3:
			draw_circle(c + Vector2(0, bob), 34.0 - i * 8.0, Color(Stones.color(st), 0.08 * k))
		GauntletUI.gem(self, c + Vector2(0, bob), 26.0, Stones.color(st), 0.8, _t, k)
		nm = "%s Stone" % Stones.display_name(st)
		desc = "An Infinity Stone. Raise it to pull a wild Humanmon into your gauntlet. Works best on %s Humanmons, and on tired ones." % Stones.display_name(st)
		if Story.stone_awake(story, st):
			for i in 4:
				draw_circle(c + Vector2(0, bob), 46.0 - i * 6.0, Color(Stones.color(st), (0.05 + 0.04 * sin(_t * 3.0)) * k))
			desc = "An awakened Infinity Stone. It glows with its own light now. Raise it to pull a wild Humanmon into your gauntlet. Works best on %s Humanmons." % Stones.display_name(st)
		tip = "Once per battle - it recharges after"
	else:
		var it2: ItemDef = content.get_item(sel_id)
		GauntletUI.item_icon(self, c + Vector2(0, bob), _icon_kind(it2), 2.2, k)
		nm = it2.name
		desc = it2.description
		tip = "%d HP • %d in bag" % [it2.amount, int(bag.get(sel_id, 0))] if it2.kind == "heal" else "Use it in a battle (ITEMS)"
	GauntletUI.text(self, box.position + Vector2(0, 132), nm, 17, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, k)
	draw_multiline_string(GauntletUI.font(), box.position + Vector2(18, 156), desc, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 36, 12, -1, Color(GauntletUI.TEXT, k))
	GauntletUI.text(self, box.position + Vector2(0, box.size.y - 12), tip, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, k)
	var usable := _bag_can_use()
	var action := ("Z / Enter: open the map" if sel_id == "town_map" else "Z / Enter: choose a target") if usable else ("Battle only" if _pocket == 1 else ("Key item • inspect only" if _pocket == 2 else "No target to treat here"))
	if _pocket == 0 and content.get_item(sel_id).kind != "heal":
		action = "Battle only"
	GauntletUI.card(self, BAG_ACTION, usable, k, _t)
	GauntletUI.text(self, BAG_ACTION.position + Vector2(0, 26), action, 13, GauntletUI.GOLD_HI if usable else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, BAG_ACTION.size.x, k)


func _icon_kind(it: ItemDef) -> String:
	if it.kind == "heal":
		return "heal" if it.amount < 50 else "big_heal"
	if it.kind == "cure":
		return "item_" + it.id
	return it.kind
