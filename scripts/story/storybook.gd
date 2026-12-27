class_name Storybook
extends Control
## An open book over the field: an ink picture on the left page, the words on the right, a page turn between.
## Used when Ms. Reed reads LEGEND OF THE SIX STONES aloud after the Echo Warden (a Hopewell talk entry with
## "event": "storybook" and "pages": [{"art": ..., "text": ...}]). The pictures are drawn in code, in brown ink:
##   star   a falling star breaking into six lights        blank  a hand-drawn town being wiped away
##   ring   six sleeping Stones round an open hand, ink guards round them, a ring of standing stones
##   wake   the six Stones lit, and a pale eye opening behind the page
## Press to turn the page. Nothing here changes the story; the entry's "set" flags do that as usual.

const VIEW := Vector2(640, 360)
const PAPER := Color("efe2c2")
const PAPER_DARK := Color("d9c79e")
const INK := Color("3b2a1c")
const BOOK := Rect2(70, 34, 500, 292)

var pages: Array = []
var page := 0
var _a := 0.0
var _turn := 1.0      # 0..1 the right page swings in
var _t := 0.0
var _ready_for_input := false


static func play(main: Node, ow: Control, entry: Dictionary) -> void:
	var dialog: DialogueBox = ow.get("dialog")
	var text: StoryText = ow.get("text")
	var vars: Dictionary = ow.call("_vars")
	var who := text.npc_name("librarian") if text != null else ""
	var before: Array = entry.get("lines", [])
	if not before.is_empty():
		await dialog.say(StoryText.fill_all(before, vars), who)
	var book := Storybook.new()
	book.pages = entry.get("pages", [])
	ow.add_child(book)
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	await book._run(main, quick)
	book.queue_free()
	var after: Array = entry.get("after_lines", [])
	if not after.is_empty():
		await dialog.say(StoryText.fill_all(after, vars), who)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _run(main: Node, quick: bool) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_a", 1.0, 0.05 if quick else 0.4)
	await tw.finished
	for i in pages.size():
		page = i
		main.call("sfx", "ch6_page")
		if not quick:
			_turn = 0.0
			var t2 := create_tween()
			t2.tween_property(self, "_turn", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			await t2.finished
		_turn = 1.0
		await _wait_press(quick)
	var t3 := create_tween()
	t3.tween_property(self, "_a", 0.0, 0.05 if quick else 0.35)
	await t3.finished


func _wait_press(quick: bool) -> void:
	if quick:
		await get_tree().create_timer(0.05).timeout
		return
	var waited := 0.0
	while true:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited < 0.35:
			continue
		for a in ["ui_accept", "ui_cancel"]:
			if Input.is_action_just_pressed(a):
				return
		if waited > 9.0:   # nobody at the keys: turn on by itself
			return


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0, 0, 0, 0.55 * _a))
	if _a <= 0.0 or pages.is_empty():
		return
	var m := Color(1, 1, 1, _a)
	# the cover peeking round the pages, then the two pages
	draw_rect(BOOK.grow(8), Color(Color("5a2e1e"), _a))
	draw_rect(BOOK.grow(5), Color(Color("7a3f26"), _a))
	var left := Rect2(BOOK.position, Vector2(BOOK.size.x * 0.5, BOOK.size.y))
	var right := Rect2(BOOK.position + Vector2(BOOK.size.x * 0.5, 0), Vector2(BOOK.size.x * 0.5, BOOK.size.y))
	draw_rect(left, PAPER * m)
	var rw := right.size.x * _turn
	draw_rect(Rect2(right.position, Vector2(rw, right.size.y)), PAPER * m)
	draw_rect(Rect2(left.end.x - 6, left.position.y, 12, left.size.y), Color(PAPER_DARK, 0.8 * _a))   # the fold
	var p: Dictionary = pages[page]
	_art(str(p.get("art", "")), left.get_center() + Vector2(0, -10))
	if _turn > 0.85:
		var font := get_theme_default_font()
		var words := str(p.get("text", ""))
		draw_multiline_string(font, right.position + Vector2(18, 44), words, HORIZONTAL_ALIGNMENT_LEFT,
			right.size.x - 36, 13, -1, Color(INK, _a))
		var foot := "%d / %d" % [page + 1, pages.size()]
		draw_string(font, right.end - Vector2(56, 14), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(INK, 0.6 * _a))
		var blink := 0.5 + 0.5 * sin(_t * 5.0)
		draw_string(font, right.end - Vector2(16, 14), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(INK, blink * _a))


# ---------------------------------------------------------------- the ink pictures

func _ink(a := 1.0) -> Color:
	return Color(INK, a * _a)


func _art(kind: String, c: Vector2) -> void:
	match kind:
		"star":
			_star(c)
		"blank":
			_blank(c)
		"ring":
			_ring(c)
		"wake":
			_wake(c)


func _six_cols() -> Array:
	return Story.ALL_STONES.map(func(s): return Stones.color(str(s)))


func _star(c: Vector2) -> void:
	var head := c + Vector2(-10, -56)
	for i in 5:   # the tail
		draw_line(head + Vector2(-8 - i * 2, -6 - i * 2), head + Vector2(-44 - i * 6, -26 - i * 3), _ink(0.5 - i * 0.08), 1.5)
	_spark(head, 9.0)
	var cols := _six_cols()
	for i in 6:   # six lights falling away from it
		var to := c + Vector2(-60 + i * 24, 40 + (i % 2) * 14)
		draw_dashed_line(head, to, _ink(0.35), 1.0, 4.0)
		draw_circle(to, 5.0, Color(cols[i], 0.9 * _a))
		draw_arc(to, 5.0, 0, TAU, 14, _ink(), 1.2)
	# a small figure with a raised hand under them: the First Hand
	_figure(c + Vector2(70, 40), true)


