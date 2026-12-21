class_name TradeScreen
extends GoldDialog
## TRADE with a friend (WAVE / BATTLE / TRADE on a friend): one hero for one hero. Opened on both screens once the
## friend says YES. Each picks a hero from their team or PC; both see both offers; both press CONFIRM; then each game
## swaps the heroes in its own save (Trade.apply) and saves.
##
## Messages (to the friend only): tr_pick {rec}, tr_ok {give, get}, tr_unok, tr_quit. A game swaps only when both
## CONFIRMs name the same two heroes. Changing your pick, or the friend changing theirs, takes both CONFIRMs back.
## Cancel, Esc, the friend leaving or the connection dropping before both confirmed: nothing is traded.
## Any hero can be offered, even one the friend already has (Trade.apply joins the two copies into one).
##
## Look (Dec 21 2026 redesign): your heroes on the left as rows with their icon, level and a TEAM / PC tag (a list
## that scrolls smoothly); two big cards on the right, YOU GIVE and YOU GET, with an arrow between them; a status
## line; CONFIRM and CANCEL. The hybrid pattern of the other menus: invisible Buttons take keys, mouse and the tests,
## and _draw paints everything.

signal done(result: String)   # "traded" | "cancelled" | "left"


## The list window: clips both the rows' drawing and their clicks.
class ListLayer extends Control:
	var fn: Callable
	func _draw() -> void:
		fn.call(self)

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
var result := ""
var _status: Label
var _status_text := ""
var _status_col := GauntletUI.TEXT_DIM
var _confirm: Button
var _cancel: Button
var _rows: Array = []
var _offers: Array = []         # Trade.offer_list rows, same order as _rows
var _clip: ListLayer            # the list window: rows outside it are neither drawn nor clickable
var _scroll := 0.0              # drawn scroll (glides to _scroll_to)
var _scroll_to := 0.0
var _hl := Rect2()              # the gold highlight glides to the focused button
var _picked_t := -10.0          # when the offer last changed (the YOU GIVE card pops)
var _got_t := -10.0             # when their offer last changed (the YOU GET card pops)

const BOX := Rect2(32, 22, 576, 318)
const LIST := Rect2(46, 62, 188, 212)        # the window of your heroes
const ROW_H := 42.0
const ROW_GAP := 2.0
const CARD_GIVE := Rect2(246, 48, 156, 226)
const CARD_GET := Rect2(438, 48, 156, 226)
const CONFIRM_R := Rect2(330, 300, 128, 28)
const CANCEL_R := Rect2(466, 300, 128, 28)
const STATUS_R := Rect2(46, 280, 548, 16)


func _ready() -> void:
	super._ready()
	name = "TradeScreen"
	title = "TRADE WITH %s" % _friend_name().to_upper()
	box = BOX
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
	return main.get("content") if main != null else null


func _hero_name(id: String) -> String:
	var c := _content()
	return c.get_character(id).name if c != null and c.characters.has(id) else id


func _reduced() -> bool:
	var s: Variant = main.get("settings") if main != null else null
	return s is Dictionary and bool((s as Dictionary).get("reduced_motion", false))


# ---------------------------------------------------------------- the screen

func _build() -> void:
	_clip = ListLayer.new()
	_clip.fn = _draw_list
	_clip.name = "List"
	_clip.position = LIST.position
	_clip.size = LIST.size
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_clip)
	_offers = Trade.offer_list(story, friend_owned)
	for i in _offers.size():
		var o: Dictionary = _offers[i]
		var id := str(o["id"])
		var b := GoldDialog.ghost(Button.new())
		b.text = "%s  Lv %d  (%s)" % [_hero_name(id), int(o["level"]), o["where"]]
		b.name = "Give_" + id
		b.set_meta("id", id)
		b.focus_mode = Control.FOCUS_ALL
		b.position = Vector2(0, i * (ROW_H + ROW_GAP))
		b.size = Vector2(LIST.size.x - 8, ROW_H)
		b.pressed.connect(pick.bind(id))
		b.focus_entered.connect(_follow.bind(i))
		b.gui_input.connect(_on_list_input)
		_clip.add_child(b)
		_rows.append(b)
	_clip.gui_input.connect(_on_list_input)
	_status = GoldDialog.label("", STATUS_R, 11, GauntletUI.TEXT_DIM)
	_status.visible = false   # _draw paints the status line; the Label keeps its text for anyone reading it
	add_child(_status)
	_confirm = _ghost_button("CONFIRM", "Confirm", CONFIRM_R)
	_confirm.pressed.connect(confirm)
	_cancel = _ghost_button("CANCEL", "Cancel", CANCEL_R)
	_cancel.pressed.connect(cancel)
	_link_focus()
	(_rows[0] as Button if not _rows.is_empty() else _cancel).grab_focus.call_deferred()


