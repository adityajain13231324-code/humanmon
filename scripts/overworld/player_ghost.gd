class_name PlayerGhost
extends Node2D
## Keeps you visible behind tall things. The roofs, treetops and towers drawn over people (the map's above layer and
## its foreground regions) can hide the player completely: behind the Clockspire clock tower you vanished. While the
## things drawn over you hide most of your body, a see-through copy of you is drawn on top of them, so you always see
## where you are. How much of you a spot hides is worked out the first time you stand there.

const T := 32
const SHOW_FROM := 0.45        # share of your body hidden before the see-through copy shows
const ALPHA := 0.55

var player: Actor
var _cover: Image              # the above layer at half size, its alpha is what covers you
var _regions: Array[Rect2] = []
var _cache: Dictionary = {}    # Vector2i -> share of the body hidden there
var _ghost: Sprite2D


## Adds the copy on top of everything in `world` (call it after the above layer and the foreground regions).
static func mount(world: Node2D, map: TownMap, above: Texture2D, who: Actor) -> PlayerGhost:
	var g := PlayerGhost.new()
	g.player = who
	if above != null:
		var im := above.get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			im.resize(maxi(1, im.get_width() / 2), maxi(1, im.get_height() / 2), Image.INTERPOLATE_NEAREST)
			g._cover = im
	for r: Array in map.foreground_regions:
		g._regions.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	g._ghost = Sprite2D.new()
	g._ghost.visible = false
	g.add_child(g._ghost)
	world.add_child(g)
	return g


## The share (0 to 1) of a person standing with their feet at `feet` that the pictures over people hide.
func hidden_at(feet: Vector2) -> float:
	var c := Vector2i(floori(feet.x / T), floori(feet.y / T))
	if _cache.has(c):
		return _cache[c]
	var body := Rect2(c.x * T + 8, c.y * T + 30 - 42, 16, 42)   # the walking sprite's body above its feet
	var hidden := 0
	var total := 0
	for y in range(int(body.position.y), int(body.end.y), 2):
		for x in range(int(body.position.x), int(body.end.x), 2):
			total += 1
			var p := Vector2(x, y)
			var over := false
			for r in _regions:
				if r.has_point(p):
					over = true
					break
			if not over and _cover != null and x >= 0 and y >= 0 and x / 2 < _cover.get_width() and y / 2 < _cover.get_height():
				over = _cover.get_pixel(x / 2, y / 2).a > 0.5
			if over:
				hidden += 1
	var share := float(hidden) / float(maxi(1, total))
	_cache[c] = share
	return share


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.sprite == null:
		return
	var show := player.visible and hidden_at(player.position) >= SHOW_FROM
	if show:
		var s := player.sprite
		_ghost.texture = s.texture
		_ghost.hframes = s.hframes
		_ghost.vframes = s.vframes
		_ghost.frame = s.frame
		_ghost.flip_h = s.flip_h
		_ghost.offset = s.offset
		_ghost.scale = s.scale
		_ghost.position = player.position + s.position
		_ghost.modulate = Color(1, 1, 1, ALPHA)
	_ghost.visible = show
