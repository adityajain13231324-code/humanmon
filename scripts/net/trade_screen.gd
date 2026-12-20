class_name TradeScreen
extends GoldDialog
## TRADE with a friend (WAVE / BATTLE / TRADE on a friend): one hero for one hero. Opened on both screens once the
## friend says YES. Each picks a hero from their team or PC; both see both offers; both press CONFIRM; then each game
## swaps the heroes in its own save (Trade.apply) and saves.
##
## Messages (to the friend only): tr_pick {rec}, tr_ok {give, get}, tr_unok, tr_quit. A game swaps only when both
## CONFIRMs name the same two heroes. Changing your pick, or the friend changing theirs, takes both CONFIRMs back.
## Cancel, Esc, the friend leaving or the connection dropping before both confirmed: nothing is traded.

signal done(result: String)   # "traded" | "cancelled" | "left"

var main: Node
var story: Dictionary
var net: OnlineClient
var peer := ""
var friend_owned: Array = []

var mine := ""                  # the hero I give
var theirs: Dictionary = {}     # the hero I get (Trade.clean_record)
var my_ok := false
var their_ok: Dictionary = {}   # their CONFIRM: {"give": their hero, "get": my hero}
var finished := false
var _list: VBoxContainer
var _their_label: Label
var _status: Label
var _confirm: Button
var _cancel: Button
var _rows: Array = []


func _ready() -> void:
	super._ready()
	name = "TradeScreen"
	title = "TRADE WITH %s" % _friend_name().to_upper()
	box = Rect2(60, 26, 520, 308)
	process_mode = Node.PROCESS_MODE_ALWAYS
	on_cancel = cancel
	net.said.connect(_on_said)
	net.peer_left.connect(_on_left)
	_build()
	_refresh()


func _exit_tree() -> void:
	if net != null:
		if net.said.is_connected(_on_said):
			net.said.disconnect(_on_said)
		if net.peer_left.is_connected(_on_left):
			net.peer_left.disconnect(_on_left)


func _friend_name() -> String:
	return str((net.peers.get(peer, {}) as Dictionary).get("name", "your friend")) if net != null else "your friend"


func _content() -> ContentDB:
	return main.get("content")


func _hero_name(id: String) -> String:
	var c := _content()
	return c.get_character(id).name if c != null and c.characters.has(id) else id


# ---------------------------------------------------------------- the screen

func _build() -> void:
	var x := box.position.x + 20
	add_child(GoldDialog.label("YOU GIVE", Rect2(x, 52, 230, 16), 12, GauntletUI.GOLD_HI))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(x, 70)
	scroll.size = Vector2(240, 186)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(228, 0)
	_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_list)
	for o: Dictionary in Trade.offer_list(story, friend_owned):
		var b := GoldDialog.gold_button("%s  Lv %d  (%s)" % [_hero_name(str(o["id"])), int(o["level"]), o["where"]], Rect2(0, 0, 224, 24))
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size = Vector2(224, 24)
		b.name = "Give_" + str(o["id"])
		b.set_meta("id", o["id"])
		b.set_meta("blocked", not bool(o["ok"]))
		if not bool(o["ok"]):
			b.disabled = true
			b.text += "  - they have it"
			b.tooltip_text = str(o["reason"])
		b.pressed.connect(pick.bind(str(o["id"])))
		_list.add_child(b)
		_rows.append(b)
	var rx := box.position.x + 280
	add_child(GoldDialog.label("YOU GET", Rect2(rx, 52, 220, 16), 12, GauntletUI.GOLD_HI))
	_their_label = GoldDialog.label("", Rect2(rx, 72, 220, 120), 13)
	add_child(_their_label)
	_status = GoldDialog.label("", Rect2(box.position.x + 20, 260, box.size.x - 40, 18), 11, GauntletUI.TEXT_DIM)
	add_child(_status)
	_confirm = GoldDialog.gold_button("CONFIRM", Rect2(rx, 210, 100, 30))
	_confirm.name = "Confirm"
	_confirm.pressed.connect(confirm)
	add_child(_confirm)
	_cancel = GoldDialog.gold_button("CANCEL", Rect2(rx + 110, 210, 100, 30))
	_cancel.name = "Cancel"
	_cancel.pressed.connect(cancel)
	add_child(_cancel)
	_confirm.focus_neighbor_right = _confirm.get_path_to(_cancel)
	_cancel.focus_neighbor_left = _cancel.get_path_to(_confirm)
	var first: Button = null
	for b: Button in _rows:
		b.focus_neighbor_right = b.get_path_to(_confirm)
		if first == null and not b.disabled:
			first = b
	(first if first != null else _cancel).grab_focus.call_deferred()


