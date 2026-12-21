class_name PauseMenu
extends Control
## The Story Mode menu (Esc while walking), built around the Gauntlet. Drawn at 640x360.
## Story field menu; SAVE/LOAD use the shared checkpoint panel.
## GAUNTLET: the six sockets hold your six Humanmons (the big centre stone leads). Pick two to swap them.
## BAG: pockets (MEDICINE / KEY ITEMS); potions can be used here on a Humanmon in the Gauntlet.
## Keys: arrows + Z, Esc/X goes back. Mouse: point and click, right click goes back.
## `await menu.finished` gives "" (closed) or "title" (the player chose to go back to the title screen).

signal finished(result: String)

const ITEMS := ["TEAM", "JOURNAL", "BAG", "DEX", "ONLINE", "SAVE", "OPTIONS", "TITLE", "LOAD", "CLOSE"]
const LABELS := ["GAUNTLET", "JOURNAL", "BAG", "HUMANDEX", "ONLINE", "SAVE GAME", "OPTIONS", "TITLE", "LOAD GAME", "CLOSE"]
const SUBS := ["Your six stones", "What to do next", "Items you carry", "Story field notes", "Play with friends", "Create a manual checkpoint", "Sound, text, display", "Back to the start", "Resume a checkpoint", "Back to the field"]
const ICONS := [Color("f0c040"), Color("e8d8a0"), Color("f09430"), Color("52bcbc"), Color("58d070"), Color("3c88e8"), Color("8a94a8"), Color("a050e0"), Color("559eae"), Color("58607a")]
const ROW_GLYPHS := [
	["..###..", ".#.#.#.", "#######", "##.#.##", ".#####."],
	["###.###", "#.#.#.#", "###.###", "#.#.#.#", "###.###"],
	["..###..", ".#...#.", "#######", "#.###.#", "#######"],
	["#######", "#..#..#", "#.###.#", "#..#..#", "#######"],
	[".#...#.", "###.###", ".#...#.", "###.###", "###.###"],
	["#######", "#.###.#", "#######", "#.....#", "#######"],
	[".#...#.", "######.", ".#.#...", ".######", "...#.#."],
	["..###..", ".#...#.", "##...##", "#.###.#", "##...##"],
	["...#...", "...#...", ".#####.", "#######", "#.....#"],
	["#.....#", ".#...#.", "..###..", ".#...#.", "#.....#"],
]
const LIST := Rect2(416, 18, 210, 308)
const ROW_H := 26.4   # ten rows (ONLINE added) still fit with bottom padding
const JOURNAL := preload("res://scripts/overworld/humandex_screen.gd")
const STORY_JOURNAL := preload("res://scripts/overworld/journal_screen.gd")
const WORLD_MAP := preload("res://scripts/overworld/world_map_screen.gd")
const POCKETS := ["SUPPLIES", "STONES", "KEY ITEMS"]
const BAG_ROWS := 6
const BAG_ACTION := Rect2(356, 286, 270, 44)

var main: Node
var ow: Node                 # the OverworldScreen (for its save)
var story: Dictionary
var summary_override: Array = []
var page := "main"           # main, team, bag, bag_target, confirm_title
var index := 0
var _sub := 0                # cursor on the team / bag / yes-no page
var _pocket := 0
var _bag_offset := 0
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
var _xp_hero := ""
var _xp_target := 0
var _xp_display := 0.0
var _xp_tween: Tween
var _settings_open := false
var _journal_open := false
var _slots_open := false
var _online_open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_opened_frame = Engine.get_process_frames()
	main.call("sfx", "gauntlet_open")
	_hl = _item_rect(0).position
	_slide = 1.0
	GauntletUI.menu_enter(self, main)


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
	if _settings_open or _journal_open or _slots_open or _online_open or not is_visible_in_tree() or Engine.get_process_frames() == _opened_frame:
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
		"bag_target":
			if d.y != 0:
				_move(d.y)
		"team":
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
	_bag_offset = 0
	_toast_t = 0.0
	_sub = 0
	main.call("sfx", "pocket_switch")


