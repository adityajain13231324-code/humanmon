extends SceneTree
## Checks real keyboard/controller events through title, field, pause and modal UI, plus actual audio state.
const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(why)


func frame() -> void:
	await process_frame
	await process_frame


func button(id: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = id
	event.device = 0
	for pressed in [true, false]:
		event.pressed = pressed
		root.push_input(event)


func axis(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	root.push_input(event)


func f11() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F11
	event.pressed = true
	root.push_input(event)


func field_qa() -> void:
	var title := main.get("current") as TitleMenu
	var before := root.gui_get_focus_owner()
	button(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() in title.buttons and root.gui_get_focus_owner() != before, "D-pad moves real title focus")
	main.call("show_story_intro")
	await frame()
	var intro: Control = main.get("current")
	button(JOY_BUTTON_A)
	await frame()
	check((intro.get("dialog") as DialogueBox).active, "A submits the default name without a keyboard")
	var story := Story.new_story("Controls QA")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.give_starter(story, "iron_man")
	main.get("progress")["story"] = story
	main.call("show_overworld")
	await create_timer(0.60).timeout
	var w := main.get("current") as OverworldScreen
	check(w != null and not w.busy, "Field was ready")
	if w == null or w.busy:
		return
	w.set_process(false)
	var start := Vector2i(29, 5)
	w.player.place(start)
	button(JOY_BUTTON_DPAD_UP)
	check(w.player.frame_walk and w.player.cell == start + Vector2i.UP, "D-pad movement starts immediately")
	w.call("_advance_player", 30)
	check(not w.player.moving and w.player.cell == start + Vector2i.UP, "D-pad tap does not auto-repeat after release")
	button(JOY_BUTTON_X)
	check(w.call("_running"), "Controller X toggles run")
	button(JOY_BUTTON_X)
	check(not w.call("_running"), "Controller X toggles back to walk")
	axis(0.2)
	check(not w.player.moving, "Stick deadzone ignores drift")
	axis(0.9)
	check(w.player.moving and w.player.cell == start, "Stick starts movement immediately")
	button(JOY_BUTTON_START)
	w.call("_advance_player", 30)
	await frame()
	check(w.menu != null and w.menu.page == "main", "Start opens pause on the tile boundary")
	if w.menu == null:
		return
	for _i in PauseMenu.ITEMS.find("BAG"):
		button(JOY_BUTTON_DPAD_DOWN)
	button(JOY_BUTTON_A)
	await frame()
	check(w.menu != null and w.menu.page == "bag", "D-pad and A open the Bag")
	button(JOY_BUTTON_B)
	await frame()
	check(w.menu != null and w.menu.page == "main", "Controller B returns to pause menu")
	var prior := bool(main.get("settings")["fullscreen"])
	f11()
	check(bool(main.get("settings")["fullscreen"]) != prior, "Physical F11 still reaches fullscreen handling through pause")
	f11()
	button(JOY_BUTTON_START)
	await frame()
	check(w.menu == null and not w.busy, "Start dismisses pause")
	axis(0.85)
	check(not w.player.moving, "Stick held through pause cannot move until recentered")
	axis(0.0)
	axis(-0.9)
	check(w.player.moving and w.player.cell == start + Vector2i.UP, "A fresh stick deflection restores movement")
	axis(0.0)
	main.call("show_launch")
	await frame()


func audio_qa() -> void:
	var st: Dictionary = main.get("settings")
	main.call("ambience", "qa", "birds_day", -12.0)
	var p: AudioStreamPlayer = main.get("_amb")["qa"]
	var first: Tween = main.get("_amb_tweens")["qa"]
	main.call("ambience", "qa", "birds_day", -12.0)
	check(first == main.get("_amb_tweens")["qa"], "Repeating the same ambience does not restart the gain ramp")
	main.call("ambience", "qa", "", 0.0)
	var stopping: Tween = main.get("_amb_tweens")["qa"]
	main.call("ambience", "qa", "", 0.0)
	check(not first.is_valid() and stopping == main.get("_amb_tweens")["qa"], "Silence coalesces into one stop ramp")
	main.call("ambience", "qa", "route1_stream_wind", -18.0)
	var next: Tween = main.get("_amb_tweens")["qa"]
	check(not stopping.is_valid() and p.playing and p.stream.resource_path.ends_with("route1_stream_wind.wav"), "Warping back cancels the stale stop and starts the correct stream")
	await create_timer(1.55).timeout
	check(p.playing and is_equal_approx(p.volume_db, -18.0 + float(main.call("vol_slider_db", int(st["ambience_vol"])))), "Replacement fades to the requested gain and stays playing")
	st["ambience_vol"] = 40
	main.call("apply_settings")
	check(not next.is_valid() and float(main.get("_amb_targets")["qa"]) < -25.0, "Slider supersedes the original gain target")
	st["sound"] = false
	main.call("apply_settings")
	check(not p.playing and not main.get("_amb_tweens").has("qa"), "Mute stops current audio and cancels fades immediately")
	st["sound"] = true
	main.call("ambience", "qa", "birds_day", -12.0, true)
	check(p.playing, "Unmuting allows ambience to restart")
	main.call("music", "route1_windbreak_trail", 0.4)
	st["music"] = false
	main.call("apply_settings")
	var mp: AudioStreamPlayer = main.get("_music")
	check(not mp.playing and main.get("music_now") == "route1_windbreak_trail", "Music-in-transition mutes while preserving scene track")
	st["music"] = true
	main.call("apply_settings")
	check(mp.playing and mp.stream.resource_path.ends_with("route1_windbreak_trail.ogg"), "Music resumes the new scene, not the old one")
	if main.call("jingle", "item_jingle"):
		var duck: Tween = main.get("_duck_tween")
		main.call("music", "kogane_crossing", 0.15)
		check(duck == null or not duck.is_valid(), "Track transition cancels stale jingle ducking")
	main.call("ambience_stop")
	main.call("music", "")
	await create_timer(0.4).timeout


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://input_audio_qa_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	await frame()
	await field_qa()
	await audio_qa()
	main.queue_free()
	await create_timer(0.25).timeout
	print("INPUT + AUDIO QA: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
