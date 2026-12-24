class_name Minimap
extends Control
## The minimap in the top-right corner while walking outdoors (Chapter 4 plan, "The full world map"): the map around
## you from its own ground picture, centred on you and moving as you walk, with fog over the parts you haven't
## explored, exits, friends online and your marker. N or OPTIONS > DISPLAY > Minimap turns it on and off.
## Hidden indoors, in talk, menus, cutscenes and battles.

const BOX := Rect2(538, 70, 96, 72)
const ZOOM := 0.125                     # 32 px tiles drawn 4 px wide: 24 x 18 tiles in the box
const GLASS := Color(0.07, 0.08, 0.13)
const FOG := Color(0.10, 0.11, 0.17, 0.93)
const GOLD := Color("e6c070")
const EXIT := Color("ffd76a")
const DOOR := Color(1, 1, 1, 0.75)
const FRIEND_COLOURS := [Color("6ab8ff"), Color("ff7a6e"), Color("7ee08a"), Color("ffd05a")]

var main: Node
var ow: Node
var story: Dictionary
var _alpha := 0.0
var _t := 0.0
var _ground: Texture2D
var _above: Texture2D
var _for_map := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## N: turn the minimap on or off (saved like any other option).
static func toggle(m: Node) -> void:
	var st: Dictionary = m.get("settings")
	st["minimap"] = not bool(st.get("minimap", true))
	m.call("sfx", "menu_select")
	if m.has_method("toast"):
		m.call("toast", "Minimap on" if bool(st["minimap"]) else "Minimap off (N turns it back on)")
	m.call("save_now")


## Should the minimap show right now?
func wanted() -> bool:
	var st: Dictionary = main.get("settings")
	var map: TownMap = ow.get("map")
	var dlg: Variant = ow.get("dialog")
	return bool(st.get("minimap", true)) and map != null and not map.indoor and ow.get("player") != null \
		and Story.has(story, "has_starter") and not bool(ow.get("busy")) and not (dlg != null and bool(dlg.get("active")))


func _process(delta: float) -> void:
	_t += delta
	var target := 1.0 if wanted() else 0.0
	var reduced := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	var was := _alpha
	_alpha = target if reduced else move_toward(_alpha, target, delta * 5.0)
	if _alpha > 0.01 or was > 0.01:
		queue_redraw()


func _textures(map: TownMap) -> void:
	if _for_map == map.id:
		return
	_for_map = map.id
	_ground = load(map.ground_path) as Texture2D if map.ground_path != "" and ResourceLoader.exists(map.ground_path) else null
	_above = load(map.above_path) as Texture2D if map.above_path != "" and ResourceLoader.exists(map.above_path) else null


## Where the player stands in map pixels (smooth while walking).
func center_px() -> Vector2:
	var p := ow.get("player") as Actor
	return p.position + Vector2(0, -14) if p != null else Vector2.ZERO


func _draw() -> void:
	if _alpha <= 0.01:
		return
	var map: TownMap = ow.get("map")
	if map == null:
		return
	_textures(map)
	var a := _alpha
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(GLASS, 0.82 * a)
	glass.set_corner_radius_all(5)
	glass.border_color = Color(GOLD, 0.55 * a)
	glass.set_border_width_all(1)
	draw_style_box(glass, BOX.grow(2))
	var view := Rect2(center_px() - BOX.size / ZOOM / 2.0, BOX.size / ZOOM)   # the map pixels the box shows
	var to_box := func(px: Vector2) -> Vector2: return BOX.position + (px - view.position) * ZOOM
	for tex in [_ground, _above]:
		if tex == null:
			continue
		var src := view.intersection(Rect2(Vector2.ZERO, tex.get_size()))
		if src.size.x > 0 and src.size.y > 0:
			draw_texture_rect_region(tex, Rect2(to_box.call(src.position), src.size * ZOOM), src, Color(1, 1, 1, a))
	# fog over the chunks you haven't walked near yet
	var chunk_px := float(Fog.CHUNK * map.tile)
	if not Fog.all_seen(story, map.id):
		for cy in range(maxi(0, floori(view.position.y / chunk_px)), mini(Fog.chunks_h(map.height), ceili(view.end.y / chunk_px))):
			for cx in range(maxi(0, floori(view.position.x / chunk_px)), mini(Fog.chunks_w(map.width), ceili(view.end.x / chunk_px))):
				if not Fog.seen(story, map.id, map.width, map.height, cx, cy):
					var r := Rect2(Vector2(cx, cy) * chunk_px, Vector2.ONE * chunk_px).intersection(view)
					if r.size.x > 0 and r.size.y > 0:
						draw_rect(Rect2(to_box.call(r.position), r.size * ZOOM), Color(FOG, FOG.a * a))
	# exits off the map (gold) and doors into rooms (small white dots), where you have explored
	for w: Dictionary in map.warps:
		var c := Vector2i(int(w.get("x", -1)), int(w.get("y", -1)))
		var px := Vector2(c) * map.tile + Vector2.ONE * map.tile * 0.5
		if not view.has_point(px) or not Fog.seen_cell(story, map.id, map.width, map.height, c):
			continue
		var at: Vector2 = to_box.call(px)
		if WorldMarks.is_exit(w):
			WorldMarks.chevron(self, at, WorldMarks.exit_dir(map, c), 3.0, Color(EXIT, a))
		else:
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), Color(DOOR, DOOR.a * a))
	# friends in your online room on this map
	var i := 0
	for f: Dictionary in WorldMarks.friends_on(map.id):
		var px := Vector2(f["cell"]) * map.tile + Vector2.ONE * map.tile * 0.5
		if view.has_point(px):
			var at: Vector2 = to_box.call(px)
			draw_circle(at, 2.6, Color(0, 0, 0, 0.8 * a))
			draw_circle(at, 2.0, Color(FRIEND_COLOURS[i % FRIEND_COLOURS.size()], a))
		i += 1
	# you, in the middle
	var p := ow.get("player") as Actor
	WorldMarks.you(self, BOX.get_center(), p.facing if p != null else "down", 0.0 if bool((main.get("settings") as Dictionary).get("reduced_motion", false)) else _t, a, 0.8)
	draw_rect(BOX.grow(2), Color(GOLD, 0.55 * a), false, 1.0)
