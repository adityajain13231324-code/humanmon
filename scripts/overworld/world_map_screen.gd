extends Control
## TOWN MAP (BAG > KEY ITEMS, M in the field, or Z / M in the Journal). Two views (Tab, Q or E switches):
## - REGION: the whole world. The painted board (Chapters 1 to 3) sits inside a bigger world canvas; lands you haven't
##   reached are under cloud. Your marker (your face in a gold ring) sits inside your place's area at the same spot your
##   tile has on that map, so it moves as you walk. Pan by dragging, zoom with + / - or the mouse wheel.
## - AREA: the map you're standing on, drawn from its own picture, with fog over the parts you haven't walked near
##   (scripts/game/fog.gd), exits, doors, the next step's pin, friends online and you on your exact tile.
## Places come from data/story/world_map.json ("pos": spot on the painted board, or "world": spot on the world canvas;
## optional "rect" [x, y, w, h] on the world canvas for the area the live marker moves in; "hidden": a flag that must be
## set before the place shows at all).
## RIFT travel (after the Rift Warden, scripts/game/rift_travel.gd): click a place you've been to (or press Z on it),
## then click it again or press RIFT TRAVEL, and the overworld takes you there (OverworldScreen.rift_travel).

signal closed
const FIELD_PATH := "res://data/story/wild_humanmons.json"
const BOARD := Rect2(14, 48, 384, 284)
const INFO := Rect2(408, 48, 218, 284)
const BACK := Rect2(541, 12, 85, 28)
const VIEW_BTN := Rect2(392, 12, 140, 28)
const ROAD := Color("c9a46a")
const ROAD_EDGE := Color("4a3420")
## Gemini's painted map (pack 3). It already shows the roads, so the drawn roads are skipped on it.
const PAINTED := "res://assets/ui/town_map_board.png"
const RIFT := preload("res://scripts/game/rift_travel.gd")
const RIFT_BLUE := Color("5aa0e0")
## The RIFT TRAVEL button at the foot of the info panel (only once the Rift is open).
const GO := Rect2(420, 290, 194, 30)
## The world canvas, and where the painted board sits on it (its 368 x 268 land drawn 800 wide).
const WORLD := Vector2(1280, 800)
const PAINTED_AT := Rect2(480, 108, 800, 582.6)
## Zoom steps in screen pixels per world unit: the whole world, the painted board at its own size (default), close up.
const ZOOMS := [0.335, 0.46, 0.92]
const AREA_ZOOMS := [1.0, 2.0]
const CLOUD := Color("dfe4ee")
const CLOUD_SHADE := Color("8e97ad")
const FRIEND_COLOURS := [Color("6ab8ff"), Color("ff7a6e"), Color("7ee08a"), Color("ffd05a")]

var main: Node
var story: Dictionary
var focus := ""              # map id to select first ("" = where the player is)
var selected := ""
var view := "region"         # "region" or "area"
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
var _land := BOARD.grow(-8)
var _clip: Control           # the board's window: everything on the map is drawn in it, clipped to its edge
var _zoom_i := 1
var _cam := PAINTED_AT.get_center()
var _cam_goal := PAINTED_AT.get_center()
var _area_zoom_i := 0
var _area_cam := Vector2.ZERO
var _clouds: Array = []      # [Vector2 centre, radius] on the world canvas
var _drag_from := Vector2.ZERO
var _drag_cam := Vector2.ZERO
var _dragging := false
var _pressed := false
var _maps: Dictionary = {}   # map id -> its JSON (size, pictures, warps), read once
var _area: Dictionary = {}   # the map the Area view shows
var _area_tex: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_born = Engine.get_process_frames()
	_painted = load(PAINTED) as Texture2D if ResourceLoader.exists(PAINTED) else null
	_map_id = str(story.get("map", ""))
	var ow: Variant = main.get("current")
	if ow is OverworldScreen and (ow as OverworldScreen).player != null and (ow as OverworldScreen).map != null:
		# where you really stand right now (the save's spot can lag a step behind)
		var pl := (ow as OverworldScreen).player
		_map_id = (ow as OverworldScreen).map.id
		story["pos"] = [pl.cell.x, pl.cell.y]
		story["facing"] = pl.facing
	_here = Journal.region_of(_map_id)
	rift_open = RIFT.unlocked(story)
	_goal = str(Journal.next_step(story).get("where", ""))
	_visited = Journal.visited(story)
	var field: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIELD_PATH)) if FileAccess.file_exists(FIELD_PATH) else null
	if field is Dictionary:
		for area: Dictionary in field.get("areas", {}).values():
			var spots: Array = _wild.get_or_add(str(area.get("map", "")), [])
			spots.append({"name": str(area.get("name", "")), "levels": area.get("level", area.get("levels", []))})
	selected = focus if _shown(Journal.place(focus)) else _here
	if not _shown(Journal.place(selected)):
		selected = str((Journal.places()[0] as Dictionary).get("id", "")) if not Journal.places().is_empty() else ""
	_clip = Control.new()
	_clip.position = _land.position
	_clip.size = _land.size
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.draw.connect(_draw_map)
	add_child(_clip)
	_make_clouds()
	_area = _map_data(_map_id)
	for key in ["ground", "above"]:
		var path := str(_area.get(key, ""))
		_area_tex.append(load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null)
	_cam = _start_cam()
	_cam_goal = _cam
	main.call("sfx", "menu_open")
	GauntletUI.menu_enter(self, main)


