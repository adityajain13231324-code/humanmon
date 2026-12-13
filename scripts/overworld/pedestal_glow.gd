extends Node2D
## The six pedestals on Route 1 (sign "route1_pedestals"): the gem of every awakened Stone glows and pulses.
## Stones start dim; a Warden's defeat wakes one (Story.awaken_stone). docs/CHAPTER1_SIX_STONES.md

## Gem centres on the Route 1 ground picture, in map pixels.
const GEMS := {
	"mind": Vector2(256, 118), "soul": Vector2(176, 151), "reality": Vector2(336, 150),
	"time": Vector2(176, 215), "power": Vector2(336, 215), "space": Vector2(256, 246),
}

## The middle of the stone dais (tools/make_route1_art.py SHRINE) and its size, for the glowing channels.
const DAIS := Vector2(256, 204)
const DAIS_R := Vector2(150, 86)

var awake: Array = []
var _t := 0.0


static func mount(world: Node2D, actors: Node2D, story: Dictionary) -> Node2D:
	var layer: Node2D = load("res://scripts/overworld/pedestal_glow.gd").new()
	layer.name = "PedestalGlow"
	layer.awake = Story.awake_stones(story)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	layer.material = mat
	world.add_child(layer)
	world.move_child(layer, actors.get_index())
	return layer


func _process(delta: float) -> void:
	if awake.is_empty():
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	for stone in awake:
		if not GEMS.has(stone):
			continue
		var c := Stones.color(str(stone))
		var p: Vector2 = GEMS[stone]
		var pulse := 0.5 + 0.5 * sin(_t * 2.4 + float(GEMS.keys().find(stone)))
		# the engraved channel from the medallion to this pedestal lights up in the Stone's colour
		var foot := p + Vector2(0, 36)
		var dir := (foot - DAIS).normalized()
		var from := DAIS + dir * 0.31 * Vector2(dir.x * DAIS_R.x, dir.y * DAIS_R.y).length()
		draw_line(from, foot - dir * 10.0, Color(c, 0.22 + 0.22 * pulse), 3.0)
		draw_line(from, foot - dir * 10.0, Color(1, 1, 1, 0.10 + 0.12 * pulse), 1.0)
		for i in 6:
			var r := 5.0 + i * 5.0 + pulse * 3.0
			draw_circle(p, r, Color(c, 0.30 - i * 0.045))
		draw_circle(p, 4.0, Color(1, 1, 1, 0.5 + 0.35 * pulse))
		# a shaft of light rising from the gem
		draw_rect(Rect2(p.x - 2, p.y - 46, 4, 40), Color(c, 0.18 + 0.16 * pulse))
		draw_rect(Rect2(p.x - 1, p.y - 60, 2, 54), Color(1, 1, 1, 0.10 + 0.10 * pulse))
