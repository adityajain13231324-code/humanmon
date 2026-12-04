extends Node
## Focused regression coverage for Story Mode and overworld input/visual settings.
## Run: Godot --headless --path . res://tests/overworld_regressions.tscn

var checks := 0
var failures := 0
var main: Control
var save_path := "user://overworld_regressions_%d.json" % OS.get_process_id()


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", save_path)
	main.set("wild_spawns", false)
	add_child(main)
	await _run()
	for ext in ["", ".bak", ".tmp"]:
		var path: String = save_path + str(ext)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("OVERWORLD REGRESSIONS: %d checks, %d failures" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await frames(1)
	await frames(2)


func seconds_of_ticks(fps: int) -> int:
	var acc := 0.0
	var ticks := 0
	for i in fps:
		var split := Actor.take_ticks(acc + 1.0 / fps)
		acc = split.y
		ticks += int(split.x)
	return ticks


func _run() -> void:
	expect(seconds_of_ticks(24) == 60, "24 FPS still advances a second of movement")
	expect(seconds_of_ticks(60) == 60, "60 FPS still advances a second of movement")
	expect(Actor.take_ticks(0.5).x == Actor.MAX_FRAME_TICKS, "long hitch has a bounded catch-up")

	main.call("show_story_intro")
	await frames(3)
	var intro := main.get("current") as StoryIntro
	expect(intro != null, "launch -> story name form")
	if intro == null:
		return
	intro.call("_on_name", "Ava")
	await frames(3)
	expect(intro.dialog.active, "name confirmation opened")
	await key(KEY_ESCAPE)
	expect(main.get("current") == intro and not intro.dialog.active and intro.get("_name_panel").visible,
		"Esc cancels name confirmation back to the editable form")
	await key(KEY_ESCAPE)
	expect(main.get("current") != intro and not main.get("current") is StoryIntro, "Esc from the name form returns to title")

	main.call("show_story_intro")
	await frames(3)
	intro = main.get("current") as StoryIntro
	intro.call("_on_name", "Ava")
	await frames(3)
	await key(KEY_Z)
	expect(bool(intro.get("_in_cutscene")), "confirming starts the opening sequence")
	await key(KEY_ESCAPE)
	await frames(5)
	var ow := main.get("current") as OverworldScreen
	expect(ow != null and ow.story.get("name") == "Ava", "Esc skips the intro to the correct story save")
	if ow == null:
		return

	for i in 120:
		if ow.dialog.active:
			await key(KEY_Z)
		if not ow.busy:
			break
		await frames(1)
	expect(not ow.busy and ow.player != null, "Hopewell has finished entering")
	if ow.busy or ow.player == null:
		return
	ow.set_process(false)
	var first := ""
	for d in TownMap.DIRS:
		var next: Vector2i = ow.player.cell + TownMap.DIRS[d]
		if not ow.map.is_blocked(next) and ow.map.warp_at(next).is_empty() and ow.call("_occupant", next) == null:
			first = d
			break
	expect(first != "", "test has a clear neighboring tile")
	if first == "":
		return
	ow.call("_try_step", first)
	var goal := ow.player.cell
	ow.call("_advance_player", 4)
	await key(KEY_ESCAPE)
	expect(bool(ow.get("_pause_requested")) and ow.menu == null, "Esc is buffered while the player finishes the tile")
	ow.set("_queued_turn", first)
	ow.call("_advance_player", 16)
	expect(ow.menu != null and not ow.player.moving and ow.player.cell == goal,
		"queued pause opens after the tile, before chaining the next step")
	expect(ow.get("_queued_turn") == "" and not bool(ow.get("_pause_requested")),
		"pause and direction queue clear after opening")
	if ow.menu != null:
		var last: Rect2 = ow.menu.call("_item_rect", PauseMenu.ITEMS.size() - 1)
		# The menu opens animated, so only compare the fixed vertical geometry.
		expect(last.end.y <= PauseMenu.LIST.end.y - 6.0, "CLOSE row and subtitle have bottom padding")
		await key(KEY_ESCAPE)

	var settings: Dictionary = main.get("settings")
	settings["reduced_motion"] = true
	var cue_log: Array = main.get("sfx_log")
	cue_log.clear()
	ow.call("_encounter_transition", ow.player, Color.WHITE, 2, 0.9)
	expect(cue_log.has("alert") and not cue_log.has("encounter"), "alert plays by itself when the bubble appears")
	var bright := false
	for i in 84:
		var flash: Color = ow.get("_flash").color
		bright = bright or (flash.a > 0.01 and maxf(flash.r, maxf(flash.g, flash.b)) > 0.1)
		await frames(1)
	expect(cue_log.has("encounter"), "encounter sting plays at the transition")
	expect(not bright and ow.get("_flash").color.a > 0.95, "Reduced Motion uses a dark fade with no bright pulses")
	var effects: Dictionary = main.get("_sfx")
	var step_a: AudioStream = (effects["step_grass_1"] as AudioStreamPlayer).stream
	var step_b: AudioStream = (effects["step_grass_2"] as AudioStreamPlayer).stream
	expect(step_a != step_b and step_a.get_length() < 0.1 and step_b.get_length() < 0.1,
		"running on grass alternates two clips shorter than 100 ms")