func _process(delta: float) -> void:
	_t += delta
	if _note_t > 0.0:
		_note_t -= delta
		if _note_t <= 0.0:
			queue_redraw()
	if _cam != _cam_goal:
		_cam = _cam_goal if _reduced() or _cam.distance_to(_cam_goal) < 0.5 else _cam.lerp(_cam_goal, minf(1.0, delta * 10.0))
		_clip.queue_redraw()
	if not _reduced():
		queue_redraw()
		_clip.queue_redraw()


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _locked(p: Dictionary) -> bool:
	return p.has("locked") and not Story.has(story, str(p["locked"]))


## A place shows on the map unless it is still "hidden" behind a story flag (later chapters: no spoilers).
func _shown(p: Dictionary) -> bool:
	return not p.is_empty() and (not p.has("hidden") or Story.has(story, str(p["hidden"])))


# ================================================================== the world canvas

## A place's spot on the world canvas.
static func world_pos(p: Dictionary) -> Vector2:
	if p.has("world"):
		var w: Array = p["world"]
		return Vector2(float(w[0]), float(w[1]))
	var at: Array = p.get("pos", [0, 0])
	var land := BOARD.grow(-8)
	return PAINTED_AT.position + (Vector2(float(at[0]), float(at[1])) - land.position) * (PAINTED_AT.size.x / land.size.x)


## The area of the world canvas a place's map stands for: your marker moves inside it as you walk.
static func world_rect(p: Dictionary) -> Rect2:
	if p.has("rect"):
		var r: Array = p["rect"]
		return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var size: Vector2 = {"town": Vector2(64, 48), "route": Vector2(52, 40)}.get(str(p.get("kind", "route")), Vector2(36, 28))
	return Rect2(world_pos(p) - size / 2.0, size)


## Kept for the arrow keys and the tests: a place's spot (on the world canvas).
func _pos(p: Dictionary) -> Vector2:
	return world_pos(p)


func zoom() -> float:
	return float(ZOOMS[_zoom_i])


## World canvas -> the board window's own pixels.
func to_view(w: Vector2) -> Vector2:
	return _land.size / 2.0 + (w - _cam) * zoom()


func _clamp_cam(c: Vector2, z: float) -> Vector2:
	var half := _land.size / 2.0 / z
	var out := c
	for axis in 2:
		if half[axis] * 2.0 >= WORLD[axis]:
			out[axis] = WORLD[axis] / 2.0
		else:
			out[axis] = clampf(c[axis], half[axis], WORLD[axis] - half[axis])
	return out


## Opening: the painted board exactly as before when the place you look at is on it; otherwise centred on that place.
func _start_cam() -> Vector2:
	var home := _clamp_cam(PAINTED_AT.get_center(), zoom())
	var p := Journal.place(selected)
	if p.is_empty():
		return home
	var at := world_pos(p)
	var view_rect := Rect2(home - _land.size / 2.0 / zoom(), _land.size / zoom()).grow(-24.0 / zoom())
	return home if view_rect.has_point(at) else _clamp_cam(at, zoom())


## Moves the camera just enough to keep the selected place in view.
func _follow_selected() -> void:
	var p := Journal.place(selected)
	if p.is_empty():
		return
	var at := world_pos(p)
	var half := _land.size / 2.0 / zoom() - Vector2(40, 40) / zoom()
	var goal := _cam_goal
	for axis in 2:
		if at[axis] < goal[axis] - half[axis]:
			goal[axis] = at[axis] + half[axis]
		elif at[axis] > goal[axis] + half[axis]:
			goal[axis] = at[axis] - half[axis]
	_cam_goal = _clamp_cam(goal, zoom())


