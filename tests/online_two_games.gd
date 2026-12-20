extends SceneTree
## Two separate copies of the game play together through the room server, each from its own save.
## Started twice by tools/online_server/test/two_games.sh: once as the host on "home wifi", once as the guest
## behind a pretend college network that blocks WebSockets. Each walks a few tiles, then checks that the other
## player's ghost stands exactly where that player really ended up.
##   godot --path . -s res://tests/online_two_games.gd -- --role=host --server=URL --dir=/tmp/x [--shot=file.png]

var checks := 0
var failures := 0
var role := "host"
var server := ""
var dir := "/tmp"
var shot := ""
var world: OverworldScreen
var main: Control


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--role="):
			role = s.trim_prefix("--role=")
		elif s.begins_with("--server="):
			server = s.trim_prefix("--server=")
		elif s.begins_with("--dir="):
			dir = s.trim_prefix("--dir=")
		elif s.begins_with("--shot="):
			shot = s.trim_prefix("--shot=")
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[%s] FAIL: %s" % [role, label])
	else:
		print("[%s] ok  %s" % [role, label])


func wait_for(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func walk(d: String) -> bool:
	var to: Vector2i = world.player.cell + TownMap.DIRS[d]
	if world.map.is_blocked(to) or not world.map.warp_at(to).is_empty() or world.call("_occupant", to) != null:
		return false
	world.player.begin_step(d, OverworldScreen.WALK_TICKS)
	while world.player.moving:
		await process_frame
		world.player.advance_ticks(1)
	for i in 2:
		await process_frame
	return true


func ghost() -> Actor:
	var l := world.get_node_or_null("OnlineLayer") as OnlineLayer
	if l == null or l.ghosts.is_empty():
		return null
	return l.ghosts.values()[0]["actor"]


func write(file: String, text: String) -> void:
	var f := FileAccess.open(dir.path_join(file), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func read(file: String) -> String:
	var p := dir.path_join(file)
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://online_two_%s_%d.json" % [role, OS.get_process_id()])
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := Story.new_story("Adi" if role == "host" else "Riya")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "thor" if role == "host" else "iron_man")
	story["pos"] = [30, 22] if role == "host" else [33, 24]
	story["facing"] = "down"
	main.get("progress")["story"] = story
	main.call("show_overworld")
	await create_timer(0.6).timeout
	world = main.get("current")
	var net := OnlineClient.shared()
	await process_frame
	net.server = server
	var me := world.get_node("OnlineLayer") as OnlineLayer
	if role == "host":
		net.host("Adi", me.my_state())
		check(await wait_for(func(): return net.in_room(), 30.0), "hosts a room")
		write("code.txt", net.room)
	else:
		check(await wait_for(func(): return read("code.txt").length() == 4, 60.0), "gets the room code from the host")
		net.join(read("code.txt"), "Riya", me.my_state())
		check(await wait_for(func(): return net.in_room(), 30.0), "joins the host's room")
	print("[%s] connected by %s" % [role, net.transport])
	write("%s_transport.txt" % role, net.transport)
	check(await wait_for(func(): return ghost() != null, 20.0), "sees the other player on the map")
	await create_timer(1.0).timeout
	# walk a little
	var path := ["right", "right", "down"] if role == "host" else ["left", "up", "up"]
	for d in path:
		await walk(d)
	await create_timer(0.3).timeout
	write("%s_cell.txt" % role, "%d,%d" % [world.player.cell.x, world.player.cell.y])
	var other := "guest" if role == "host" else "host"
	check(await wait_for(func(): return read("%s_cell.txt" % other) != "", 40.0), "the other player finished walking")
	var parts := read("%s_cell.txt" % other).split(",")
	var want := Vector2i(int(parts[0]), int(parts[1]))
	check(await wait_for(func(): return ghost() != null and ghost().cell == want and not ghost().moving, 10.0),
		"the other player's ghost stands where they really are (%s, ghost at %s)" % [want, ghost().cell if ghost() != null else "none"])
	if shot != "":
		await create_timer(0.5).timeout
		root.get_texture().get_image().save_png(shot)
	write("%s_done.txt" % role, "1")
	await wait_for(func(): return read("%s_done.txt" % other) != "", 30.0)
	net.leave()
	await create_timer(0.3).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(str(main.get("save_path"))))
	print("[%s] TWO GAMES: %d checks, %d failures" % [role, checks, failures])
	quit(1 if failures > 0 else 0)
