class_name OnlineScreen
extends GoldDialog
## PLAY WITH FRIENDS, opened from the Esc menu's ONLINE row.
## Host a room (get a 4 letter code to send your friend) or join one with a friend's code. While in a room it
## lists who is there and where they are. Your story is never shared: you each play your own.

signal closed

const MAX_CODE := 4

## The title screen's MULTIPLAYER box: explains how it works first, and ENTER YOUR WORLD loads your story.
const LOBBY_NOTE := "Multiplayer continues YOUR world and YOUR save, right where you left it. Host a room and send the code, or join a friend's. Friends come in with their own saves and teams: you walk the same maps, wave, and battle each other team against team. Friend battles never change a save: no XP, no lost HP, no used items."

var lobby := false
var main: Node
var ow: Node                        # the OverworldScreen (your map, spot and name)
var story: Dictionary
var net: OnlineClient
var _body: Control
var _mode := ""                     # "", "join"
var _code: LineEdit
var _status := ""
var _error := ""
var _typed := ""                    # the room code typed so far (kept if joining fails)
var _last := ""                     # "host" or "join": where a failure sends you back to


func _ready() -> void:
	super._ready()
	title = "MULTIPLAYER" if lobby else "PLAY WITH FRIENDS"
	box = Rect2(70, 34, 500, 292)
	process_mode = Node.PROCESS_MODE_ALWAYS
	on_cancel = _close
	net = OnlineClient.shared()
	net.prewake()
	net.status_changed.connect(_on_status)
	net.joined.connect(_on_change)
	net.peer_joined.connect(_on_change)
	net.peer_left.connect(_on_change)
	net.peer_state.connect(_on_state)
	net.failed.connect(_on_failed)
	_rebuild()