func set_zoom(i: int) -> void:
	if view == "area":
		_area_zoom_i = clampi(i, 0, AREA_ZOOMS.size() - 1)
		main.call("sfx", "menu_move")
		_clip.queue_redraw()
		return
	var j := clampi(i, 0, ZOOMS.size() - 1)
	if j == _zoom_i:
		return
	_zoom_i = j
	_cam = _clamp_cam(_cam, zoom())
	_cam_goal = _cam
	_follow_selected()
	_cam = _cam_goal
	main.call("sfx", "menu_move")
	_clip.queue_redraw()


func zoom_step(d: int) -> void:
	set_zoom((_area_zoom_i if view == "area" else _zoom_i) + d)


## Tab / Q / E: Region view <-> Area view.
func toggle_view() -> void:
	view = "area" if view == "region" else "region"
	main.call("sfx", "menu_select")
	queue_redraw()
	_clip.queue_redraw()


## Fixed cloud puffs over every part of the world canvas off the painted board, except round places you can see.
func _make_clouds() -> void:
	_clouds.clear()
	var clear_at: Array[Vector2] = []
	for p: Dictionary in Journal.places():
		if _shown(p) and p.has("world") and _visited.has(str(p.get("id", ""))):
			clear_at.append(world_pos(p))
	var gx := 0
	while gx < int(WORLD.x):
		var gy := 0
		while gy < int(WORLD.y):
			var h := absi(hash(Vector2i(gx, gy)))
			var c := Vector2(gx + 32 + (h % 23) - 11, gy + 32 + ((h / 23) % 23) - 11)
			var r := 44.0 + float(h % 17)
			# no cloud reaches onto the painted board: it looks just as before at the usual zoom
			var nearest := Vector2(clampf(c.x, PAINTED_AT.position.x, PAINTED_AT.end.x), clampf(c.y, PAINTED_AT.position.y, PAINTED_AT.end.y))
			var clear := c.distance_to(nearest) < r + 10.0
			for q in clear_at:
				if c.distance_to(q) < 120.0:
					clear = true
			if not clear:
				_clouds.append([c, r])
			gy += 56
		gx += 56


## Where you are on the world canvas, live: your tile on your place's map mapped into that place's area. Inside a room it
## is the tile you went in from.
func marker_world() -> Vector2:
	var p := Journal.place(_here)
	if p.is_empty():
		return Vector2(-1, -1)
	var rect := world_rect(p)
	var cell := Vector2(-1, -1)
	if _map_id == _here:
		var pos: Array = story.get("pos", [])
		if pos.size() == 2:
			cell = Vector2(float(pos[0]), float(pos[1]))
	else:
		var lo: Variant = story.get("last_outdoor")
		if typeof(lo) == TYPE_ARRAY and (lo as Array).size() == 3 and str(lo[0]) == _here:
			cell = Vector2(float(lo[1]), float(lo[2]))
	var d := _map_data(_here)
	var w := float(d.get("width", 0))
	var h := float(d.get("height", 0))
	if cell.x < 0 or w <= 0 or h <= 0:
		return rect.get_center()
	return rect.position + Vector2((cell.x + 0.5) / w, (cell.y + 0.5) / h) * rect.size


func _map_data(id: String) -> Dictionary:
	if id == "":
		return {}
	if not _maps.has(id):
		_maps[id] = Journal._load(Journal.MAP_PATH % id)
	return _maps[id]