func _ghost_button(text: String, node_name: String, r: Rect2) -> Button:
	var b := GoldDialog.ghost(Button.new())
	b.text = text
	b.name = node_name
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	add_child(b)
	return b


## Up / Down walk the list (the ends stay put), Right goes to CONFIRM (or CANCEL), Left from the buttons comes back.
func _link_focus() -> void:
	var right: Button = _cancel if _confirm.disabled else _confirm
	for i in _rows.size():
		var b: Button = _rows[i]
		b.focus_neighbor_top = b.get_path_to(_rows[maxi(0, i - 1)])
		b.focus_neighbor_bottom = b.get_path_to(_rows[mini(_rows.size() - 1, i + 1)])
		b.focus_neighbor_left = NodePath(".")
		b.focus_neighbor_right = b.get_path_to(right)
	_confirm.focus_neighbor_right = _confirm.get_path_to(_cancel)
	_confirm.focus_neighbor_left = _confirm.get_path_to(_back_row())
	_cancel.focus_neighbor_left = _cancel.get_path_to(_back_row() if _confirm.disabled else _confirm)
	for b: Button in [_confirm, _cancel]:
		b.focus_neighbor_top = NodePath(".")
		b.focus_neighbor_bottom = NodePath(".")


## The row Left from the buttons goes back to: your offer, or the first one in view.
func _back_row() -> Control:
	if _rows.is_empty():
		return _cancel
	var i := _offers.map(func(o): return str(o["id"])).find(mine)
	if i < 0:
		i = int(ceilf(_scroll_to / (ROW_H + ROW_GAP)))
	return _rows[clampi(i, 0, _rows.size() - 1)]


## Keep the focused row inside the window (the list glides there).
func _follow(i: int) -> void:
	var top := i * (ROW_H + ROW_GAP)
	if top < _scroll_to:
		_scroll_to = top
	elif top + ROW_H > _scroll_to + LIST.size.y:
		_scroll_to = top + ROW_H - LIST.size.y
	_scroll_to = clampf(_scroll_to, 0.0, _max_scroll())


func _max_scroll() -> float:
	return maxf(0.0, _rows.size() * (ROW_H + ROW_GAP) - ROW_GAP - LIST.size.y)


