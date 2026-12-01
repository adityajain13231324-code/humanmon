class_name SaveGame
extends RefCounted
## Reads and writes the save file (levels, XP, unlocked things, settings) as plain JSON.
## Default place: user://humanmon_save.json
## (on Windows: %APPDATA%\Godot\app_userdata\HUMANMON\humanmon_save.json).
## A broken file is never thrown away silently: it is renamed to .bad and a fresh save starts.

const DEFAULT_PATH := "user://humanmon_save.json"


## Returns {"progress": Dictionary, "warning": String}. Missing file = a fresh save, no warning.
static func load_file(path: String, content: ContentDB) -> Dictionary:
	var fresh := Progression.new_progress(content)
	if not FileAccess.file_exists(path):
		return {"progress": fresh, "warning": ""}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		var bad := path + ".bad"
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(bad))
		return {"progress": fresh, "warning": "The save file was broken, so a new one was started (the old one is kept as %s)." % bad.get_file()}
	return {"progress": clean(json.data, content), "warning": ""}


## Makes any loaded data safe: every Humanmon present, levels 1-50, XP not negative, unknown ids dropped.
static func clean(data: Dictionary, content: ContentDB) -> Dictionary:
	var out := Progression.new_progress(content)
	var h: Dictionary = data.get("humanmons", {}) if typeof(data.get("humanmons")) == TYPE_DICTIONARY else {}
	for id in out["humanmons"]:
		if typeof(h.get(id)) == TYPE_DICTIONARY:
			var rec: Dictionary = h[id]
			out["humanmons"][id] = {
				"level": clampi(int(rec.get("level", 1)), 1, Progression.MAX_LEVEL),
				"xp": maxi(0, int(rec.get("xp", 0))),
			}
	if typeof(data.get("flags")) == TYPE_DICTIONARY:
		for k in data["flags"]:
			out["flags"][str(k)] = data["flags"][k]
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		out["settings"] = (data["settings"] as Dictionary).duplicate()
	var story := Story.clean(data.get("story"), content)
	if not story.is_empty():
		out["story"] = story
	return out


## Returns "" on success, otherwise the reason.
static func save_file(path: String, progress: Dictionary) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Couldn't write the save file (%s)." % error_string(FileAccess.get_open_error())
	f.store_string(JSON.stringify(progress, "  "))
	f.close()
	return ""
