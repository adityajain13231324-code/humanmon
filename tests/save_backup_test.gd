extends SceneTree
## OPTIONS > GAME > Back up save / Restore save (playtest review, Dec 21 2026): the backup file is the whole save,
## the two rows sit in the GAME tab, and a backup file passes the same check the game uses when it loads a save.
## godot --headless --path . -s res://tests/save_backup_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
var checks := 0
var failures := 0
var file := "user://save_backup_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func run() -> void:
	var main: Control = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	AudioServer.set_bus_mute(0, true)
	var progress: Dictionary = main.get("progress")
	progress["story"] = Story.new_story("Backup QA")
	Story.give_starter(progress["story"], "thor")
	main.call("save_now")
	var said := str(main.call("export_save"))
	check(said.begins_with("Backup saved: "), "Back up save says where the file went (%s)" % said)
	var path := said.trim_prefix("Backup saved: ")
	check(FileAccess.file_exists(path), "the backup file exists")
	check(FileAccess.get_file_as_string(path) == FileAccess.get_file_as_string(file), "the backup is the whole save, byte for byte")
	# the backup passes the game's own save check, and it holds the story
	var loaded := SaveGame.load_file(path, main.get("content"), StorySlots.valid_profile_payload.bind(main.get("content")))
	check(str(loaded["warning"]) == "", "the backup loads with no warning")
	check(str(((loaded["progress"] as Dictionary).get("story", {}) as Dictionary).get("name", "")) == "Backup QA", "the backup holds the story")
	# the rows are in OPTIONS > GAME
	var game_rows: Array = SettingsScreen.TAB_ROWS[1]
	var keys: Array = game_rows.map(func(i: int) -> String: return str(SettingsScreen.ROWS[i][0]))
	check(keys.has("save_export") and keys.has("save_import"), "Back up save and Restore save sit in the GAME tab (%s)" % str(keys))
	check(SettingsScreen.TABS[1] == "GAME", "the second tab is GAME")
	DirAccess.remove_absolute(path)
	for f in [file, file + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	print("SAVE BACKUP: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
