class_name ShopScreen
extends Control
## A Mart counter (640x360, gold look). BUY / SELL tabs, a list of goods, Left/Right picks how many,
## Z buys or sells. Money lives in the story save (Story.money / spend / add_money); selling pays half.
## Stock and prices: data/story/shops.json. Real Buttons (made invisible) handle keys, mouse and tests.

signal finished

const SHOPS_PATH := "res://data/story/shops.json"
const LIST := Rect2(20, 44, 372, 290)
const INFO := Rect2(404, 44, 216, 290)
const ROW_Y := 108.0
const ROW_H := 30.0
const MAX_ROWS := 6

var main: Node
var story: Dictionary
var shop_id := "hopewell"

var mode := "buy"                 # "buy" or "sell"
var qty := 1
var tabs: Array[Button] = []
var rows: Array[Button] = []
var _goods: Array = []            # [{id, price}] for the current tab
var _shop: Dictionary = {}
var _prices: Dictionary = {}      # every known price (for selling)
var _toast := ""
var _toast_t := 0.0
var _t := 0.0
var _in := 0.0
var _sel := 0
var _first_row := 0


static func load_shops() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHOPS_PATH))
	return (data.get("shops", {}) as Dictionary) if data is Dictionary else {}


## The price of an item in any Mart (0 = no Mart deals in it, so it can't be sold).
static func price_of(id: String) -> int:
	var best := 0
	for s in load_shops().values():
		for g in (s as Dictionary).get("stock", []):
			if str(g.get("id", "")) == id:
				best = maxi(best, int(g.get("price", 0)))
	return best


static func sell_price(id: String) -> int:
	return price_of(id) / 2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shops := load_shops()
	_shop = shops.get(shop_id, shops.get("hopewell", {}))
	for s in shops.values():
		for g in (s as Dictionary).get("stock", []):
			_prices[str(g["id"])] = maxi(int(_prices.get(str(g["id"]), 0)), int(g.get("price", 0)))
	for i in 3:
		var b := GoldDialog.ghost(Button.new())
		b.name = ["Buy", "Sell", "Leave"][i]
		b.position = Vector2(LIST.position.x + 16 + i * 116, LIST.position.y + 30)
		b.size = Vector2(108, 26)
		var k := i
		b.pressed.connect(func(): _tab_pressed(k))
		b.focus_entered.connect(func(): _sel = -1 - k)
		add_child(b)
		tabs.append(b)
	for i in MAX_ROWS:
		var r := GoldDialog.ghost(Button.new())
		r.name = "Row%d" % i
		r.position = Vector2(LIST.position.x + 12, ROW_Y + i * ROW_H)
		r.size = Vector2(LIST.size.x - 24, ROW_H - 2)
		var k := i
		r.pressed.connect(func(): _deal(_first_row + k))
		r.focus_entered.connect(func(): _row_focused(_first_row + k))
		add_child(r)
		r.focus_neighbor_left = r.get_path()
		r.focus_neighbor_right = r.get_path()
		rows.append(r)
	_set_mode("buy")
	tabs[0].grab_focus()


func _process(delta: float) -> void:
	_t += delta
	_in = minf(1.0, _in + delta * 6.0)
	_toast_t = maxf(0.0, _toast_t - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	var step := 0
	if _sel >= 0:
		if event.is_action_pressed("ui_down", true):
			step = 1
		elif event.is_action_pressed("ui_up", true):
			step = -1
	if event is InputEventMouseButton and event.pressed and LIST.has_point(get_global_transform_with_canvas().affine_inverse() * event.position):
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step = 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if not _goods.is_empty():
				get_viewport().set_input_as_handled()
				_select_good(clampi(maxi(0, _sel) + step, 0, _goods.size() - 1))
			return
	if step != 0:
		get_viewport().set_input_as_handled()
		if _sel == 0 and step < 0:
			tabs[0 if mode == "buy" else 1].grab_focus()
		else:
			_select_good(clampi(_sel + step, 0, _goods.size() - 1))
		return
	if event.is_echo() and not (event.is_action("ui_left") or event.is_action("ui_right")):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _sel >= 0:
			tabs[0 if mode == "buy" else 1].grab_focus()
		else:
			close()
		return
	if _sel >= 0 and (event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true)):
		get_viewport().set_input_as_handled()
		var amount_step := -1 if event.is_action_pressed("ui_left", true) else 1
		var top := _max_qty(_sel)
		qty = clampi(qty + amount_step, 1, maxi(1, top))
		_sfx("menu_move")


func close() -> void:
	_sfx("menu_back")
	finished.emit()
	queue_free()


func _tab_pressed(i: int) -> void:
	if i == 2:
		close()
		return
	_sfx("menu_select")
	_set_mode("buy" if i == 0 else "sell")
	if not _goods.is_empty():
		rows[0].grab_focus()


