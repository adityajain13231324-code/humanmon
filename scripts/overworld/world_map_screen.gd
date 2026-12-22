extends Control
## TOWN MAP (BAG > KEY ITEMS, or Z / M in the Journal): every area, the roads between them, where you are,
## and where the Journal's next step is. Places come from data/story/world_map.json.
## RIFT travel (after the Rift Warden, scripts/game/rift_travel.gd): click a place you've been to (or press Z on it),
## then click it again or press RIFT TRAVEL, and the overworld takes you there (OverworldScreen.rift_travel).

signal closed
const FIELD_PATH := "res://data/story/wild_humanmons.json"
const BOARD := Rect2(14, 48, 384, 284)
const INFO := Rect2(408, 48, 218, 284)
const BACK := Rect2(541, 12, 85, 28)
const ROAD := Color("c9a46a")
const ROAD_EDGE := Color("4a3420")
## Gemini's painted map (pack 3), drawn inside the frame. It already shows the roads, so the drawn roads are skipped.
## The places' "pos" in world_map.json sit on the painted towns. Without the picture, a plain drawn board is used.
const PAINTED := "res://assets/ui/town_map_board.png"
const RIFT := preload("res://scripts/game/rift_travel.gd")
const RIFT_BLUE := Color("5aa0e0")
## The RIFT TRAVEL button at the foot of the info panel (only once the Rift is open).
const GO := Rect2(420, 290, 194, 30)
var main: Node
var story: Dictionary
var focus := ""              # map id to select first ("" = where the player is)
var selected := ""
var _here := ""
var _goal := ""
var _visited: Array = []
var _wild: Dictionary = {}   # map id -> [{"name", "levels"}]
var _t := 0.0
var _born := 0
var _painted: Texture2D
var rift_open := false       # the Rift Warden is beaten: places you've been to can be travelled to
var _map_id := ""            # the map you're standing on
var _travelling := false     # a trip has started: ignore input until the overworld swaps screens
var _note := ""              # a short line under the button (why the Rift can't go there)
var _note_t := 0.0
var _reasons: Dictionary = {}  # place id -> why the Rift can't go there ("" = it can), worked out once per visit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_born = Engine.get_process_frames()
	_painted = load(PAINTED) as Texture2D if ResourceLoader.exists(PAINTED) else null
	_map_id = str(story.get("map", ""))
	_here = Journal.region_of(_map_id)
	rift_open = RIFT.unlocked(story)
	_goal = str(Journal.next_step(story).get("where", ""))
	_visited = Journal.visited(story)
	var field: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIELD_PATH)) if FileAccess.file_exists(FIELD_PATH) else null
	if field is Dictionary:
		for area: Dictionary in field.get("areas", {}).values():
			var spots: Array = _wild.get_or_add(str(area.get("map", "")), [])
			spots.append({"name": str(area.get("name", "")), "levels": area.get("level", area.get("levels", []))})
	selected = focus if not Journal.place(focus).is_empty() else _here
	if Journal.place(selected).is_empty():
		selected = str((Journal.places()[0] as Dictionary).get("id", "")) if not Journal.places().is_empty() else ""
	main.call("sfx", "menu_open")
	GauntletUI.menu_enter(self, main)


func _process(delta: float) -> void:
	_t += delta
	if _note_t > 0.0:
		_note_t -= delta
		if _note_t <= 0.0:
			queue_redraw()
	if not _reduced():
		queue_redraw()


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _locked(p: Dictionary) -> bool:
	return p.has("locked") and not Story.has(story, str(p["locked"]))


func _pos(p: Dictionary) -> Vector2:
	var at: Array = p.get("pos", [0, 0])
	return Vector2(float(at[0]), float(at[1]))


## Moves the cursor to the nearest place roughly in that direction.
func step(dir: Vector2) -> void:
	var from := _pos(Journal.place(selected))
	var best := ""
	var best_score := INF
	for p: Dictionary in Journal.places():
		var id := str(p.get("id", ""))
		if id == selected:
			continue
		var off := _pos(p) - from
		var along := off.dot(dir)
		if along <= 0.0:
			continue
		var score := along + absf(off.dot(Vector2(-dir.y, dir.x))) * 2.0
		if score < best_score:
			best_score = score
			best = id
	if best != "":
		selected = best
		_note_t = 0.0
		main.call("sfx", "menu_move")
		queue_redraw()


