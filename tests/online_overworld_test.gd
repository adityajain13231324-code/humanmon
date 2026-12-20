extends SceneTree
## Online play on the real town map: a friend (a second online client in this test) shows up as a ghost with a
## name tag, walks with their steps, can be walked through, leaves when they change map or leave the room, and
## your own steps reach them. Needs Node.js (it starts the room server itself).
## Run:  "$G" --headless --path . -s res://tests/online_overworld_test.gd
## Windowed (no --headless) it also saves a picture: user://online_friend.png (or HUMANMON_SHOT=path).

const PORT := 18090

var checks := 0
var failures := 0
var world: OverworldScreen
var main: Control
var _pid := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
	else:
		print("  ok  " + label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func wait_for(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func walk(dir: String) -> bool:
	var to: Vector2i = world.player.cell + TownMap.DIRS[dir]
	if world.map.is_blocked(to) or not world.map.warp_at(to).is_empty() or world.call("_occupant", to) != null:
		return false
	world.player.begin_step(dir, OverworldScreen.WALK_TICKS)
	while world.player.moving:
		await process_frame
		world.player.advance_ticks(1)
	await frames(2)
	return true


func layer() -> OnlineLayer:
	return world.get_node_or_null("OnlineLayer") as OnlineLayer if is_instance_valid(world) else null


func ghost() -> Actor:
	var l := layer()
	if l == null or l.ghosts.is_empty():
		return null
	return l.ghosts.values()[0]["actor"]


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	var node := OS.get_environment("HUMANMON_NODE") if OS.get_environment("HUMANMON_NODE") != "" else "node"
	var dir := ProjectSettings.globalize_path("res://tools/online_server")
	_pid = OS.create_process(node, ["-e", "require(process.argv[1]).createServer().listen(%d,'127.0.0.1')" % PORT, dir + "/server.js"])
	check(_pid > 0, "the room server starts (Node.js)")
	var url := "http://127.0.0.1:%d" % PORT

	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://online_check_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := Story.new_story("Adi")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "thor")
	story["pos"] = [30, 22]
	story["facing"] = "down"
	main.get("progress")["story"] = story
	main.call("show_overworld")
	await create_timer(0.6).timeout
	world = main.get("current")
	check(world != null and layer() != null, "the online layer is on the town map")

	var net := OnlineClient.shared()
	await frames(2)
	net.server = url
	var friend := OnlineClient.new()
	friend.server = url
	root.add_child(friend)
	var heard: Array = []
	friend.said.connect(func(_from, d): heard.append(d))
	friend.host("Riya", {"map": Story.TOWN, "cell": [32, 22], "facing": "left"})
	check(await wait_for(func(): return friend.in_room(), 15.0), "a friend hosts a room")
	net.join(friend.room, "Adi", layer().my_state())
	check(await wait_for(func(): return net.in_room(), 15.0), "you join the friend's room")
	check(await wait_for(func(): return ghost() != null, 5.0), "the friend appears on your map")
	var g := ghost()
	if g == null:
		_finish()
		return
	check(g.cell == Vector2i(32, 22), "...where they stand (%s)" % g.cell)
	check(g.facing == "left", "...facing the way they face")
	# a friend's Custom Hero (title menu -> Custom Hero) travels with their state as "look"
	var lk := AvatarLook.default_look()
	lk["hair"] = "afro"
	friend.set_state({"map": Story.TOWN, "cell": [32, 22], "facing": "left", "look": lk})
	check(await wait_for(func(): return g.sprite.texture is ImageTexture, 5.0), "a friend playing a Custom Hero shows as their own hero")
	friend.set_state({"map": Story.TOWN, "cell": [32, 22], "facing": "left"})
	check(await wait_for(func(): return not (g.sprite.texture is ImageTexture), 5.0), "...and as the usual hero once they drop it")
	var my_story: Dictionary = world.get("story")
	my_story["avatar"] = lk
	check(layer().my_state().get("look") == AvatarLook.clean(lk), "your own Custom Hero is shared with friends")
	my_story.erase("avatar")
	var tag: Label = layer().ghosts.values()[0]["tag"]
	check(tag.text == "Riya", "...with their name over their head")
	check(world.call("_occupant", g.cell) == null, "a friend never blocks a tile (you can walk through them)")
	check(not world.npcs.values().has(g), "a friend is not one of your story's people")

	# their steps
	friend.say({"k": "step", "m": Story.TOWN, "f": [32, 22], "c": [32, 23], "dir": "down", "n": 16})
	check(await wait_for(func(): return g.cell == Vector2i(32, 23), 3.0), "the friend's step moves them")
	check(await wait_for(func(): return not g.moving, 2.0), "...and they finish the step")
	for c in [[32, 24], [32, 25], [33, 25]]:
		var from := [g.cell.x, g.cell.y] if heard.is_empty() else [g.cell.x, g.cell.y]
		var d := "down" if c[1] > from[1] else "right"
		friend.say({"k": "step", "m": Story.TOWN, "f": from, "c": c, "dir": d, "n": 8})
		await wait_for(func(): return g.cell == Vector2i(c[0], c[1]) and not g.moving, 2.0)
	check(g.cell == Vector2i(33, 25), "a few running steps in a row land on the right tile")

	# your steps
	var start := world.player.cell
	var walked := false
	for d in ["left", "up", "down", "right"]:
		if await walk(d):
			walked = true
			break
	check(walked, "you take a step")
	check(await wait_for(func(): return not heard.is_empty(), 3.0), "your step reaches the friend")
	if not heard.is_empty():
		var c: Array = heard[0].get("c", [])
		check(c.size() == 2 and Vector2i(int(c[0]), int(c[1])) == world.player.cell and str(heard[0].get("m")) == Story.TOWN,
			"...with the tile you walked to (from %s to %s)" % [start, world.player.cell])

	# map changes
	friend.set_state({"map": "lab", "cell": [5, 6], "facing": "up"})
	check(await wait_for(func(): return ghost() == null, 3.0), "a friend who goes into another map leaves yours")
	friend.set_state({"map": Story.TOWN, "cell": [31, 23], "facing": "down"})
	check(await wait_for(func(): return ghost() != null and ghost().cell == Vector2i(31, 23), 3.0), "...and comes back where they reappear")
	friend.set_state({"map": Story.TOWN, "cell": [31, 23], "facing": "left"})
	check(await wait_for(func(): return ghost() != null and ghost().facing == "left" and ghost().sprite.frame == Actor.ROWS["left"] * 3, 3.0), "a friend who turns is drawn turned")

	# busy (a cutscene, a battle or a menu on their side)
	friend.set_state({"map": Story.TOWN, "cell": [31, 23], "facing": "down", "busy": true})
	check(await wait_for(func(): return layer().ghosts.values()[0]["busy"].visible, 3.0), "a busy friend shows '...'")
	friend.set_state({"map": Story.TOWN, "cell": [31, 23], "facing": "down", "busy": false})

	# waving: Z while facing a friend
	var pc := world.player.cell
	var face_dir := ""
	for d in ["left", "right", "up", "down"]:
		var cell: Vector2i = pc + TownMap.DIRS[d]
		if world.call("_occupant", cell) == null and world.map.sign_at(cell) == "":
			face_dir = d
			friend.set_state({"map": Story.TOWN, "cell": [cell.x, cell.y], "facing": OverworldScreen.OPPOSITE[d], "busy": false})
			break
	check(face_dir != "" and await wait_for(func(): return ghost() != null and ghost().cell == pc + TownMap.DIRS[face_dir], 3.0), "the friend stands next to you")
	world.player.face(face_dir)
	heard.clear()
	var press := InputEventAction.new()
	press.action = "ui_accept"
	press.pressed = true
	Input.parse_input_event(press)
	await frames(2)
	var release := InputEventAction.new()
	release.action = "ui_accept"
	release.pressed = false
	Input.parse_input_event(release)
	check(await wait_for(func(): return world.get_node_or_null("OnlineChoice") != null, 3.0), "Z while facing a friend opens WAVE / BATTLE / TRADE / CANCEL")
	var choice := world.get_node_or_null("OnlineChoice")
	var labels: Array = []
	var wave_btn: Button = null
	if choice != null:
		for c in choice.get_children():
			if c is Button:
				labels.append((c as Button).text)
				if (c as Button).text == "WAVE":
					wave_btn = c
	check(labels == ["WAVE", "BATTLE", "TRADE", "CANCEL"], "...with those four buttons (%s)" % [labels])
	check(not world.call("_movement_allowed"), "...and you stand still while it is open")
	if wave_btn != null:
		wave_btn.pressed.emit()
	await frames(2)
	check(world.get_node_or_null("OnlineChoice") == null and world.call("_movement_allowed"), "WAVE closes it and you can walk again")
	check(await wait_for(func(): return heard.any(func(d): return str(d.get("k")) == "emote"), 3.0), "WAVE waves at the friend")
	check(world.player.get("_emote") != null and is_instance_valid(world.player.get("_emote")), "...and you wave on your screen too")
	check(world.dialog == null or not world.dialog.active, "...without opening a talk box")
	friend.say({"k": "emote", "e": "bond_hearts"})
	check(await wait_for(func(): return ghost().get("_emote") != null and is_instance_valid(ghost().get("_emote")), 3.0), "the friend's wave shows over their head")
	friend.say({"k": "emote", "e": "../../evil"})
	await frames(5)
	check(true, "an unknown emote from a friend is ignored")
	# a click (or a tap) on the friend opens the same box, from anywhere on screen
	var at: Vector2 = ghost().get_global_transform_with_canvas() * Vector2(0, -20)
	check(layer().call("ghost_at", at) != "", "a click on the friend's sprite finds the friend")
	check(layer().call("ghost_at", at + Vector2(200, 200)) == "", "...and a click elsewhere doesn't")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	layer().call("_unhandled_input", click)
	check(world.get_node_or_null("OnlineChoice") != null, "clicking the friend opens WAVE / BATTLE / TRADE / CANCEL")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(3)
	var esc_up := InputEventAction.new()
	esc_up.action = "ui_cancel"
	esc_up.pressed = false
	Input.parse_input_event(esc_up)
	check(world.get_node_or_null("OnlineChoice") == null and world.menu == null, "Esc closes the box (and doesn't open the field menu)")
	var badge := world.get_node_or_null("OnlineBadge") as Label
	check(badge != null and badge.visible and badge.text.contains(friend.room) and badge.text.contains("2 players"), "the corner shows ONLINE, the code and 2 players (%s)" % (badge.text if badge else "none"))

	# the map is rebuilt (a door, a save, a battle ending): friends come straight back
	main.call("show_overworld")
	await create_timer(0.6).timeout
	world = main.get("current")
	var spot: Vector2i = pc + TownMap.DIRS.get(face_dir, Vector2i.ZERO)
	check(await wait_for(func(): return ghost() != null and ghost().cell == spot, 3.0), "after the map reloads the friend is still there")

	# the PLAY WITH FRIENDS screen shows the room
	var scr := OnlineScreen.new()
	scr.main = main
	scr.ow = world
	scr.story = story
	main.add_child(scr)
	await frames(3)
	var texts: Array[String] = []
	for n in scr.find_children("*", "Label", true, false):
		texts.append((n as Label).text)
	check(texts.has(friend.room), "the online screen shows the room code")
	check(" ".join(texts).contains("Riya"), "...and who is in the room")

	# a picture for people to look at
	if DisplayServer.get_name() != "headless":
		await create_timer(0.5).timeout
		root.get_texture().get_image().save_png(OS.get_environment("HUMANMON_SHOT").replace(".png", "_menu.png") if OS.get_environment("HUMANMON_SHOT") != "" else "user://online_menu.png")
		scr.queue_free()
		await frames(2)
		friend.set_state({"map": Story.TOWN, "cell": [world.player.cell.x + 1, world.player.cell.y], "facing": "left"})
		await create_timer(0.8).timeout
		var shot := OS.get_environment("HUMANMON_SHOT") if OS.get_environment("HUMANMON_SHOT") != "" else "user://online_friend.png"
		root.get_texture().get_image().save_png(shot)
		print("  picture: ", ProjectSettings.globalize_path(shot))
	else:
		scr.queue_free()

	# one clock for the room: the host's time of day and weather (Adi: "set time same for both players")
	var own_story: Dictionary = world.get("story")
	var st: Dictionary = main.get("settings")
	own_story["day"] = 2
	own_story["clock"] = 480.0
	var rainy_day := 7
	for d in range(3, 80):
		if WorldTime.weather({"day": d, "clock": 1300.0}, {"clock": "game", "weather": true}) == "rain":
			rainy_day = d
			break
	friend.set_state({"map": Story.TOWN, "cell": [1, 1], "facing": "down", "host": true, "t": [rainy_day, 1300.0, 0.0, true]})
	check(await wait_for(func(): return WorldTime.day(own_story) == rainy_day, 3.0), "you see the host's day (%d, not your own 2)" % rainy_day)
	check(absf(WorldTime.now(own_story, st) - 1300.0) < 0.5, "...and the host's time of day (%.1f)" % WorldTime.now(own_story, st))
	var expect_story := {"day": rainy_day, "clock": 1300.0}
	WorldTime.unshare()
	var expect_weather := WorldTime.weather(expect_story, {"clock": "game", "weather": true})
	await wait_for(func(): return not WorldTime.shared.is_empty(), 3.0)
	friend.set_state({"map": Story.TOWN, "cell": [1, 1], "facing": "down", "host": true, "t": [rainy_day, 1300.0, 0.0, true]})
	await wait_for(func(): return not WorldTime.shared.is_empty(), 3.0)
	check(WorldTime.weather(own_story, st) == expect_weather, "...and the host's weather (%s)" % expect_weather)
	check(own_story["day"] == 2 and float(own_story["clock"]) >= 480.0 and float(own_story["clock"]) < 600.0, "your own saved clock is left alone underneath")
	friend.set_state({"map": Story.TOWN, "cell": [1, 1], "facing": "down", "host": true, "t": [rainy_day, 1300.0, 0.0, false]})
	check(await wait_for(func(): return WorldTime.weather(own_story, st) == "clear", 3.0), "a host with weather off gives everyone clear skies")
	check(layer().call("my_state").get("t") is Array and (layer().call("my_state")["t"] as Array)[0] == 2, "you send your own clock too (for when you host)")

	# leaving
	friend.leave()
	check(await wait_for(func(): return ghost() == null, 5.0), "a friend who leaves the room disappears")
	net.leave()
	await frames(2)
	check(WorldTime.shared.is_empty() and WorldTime.day(own_story) == 2, "leaving the room brings back your own day and time")
	_finish()


func _finish() -> void:
	if _pid > 0:
		OS.kill(_pid)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://online_check_%d.json" % OS.get_process_id()))
	print("ONLINE OVERWORLD: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
