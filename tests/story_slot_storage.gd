extends SceneTree
## godot --headless --path <project> -s res://tests/story_slot_storage.gd

var _checks := 0
var _failures := 0


func _init() -> void:
	var db := ContentDB.load_default()
	var folder := "user://slot-storage-test-%d-%s" % [Time.get_ticks_usec(), Crypto.new().generate_random_bytes(6).hex_encode()]
	var physical := ProjectSettings.globalize_path(folder)
	_check(DirAccess.make_dir_recursive_absolute(physical) == OK, "create isolated test directory")
	var base := folder.path_join("profile.json")
	var first := _snapshot("First", [9, 7])
	var second := _snapshot("Second", [16, 22])

	for i in range(StorySlots.PREVIOUS + 1):
		_expect(StorySlots.inspect_slot(base, i, db), "empty")
	_check(StorySlots.write_slot(base, StorySlots.AUTO, first, db) != "", "manual writer rejects AUTO")
	_check(StorySlots.write_slot(base, -1, first, db) != "", "reject negative ID")
	_check(StorySlots.write_slot(base, StorySlots.PREVIOUS + 1, first, db) != "", "reject out-of-range ID")
	_check(StorySlots.write_slot(base, 1, {"name": "Broken"}, db) != "", "reject broken input")
	_check(DirAccess.get_files_at(physical).is_empty(), "empty browse and rejected writes create no files")

	var profile := {"story": first, "flags": {"arena": true}, "settings": {"music_vol": 27}, "humanmons": {"thor": {"level": 9}}}
	_check(SaveGame.save_file(base, profile) == "", "create legacy profile")
	var original := FileAccess.get_file_as_bytes(base)
	var auto := StorySlots.inspect_slot(base, StorySlots.AUTO, db)
	_expect(auto, "ready", "First")
	_check(auto.saved_at == FileAccess.get_modified_time(base), "legacy timestamp uses the actual file")
	_check(auto.story.pos == [9, 7] and auto.story.humanmons.iron_man.level == 5 and auto.story.hp.iron_man == 11, "legacy Story contains position, progress and health")

	for i in range(1, StorySlots.MANUAL_COUNT + 1):
		var story := _snapshot("Manual%d" % i, [i + 7, 12])
		# Settings and Arena data accidentally attached to a Story must not leak.
		story["settings"] = {"sound": false}
		story["arena"] = profile.humanmons
		_check(StorySlots.write_slot(base, i, story, db) == "", "save manual %d" % i)
		story["pos"][0] = 0
		var slot := StorySlots.inspect_slot(base, i, db)
		_expect(slot, "ready", "Manual%d" % i)
		_check(slot.story.pos == [i + 7, 12], "manual slot %d is an independent snapshot" % i)
		_check(slot.story.get("clock") == 740.5 and slot.story.get("day") == 3 and slot.story.bag.small_potion == 2, "slot keeps time and bag")
		var path := StorySlots._slot_path(base, i)
		var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var keys := payload.keys()
		keys.sort()
		_check(keys == ["saved_at", "story"] and not payload.story.has("settings") and not payload.story.has("arena"), "slot stores Story only")
		_check(slot.saved_at == int(payload.saved_at) and slot.saved_at <= int(Time.get_unix_time_from_system()), "slot timestamp survives round trip")

	_check(StorySlots.write_slot(base, StorySlots.PREVIOUS, second, db) == "", "save Previous Story")
	_expect(StorySlots.inspect_slot(base, StorySlots.PREVIOUS, db), "ready", "Second")
	_check(FileAccess.get_file_as_bytes(base) == original, "slot writes do not modify legacy profile")
	_check(not FileAccess.file_exists(base + ".bak"), "slot writes do not rotate the legacy profile")

	var one := StorySlots._slot_path(base, 1)
	var one_initial := FileAccess.get_file_as_bytes(one)
	_check(StorySlots.write_slot(base, 1, first, db) == "", "overwrite slot 1")
	_check(FileAccess.get_file_as_bytes(one + ".bak") == one_initial, "healthy overwrite rotates that slot only")
	_expect(StorySlots.inspect_slot(base, 1, db), "ready", "First")
	_expect(StorySlots.inspect_slot(base, 2, db), "ready", "Manual2")
	_expect(StorySlots.inspect_slot(base, StorySlots.PREVIOUS, db), "ready", "Second")

	for corrupt in ["{not json", "{\"story\": {}}", JSON.stringify({"story": _snapshot("Bad map", [9, 7], "missing_map")}), JSON.stringify({"story": _snapshot("Bad pos", ["east", 7])})]:
		_store(one, corrupt)
		var before := DirAccess.get_files_at(physical)
		_expect(StorySlots.inspect_slot(base, 1, db), "recovered", "Manual1")
		_check(DirAccess.get_files_at(physical) == before and FileAccess.get_file_as_string(one) == corrupt, "corrupt slot browse does not quarantine, mutate, or repair")
	_check(StorySlots.write_slot(base, 1, second, db) == "", "overwrite semantically broken live slot")
	_check(FileAccess.file_exists(one + ".bad"), "explicit overwrite preserves the broken live file")
	_check(FileAccess.get_file_as_bytes(one + ".bak") == one_initial, "semantically broken live file never evicts healthy backup")
	_expect(StorySlots.inspect_slot(base, 1, db), "ready", "Second")

	var two := StorySlots._slot_path(base, 2)
	_store(two, "invalid")
	_expect(StorySlots.inspect_slot(base, 2, db), "damaged")
	_expect(StorySlots.inspect_slot(base, 3, db), "ready", "Manual3")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(one)) == OK, "simulate interrupted/missing live slot")
	_expect(StorySlots.inspect_slot(base, 1, db), "recovered", "Manual1")

	var three := StorySlots._slot_path(base, 3)
	var three_initial := FileAccess.get_file_as_bytes(three)
	_check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(three + ".bak")) == OK, "block slot backup rename")
	_check(StorySlots.write_slot(base, 3, second, db) != "", "storage error returned when backup cannot be replaced")
	_check(FileAccess.get_file_as_bytes(three) == three_initial, "failed atomic write leaves current slot intact")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(three + ".bak")) == OK, "remove test-only obstruction")

	_check(SaveGame.save_file(base, {"story": second}) == "", "legacy write rotates original")
	_store(base, "{\"story\": {}}")
	_expect(StorySlots.inspect_slot(base, StorySlots.AUTO, db), "recovered", "First")
	_check(FileAccess.get_file_as_bytes(base + ".bak") == original and FileAccess.get_file_as_string(base) == "{\"story\": {}}" and not FileAccess.file_exists(base + ".bad"), "legacy browse leaves corrupt current and intact backup untouched")
	_store(base, "{\"settings\": {}}")
	_expect(StorySlots.inspect_slot(base, StorySlots.AUTO, db), "empty")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(base)) == OK, "simulate missing legacy live")
	_expect(StorySlots.inspect_slot(base, StorySlots.AUTO, db), "recovered", "First")

	for file in DirAccess.get_files_at(physical):
		DirAccess.remove_absolute(physical.path_join(file))
	DirAccess.remove_absolute(physical)
	print("STORY SLOT STORAGE: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _snapshot(player: String, pos: Array, map_id := "hopewell_town") -> Dictionary:
	var story := Story.new_story(player)
	story["map"] = map_id
	story["pos"] = pos
	story["day"] = 3
	story["clock"] = 740.5
	story["flags"] = {"intro_done": true, "has_starter": true}
	story["humanmons"] = {"iron_man": {"level": 5, "xp": 11}}
	story["party"] = ["iron_man"]
	story["bag"] = {"small_potion": 2}
	story["hp"] = {"iron_man": 11}
	story["starter"] = "iron_man"
	return story


func _store(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_check(file != null, "open test fixture")
	if file != null:
		file.store_string(data)
		file.close()


func _expect(slot: Dictionary, status: String, player := "") -> void:
	_check(slot.get("status") == status, "expected %s, got %s" % [status, slot.get("status")])
	if player.is_empty():
		_check(slot.story.is_empty() and slot.saved_at == 0, "unavailable entry contains no story/timestamp")
	else:
		_check(slot.story.get("name") == player and slot.saved_at > 0, "available entry contains %s and timestamp" % player)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)
