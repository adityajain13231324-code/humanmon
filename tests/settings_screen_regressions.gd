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


func _layout() -> void:
	var font: Font = _opts.get("_font")
	_check(font == SettingsScreen.OPENING.REGULAR, "uses the same pixel typeface as the opening")
	var seen: Array = []
	for tab in SettingsScreen.TABS.size():
		_opts.tab = tab
		var previous := Rect2()
		for i: int in SettingsScreen.TAB_ROWS[tab]:
			var row: Array = SettingsScreen.ROWS[i]
			var rect: Rect2 = _opts.call("_row_rect", i)
			var value: Rect2 = _opts.call("_value_rect", i)
			_check(SettingsScreen.PANEL.encloses(rect) and rect.encloses(value) and not rect.intersects(previous) and not rect.intersects(SettingsScreen.INFO), "row fits without overlap: " + str(row[1]))
			_check(font.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, SettingsScreen.FONT_SIZE).x < value.position.x - rect.position.x - 26, "label fits: " + str(row[1]))
			_check(font.get_string_size(row[4], HORIZONTAL_ALIGNMENT_LEFT, -1, SettingsScreen.HELP_SIZE).x < SettingsScreen.INFO.size.x - 18, "help fits: " + str(row[1]))
			for choice: Array in row[3]:
				_check(font.get_string_size(choice[1], HORIZONTAL_ALIGNMENT_LEFT, -1, SettingsScreen.FONT_SIZE).x < value.size.x - 34, "choice fits: " + str(choice[1]))
			previous = rect
			seen.append(i)
		_check(not previous.intersects(_opts.call("_row_rect", SettingsScreen.ROWS.size() - 1)), "Back fits under each tab")
	seen.sort()
	_check(seen == range(SettingsScreen.ROWS.size() - 1), "every existing setting appears in exactly one section")
	_opts.tab = 0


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
	_check(_opts != null and _selected() == "music", "opens on the original Music row without toggling it")
	if _opts == null:
		quit(1)
		return
	await _capture("title")
	_layout()
	var track: String = _main.get("music_now")
	var music: AudioStreamPlayer = _main.get("_music")
	await _joy(JOY_BUTTON_A)
	_check(not _s()["music"] and not music.playing and _main.get("music_now") == track, "controller Confirm turns the live music off without losing the current track")
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	_check(_s()["music"] and music.playing and _main.get("music_now") == track, "controller Right turns live music on and resumes the track")
	await _key(KEY_DOWN)
	await _key(KEY_LEFT)
	var song_gain := float((_main.call("music_level", music.stream) as Dictionary).get("gain_db", 0.0))
	_check(_s()["music_vol"] == 60 and is_equal_approx(music.volume_db, float(_main.call("music_vol_db", 60)) + song_gain), "keyboard adjusts live soundtrack volume exactly one of 30 steps")
	var volume: Rect2 = _opts.call("_value_rect", 1)
	await _click(Vector2(volume.end.x - 5, volume.get_center().y))
	_check(_s()["music_vol"] == 63, "clicking the right half makes volume one step louder")
	await _click(volume.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	_check(_s()["music_vol"] == 60, "mouse wheel adjusts the selected row")
	if DisplayServer.get_name() == "headless":
		await _key(KEY_F11)
		_check(_s()["fullscreen"], "F11 reaches the existing fullscreen callback")
		await _key(KEY_F11)
		_check(not _s()["fullscreen"], "F11 restores windowed mode")
	await _key(KEY_E)
	_check(_opts.tab == 1 and _selected() == "text_speed", "E switches to Text")
	await _key(KEY_UP)
	await _key(KEY_RIGHT)
	_check(_opts.tab == 2 and _opts.get("_tabs_focused"), "Left/Right on the focused tab row switches pages")
	await _key(KEY_DOWN)
	for i in 2:   # Clock, Weather, Title look (Clock on screen lives on the Text page)
		await _key(KEY_DOWN)
	_check(_selected() == "title_theme", "Display includes the title look before Reduced Motion")
	await _axis(JOY_AXIS_LEFT_Y, 0.88)
	_check(_selected() == "reduced_motion", "analog stick selects the next row")
	await _axis(JOY_AXIS_LEFT_Y, 0.92)
	_check(_selected() == "reduced_motion", "holding the analog stick does not skip rows")
	await _joy(JOY_BUTTON_A)
	_check(_s()["reduced_motion"], "controller toggles reduced motion")
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	await _axis(JOY_AXIS_LEFT_Y, 0.90)
	_check(_selected() == "fullscreen", "releasing the stick rearms it")
	var look: Rect2 = _opts.call("_value_rect", 9)
	await _click(Vector2(look.end.x - 6, look.get_center().y))
	_check(title.look == "coastal" and _s()["battle_theme"] == "neon", "title look previews live without changing battle look")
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
	await _capture("story")
	await _click((_opts.call("_tab_rect", 2) as Rect2).get_center())
	_check(_opts.tab == 2, "pointer selects the Display tab")
	var clock: Rect2 = _opts.call("_value_rect", 6)
	await _click(Vector2(clock.end.x - 6, clock.get_center().y))
	_check(_s()["clock"] == "day", "pointer changes the world clock while paused")
	var weather: Rect2 = _opts.call("_value_rect", 7)
	await _click(weather.get_center())
	_check(not _s()["weather"], "mouse toggles weather")
	var back: Rect2 = _opts.call("_row_rect", SettingsScreen.ROWS.size() - 1)
	await _click(back.get_center())
	_check(_main.get("_options_box") == null and not pause.get("_settings_open") and PauseMenu.ITEMS[pause.index] == "OPTIONS" and is_instance_valid(pause), "visible Back returns to Story Mode Options row")
	await _key(KEY_ESCAPE)
	_check(world.get("menu") == null, "Story pause remains usable after Settings closes")

	var loaded: Dictionary = SaveGame.load_file(_save, _main.get("content"))["progress"]
	var stored: Dictionary = loaded["settings"]
	var written_keys := stored.keys()
	written_keys.sort()
	_check(written_keys == keys, "menu does not add or rename persisted setting keys")
	_check(stored["title_theme"] == "coastal" and stored["battle_theme"] == "neon" and stored["music_vol"] == 60 and stored["ambience_vol"] == 23 and stored["clock"] == "day" and not stored["weather"], "title/story changes survive reload and untouched old values remain")
	_opts = _main.call("open_settings")
	for t in SettingsScreen.TABS.size():
		_opts.tab = t
		for i: int in SettingsScreen.TAB_ROWS[t]:
			_opts.index = i
			var row: Array = SettingsScreen.ROWS[i]
			if row[2] in ["open", "reset", "export", "import"]:   # actions, not stored settings
				continue
			var name: String = row[0]
			var before: Variant = _s()[name]
			_opts.call("_change", -1 if row[2] == "vol" and int(before) == 100 else 1, true)
			var saved: Dictionary = SaveGame.load_file(_save, _main.get("content"))["progress"]["settings"]
			_check(_s()[name] != before and saved.get(name) == _s()[name], "each tab writes its original setting: " + name)
	_opts.close()
	_main.queue_free()
	await _frames(2)
	for path in [_save, _save + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await _graphics()
	print("SETTINGS RESULT checks=", _checks, " failures=", _fails)
	quit(0 if _fails == 0 else 1)


## Options > Graphics: an old save with Low effects on opens as Balanced; Performance draws the game at
## 640x360 and keeps fewer effects; Quality goes back to sharp drawing; the choice is saved.
func _graphics() -> void:
	var path := "user://settings-graphics-%d.json" % OS.get_process_id()
	_check(SaveGame.save_file(path, {"settings": {"low_effects": true}}) == "", "write an old save with Low effects on")
	var m: Control = BOOT.instantiate()
	m.set("save_path", path)
	root.add_child(m)
	await _frames(5)
	var s: Dictionary = m.get("settings")
	_check(s["graphics"] == "balanced" and bool(s["low_effects"]), "an old save with Low effects on opens as Graphics: Balanced")
	var opts: SettingsScreen = m.call("open_settings")
	await _frames(2)
	opts.index = SettingsScreen.ROWS.find(SettingsScreen.ROWS.filter(func(r): return r[0] == "graphics")[0])
	opts.call("_change", 1, false)   # Balanced -> Performance
	await _frames(2)
	_check(s["graphics"] == "performance" and bool(s["low_effects"]), "Performance keeps fewer effects")
	_check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT, "Performance draws the game at its pixel size")
	var saved: Dictionary = SaveGame.load_file(path, m.get("content"))["progress"]["settings"]
	_check(saved.get("graphics") == "performance", "Performance is saved")
	opts.call("_change", -1, false)
	opts.call("_change", -1, false)   # back to Quality
	await _frames(2)
	_check(s["graphics"] == "quality" and not bool(s["low_effects"]), "Quality brings back every effect")
	_check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "Quality draws sharp again")
	opts.close()
	m.queue_free()
	await _frames(2)
	for f in [path, path + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
