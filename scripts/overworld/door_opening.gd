class_name DoorOpening
extends Node2D
## A town door opening onto a dark room, drawn over the building picture: the door swings, the double doors part,
## the sliding doors slide aside, or an open shop front goes dark. The player then steps into the darkness and the
## screen fades (see OverworldScreen._warp). Leaving a building plays it backwards: the player steps out of the dark
## doorway and the door closes behind them.
## Where each opening is comes from data/maps/door_frames.json (measured from the town pictures).

## How each kind of door sounds (pitch of the door / door_close sounds): heavy double doors lower, paper slides and
## cloth curtains lighter.
const SOUND_PITCH := {"swing": 1.0, "double": 0.86, "slide": 1.3, "curtain": 1.55, "counter": 1.7}
## An open shop counter (the Kogane tea stall) has no door: its lamp warms up and you step up into the light.
const WARM := Color(1.0, 0.76, 0.42)
const FRAMES_PATH := "res://data/maps/door_frames.json"
const VOID := Color(0.02, 0.02, 0.035)
const OPEN_TIME := 0.16
const WALK_SPEED := 150.0     # pixels a second walking into or out of the doorway
const STEP_IN := 6.0           # how far past the threshold the player goes before vanishing (pixels)

var rect := Rect2()
var style := "swing"
var textures: Array[Texture2D] = []   # the town pictures the door is painted in (ground, then the above layer)
var k := 0.0:                         # 0 shut ... 1 fully open
	set(v):
		k = v
		queue_redraw()

static var _frames: Dictionary = {}


static func frames() -> Dictionary:
	if _frames.is_empty() and FileAccess.file_exists(FRAMES_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FRAMES_PATH))
		if d is Dictionary:
			_frames = d
	return _frames


## The opening for the door warp at `cell` on map `map_id`, or {} when that door has no animation.
static func frame_at(map_id: String, cell: Vector2i) -> Dictionary:
	var m: Dictionary = frames().get(map_id, {})
	return m.get("%d,%d" % [cell.x, cell.y], {})


static func make(f: Dictionary, tex: Array[Texture2D]) -> DoorOpening:
	var d := DoorOpening.new()
	var r: Array = f.get("rect", [0, 0, 0, 0])
	d.rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	d.style = str(f.get("style", "swing"))
	d.textures = tex
	d.z_index = 2                    # over the building picture; the walking player is put above it
	return d


func _draw() -> void:
	if k <= 0.0:
		return
	if style == "curtain":
		draw_rect(rect, Color(VOID, 0.92 * k))
		return
	if style == "counter":
		# the stall's lamp warms the space behind the counter, soft at the edges
		var top := Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.62))
		for i in 4:
			draw_rect(top.grow(-3.0 * i), Color(WARM, 0.13 * k))
		return
	draw_rect(rect, VOID)
	# a faint floor line, so the doorway reads as a room and not a hole
	draw_rect(Rect2(rect.position.x, rect.end.y - 2, rect.size.x, 2), Color(0.16, 0.13, 0.12, 0.8))
	var r := rect
	match style:
		"swing":
			# the door turns inward on its left hinge: the panel narrows towards the hinge
			_panel(Rect2(r.position.x, r.position.y, r.size.x * (1.0 - 0.82 * k), r.size.y), r)
		"double":
			var half := r.size.x / 2.0
			var w := half * (1.0 - 0.82 * k)
			_panel(Rect2(r.position.x, r.position.y, w, r.size.y), Rect2(r.position, Vector2(half, r.size.y)))
			_panel(Rect2(r.end.x - w, r.position.y, w, r.size.y), Rect2(r.position.x + half, r.position.y, half, r.size.y))
		"slide":
			# each half slides sideways behind the wall: only the part still inside the doorway shows
			var half := r.size.x / 2.0
			var gone := half * k
			_panel(Rect2(r.position.x, r.position.y, half - gone, r.size.y), Rect2(r.position.x + gone, r.position.y, half - gone, r.size.y))
			_panel(Rect2(r.position.x + half + gone, r.position.y, half - gone, r.size.y), Rect2(r.position.x + half, r.position.y, half - gone, r.size.y))


## Draws the painted door (`src`, a part of the town picture) squeezed or moved into `dest`, with a soft shade on
## the turning edge.
func _panel(dest: Rect2, src: Rect2) -> void:
	if dest.size.x < 0.5:
		return
	for t in textures:
		if t != null:
			draw_texture_rect_region(t, dest, src)
	if style != "slide":
		draw_rect(Rect2(dest.end.x - 1, dest.position.y, 1, dest.size.y), Color(0, 0, 0, 0.35 * k))


## Opens the door and walks `who` up to the threshold and into the dark. Returns when they have stepped in.
func play_enter(who: Actor, host: Node) -> void:
	var tw := host.create_tween()
	tw.tween_property(self, "k", 1.0, OPEN_TIME)
	await tw.finished
	await _walk(who, host, Vector2(roundf(rect.get_center().x), rect.end.y - STEP_IN), true)


## Where a hidden hero fades to and from: the dark of a room, or the lamplight of an open counter.
func _gone() -> Color:
	return Color(WARM, 0.0) if style == "counter" else Color(0.15, 0.15, 0.2, 0.0)


## Leaving: starts open with `who` hidden in the doorway, walks them out to where they stand, then closes the door.
func play_exit(who: Actor, host: Node) -> void:
	k = 1.0
	var home := who.position
	who.position = Vector2(roundf(rect.get_center().x), rect.end.y - STEP_IN)
	who.modulate = _gone()
	await _walk(who, host, home, false)
	who.position = home
	who.z_index = 0
	var tw := host.create_tween()
	tw.tween_property(self, "k", 0.0, OPEN_TIME)
	await tw.finished


func _walk(who: Actor, host: Node, to: Vector2, into_dark: bool) -> void:
	who.z_index = 3
	var row := int(Actor.ROWS["up" if into_dark else "down"])
	var time := maxf(0.16, absf(to.y - who.position.y) / WALK_SPEED)
	var tw := host.create_tween().set_parallel(true)
	tw.tween_property(who, "position", to, time)
	# fade into the dark over the last part of the walk in (or out of it over the first part of the walk out)
	if into_dark:
		tw.tween_property(who, "modulate", _gone(), time * 0.45).set_delay(time * 0.55)
	else:
		tw.tween_property(who, "modulate", Color.WHITE, time * 0.45)
	var steps := maxi(2, int(round(time / 0.1)))
	for i in steps:
		if not is_instance_valid(who):
			return
		who.sprite.frame = row * 3 + (1 + i % 2)
		await host.get_tree().create_timer(time / steps).timeout
	if tw.is_valid() and tw.is_running():   # it may already be done: waiting for a finished tween never returns
		await tw.finished
	if is_instance_valid(who):
		who.sprite.frame = row * 3