## Why the Rift can't take you to `id` ("" = it can). Remembered while the map is open (drawn every frame).
func reason(id: String) -> String:
	if not _reasons.has(id):
		_reasons[id] = RIFT.blocked_reason(story, _map_id, id)
	return str(_reasons[id])


## Can the Rift take you to the selected place right now?
func can_travel() -> bool:
	return rift_open and reason(selected) == ""


## RIFT TRAVEL to the selected place: hands the trip to the overworld, or says why it can't go.
func travel() -> bool:
	if not rift_open or _travelling:
		return false
	var why := reason(selected)
	var ow: Variant = main.get("current")
	if why == "" and not (ow is Node and (ow as Node).has_method("rift_travel")):
		why = "The Rift can't find you here."
	if why != "":
		main.call("sfx", "error")
		_note = why
		_note_t = 2.4
		queue_redraw()
		return false
	_travelling = true
	main.call("sfx", "menu_select")
	(ow as Node).call("rift_travel", selected)
	return true


func _exit() -> void:
	main.call("sfx", "menu_back")
	GauntletUI.menu_exit(self, main)
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or _born == Engine.get_process_frames():
		return
	if _travelling:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and BACK.has_point(p)):
			_exit()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if rift_open and GO.has_point(p):
				travel()
				return
			for place: Dictionary in Journal.places():
				if _pos(place).distance_to(p) <= 16.0:
					if str(place["id"]) != selected:
						selected = str(place["id"])
						_note_t = 0.0
						main.call("sfx", "menu_move")
						queue_redraw()
					elif rift_open:
						travel()   # clicking the picked place again travels there
					break
		return
	if event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("field_map") and not event.is_echo()) or (event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_M or event.keycode == KEY_M)):
		_exit()
	elif rift_open and event.is_action_pressed("ui_accept") and not event.is_echo():
		travel()
	elif event.is_action_pressed("ui_left", true):
		step(Vector2.LEFT)
	elif event.is_action_pressed("ui_right", true):
		step(Vector2.RIGHT)
	elif event.is_action_pressed("ui_up", true):
		step(Vector2.UP)
	elif event.is_action_pressed("ui_down", true):
		step(Vector2.DOWN)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("111524"))
	GauntletUI.ribbon(self, Rect2(14, 12, 238, 28), "TOWN MAP", 14)
	GauntletUI.card(self, BACK, false, 1.0, 0.0)
	GauntletUI.text(self, BACK.position + Vector2(0, 18), "Back (Esc)", 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, BACK.size.x)
	_draw_board()
	_draw_info()
	if rift_open:
		GauntletUI.text(self, Vector2(262, 31), "RIFT OPEN", 11, RIFT_BLUE)
		GauntletUI.text(self, Vector2(14, 350), "Click a place twice or press %s: Rift travel   Esc: back" % KeyBindings.hint("ui_accept"), 10, GauntletUI.TEXT_DIM)
	else:
		GauntletUI.text(self, Vector2(14, 350), "Arrows / mouse: look around   Esc: back", 10, GauntletUI.TEXT_DIM)
	GauntletUI.text(self, Vector2(330, 350), "Red pin: you   Gold star: next step", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 296)


func _draw_board() -> void:
	GauntletUI.plate(self, BOARD)
	var land := BOARD.grow(-8)
	if _painted != null:
		draw_texture_rect(_painted, land, false)
		draw_rect(land, GauntletUI.GOLD_LO, false, 1.0)
		for p: Dictionary in Journal.places():
			_draw_place(p)
		return
	draw_rect(land, Color("26402f"))
	# soft land texture: a few darker hills and a river, all fixed (no randomness)
	for i in 14:
		var r := 8.0 + fmod(i * 7.0, 12.0)
		var c := land.position + Vector2(r, r) + Vector2(fmod(i * 97.0, land.size.x - 2.0 * r), fmod(i * 61.0 + 17.0, land.size.y - 2.0 * r))
		draw_circle(c, r, Color("2d4a36"))
	var river := PackedVector2Array([Vector2(land.position.x + 250, land.position.y), Vector2(land.position.x + 270, land.position.y + 70),
		Vector2(land.position.x + 255, land.position.y + 150), Vector2(land.position.x + 290, land.end.y)])
	draw_polyline(river, Color("3b6fa8"), 6.0)
	draw_polyline(river, Color("5fa0d8"), 2.0)
	draw_rect(Rect2(land.position, Vector2(land.size.x, 26)), Color("dfe8f4", 0.18))   # clouds over the north
	draw_rect(land, GauntletUI.GOLD_LO, false, 1.0)
	# roads
	for p: Dictionary in Journal.places():
		for to in p.get("links", []):
			var q := Journal.place(str(to))
			if q.is_empty():
				continue
			var a := _pos(p)
			var b := _pos(q)
			if _locked(q):
				var n := int(a.distance_to(b) / 9.0)
				for k in n:
					if k % 2 == 0:
						draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), Color(ROAD, 0.5), 3.0)
				continue
			draw_line(a, b, ROAD_EDGE, 8.0)
			draw_line(a, b, ROAD, 5.0)
	# places
	for p: Dictionary in Journal.places():
		_draw_place(p)


