class_name ContentDB
extends RefCounted
## Loads and validates all JSON content. Never substitutes missing data:
## every problem is collected into `errors` and lookups of unknown IDs fail loudly.

const DEFAULT_FILES := [
	"res://data/moves/moves.json",
	"res://data/characters/humanmons.json",
	"res://data/characters/enemies.json",
	"res://data/encounters/encounters.json",
]
const FIXTURE_FILES := [
	"res://data/fixtures/test_content.json",
]
## Order matters for the arena's party picker.
const PROTOTYPE_SIX := ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash"]

var moves: Dictionary = {}        # id -> MoveDef
var characters: Dictionary = {}   # id -> CharacterDef
var encounters: Dictionary = {}   # id -> EncounterDef
var encounter_order: Array[String] = []
var errors: Array[String] = []


static func load_default(include_fixtures: bool = false) -> ContentDB:
	var db := ContentDB.new()
	var files: Array = DEFAULT_FILES.duplicate()
	if include_fixtures:
		files.append_array(FIXTURE_FILES)
	db.load_files(files)
	return db


func is_valid() -> bool:
	return errors.is_empty()


## Loads files, then optional inline blobs (used by tests), then validates once.
func load_files(paths: Array, extra_blobs: Array = []) -> void:
	for p in paths:
		_load_file(str(p))
	for i in extra_blobs.size():
		_ingest(extra_blobs[i], "inline[%d]" % i)
	_cross_validate()


func _load_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		errors.append("Content file not found: %s" % path)
		return
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		errors.append("%s: JSON parse error on line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: top level must be an object" % path)
		return
	_ingest(json.data, path)


func _ingest(blob: Dictionary, source: String) -> void:
	for d in blob.get("moves", []):
		var m := MoveDef.from_dict(d, errors, source)
		if m == null:
			continue
		if moves.has(m.id):
			errors.append("%s: duplicate move id '%s'" % [source, m.id])
			continue
		moves[m.id] = m
	for d in blob.get("characters", []):
		var c := CharacterDef.from_dict(d, errors, source)
		if c == null:
			continue
		if characters.has(c.id):
			errors.append("%s: duplicate character id '%s'" % [source, c.id])
			continue
		characters[c.id] = c
	for d in blob.get("encounters", []):
		var e := EncounterDef.from_dict(d, errors, source)
		if e == null:
			continue
		if encounters.has(e.id):
			errors.append("%s: duplicate encounter id '%s'" % [source, e.id])
			continue
		encounters[e.id] = e
		encounter_order.append(e.id)


func _cross_validate() -> void:
	if not moves.has("strike"):
		errors.append("Required move 'strike' is missing from content")
	else:
		var s: MoveDef = moves["strike"]
		if s.affinity != Stones.NEUTRAL or s.power != 15 or s.cost != 0:
			errors.append("Move 'strike' must be Neutral, power 15, cost 0")
	for cid in characters:
		var c: CharacterDef = characters[cid]
		var off_affinity := 0
		for mid in c.move_ids:
			if not moves.has(mid):
				errors.append("Character '%s' references missing move '%s'" % [cid, mid])
				continue
			var m: MoveDef = moves[mid]
			if m.is_damaging() and m.affinity != c.affinity and m.affinity != Stones.NEUTRAL:
				off_affinity += 1
			if c.kind == "humanmon" and (m.cooldown > 0 or m.charged):
				errors.append("Humanmon '%s' move '%s' uses boss-only cooldown/charge fields" % [cid, mid])
		if c.kind == "humanmon" and off_affinity > 1:
			errors.append("Humanmon '%s' has %d off-affinity damaging moves (max 1)" % [cid, off_affinity])
	for eid in encounters:
		var e: EncounterDef = encounters[eid]
		for cid in e.enemy_ids:
			if not characters.has(cid):
				errors.append("Encounter '%s' references missing character '%s'" % [eid, cid])
			elif (characters[cid] as CharacterDef).kind == "humanmon":
				errors.append("Encounter '%s' uses Humanmon '%s' as an enemy (not supported yet)" % [eid, cid])


func get_move(id: String) -> MoveDef:
	if not moves.has(id):
		push_error("ContentDB: unknown move id '%s'" % id)
		return null
	return moves[id]


func get_character(id: String) -> CharacterDef:
	if not characters.has(id):
		push_error("ContentDB: unknown character id '%s'" % id)
		return null
	return characters[id]


func get_encounter(id: String) -> EncounterDef:
	if not encounters.has(id):
		push_error("ContentDB: unknown encounter id '%s'" % id)
		return null
	return encounters[id]