## Moves the cursor to the nearest place roughly in that direction.
func step(dir: Vector2) -> void:
	var from := _pos(Journal.place(selected))
	var best := ""
	var best_score := INF
	for p: Dictionary in Journal.places():
		var id := str(p.get("id", ""))
		if id == selected or not _shown(p):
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
		_follow_selected()
		main.call("sfx", "menu_move")
		queue_redraw()
		_clip.queue_redraw()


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
	if event is InputEventMouseButton:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		get_viewport().set_input_as_handled()
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP and _land.has_point(p):
			zoom_step(1)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN and _land.has_point(p):
			zoom_step(-1)
		elif event.pressed and (event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and BACK.has_point(p))):
			_exit()
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if VIEW_BTN.has_point(p):
				toggle_view()
			elif view == "region" and rift_open and GO.has_point(p):
				travel()
			elif _land.has_point(p):
				_pressed = true
				_dragging = false
				_drag_from = p
				_drag_cam = _cam_goal if view == "region" else _area_cam
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _pressed:
			_pressed = false
			if not _dragging and view == "region":
				_click_place(p)
			_dragging = false
		return
	if event is InputEventMouseMotion and _pressed:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if _dragging or p.distance_to(_drag_from) > 5.0:
			_dragging = true
			if view == "region":
				_cam_goal = _clamp_cam(_drag_cam - (p - _drag_from) / zoom(), zoom())
				_cam = _cam_goal
			else:
				_area_cam = _drag_cam - (p - _drag_from) / _area_scale()
			_clip.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	var key := (event as InputEventKey).physical_keycode if event is InputEventKey else KEY_NONE
	var logical := (event as InputEventKey).keycode if event is InputEventKey else KEY_NONE
	var pressed_once: bool = event is InputEventKey and event.pressed and not event.echo
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("field_map") and not event.is_echo()) or (pressed_once and (key == KEY_M or logical == KEY_M)):
		_exit()
	elif pressed_once and (key in [KEY_TAB, KEY_Q, KEY_E] or logical in [KEY_TAB, KEY_Q, KEY_E]):
		toggle_view()
	elif pressed_once and (key in [KEY_EQUAL, KEY_KP_ADD, KEY_PLUS] or logical in [KEY_EQUAL, KEY_KP_ADD, KEY_PLUS]):
		zoom_step(1)
	elif pressed_once and (key in [KEY_MINUS, KEY_KP_SUBTRACT] or logical in [KEY_MINUS, KEY_KP_SUBTRACT]):
		zoom_step(-1)
	elif view == "area":
		var pan := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}
		for action: String in pan:
			if event.is_action_pressed(action, true):
				_area_cam += (pan[action] as Vector2) * 64.0 / _area_scale()
				_clip.queue_redraw()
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


## A click on the board in Region view: pick the place under it (clicking the picked place again travels).
func _click_place(p: Vector2) -> void:
	var local := p - _land.position
	for place: Dictionary in Journal.places():
		if not _shown(place) or to_view(world_pos(place)).distance_to(local) > 16.0:
			continue
		if str(place["id"]) != selected:
			selected = str(place["id"])
			_note_t = 0.0
			main.call("sfx", "menu_move")
			queue_redraw()
			_clip.queue_redraw()
		elif rift_open:
			travel()
		return


# ================================================================== drawing

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("111524"))
	GauntletUI.ribbon(self, Rect2(14, 12, 238, 28), "TOWN MAP" if view == "region" else "AREA MAP", 14)
	GauntletUI.card(self, BACK, false, 1.0, 0.0)
	GauntletUI.text(self, BACK.position + Vector2(0, 18), "Back (Esc)", 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, BACK.size.x)
	GauntletUI.card(self, VIEW_BTN, false, 1.0, 0.0, false)
	GauntletUI.text(self, VIEW_BTN.position + Vector2(0, 18), ("AREA MAP" if view == "region" else "WORLD MAP") + " (Tab)", 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, VIEW_BTN.size.x)
	GauntletUI.plate(self, BOARD)
	if view == "region":
		_draw_info()
		if rift_open:
			GauntletUI.text(self, Vector2(262, 31), "RIFT OPEN", 11, RIFT_BLUE)
			GauntletUI.text(self, Vector2(14, 350), "Click twice or %s: Rift travel   +/-: zoom   Tab: area" % KeyBindings.hint("ui_accept"), 10, GauntletUI.TEXT_DIM)
		else:
			GauntletUI.text(self, Vector2(14, 350), "Arrows / mouse: look around   +/-: zoom   Tab: area", 10, GauntletUI.TEXT_DIM)
		GauntletUI.text(self, Vector2(330, 350), "Gold ring: you   Gold star: next step", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 296)
	else:
		_draw_area_info()
		GauntletUI.text(self, Vector2(14, 350), "Arrows / drag: look around   +/-: zoom   Tab: world map", 10, GauntletUI.TEXT_DIM)
		GauntletUI.text(self, Vector2(330, 350), "Gold ring: you   Arrows: ways out", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 296)


