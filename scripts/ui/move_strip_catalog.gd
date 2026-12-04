extends RefCounted
## Metadata for the selected HUMANMON move strips. Filenames are generated from
## game ids, not display names. Unknown fighters/moves intentionally use Row 1.

const DIR := "res://assets/battle/move_strips/"
const FRAME := Vector2i(384, 128)
const COLUMNS := 8
const CONTACT_SEC := 0.3
const MOVES := {
	"iron_man": {
		"punch": Vector2i(14, 7),
		"laser": Vector2i(16, 7),
		"mega_beam": Vector2i(28, 9),
		"missiles": Vector2i(20, 10),
	},
	"batman": {
		"punch": Vector2i(14, 6),
		"batarang": Vector2i(16, 9),
		"dark_knight": Vector2i(24, 12),
		"grapple_kick": Vector2i(18, 9),
	},
}


static func find(character_id: String, move_id: String, transformed: bool) -> Dictionary:
	if not MOVES.has(character_id):
		return {}
	var moves: Dictionary = MOVES[character_id]
	if not moves.has(move_id):
		return {}
	var frames: Vector2i = moves[move_id]
	var form := "transformed" if transformed else "classic"
	var path := DIR + "%s_%s_%s.png" % [character_id, form, move_id]
	if not ResourceLoader.exists(path, "Texture2D"):
		return {}
	var tex := ResourceLoader.load(path, "Texture2D") as Texture2D
	var rows := ceili(float(frames.x) / float(COLUMNS))
	if tex == null or Vector2i(tex.get_size()) != Vector2i(FRAME.x * COLUMNS, FRAME.y * rows):
		return {}
	return {"texture": tex, "count": frames.x, "contact": frames.y}
