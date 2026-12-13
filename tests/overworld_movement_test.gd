extends SceneTree
## Exercises real input dispatch and the fixed-tick player in a disposable Hopewell save.
## Godot --headless --path . --script res://tests/overworld_movement_test.gd

const KEYS := {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT}
const OTHER_KEYS := {"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D}

var checks := 0
var failures := 0
var world: OverworldScreen
var main: Control


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func send_key(code: Key, down: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.echo = echo
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	send_key(code, true)
	send_key(code, false)


func find_bend() -> Dictionary:
	for y in range(1, world.map.height - 1):
		for x in range(1, world.map.width - 1):
			var start := Vector2i(x, y)
			if not clear_cell(start):
				continue
			for first: String in KEYS.keys():
				var one: Vector2i = start + TownMap.DIRS[first]
				if not clear_cell(one):
					continue
				for turn: String in KEYS.keys():
					var a: Vector2i = TownMap.DIRS[first]
					var b: Vector2i = TownMap.DIRS[turn]
					if a.x * b.x + a.y * b.y == 0 and clear_cell(one + b):
						return {"start": start, "one": one, "two": one + b, "first": first, "turn": turn}
	return {}


func clear_cell(c: Vector2i) -> bool:
	return not world.map.is_blocked(c) and world.map.warp_at(c).is_empty() and world.call("_occupant", c) == null


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://movement_check_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := Story.new_story("Steps")
	Story.set_flag(story, "start_thought")
	main.get("progress")["story"] = story
	main.call("show_overworld")
	await create_timer(.45).timeout
	world = main.get("current")
	check(world != null and world.player != null and not world.busy, "Hopewell is ready for input")
	if world == null or world.player == null or world.busy:
		quit(1)
		return
	var route := find_bend()
	check(not route.is_empty(), "two clear perpendicular steps exist")
	if route.is_empty():
		quit(1)
		return
	world.set_process(false)
	var start: Vector2i = route["start"]
	var one: Vector2i = route["one"]
	var two: Vector2i = route["two"]
	var first: String = route["first"]
	var turn: String = route["turn"]
	var first_key: Key = KEYS[first]
	var turn_key: Key = KEYS[turn]
	world.player.place(start)
	var px := world.player.position
	tap(first_key)
	Input.flush_buffered_events()
	check(world.player.frame_walk and world.player.cell == one and world.player.position.distance_to(px) == roundf(32.0 / OverworldScreen.WALK_TICKS), "a same-frame tap moves one tick of the walk immediately, before the game loop")
	world.call("_advance_player", OverworldScreen.WALK_TICKS - 4)   # three ticks before the tile ends
	tap(turn_key)
	Input.flush_buffered_events()
	check(world.get("_queued_turn") == turn and world.player.facing == first, "a late released corner tap buffers without interrupting its tile")
	world.call("_advance_player", 3)
	check(world.player.cell == two and world.player.facing == turn and world.player.position == Actor.feet(one), "queued turn starts perpendicular on the same tile boundary")
	world.call("_advance_player", 16)
	check(world.player.cell == two and not world.player.moving, "released taps stop at their destination, with no extra tile")

	world.player.place(start)
	send_key(first_key, true)
	send_key(OTHER_KEYS[first], true)
	send_key(first_key, false)
	check(world.call("_held_dir") == first, "alternate physical binding remains held independently")
	send_key(turn_key, true)
	check(world.call("_held_dir") == turn, "the most recently pressed direction wins")
	send_key(turn_key, false)
	check(world.call("_held_dir") == first, "releasing the leading direction falls back to the held key")
	send_key(OTHER_KEYS[first], false)
	world.call("_suspend_movement")
	world.player.place(start)

	tap(KEY_SHIFT)
	check(world.call("_running"), "Shift stays on after release")
	send_key(KEY_SHIFT, true, true)
	check(world.call("_running"), "Shift key repeat does not toggle again")
	send_key(KEY_SHIFT, false)
	px = world.player.position
	tap(first_key)
	check(world.player.position.distance_to(px) == roundf(32.0 / OverworldScreen.RUN_TICKS) and world.player.get("_walk_ticks") == OverworldScreen.RUN_TICKS, "running starts instantly at the run pace")
	world.call("_advance_player", 7)
	tap(KEY_SHIFT)
	check(not world.call("_running"), "a second Shift tap returns to walk")
	tap(KEY_X)
	check(not world.call("_running"), "the cancel key no longer doubles as sprint")

	world.dialog.say(["Movement is blocked here."])
	px = world.player.position
	tap(first_key)
	tap(KEY_SHIFT)
	check(world.player.position == px and not world.call("_running"), "direction and Shift presses do not leak through dialogue")
	world.dialog.abort()

	await frames(2)
	tap(KEY_ESCAPE)
	await frames(2)
	check(world.menu != null, "Escape opens the town menu")
	send_key(first_key, true)
	tap(KEY_SHIFT)
	world.call("_process", 0.0)
	await frames(2)
	check(not world.call("_running"), "Shift does not toggle in the menu")
	tap(KEY_X)
	await frames(2)
	world.call("_advance_player", 3)
	check(world.menu == null and world.player.position == px, "a key held through the menu does not auto-walk")
	send_key(first_key, false)
	world.call("_process", 0.0)

	Input.action_press("ui_" + turn)
	world.call("_advance_player", 2)
	check(world.player.frame_walk and world.player.facing == turn, "programmatic held movement remains supported")
	Input.action_release("ui_" + turn)
	world.call("_advance_player", 20)

	# Options > Running = Hold: run only while the run key is held, like FireRed.
	var settings: Dictionary = main.get("settings")
	settings["run_style"] = "hold"
	world.session["run_mode"] = false
	tap(KEY_SHIFT)
	check(not world.call("_running") and not bool(world.session.get("run_mode", false)), "hold mode: a Shift tap does not latch running")
	Input.action_press("field_run")
	check(world.call("_running"), "hold mode: running while the run key is held")
	Input.action_release("field_run")
	check(not world.call("_running"), "hold mode: letting go walks again")
	settings["run_style"] = "toggle"

	var log: Array = main.get("sfx_log")
	for obstacle: Array in [
		["house wall", Vector2i(7, 19), "up", false],
		["town prop", Vector2i(12, 23), "up", false],
		["standing NPC", Vector2i(10, 20), "up", true],
	]:
		var origin: Vector2i = obstacle[1]
		var direction: String = obstacle[2]
		var target: Vector2i = origin + TownMap.DIRS[direction]
		var occupied: bool = world.call("_occupant", target) != null
		check(clear_cell(origin), "can stand beside %s" % obstacle[0])
		check(occupied if obstacle[3] else world.map.is_blocked(target), "%s is a real obstacle" % obstacle[0])
		world.player.place(origin)
		world.call("_suspend_movement")
		log.clear()
		send_key(KEYS[direction], true)
		world.call("_advance_player", 20)
		send_key(KEYS[direction], false)
		check(world.player.cell == origin and world.player.facing == direction and log.is_empty(), "%s blocks movement silently while the key is held" % obstacle[0])

	world.call("_suspend_movement")
	world.player.place(start)
	log.clear()
	tap(first_key)
	world.call("_advance_player", 20)
	check(log.size() == 1 and str(log[0]).begins_with("step_"), "an unobstructed tile still plays its footstep")

	world.call("_suspend_movement")
	var hud := world.hud
	hud.set_process(false)
	world.player.moving = true
	hud.call("_process", 0.25)
	check(is_equal_approx(float(hud.get("_alpha")), 0.35), "clock dims to 35 percent while walking")
	world.player.moving = false
	hud.call("_process", 0.6)
	check(is_equal_approx(float(hud.get("_alpha")), 0.35), "clock stays dim until standing for a second")
	hud.call("_process", 0.45)
	check(is_equal_approx(float(hud.get("_alpha")), 1.0), "clock returns after standing still")
	settings["hud"] = false
	hud.call("_process", 0.25)
	check(is_zero_approx(float(hud.get("_alpha"))), "Clock on screen still fully hides the HUD")
	settings["hud"] = true

	world.player.place(start)
	world.get("_route_pickup_index")[start] = {"id": "toast_fixture", "item": "small_potion"}
	await world.call("_take_route_pickup", start)
	var notice: Control = main.get("_toast_overlay")
	check(Story.has(story, "pickup_toast_fixture") and str(notice.get("message")) == "Got Small Potion", "real pickup saves and shows an item notice")
	await create_timer(1.65).timeout
	check(str(notice.get("message")).is_empty(), "the pickup notice dismisses itself")

	world.player.place(Vector2i(8, 19))
	log.clear()
	tap(KEY_UP)
	check(log.has("door") and not log.has("bump"), "entering the house still plays the door cue")
	print("OVERWORLD MOVEMENT: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
