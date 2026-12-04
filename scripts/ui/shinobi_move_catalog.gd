extends RefCounted
## Data-only adapter for the supplied 40-move Battle Move Studio.

const PATH := "res://data/animation/shinobi_studio.json"
const LAYERS := ["actor", "fx_behind", "fx_front", "fx_fg"]
static var _moves: Dictionary


static func has_move(character_id: String, move_id: String, transformed: bool) -> bool:
	if transformed:
		return false # The Studio ships only base poses.
	if _moves.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_moves = parsed.get("moves", {})
	var m: Dictionary = _moves.get(move_id, {})
	return m.get("fighter_id", "") == character_id


static func find(character_id: String, move_id: String, transformed: bool) -> Dictionary:
	if not has_move(character_id, move_id, transformed):
		return {}
	var record: Dictionary = _moves[move_id].duplicate(true)
	var frames := int(record["frame_count"])
	for name in LAYERS:
		var image: Dictionary = record["layers"][name]
		var t := ResourceLoader.load(str(image["path"]), "Texture2D") as Texture2D
		var cell := pair(image["cell"])
		var cols := int(image["columns"])
		if t == null or cols < 1 or t.get_size() != Vector2(cell.x * cols, cell.y * ceili(float(frames) / cols)):
			return {} # Do not play a partial studio move.
		image["texture"] = t
	return record


static func pair(data: Array) -> Vector2:
	return Vector2(float(data[0]), float(data[1]))


static func region(layer: Dictionary, frame: int) -> Rect2:
	var c := int(layer["columns"])
	var cell := pair(layer["cell"])
	@warning_ignore("integer_division")
	return Rect2(Vector2(frame % c, frame / c) * cell, cell)


## Game 1x/2x/3x/4x pass speeds .5/1/1.5/2. Keep the Studio's exact rounded
## timings at game 2x (native 1x) and game 4x (native 2x).
static func frame_starts(clip: Dictionary, speed: float) -> PackedFloat64Array:
	var use_double := is_equal_approx(speed, 2.0)
	var source: Array = clip["frame_durations_ms_2x"] if use_double else clip["frame_durations_ms_1x"]
	var rate := 1.0 if use_double else maxf(0.01, speed)
	var starts := PackedFloat64Array([0.0])
	for ms in source:
		starts.append(starts[-1] + float(ms) / (1000.0 * rate))
	return starts
