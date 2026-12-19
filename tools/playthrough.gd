extends SceneTree
## Plays short stretches of the real game and saves frames, for checking feel and looks by eye.
## xvfb-run -a godot --path . -s tools/playthrough.gd -- OUT_DIR SCENE [SCENE ...]
## Battles have their own capture tool (tools/attack_capture.gd). Scenes:
##   wilds:<map>:<x>:<y>        wild heroes out on a map (wild spawns on), 6 frames over 3 seconds
##   wildbattle:<map>:<x>:<y>   step up to the first wild hero out and start the battle; frames of the intro

const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control
var out := ""


func _initialize() -> void:
	run.call_deferred()


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func story_with(party: Array, flags: Array) -> Dictionary:
	var story := Story.new_story("Tester")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete"] + flags:
		Story.set_flag(story, f)
	Story.give_starter(story, str(party[0]))
	for i in range(1, party.size()):
		Story.add_caught(story, str(party[i]), 28, 0)
	return story


func world() -> OverworldScreen:
	return main.get("current") as OverworldScreen


func ready_at(id: String) -> OverworldScreen:
	for _i in range(900):
		await process_frame
		var w := world()
		if w != null and w.map.id == id and not w.busy:
			return w
		if w != null and w.dialog.active:
			w.dialog.emit_signal("_next")
	return null


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://playthrough_%d.json" % OS.get_process_id())
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	settings["clock"] = "day"
	settings["weather"] = false
	for scene in args.slice(1):
		var p := str(scene).split(":")
		var tag := str(scene).replace(":", "_").replace(",", "-")
		match p[0]:
			"wilds", "wildbattle":
				main.set("wild_spawns", true)
				var story := story_with(["iron_man", "thor"], ["clock_warden_defeated", "rift_warden_defeated", "sable_ink_warden_defeated"])
				story["map"] = p[1]
				story["pos"] = [int(p[2]), int(p[3])]
				story["facing"] = "down"
				(main.get("progress") as Dictionary)["story"] = story
				main.call("show_overworld")
				var w := await ready_at(p[1])
				if w == null:
					continue
				for i in 6:
					for _f in 30:
						await process_frame
					await snap("%s_%d" % [tag, i])
				if p[0] == "wildbattle" and not w.wilds.is_empty():
					var a: Actor = w.wilds.values()[0]
					w.player.place(a.cell + Vector2i.DOWN)
					w.player.face("up")
					w.call("_interact")
					for i in 30:
						for _f in 4:
							await process_frame
						await snap("%s_b%02d" % [tag, i])
				main.set("wild_spawns", false)
	main.queue_free()
	await process_frame
	quit()
