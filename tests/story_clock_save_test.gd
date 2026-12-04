extends SceneTree
## A dedicated save round trip with no live-profile access.
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var content := ContentDB.new()
	content.load_files(ContentDB.DEFAULT_FILES)
	var state := Progression.new_progress(content)
	var story := Story.new_story("Clock QA")
	state["story"] = story
	story["map"] = "kogane_crossing"
	story["pos"] = [9, 18]
	story["clock"] = 1404.375
	story["day"] = 7
	var settings := {"clock": "game", "weather": true}
	var expected_weather := WorldTime.weather(story, settings)
	var save := "user://story_clock_qa_%d.json" % Time.get_ticks_usec()
	_check(SaveGame.save_file(save, state).is_empty(), "Fixture save writes")
	var loaded: Dictionary = SaveGame.load_file(save, content)["progress"]["story"]
	_check(loaded["map"] == "kogane_crossing" and loaded["pos"] == [9, 18], "Town and walking location remain unchanged")
	_check(is_equal_approx(WorldTime.now(loaded, settings), 1404.375), "Disk reload preserves the in-game clock and fractional minute")
	_check(int(loaded.get("day", 1)) == 7 and WorldTime.weather(loaded, settings) == expected_weather, "Same day and deterministic weather after reload")
	WorldTime.advance(loaded, settings, 40.0)
	_check(int(loaded.get("day", 1)) == 8 and is_equal_approx(WorldTime.now(loaded, settings), 4.375), "Midnight still rolls the saved date forward")
	_check(WorldTime.now(loaded, {"clock": "day"}) == 720.0, "Always daytime setting remains independent of save clock")
	var invalid := Story.clean({"clock": "12:34", "day": "oops"}, content)
	_check(WorldTime.now(invalid, settings) == WorldTime.START_MINUTE and int(invalid.get("day", 1)) == 1, "Legacy or invalid values keep established starting defaults")
	var boundary := Story.clean({"clock": 2000.1, "day": 0}, content)
	_check(is_equal_approx(WorldTime.now(boundary, settings), 1439.99) and int(boundary.get("day", 1)) == 1, "Out-of-range numeric values are bounded")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	print("Story clock save: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
