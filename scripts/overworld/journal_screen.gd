extends Control
## JOURNAL (Esc menu): the next story step in one line, the chapter so far, and side quests.
## Rules live in Journal (scripts/game/journal.gd); this screen only draws them.

signal closed
const WORLD_MAP := preload("res://scripts/overworld/world_map_screen.gd")
const NEXT := Rect2(14, 48, 612, 66)
const STORY := Rect2(14, 124, 344, 206)
const SIDE := Rect2(368, 124, 258, 206)
const BACK := Rect2(541, 12, 85, 28)
const MAP := Rect2(446, 12, 88, 28)
const QUEST_H := 34.0
var main: Node
var story: Dictionary
var index := 0               # 0 = the next story step, 1.. = side quests
var _content: ContentDB
var _steps: Array = []
var _quests: Array = []
var _next: Dictionary = {}
var _t := 0.0
var _born := 0
var _map_open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_born = Engine.get_process_frames()
	_content = main.get("content")
	GauntletUI.menu_enter(self, main)
	refresh()


func refresh() -> void:
	_steps = Journal.steps(story)
	_quests = Journal.side_quests(story)
	# finished quests sink to the bottom
	_quests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["done"]) < int(b["done"]))
	_next = Journal.next_step(story)
	index = clampi(index, 0, _quests.size())
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if not _reduced():
		queue_redraw()


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


## The map spot for the selected line ("" = wherever the player is).
func selected_where() -> String:
	if index == 0:
		return str(_next.get("where", ""))
	return str((_quests[index - 1] as Dictionary).get("where", ""))


func _select(i: int) -> void:
	i = clampi(i, 0, _quests.size())
	if i == index:
		return
	index = i
	main.call("sfx", "menu_move")
	queue_redraw()


func open_map() -> Control:
	if _map_open:
		return null
	_map_open = true
	main.call("sfx", "menu_select")
	var m: Control = WORLD_MAP.new()
	m.main = main
	m.story = story
	m.focus = selected_where()
	add_child(m)
	m.closed.connect(func():
		_map_open = false
		_born = Engine.get_process_frames())
	return m


func _exit() -> void:
	main.call("sfx", "menu_back")
	GauntletUI.menu_exit(self, main)
	closed.emit()


func _quest_rect(i: int) -> Rect2:
	return Rect2(SIDE.position.x + 8, SIDE.position.y + 34 + i * QUEST_H, SIDE.size.x - 16, QUEST_H - 4)


func _input(event: InputEvent) -> void:
	if not visible or _map_open or _born == Engine.get_process_frames():
		return
	if event is InputEventMouseButton and event.pressed:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		get_viewport().set_input_as_handled()
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				_exit()
			MOUSE_BUTTON_WHEEL_UP:
				_select(index - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_select(index + 1)
			MOUSE_BUTTON_LEFT:
				if BACK.has_point(p):
					_exit()
				elif MAP.has_point(p):
					open_map()
				elif NEXT.has_point(p):
					if index == 0:
						open_map()
					_select(0)
				else:
					for i in _quests.size():
						if _quest_rect(i).has_point(p):
							if index == i + 1:
								open_map()
							_select(i + 1)
		return
	if event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_M or event.keycode == KEY_M):
		open_map()
	elif event.is_action_pressed("ui_cancel"):
		_exit()
	elif event.is_action_pressed("ui_up", true):
		_select(index - 1)
	elif event.is_action_pressed("ui_down", true):
		_select(index + 1)
	elif event.is_action_pressed("ui_accept"):
		open_map()


## Draws one line, shrinking the text (down to 9 px) so it fits the width.
func _fit(at: Vector2, words: String, size: int, width: float, tint: Color) -> void:
	var font := GauntletUI.font()
	while size > 9 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	GauntletUI.text(self, at, words, size, tint, HORIZONTAL_ALIGNMENT_LEFT, width)


func _place_name(id: String) -> String:
	var p := Journal.place(id)
	return str(p.get("name", "")) if not p.is_empty() else ""


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("111524"))
	var ch := Journal.chapter(story)
	GauntletUI.ribbon(self, Rect2(14, 12, 238, 28), "JOURNAL", 14)
	GauntletUI.text(self, Vector2(264, 31), str(ch.get("title", "")), 12, GauntletUI.GOLD_HI)
	GauntletUI.card(self, MAP, false, 1.0, 0.0)
	GauntletUI.text(self, MAP.position + Vector2(0, 18), "Map (M)", 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, MAP.size.x)
	GauntletUI.card(self, BACK, false, 1.0, 0.0)
	GauntletUI.text(self, BACK.position + Vector2(0, 18), "Back (Esc)", 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, BACK.size.x)
	_draw_next()
	_draw_story()
	_draw_side()
	var awake := Story.awake_stones(story).size()
	var linked := HeroCodex.linked_count(story, _content)
	var total: int = (HeroCodex.catalog(_content)["ids"] as Array).size()
	GauntletUI.text(self, Vector2(14, 350), "Stones awakened %d / 6   •   Humandex %d / %d linked" % [awake, linked, total], 11, GauntletUI.TEXT_DIM)
	GauntletUI.text(self, Vector2(330, 350), "Up/Down: pick   %s or M: show on map   Esc: back" % KeyBindings.hint("ui_accept"), 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 296)


