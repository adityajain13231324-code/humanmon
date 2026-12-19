extends SceneTree
## Records the ropeway storm scenes (Valgrim's lesson) for checking by eye.
## xvfb-run -a godot --path . --write-movie /tmp/ride.avi --fixed-fps 30 -s tools/storm_ride_capture.gd -- ambush|after

const MAIN := preload("res://scenes/boot/main.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var mode := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "ambush"
	var main: Control = MAIN.instantiate()
	main.set("save_path", "user://storm_ride_capture.json")
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "fast"
	var story := Story.new_story("Adi")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete",
			"sable_ink_warden_defeated", "pagoda_cleared", "kratos_joined", "ropeway_quest_started", "ropeway_fixed", "skystep_haven_open"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "goku")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	var m := TownMap.load_file("res://data/maps/windline_ridge.json")
	var p := m.spawn("from_ropeway")
	story["map"] = "windline_ridge"
	story["pos"] = [int(p[0]), int(p[1])]
	story["facing"] = str(p[2])
	if mode == "after":
		Story.set_flag(story, StormLesson.FLAG)
		(main.get("story_session") as Dictionary)[StormLesson.PENDING] = {"to": "skystep_haven", "spawn": "from_ropeway", "up": true}
	main.call("show_overworld")
	for i in 40:
		await process_frame
	var w := main.get("current") as OverworldScreen
	if mode == "ambush":
		var a: Actor = w.npcs.get("windline_tetsu")
		for d: String in ["down", "up", "left", "right"]:
			var stand: Vector2i = a.cell + TownMap.DIRS[d]
			if not w.map.is_blocked(stand) and w.map.warp_at(stand).is_empty():
				w.player.place(stand)
				w.player.face(OverworldScreen.OPPOSITE[d])
				break
		w.call("_interact")
	var shown := 0
	for i in 2400:
		var cur := main.get("current") as OverworldScreen
		if cur == null:
			if i > 30:
				for k in 60:
					await process_frame
				break
		elif cur.dialog.active:
			shown += 1
			if bool(cur.dialog.get("_choosing")):
				if shown > 20:
					cur.dialog.emit_signal("_picked", 0)
			elif shown > 55 and not bool(cur.dialog.get("_typing")):
				shown = 0
				cur.dialog.emit_signal("_next")
		elif mode == "after" and cur.map.id == "skystep_haven" and not cur.busy:
			for k in 40:
				await process_frame
			break
		await process_frame
	quit()
