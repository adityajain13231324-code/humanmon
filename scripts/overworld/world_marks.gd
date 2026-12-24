class_name WorldMarks
## Small drawing helpers shared by the Town Map (world_map_screen.gd) and the minimap (minimap_hud.gd): your marker,
## exit arrows and friends online.

const GOLD_INK := Color("3a2410")
const GOLD := Color("ffd76a")
const RIM := Color("fff4c8")
const FACE_PATH := "res://assets/portraits/player.png"

static var _face: Texture2D
static var _face_key := ""


## A warp that leads off the map to somewhere outside (an edge or a path), not a door into a room.
static func is_exit(w: Dictionary) -> bool:
	var to := str(w.get("to", ""))
	if to == "":
		return false
	if str(w.get("kind", "")) == "door":
		return not Journal.place(to).is_empty()   # a cave mouth or gate that opens onto another place
	return true


## Which way an exit points: toward the nearest edge of the map.
static func exit_dir(map: TownMap, c: Vector2i) -> Vector2:
	var d := {Vector2.LEFT: c.x, Vector2.RIGHT: map.width - 1 - c.x, Vector2.UP: c.y, Vector2.DOWN: map.height - 1 - c.y}
	var best := Vector2.DOWN
	var least := 1 << 30
	for k: Vector2 in d:
		if int(d[k]) < least:
			least = int(d[k])
			best = k
	return best


static func chevron(ci: CanvasItem, at: Vector2, dir: Vector2, r: float, col: Color) -> void:
	var side := Vector2(-dir.y, dir.x)
	var tip := at + dir * r
	var pts := PackedVector2Array([tip, at - dir * r * 0.4 + side * r, at - dir * r * 0.4 - side * r])
	ci.draw_colored_polygon(pts, Color(GOLD_INK, col.a))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(at + (p - at) * 0.62)
	ci.draw_colored_polygon(inner, col)


## Friends in your online room standing on `map_id`: [{"name", "cell": Vector2i}].
static func friends_on(map_id: String) -> Array:
	var out: Array = []
	for f: Dictionary in friends():
		if str(f["map"]) == map_id:
			out.append(f)
	return out


## Every friend in your online room: [{"name", "map", "cell": Vector2i}]. Empty when you're not in a room.
static func friends() -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	var net: Node = tree.root.get_node_or_null("OnlineClient") if tree != null else null
	if net == null or not net.has_method("in_room") or not bool(net.call("in_room")):
		return out
	for p: Dictionary in (net.get("peers") as Dictionary).values():
		var s: Variant = p.get("state", {})
		if typeof(s) != TYPE_DICTIONARY or typeof(s.get("cell")) != TYPE_ARRAY or (s["cell"] as Array).size() != 2:
			continue
		out.append({"name": str(p.get("name", "Friend")), "map": str(s.get("map", "")), "cell": Vector2i(int(s["cell"][0]), int(s["cell"][1]))})
	return out


## Your face for the map marker: the Custom Hero's, or the usual one.
static func face() -> Texture2D:
	var key := "custom" if AvatarPainter.has_custom() else "plain"
	if _face != null and _face_key == key:
		return _face
	_face_key = key
	_face = AvatarPainter.player_portrait() if key == "custom" else null
	if _face == null and ResourceLoader.exists(FACE_PATH):
		_face = load(FACE_PATH) as Texture2D
	return _face


## Your marker: a gold ring with a small arrow for the way you face, a soft pulse, and your face inside when `size`
## is big enough (the Town Map), or a plain gold dot (the minimap).
static func you(ci: CanvasItem, c: Vector2, facing: String, t: float, a := 1.0, size := 1.0, with_face := false) -> void:
	var dir: Vector2 = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}.get(facing, Vector2.DOWN)
	var r := 6.0 * size
	if t > 0.0:
		var k := fmod(t * 0.9, 1.0)
		ci.draw_arc(c, r + 2.0 + k * 6.0 * size, 0.0, TAU, 24, Color(GOLD, (1.0 - k) * 0.6 * a), 1.5)
	chevron(ci, c + dir * (r + 2.5 * size), dir, 3.2 * size, Color(GOLD, a))
	ci.draw_circle(c, r + 1.5, Color(GOLD_INK, a))
	ci.draw_circle(c, r, Color(GOLD, a))
	var tex := face() if with_face else null
	if tex != null:
		# the face's middle, cut to a square that fits inside the ring
		var s := tex.get_size()
		var side := minf(s.x, s.y) * 0.62
		var src := Rect2(Vector2((s.x - side) / 2.0, s.y * 0.12), Vector2(side, side))
		var inner := r - 1.5
		ci.draw_texture_rect_region(tex, Rect2(c - Vector2(inner, inner), Vector2(inner, inner) * 2.0), src, Color(1, 1, 1, a))
		ci.draw_arc(c, r - 0.5, 0.0, TAU, 24, Color(RIM, a), 1.0)
	else:
		ci.draw_circle(c, r * 0.45, Color(RIM, a))