func _blank(c: Vector2) -> void:
	# a little drawn town: roofs and a tree, the right half wiped to nothing by a pale smear
	for i in 4:
		var b := c + Vector2(-80 + i * 34, 20)
		draw_rect(Rect2(b, Vector2(26, 22)), _ink(0.9), false, 1.4)
		draw_colored_polygon(PackedVector2Array([b, b + Vector2(13, -14), b + Vector2(26, 0)]), _ink(0.15))
		draw_polyline(PackedVector2Array([b, b + Vector2(13, -14), b + Vector2(26, 0)]), _ink(0.9), 1.4)
		draw_rect(Rect2(b + Vector2(10, 10), Vector2(6, 12)), _ink(0.6), false, 1.0)
	draw_line(c + Vector2(-100, 42), c + Vector2(80, 42), _ink(0.7), 1.2)
	# the Blank: a soft white wipe that eats the right of the picture
	var wipe := 0.5 + 0.5 * sin(_t * 0.8)
	for k in 6:
		var x := c.x + 4 + k * 12 + wipe * 6
		draw_rect(Rect2(x, c.y - 30, 70, 80), Color(PAPER.lightened(0.3), (0.35 + k * 0.1) * _a))
	draw_string(get_theme_default_font(), c + Vector2(20, -40), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, _ink(0.25))


func _ring(c: Vector2) -> void:
	# an open hand in the middle
	_hand(c + Vector2(0, 6))
	var cols := _six_cols()
	for i in 6:   # six sleeping Stones round it (dim)
		var p := c + Vector2.from_angle(-PI * 0.5 + TAU * i / 6.0) * Vector2(52, 44)
		draw_circle(p, 6.0, Color(cols[i], 0.3 * _a))
		draw_arc(p, 6.0, 0, TAU, 14, _ink(), 1.2)
		draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), _ink(0.6), 1.0)   # a closed eye: asleep
	for i in 8:   # a ring of standing stones further out
		var p := c + Vector2.from_angle(TAU * i / 8.0) * Vector2(92, 70)
		draw_rect(Rect2(p - Vector2(4, 9), Vector2(8, 14)), _ink(0.2))
		draw_rect(Rect2(p - Vector2(4, 9), Vector2(8, 14)), _ink(0.8), false, 1.0)
	for i in 3:   # ink guards: drips with eyes
		var p := c + Vector2(-70 + i * 70, 72)
		draw_circle(p, 7.0, _ink(0.85))
		draw_circle(p + Vector2(-2, -1), 1.3, Color(PAPER, _a))
		draw_circle(p + Vector2(2, -1), 1.3, Color(PAPER, _a))


func _wake(c: Vector2) -> void:
	# behind it all, a pale eye opens across the page
	var open := clampf(0.5 + 0.5 * sin(_t * 0.9), 0.15, 1.0)
	var eye := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		eye.append(c + Vector2(lerpf(-110, 110, t), -sin(t * PI) * 34.0 * open))
	for i in 25:
		var t := 1.0 - float(i) / 24.0
		eye.append(c + Vector2(lerpf(-110, 110, t), sin(t * PI) * 34.0 * open))
	draw_colored_polygon(eye, Color(1, 1, 1, 0.55 * _a))
	draw_polyline(eye, _ink(0.35), 1.2)
	draw_circle(c, 14.0 * open, _ink(0.12))
	var cols := _six_cols()
	for i in 6:   # the six Stones, every one lit
		var p := c + Vector2.from_angle(-PI * 0.5 + TAU * i / 6.0) * Vector2(52, 44) + Vector2(0, 10)
		var pulse := 0.8 + 0.2 * sin(_t * 4.0 + i)
		draw_circle(p, 10.0, Color(cols[i], 0.25 * _a * pulse))
		draw_circle(p, 6.0, Color(cols[i], _a))
		draw_arc(p, 6.0, 0, TAU, 14, _ink(), 1.2)


func _spark(p: Vector2, r: float) -> void:
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.25 * 2.0) * r
		draw_line(p - d, p + d, _ink(), 1.4)
	draw_circle(p, r * 0.35, _ink())


func _figure(feet: Vector2, hand_up: bool) -> void:
	draw_circle(feet + Vector2(0, -30), 5.0, _ink(0.9))
	draw_line(feet + Vector2(0, -25), feet + Vector2(0, -10), _ink(), 2.0)
	draw_line(feet + Vector2(0, -10), feet + Vector2(-5, 0), _ink(), 2.0)
	draw_line(feet + Vector2(0, -10), feet + Vector2(5, 0), _ink(), 2.0)
	draw_line(feet + Vector2(0, -22), feet + Vector2(-7, -14), _ink(), 2.0)
	if hand_up:
		draw_line(feet + Vector2(0, -22), feet + Vector2(8, -36), _ink(), 2.0)
		draw_circle(feet + Vector2(9, -38), 2.5, _ink())


func _hand(c: Vector2) -> void:
	var palm := Rect2(c + Vector2(-12, -6), Vector2(24, 22))
	draw_rect(palm, _ink(0.12))
	draw_rect(palm, _ink(0.9), false, 1.5)
	for i in 4:
		var x := c.x - 10 + i * 6.5
		draw_line(Vector2(x, c.y - 6), Vector2(x, c.y - 22 + absf(i - 1.5) * 3.0), _ink(0.9), 3.0)
	draw_line(c + Vector2(-12, 4), c + Vector2(-22, -6), _ink(0.9), 3.0)   # thumb
