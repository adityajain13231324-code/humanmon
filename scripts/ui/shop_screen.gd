class_name ShopScreen
extends Control
## A Mart counter (640x360, gold look). BUY / SELL tabs, a list of goods, Left/Right picks how many,
## Z buys or sells. Money lives in the story save (Story.money / spend / add_money); selling pays half.
## Stock and prices: data/story/shops.json. Real Buttons (made invisible) handle keys, mouse and tests.

signal finished

const SHOPS_PATH := "res://data/story/shops.json"
const LIST := Rect2(18, 93, 364, 238)
const INFO := Rect2(394, 93, 228, 238)
const HEADER := Rect2(18, 17, 604, 66)
const PRICE_BOX := Rect2(405, 246, 206, 63)
const QUANTITY_DEC := Rect2(411, 252, 23, 23)
const QUANTITY_INC := Rect2(581, 252, 23, 23)
const ROW_Y := 135.0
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
var _sel := 0
var _first_row := 0
var _picking := false
var _display_money := 0.0
var _cash_tween: Tween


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
	GauntletUI.menu_enter(self, main)
	var shops := load_shops()
	_shop = shops.get(shop_id, shops.get("hopewell", {}))
	_display_money = Story.money(story)
	for s in shops.values():
		for g in (s as Dictionary).get("stock", []):
			_prices[str(g["id"])] = maxi(int(_prices.get(str(g["id"]), 0)), int(g.get("price", 0)))
	for i in 3:
		var b := GoldDialog.ghost(Button.new())
		b.name = ["Buy", "Sell", "Leave"][i]
		b.position = Vector2(LIST.position.x + 12 + i * 114, LIST.position.y + 9)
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
		r.pressed.connect(func(): _start_quantity(_first_row + k))
		r.focus_entered.connect(func(): _row_focused(_first_row + k))
		add_child(r)
		r.focus_neighbor_left = r.get_path()
		r.focus_neighbor_right = r.get_path()
		rows.append(r)
	_set_mode("buy")
	tabs[0].grab_focus()