func _count() -> int:
	match page:
		"main":
			return ITEMS.size()
		"team":
			return 6
		"bag_target":
			return maxi(1, _party().size())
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
		if page == "bag":
			_bag_offset = clampi(_bag_offset, maxi(0, i - BAG_ROWS + 1), i)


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
				"ONLINE":
					_open_online()
				"SAVE":
					if Pagoda.is_inside(str(story.get("map", ""))):
						main.call("sfx", "error")
						_show_toast(Pagoda.NO_SAVE)   # a climb is finished in one go
					else:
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
			if _sub == 0 and Pagoda.is_inside(str(story.get("map", ""))):
				Pagoda.clean(story)   # leaving the game mid-climb: you'll start outside the Pagoda door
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
		"summary":
			if not summary_override.is_empty():
				_close("")
				return
			_clear_sprites()
			page = "team"
		"team_actions":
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
			_set_cursor(maxi(0, _pocket_items().find(_use_item)))
		_:
			_clear_sprites()
			page = "main"


func _close(result: String) -> void:
	main.call("sfx", "menu_close")
	GauntletUI.menu_exit(self, main)
	finished.emit(result)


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


## PLAY WITH FRIENDS (scripts/net/online_screen.gd): host or join a room. You keep your own story.
func _open_online() -> void:
	_online_open = true
	var scr := OnlineScreen.new()
	scr.main = main
	scr.ow = ow
	scr.story = story
	scr.name = "Online"
	main.add_child(scr)
	await scr.closed
	_online_open = false
	_opened_frame = Engine.get_process_frames()
	if not (main.get("online_next") as Dictionary).is_empty():
		_close("")   # the room box's BATTLE button: back to the map, where the request goes out


func _open_slots(mode: String) -> void:
	_slots_open = true
	var panel: SaveSlotsScreen = main.call("open_story_slots", mode)
	await panel.closed
	_slots_open = false
	_opened_frame = Engine.get_process_frames()


func _open_page(p: String) -> void:
	page = p
	_sub = 0
	_bag_offset = 0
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
	if page != "bag_target":
		_sync_xp(id)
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


