extends SceneTree
## Run from the project: godot --path . --script res://tests/grass_audio_test.gd
## Windowed: measures the real game mix too. Headless: checks routing and settings only.

var failures := 0
var checks := 0
var main: Control
var world: OverworldScreen
var step_players: Dictionary

func _init() -> void:
	call_deferred("_run")

func expect(value: bool, what: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + what)

func send_key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func wait_frames(n: int) -> void:
	for i in n:
		await process_frame

func is_grass(terrain: String) -> bool:
	return not terrain in ["=", "#", ":", "+", "i"]

func find_route() -> Dictionary:
	for y in range(1, world.map.height - 1):
		for x in range(1, world.map.width - 1):
			var cell := Vector2i(x, y)
			for key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
				var delta: Vector2i = {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}[key]
				var open := true
				for i in 4:
					var p := cell + i * delta
					if world.map.is_blocked(p) or not world.map.warp_at(p).is_empty() or world.call("_occupant", p) != null:
						open = false
						break
				if open and is_grass(world.map.terrain_at(cell + delta)) and is_grass(world.map.terrain_at(cell + 2 * delta)):
					if world.map.terrain_at(cell + 3 * delta) in ["=", "#"]:
						return {"start": cell, "delta": delta, "key": key}
	return {}

func playing_step_count() -> int:
	var count := 0
	for name in step_players:
		if str(name).begins_with("step_") and step_players[name].playing:
			count += 1
	return count

func use_route(route: Dictionary, running: bool) -> void:
	var start: Vector2i = route["start"]
	var delta: Vector2i = route["delta"]
	var move_key: Key = route["key"]
	world.player.place(start)
	main.get("sfx_log").clear()
	if running:
		send_key(KEY_SHIFT, true)
		send_key(KEY_SHIFT, false)
	var usable := true
	for i in range(1, 4):
		send_key(move_key, true)
		await wait_frames(2)
		usable = usable and world.player.moving
		var movement_ticks: int = world.player.get("_walk_ticks")
		expect(movement_ticks == (OverworldScreen.RUN_TICKS if running else OverworldScreen.WALK_TICKS), "route used the requested movement cadence")
		send_key(move_key, false)
		# Walking runs on real time (Actor.TICK), so wait by the clock: a headless run can show 24 frames before one tile ends.
		var until := Time.get_ticks_msec() + 1000
		while world.player.moving and Time.get_ticks_msec() < until:
			await process_frame
		expect(world.player.cell == start + delta * i, "completed the expected tile, including the surface switch")
		expect(playing_step_count() <= 1, "the movement did not layer two footsteps")
	if running:
		send_key(KEY_SHIFT, true)
		send_key(KEY_SHIFT, false)
	expect(usable, "the character entered movement on all three tiles")
	var steps: Array = main.get("sfx_log").filter(func(n): return str(n).begins_with("step_"))
	expect(steps.size() == 3, "exactly three footsteps came from movement")
	if steps.size() == 3:
		expect(steps[0].begins_with("step_grass_") and steps[1].begins_with("step_grass_") and steps[0] != steps[1], "grass variants alternate")
		expect(steps[2].begins_with("step_path_"), "the next destination on stone plays the stone step")
	print("GRASS_ROUTE ", "run" if running else "walk", " ", steps)
	await create_timer(.18).timeout

func _run() -> void:
	var scene: PackedScene = load("res://scenes/boot/main.tscn")
	main = scene.instantiate()
	main.set("save_path", "user://grass_check_%s.json" % Crypto.new().generate_random_bytes(8).hex_encode())
	main.set("wild_spawns", false)
	var settings: Dictionary = main.get("settings")
	settings["music"] = false
	settings["ambience_vol"] = 0
	root.add_child(main)
	await process_frame
	var progress: Dictionary = main.get("progress")
	var story = Story.new_story("Steps")
	Story.set_flag(story, "start_thought")
	progress["story"] = story
	main.call("show_overworld")
	await create_timer(.55).timeout
	world = main.get("current")
	step_players = main.get("_sfx")
	expect(world != null and world.player != null, "the real Hopewell scene loaded")
	if world == null or world.player == null:
		quit(1)
		return
	var grass_a: AudioStreamPlayer = step_players.get("step_grass_1")
	var grass_b: AudioStreamPlayer = step_players.get("step_grass_2")
	var stone: AudioStreamPlayer = step_players.get("step_path_1")
	expect(grass_a != null and grass_b != null and stone != null, "all terrain players are loaded")
	if grass_a == null or grass_b == null or stone == null:
		quit(1)
		return
	var own := func(st: AudioStream, n: String) -> bool: return st.resource_path.ends_with("/%s.wav" % n) or st.resource_path.ends_with("/gemini/%s.ogg" % n)
	expect(own.call(grass_a.stream, "step_grass_1") and own.call(grass_b.stream, "step_grass_2"), "grass plays the new separate clips (built-in or the owner's own), not the GBA alias")
	expect(grass_a.stream.resource_path != stone.stream.resource_path, "grass and stone load different source audio")
	expect(grass_a.stream.get_length() > .088 and grass_a.stream.get_length() < .098 and grass_b.stream.get_length() < .098, "grass clip length is about 92ms, below the fastest running step interval")
	expect(is_equal_approx(grass_a.volume_db, float(main.call("sfx_db", "step_grass_1")) + float(main.call("vol_slider_db", 80))), "grass still honors the normal SFX volume setting")
	var route := find_route()
	expect(not route.is_empty(), "Hopewell has an unoccupied grass-to-stone test route")
	if route.is_empty():
		quit(1)
		return

	var recorder: AudioEffectRecord
	if DisplayServer.get_name() != "headless":
		recorder = AudioEffectRecord.new()
		recorder.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(0, recorder)
		recorder.set_recording_active(true)
	await use_route(route, false)
	await use_route(route, true)
	if recorder != null:
		recorder.set_recording_active(false)
		var result := recorder.get_recording()
		expect(result != null and result.get_length() > 1.5, "the game mixer returned a real capture")
		if result != null:
			var bytes := result.data
			var peak := 0
			for i in range(0, bytes.size() - 1, 8):
				peak = maxi(peak, absi(bytes.decode_s16(i)))
			expect(peak > 800 and peak < 32767, "the captured footsteps are audible in the game mix without sample clipping")
			print("GRASS_MIX seconds=", result.get_length(), " peak=", peak, " device=", AudioServer.output_device)
			if "--capture-grass" in OS.get_cmdline_user_args():
				expect(result.save_to_wav("user://grass_check_mix.wav") == OK, "the game-only recording was saved")
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)

	# Simulated same-frame catch-up and a quick surface transition cannot stack voices.
	main.call("sfx", "step_grass_1")
	main.call("sfx", "step_grass_2")
	expect(not grass_a.playing and grass_b.playing and playing_step_count() == 1, "only the newest grass footstep plays")
	main.call("sfx", "step_path_1")
	expect(not grass_b.playing and stone.playing and playing_step_count() == 1, "stone replaces the previous grass footstep")
	await create_timer(stone.stream.get_length() + .10).timeout
	settings["sound"] = false
	main.call("sfx", "step_grass_1")
	expect(playing_step_count() == 0, "muted sound setting suppresses the grass step")
	settings["sfx_vol"] = 20
	main.call("apply_settings")
	expect(is_equal_approx(grass_a.volume_db, float(main.call("sfx_db", "step_grass_1")) + float(main.call("vol_slider_db", 20))), "grass volume responds to SFX volume changes")
	print("GRASS AUDIO: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
