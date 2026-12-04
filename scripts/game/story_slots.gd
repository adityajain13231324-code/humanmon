class_name StorySlots
extends RefCounted
## Story-only snapshots. AUTO remains in the shared, legacy profile; browsing never writes.

const MANUAL_COUNT := 5
const AUTO := 0
const PREVIOUS := MANUAL_COUNT + 1


static func inspect_slot(base_path: String, id: int, content: ContentDB) -> Dictionary:
	var path := _slot_path(base_path, id)
	if path.is_empty():
		return _entry("damaged")
	var auto := id == AUTO
	var current := _inspect_file(path, auto, content)
	# An Arena/settings-only profile is a legitimate empty autosave. Do not surface
	# an older Story from its backup after a deliberate reset or a new profile.
	if current["status"] == "ready" or (auto and current["status"] == "empty"):
		return current
	var backup := _inspect_file(path + ".bak", auto, content)
	if backup["status"] == "ready":
		backup["status"] = "recovered"
		return backup
	if current["status"] == "missing" and backup["status"] in ["missing", "empty"]:
		return _entry("empty")
	return _entry("damaged")


## Returns an empty string on success. Only the Story is captured, never Arena/settings.
static func write_slot(base_path: String, id: int, story: Dictionary, content: ContentDB) -> String:
	var path := _slot_path(base_path, id)
	if id == AUTO or path.is_empty():
		return "Choose a manual Story save slot or Previous Story."
	var cleaned := _clean_playable(story, content)
	if cleaned.is_empty():
		return "There is no playable Story to save."
	var payload := {"story": cleaned, "saved_at": int(Time.get_unix_time_from_system())}
	return SaveGame.save_file(path, payload, func(data: Dictionary) -> bool:
		return not _clean_playable(data.get("story"), content).is_empty())


## Allows the combined Arena/settings profile without a story, but protects any
## last known usable autosave if a valid-looking JSON payload lost its story.
static func valid_profile_payload(data: Dictionary, content: ContentDB) -> bool:
	if data.has("story"):
		return not _clean_playable(data["story"], content).is_empty()
	for key in ["humanmons", "flags", "settings"]:
		if typeof(data.get(key)) == TYPE_DICTIONARY:
			return true
	return false


static func _slot_path(base_path: String, id: int) -> String:
	if base_path.is_empty():
		return ""
	if id == AUTO:
		return base_path
	if id == PREVIOUS:
		return base_path + ".story-previous.json"
	if id >= 1 and id <= MANUAL_COUNT:
		return base_path + ".story-slot-%d.json" % id
	return ""


static func _inspect_file(path: String, auto: bool, content: ContentDB) -> Dictionary:
	var read := SaveGame._read_json(path)
	if not read["exists"]:
		return _entry("missing")
	if not read["valid"]:
		return _entry("damaged")
	var data: Dictionary = read["data"]
	if auto and not data.has("story"):
		# Treat a legacy Arena/settings-only profile as empty, but not an unrelated
		# or truncated JSON object (which may have a usable Story backup).
		for key in ["humanmons", "flags", "settings"]:
			if typeof(data.get(key)) == TYPE_DICTIONARY:
				return _entry("empty")
		return _entry("damaged")
	var story := _clean_playable(data.get("story"), content)
	if story.is_empty():
		return _entry("damaged")
	var saved_at: Variant = data.get("saved_at")
	if typeof(saved_at) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(saved_at)) or float(saved_at) < 1.0 or float(saved_at) > 253402300799.0:
		saved_at = FileAccess.get_modified_time(path)
	return _entry("ready", story, int(saved_at))


static func _entry(status: String, story: Dictionary = {}, saved_at := 0) -> Dictionary:
	return {"status": status, "story": story, "saved_at": saved_at}


static func _clean_playable(raw: Variant, content: ContentDB) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var story: Dictionary = raw
	# Story.clean also accepts {} and silently places it at a fresh spawn. Require
	# enough core data to distinguish a real snapshot from unrelated/corrupt JSON.
	var version: Variant = story.get("version", 1)
	var name_value: Variant = story.get("name")
	var map_id: Variant = story.get("map")
	var pos: Variant = story.get("pos")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or version != 1:
		return {}
	if typeof(name_value) != TYPE_STRING or name_value.strip_edges().is_empty():
		return {}
	if typeof(map_id) != TYPE_STRING or not Story.MAPS.has(map_id):
		return {}
	if typeof(pos) != TYPE_ARRAY or pos.size() != 2:
		return {}
	for coord in pos:
		if typeof(coord) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coord)) or float(coord) < 0.0 or float(coord) > 999.0 or float(coord) != floor(float(coord)):
			return {}
	var cleaned := Story.clean(story, content)
	var flags: Variant = story.get("flags")
	var party: Variant = story.get("party")
	if cleaned["party"].is_empty():
		if typeof(flags) == TYPE_DICTIONARY and typeof(flags.get("has_starter")) == TYPE_BOOL and flags["has_starter"]:
			return {}
		if typeof(party) == TYPE_ARRAY and not party.is_empty():
			return {}
	return cleaned
