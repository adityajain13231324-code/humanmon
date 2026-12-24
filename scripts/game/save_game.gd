class_name SaveGame
extends RefCounted
## Reads and writes progress as JSON. A failed write never truncates the live save.

const DEFAULT_PATH := "user://humanmon_save.json"
const DEFAULT_BATTLE_SPEED := "2x"


## Missing live file: use the last known good save if there is one; otherwise start fresh.
static func load_file(path: String, content: ContentDB, validator: Callable = Callable()) -> Dictionary:
	var fresh := Progression.new_progress(content)
	var backup := path + ".bak"
	var current := _read_json(path)
	if _valid_payload(current, validator):
		return {"progress": clean(current["data"], content), "warning": ""}
	var previous := _read_json(backup)
	var usable_backup := _valid_payload(previous, validator)
	var progress := clean(previous["data"], content) if usable_backup else fresh
	var recovery := "The previous backup was loaded." if usable_backup else "A fresh game was loaded."
	if not current["exists"]:
		return {"progress": progress, "warning": "The save file was missing. " + recovery if usable_backup else ""}
	if not current["readable"]:
		return {"progress": progress, "warning": "The save could not be read and was left unchanged. " + recovery}
	var quarantine := _quarantine(path)
	if quarantine["error"] != OK:
		return {"progress": progress, "warning": "The save file was broken and could not be moved. It was left in place. " + recovery}
	return {
		"progress": progress,
		"warning": "The save file was broken and was kept as %s. %s" % [str(quarantine["path"]).get_file(), recovery],
	}


static func clean(data: Dictionary, content: ContentDB) -> Dictionary:
	var out := Progression.new_progress(content)
	var h: Dictionary = data.get("humanmons", {}) if typeof(data.get("humanmons")) == TYPE_DICTIONARY else {}
	for id in out["humanmons"]:
		if typeof(h.get(id)) == TYPE_DICTIONARY:
			var rec: Dictionary = h[id]
			out["humanmons"][id] = Story.clean_progress_entry(rec)
	if typeof(data.get("flags")) == TYPE_DICTIONARY:
		for key in data["flags"]:
			if typeof(data["flags"][key]) == TYPE_BOOL:
				out["flags"][str(key)] = data["flags"][key]
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		out["settings"] = _clean_settings(data["settings"])
	# cutscenes you've watched (any save), so a later playthrough can skip them: short text keys only
	if typeof(data.get("seen_scenes")) == TYPE_ARRAY:
		var seen: Array[String] = []
		for k in data["seen_scenes"]:
			if typeof(k) == TYPE_STRING and str(k).length() <= 40 and not seen.has(str(k)) and seen.size() < 500:
				seen.append(str(k))
		out["seen_scenes"] = seen
	var story := Story.clean(data.get("story"), content)
	if not story.is_empty():
		out["story"] = story
	return out


static func _clean_settings(data: Dictionary) -> Dictionary:
	var out := {}
	for key in ["reduced_motion", "sound", "music", "weather", "hud", "minimap", "partner", "partner_v2", "fullscreen", "low_effects"]:
		if typeof(data.get(key)) == TYPE_BOOL:
			out[key] = data[key]
	for key in ["music_vol", "sfx_vol", "ambience_vol"]:
		var level := Story.bounded_int(data.get(key), -1, 0, 100)
		if level >= 0:
			out[key] = level
	var choices := {
		"text_speed": ["slow", "normal", "fast", "instant"],
		"clock": ["game", "pc", "day"],
		"battle_theme": ["classic", "neon"],
		"battle_speed": ["1x", "2x", "3x", "4x"],
		"title_theme": ["classic", "coastal"],
		"run_style": ["toggle", "hold"],
		"graphics": ["quality", "balanced", "performance"],
		"sfx_style": ["cute", "classic"],
	}
	for key in choices:
		if typeof(data.get(key)) == TYPE_STRING and choices[key].has(data[key]):
			out[key] = data[key]
	for kind in ["keys", "pad"]:   # the player's own keys and controller buttons (KeyBindings)
		var mine := KeyBindings.clean(data.get(kind), kind)
		if not mine.is_empty():
			out[kind] = mine
	return out


## Returns "" on success; rotates only a known-good live save into the backup.
static func save_file(path: String, progress: Dictionary, validator: Callable = Callable()) -> String:
	var temp := _unique(path + ".tmp")
	var err := _stage(temp, JSON.stringify(progress, "  "))
	if err != OK:
		_remove_temp(temp)
		return _error("write the temporary save", err)
	var staged := _read_json(temp)
	if not _valid_payload(staged, validator):
		_remove_temp(temp)
		return "Couldn't verify the temporary save. Your old save was left unchanged."

	var current := _read_json(path)
	if current["exists"] and not current["readable"]:
		_remove_temp(temp)
		return "Couldn't read the previous save. It was left unchanged."
	if _valid_payload(current, validator):
		var backup := path + ".bak"
		var backup_temp := _unique(backup + ".tmp")
		err = _stage(backup_temp, current["text"])
		if err == OK:
			err = _rename(backup_temp, backup)
		if err != OK:
			_remove_temp(backup_temp)
			_remove_temp(temp)
			return _error("keep a backup of the previous save", err)
	elif current["exists"]:
		var quarantine := _quarantine(path)
		if quarantine["error"] != OK:
			_remove_temp(temp)
			return _error("preserve the broken save", quarantine["error"])

	# A same-directory rename replaces the live save only after the stage was flushed and checked.
	err = _rename(temp, path)
	if err != OK:
		_remove_temp(temp)
		return _error("replace the save file", err)
	return ""


## Shape-aware callers can reject JSON objects that would not be useful backups.
static func _valid_payload(read: Dictionary, validator: Callable) -> bool:
	return read["valid"] and (not validator.is_valid() or validator.call(read["data"]))


static func _read_json(path: String) -> Dictionary:
	var file_exists := FileAccess.file_exists(path)
	var exists := file_exists or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path))
	var result := {"exists": exists, "readable": false, "valid": false, "data": {}, "text": ""}
	if not file_exists:
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return result
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	file.close()
	if bytes.size() != length:
		return result
	result["readable"] = true
	result["text"] = bytes.get_string_from_utf8()
	var json := JSON.new()
	if json.parse(result["text"]) == OK and typeof(json.data) == TYPE_DICTIONARY:
		result["valid"] = true
		result["data"] = json.data
	return result


static func _stage(path: String, data: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(data)
	var err := file.get_error()
	if err == OK:
		file.flush()
		err = file.get_error()
	file.close()
	return err


static func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


static func _path_exists(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path))


static func _unique(base: String) -> String:
	var path := base
	while _path_exists(path):
		path = "%s.%d-%s" % [base, Time.get_ticks_usec(), Crypto.new().generate_random_bytes(4).hex_encode()]
	return path


static func _quarantine(path: String) -> Dictionary:
	# Keep the original .bad filename convention for the first incident;
	# subsequent payloads get distinct names and cannot overwrite earlier recoveries.
	var destination := _unique(path + ".bad")
	return {"path": destination, "error": _rename(path, destination)}


static func _remove_temp(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _error(action: String, err: Error) -> String:
	return "Couldn't %s (%s)." % [action, error_string(err)]