func _draw_place(p: Dictionary) -> void:
	var id := str(p.get("id", ""))
	var c := _pos(p)
	var seen := _visited.has(id)
	var locked := _locked(p)
	var kind := str(p.get("kind", "route"))
	var fill := Color("e2b04a") if seen else Color("6a6f86")
	if locked:
		fill = Color("3a3f58")
	var sel := id == selected
	if rift_open and reason(id) == "":
		# a place the Rift can take you to: a thin blue ring round it
		draw_arc(c, 13.0, 0.0, TAU, 28, Color(RIFT_BLUE, 0.9), 2.0)
	if sel:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		draw_circle(c, 17.0 + pulse * 2.0, Color(GauntletUI.GOLD_HI, 0.18))
		draw_arc(c, 16.0, 0.0, TAU, 32, GauntletUI.GOLD_HI, 2.0)
	match kind:
		"town":
			draw_rect(Rect2(c - Vector2(10, 10), Vector2(20, 20)), ROAD_EDGE)
			draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), fill)
			draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), fill.darkened(0.35))
		"dungeon":
			var pts := PackedVector2Array([c + Vector2(0, -11), c + Vector2(11, 0), c + Vector2(0, 11), c + Vector2(-11, 0)])
			draw_colored_polygon(pts, ROAD_EDGE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)]), fill if not seen else Color("8a5ac8"))
		"site":
			draw_circle(c, 9.0, ROAD_EDGE)
			draw_circle(c, 7.0, fill if not seen else Color("52bcbc"))
		_:
			draw_circle(c, 7.0, ROAD_EDGE)
			draw_circle(c, 5.0, fill)
	var label := "???" if locked else str(p.get("name", ""))
	if _painted != null or sel:
		var tw := GauntletUI.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var tag := Rect2((c + Vector2(-tw / 2.0 - 6.0, 14.0)).round(), Vector2(ceilf(tw) + 12.0, 14.0))
		if sel:
			GauntletUI.card(self, tag, true, 1.0, 0.0 if _reduced() else _t, false)
		else:
			draw_rect(tag, Color("111524", 0.72))
	GauntletUI.text(self, c + Vector2(-60, 25), label, 10, GauntletUI.GOLD_HI if sel else (GauntletUI.TEXT if seen else GauntletUI.TEXT_DIM), HORIZONTAL_ALIGNMENT_CENTER, 120)
	if rift_open and not seen and not locked:
		_padlock(c + Vector2(10, -10))   # not visited yet: the Rift won't open onto it
	var bob := 0.0 if _reduced() else sin(_t * 3.0) * 2.0
	if id == _goal:
		_star(c + Vector2(13, -13 + bob), 6.0, GauntletUI.GOLD_HI)
	if id == _here:
		var pin := c + Vector2(-12, -14 - bob)
		draw_line(pin, pin + Vector2(0, 9), Color("7a1c1c"), 2.0)
		draw_circle(pin, 4.5, Color("7a1c1c"))
		draw_circle(pin, 3.5, Color("f05a4a"))


## A small grey padlock: a place the Rift can't take you to because you haven't been there.
func _padlock(c: Vector2) -> void:
	draw_arc(c + Vector2(0, -3), 3.5, PI, TAU, 10, Color("1a1d2c"), 3.0)
	draw_arc(c + Vector2(0, -3), 3.5, PI, TAU, 10, Color("b8bccc"), 1.4)
	draw_rect(Rect2(c + Vector2(-5.5, -3.5), Vector2(11, 9)), Color("1a1d2c"))
	draw_rect(Rect2(c + Vector2(-4.5, -2.5), Vector2(9, 7)), Color("b8bccc"))
	draw_rect(Rect2(c + Vector2(-0.5, -0.5), Vector2(1, 3)), Color("1a1d2c"))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, GauntletUI.GOLD_INK)
	var inner := PackedVector2Array()
	for pt in pts:
		inner.append(c + (pt - c) * 0.75)
	draw_colored_polygon(inner, col)