func _refresh() -> void:
	for b: Button in _rows:
		var id := str(b.get_meta("id"))
		b.add_theme_color_override("font_color", GauntletUI.GOOD if id == mine else GauntletUI.TEXT)
		b.add_theme_color_override("font_disabled_color", GauntletUI.TEXT_DIM * Color(1, 1, 1, 0.5))
		b.disabled = bool(b.get_meta("blocked")) or finished or (my_ok and id != mine)   # your pick is locked while you've confirmed
	if theirs.is_empty():
		_their_label.text = "Waiting for %s to pick a hero..." % _friend_name()
	else:
		var moves: Array = []
		for mid in theirs.get("mv", []):
			if _content().moves.has(str(mid)):
				moves.append(_content().get_move(str(mid)).name)
		_their_label.text = "%s  Lv %d\n%s" % [_hero_name(str(theirs["id"])), int(theirs["lv"]), "\n".join(moves)]
	var both := mine != "" and not theirs.is_empty()
	_confirm.disabled = not both or my_ok or finished
	_confirm.text = "CONFIRMED" if my_ok else "CONFIRM"
	if finished:
		return
	if mine == "":
		_status.text = "Pick a hero to give. It swaps into the same spot as the hero you get."
	elif theirs.is_empty():
		_status.text = "You offer %s. Waiting for %s's offer..." % [_hero_name(mine), _friend_name()]
	elif not my_ok:
		_status.text = "%s for %s. Press CONFIRM if that's the trade you want." % [_hero_name(mine), _hero_name(str(theirs["id"]))]
	elif their_ok.is_empty():
		_status.text = "Waiting for %s to confirm..." % _friend_name()


# ---------------------------------------------------------------- actions

## Offer a hero (team or PC). Takes both CONFIRMs back.
func pick(id: String) -> void:
	if finished or my_ok or not Trade.owned(story).has(id) or friend_owned.has(id):
		return
	mine = id
	their_ok = {}
	net.say({"k": "tr_pick", "rec": Trade.record(story, _content(), id)}, peer)
	_sfx("menu_select")
	_refresh()


func confirm() -> void:
	if finished or my_ok or mine == "" or theirs.is_empty():
		return
	var why := Trade.problem(story, mine, theirs)
	if why != "":
		_status.text = why
		_sfx("error")
		return
	my_ok = true
	net.say({"k": "tr_ok", "give": mine, "get": str(theirs["id"])}, peer)
	_sfx("confirm")
	_try_commit()
	_refresh()


func cancel() -> void:
	if finished:
		return
	net.say({"k": "tr_quit"}, peer)
	_end("cancelled", "Trade cancelled. Nothing was traded.")


func _on_said(from: String, d: Dictionary) -> void:
	if from != peer or finished:
		return
	match str(d.get("k", "")):
		"tr_pick":
			var rec := Trade.clean_record(_content(), d.get("rec"))
			if rec.is_empty() or Trade.owned(story).has(str(rec["id"])):
				return   # a hero you already have can't come to you (their list shows it greyed out)
			theirs = rec
			their_ok = {}
			if my_ok:
				my_ok = false   # their offer changed: confirm again
				net.say({"k": "tr_unok"}, peer)
			_refresh()
		"tr_ok":
			their_ok = {"give": str(d.get("give", "")), "get": str(d.get("get", ""))}
			_try_commit()
			_refresh()
		"tr_unok":
			their_ok = {}
			_refresh()
		"tr_quit":
			_end("cancelled", "%s cancelled the trade. Nothing was traded." % _friend_name())


func _on_left(id: String) -> void:
	if id == peer and not finished:
		_end("left", "%s left. Nothing was traded." % _friend_name())


## Both confirmed the same two heroes: swap them in this save and save.
func _try_commit() -> void:
	if finished or not my_ok or their_ok.is_empty() or theirs.is_empty():
		return
	if str(their_ok["give"]) != str(theirs["id"]) or str(their_ok["get"]) != mine:
		return
	var got := str(theirs["id"])
	var gave := mine
	var why := Trade.apply(story, gave, theirs)
	if why != "":
		_end("cancelled", "The trade couldn't happen: " + why)
		return
	var err := str(main.call("save_now")) if main != null and main.has_method("save_now") else ""
	_end("traded", "Trade done! %s left with %s and %s joined you.%s" % [_hero_name(gave), _friend_name(), _hero_name(got),
			"" if err == "" else " (Saving failed: %s)" % err])


func _end(result: String, text: String) -> void:
	finished = true
	_status.text = text
	_status.add_theme_color_override("font_color", GauntletUI.GOOD if result == "traded" else GauntletUI.WARN)
	_confirm.disabled = true
	for b: Button in _rows:
		b.disabled = true
	_cancel.text = "CLOSE"
	if _cancel.pressed.is_connected(cancel):
		_cancel.pressed.disconnect(cancel)
	_cancel.pressed.connect(_close)
	on_cancel = _close
	_cancel.grab_focus()
	if main != null and main.has_method("toast"):
		main.call("toast", text)
	done.emit(result)


func _close() -> void:
	_sfx("menu_back")
	queue_free()


func _sfx(n: String) -> void:
	if main != null:
		main.call("sfx", n)
