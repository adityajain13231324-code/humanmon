class_name GroveOil
extends Node2D
## The Fog Maze's lamp oil (Chapter 4, the Mirror Grove's first floor).
##
## A map turns it on with "oil": {"max": 60, "lamps": [{"id", "x", "y", "stand": [x, y], "face"}], "start": [x, y],
## "wisps": [[x, y]...], "lit_texture", "wisp_texture"}. The map is dark (data/maps/map_glows.json): you only see by
## the lamp you carry, and its light shrinks as its oil runs down, one drop a step. Face a hanging lantern and press
## talk: an unlit one lights for good (flag "<id>_lit") and fills your lamp; a lit one fills it again. Run dry and you
## feel your way back to the last lantern you lit (or the way in), never the floor's start. Blue wisps hang over dead
## ends. Oil isn't saved: the lamp is full again whenever you come back to the floor.

const LOW := 12
const MIN_RADIUS := 58.0

var ow: Node
var story: Dictionary
var max_oil := 60
var oil := 60
var lamps: Dictionary = {}     # Vector2i lamp cell -> lamp dict
var start := Vector2i.ZERO
var last := Vector2i.ZERO      # where you come back to when the oil runs out
var _lit: Dictionary = {}      # lamp id -> Sprite2D
var _wisps: Array[Sprite2D] = []
var _warned := false
var _t := 0.0
var _lit_tex: Texture2D
var _full_radius := 130.0


static func lit_flag(lamp_id: String) -> String:
	return lamp_id + "_lit"


func build(screen: Node, cfg: Dictionary, st: Dictionary) -> void:
	ow = screen
	story = st
	max_oil = maxi(10, int(cfg.get("max", 60)))
	oil = max_oil
	var s: Array = cfg.get("start", [0, 0])
	start = Vector2i(int(s[0]), int(s[1]))
	last = start
	var lp := str(cfg.get("lit_texture", ""))
	_lit_tex = load(lp) as Texture2D if lp != "" and ResourceLoader.exists(lp) else null
	for l: Dictionary in cfg.get("lamps", []):
		var c := Vector2i(int(l.get("x", 0)), int(l.get("y", 0)))
		lamps[c] = l
		if Story.has(story, lit_flag(str(l.get("id", "")))):
			_show_lit(l)
			var stand: Array = l.get("stand", [c.x, c.y + 1])
			last = Vector2i(int(stand[0]), int(stand[1]))   # the deepest lantern you've lit (they're in path order)
	var wp := str(cfg.get("wisp_texture", ""))
	var wisp_tex: Texture2D = load(wp) as Texture2D if wp != "" and ResourceLoader.exists(wp) else null
	for c: Array in cfg.get("wisps", []):
		var w := Sprite2D.new()
		w.texture = wisp_tex
		w.hframes = 4 if wisp_tex != null else 1
		w.position = Vector2((float(c[0]) + 1.0) * 32.0, (float(c[1]) + 0.6) * 32.0)
		w.set_meta("home", w.position)
		w.z_index = 6
		add_child(w)
		_wisps.append(w)
		var wcl := _cave_light()
		if wcl != null:   # wisps glow through the dark, cold and blue
			wcl._lights.append({"at": [w.position.x, w.position.y], "radius": 54, "strength": 0.55, "color": "6aa8ff", "kind": "wisp"})
	var cl := _cave_light()
	if cl != null:
		_full_radius = float(cl._player_light.get("radius", 130))
	_apply_light()


func _cave_light() -> CaveLight:
	return ow.get_node_or_null("CaveLight") as CaveLight if ow != null else null


func _show_lit(l: Dictionary) -> void:
	var id := str(l.get("id", ""))
	if _lit.has(id) or _lit_tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = _lit_tex
	sp.centered = false
	sp.position = Vector2(float(l["x"]) * 32.0 + 16.0 - _lit_tex.get_width() / 2.0, (float(l["y"]) + 1.0) * 32.0 - _lit_tex.get_height())
	add_child(sp)
	_lit[id] = sp
	var cl := _cave_light()
	if cl != null:
		cl._lights.append({"at": [float(l["x"]) * 32.0 + 22.0, float(l["y"]) * 32.0 + 6.0], "radius": 90, "strength": 0.8,
			"color": "ffcf8a", "kind": "lamp"})


func is_lamp(cell: Vector2i) -> bool:
	return lamps.has(cell)


## How far your lamp reaches right now (pixels).
func radius() -> float:
	return lerpf(MIN_RADIUS, _full_radius, clampf(float(oil) / float(max_oil), 0.0, 1.0))


func _apply_light() -> void:
	var cl := _cave_light()
	if cl != null:
		cl._player_light["radius"] = radius()


## One step taken. Returns true when the oil has just run out (the caller sends you back).
func step() -> bool:
	if Story.has(story, LanternScenes.FLAG_GLOW):
		return false   # GLOW: the Soul Stone's own light, your lamp never runs down
	oil = maxi(0, oil - 1)
	_apply_light()
	return oil == 0


## Low-oil warning, said once per fill.
func warning() -> String:
	if oil <= LOW and oil > 0 and not _warned:
		_warned = true
		return "Your lamp is burning low. Find a lantern, or you'll be walking in the dark."
	return ""


func refill() -> void:
	oil = max_oil
	_warned = false
	_apply_light()


## Facing a lantern: light it (for good) or top your lamp up from it. Returns the lines to say.
func use(cell: Vector2i) -> Array:
	var l: Dictionary = lamps.get(cell, {})
	if l.is_empty():
		return []
	var id := str(l.get("id", ""))
	var stand: Array = l.get("stand", [cell.x, cell.y + 1])
	last = Vector2i(int(stand[0]), int(stand[1]))
	refill()
	if Story.has(story, lit_flag(id)):
		return ["You top up your lamp from the lantern. Full again."]
	Story.set_flag(story, lit_flag(id))
	_show_lit(l)
	return ["You light the old lantern from your lamp. It catches, warm and steady.", "(Your lamp is full again. If it runs dry, you'll find your way back here.)"]


func _process(delta: float) -> void:
	_t += delta
	var quick := bool((ow.get("main").get("settings") as Dictionary).get("reduced_motion", false)) if ow != null else true
	for w in _wisps:
		if w.hframes > 1:
			w.frame = int(_t * 8.0 + w.position.x) % w.hframes
		if not quick:
			var home: Vector2 = w.get_meta("home")
			w.position = home + Vector2(sin(_t * 0.8 + home.x) * 10.0, cos(_t * 1.2 + home.y) * 4.0)