## Draws into the board's window (_clip): the world canvas in Region view, or the current map in Area view.
func _draw_map() -> void:
	var ci := _clip
	if view == "area":
		_draw_area()
		ci.draw_rect(Rect2(Vector2.ZERO, _land.size), GauntletUI.GOLD_LO, false, 1.0)
		return
	var z := zoom()
	ci.draw_rect(Rect2(Vector2.ZERO, _land.size), Color("1b2a33"))
	# the land beyond the painted board, drawn in code until its own painting exists (Chapter 4 plan, prompt G01)
	ci.draw_set_transform(_land.size / 2.0 - _cam * z, 0.0, Vector2(z, z))
	ci.draw_rect(Rect2(Vector2.ZERO, WORLD), Color("2e4a35"))
	for i in 18:
		var r := 30.0 + fmod(i * 13.0, 40.0)
		ci.draw_circle(Vector2(30.0 + fmod(i * 197.0, 440.0), 60.0 + fmod(i * 131.0, 680.0)), r, Color("355540"))
	ci.draw_rect(Rect2(0, 690, WORLD.x, 110), Color("2f5d8a"))      # the southern sea
	if _painted != null:
		ci.draw_texture_rect(_painted, PAINTED_AT, false)
	else:
		ci.draw_rect(PAINTED_AT, Color("26402f"))
	for c: Array in _clouds:
		ci.draw_circle((c[0] as Vector2) + Vector2(6, 8), float(c[1]), Color(CLOUD_SHADE, 0.55))
	for c: Array in _clouds:
		ci.draw_circle(c[0], float(c[1]), Color(CLOUD, 0.93))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _painted == null:
		_draw_roads()
	for p: Dictionary in Journal.places():
		if _shown(p):
			_draw_place(p)
	_draw_friends()
	if _here != "" and _shown(Journal.place(_here)):
		WorldMarks.you(ci, to_view(marker_world()), str(story.get("facing", "down")), 0.0 if _reduced() else _t, 1.0, 1.25, true)
	ci.draw_rect(Rect2(Vector2.ZERO, _land.size), GauntletUI.GOLD_LO, false, 1.0)


func _draw_roads() -> void:
	for p: Dictionary in Journal.places():
		if not _shown(p):
			continue
		for to in p.get("links", []):
			var q := Journal.place(str(to))
			if not _shown(q):
				continue
			var a := to_view(world_pos(p))
			var b := to_view(world_pos(q))
			if _locked(q):
				var n := int(a.distance_to(b) / 9.0)
				for k in n:
					if k % 2 == 0:
						_clip.draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), Color(ROAD, 0.5), 3.0)
				continue
			_clip.draw_line(a, b, ROAD_EDGE, 8.0)
			_clip.draw_line(a, b, ROAD, 5.0)


func _draw_place(p: Dictionary) -> void:
	var ci := _clip
	var id := str(p.get("id", ""))
	var c := to_view(world_pos(p))
	if not Rect2(Vector2.ZERO, _land.size).grow(40).has_point(c):
		return
	var seen := _visited.has(id)
	var locked := _locked(p)
	var kind := str(p.get("kind", "route"))
	var fill := Color("e2b04a") if seen else Color("6a6f86")
	if locked:
		fill = Color("3a3f58")
	var sel := id == selected
	if rift_open and reason(id) == "":
		# a place the Rift can take you to: a thin blue ring round it
		ci.draw_arc(c, 13.0, 0.0, TAU, 28, Color(RIFT_BLUE, 0.9), 2.0)
	if sel:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		ci.draw_circle(c, 17.0 + pulse * 2.0, Color(GauntletUI.GOLD_HI, 0.18))
		ci.draw_arc(c, 16.0, 0.0, TAU, 32, GauntletUI.GOLD_HI, 2.0)
	match kind:
		"town":
			ci.draw_rect(Rect2(c - Vector2(10, 10), Vector2(20, 20)), ROAD_EDGE)
			ci.draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), fill)
			ci.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), fill.darkened(0.35))
		"dungeon":
			var pts := PackedVector2Array([c + Vector2(0, -11), c + Vector2(11, 0), c + Vector2(0, 11), c + Vector2(-11, 0)])
			ci.draw_colored_polygon(pts, ROAD_EDGE)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)]), fill if not seen else Color("8a5ac8"))
		"site":
			ci.draw_circle(c, 9.0, ROAD_EDGE)
			ci.draw_circle(c, 7.0, fill if not seen else Color("52bcbc"))
		_:
			ci.draw_circle(c, 7.0, ROAD_EDGE)
			ci.draw_circle(c, 5.0, fill)
	var label := "???" if locked else str(p.get("name", ""))
	var tw := GauntletUI.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var tag := Rect2((c + Vector2(-tw / 2.0 - 6.0, 14.0)).round(), Vector2(ceilf(tw) + 12.0, 14.0))
	if sel:
		GauntletUI.card(ci, tag, true, 1.0, 0.0 if _reduced() else _t, false)
	else:
		ci.draw_rect(tag, Color("111524", 0.72))
	GauntletUI.text(ci, c + Vector2(-60, 25), label, 10, GauntletUI.GOLD_HI if sel else (GauntletUI.TEXT if seen else GauntletUI.TEXT_DIM), HORIZONTAL_ALIGNMENT_CENTER, 120)
	if rift_open and not seen and not locked:
		_padlock(ci, c + Vector2(10, -10))   # not visited yet: the Rift won't open onto it
	var bob := 0.0 if _reduced() else sin(_t * 3.0) * 2.0
	if id == _goal:
		_star(ci, c + Vector2(13, -13 + bob), 6.0, GauntletUI.GOLD_HI)