func _set_mode(m: String) -> void:
	mode = m
	_goods.clear()
	var bag: Dictionary = story.get("bag", {})
	if mode == "buy":
		for g in _shop.get("stock", []):
			if _item(str(g["id"])) != null:
				_goods.append({"id": str(g["id"]), "price": int(g.get("price", 0))})
	else:
		for id in bag:
			if int(bag[id]) > 0 and int(_prices.get(str(id), 0)) > 0 and _item(str(id)) != null:
				_goods.append({"id": str(id), "price": int(_prices[str(id)]) / 2})
	_first_row = 0
	_refresh_rows()
	for i in 3:
		tabs[i].focus_neighbor_bottom = rows[0].get_path() if not _goods.is_empty() else NodePath()


func _refresh_rows() -> void:
	for i in MAX_ROWS:
		rows[i].visible = _first_row + i < _goods.size()
		rows[i].disabled = not rows[i].visible


func _select_good(index: int) -> void:
	if index < _first_row:
		_first_row = index
	elif index >= _first_row + MAX_ROWS:
		_first_row = index - MAX_ROWS + 1
	_refresh_rows()
	_row_focused(index)
	rows[index - _first_row].grab_focus()


func _row_focused(i: int) -> void:
	if _sel != i:
		qty = 1
	_sel = i


func _max_qty(i: int) -> int:
	if i < 0 or i >= _goods.size():
		return 0
	var g: Dictionary = _goods[i]
	var have := int((story.get("bag", {}) as Dictionary).get(g["id"], 0))
	if mode == "buy":
		return mini(99 - have, Story.money(story) / maxi(1, int(g["price"])))
	return have


func _deal(i: int) -> void:
	if i >= _goods.size():
		return
	var g: Dictionary = _goods[i]
	var id := str(g["id"])
	var it := _item(id)
	var bag: Dictionary = story.get_or_add("bag", {})
	var total := int(g["price"]) * qty
	if mode == "buy":
		if int(bag.get(id, 0)) + qty > 99:
			_say("Your bag can't hold any more %s." % it.name)
			_sfx("error")
			return
		if not Story.spend(story, total):
			_say("You don't have enough money for that.")
			_sfx("error")
			return
		bag[id] = int(bag.get(id, 0)) + qty
		_say("Bought %d %s for %s. Thank you!" % [qty, it.name, Story.money_text(total)])
		_sfx("item_get")
	else:
		var have := int(bag.get(id, 0))
		var n := mini(qty, have)
		if n <= 0:
			return
		Story.add_money(story, int(g["price"]) * n)
		if have - n > 0:
			bag[id] = have - n
		else:
			bag.erase(id)
		_say("Sold %d %s for %s." % [n, it.name, Story.money_text(int(g["price"]) * n)])
		_sfx("item_get")
		_set_mode("sell")
		if _goods.is_empty():
			tabs[1].grab_focus()
		else:
			_select_good(mini(i, _goods.size() - 1))
	qty = clampi(qty, 1, maxi(1, _max_qty(_sel)))


func _item(id: String) -> ItemDef:
	var content: ContentDB = main.get("content") if main != null else null
	if content == null or not content.items.has(id):
		return null
	return content.get_item(id)


func _say(s: String) -> void:
	_toast = s
	_toast_t = 2.6


func _sfx(n: String) -> void:
	if main != null:
		main.call("sfx", n)


func _icon_kind(it: ItemDef) -> String:
	if it.restore_all or it.kind == "tonic":
		return "item_" + it.id
	if it.kind == "heal":
		return "heal" if it.amount < 50 else "big_heal"
	if it.kind == "cure":
		return "item_" + it.id
	return it.kind