func _on_list_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_to = clampf(_scroll_to + (-1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * ROW_H, 0.0, _max_scroll())
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	super._process(delta)
	var k := 1.0 if _reduced() else minf(1.0, delta * 14.0)
	_scroll = lerpf(_scroll, _scroll_to, k)
	if absf(_scroll - _scroll_to) < 0.3:
		_scroll = _scroll_to
	for i in _rows.size():
		(_rows[i] as Button).position.y = i * (ROW_H + ROW_GAP) - _scroll
	_clip.queue_redraw()
	var fo := get_viewport().gui_get_focus_owner()
	if fo is Button and (fo == _confirm or fo == _cancel or _rows.has(fo)):
		var target := Rect2(fo.global_position - global_position, fo.size)
		var g := minf(1.0, delta * 20.0)
		_hl = target if _hl.size == Vector2.ZERO or _reduced() else Rect2(_hl.position.lerp(target.position, g), _hl.size.lerp(target.size, g))


func _refresh() -> void:
	for b: Button in _rows:
		var id := str(b.get_meta("id"))
		b.disabled = finished or (my_ok and id != mine)   # your pick is locked while you've confirmed
	var both := mine != "" and not theirs.is_empty()
	_confirm.disabled = not both or my_ok or finished
	_confirm.text = "CONFIRMED" if my_ok else "CONFIRM"
	_link_focus()
	if finished:
		return
	var t := ""
	if mine == "":
		t = "Pick a hero to give. The hero you get takes its spot."
	elif theirs.is_empty():
		t = "You offer %s. Waiting for %s's offer..." % [_hero_name(mine), _friend_name()]
	elif not my_ok:
		t = "%s for %s. Press CONFIRM if that's the trade you want." % [_hero_name(mine), _hero_name(str(theirs["id"]))]
		if Trade.joins_copy(story, mine, str(theirs["id"])):
			t = "%s for %s. You have one: they join into one (the stronger stays)." % [_hero_name(mine), _hero_name(str(theirs["id"]))]
	elif their_ok.is_empty():
		t = "Waiting for %s to confirm..." % _friend_name()
	_set_status(t, GauntletUI.TEXT_DIM)


func _set_status(t: String, col: Color) -> void:
	_status_text = t
	_status_col = col
	_status.text = t


## What the hero you get brings: name, level and moves (also what the tests read).
func their_text() -> String:
	if theirs.is_empty():
		return ""
	var moves: Array = []
	for mid in theirs.get("mv", []):
		if _content() != null and _content().moves.has(str(mid)):
			moves.append(_content().get_move(str(mid)).name)
	return "%s  Lv %d\n%s" % [_hero_name(str(theirs["id"])), int(theirs["lv"]), "\n".join(moves)]


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	super._draw()
	var a := 1.0   # the dialog fades in through its modulate
	draw_rect(LIST.grow(2), Color(0, 0, 0, 0.22 * a))
	GauntletUI.text(self, Vector2(LIST.position.x, LIST.position.y - 6), "YOUR HEROES", 11, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	GauntletUI.text(self, Vector2(LIST.position.x, LIST.position.y - 6), str(_rows.size()), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, LIST.size.x - 6, a)
	var fo := get_viewport().gui_get_focus_owner()
	# the two cards and the arrow between them
	_draw_card(CARD_GIVE, "YOU GIVE", _mine_rec(), true, a)
	_draw_card(CARD_GET, "YOU GET", theirs, false, a)
	_draw_swap_arrow(Vector2((CARD_GIVE.end.x + CARD_GET.position.x) * 0.5, CARD_GIVE.get_center().y - 6), a)
	# status line, then CONFIRM / CANCEL
	GauntletUI.text(self, Vector2(STATUS_R.position.x, STATUS_R.position.y + 11), _status_text, 11, _status_col, HORIZONTAL_ALIGNMENT_CENTER, STATUS_R.size.x, a)
	_draw_button(_confirm, CONFIRM_R, fo == _confirm, GauntletUI.GOOD, a)
	_draw_button(_cancel, CANCEL_R, fo == _cancel, GauntletUI.GOLD if finished else GauntletUI.BAD, a)
	GauntletUI.text(self, Vector2(LIST.position.x, CONFIRM_R.position.y + 18), "Arrows / mouse   %s: offer   Esc: cancel" % KeyBindings.hint("ui_accept"), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, a)


## The rows (in the list window's own coordinates), the fades at its ends and the scroll bar.
func _draw_list(ci: Control) -> void:
	var a := 1.0   # the dialog fades in through its modulate
	var fo := get_viewport().gui_get_focus_owner()
	for i in _rows.size():
		var b: Button = _rows[i]
		var r := Rect2(b.position, b.size)
		if r.end.y <= 0.0 or r.position.y >= LIST.size.y:
			continue
		_draw_row(ci, r, _offers[i], b, b == fo, a)
	# rows slide under a soft fade at the ends, and a thin bar shows where you are
	if _scroll > 1.0:
		_fade_edge(ci, Rect2(0, 0, LIST.size.x - 6, 10), true, a)
	if _scroll < _max_scroll() - 1.0:
		_fade_edge(ci, Rect2(0, LIST.size.y - 10, LIST.size.x - 6, 10), false, a)
	if _max_scroll() > 0.0:
		var track := Rect2(LIST.size.x - 4, 0, 3, LIST.size.y)
		ci.draw_rect(track, Color(1, 1, 1, 0.08 * a))
		var th := maxf(16.0, track.size.y * LIST.size.y / (LIST.size.y + _max_scroll()))
		ci.draw_rect(Rect2(track.position.x, (track.size.y - th) * (_scroll / _max_scroll()), 3, th), Color(GauntletUI.GOLD, 0.85 * a))


func _fade_edge(ci: CanvasItem, r: Rect2, top: bool, a: float) -> void:
	for i in 5:
		var y := r.position.y + (i * 2.0 if top else r.size.y - (i + 1) * 2.0)
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, 2), Color(Color("10121e"), (0.7 - i * 0.14) * a))


