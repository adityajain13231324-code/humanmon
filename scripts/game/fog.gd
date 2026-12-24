class_name Fog
## Fog of war for the map screens (docs/CHAPTER4.md, "The world map"). Each map is cut into 4 x 4 tile chunks; a chunk is
## uncovered once you have walked within RADIUS tiles of it. The save keeps one small bit string per map in
## story["fog"][map_id] (base64), or "*" for a map that is fully uncovered (old saves, and rooms).

const CHUNK := 4
const RADIUS := 5
const ALL := "*"

## Decoded bits, kept while the game runs: map_id -> {"b64": the saved text, "bits": PackedByteArray}.
static var _cache: Dictionary = {}


## Old saves (from before fog) get every map they already visited fully uncovered, once.
static func migrate(story: Dictionary) -> void:
	if typeof(story.get("fog")) == TYPE_DICTIONARY:
		return
	var fog := {}
	for id in story.get("visited", []):
		fog[str(id)] = ALL
	story["fog"] = fog


static func chunks_w(width: int) -> int:
	return maxi(1, ceili(float(width) / CHUNK))


static func chunks_h(height: int) -> int:
	return maxi(1, ceili(float(height) / CHUNK))


static func _bits(story: Dictionary, map_id: String, width: int, height: int) -> PackedByteArray:
	var fog: Dictionary = story.get_or_add("fog", {})
	var saved := str(fog.get(map_id, ""))
	var size := ceili(chunks_w(width) * chunks_h(height) / 8.0)
	var hit: Dictionary = _cache.get(map_id, {})
	if not hit.is_empty() and str(hit["b64"]) == saved and (hit["bits"] as PackedByteArray).size() == size:
		return hit["bits"]
	var bits := PackedByteArray()
	if saved != "" and saved != ALL:
		bits = Marshalls.base64_to_raw(saved)
	if bits.size() != size:
		bits = PackedByteArray()   # nothing saved yet, or the map changed size: it starts covered
		bits.resize(size)
		bits.fill(0)
	_cache[map_id] = {"b64": saved, "bits": bits}
	return bits


## Is the whole map uncovered (old saves and rooms)?
static func all_seen(story: Dictionary, map_id: String) -> bool:
	var fog: Variant = story.get("fog")
	return typeof(fog) == TYPE_DICTIONARY and str((fog as Dictionary).get(map_id, "")) == ALL


## Is chunk (cx, cy) of this map uncovered?
static func seen(story: Dictionary, map_id: String, width: int, height: int, cx: int, cy: int) -> bool:
	if all_seen(story, map_id):
		return true
	var cw := chunks_w(width)
	if cx < 0 or cy < 0 or cx >= cw or cy >= chunks_h(height):
		return false
	var i := cy * cw + cx
	return (_bits(story, map_id, width, height)[i >> 3] >> (i & 7)) & 1 == 1


## Is the tile at `cell` in an uncovered chunk?
static func seen_cell(story: Dictionary, map_id: String, width: int, height: int, cell: Vector2i) -> bool:
	return seen(story, map_id, width, height, floori(float(cell.x) / CHUNK), floori(float(cell.y) / CHUNK))


## Uncovers every chunk within RADIUS tiles of `cell`. Returns true when something new was uncovered.
static func reveal(story: Dictionary, map_id: String, width: int, height: int, cell: Vector2i) -> bool:
	if map_id == "" or all_seen(story, map_id):
		return false
	var bits := _bits(story, map_id, width, height)
	var cw := chunks_w(width)
	var ch := chunks_h(height)
	var changed := false
	for cy in range(maxi(0, floori(float(cell.y - RADIUS) / CHUNK)), mini(ch - 1, floori(float(cell.y + RADIUS) / CHUNK)) + 1):
		for cx in range(maxi(0, floori(float(cell.x - RADIUS) / CHUNK)), mini(cw - 1, floori(float(cell.x + RADIUS) / CHUNK)) + 1):
			# the nearest point of the chunk to the cell, so a chunk is uncovered when any of it is in range
			var nx := clampi(cell.x, cx * CHUNK, cx * CHUNK + CHUNK - 1)
			var ny := clampi(cell.y, cy * CHUNK, cy * CHUNK + CHUNK - 1)
			if Vector2(nx - cell.x, ny - cell.y).length() > RADIUS + 0.5:
				continue
			var i := cy * cw + cx
			if (bits[i >> 3] >> (i & 7)) & 1 == 0:
				bits[i >> 3] = bits[i >> 3] | (1 << (i & 7))
				changed = true
	if changed:
		var b64 := Marshalls.raw_to_base64(bits)
		(story["fog"] as Dictionary)[map_id] = b64
		_cache[map_id] = {"b64": b64, "bits": bits}
	return changed


## Uncovers a whole map (rooms, and maps you arrive on by a cutscene that shows all of it).
static func reveal_all(story: Dictionary, map_id: String) -> void:
	(story.get_or_add("fog", {}) as Dictionary)[map_id] = ALL
	_cache.erase(map_id)


## How much of the map is uncovered, 0 to 1.
static func explored(story: Dictionary, map_id: String, width: int, height: int) -> float:
	if all_seen(story, map_id):
		return 1.0
	var bits := _bits(story, map_id, width, height)
	var n := chunks_w(width) * chunks_h(height)
	var on := 0
	for i in n:
		if (bits[i >> 3] >> (i & 7)) & 1 == 1:
			on += 1
	return float(on) / n