func _process(delta: float) -> void:
	_t += delta
	_toast_t = maxf(0.0, _toast_t - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _picking:
		_quantity_input(event)
		return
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
		_change_quantity(amount_step)


func _start_quantity(i: int) -> void:
	_row_focused(i)
	_picking = true
	_sfx("menu_select")


func _change_quantity(amount: int) -> void:
	var next := clampi(qty + amount, 1, maxi(1, _max_qty(_sel)))
	if next != qty:
		qty = next
		_sfx("menu_move")


func _confirm_quantity() -> void:
	_picking = false
	_deal(_sel)


func _quantity_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_picking = false
			_sfx("menu_back")
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			if QUANTITY_DEC.has_point(pos):
				_change_quantity(-1)
			elif QUANTITY_INC.has_point(pos):
				_change_quantity(1)
			elif Rect2(PRICE_BOX.position + Vector2(0, 27), Vector2(PRICE_BOX.size.x, 36)).has_point(pos):
				_confirm_quantity()
		return
	var amount := 0
	if event.is_action_pressed("ui_right", true):
		amount = 1
	elif event.is_action_pressed("ui_left", true):
		amount = -1
	elif event.is_action_pressed("ui_up", true):
		amount = 10
	elif event.is_action_pressed("ui_down", true):
		amount = -10
	if amount != 0:
		get_viewport().set_input_as_handled()
		_change_quantity(amount)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_confirm_quantity()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_picking = false
		_sfx("menu_back")


func close() -> void:
	_sfx("menu_back")
	GauntletUI.menu_exit(self, main)
	finished.emit()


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
		_say("Bought %s ×%d for %s." % [it.name, qty, Story.money_text(total)])
		_sfx("coin")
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
		_say("Sold %s ×%d for %s." % [it.name, n, Story.money_text(int(g["price"]) * n)])
		_sfx("coin")
		_set_mode("sell")
		if _goods.is_empty():
			tabs[1].grab_focus()
		else:
			_select_good(mini(i, _goods.size() - 1))
	qty = clampi(qty, 1, maxi(1, _max_qty(_sel)))
	_animate_money()


func _animate_money() -> void:
	if _cash_tween != null and _cash_tween.is_valid():
		_cash_tween.kill()
	var total := Story.money(story)
	if bool((main.get("settings") as Dictionary).get("reduced_motion", false)):
		_display_money = total
		return
	_cash_tween = create_tween()
	_cash_tween.tween_property(self, "_display_money", float(total), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	draw_rect(Rect2(0, 0, 640, 360), Color("101421eb"))
	GauntletUI.plate(self, HEADER)
	GauntletUI.ribbon(self, Rect2(29, 27, 230, 24), str(_shop.get("name", "MART")), 14)
	var greeting := "Welcome to the Mart! Take a look at today's supplies."
	if shop_id == "kogane":
		greeting = "Welcome, traveler. Stock up for the trails around Kogane."
	GauntletUI.text(self, Vector2(32, 69), str(_shop.get("greeting", greeting)), 12)
	GauntletUI.text(self, Vector2(392, 40), "MONEY", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 213)
	GauntletUI.text(self, Vector2(392, 67), Story.money_text(roundi(_display_money)), 20, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, 213)
	_draw_goods()
	_draw_offer()
	if _toast_t > 0.0:
		var alpha := minf(1.0, _toast_t * 3.0)
		GauntletUI.text(self, Vector2(20, 349), _toast, 12, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, 598, alpha)
	elif _picking:
		GauntletUI.text(self, Vector2(20, 349), "←/→  ±1    ↑/↓  ±10    %s  Confirm    Esc  Cancel" % KeyBindings.hint("ui_accept"), 11, GauntletUI.TEXT_DIM)
	else:
		GauntletUI.text(self, Vector2(20, 349), "↑/↓  Browse    %s  Select    Esc  Back" % KeyBindings.hint("ui_accept"), 11, GauntletUI.TEXT_DIM)


func _draw_goods() -> void:
	GauntletUI.plate(self, LIST)
	for i in tabs.size():
		var b := tabs[i]
		var r := Rect2(b.position, b.size)
		var on := (i == 0 and mode == "buy") or (i == 1 and mode == "sell")
		GauntletUI.card(self, r, b.has_focus(), 1.0, _t)
		if on:
			draw_rect(Rect2(r.position + Vector2(7, r.size.y - 4), Vector2(r.size.x - 14, 2)), GauntletUI.GOLD)
		GauntletUI.text(self, r.position + Vector2(0, 17), ["BUY", "SELL", "LEAVE"][i], 13, GauntletUI.choice_text(b.has_focus() or on), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var bag: Dictionary = story.get("bag", {})
	var n := mini(MAX_ROWS, _goods.size() - _first_row)
	var shelf := Rect2(30, ROW_Y - 2, 340, MAX_ROWS * ROW_H + 3)
	draw_rect(shelf, Color("181c2e"))
	for i in n:
		var g: Dictionary = _goods[_first_row + i]
		var it := _item(str(g["id"]))
		var r := Rect2(rows[i].position, rows[i].size)
		var selected := rows[i].has_focus()
		GauntletUI.card(self, r, selected, 1.0, _t)
		GauntletUI.item_icon(self, r.position + Vector2(23, 14), _icon_kind(it), 0.8)
		GauntletUI.text(self, r.position + Vector2(44, 19), it.name, 13, GauntletUI.choice_text(selected), HORIZONTAL_ALIGNMENT_LEFT, 139)
		GauntletUI.text(self, r.position + Vector2(0, 19), "In bag: %d" % int(bag.get(g["id"], 0)), 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 250)
		GauntletUI.text(self, r.position + Vector2(0, 19), Story.money_text(int(g["price"])), 13, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12)
	if n == 0:
		var msg := "You have no items this shop can buy." if mode == "sell" else "This shop has sold out."
		GauntletUI.text(self, Vector2(34, 205), msg, 14, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 330)
	elif n < MAX_ROWS:
		for i in range(n, MAX_ROWS):
			var y := ROW_Y + i * ROW_H + 23
			draw_rect(Rect2(39, y, 322, 2), Color("22273b"))
	if _goods.size() > MAX_ROWS:
		var h := floorf(178.0 * MAX_ROWS / _goods.size())
		var y := ROW_Y + floorf((178.0 - h) * _first_row / (_goods.size() - MAX_ROWS))
		draw_rect(Rect2(373, ROW_Y, 4, 178), Color("15192a"))
		draw_rect(Rect2(373, y, 4, h), GauntletUI.GOLD)


func _draw_offer() -> void:
	GauntletUI.plate(self, INFO)
	if _goods.is_empty():
		GauntletUI.text(self, Vector2(406, 199), "No item selected", 13, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 204)
		return
	var g: Dictionary = _goods[maxi(0, _sel)]
	var it := _item(str(g["id"]))
	draw_rect(Rect2(464, 105, 88, 66), Color("181c2e"))
	GauntletUI.item_icon(self, Vector2(508, 138), _icon_kind(it), 1.85)
	GauntletUI.text(self, Vector2(406, 192), it.name, 16, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 204)
	_wrap(it.description, Vector2(408, 214), 200, 1.0)
	GauntletUI.card(self, PRICE_BOX, _picking, 1.0, _t)
	var total := int(g["price"]) * qty
	var money := Story.money(story)
	var after := clampi(money + (total if mode == "sell" else -total), 0, Story.MAX_MONEY)
	var affordable := mode == "sell" or total <= money
	if _picking:
		GauntletUI.text(self, QUANTITY_DEC.position + Vector2(7, 17), "−", 15, GauntletUI.GOLD_HI)
		GauntletUI.text(self, QUANTITY_INC.position + Vector2(6, 17), "+", 15, GauntletUI.GOLD_HI)
	var total_label := "x%d  =  %s" % [qty, Story.money_text(total)]
	GauntletUI.text(self, Vector2(405, 269), total_label, 15, GauntletUI.GOLD_HI if affordable else GauntletUI.BAD, HORIZONTAL_ALIGNMENT_CENTER, 206)
	GauntletUI.text(self, Vector2(405, 287), "Money after: %s" % Story.money_text(after) if affordable else "Not enough money", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 206)
	if _picking:
		GauntletUI.text(self, Vector2(405, 302), "Confirm %s" % ("sale" if mode == "sell" else "purchase"), 11, GauntletUI.choice_text(true), HORIZONTAL_ALIGNMENT_CENTER, 206)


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
