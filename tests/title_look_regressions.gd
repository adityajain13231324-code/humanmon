extends SceneTree
## Godot --headless --path <project> --script res://tests/title_look_regressions.gd
## Omit --headless and append -- --capture for game-only captures in user://.

const BOOT := preload("res://scenes/boot/main.tscn")

var _failures := 0
var _checks := 0
var _main: Control
var _save_path: String


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)
	await _frames(3)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("TITLE LOOK ", "PASS " if ok else "FAIL ", what)


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not "--capture" in OS.get_cmdline_user_args():
		return
	await _frames(18)
	var image := root.get_texture().get_image()
	var path := "user://title-look-" + name + ".png"
	if image != null and image.save_png(path) == OK:
		print("TITLE LOOK CAPTURE ", ProjectSettings.globalize_path(path))
	else:
		printerr("Could not capture ", name)


func _boot() -> TitleMenu:
	if is_instance_valid(_main):
		_main.queue_free()
		await _frames(2)
	_main = BOOT.instantiate()
	_main.set("save_path", _save_path)
	root.add_child(_main)
	await _frames(8)
	return _main.get("current") as TitleMenu


func _layout(t: TitleMenu, n: int, x: float) -> bool:
	if t.buttons.size() != n or t.buttons[0].position.x != x:
		return false
	for i in t.buttons.size() - 1:
		var a := t.buttons[i]
		var b := t.buttons[i + 1]
		if a.position.y + a.size.y > b.position.y:
			return false
	return t.buttons[-1].position.y + t.buttons[-1].size.y < 322.0


func _set_in_options(t: TitleMenu, name: String, key: Key, capture: String = "") -> void:
	var back_focus: Button
	for b in t.buttons:
		if b.text == "Options":
			back_focus = b
	_main.call("open_settings", back_focus)
	await _frames(5)
	var options := _main.get("_options_box") as SettingsScreen
	_check(options != null and SettingsScreen.ROWS[0][0] == "music", "Music remains first in Options")
	if options == null:
		return
	var title_row := -1
	for i in SettingsScreen.ROWS.size():
		if SettingsScreen.ROWS[i][0] == "title_theme":
			title_row = i
	_check(title_row >= 0 and SettingsScreen.ROWS[title_row][1] == "Title look", "dedicated Title look row")
	if title_row < 0:
		return
	await _key(KEY_E)
	await _key(KEY_E)
	for i in 2:   # Clock, Weather, Title look
		await _key(KEY_DOWN)
	_check(options.index == title_row and options.tab == 2, "Title look is reachable in the Display tab")
	var back_rect: Rect2 = options.call("_row_rect", SettingsScreen.ROWS.size() - 1)
	_check(SettingsScreen.PANEL.encloses(back_rect) and not back_rect.intersects(SettingsScreen.INFO), "Back fits in the footer without covering the help")
	await _key(key)
	_check(t.look == name and _main.get("current") == t, "setting updates active title in place")
	if capture != "":
		await _capture(capture)
	await _key(KEY_ESCAPE)
	_check(_main.get("_options_box") == null and root.gui_get_focus_owner() == back_focus, "Esc restores title focus on Options")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	AudioServer.set_bus_mute(0, true)
	_save_path = "user://title-look-regression-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var title := await _boot()
	_check(title != null and title.look == "classic", "new save defaults to Classic")
	if title == null:
		quit(1)
		return
	_check(_layout(title, 7, 220.0), "seven choices centered with nonoverlapping click targets")
	_check(root.gui_get_focus_owner() == title.buttons[0] and title.buttons[0].text == "Play Story", "new story receives first focus")
	await _capture("classic-fresh")
	await _key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == title.buttons[1] and title.buttons[1].text == "Multiplayer", "Down reaches Multiplayer")
	await _key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == title.buttons[2] and title.buttons[2].text == "Custom Hero", "Down reaches Custom Hero")
	await _key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == title.buttons[3] and title.buttons[3].text == "Test Arena", "Down again reaches Test Arena")
	await _key(KEY_ENTER)
	_check(str((_main.get("current") as Control).name) == "Arena", "Enter opens Test Arena")
	_main.call("show_launch")
	await _frames(5)
	title = _main.get("current") as TitleMenu
	await _set_in_options(title, "coastal", KEY_RIGHT, "options")
	_check(_layout(title, 7, 32.0), "coastal fresh choices remain left-aligned")
	title.buttons[0].grab_focus()
	await _capture("coastal-fresh")
	var settings := _main.get("settings") as Dictionary
	_check(settings["battle_theme"] == "classic", "title look does not change battle look")
	title = await _boot()
	_check(title.look == "coastal", "coastal selection survives a save and restart")
	var progress := _main.get("progress") as Dictionary
	progress["story"] = Story.new_story("Ava")
	_main.call("show_launch")
	await _frames(5)
	title = _main.get("current") as TitleMenu
	_check(_layout(title, 9, 32.0) and title.buttons[0].text == "Continue Story", "coastal Continue and New Story fit")
	await _capture("coastal-continue")
	await _set_in_options(title, "classic", KEY_LEFT)
	_check(_layout(title, 9, 220.0) and title.buttons[0].text == "Continue Story", "classic Continue and New Story fit")
	title.buttons[0].grab_focus()
	await _capture("classic-continue")
	title = await _boot()
	_check(title.look == "classic" and _layout(title, 9, 220.0), "classic selection and story survive a restart")
	var old := {"settings": {"battle_theme": "neon"}}
	_check(SaveGame.save_file(_save_path, old) == "", "write disposable old-schema fixture")
	title = await _boot()
	_check(title.look == "classic" and (_main.get("settings") as Dictionary)["battle_theme"] == "neon", "legacy settings keep their battle look and default title to Classic")
	old["settings"]["title_theme"] = ["bad"]
	_check(SaveGame.save_file(_save_path, old) == "", "write disposable invalid-setting fixture")
	title = await _boot()
	_check(title.look == "classic", "invalid title setting falls back to Classic")
	_main.queue_free()
	await _frames(2)
	for path in [_save_path, _save_path + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("TITLE LOOK RESULT checks=", _checks, " failures=", _failures)
	quit(0 if _failures == 0 else 1)