func _draw_next() -> void:
	var sel := index == 0
	GauntletUI.plate(self, NEXT, 1.0, 0.35 if sel else 0.0)
	if sel:
		draw_rect(NEXT.grow(-3), Color(GauntletUI.GOLD.lerp(GauntletUI.GOLD_HI, 0.5 + 0.5 * sin(_t * 4.0)), 0.9), false, 2.0)
	var star := NEXT.position + Vector2(30, NEXT.size.y * 0.5)
	GauntletUI.gem(self, star, 11.0, GauntletUI.GOLD, 1.0 if sel else 0.4, _t)
	GauntletUI.text(self, NEXT.position + Vector2(52, 20), "NEXT", 11, GauntletUI.GOLD)
	if _next.is_empty():
		GauntletUI.text(self, NEXT.position + Vector2(52, 42), "Your story is waiting. Talk to the people around you.", 14, GauntletUI.TEXT)
		return
	var goal := Journal.fill(str(_next.get("goal", "")), story, _content)
	draw_multiline_string(GauntletUI.font(), NEXT.position + Vector2(52, 39), goal, HORIZONTAL_ALIGNMENT_LEFT, NEXT.size.x - 70, 14, 2, GauntletUI.TEXT)
	var where := _place_name(str(_next.get("where", "")))
	if where != "":
		GauntletUI.text(self, NEXT.position + Vector2(96, 20), "•  " + where, 11, GauntletUI.TEXT_DIM)
	if bool(_next.get("end", false)):
		GauntletUI.text(self, NEXT.position + Vector2(0, 20), "End of the story so far", 10, GauntletUI.WARN, HORIZONTAL_ALIGNMENT_RIGHT, NEXT.size.x - 14)


func _draw_story() -> void:
	GauntletUI.plate(self, STORY)
	GauntletUI.text(self, STORY.position + Vector2(14, 22), "THE STORY SO FAR", 12, GauntletUI.GOLD_HI)
	var y := STORY.position.y + 44
	var shown := 0
	for step: Dictionary in _steps:
		if step["state"] == "later":
			continue
		var done: bool = step["state"] == "done"
		var line := Journal.fill(str(step.get("log" if done else "goal", "")), story, _content)
		if line == "":
			continue
		var mark := Vector2(STORY.position.x + 20, y - 4)
		if done:
			draw_circle(mark, 6.0, Color(GauntletUI.GOOD, 0.25))
			draw_polyline(PackedVector2Array([mark + Vector2(-3, 0), mark + Vector2(-1, 3), mark + Vector2(4, -3)]), GauntletUI.GOOD, 2.0)
		else:
			GauntletUI.gem(self, mark, 5.0, GauntletUI.GOLD, 1.0, _t)
		_fit(Vector2(STORY.position.x + 34, y), line, 11, STORY.size.x - 46, GauntletUI.TEXT if done else GauntletUI.GOLD_HI)
		y += 19
		shown += 1
	if shown == 0:
		GauntletUI.text(self, STORY.position + Vector2(14, 60), "Nothing written yet.", 12, GauntletUI.TEXT_DIM)
	var summary := str(Journal.chapter(story).get("summary", ""))
	if y < STORY.end.y - 40 and summary != "":
		draw_multiline_string(GauntletUI.font(), Vector2(STORY.position.x + 14, STORY.end.y - 30), summary, HORIZONTAL_ALIGNMENT_LEFT, STORY.size.x - 28, 10, 2, GauntletUI.TEXT_DIM)


func _draw_side() -> void:
	GauntletUI.plate(self, SIDE)
	GauntletUI.text(self, SIDE.position + Vector2(14, 22), "SIDE QUESTS", 12, GauntletUI.GOLD_HI)
	if _quests.is_empty():
		GauntletUI.text(self, SIDE.position + Vector2(14, 60), "None yet.", 12, GauntletUI.TEXT_DIM)
		return
	for i in _quests.size():
		var q: Dictionary = _quests[i]
		var r := _quest_rect(i)
		if r.end.y > SIDE.end.y:
			break
		GauntletUI.card(self, r, index == i + 1, 1.0, _t)
		var done: bool = q["done"]
		_fit(r.position + Vector2(8, 14), str(q["title"]), 11, r.size.x - 58, GauntletUI.TEXT_DIM if done else GauntletUI.TEXT)
		var tag := "DONE" if done else "%d / %d" % [int(q["progress"]), int(q["total"])]
		GauntletUI.text(self, r.position + Vector2(0, 14), tag, 10, GauntletUI.GOOD if done else GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 7)
		var sub := str(q["reward"]) if done else Journal.fill(str(q["goal"]), story, _content)
		_fit(r.position + Vector2(8, 27), sub, 10, r.size.x - 14, GauntletUI.TEXT_DIM)