## Friends in your online room: a coloured dot with their name, on the place they're in.
func _draw_friends() -> void:
	var i := 0
	for f: Dictionary in WorldMarks.friends():
		var p := Journal.place(Journal.region_of(str(f["map"])))
		if _shown(p):
			var at := to_view(world_pos(p)) + Vector2(-14 + 9 * (i % 4), -18)
			var col: Color = FRIEND_COLOURS[i % FRIEND_COLOURS.size()]
			_clip.draw_circle(at, 4.5, Color(0, 0, 0, 0.8))
			_clip.draw_circle(at, 3.5, col)
			GauntletUI.text(_clip, at + Vector2(-40, -6), str(f["name"]).left(12), 9, col, HORIZONTAL_ALIGNMENT_CENTER, 80)
		i += 1


## A small grey padlock: a place the Rift can't take you to because you haven't been there.
func _padlock(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_arc(c + Vector2(0, -3), 3.5, PI, TAU, 10, Color("1a1d2c"), 3.0)
	ci.draw_arc(c + Vector2(0, -3), 3.5, PI, TAU, 10, Color("b8bccc"), 1.4)
	ci.draw_rect(Rect2(c + Vector2(-5.5, -3.5), Vector2(11, 9)), Color("1a1d2c"))
	ci.draw_rect(Rect2(c + Vector2(-4.5, -2.5), Vector2(9, 7)), Color("b8bccc"))
	ci.draw_rect(Rect2(c + Vector2(-0.5, -0.5), Vector2(1, 3)), Color("1a1d2c"))


func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, GauntletUI.GOLD_INK)
	var inner := PackedVector2Array()
	for pt in pts:
		inner.append(c + (pt - c) * 0.75)
	ci.draw_colored_polygon(inner, col)


# ================================================================== the Area view

## Screen pixels per map pixel: the whole map fits the window at 1x, twice that close up (never bigger than 1:1).
func _area_scale() -> float:
	var w := float(_area.get("width", 1)) * float(_area.get("tile", 32))
	var h := float(_area.get("height", 1)) * float(_area.get("tile", 32))
	var fit := minf(1.0, minf(_land.size.x / maxf(w, 1.0), _land.size.y / maxf(h, 1.0)))
	return minf(1.0, fit * float(AREA_ZOOMS[_area_zoom_i]))


## Map pixels -> the board window's pixels. At 1x the map is centred; closer up it follows you (and the arrow keys).
func area_to_view(px: Vector2) -> Vector2:
	var k := _area_scale()
	var size := Vector2(float(_area.get("width", 1)), float(_area.get("height", 1))) * float(_area.get("tile", 32))
	var centre := size / 2.0
	if _area_zoom_i > 0:
		centre = _you_px() + _area_cam
		var half := _land.size / 2.0 / k
		for axis in 2:
			centre[axis] = size[axis] / 2.0 if half[axis] * 2.0 >= size[axis] else clampf(centre[axis], half[axis], size[axis] - half[axis])
	return _land.size / 2.0 + (px - centre) * k


func _you_px() -> Vector2:
	var pos: Array = story.get("pos", [0, 0])
	var t := float(_area.get("tile", 32))
	return (Vector2(float(pos[0]), float(pos[1])) + Vector2(0.5, 0.5)) * t


