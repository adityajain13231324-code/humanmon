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
	"black_widow": {
		"kick": Vector2i(14, 7),
		"red_room_flurry": Vector2i(22, 7),
		"sting_shot": Vector2i(20, 8),
		"widows_bite": Vector2i(16, 7),
	},
	"captain_america": {
		"hero_charge": Vector2i(20, 9),
		"kick": Vector2i(14, 7),
		"shield_bash": Vector2i(16, 8),
		"shield_throw": Vector2i(20, 9),
	},
	"deadpool": {
		"katana_slash": Vector2i(16, 6),
		"maximum_effort": Vector2i(24, 6),
		"pistol_volley": Vector2i(18, 4),
		"slam": Vector2i(14, 6),
	},
	"edward_elric": {
		"clever_trap": Vector2i(18, 9),
		"giant_fist": Vector2i(24, 12),
		"headbutt": Vector2i(14, 6),
		"stone_spike": Vector2i(18, 8),
	},
	"flash": {
		"bolt_jab": Vector2i(16, 7),
		"quick_hit": Vector2i(14, 6),
		"speed_blur": Vector2i(18, 5),
		"super_speed": Vector2i(24, 6),
	},
	"spider_man": {
		"flip_kick": Vector2i(16, 8),
		"spider_punch": Vector2i(14, 7),
		"web_shot": Vector2i(16, 7),
		"web_storm": Vector2i(24, 9),
	},
	"thor": {
		"hammer_throw": Vector2i(20, 9),
		"lightning": Vector2i(18, 7),
		"slam": Vector2i(16, 8),
		"thunderstorm": Vector2i(26, 9),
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