func _draw() -> void:
	var a := _in
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.03, 0.08, 0.6 * a))
	# the goods list
	GauntletUI.plate(self, LIST, a, 0.25 + 0.15 * sin(_t * 2.0))
	GauntletUI.ribbon(self, Rect2(LIST.position.x + 70, LIST.position.y - 10, LIST.size.x - 140, 24), str(_shop.get("name", "MART")), 14, a)
	for i in 3:
		var b := tabs[i]
		var r := Rect2(b.position, b.size)
		var on := (i == 0 and mode == "buy") or (i == 1 and mode == "sell")
		GauntletUI.card(self, r, b.has_focus(), a, _t)
		if on:
			draw_rect(Rect2(r.position + Vector2(6, r.size.y - 4), Vector2(r.size.x - 12, 2)), Color(GauntletUI.GOLD_HI, a))
		GauntletUI.text(self, r.position + Vector2(0, 18), ["BUY", "SELL", "LEAVE"][i], 13, GauntletUI.GOLD_INK if b.has_focus() else (GauntletUI.GOLD_HI if on else GauntletUI.TEXT), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, a)
	var bag: Dictionary = story.get("bag", {})
	if _goods.is_empty():
		var msg := "Nothing here you can sell." if mode == "sell" else "Sold out!"
		GauntletUI.text(self, Vector2(LIST.position.x, ROW_Y + 40), msg, 13, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, LIST.size.x, a)
	for i in mini(MAX_ROWS, _goods.size() - _first_row):
		var g: Dictionary = _goods[_first_row + i]
		var it := _item(str(g["id"]))
		var r := Rect2(rows[i].position, rows[i].size)
		var sel := rows[i].has_focus()
		if sel:
			draw_rect(r, Color(GauntletUI.GOLD, 0.16 * a))
			draw_rect(r, Color(GauntletUI.GOLD.lerp(GauntletUI.GOLD_HI, 0.5 + 0.5 * sin(_t * 5.0)), a), false, 2.0)
		var bob := 1.5 * sin(_t * 5.0) if sel else 0.0
		GauntletUI.item_icon(self, r.position + Vector2(18, 15 - bob), _icon_kind(it), 0.8, a)
		GauntletUI.text(self, r.position + Vector2(38, 20), it.name, 13, GauntletUI.GOLD_HI if sel else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
		var price := Story.money_text(int(g["price"]))
		if mode == "sell":
			price = "x%d   %s" % [int(bag.get(g["id"], 0)), price]
		GauntletUI.text(self, r.position + Vector2(0, 20), price, 13, GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10, a)
	if _first_row > 0:
		GauntletUI.text(self, Vector2(LIST.end.x - 11, ROW_Y + 8), "▲", 9, GauntletUI.GOLD_HI)
	if _first_row + MAX_ROWS < _goods.size():
		GauntletUI.text(self, Vector2(LIST.end.x - 11, ROW_Y + MAX_ROWS * ROW_H - 5), "▼", 9, GauntletUI.GOLD_HI)
	GauntletUI.text(self, Vector2(LIST.position.x, LIST.end.y - 10), "Arrows: choose   Left/Right: how many   Z: %s   Esc: back" % ("buy" if mode == "buy" else "sell"), 9, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, LIST.size.x, a)
	# the money and the chosen item
	GauntletUI.plate(self, INFO, a)
	GauntletUI.text(self, INFO.position + Vector2(14, 26), "MONEY", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	GauntletUI.text(self, INFO.position + Vector2(0, 26), Story.money_text(Story.money(story)), 17, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, INFO.size.x - 14, a)
	draw_rect(Rect2(INFO.position + Vector2(12, 36), Vector2(INFO.size.x - 24, 1)), Color(GauntletUI.GOLD_LO, a))
	if _sel >= 0 and _sel < _goods.size():
		var g: Dictionary = _goods[_sel]
		var it := _item(str(g["id"]))
		var c := INFO.position + Vector2(INFO.size.x * 0.5, 88)
		for k in 3:
			draw_circle(c, 30.0 - k * 8.0, Color(GauntletUI.GOLD, 0.06 * a))
		GauntletUI.item_icon(self, c + Vector2(0, 2 * sin(_t * 3.0)), _icon_kind(it), 2.0, a)
		GauntletUI.text(self, INFO.position + Vector2(0, 140), it.name, 15, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, INFO.size.x, a)
		_wrap(it.description, INFO.position + Vector2(14, 160), INFO.size.x - 28, a)
		GauntletUI.text(self, INFO.position + Vector2(0, 218), "In bag: %d" % int(bag.get(g["id"], 0)), 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, INFO.size.x, a)
		# the quantity picker
		var qr := Rect2(INFO.position + Vector2(30, 232), Vector2(INFO.size.x - 60, 26))
		GauntletUI.card(self, qr, true, a, _t)
		GauntletUI.text(self, qr.position + Vector2(0, 18), "<   x%d   >" % qty, 14, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, qr.size.x, a)
		var total := int(g["price"]) * qty
		var short := mode == "buy" and total > Story.money(story)
		GauntletUI.text(self, INFO.position + Vector2(0, 278), "%s  %s" % ["Total" if mode == "buy" else "You get", Story.money_text(total)], 13, Color("e05050") if short else GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, INFO.size.x, a)
	else:
		_wrap("Welcome! Pick BUY to see the goods, or SELL to trade things from your bag for half their price.", INFO.position + Vector2(14, 70), INFO.size.x - 28, a)
	# a short note after each deal
	if _toast_t > 0.0:
		var k := minf(1.0, _toast_t * 3.0) * a
		var tr := Rect2(120, 316, 400, 30)
		GauntletUI.plate(self, tr, k, 0.0, false)
		GauntletUI.text(self, tr.position + Vector2(0, 20), _toast, 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, k)


## Word-wraps a description into lines of the info panel.
func _wrap(s: String, p: Vector2, width: float, a: float) -> void:
	var f := GauntletUI.font()
	var line := ""
	var y := p.y
	for word in s.split(" "):
		var test := word if line == "" else line + " " + word
		if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > width and line != "":
			GauntletUI.text(self, Vector2(p.x, y), line, 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
			y += 14
			line = word
		else:
			line = test
	if line != "":
		GauntletUI.text(self, Vector2(p.x, y), line, 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