func _draw_row(ci: CanvasItem, r: Rect2, o: Dictionary, b: Button, focused: bool, a: float) -> void:
	var id := str(o["id"])
	var picked := id == mine
	var dim := a * (0.45 if b.disabled and not picked else 1.0)
	GauntletUI.card(ci, r, false, dim)
	if picked:
		ci.draw_rect(r.grow(-1), Color(GauntletUI.GOOD, 0.16 * a))
		ci.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(GauntletUI.GOOD, a))
	var hl := Rect2(_hl.position - LIST.position, _hl.size)
	if focused and _hl.has_area():
		ci.draw_rect(hl, Color(GauntletUI.SELECT_FILL, 0.55 * a))
		GauntletUI.selection(ci, hl, a, 0.0 if _reduced() else _t, false)
	HeroIcon.draw(ci, r.position + Vector2(3, 1), id, focused and not _reduced() and fmod(_t, 0.8) < 0.4)
	var c := _content()
	var stone := c.get_character(id).stone if c != null and c.characters.has(id) else ""
	var name_col := GauntletUI.GOOD.lightened(0.3) if picked else GauntletUI.choice_text(focused)
	GauntletUI.text(ci, r.position + Vector2(46, 17), _hero_name(id), 13, name_col, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - (66 if picked else 50), dim)
	if stone != "":
		GauntletUI.gem(ci, r.position + Vector2(51, 29), 4.0, Stones.color(stone), 0.0, 0.0, dim)
	GauntletUI.text(ci, r.position + Vector2(58, 33), "Lv %d" % int(o["level"]), 11, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, -1, dim)
	var team := str(o["where"]) == "team"
	_tag(ci, Rect2(r.end.x - 40, r.position.y + 24, 34, 13), "TEAM" if team else "PC", Color("58a8f0") if team else Color("a8a6b8"), dim)
	if picked:
		_check_mark(ci, r.end - Vector2(16, 30), GauntletUI.GOOD, a)


## A small rounded tag (TEAM, PC, READY...).
func _tag(ci: CanvasItem, r: Rect2, s: String, col: Color, a: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.darkened(0.6), 0.92 * a)
	sb.border_color = Color(col, 0.9 * a)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	ci.draw_style_box(sb, r)
	ci.draw_string(GauntletUI.font(), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 3.5), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(col.lightened(0.45), a))


func _check_mark(ci: CanvasItem, p: Vector2, col: Color, a: float) -> void:
	ci.draw_polyline(PackedVector2Array([p, p + Vector2(4, 4), p + Vector2(11, -4)]), Color(col, a), 2.5, true)


func _mine_rec() -> Dictionary:
	return {} if mine == "" else Trade.record(story, _content(), mine)


