extends SceneTree
## Exercises what a player actually opens from the title and pause menus; never uses the real profile.
const BOOT := preload("res://scenes/boot/main.tscn")
var main: Control
var db: ContentDB
var save: String
var checks := 0
var failures := 0
var art := OS.get_environment("HUMANMON_TEST_ARTIFACTS")


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func frames(n := 3) -> void:
	for _i in n:
		await process_frame


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await frames()


func pad(code: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.device = 0
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await frames()


func click(b: Button) -> void:
	if b == null:
		check(false, "Button is present for mouse")
		return
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_rect().get_center()
		e.global_position = e.position
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await frames()


func press(label: String) -> void:
	var title := main.get("current") as TitleMenu
	if title == null:
		check(false, "Expected title for " + label)
		return
	for b in title.buttons:
		if b.text == label:
			b.grab_focus()
			await key(KEY_ENTER)
			return
	check(false, "Missing title button: " + label)


func snapshot(name: String) -> void:
	if art.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(art.path_join(name + ".png")) == OK, "Rendered " + name)


func boot() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	main = BOOT.instantiate()
	main.set("save_path", save)
	main.set("wild_spawns", false)
	root.add_child(main)
	await frames()


func slot(id: int) -> Dictionary:
	return StorySlots.inspect_slot(save, id, db)


func panel() -> SaveSlotsScreen:
	return main.get("_story_slots_panel")


func field() -> OverworldScreen:
	await frames()
	var w := main.get("current") as OverworldScreen
	for _i in 180:
		if w == null or not w.busy:
			break
		if w.dialog.active:
			w.dialog.emit_signal("_next")
		await process_frame
	return w


func enter_pause(index: int) -> SaveSlotsScreen:
	await key(KEY_ESCAPE)
	var w := main.get("current") as OverworldScreen
	if w == null or w.menu == null:
		check(false, "Field pause menu opens")
		return null
	for _i in index:
		await key(KEY_DOWN)
	await key(KEY_Z)
	check(panel() != null, "Pause command opens the save/load panel")
	return panel()


