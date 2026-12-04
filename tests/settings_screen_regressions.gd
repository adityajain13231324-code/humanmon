extends SceneTree
## Godot --headless --path <project> --script res://tests/settings_screen_regressions.gd
## For game-only captures, omit --headless and append -- --capture.

const BOOT := preload("res://scenes/boot/main.tscn")

var _main: Control
var _opts: SettingsScreen
var _checks := 0
var _fails := 0
var _save: String


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, caption: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("SETTINGS ", "PASS " if ok else "FAIL ", caption)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await _frames(2)


func _joy(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await _frames(2)


func _axis(id: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = id
	e.axis_value = value
	Input.parse_input_event(e)
	await _frames(2)


func _click(p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var pointer := root.get_final_transform() * _opts.get_global_transform_with_canvas() * p
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pointer
		e.global_position = e.position
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await _frames(2)


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture" in OS.get_cmdline_user_args():
		return
	await _frames(5)
	var img := root.get_texture().get_image()
	var path := "user://settings-panel-" + name + ".png"
	_check(img != null and img.save_png(path) == OK, "capture: " + name)
	print("SETTINGS CAPTURE ", ProjectSettings.globalize_path(path))


func _selected() -> String:
	return SettingsScreen.ROWS[_opts.index][0]


func _s() -> Dictionary:
	return _main.get("settings")


func _layout(group: int) -> void:
	var font := ThemeDB.fallback_font
	var previous := Rect2()
	for row: int in SettingsScreen.GROUPS[group][2]:
		var rect: Rect2 = _opts.call("_row_rect", row)
		var value: Rect2 = _opts.call("_value_rect", row)
		_check(SettingsScreen.PANEL.encloses(rect) and rect.encloses(value) and not rect.intersects(previous) and not rect.intersects(SettingsScreen.INFO), "setting row stays inside its section: " + str(SettingsScreen.ROWS[row][0]))
		previous = rect
		for line in str(SettingsScreen.ROWS[row][4]).split("\n"):
			_check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x < SettingsScreen.INFO.size.x - 19, "help fits: " + str(SettingsScreen.ROWS[row][0]))


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	AudioServer.set_bus_mute(0, true)
	_save = "user://settings-regression-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var story := Story.new_story("Ava")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	_check(SaveGame.save_file(_save, {"story": story, "settings": {"music_vol": 64, "ambience_vol": 23, "clock": "pc", "battle_theme": "neon"}}) == "", "write old-schema settings fixture")
	_main = BOOT.instantiate()
	_main.set("save_path", _save)
	_main.set("wild_spawns", false)
	root.add_child(_main)
	await _frames(5)
	var title: TitleMenu = _main.get("current")
	_check(title != null and title.look == "classic" and _s()["music_vol"] == 64 and _s()["ambience_vol"] == 23 and _s()["battle_theme"] == "neon", "old settings preserved; absent title look defaults to Classic")
	if title == null:
		quit(1)
		return
	var keys := _s().keys()
	keys.sort()
	var options: Button
	for b in title.buttons:
		if b.text == "Options":
			options = b
	options.grab_focus()
	await _key(KEY_ENTER)
	_opts = _main.get("_options_box")
	_check(_opts != null and _selected() == "music", "opens on Audio and correctly routes the end of the opening key event")
	if _opts == null:
		quit(1)
		return
	await _capture("audio")
	_layout(0)
	var track: String = _main.get("music_now")
	var music: AudioStreamPlayer = _main.get("_music")
	await _joy(JOY_BUTTON_A)
	_check(not _s()["music"] and not music.playing and _main.get("music_now") == track, "controller Confirm turns the live music off without losing the current track")
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	_check(_s()["music"] and music.playing and _main.get("music_now") == track, "controller Right turns live music on and resumes the track")
	await _key(KEY_DOWN)
	await _key(KEY_LEFT)
	_check(_s()["music_vol"] == 54 and is_equal_approx(music.volume_db, -7.0 + linear_to_db(.54)), "keyboard adjusts live soundtrack volume exactly one step")
	var volume: Rect2 = _opts.call("_value_rect", 1)
	var rail: Rect2 = _opts.call("_track_rect", volume)
	await _click(Vector2(rail.position.x + rail.size.x * 0.4, rail.get_center().y))
	_check(_s()["music_vol"] == 40, "clicking the slider chooses a displayed percentage")
	await _click(Vector2(120, volume.get_center().y))
	_check(_s()["music_vol"] == 40, "clicking a label selects without changing settings")

	await _joy(JOY_BUTTON_RIGHT_SHOULDER)
	_check(_selected() == "fullscreen", "controller Right Shoulder opens Display & Accessibility")
	_layout(1)
	await _capture("display")
	if DisplayServer.get_name() == "headless":
		await _key(KEY_F11)
		_check(_s()["fullscreen"], "F11 still reaches the existing fullscreen callback through the overlay")
		await _key(KEY_F11)
		_check(not _s()["fullscreen"], "F11 toggles the stored value back; physical fullscreen is intentionally not entered during tests")
	await _joy(JOY_BUTTON_DPAD_DOWN)
	await _joy(JOY_BUTTON_A)
	_check(_s()["reduced_motion"], "controller toggles reduced motion")
	await _axis(JOY_AXIS_LEFT_Y, 0.88)
	_check(_selected() == "text_speed", "analog stick selects the next row")
	await _axis(JOY_AXIS_LEFT_Y, 0.92)
	_check(_selected() == "text_speed", "holding the analog stick does not repeat on drift")
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	await _axis(JOY_AXIS_LEFT_Y, 0.90)
	_check(_selected() == "title_theme", "releasing the stick rearms it")
	await _axis(JOY_AXIS_LEFT_X, 0.88)
	_check(title.look == "coastal" and _s()["battle_theme"] == "neon", "title look previews live and doesn't change the battle interface")
	await _joy(JOY_BUTTON_B)
	_check(_main.get("_options_box") == null and root.gui_get_focus_owner() == options, "controller Back restores title Options focus")

	_main.call("show_overworld")
	await create_timer(0.62).timeout
	var world: OverworldScreen = _main.get("current")
	await _key(KEY_ESCAPE)
	var pause: PauseMenu = world.get("menu")
	_check(pause != null, "opens real Story Mode pause menu")
	if pause == null:
		quit(1)
		return
	for i in PauseMenu.ITEMS.find("OPTIONS"):
		await _key(KEY_DOWN)
	await _key(KEY_Z)
	_opts = _main.get("_options_box")
	_check(_opts != null and pause.get("_settings_open"), "Pause opens the shared Settings screen")
	if _opts == null:
		quit(1)
		return
	var tab: Rect2 = _opts.call("_tab_rect", 2)
	await _click(tab.get_center())
	_check(_selected() == "clock", "mouse switches directly to Gameplay")
	_layout(2)
	await _capture("gameplay")
	await _key(KEY_RIGHT)
	_check(_s()["clock"] == "day", "world clock applies immediately while paused")
	var weather: Rect2 = _opts.call("_value_rect", 7)
	await _click(weather.position + Vector2(20, weather.size.y * 0.5))
	_check(not _s()["weather"], "mouse OFF option changes live weather")
	await _click(weather.position + Vector2(20, weather.size.y * 0.5))
	_check(not _s()["weather"], "clicking the active OFF option does not turn it back on")
	await _click(weather.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	_check(_selected() == "hud" and not _s()["weather"] and _s()["hud"], "mouse wheel navigates without toggling the pointed setting")
	await _click(SettingsScreen.BACK.get_center())
	_check(_main.get("_options_box") == null and not pause.get("_settings_open") and PauseMenu.ITEMS[pause.index] == "OPTIONS" and is_instance_valid(pause), "visible Back returns to Story Mode Options row")
	await _key(KEY_ESCAPE)
	_check(world.get("menu") == null, "Story pause remains usable after Settings closes")

	var loaded: Dictionary = SaveGame.load_file(_save, _main.get("content"))["progress"]
	var stored: Dictionary = loaded["settings"]
	var written_keys := stored.keys()
	written_keys.sort()
	_check(written_keys == keys, "menu does not add or rename persisted setting keys")
	_check(stored["title_theme"] == "coastal" and stored["battle_theme"] == "neon" and stored["music_vol"] == 40 and stored["ambience_vol"] == 23 and stored["clock"] == "day" and not stored["weather"], "title/story changes survive reload and untouched old values remain")
	_main.queue_free()
	await _frames(2)
	for path in [_save, _save + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("SETTINGS RESULT checks=", _checks, " failures=", _fails)
	quit(0 if _fails == 0 else 1)