## A big card: the hero's icon at twice the size, name, level, Stone, where it is and its moves. Empty: waiting.
func _draw_card(r: Rect2, head: String, rec: Dictionary, give: bool, a: float) -> void:
	var since := _t - (_picked_t if give else _got_t)
	var pop := 0.0 if _reduced() else clampf(1.0 - since / 0.25, 0.0, 1.0)
	var ready := my_ok if give else (not their_ok.is_empty() and str(their_ok.get("give", "")) == str(theirs.get("id", "-")))
	GauntletUI.plate(self, r.grow(pop * 3.0), a, 0.35 if ready else 0.0, false)
	GauntletUI.ribbon(self, Rect2(r.position.x + 18, r.position.y - 2, r.size.x - 36, 20), head, 12, a)
	if rec.is_empty():
		_draw_empty(r, give, a)
		return
	var id := str(rec["id"])
	var c := _content()
	var d: CharacterDef = c.get_character(id) if c != null and c.characters.has(id) else null
	var sc := Stones.color(d.stone) if d != null else GauntletUI.GOLD
	var center := Vector2(r.get_center().x, r.position.y + 66)
	for i in 3:
		draw_circle(center, 38.0 - i * 9.0, Color(sc, 0.08 * a))
	draw_set_transform(Vector2(center.x, center.y + 34), 0.0, Vector2(1, 0.28))
	draw_circle(Vector2.ZERO, 30, Color(0, 0, 0, 0.35 * a))
	draw_set_transform(Vector2.ZERO)
	var frame := Rect2(HeroIcon.SIZE if (not _reduced() and fmod(_t, 0.9) < 0.45) else 0, 0, HeroIcon.SIZE, HeroIcon.SIZE)
	draw_texture_rect_region(HeroIcon.texture(id), Rect2((center - Vector2(40, 42)).round(), Vector2(80, 80)), frame, Color(1, 1, 1, a))
	GauntletUI.text(self, Vector2(r.position.x, r.position.y + 124), _hero_name(id), 15, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, a)
	GauntletUI.text(self, Vector2(r.position.x + 12, r.position.y + 143), "Lv %d" % int(rec.get("lv", 1)), 12, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	if d != null:
		GauntletUI.stone_badge(self, Vector2(r.position.x + 52, r.position.y + 139), d.stone, a, 10)
	if give:
		var team := (story.get("party", []) as Array).has(id)
		_tag(self, Rect2(r.end.x - 44, r.position.y + 133, 34, 13), "TEAM" if team else "PC", Color("58a8f0") if team else Color("a8a6b8"), a)
	var mv: Array = rec.get("mv", [])
	for i in mini(4, mv.size()):
		if c == null or not c.moves.has(str(mv[i])):
			continue
		var m := c.get_move(str(mv[i]))
		var my := r.position.y + 152 + i * 14
		GauntletUI.gem(self, Vector2(r.position.x + 18, my + 6), 3.5, Stones.color(m.stone), 0.0, 0.0, a)
		GauntletUI.text(self, Vector2(r.position.x + 26, my + 10), m.name, 10, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 34, a)
	# a hero the other side already has joins theirs (Trade.apply): say so on the card, without blocking anything
	var note := ""
	if give and friend_owned.has(id):
		note = "THEY HAVE ONE: THEY JOIN"
	elif not give and Trade.joins_copy(story, mine, id):
		note = "YOU HAVE ONE: THEY JOIN"
	if note != "":
		_tag(self, Rect2(r.position.x + 8, r.end.y - 18, r.size.x - 16, 13), note, GauntletUI.WARN, a)
	if finished and result == "traded":
		_tag(self, Rect2(r.get_center().x - 36, r.position.y + 20, 72, 15), "SENT" if give else "JOINED YOU", GauntletUI.GOOD, a)
	elif ready:
		_tag(self, Rect2(r.get_center().x - 30, r.position.y + 20, 60, 15), "READY", GauntletUI.GOOD, a)


## The empty card: a slowly turning dashed ring around a gem, so it reads as a spot waiting to be filled.
func _draw_empty(r: Rect2, give: bool, a: float) -> void:
	var c := Vector2(r.get_center().x, r.position.y + 70)
	var still := _reduced()
	var pulse := 0.5 if still else 0.5 + 0.5 * sin(_t * 3.0)
	var n := 24
	for i in n:
		if i % 2 == 1:
			continue
		var a0 := TAU * i / n + (0.0 if still else _t * 0.6)
		var a1 := TAU * (i + 1) / n + (0.0 if still else _t * 0.6)
		draw_line(c + Vector2(cos(a0), sin(a0)) * 34.0, c + Vector2(cos(a1), sin(a1)) * 34.0, Color(GauntletUI.GOLD, (0.35 + 0.3 * pulse) * a), 2.0)
	GauntletUI.gem(self, c, 12.0, GauntletUI.GOLD if give else Color("8a94b8"), pulse, _t, a * 0.8)
	var t1 := "Pick a hero" if give else ("No offer" if finished else "Waiting for")
	var t2 := "from your list" if give else ("" if finished else _friend_name() + ("..." if still else ".".repeat(1 + int(_t * 2.5) % 3)))
	GauntletUI.text(self, Vector2(r.position.x, r.position.y + 136), t1, 13, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, a)
	GauntletUI.text(self, Vector2(r.position.x, r.position.y + 154), t2, 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, a)


## Two arrows between the cards (lit once both sides have an offer).
func _draw_swap_arrow(c: Vector2, a: float) -> void:
	var col := GauntletUI.GOLD_HI if mine != "" and not theirs.is_empty() else Color(GauntletUI.GOLD_LO, 0.9)
	var wob := 0.0 if _reduced() else sin(_t * 3.0) * 2.0
	for dir: float in [1.0, -1.0]:
		var y := c.y + (-7.0 if dir > 0 else 7.0)
		var x0 := c.x - 11.0 * dir + wob * dir
		var x1 := c.x + 11.0 * dir + wob * dir
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(col, a), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x1 + 3 * dir, y), Vector2(x1 - 4 * dir, y - 5), Vector2(x1 - 4 * dir, y + 5)]), Color(col, a))


