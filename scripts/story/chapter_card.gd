class_name ChapterCard
extends Control
## The painted title card when a new chapter starts (Chapters 2 to 6; Chapter 1's plays in the intro).
## assets/ui/chapter_card_<n>.png (Chapter 1: the owner's Gemini art; 2 to 6: ElevenLabs images made in its style),
## the chapter's name from the Journal, and the six Stone sockets with the ones already awake lit up.
## It plays once per chapter (flag `chapter_card_<n>`), on the first map entry after the chapter has begun and
## before its first step is done, so an old save in the middle of a chapter never sees it. Any key skips it.

const CARD := "res://assets/ui/chapter_card_%d.png"
const VIEW := Vector2(640, 360)
const HOLD := 2.8

var number := 0
var title := ""
var awake: Array = []
var _t := 0.0
var _a := 0.0          # whole card alpha
var _black := 1.0      # black over the picture
var _text := 0.0       # 0..1 words slide in
var _pic: Texture2D


## The chapter whose card is due (0 when none).
static func due(story: Dictionary) -> int:
	var ch: Dictionary = Journal.chapter(story)
	var id := str(ch.get("id", ""))
	if not id.begins_with("chapter"):
		return 0
	var n := int(id.trim_prefix("chapter"))
	if n < 2 or Story.has(story, "chapter_card_%d" % n) or not ResourceLoader.exists(CARD % n):
		return 0
	var steps: Array = ch.get("steps", [])
	if steps.is_empty():
		return 0
	if Journal.all_true(story, (steps[0] as Dictionary).get("done", [])):
		return 0
	return n


## Plays the card if one is due. Returns true when it played.
static func maybe(main: Node, ow: Control) -> bool:
	var story: Dictionary = (main.get("progress") as Dictionary).get("story", {})
	var n := due(story)
	if n == 0:
		return false
	Story.set_flag(story, "chapter_card_%d" % n)
	var card := ChapterCard.new()
	card.number = n
	card.title = str(Journal.chapter(story).get("title", "")).get_slice(": ", 1)
	card.awake = Story.awake_stones(story)
	ow.set("busy", true)
	ow.call("_suspend_movement")
	ow.add_child(card)
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	main.call("sfx", "story_card")
	await card.play(quick)
	card.queue_free()
	ow.call("_save")
	ow.set("busy", false)
	return true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pic = load(CARD % number) if ResourceLoader.exists(CARD % number) else null
	z_index = 100


func play(quick: bool) -> void:
	if quick:
		_a = 1.0
		_black = 0.0
		_text = 1.0
		queue_redraw()
		await get_tree().create_timer(0.05).timeout
		return
	await _tween_to("_a", 1.0, 0.35)           # the field fades to black
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_black", 0.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_text", 1.0, 0.8).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var waited := 0.0
	while waited < HOLD + 0.9:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited > 0.8 and _skip_pressed():
			break
	tw.kill()
	_text = 1.0
	await _tween_to("_black", 1.0, 0.45)        # back to black, then the field shows again
	await _tween_to("_a", 0.0, 0.35)


func _skip_pressed() -> bool:
	for a in ["ui_accept", "ui_cancel", "interact"]:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			return true
	return false


func _tween_to(prop: String, value: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, prop, value, seconds)
	await tw.finished


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0, 0, 0, _a))
	if _a <= 0.0:
		return
	if _pic != null:
		var zoom := 1.0 + minf(_t, 6.0) * 0.008     # a slow push in, like a camera
		var sz := VIEW * zoom
		draw_texture_rect(_pic, Rect2((VIEW - sz) * 0.5, sz), false, Color(1, 1, 1, _a))
	# a dark band so the words read over the picture
	var band_a := 0.6 * _a * _text
	draw_rect(Rect2(0, 236, VIEW.x, 92), Color(0.02, 0.03, 0.08, band_a))
	draw_rect(Rect2(0, 236, VIEW.x, 1), Color(0.95, 0.79, 0.3, 0.7 * _a * _text))
	draw_rect(Rect2(0, 327, VIEW.x, 1), Color(0.95, 0.79, 0.3, 0.7 * _a * _text))
	var font := get_theme_default_font()
	var slide := (1.0 - _text) * 18.0
	_centered(font, "CHAPTER %d" % number, Vector2(VIEW.x * 0.5, 258 + slide), 13, Color(0.95, 0.79, 0.3, _a * _text))
	_centered(font, title, Vector2(VIEW.x * 0.5, 290 + slide), 28, Color(1, 1, 1, _a * _text))
	# the six Stone sockets, the awake ones glowing
	for i in Story.ALL_STONES.size():
		var stone := str(Story.ALL_STONES[i])
		var c := Vector2(VIEW.x * 0.5 + (i - 2.5) * 20.0, 312 + slide)
		draw_circle(c, 6.0, Color(0, 0, 0, 0.6 * _a * _text))
		draw_arc(c, 6.0, 0, TAU, 20, Color(0.95, 0.79, 0.3, 0.8 * _a * _text), 1.2)
		if awake.has(stone):
			var col := Stones.color(stone)
			var pulse := 0.75 + 0.25 * sin(_t * 3.0 + i)
			draw_circle(c, 4.2, Color(col, _a * _text * pulse))
			draw_circle(c, 8.0, Color(col, 0.18 * _a * _text * pulse))
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0, 0, 0, _black * _a))


func _centered(font: Font, s: String, at: Vector2, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(at.x - w * 0.5, at.y)
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, col.a * 0.85))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