func _draw_area() -> void:
	var ci := _clip
	ci.draw_rect(Rect2(Vector2.ZERO, _land.size), Color("101014"))
	if _area.is_empty():
		GauntletUI.text(ci, Vector2(0, _land.size.y / 2.0), "No map of this place.", 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, _land.size.x)
		return
	var k := _area_scale()
	var tile := float(_area.get("tile", 32))
	var w := int(_area.get("width", 0))
	var h := int(_area.get("height", 0))
	var origin := area_to_view(Vector2.ZERO)
	for tex: Texture2D in _area_tex:
		if tex != null:
			ci.draw_texture_rect(tex, Rect2(origin, tex.get_size() * k), false)
	# fog over the chunks you haven't been near
	var chunk := Fog.CHUNK * tile * k
	var whole := Rect2(origin, Vector2(w, h) * tile * k)
	if not Fog.all_seen(story, _map_id):
		for cy in Fog.chunks_h(h):
			for cx in Fog.chunks_w(w):
				if not Fog.seen(story, _map_id, w, h, cx, cy):
					ci.draw_rect(Rect2(origin + Vector2(cx, cy) * chunk, Vector2(chunk, chunk)).intersection(whole), Color(0.10, 0.11, 0.17, 0.94))
	var map := TownMap.load_file(Journal.MAP_PATH % _map_id)
	# STEP gaps not bridged yet, as pale blue marks
	for gap: Dictionary in _area.get("step_gaps", []):
		if gap.has("bridged_if") and Story.has(story, str(gap["bridged_if"])):
			continue
		for c: Array in gap.get("cells", []):
			var cell := Vector2i(int(c[0]), int(c[1]))
			if Fog.seen_cell(story, _map_id, w, h, cell):
				ci.draw_rect(Rect2(area_to_view(Vector2(cell) * tile), Vector2(tile, tile) * k), Color(0.45, 0.75, 1.0, 0.35))
	# exits (one gold arrow and name per way out, even when the way is several tiles wide) and doors (white dots)
	var groups := {}   # "to/dir" -> [sum of cells, count, dir, to]
	for wp: Dictionary in _area.get("warps", []):
		var cell := Vector2i(int(wp.get("x", -1)), int(wp.get("y", -1)))
		if not Fog.seen_cell(story, _map_id, w, h, cell):
			continue
		if WorldMarks.is_exit(wp):
			var dir := WorldMarks.exit_dir(map, cell) if map.errors.is_empty() else Vector2.DOWN
			var g: Array = groups.get_or_add("%s/%s" % [wp.get("to", ""), dir], [Vector2.ZERO, 0, dir, str(wp.get("to", ""))])
			g[0] = (g[0] as Vector2) + Vector2(cell)
			g[1] = int(g[1]) + 1
		else:
			var at := area_to_view((Vector2(cell) + Vector2(0.5, 0.5)) * tile)
			ci.draw_circle(at, 2.5, Color(0, 0, 0, 0.7))
			ci.draw_circle(at, 1.7, Color(1, 1, 1, 0.9))
	for g: Array in groups.values():
		var dir: Vector2 = g[2]
		var at := area_to_view(((g[0] as Vector2) / float(g[1]) + Vector2(0.5, 0.5)) * tile)
		WorldMarks.chevron(ci, at, dir, 5.0, WorldMarks.GOLD)
		var dest := _dest_name(str(g[3]))
		if dest != "":
			var tw := GauntletUI.font().get_string_size(dest, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var lp := at - dir * 14.0
			lp.x = clampf(lp.x, tw / 2.0 + 4.0, _land.size.x - tw / 2.0 - 4.0)
			lp.y = clampf(lp.y, 12.0, _land.size.y - 6.0)
			ci.draw_rect(Rect2(lp + Vector2(-tw / 2.0 - 3.0, -9), Vector2(tw + 6.0, 12)), Color("111524", 0.7))
			GauntletUI.text(ci, lp + Vector2(-60, 0), dest, 9, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 120)
	# the next step's pin, when the Journal names a tile on this map
	var marker: Variant = Journal.next_step(story).get("marker")
	if typeof(marker) == TYPE_DICTIONARY and str(marker.get("map", "")) == _map_id and typeof(marker.get("cell")) == TYPE_ARRAY:
		var mc: Array = marker["cell"]
		var bob := 0.0 if _reduced() else sin(_t * 3.0) * 2.0
		_star(ci, area_to_view((Vector2(float(mc[0]), float(mc[1])) + Vector2(0.5, 0.5)) * tile) + Vector2(0, -6 + bob), 6.0, GauntletUI.GOLD_HI)
	# friends on this map
	var i := 0
	for f: Dictionary in WorldMarks.friends_on(_map_id):
		var at := area_to_view((Vector2(f["cell"]) + Vector2(0.5, 0.5)) * tile)
		var col: Color = FRIEND_COLOURS[i % FRIEND_COLOURS.size()]
		ci.draw_circle(at, 4.5, Color(0, 0, 0, 0.8))
		ci.draw_circle(at, 3.5, col)
		GauntletUI.text(ci, at + Vector2(-40, -7), str(f["name"]).left(12), 9, col, HORIZONTAL_ALIGNMENT_CENTER, 80)
		i += 1
	WorldMarks.you(ci, area_to_view(_you_px()), str(story.get("facing", "down")), 0.0 if _reduced() else _t, 1.0, 1.25, true)


## The name shown by an exit: the place it leads to, or that map's own name.
func _dest_name(to: String) -> String:
	if to == "":
		return ""
	var p := Journal.place(to)
	if not p.is_empty():
		return "???" if _locked(p) or not _shown(p) else str(p.get("name", ""))
	return str(_map_data(to).get("name", ""))


func _draw_area_info() -> void:
	GauntletUI.plate(self, INFO)
	var x := INFO.position.x + 14
	var w := INFO.size.x - 28
	var y := INFO.position.y + 26
	GauntletUI.text(self, Vector2(x, y), str(_area.get("name", "Here")), 16, GauntletUI.GOLD_HI)
	y += 18
	var region := Journal.place(_here)
	if not region.is_empty() and _here != _map_id:
		GauntletUI.text(self, Vector2(x, y), "In %s" % str(region.get("name", "")), 10, GauntletUI.TEXT_DIM)
	y += 18
	var aw := int(_area.get("width", 0))
	var ah := int(_area.get("height", 0))
	if aw > 0 and ah > 0:
		var k := Fog.explored(story, _map_id, aw, ah)
		GauntletUI.text(self, Vector2(x, y), "EXPLORED", 10, GauntletUI.GOLD)
		GauntletUI.text(self, Vector2(x, y), "%d%%" % roundi(k * 100.0), 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, w)
		y += 6
		draw_rect(Rect2(x, y, w, 5), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(x, y, w * k, 5), GauntletUI.GOLD)
		y += 22
	var exits: Array[String] = []
	for wp: Dictionary in _area.get("warps", []):
		if WorldMarks.is_exit(wp):
			var cell := Vector2i(int(wp.get("x", -1)), int(wp.get("y", -1)))
			var dest := _dest_name(str(wp.get("to", ""))) if Fog.seen_cell(story, _map_id, aw, ah, cell) else "???"
			if dest != "" and not exits.has(dest):
				exits.append(dest)
	if not exits.is_empty():
		GauntletUI.text(self, Vector2(x, y), "WAYS OUT", 10, GauntletUI.GOLD)
		y += 14
		for e in exits:
			if y > INFO.end.y - 70:
				break
			GauntletUI.text(self, Vector2(x + 6, y), "• " + e, 11, GauntletUI.TEXT)
			y += 14
		y += 4
	var friends := WorldMarks.friends_on(_map_id)
	if not friends.is_empty() and y < INFO.end.y - 60:
		GauntletUI.text(self, Vector2(x, y), "FRIENDS HERE", 10, GauntletUI.GOLD)
		y += 14
		for f: Dictionary in friends:
			if y > INFO.end.y - 50:
				break
			GauntletUI.text(self, Vector2(x + 6, y), "• " + str(f["name"]).left(16), 11, GauntletUI.TEXT)
			y += 14
	var ky := INFO.end.y - 40
	WorldMarks.you(self, Vector2(x + 7, ky), "down", 0.0, 1.0, 0.8)
	GauntletUI.text(self, Vector2(x + 18, ky + 4), "You", 10, GauntletUI.TEXT_DIM)
	WorldMarks.chevron(self, Vector2(x + 72, ky), Vector2.RIGHT, 5.0, WorldMarks.GOLD)
	GauntletUI.text(self, Vector2(x + 82, ky + 4), "Way out", 10, GauntletUI.TEXT_DIM)
	draw_circle(Vector2(x + 148, ky), 2.5, Color.WHITE)
	GauntletUI.text(self, Vector2(x + 156, ky + 4), "Door", 10, GauntletUI.TEXT_DIM)
	draw_rect(Rect2(x, ky + 12, 10, 10), Color(0.10, 0.11, 0.17))
	draw_rect(Rect2(x, ky + 12, 10, 10), GauntletUI.GOLD_LO, false, 1.0)
	GauntletUI.text(self, Vector2(x + 18, ky + 21), "Not explored yet", 10, GauntletUI.TEXT_DIM)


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
