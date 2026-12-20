extends SceneTree
## Exercises an authored trainer interrupted before a result using a disposable save.
## Trainers start their battle straight after their lines, with no YES / NOT YET question (owner, 2026-12-20).
const MAIN := preload("res://scenes/boot/main.tscn")
var checks := 0
var failures := 0
var save := "user://route_checkpoint_%d.json" % Time.get_ticks_usec()
var main: Control
var questions := 0   # YES / NOT YET boxes seen

func _initialize() -> void:
	_run.call_deferred()

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		printerr("FAIL: ", label)

func settle(w: OverworldScreen, choice := 0) -> void:
	for _frame in range(1000):
		if not is_instance_valid(w) or main.get("current") != w or not w.busy:
			break
		if bool(w.dialog.get("_choosing")):
			questions += 1
			w.dialog.emit_signal("_picked", choice)
		elif w.dialog.active:
			w.dialog.emit_signal("_next")
		await process_frame

func _run() -> void:
	Engine.time_scale = 4.0
	main = MAIN.instantiate()
	main.set("save_path", save)
	root.add_child(main)
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["sound"] = false
	settings["music"] = false
	settings["ambience_vol"] = 0
	main.call("music", "")
	main.call("ambience_stop")
	var content: ContentDB = main.get("content")
	var progress: Dictionary = main.get("progress")
	var story := Story.new_story("Route QA")
	Story.set_flag(story, "has_starter")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.give_starter(story, "iron_man")
	story["map"] = "route1"
	story["pos"] = [23, 34]
	story["hp"] = {"iron_man": 7}
	progress["story"] = story
	check(str(main.call("save_now")).is_empty(), "Arrival checkpoint was saved at the trail entrance")
	main.call("show_overworld")
	await process_frame
	await process_frame
	var w := main.get("current") as OverworldScreen
	await settle(w)
	var npc: Actor = w.npcs.get("route1_mara")
	check(npc != null, "Mara is at her authored route position")
	var near := npc.cell + Vector2i.DOWN
	check(not w.map.find_path(w.player.cell, near).is_empty(), "Her approach can be reached without adding any spawns")
	w.player.place(near)
	w.player.face("up")
	# Moving already updates in-memory position, but there is no auto-save on ordinary steps.
	story["pos"] = [near.x, near.y]
	story["facing"] = "up"
	# A first approach without the checkpoint written by any earlier dialogue.
	story["pos"] = [23, 34]
	main.call("save_now")
	story["pos"] = [near.x, near.y]
	main.set("save_path", "user://missing_route_checkpoint_dir/fixture.json")
	w.call("_interact")
	await settle(w, 0)
	check(main.get("current") == w and not w.busy, "A blocked save cannot start an uncheckpointed trial")
	var declined: Dictionary = SaveGame.load_file(save, content)["progress"]["story"]
	check(not Story.has(declined, "route1_mara_won"), "A blocked start does not mark a victory")
	main.set("save_path", save)
	questions = 0
	w.call("_interact")
	await settle(w, 0)
	var trial: Variant = main.get("current")
	check(trial != w and trial.get("encounter_id") == "route1_mara", "Talking to Mara starts her battle")
	check(questions == 0, "No YES / NOT YET question before a trainer battle (%d asked)" % questions)
	var loaded: Dictionary = SaveGame.load_file(save, content)["progress"]["story"]
	check(loaded["map"] == "route1" and loaded["pos"] == [near.x, near.y] and loaded["facing"] == "up", "An interruption restarts in front of the trainer, not at the trail entrance")
	check(not Story.has(loaded, "route1_mara_won") and int(loaded["hp"]["iron_man"]) == 7 and loaded["bag"] == story["bag"], "Checkpoint grants no victory, healing, or item use")
	main.queue_free()
	for _i in range(4):
		await process_frame
	for p in [save, save + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("Route trainer checkpoint: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
