class_name BuildingDepth
extends Node2D
## Gives a town's buildings depth without redrawing the art: the sun (top-left) casts a soft shadow onto the
## ground to the right of and below each building, the roof's overhang shades the top of the wall, the right
## end of the wall turns away from the light, and the foot of the wall gets a little contact shadow.
## Drawn over the ground picture and under people. Shadows fade at night (no sun).
## Building boxes come from the map's "buildings" list (tiles). In Hopewell the wall is the bottom 2 tiles;
## in Kogane the bottom half of the building (the two-storey machiya fronts).
## Maps with "baked_depth" (Hopewell and Kogane, rebuilt with Gemini buildings) skip it: the pictures are
## already shaded and their shadows are baked into the ground by the town makers.

const T := 32
const SUN := Color(0.06, 0.1, 0.12)    # shadow colour: a cool dark green-blue, never black
const REACH := 15.0                    # how far the cast shadow reaches past the right wall, in pixels
const DROP := 7.0                      # how far it reaches below the front

var boxes: Array[Rect2] = []           # in pixels
var wall_tops: Array[float] = []       # y where each building's wall starts (under the roof)
var atmo: Node                         # Atmosphere, for its `night` value (0 day .. 1 night)


static func mount(world: Node2D, town: TownMap, p_atmo: Node = null) -> BuildingDepth:
	if town.indoor or town.buildings.is_empty() or town.baked_depth:   # Gemini towns bring their own shading
		return null
	var d := BuildingDepth.new()
	d.atmo = p_atmo
	for b in town.buildings:
		var r := Rect2(float(b["x"]) * T, float(b["y"]) * T, float(b["w"]) * T, float(b["h"]) * T)
		d.boxes.append(r)
		var wall_h := 2.0 * T if town.id == Story.TOWN else floorf(r.size.y / 2.0)
		d.wall_tops.append(r.end.y - wall_h)
	world.add_child(d)
	return d


func _process(_delta: float) -> void:
	var night := float(atmo.get("night")) if atmo != null else 0.0
	modulate.a = lerpf(1.0, 0.3, clampf(night, 0.0, 1.0))


var _batch: ShapeBatch


func _draw() -> void:
	_batch = ShapeBatch.new()   # every building's shading in one draw call (was 5 calls per building)
	for i in boxes.size():
		var r: Rect2 = boxes[i]
		var l := r.position.x + 4.0     # the walls sit a few pixels inside the footprint
		var rr := r.end.x - 4.0
		var top := r.position.y
		var bot := r.end.y
		var wall := wall_tops[i]
		# 1. cast shadow on the ground: a strip down the right side, slanting away from the sun, and a thin
		#    band along the front that joins it
		_quad(Vector2(rr, top + 10), Vector2(rr + REACH, top + 10 + REACH),
				Vector2(rr + REACH, bot + DROP), Vector2(rr, bot),
				_c(0.40), _c(0.04), _c(0.04), _c(0.40))
		_quad(Vector2(l + DROP, bot), Vector2(rr, bot), Vector2(rr + REACH, bot + DROP), Vector2(l + DROP + 4, bot + DROP),
				_c(0.32), _c(0.32), _c(0.04), _c(0.04))
		# 2. the roof overhang shades the top of the wall
		_quad(Vector2(l, wall), Vector2(rr, wall), Vector2(rr, wall + 9), Vector2(l, wall + 9),
				_c(0.34), _c(0.34), _c(0.0), _c(0.0))
		# 3. the right end of the wall turns away from the light
		_quad(Vector2(rr - 14, wall), Vector2(rr, wall), Vector2(rr, bot - 1), Vector2(rr - 14, bot - 1),
				_c(0.0), _c(0.22), _c(0.22), _c(0.0))
		# 4. contact shadow where the wall meets the ground
		_quad(Vector2(l, bot - 7), Vector2(rr, bot - 7), Vector2(rr, bot), Vector2(l, bot),
				_c(0.0), _c(0.0), _c(0.18), _c(0.18))
	_batch.flush(self)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_batch.polygon(PackedVector2Array([a, b, c, d]), PackedColorArray([ca, cb, cc, cd]))


func _c(alpha: float) -> Color:
	return Color(SUN, alpha)