func _exit_tree() -> void:
	for pair in [[net.status_changed, _on_status], [net.joined, _on_change], [net.peer_joined, _on_change],
			[net.peer_left, _on_change], [net.peer_state, _on_state], [net.failed, _on_failed]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


func _close() -> void:
	if main != null:
		main.call("sfx", "menu_back")
	closed.emit()
	queue_free()


func _sfx(n: String) -> void:
	if main != null:
		main.call("sfx", n)


# ---------------------------------------------------------------- what's shown

func _rebuild() -> void:
	if _body != null:
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var x := box.position.x + 30
	var w := box.size.x - 60
	var first: Control = null
	on_cancel = _close
	if net.server == "":
		net.server = OnlineClient.configured_server()
	if lobby and story.is_empty():
		_note(x, w)
		_text("You need a story to play online. Start one, then come back here.", Rect2(x, 178, w, 40), 13, GauntletUI.GOLD_HI)
		first = _two("STORY MODE", func(): _close(); main.call("show_story_intro"), "BACK", _close)
	elif net.server == "":
		_text("Online play isn't switched on in this copy of the game yet.", Rect2(x, 70, w, 40), 15)
		_text("It needs the HUMANMON online server address in data/online.json.", Rect2(x, 112, w, 40), 12, GauntletUI.TEXT_DIM)
		first = _button("CLOSE", Rect2(x + w * 0.5 - 95, ROW_Y, 190, 32), _close)
	elif net.in_room():
		_text("ROOM CODE", Rect2(x, 56, w, 20), 12, GauntletUI.TEXT_DIM)
		_text(net.room, Rect2(x, 72, w, 40), 34, GauntletUI.GOLD_HI)
		_text("Send this code to your friend. Up to 4 can play.", Rect2(x, 114, w, 20), 12, GauntletUI.TEXT_DIM)
		var lines: Array[String] = ["%s (you) - %s" % [_my_name(), _place(_my_map())]]
		for p in net.peers.values():
			lines.append("%s - %s" % [p["name"], _place(str((p["state"] as Dictionary).get("map", "")))])
		if net.peers.is_empty():
			lines.append("Waiting for a friend to join...")
		_text("\n".join(lines), Rect2(x, 136, w, 62), 13)
		var via := "fast connection" if net.transport == "ws" else "safe mode for strict wifi"
		var tip := "BATTLE a friend here, or on the map click them to wave or trade." if not net.peers.is_empty() else "Your friend joins with this code."
		_text("Connected (%s). %s" % [via, tip], Rect2(x, 198, w, 26), 10, GauntletUI.GOOD)
		# one BATTLE button per friend (up to 3): you both land on your maps and the request goes out at once,
		# the friend's YES is the ready check, and after the fight you're offered a rematch
		var ids: Array = net.peers.keys().slice(0, 3)
		var battle_buttons: Array = []
		for i in ids.size():
			var id := str(ids[i])
			var bw := (w - 20.0) / ids.size()
			var friend := str((net.peers[id] as Dictionary).get("name", "friend")).substr(0, 10).to_upper()
			battle_buttons.append(_button("BATTLE " + friend, Rect2(x + 10 + i * bw, 228, bw - 8, 30), _battle.bind(id)))
		if lobby:
			first = _two("ENTER YOUR WORLD", _enter, "LEAVE ROOM", _leave)
		else:
			first = _two("BACK TO THE MAP", _close, "LEAVE ROOM", _leave)
		if not battle_buttons.is_empty():
			first = battle_buttons[0]
	elif net.busy():
		_text(_status if _status != "" else "Connecting...", Rect2(x, 96, w, 40), 15)
		_text("The free server naps when nobody plays. Waking it can take a minute or two. Keep this open.", Rect2(x, 140, w, 40), 12, GauntletUI.TEXT_DIM)
		first = _button("CANCEL", Rect2(x + w * 0.5 - 95, ROW_Y, 190, 32), _leave)
	elif _mode == "join":
		_text("Type your friend's 4 letter room code.", Rect2(x, 64, w, 24), 14)
		_code = LineEdit.new()
		_code.name = "RoomCode"
		_code.position = Vector2(x + w * 0.5 - 90, 98)
		_code.size = Vector2(180, 42)
		_code.max_length = MAX_CODE
		_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_code.placeholder_text = "_ _ _ _"
		_code.text = _typed
		_code.add_theme_font_override("font", GauntletUI.font())
		_code.add_theme_font_size_override("font_size", 26)
		_code.text_changed.connect(func(t: String):
			var up := t.to_upper()
			if up != t:
				var at := _code.caret_column
				_code.text = up
				_code.caret_column = at
			_typed = _code.text)
		_code.text_submitted.connect(func(_t): _join())
		_body.add_child(_code)
		if _error != "":
			_text(_error, Rect2(x, 150, w, 60), 12, GauntletUI.BAD)
		else:
			_text("Letters only. Your friend sees it on their screen after HOST A ROOM.", Rect2(x, 150, w, 40), 11, GauntletUI.TEXT_DIM)
		var back_out := func(): _mode = ""; _error = ""; _sfx("menu_back"); _rebuild()
		var join_btn := _two("JOIN", _join, "BACK", back_out)
		_code.focus_neighbor_bottom = _code.get_path_to(join_btn)
		join_btn.focus_neighbor_top = join_btn.get_path_to(_code)
		on_cancel = back_out   # Esc here goes back a step, not out of the whole box
		_code.grab_focus.call_deferred()
		_code.caret_column = _typed.length()
		return
	else:
		if lobby:
			_note(x, w)
		else:
			_text("Play with friends on the same maps. You each keep your own story and team.", Rect2(x, 58, w, 44), 14)
			_text("Click a friend on the map (or face them and press %s) to wave, battle or trade." % KeyBindings.hint("ui_accept"), Rect2(x, 100, w, 40), 12, GauntletUI.TEXT_DIM)
		if _error != "":
			_text(_error, Rect2(x, 140, w, 30), 11, GauntletUI.BAD)
		first = _button("HOST A ROOM", Rect2(x + w * 0.5 - 110, 174, 220, 32), _host)
		_button("JOIN A ROOM", Rect2(x + w * 0.5 - 110, 214, 220, 32), func(): _mode = "join"; _error = ""; _sfx("menu_select"); _rebuild())
		_button("BACK", Rect2(x + w * 0.5 - 110, ROW_Y, 220, 32), _close)
	if first != null:
		first.grab_focus.call_deferred()


const ROW_Y := 270.0

## The title screen's explanation, in four short lines.
func _note(x: float, w: float) -> void:
	_text("Continue YOUR world and YOUR save, right where you left it.", Rect2(x, 54, w, 18), 13, GauntletUI.GOLD_HI)
	_text("Host a room and send the code, or join a friend's.\nFriends come with their own saves and teams: walk the same maps, wave,\nbattle (no save changes) or trade heroes. Click a friend to start.", Rect2(x, 76, w, 60), 12)


## Two buttons side by side on the bottom row, with a gap. Returns the first.
func _two(a: String, on_a: Callable, b: String, on_b: Callable) -> Button:
	var x := box.position.x + 30
	var w := box.size.x - 60
	var first := _button(a, Rect2(x + 10, ROW_Y, w * 0.5 - 18, 32), on_a)
	var second := _button(b, Rect2(x + w * 0.5 + 8, ROW_Y, w * 0.5 - 18, 32), on_b)
	first.focus_neighbor_right = first.get_path_to(second)
	second.focus_neighbor_left = second.get_path_to(first)
	return first


func _text(s: String, r: Rect2, size := 14, col := GauntletUI.TEXT) -> Label:
	var l := GoldDialog.label(s, r, size, col)
	_body.add_child(l)
	return l


func _button(s: String, r: Rect2, on_press: Callable) -> Button:
	var b := GoldDialog.gold_button(s, r)
	b.pressed.connect(on_press)
	_body.add_child(b)
	return b


func _my_name() -> String:
	return str(story.get("name", Story.DEFAULT_NAME)) if story != null else Story.DEFAULT_NAME


func _my_map() -> String:
	return str(story.get("map", "")) if story != null else ""


## A map id as a place name ("kogane_crossing" -> "Kogane Crossing"), from the map file when it has one.
func _place(map_id: String) -> String:
	if map_id == "":
		return "somewhere"
	var path := "res://data/maps/%s.json" % map_id
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) == TYPE_DICTIONARY and str(data.get("name", "")) != "":
			return str(data["name"])
	return map_id.replace("_", " ").capitalize()