func _sync_xp(id: String) -> void:
	var record: Dictionary = story.get("humanmons", {}).get(id, {})
	var earned := int(record.get("xp", 0))
	if _xp_hero == id and _xp_target == earned and not _reduced():
		return
	if _xp_tween != null and _xp_tween.is_valid():
		_xp_tween.kill()
	if id != _xp_hero:
		_xp_display = 0.0
	_xp_hero = id
	_xp_target = earned
	if _reduced() or is_equal_approx(_xp_display, float(earned)):
		_xp_display = earned
		return
	_xp_tween = create_tween()
	_xp_tween.tween_property(self, "_xp_display", float(earned), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	return clampi(_bag_offset, 0, maxi(0, _pocket_items().size() - BAG_ROWS))


func _hp_for(id: String) -> Vector2i:
	var content: ContentDB = main.get("content")
	var max_hp := Progression.hp_at(content.get_character(id).hp, Progression.level_of(story, id))
	return Vector2i(clampi(int((story.get("hp", {}) as Dictionary).get(id, max_hp)), 0, max_hp), max_hp)


## The first team member an item can help: a Potion needs someone hurt but still standing,
## a Revive needs someone knocked out (HP 0, only possible in the Pagoda).
func _first_injured(kind := "heal") -> int:
	var party := _party()
	for i in party.size():
		var hp := _hp_for(str(party[i]))
		if (hp.x == 0) if kind == "revive" else (hp.x > 0 and hp.x < hp.y):
			return i
	return -1


func _bag_can_use() -> bool:
	var ids := _pocket_items()
	if _pocket == 2 and _sub >= 0 and _sub < ids.size() and str(ids[_sub]) == "town_map":
		return true
	if _pocket != 0 or _sub < 0 or _sub >= ids.size():
		return false
	var content: ContentDB = main.get("content")
	var kind := content.get_item(str(ids[_sub])).kind
	return kind in ["heal", "revive"] and _first_injured(kind) >= 0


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
	if it.kind not in ["heal", "revive"]:
		main.call("sfx", "error")
		_show_toast("Save the %s for a battle." % it.name)
		return
	if _party().is_empty():
		main.call("sfx", "error")
		_show_toast("You don't have a partner to use it on yet.")
		return
	var target := _first_injured(it.kind)
	if target < 0:
		main.call("sfx", "error")
		_show_toast("Nobody is knocked out." if it.kind == "revive" else "Everyone who can still fight is at full HP.")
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
	if it.kind == "revive" and hp > 0:
		main.call("sfx", "error")
		_show_toast("%s isn't knocked out." % d.name)
		return
	if it.kind == "heal" and hp <= 0:
		main.call("sfx", "error")
		_show_toast("%s is knocked out. Only a Revive can bring them back." % d.name)
		return
	if hp >= max_hp:
		main.call("sfx", "error")
		_show_toast("%s's HP is already full." % d.name)
		return
	# Same amounts as in battle (BattleEngine): a Revive brings back `amount` percent of max HP.
	var new_hp := maxi(1, (2 * max_hp * it.amount + 100) / 200) if it.kind == "revive" else mini(max_hp, hp + it.amount)
	hps[id] = new_hp
	story["hp"] = hps
	var bag: Dictionary = story.get("bag", {})
	bag[_use_item] = int(bag.get(_use_item, 0)) - 1
	if int(bag[_use_item]) <= 0:
		bag.erase(_use_item)
	main.call("sfx", "heal")
	_show_toast(("%s is back on their feet with %d HP!" % [d.name, new_hp]) if it.kind == "revive" else ("%s got back %d HP!" % [d.name, new_hp - hp]))
	if not bag.has(_use_item):
		_clear_sprites()
		page = "bag"
		_set_cursor(mini(_bag_offset, maxi(0, _pocket_items().size() - 1)))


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
		"bag_target":
			for i in _party().size():
				if _target_row(i).has_point(local):
					return i
		"team":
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
	return summary_override if page == "summary" and not summary_override.is_empty() else story.get("party", [])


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
	return Rect2(LIST.position.x + 12 + off, LIST.position.y + 38 + i * ROW_H, LIST.size.x - 24, ROW_H - 1)


func _bag_row(i: int) -> Rect2:
	return Rect2(26, 96 + i * 35, 296, 32)


func _tab_rect(i: int) -> Rect2:
	return Rect2(26 + i * 102, 52, 98, 29)


func _target_row(i: int) -> Rect2:
	return Rect2(25, 62 + i * 44, 275, 41)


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
		"bag_target":
			_draw_bag_target()
		"team", "team_actions":
			_draw_team()
			if page == "team_actions":
				GauntletUI.plate(self, Rect2(324, 198, 290, 119))
				for i in TEAM_ACTIONS.size():
					var r := _team_action_rect(i)
					GauntletUI.card(self, r, i == _team_action, 1.0, _t)
					GauntletUI.text(self, r.position + Vector2(0, 20), TEAM_ACTIONS[i], 13, GauntletUI.choice_text(i == _team_action), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"bag":
			_draw_bag()
		_:
			_draw_main()
			if page.begins_with("confirm"):
				_draw_confirm()
	if _toast_t > 0.0:
		var a := clampf(_toast_t * 2.0, 0.0, 1.0)
		var r := Rect2(140, 316, 360, 32)
		if page == "bag":
			r = Rect2(356, 17, 270, 34)
		elif page == "bag_target":
			r = Rect2(324, 335, 302, 22)
		GauntletUI.plate(self, r, a, 0.0, false)
		GauntletUI.text(self, r.position + Vector2(4, floorf(r.size.y * 0.5) + 4), _toast, 11 if page.begins_with("bag") else 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8, a)


func _summary_access(d: CharacterDef, move_index: int, level: int) -> String:
	var unlock := d.move_level(move_index)
	return "Learns at Lv %d" % unlock if level < unlock else ""


## The next move a hero will learn by levelling ("Next: Mega Beam at Lv 12"), or "" when it has learned them all.
func _summary_next(d: CharacterDef, level: int) -> String:
	var content: ContentDB = main.get("content")
	for r in Progression.learned_at(d, content, Progression.MAX_LEVEL):
		if int(r["level"]) > level:
			return "Next: %s at Lv %d" % [content.get_move(str(r["id"])).name, int(r["level"])]
	return ""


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
	var xp := roundi(_xp_display)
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
	# panel 3: the four moves it knows, two by two (a hero carries Progression.MOVE_SLOTS, like Pokemon)
	var known := Progression.moveset_of(story, content, id)
	for i in Progression.MOVE_SLOTS:
		var cell := Rect2(330 + (i % 2) * 140, 216 + (i / 2) * 61, 134, 56)
		GauntletUI.card(self, cell, false)
		if i >= known.size():
			GauntletUI.text(self, cell.position + Vector2(0, 26), "-", 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x)
			if i == known.size():
				GauntletUI.text(self, cell.position + Vector2(8, 46), _summary_next(d, level), 9, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, cell.size.x - 12)
			continue
		var move := content.get_move(known[i])
		var special := Progression.is_special_move(d, content, move.id)
		# the same look as a battle move card (Dec 21 2026): Stone strip, name, Stone and power, uses as pips
		var sc := Stones.color(move.stone)
		draw_rect(Rect2(cell.position, Vector2(4, cell.size.y)), sc)
		GauntletUI.gem(self, cell.position + Vector2(14, 14), 4, sc)
		GauntletUI.text(self, cell.position + Vector2(24, 18), move.name, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, cell.size.x - 28)
		var power := "Heals %d%%" % move.heal if move.heal > 0 else "Power %d" % move.power
		GauntletUI.text(self, cell.position + Vector2(10, 34), Stones.display_name(move.stone).to_upper(), 9, sc.lightened(0.4))
		GauntletUI.text(self, cell.position + Vector2(0, 34), power, 9, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, cell.size.x - 8)
		if special:
			GauntletUI.text(self, cell.position + Vector2(10, 49), "SPECIAL: once a battle", 9, GauntletUI.GOLD_HI)
		elif move.pp > 0:
			var left := clampi(int(((story.get(Story.PP_KEY, {}) as Dictionary).get(id, {}) as Dictionary).get(move.id, move.pp)), 0, move.pp)
			GauntletUI.text(self, cell.position + Vector2(10, 49), "%d/%d" % [left, move.pp], 9, GauntletUI.TEXT_DIM if left * 4 > move.pp else Color("ff8a7a"))
			var bx := cell.position.x + 44
			var bw := cell.size.x - 52
			var most := mini(move.pp, 10)
			var lit := int(round(float(left) / float(move.pp) * most))
			var pw := (bw - (most - 1)) / float(most)
			for p in most:
				draw_rect(Rect2(bx + p * (pw + 1), cell.position.y + 44, pw, 4), sc.lightened(0.25) if p < lit else Color(0.02, 0.02, 0.06, 0.7))
	GauntletUI.text(self, Vector2(0, 356), "Left / Right: Team   %d / %d       Esc / X: Back" % [_sub + 1, party.size()], 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 640)


func _pause_card() -> Dictionary:
	return {
		"name": str(story.get("name", "")),
		"money": Story.money(story),
		"time": Story.play_time_text(story),
		"awake": Story.awake_stones(story).size(),
		"party": _party(),
	}


func _draw_main() -> void:
	var a := _slide
	var status := _pause_card()
	var info := Rect2(14, 18, 385, 113)
	GauntletUI.plate(self, info, a)
	GauntletUI.text(self, Vector2(28, 47), status["name"], 20, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, 220, a)
	GauntletUI.text(self, Vector2(273, 47), Story.money_text(status["money"]), 17, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, 111, a)
	GauntletUI.text(self, Vector2(28, 67), "Play time  %s" % status["time"], 12, GauntletUI.TEXT_DIM)
	GauntletUI.text(self, Vector2(222, 67), "Stones  %d/6 awake" % status["awake"], 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 162)
	var party: Array = status["party"]
	for i in 6:
		var slot := Rect2(28 + i * 59, 77, 52, 45)
		GauntletUI.card(self, slot, false, a)
		if i < party.size():
			HeroIcon.draw(self, slot.position + Vector2(6, 3), str(party[i]))
		else:
			draw_rect(Rect2(slot.position + Vector2(23, 22), Vector2(6, 1)), GauntletUI.TEXT_DIM)
	var gc := Vector2(206, 228)
	GauntletUI.plate(self, Rect2(14, 141, 385, 185), a, 0.0, false)
	GauntletUI.gauntlet(self, gc, 0.88, _stone_colors(), -1, _t, a)
	# the menu list
	var list := Rect2(LIST.position + Vector2((1.0 - a) * 240.0, 0), LIST.size)
	GauntletUI.plate(self, list, a)
	GauntletUI.ribbon(self, Rect2(list.position.x + 30, list.position.y + 8, list.size.x - 60, 22), "MENU", 13, a)
	# the smooth highlight that glides between rows
	if page == "main":
		var hr := Rect2(_hl, _item_rect(0).size)
		GauntletUI.card(self, hr, true, a, _t)
	for i in ITEMS.size():
		var r := _item_rect(i)
		var sel := i == index and page == "main"
		var dx := 5.0 if sel else 0.0
		var icon := r.position + Vector2(16 + dx, 9)
		var glyph: Array = ROW_GLYPHS[i]
		for y in glyph.size():
			for x in glyph[y].length():
				if glyph[y][x] == "#":
					draw_rect(Rect2(icon + Vector2(x, y) * 2, Vector2(2, 2)), Color(ICONS[i].lightened(0.25) if sel else ICONS[i], a))
		GauntletUI.text(self, r.position + Vector2(42 + dx, 12), LABELS[i], 13, GauntletUI.choice_text(sel), HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		GauntletUI.text(self, r.position + Vector2(42 + dx, 23), SUBS[i], 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	GauntletUI.text(self, Vector2(LIST.position.x, 340), "Arrows / mouse   %s: open   Esc: close" % KeyBindings.hint("ui_accept"), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, LIST.size.x, a)


func _draw_confirm() -> void:
	var r := Rect2(410, 200, 222, 116)
	GauntletUI.plate(self, r, 1.0, 0.4)
	var q := "Back to the title screen?"
	GauntletUI.text(self, r.position + Vector2(0, 30), q, 15, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if page == "confirm_title":
		var note := "Your climb ends. You'll start outside the Pagoda." if Pagoda.is_inside(str(story.get("map", ""))) else "Your progress is saved first."
		GauntletUI.text(self, r.position + Vector2(0, 50), note, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	for i in 2:
		var b := _yes_no_rect(i)
		GauntletUI.card(self, b, i == _sub, 1.0, _t)
		GauntletUI.text(self, b.position + Vector2(0, 21), ["YES", "NO"][i], 15, GauntletUI.GOLD_HI if i == _sub else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


func _draw_team() -> void:
	var k := _page_k
	var party := _party()
	var content: ContentDB = main.get("content")
	# title
	var head := "THE GAUNTLET"
	GauntletUI.ribbon(self, Rect2(20, 12 - (1.0 - k) * 40.0, 276, 26), head, 15, k)
	var tk := KeyBindings.hint("ui_accept")
	var hint := ("%s: pick, then %s on another to swap   Esc: back" % [tk, tk]) if page == "team" else "%s: use   Esc: back" % tk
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
	var xp := roundi(_xp_display)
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
	var xpk: float = 1.0 if lv >= Progression.MAX_LEVEL else float(xp) / float(maxi(1, need))
	GauntletUI.text(self, Vector2(x, card.position.y + 120), "XP", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	GauntletUI.bar(self, Rect2(x + 24, card.position.y + 112, 112, 6), xpk, -1.0, GauntletUI.XP, k)
	GauntletUI.text(self, Vector2(x, card.position.y + 136), "MAX" if lv >= Progression.MAX_LEVEL else "%d to next" % (need - xp), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 136, k)
	# stats
	var sy := card.position.y + 184
	var stats := [["ATK", Progression.stat_at(d.atk, lv)], ["DEF", Progression.stat_at(d.def, lv)], ["SPD", Progression.stat_at(d.spd, lv)]]
	for i in 3:
		var sx := card.position.x + 18 + i * 96
		GauntletUI.card(self, Rect2(sx, sy - 16, 88, 24), false, k)
		GauntletUI.text(self, Vector2(sx + 8, sy + 1), str(stats[i][0]), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
		GauntletUI.text(self, Vector2(sx, sy + 1), str(stats[i][1]), 14, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 80, k)
	# the four moves it knows (an empty slot says what it learns next)
	GauntletUI.text(self, Vector2(card.position.x + 18, sy + 32), "MOVES", 11, GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
	var known := Progression.moveset_of(story, content, id)
	for m in Progression.MOVE_SLOTS:
		var mr := Rect2(card.position.x + 18 + (m % 2) * 138, sy + 40 + (m / 2) * 34, 132, 28)
		GauntletUI.card(self, mr, false, k)
		if m < known.size():
			var mv := content.get_move(known[m])
			var special := Progression.is_special_move(d, content, mv.id)
			GauntletUI.gem(self, mr.position + Vector2(13, 14), 6.0, Stones.color(mv.stone), 0.0, 0.0, k)
			GauntletUI.text(self, mr.position + Vector2(25, 13), mv.name, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 28, k)
			GauntletUI.text(self, mr.position + Vector2(25, 24), "SPECIAL  PWR %d" % mv.power if special else "%s  PWR %d" % [Stones.display_name(mv.stone), mv.power], 9, GauntletUI.GOLD_HI if special else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, k)
			# uses left (they carry between battles until the team is healed: Story.PP_KEY)
			if mv.pp > 0:
				var left := clampi(int(((story.get(Story.PP_KEY, {}) as Dictionary).get(id, {}) as Dictionary).get(mv.id, mv.pp)), 0, mv.pp)
				var pp_col := GauntletUI.TEXT_DIM if left * 4 > mv.pp else (Color("ff8a7a") if left == 0 else GauntletUI.GOLD_HI)
				GauntletUI.text(self, mr.position + Vector2(0, 24), "%d/%d" % [left, mv.pp], 9, pp_col, HORIZONTAL_ALIGNMENT_RIGHT, mr.size.x - 6, k)
		else:
			GauntletUI.gem(self, mr.position + Vector2(13, 14), 6.0, Color.WHITE, 0.0, 0.0, k, true)
			var next := _summary_next(d, lv) if m == known.size() else ""
			GauntletUI.text(self, mr.position + Vector2(25, 18), next.trim_prefix("Next: ") if next != "" else "-", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 28, k)


func _draw_bag_target() -> void:
	var content: ContentDB = main.get("content")
	var it := content.get_item(_use_item)
	var party := _party()
	GauntletUI.plate(self, Rect2(14, 14, 297, 318))
	GauntletUI.ribbon(self, Rect2(27, 25, 271, 25), "USE " + it.name.to_upper(), 13)
	for i in 6:
		var row := _target_row(i)
		var chosen := i == _sub
		GauntletUI.card(self, row, chosen, 1.0, 0.0 if _reduced() else _t)
		if i >= party.size():
			GauntletUI.text(self, row.position + Vector2(49, 26), "Empty slot", 12, GauntletUI.TEXT_DIM)
			continue
		var id := str(party[i])
		var hp := _hp_for(id)
		HeroIcon.draw(self, row.position + Vector2(7, 1), id, chosen and not _reduced() and fmod(_t, 0.8) < 0.4)
		GauntletUI.text(self, row.position + Vector2(52, 17), content.get_character(id).name, 13, GauntletUI.choice_text(chosen), HORIZONTAL_ALIGNMENT_LEFT, 163)
		GauntletUI.text(self, row.position + Vector2(0, 17), "Lv %d" % Progression.level_of(story, id), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 263)
		GauntletUI.bar(self, Rect2(row.position + Vector2(52, 24), Vector2(139, 7)), float(hp.x) / hp.y)
		GauntletUI.text(self, row.position + Vector2(0, 32), "%d / %d" % [hp.x, hp.y], 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 263)
	GauntletUI.text(self, Vector2(26, 349), "↑/↓  Target     %s  Use     Esc  Back" % KeyBindings.hint("ui_accept"), 11, GauntletUI.TEXT_DIM)
	if _sub >= party.size():
		return
	var id := str(party[_sub])
	var hp := _hp_for(id)
	var next := mini(hp.y, hp.x + it.amount)
	var detail := Rect2(324, 14, 302, 318)
	GauntletUI.plate(self, detail)
	GauntletUI.text(self, Vector2(336, 44), content.get_character(id).name, 17, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 278)
	draw_rect(Rect2(337, 58, 276, 139), Color("171c2e"))
	for sprite: Control in _sprites:
		sprite.position = Vector2(410, 63)
	GauntletUI.text(self, Vector2(345, 225), "TREATMENT PREVIEW", 11, GauntletUI.GOLD_HI)
	GauntletUI.text(self, Vector2(345, 252), "%d HP → %d HP" % [hp.x, next], 19)
	var note := "+%d HP  •  Uses one %s" % [next - hp.x, it.name] if next > hp.x else "Already at full HP."
	GauntletUI.text(self, Vector2(345, 281), note, 12, GauntletUI.GOOD if next > hp.x else GauntletUI.TEXT_DIM)


func _draw_bag() -> void:
	var ids := _pocket_items()
	var first := _bag_first()
	var count := mini(BAG_ROWS, ids.size() - first)
	GauntletUI.plate(self, Rect2(14, 14, 330, maxf(178, 102 + count * 35)))
	GauntletUI.ribbon(self, Rect2(80, 22, 200, 24), "BAG", 15)
	for i in POCKETS.size():
		var tab := _tab_rect(i)
		var on := i == _pocket
		GauntletUI.card(self, tab, on, 1.0, 0.0 if _reduced() else _t)
		var center := tab.position + Vector2(19, 15)
		if i == 1:
			GauntletUI.gem(self, center, 6.0, Color("70b8ed"))
		else:
			draw_rect(Rect2(center + Vector2(-5, -4), Vector2(10, 9)), Color("c59b56"))
			draw_rect(Rect2(center + Vector2(-3, -7), Vector2(6, 4)), GauntletUI.GOLD_HI)
			draw_rect(Rect2(center + Vector2(-2, 0), Vector2(4, 2)), Color("654922") if i == 0 else Color("6babb2"))
		GauntletUI.text(self, tab.position + Vector2(31, 19), POCKETS[i], 11, GauntletUI.choice_text(on))
	GauntletUI.text(self, Vector2(26, 341), "←/→  Pocket     ↑/↓  Item     Esc  Back", 11, GauntletUI.TEXT_DIM)
	if ids.is_empty():
		GauntletUI.text(self, Vector2(26, 124), "This pocket is empty.", 15, GauntletUI.TEXT)
		var hint := "Supplies you pick up go here." if _pocket == 0 else "The Stones appear after you choose a starter."
		GauntletUI.text(self, Vector2(26, 149), hint, 12, GauntletUI.TEXT_DIM)
		return
	var bag: Dictionary = story.get("bag", {})
	var content: ContentDB = main.get("content")
	for i in range(first, first + count):
		var row := _bag_row(i - first)
		var selected := i == _sub
		var id := str(ids[i])
		var item: ItemDef = content.items.get(id)
		GauntletUI.card(self, row, selected, 1.0, 0.0 if _reduced() else _t)
		_bag_icon(id, item, row.position + Vector2(23, 16), 0.8)
		GauntletUI.text(self, row.position + Vector2(44, 21), _bag_name(id, item), 14, GauntletUI.choice_text(selected), HORIZONTAL_ALIGNMENT_LEFT, 212)
		if item != null:
			GauntletUI.text(self, row.position + Vector2(0, 21), "x%d" % int(bag.get(id, 0)), 13, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 12)
	if ids.size() > BAG_ROWS:
		var track := Rect2(327, 96, 5, 207)
		var handle := floorf(track.size.y * BAG_ROWS / ids.size())
		var offset := floorf((track.size.y - handle) * first / (ids.size() - BAG_ROWS))
		draw_rect(track, Color("141727"))
		draw_rect(Rect2(track.position + Vector2(0, offset), Vector2(track.size.x, handle)), GauntletUI.GOLD)

	var selected := str(ids[clampi(_sub, 0, ids.size() - 1)])
	var it: ItemDef = content.items.get(selected)
	var detail := Rect2(356, 60, 270, 220)
	GauntletUI.plate(self, detail)
	var center := Vector2(491, 122)
	draw_rect(Rect2(424, 80, 134, 83), Color("171c2e"))
	_bag_icon(selected, it, center, 2.0)
	GauntletUI.text(self, Vector2(367, 186), _bag_name(selected, it), 17, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 248)
	var description := "A gold gauntlet with six sockets for the heroes who trust you."
	if it != null:
		description = it.description
	elif selected == "town_map":
		description = "See where you are and where the Journal's next step leads."
	elif selected.begins_with("stone_"):
		description = "Use this Stone during a wild encounter. It recharges after the battle."
		if Story.stone_awake(story, selected.trim_prefix("stone_")):
			description = "This awakened Stone glows with its own light. Use it during a wild encounter."
	draw_multiline_string(GauntletUI.font(), Vector2(373, 207), description, HORIZONTAL_ALIGNMENT_CENTER, 236, 12, -1, GauntletUI.TEXT)
	if it != null:
		GauntletUI.text(self, Vector2(367, 267), "In bag: %d" % int(bag.get(selected, 0)), 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 248)
	var usable := _bag_can_use()
	var action := ("%s / Enter: open map" if selected == "town_map" else "%s / Enter: choose a target") % KeyBindings.hint("ui_accept")
	if not usable:
		action = "Key item" if _pocket == 2 else ("Everyone is at full HP" if it != null and it.kind == "heal" and not _party().is_empty() else "Battle only" if _pocket == 1 or (it != null and it.kind != "heal") else "No partner to treat")
	GauntletUI.card(self, BAG_ACTION, usable, 1.0, 0.0 if _reduced() else _t)
	GauntletUI.text(self, BAG_ACTION.position + Vector2(0, 26), action, 13, GauntletUI.choice_text(usable), HORIZONTAL_ALIGNMENT_CENTER, BAG_ACTION.size.x)


func _bag_name(id: String, it: ItemDef) -> String:
	if it != null:
		return it.name
	if id.begins_with("stone_"):
		return Stones.display_name(id.trim_prefix("stone_")) + " Stone"
	return "Town Map" if id == "town_map" else "The Gauntlet"


func _bag_icon(id: String, it: ItemDef, center: Vector2, scale: float) -> void:
	if it != null:
		GauntletUI.item_icon(self, center, _icon_kind(it), scale)
	elif id.begins_with("stone_"):
		GauntletUI.gem(self, center, 10.0 * scale, Stones.color(id.trim_prefix("stone_")))
	elif id == "town_map":
		GauntletUI.item_icon(self, center, "item_town_map", scale)
	else:
		GauntletUI.gauntlet(self, center, 0.19 * scale, _stone_colors(), -1, 0.0, 1.0)


func _icon_kind(it: ItemDef) -> String:
	if it.restore_all or it.kind == "tonic":
		return "item_" + it.id
	if it.kind == "heal":
		return "heal" if it.amount < 50 else "big_heal"
	if it.kind == "cure":
		return "item_" + it.id
	return it.kind
