extends SceneTree
## OPTIONS > CONTROLS > Change keys (KeyBindings + KeysScreen): Space is the talk key the game names, Z and Enter still
## work, a new key replaces an action's key and moves over from another action, reserved keys are refused, controller
## buttons too, Reset, the choices survive a save and load, and the game's key hints follow the player's key.
## godot --headless --path . -s res://tests/key_bindings_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
var checks := 0
var failures := 0
var main: Control
var file := "user://key_bindings_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func has_key(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == code:
			return true
	return false


func has_pad(action: String, button: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button:
			return true
	return false


func press(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await process_frame


func run() -> void:
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var s: Dictionary = main.get("settings")
	AudioServer.set_bus_mute(0, true)
	KeyBindings.reset(s)
	main.call("apply_settings")

	# Defaults: the same keys as before, and Space is the key the game names
	check(has_key("ui_accept", KEY_SPACE) and has_key("ui_accept", KEY_Z) and has_key("ui_accept", KEY_ENTER), "Space, Z and Enter all confirm / talk")
	check(has_key("ui_cancel", KEY_ESCAPE) and has_key("ui_cancel", KEY_X), "Esc and X go back")
	check(has_key("ui_up", KEY_UP) and has_key("ui_up", KEY_W) and has_key("field_run", KEY_SHIFT), "arrows, WASD and Shift as before")
	check(has_pad("ui_accept", JOY_BUTTON_A) and has_pad("ui_cancel", JOY_BUTTON_B) and has_pad("field_menu", JOY_BUTTON_START), "controller A, B and Start as before")
	check(KeyBindings.hint("ui_accept") == "Space", "the game names Space as the talk key (%s)" % KeyBindings.hint("ui_accept"))
	check(KeyBindings.fill("Face them and press {talk} to talk.") == "Face them and press Space to talk.", "{talk} in a line becomes Space")
	check(FileAccess.get_file_as_string("res://data/story/hopewell_dialogue.json").contains("{talk}: talk"), "the first walking tip names the talk key, not Z")

	# Device-aware hints: the browser's touch buttons and a controller get their own names
	KeyBindings.device = "touch"
	check(KeyBindings.hint("ui_accept") == "OK" and KeyBindings.hint("ui_cancel") == "Back" and KeyBindings.fill("press {talk}") == "press OK", "on touch the hints name the OK and Back buttons")
	KeyBindings.device = "pad"
	check(KeyBindings.hint("ui_accept") == "A" and KeyBindings.hint("ui_cancel") == "B", "with a controller the hints name A and B")
	var key_press := InputEventKey.new()
	key_press.pressed = true
	key_press.physical_keycode = KEY_SPACE
	KeyBindings.note_event(key_press)
	check(KeyBindings.current_device() == "keyboard" and KeyBindings.hint("ui_accept") == "Space", "a key press switches the hints back to keys")
	var pad_press := InputEventJoypadButton.new()
	pad_press.pressed = true
	pad_press.button_index = JOY_BUTTON_A
	KeyBindings.note_event(pad_press)
	check(KeyBindings.current_device() == "pad", "a controller button switches the hints to the controller")
	KeyBindings.device = "keyboard"

	# Rebinding
	check(KeyBindings.bind_key(s, "ui_accept", KEY_K) == "", "K can be the talk key")
	main.call("apply_settings")
	check(has_key("ui_accept", KEY_K) and not has_key("ui_accept", KEY_SPACE) and has_key("ui_accept", KEY_ENTER), "after the change K talks, Space no longer does, Enter still does")
	check(KeyBindings.hint("ui_accept") == "K" and KeyBindings.fill("press {talk}") == "press K", "the hints now say K")
	check(KeyBindings.bind_key(s, "field_run", KEY_ESCAPE).contains("always"), "Esc can't be taken")
	check(KeyBindings.bind_key(s, "field_run", KEY_UP).contains("always"), "an arrow key can't be taken")
	var why := KeyBindings.bind_key(s, "field_run", KEY_X)
	check(why.begins_with("Moved X from Back"), "X moves over from Back, which still has Esc (%s)" % why)
	main.call("apply_settings")
	check(has_key("field_run", KEY_X) and not has_key("field_run", KEY_SHIFT) and not has_key("ui_cancel", KEY_X) and has_key("ui_cancel", KEY_ESCAPE), "X now runs, Esc still goes back")
	check(KeyBindings.bind_key(s, "toggle_log", KEY_X).contains("only key for Run"), "a Run with only one key keeps it")
	check(KeyBindings.bind_pad(s, "ui_accept", JOY_BUTTON_Y) == "", "controller Y can confirm")
	main.call("apply_settings")
	check(has_pad("ui_accept", JOY_BUTTON_Y) and not has_pad("ui_accept", JOY_BUTTON_A), "after that Y confirms and A doesn't")
	check(KeyBindings.bind_pad(s, "ui_cancel", JOY_BUTTON_Y).contains("only button"), "the only confirm button can't be taken")

	# Saved and loaded
	check(str(main.call("save_now")).is_empty(), "the game saves")
	var loaded: Dictionary = SaveGame.load_file(file, main.get("content"))["progress"]
	var ls: Dictionary = loaded.get("settings", {})
	check(ls.get("keys", {}).get("ui_accept") == [KEY_K] and ls.get("keys", {}).get("field_run") == [KEY_X], "the keys come back after a load (%s)" % str(ls.get("keys")))
	check(ls.get("pad", {}).get("ui_accept") == [JOY_BUTTON_Y], "the controller button comes back after a load")
	var bad := SaveGame._clean_settings({"keys": {"ui_accept": [KEY_ESCAPE, "x", -5], "nonsense": [KEY_K], "field_run": [KEY_J, KEY_J]}})
	check(not bad.get("keys", {}).has("nonsense") and not bad.get("keys", {}).has("ui_accept") and bad.get("keys", {}).get("field_run") == [KEY_J], "a broken keys entry in a save is cleaned (%s)" % str(bad))

	# The screen: OPTIONS > CONTROLS > Change keys
	KeyBindings.reset(s)
	main.call("apply_settings")
	main.call("show_launch")
	await process_frame
	main.call("_options", null)
	for _i in 3:
		await process_frame
	var opts: SettingsScreen = main.get("_options_box")
	check(opts != null, "OPTIONS opens")
	if opts != null:
		opts.tab = 4
		opts.index = SettingsScreen.TAB_ROWS[4][2]
		check(str(SettingsScreen.ROWS[opts.index][0]) == "keys", "CONTROLS has Change keys")
		var ks: KeysScreen = opts.open_keys()
		for _i in 3:
			await process_frame
		check(ks != null and is_instance_valid(ks), "Change keys opens")
		ks.index = 0
		ks.column = 0
		await press(KEY_ENTER)
		check(ks.listening, "Enter on Talk / OK starts listening")
		await press(KEY_J)
		check(not ks.listening and KeyBindings.keys(s, "ui_accept") == [KEY_J] and has_key("ui_accept", KEY_J), "pressing J makes J the talk key")
		check(ks.note.contains("J"), "the screen says so (%s)" % ks.note)
		await press(KEY_ENTER)
		await press(KEY_ESCAPE)
		check(not ks.listening and KeyBindings.keys(s, "ui_accept") == [KEY_J], "Esc while listening changes nothing")
		ks.index = KeyBindings.ACTIONS.size()   # Reset
		await press(KEY_ENTER)
		check(KeyBindings.is_default(s) and has_key("ui_accept", KEY_SPACE), "Reset puts Space and Z back")
		await press(KEY_ESCAPE)
		for _i in 3:
			await process_frame
		check(not is_instance_valid(ks), "Esc closes Change keys")
		check(is_instance_valid(opts) and main.get("_options_box") == opts, "...and OPTIONS is still open")
	main.queue_free()
	for _i in 3:
		await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("KEY BINDINGS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