func _draw_info() -> void:
	GauntletUI.plate(self, INFO)
	var p := Journal.place(selected)
	if p.is_empty():
		return
	if rift_open:
		_draw_go()
	var x := INFO.position.x + 14
	var w := INFO.size.x - 28
	var y := INFO.position.y + 26
	if _locked(p):
		GauntletUI.text(self, Vector2(x, y), "???", 17, GauntletUI.GOLD_HI)
		draw_multiline_string(GauntletUI.font(), Vector2(x, y + 26), "Somewhere you can't reach yet.", HORIZONTAL_ALIGNMENT_LEFT, w, 12, 3, GauntletUI.TEXT_DIM)
		return
	var id := str(p["id"])
	var seen := _visited.has(id)
	GauntletUI.text(self, Vector2(x, y), str(p.get("name", "")), 16, GauntletUI.GOLD_HI)
	y += 18
	var tags: Array[String] = []
	if id == _here:
		tags.append("You are here")
	if id == _goal:
		tags.append("Next step")
	if not seen:
		tags.append("Not visited yet")
	if not tags.is_empty():
		GauntletUI.text(self, Vector2(x, y), "  •  ".join(tags), 10, GauntletUI.WARN if id == _goal else GauntletUI.TEXT_DIM)
	y += 10
	draw_multiline_string(GauntletUI.font(), Vector2(x, y + 12), str(p.get("blurb", "")), HORIZONTAL_ALIGNMENT_LEFT, w, 12, 3, GauntletUI.TEXT)
	y += 58
	var spots: Array = p.get("spots", [])
	var bottom := GO.position.y - 30.0 if rift_open else INFO.end.y - 8.0   # keep the list clear of the button and its note
	if seen and not spots.is_empty():
		GauntletUI.text(self, Vector2(x, y), "PLACES", 10, GauntletUI.GOLD)
		y += 14
		for s in spots:
			if y > bottom:
				break
			GauntletUI.text(self, Vector2(x + 6, y), "• " + str(s), 11, GauntletUI.TEXT)
			y += 14
		y += 4
	if _wild.has(id) and y < bottom - 14:
		GauntletUI.text(self, Vector2(x, y), "WILD HUMANMONS", 10, GauntletUI.GOLD)
		y += 14
		for area: Dictionary in _wild[id]:
			if y > bottom:
				break
			var lv: Array = area.get("levels", [])
			var range_text := "Lv %d-%d" % [int(lv[0]), int(lv[1])] if lv.size() == 2 else ""
			GauntletUI.text(self, Vector2(x + 6, y), "%s  %s" % [str(area["name"]) if seen else "???", range_text], 11, GauntletUI.TEXT)
			y += 14
		y += 4
	var here_quests: Array[String] = []
	for q: Dictionary in Journal.side_quests(story):
		if not bool(q["done"]) and str(q["where"]) == id:
			here_quests.append(str(q["title"]))
	if not here_quests.is_empty() and y < bottom - 12:
		GauntletUI.text(self, Vector2(x, y), "SIDE QUESTS HERE", 10, GauntletUI.GOLD)
		y += 14
		for title in here_quests:
			if y > bottom:
				break
			GauntletUI.text(self, Vector2(x + 6, y), "• " + title, 11, GauntletUI.TEXT)
			y += 14


## The RIFT TRAVEL button: lit when the Rift can take you to the selected place, dim with the reason when it can't.
func _draw_go() -> void:
	var ok := can_travel()
	var a := 1.0 if ok else 0.55
	GauntletUI.card(self, GO, ok, a, 0.0 if _reduced() else _t, false)
	if ok and not _reduced():
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_rect(GO.grow(2.0), Color(RIFT_BLUE, 0.25 + 0.35 * pulse), false, 2.0)
	GauntletUI.text(self, GO.position + Vector2(0, 19), "RIFT TRAVEL (%s)" % KeyBindings.hint("ui_accept"), 13, GauntletUI.choice_text(ok) if ok else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, GO.size.x)
	var why := _note if _note_t > 0.0 else ""
	if not ok and why == "":
		why = reason(selected)
	if why != "":
		draw_multiline_string(GauntletUI.font(), Vector2(GO.position.x, GO.position.y - 22), why, HORIZONTAL_ALIGNMENT_LEFT, GO.size.x, 10, 2, GauntletUI.WARN if _note_t > 0.0 else GauntletUI.TEXT_DIM)