func exercise() -> void:
	var old := Progression.new_progress(db)
	var s := Story.new_story("Jun")
	Story.set_flag(s, "intro_done")
	Story.set_flag(s, "start_thought")
	Story.give_starter(s, "iron_man")
	s["pos"] = [29, 5]
	s["hp"] = {"iron_man": 17}
	s["bag"] = {"small_potion": 9}
	s["day"] = 3
	s["clock"] = 650.0
	old["story"] = s
	old["settings"] = {"reduced_motion": true, "sound": false, "music": false, "battle_speed": "4x"}
	old["humanmons"]["iron_man"]["level"] = 14
	check(SaveGame.save_file(save, old).is_empty(), "Write legacy single-save fixture")
	var orig := FileAccess.get_file_as_string(save)
	await boot()
	await press("Load Game")
	var scr := panel()
	if scr == null:
		check(false, "Load Game opens on an old profile")
		return
	check(scr.slots.size() == 6 and scr.slots[0]["area"] == "Hopewell Town", "Legacy autosave and five manual slots are visible")
	check(str(scr.slots[0]["party_label"]).contains("Iron Man") and int(scr.slots[0]["saved_at"]) > 0, "Load card shows lead and save date")
	check((scr.get_node("Slot_1") as Button).disabled, "Empty slot is not loadable")
	check(FileAccess.get_file_as_string(save) == orig, "Opening and viewing the menu never rewrites the old save")
	await key(KEY_ESCAPE)
	check(panel() == null and (root.gui_get_focus_owner() as Button).text == "Load Game", "Back closes Load and restores title focus")
	await press("Continue Story")
	var w := await field()
	if w == null:
		check(false, "Continue starts the existing story")
		return
	check(w.player.cell == Vector2i(29, 5) and w.story["name"] == "Jun", "Continue resumes the old tile and name")
	scr = await enter_pause(PauseMenu.ITEMS.find("SAVE"))
	if scr == null:
		return
	check(scr.mode == "save" and root.gui_get_focus_owner().name == "Slot_1", "Save opens on the first empty manual slot")
	await pad(JOY_BUTTON_A)
	check(slot(1)["status"] == "ready" and slot(1)["story"]["bag"]["small_potion"] == 9, "Controller writes an independent slot")
	var notice: Control = main.get("_toast_overlay")
	check(str(notice.get("message")) == "Game saved", "successful manual save shows a short notice")
	var old_slot := slot(1)["story"] as Dictionary
	await snapshot("save-game-filled")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	w = await field()
	w.player.place(Vector2i(29, 6))
	w.player.face("up")
	w.story["bag"]["small_potion"] = 3
	Story.set_flag(w.story, "comet_hollow_linked")
	check(str(w.call("_save")).is_empty(), "Move forward and autosave")
	check(slot(1)["story"] == old_slot and slot(0)["story"]["pos"] == [29, 6], "Autosave advances without changing Manual 01")
	scr = await enter_pause(PauseMenu.ITEMS.find("SAVE"))
	if scr == null:
		return
	check(root.gui_get_focus_owner().name == "Slot_2", "Next manual save prefers a different empty slot")
	await click(scr.get_node("Slot_2") as Button)
	check(slot(2)["story"]["bag"]["small_potion"] == 3 and slot(2)["story"]["facing"] == "up", "Mouse saves the newer checkpoint in Slot 02")
	(scr.get_node("Slot_1") as Button).grab_focus()
	await key(KEY_Z)
	check(scr.get_node_or_null("SlotConfirm/Cancel") == root.gui_get_focus_owner(), "Overwriting has Cancel focused by default")
	await snapshot("overwrite-confirm")
	await key(KEY_Z)
	check(slot(1)["story"] == old_slot, "Accepting the default Cancel keeps Manual 01 byte-for-byte equivalent")
	w.story["bag"]["small_potion"] = 4
	(scr.get_node("Slot_2") as Button).grab_focus()
	await key(KEY_Z)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(slot(2)["story"]["bag"]["small_potion"] == 4 and slot(1)["story"] == old_slot, "Confirming overwrite replaces only the chosen manual snapshot")

	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	main.call("show_launch")
	await frames()
	await press("New Story")
	check(main.get_node_or_null("Confirm") != null, "Title asks before New Story")
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(main.get("current") != null and main.get("current") is not TitleMenu, "New Story begins at name entry")
	# The existing intro delegates to begin_story after accepting/skipping it.
	main.call("begin_story", "Ren")
	w = await field()
	if w == null:
		check(false, "New Story opens the new overworld")
		return
	check(slot(0)["story"]["name"] == "Ren" and slot(StorySlots.PREVIOUS)["story"]["name"] == "Jun", "Starting New Story keeps the old autosave separately")
	check(slot(1)["story"] == old_slot and slot(2)["story"]["pos"] == [29, 6], "Both manual checkpoints survived New Story")
	await boot()
	await press("Load Game")
	scr = panel()
	if scr == null:
		check(false, "Load Game remains after restart")
		return
	check(scr.slots.size() == 7 and scr.slots.back()["id"] == StorySlots.PREVIOUS, "Previous Story appears after restart")
	(scr.get_node("Slot_1") as Button).grab_focus()
	await snapshot("load-game-seven")
	await key(KEY_Z)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	w = await field()
	if w == null:
		check(false, "Loading a manual checkpoint switches to the field")
		return
	check(w.story["name"] == "Jun" and w.player.cell == Vector2i(29, 5), "Manual loading restores player and position")
	check(w.story["bag"]["small_potion"] == 9 and int(w.story["hp"]["iron_man"]) == 17 and not Story.has(w.story, "comet_hollow_linked"), "Manual loading restores inventory, HP and flags")
	check(main.get("progress")["humanmons"]["iron_man"]["level"] == 14 and main.get("settings")["battle_speed"] == "4x", "Manual loading never overwrites Arena progress or global settings")
	check(slot(0)["story"]["name"] == "Jun" and slot(StorySlots.PREVIOUS)["story"]["name"] == "Ren", "Loaded manual is now Continue; the abandoned story was kept")
	check(slot(1)["story"] == old_slot and slot(2)["story"]["bag"]["small_potion"] == 4, "Loading does not touch either manual slot")
	scr = await enter_pause(PauseMenu.ITEMS.find("LOAD"))
	if scr != null:
		check(scr.mode == "load", "Load Game also opens from the field")
		await key(KEY_ESCAPE)
		check(main.get("current") == w and w.menu != null, "Cancelling the load screen returns to the pause menu")

	# Recover all parts of the shared profile from the same backup.
	for damaged in ["{}", '{"unrelated":true}', '{"story":{}}', "{broken"]:
		var broken := FileAccess.open(save, FileAccess.WRITE)
		broken.store_string(damaged)
		broken.close()
		await boot()
		check(str(main.get("save_warning")).contains("previous backup was loaded"), "Main explains recovery for " + damaged)
		check(main.get("progress")["humanmons"]["iron_man"]["level"] == 14 and main.get("settings")["battle_speed"] == "4x", "Recovery restores the backup Arena progression and settings")
		await press("Continue Story")
		w = await field()
		check(w != null and w.story["name"] == "Ren", "Continue uses the Story from the same backup")
		check(slot(1)["story"] == old_slot, "Using the autosave backup cannot rewrite manual checkpoints")

	check(main.call("save_now") == "", "Can write a fresh live profile after recovery")
	await boot()
	check(main.get("save_warning").is_empty() and main.get("progress")["story"]["name"] == "Ren", "Recovered Story saves and reopens without a warning")
	check(main.get("progress")["humanmons"]["iron_man"]["level"] == 14 and main.get("settings")["battle_speed"] == "4x", "Recovered progression and settings survive the next restart")


func _run() -> void:
	root.unfocusable = true
	db = ContentDB.load_default()
	var tmp := "user://story-slots-ui-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp))
	save = tmp.path_join("legacy.json")
	await exercise()
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	print("STORY SLOTS UI: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