func _draw_button(b: Button, r: Rect2, focused: bool, col: Color, a: float) -> void:
	var dim := a * (0.4 if b.disabled else 1.0)
	GauntletUI.card(self, r, false, dim)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color(col, 0.8 * dim))
	if focused and _hl.has_area():
		draw_rect(_hl, Color(GauntletUI.SELECT_FILL, 0.6 * a))
		GauntletUI.selection(self, _hl, a, 0.0 if _reduced() else _t)
	var tc := GauntletUI.TEXT_DIM if b.disabled else GauntletUI.choice_text(focused)
	GauntletUI.text(self, r.position + Vector2(0, r.size.y * 0.5 + 6), b.text, 15, tc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, dim)


# ---------------------------------------------------------------- actions

## Offer a hero (team or PC). Takes both CONFIRMs back.
func pick(id: String) -> void:
	if finished or my_ok or not Trade.owned(story).has(id):
		return
	if id != mine:
		_picked_t = _t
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
		_set_status(why, GauntletUI.WARN)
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
			if rec.is_empty():
				return
			if str(rec["id"]) != str(theirs.get("id", "")):
				_got_t = _t
			theirs = rec   # even a hero you already have: the two join into one (Trade.apply)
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
	var joined := Trade.joins_copy(story, gave, got)
	var why := Trade.apply(story, gave, theirs)
	if why != "":
		_end("cancelled", "The trade couldn't happen: " + why)
		return
	var err := str(main.call("save_now")) if main != null and main.has_method("save_now") else ""
	var arrived := ("%s joined your own %s." % [_hero_name(got), _hero_name(got)]) if joined else ("%s joined you." % _hero_name(got))
	_end("traded", "Trade done! %s left with %s and %s%s" % [_hero_name(gave), _friend_name(), arrived,
			"" if err == "" else " (Saving failed: %s)" % err])


func _end(res: String, text: String) -> void:
	finished = true
	result = res
	_set_status(text, GauntletUI.GOOD if res == "traded" else GauntletUI.WARN)
	_confirm.disabled = true
	for b: Button in _rows:
		b.disabled = true
	_cancel.text = "CLOSE"
	if _cancel.pressed.is_connected(cancel):
		_cancel.pressed.disconnect(cancel)
	_cancel.pressed.connect(_close)
	on_cancel = _close
	_link_focus()
	_cancel.grab_focus()
	if res == "traded":
		_got_t = _t
	if main != null and main.has_method("toast"):
		main.call("toast", text)
	done.emit(res)


func _close() -> void:
	_sfx("menu_back")
	queue_free()


func _sfx(n: String) -> void:
	if main != null:
		main.call("sfx", n)