func _my_state() -> Dictionary:
	var layer: Variant = ow.get_node_or_null("OnlineLayer") if ow != null else null
	if layer != null:
		return layer.call("my_state")
	return {"map": _my_map()}


# ---------------------------------------------------------------- actions

func _host() -> void:
	_error = ""
	_last = "host"
	_sfx("menu_select")
	net.host(_my_name(), _my_state())
	_rebuild()


func _join() -> void:
	var code := _code.text.strip_edges().to_upper() if _code != null else ""
	if code.length() != MAX_CODE:
		_sfx("error")
		_error = "A room code has 4 letters."
		_rebuild()
		return
	_error = ""
	_mode = ""
	_last = "join"
	_sfx("menu_select")
	net.join(code, _my_name(), _my_state())
	_rebuild()


## A room's BATTLE button: the request goes out from the map (OnlineLayer takes main.online_next), so from the title
## screen it enters your world first, and from the Esc menu it closes the menu.
func _battle(id: String) -> void:
	_sfx("menu_select")
	main.set("online_next", {"kind": "battle", "peer": id})
	if lobby:
		_enter()
	else:
		_close()


## Title screen MULTIPLAYER: into your own story, with the room still open.
func _enter() -> void:
	_sfx("menu_select")
	closed.emit()
	queue_free()
	main.call("show_overworld")


func _leave() -> void:
	_sfx("menu_back")
	net.leave()
	_rebuild()


func _on_status(_s: String, detail: String) -> void:
	_status = detail
	_rebuild()


func _on_change(_a = null, _b = null) -> void:
	_rebuild()


func _on_state(_id: String, _s: Dictionary) -> void:
	_rebuild()


func _on_failed(_code: String, text: String) -> void:
	_error = text
	if _last == "join":
		_mode = "join"   # back to the code, still typed, with the reason under it
	_rebuild()
