extends SceneTree
## Cute sound effects (assets/sfx/cute/, ElevenLabs, tools/make_cute_sfx.py): OPTIONS > SOUND > Sound style picks
## Cute (the default) or Classic, switching needs no restart, each cute sound has its own level from
## tools/level_sfx.py, and the Sound volume slider scales them exactly like every other effect.
## godot --headless --path . -s tests/cute_sfx_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const CUTE := ["menu_move", "menu_select", "menu_back", "menu_open", "menu_close", "error", "text_blip", "item_get",
	"coin", "save", "heal", "level_up", "catch_sting", "alert", "toggle_on", "toggle_off", "bag_open"]

var main: Control
var checks := 0
var failures := 0
var file := "user://cute_sfx_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func stream_path(n: String) -> String:
	var sfx: Dictionary = main.get("_sfx")
	if not sfx.has(n):
		return ""
	return str(((sfx[n] as AudioStreamPlayer).stream as Resource).resource_path)


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	var levels: Dictionary = main.get("sfx_levels")

	# 1. Cute is the default, and every cute sound has a file, a level and is the one that plays.
	check(str(main.call("sfx_style")) == "cute", "the default Sound style is Cute")
	for n: String in CUTE:
		var path := "res://assets/sfx/cute/%s.wav" % n
		check(ResourceLoader.exists(path), "%s: the cute file is in" % n)
		check(levels.has("cute/" + n), "%s: level_sfx.py gave the cute file a level" % n)
		check(stream_path(n) == path, "%s: Cute plays the cute file (heard %s)" % [n, stream_path(n)])
		check(is_equal_approx(float(main.call("sfx_db", n)), float(levels.get("cute/" + n, 99.0))),
			"%s: the cute file uses its own level" % n)
		var st := load(path) as AudioStreamWAV
		check(st != null and st.get_length() > 0.03 and st.get_length() < 1.3, "%s: the sound is short (%.2f s)" % [n, st.get_length() if st else -1.0])
	check(stream_path("menu_move") != "" and float(main.call("sfx_db", "text_blip")) < -5.0, "the typing blip is turned down")
	check(stream_path("hit") != "" and not stream_path("hit").contains("/cute/"), "sounds without a cute version keep their own file")

	# 2. The Sound volume slider works on cute sounds the same way as on all others.
	for vol in [100, 80, 10, 0]:
		settings["sfx_vol"] = vol
		settings["sound"] = true
		main.call("apply_settings")
		for n in ["menu_select", "level_up", "hit"]:
			var p: AudioStreamPlayer = (main.get("_sfx") as Dictionary)[n]
			var want := float(main.call("sfx_db", n)) + float(main.call("vol_slider_db", vol))
			check(absf(p.volume_db - want) < 0.01, "%s at Sound volume %d: %.1f dB (want %.1f)" % [n, vol, p.volume_db, want])
	settings["sfx_vol"] = 10
	main.call("apply_settings")
	check(((main.get("_sfx") as Dictionary)["level_up"] as AudioStreamPlayer).volume_db <= -35.0, "a cute sound at Sound volume 10 is quiet")
	settings["sfx_vol"] = 80

	# 3. Switching to Classic swaps the files back at once, and back again.
	settings["sfx_style"] = "classic"
	main.call("apply_settings")
	for n: String in CUTE:
		check(not stream_path(n).contains("/cute/"), "%s: Classic plays the classic file (heard %s)" % [n, stream_path(n)])
		check(not bool(main.call("is_cute_sfx", n)), "%s: Classic uses the classic level" % n)
	check(stream_path("menu_move").contains("/gba/"), "Classic menu moves use the owner's GBA pack")
	settings["sfx_style"] = "cute"
	main.call("apply_settings")
	check(stream_path("level_up") == "res://assets/sfx/cute/level_up.wav", "back to Cute without a restart")

	# 4. The choice is saved; an unknown value is dropped.
	var clean: Dictionary = SaveGame._clean_settings({"sfx_style": "classic"})
	check(str(clean.get("sfx_style", "")) == "classic", "Sound style Classic is saved")
	clean = SaveGame._clean_settings({"sfx_style": "loud"})
	check(not clean.has("sfx_style"), "an unknown Sound style is not loaded")

	# 5. The option is on the SOUND tab.
	var rows: Array = SettingsScreen.ROWS
	var found := -1
	for i in rows.size():
		if str(rows[i][0]) == "sfx_style":
			found = i
	check(found >= 0 and (SettingsScreen.TAB_ROWS[0] as Array).has(found), "Sound style is on the SOUND tab")
	check(str(rows[rows.size() - 1][2]) == "back", "Back is still the last row")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("cute sfx test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
