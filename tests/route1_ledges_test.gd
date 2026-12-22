extends SceneTree
## FireRed one-way ledges on Route 1: hop south over them, never climb back up.
## Godot --headless --path . --script res://tests/route1_ledges_test.gd

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func hold(world: OverworldScreen, dir: String, ticks: int) -> void:
	Input.action_press("ui_" + dir)
	world.call("_advance_player", ticks)
	Input.action_release("ui_" + dir)


func run() -> void:
	var map := TownMap.load_file("res://data/maps/route1.json")
	check(map.errors.is_empty(), "Route 1 loads with its ledges (%s)" % str(map.errors))
	var count := 0
	for y in map.height:
		for x in map.width:
			var dir := map.ledge_dir(Vector2i(x, y))
			if dir == "":
				continue
			count += 1
			var c := Vector2i(x, y)
			var step: Vector2i = TownMap.DIRS[dir]
			check(map.is_blocked(c), "ledge %s is a wall for walking and pathfinding" % str(c))
			check(not map.is_blocked(c - step) and not map.is_blocked(c + step), "ledge %s has ground on both sides" % str(c))
	check(count == 3 + 12 + 14 + 7, "all drawn Route 1 ledge cells are hoppable (%d)" % count)

	# The six-pedestal clearing: one pine was taken out so the detour can be walked from the trail.
	var trail := Vector2i(16, 10)
	var pedestals := 0
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			if map.sign_at(c) != "route1_pedestals":
				continue
			pedestals += 1
			check(map.is_blocked(c), "pedestal %s is solid" % str(c))
			var reach := false
			for dir: String in TownMap.DIRS:
				var stand: Vector2i = c + TownMap.DIRS[dir]
				if not map.is_blocked(stand) and not map.find_path(trail, stand).is_empty():
					reach = true
			check(reach, "pedestal %s can be walked up to and read from the trail" % str(c))
	check(pedestals == 8, "all six pedestals (two are two tiles wide) can be read (%d)" % pedestals)
	check(map.find_path(trail, Vector2i(6, 6)).size() > 8, "the middle of the clearing is reachable through the gap")

	AudioServer.set_bus_mute(0, true)
	var main: Control = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://ledge_check_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := Story.new_story("Hop")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.give_starter(story, "iron_man")
	story["map"] = "route1"
	story["pos"] = [17, 10]
	main.get("progress")["story"] = story
	main.call("show_overworld")
	var world: OverworldScreen = null
	for _i in 600:
		world = main.get("current") as OverworldScreen
		if world != null and world.map != null and world.map.id == "route1" and not world.busy:
			break
		await process_frame
	check(world != null and world.map.id == "route1", "Route 1 opens for the live hop")
	if world == null:
		quit(1)
		return
	world.player.place(Vector2i(17, 10))
	var log: Array = main.get("sfx_log")
	log.clear()
	hold(world, "down", 1)
	check(world.player.hopping and world.player.cell == Vector2i(17, 12), "walking south into a ledge starts a two-tile hop")
	check(log.has("ledge"), "the hop plays the ledge sound")
	world.call("_advance_player", 15)
	check(world.player.sprite.position.y < -8.0, "the hop arcs off the ground")
	world.call("_advance_player", 20)
	check(not world.player.hopping and world.player.position == Actor.feet(Vector2i(17, 12)) and world.player.sprite.position.y == 0.0, "the hop lands cleanly two tiles south")

	log.clear()
	hold(world, "up", 1)
	world.call("_advance_player", 20)
	check(world.player.cell == Vector2i(17, 12) and not world.player.hopping and log.is_empty(), "the ledge cannot be climbed from below and blocked movement is silent")

	world.player.place(Vector2i(16, 10))
	hold(world, "right", 1)
	world.call("_advance_player", 20)
	check(world.player.cell == Vector2i(17, 10) and not world.player.hopping, "walking along the top of a ledge never hops")

	world.session["run_mode"] = true
	world.player.place(Vector2i(10, 24))
	hold(world, "down", 1)
	check(world.player.hopping and int(world.player.get("_walk_ticks")) == OverworldScreen.HOP_TICKS, "running hops at the same FireRed pace")
	world.call("_advance_player", 40)
	check(world.player.cell == Vector2i(10, 26) and not world.player.hopping, "the lower ledge is the shortcut home")
	world.session["run_mode"] = false

	# Real tall grass: hides your legs with Route 1's own leafy tufts, and wild Humanmons live in it.
	var grass := 0
	for y in map.height:
		for x in map.width:
			if map.is_tall_grass(Vector2i(x, y)):
				grass += 1
				check(not map.is_blocked(Vector2i(x, y)), "tall grass %s is walkable" % str(Vector2i(x, y)))
	check(grass == 93, "all four leafy patches are tall grass (%d)" % grass)
	world.player.place(Vector2i(30, 7))
	var front: Sprite2D = world.player.get("_grass")
	check(front.visible and front.texture != null and front.texture.resource_path.ends_with("grass_front_route1.png"), "standing in Route 1 grass hides the legs with the matching tufts")
	world.player.place(Vector2i(29, 7))
	hold(world, "right", 1)
	world.call("_advance_player", 20)
	check(world.player.cell == Vector2i(30, 7) and front.visible, "walking through the grass keeps the legs hidden")
	var wild_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var area: Dictionary = wild_data["areas"].get("windbreak_trail", {})
	var allowed := ["black_widow", "flash", "edward_elric", "batman", "deadpool", "iron_man", "captain_america", "thor"]
	var pool_ok: bool = not (area.get("pool", []) as Array).is_empty()
	# Owner, Dec 21 2026: the newer heroes can turn up even on Route 1, as rare visitors. The usual cast stays the
	# original allowlist; anything else must be a visitor and rare.
	var visitor_weight := 0
	var total_weight := 0
	for entry: Dictionary in area.get("pool", []):
		total_weight += int(entry.get("weight", 1))
		if bool(entry.get("visitor", false)):
			visitor_weight += int(entry.get("weight", 1))
		else:
			pool_ok = pool_ok and allowed.has(str(entry.get("id", "")))
	check(area.get("map") == "route1" and pool_ok, "Route 1's own wilds use the owner's original-cast allowlist")
	check(visitor_weight > 0 and visitor_weight * 5 < total_weight, "newer heroes visit Route 1, but rarely (%d of %d)" % [visitor_weight, total_weight])
	var cells: Array = world.get("_wild_cells")
	check(cells.size() == grass - 1 and not cells.has(Vector2i(37, 29)), "wild Humanmons never stand on the Ether in the grass")
	main.set("wild_spawns", true)
	world.call("_spawn_wild")
	var out: Array = world.session.get("wild", [])
	check(out.size() >= 1 and str(out[0].get("map", "")) == "route1", "a wild Humanmon appears in Route 1's grass")
	main.set("wild_spawns", false)
	story["map"] = "route1"
	check(main.call("story_background") == "route1_day" or main.call("story_background") == "route1_dusk", "Route 1 battles use Route 1's own backdrop")

	print("ROUTE 1 LEDGES: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	for p in ["user://ledge_check_%d.json" % OS.get_process_id()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	quit(0 if failures == 0 else 1)
