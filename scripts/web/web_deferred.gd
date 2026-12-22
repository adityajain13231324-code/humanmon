class_name WebDeferred
extends RefCounted
## Browser build only: the files that come in a pack downloaded after the start (index.world.pck), as listed in
## data/web_deferred.json by web/split_presets.py. Content checks count them as present; the desktop build has no list.

const PATH := "res://data/web_deferred.json"
static var _paths: Dictionary
static var _read := false


static func listed(path: String) -> bool:
	if not _read:
		_read = true
		_paths = {}
		if FileAccess.file_exists(PATH):
			var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if doc is Dictionary:
				for pack_name: String in doc:
					if doc[pack_name] is Array:
						for p in doc[pack_name]:
							_paths[str(p)] = pack_name
	return _paths.has(path)
