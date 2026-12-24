extends SceneTree
## Takes screenshots of story maps from the real game, for checking new areas by eye.
## xvfb-run -a godot --path . -s tools/screenshot_tour.gd -- OUT_DIR SHOT [SHOT ...]
## A SHOT is name=map:x:y:facing[:flag,flag,...], for example
##   gate=kogane_gatehouse:8:8:up:route1_spar_complete
## A battle: name=@battle:encounter:level:background, for example rift=@battle:rift_warden:20:skysteps
## Pictures are saved as OUT_DIR/name.png at the game's own 640x360 size.

const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control


func _initialize() -> void:
	run.call_deferred()


func ready_at(id: String) -> OverworldScreen:
	for _i in range(900):
		await process_frame
		var w := main.get("current") as OverworldScreen
		if w != null and w.map.id == id and not w.busy:
			return w
		if w != null and w.dialog.active:
			w.dialog.emit_signal("_next")
	return null


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- OUT_DIR name=map:x:y:facing[:flags,day=N,clock=MIN] ...")
		quit(1)
		return
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://screenshot_tour_%d.json" % OS.get_process_id())
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	main.set("wild_spawns", false)
	for shot in args.slice(1):
		var name := str(shot).get_slice("=", 0)
		var parts := str(shot).substr(str(shot).find("=") + 1).split(":")
		if parts[0] == "@battle":
			var bs := Story.new_story("Tour")
			Story.give_starter(bs, "iron_man")
			(main.get("progress") as Dictionary)["story"] = bs
			main.call("start_story_battle", parts[1], int(parts[2]), "tour", {"background": parts[3], "flag": "tour_won"})
			for _i in range(150):
				await process_frame
			root.get_texture().get_image().save_png(out.path_join(name + ".png"))
			print("saved ", name)
			continue
		var story := Story.new_story("Tour")
		for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift"]:
			Story.set_flag(story, f)
		Story.give_starter(story, "iron_man")
		if parts.size() > 4:
			for f in parts[4].split(","):
				if f.contains("="):   # day=7 or clock=1380 sets the story clock
					story[f.get_slice("=", 0)] = int(f.get_slice("=", 1))
				elif f != "":
					Story.set_flag(story, f)
		story["map"] = parts[0]
		story["pos"] = [int(parts[1]), int(parts[2])]
		story["facing"] = parts[3]
		(main.get("progress") as Dictionary)["story"] = story
		main.call("show_overworld")
		var w := await ready_at(parts[0])
		if w == null:
			printerr("could not open ", parts[0])
			continue
		for _i in range(40):   # let the camera, the light and the door fades settle
			await process_frame
		var im := root.get_texture().get_image()
		im.save_png(out.path_join(name + ".png"))
		print("saved ", name)
	main.queue_free()
	await process_frame
	quit()
