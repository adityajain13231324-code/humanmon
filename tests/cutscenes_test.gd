extends SceneTree
## Run: godot --headless --path . --script res://tests/cutscenes_test.gd
## Cutscene fixes: people who walked up for a battle are still standing there afterwards (Goku, trainers),
## and the Ink Warden's cave scenes (meeting it, NOT YET, the win where the Reality Stone wakes).

const MAIN := preload("res://scenes/boot/main.tscn")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _drive(main: Control, world: Control, choice_index: int, ms := 8000) -> void:
	var dialog: DialogueBox = world.get("dialog")
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if not is_instance_valid(world) or main.get("current") != world or not bool(world.get("busy")):
			break
		if bool(dialog.get("_choosing")):
			dialog.emit_signal("_picked", choice_index)
		elif dialog.active:
			dialog.emit_signal("_next")
		await process_frame


## Like _drive, but writes down every line the box showed.
func _drive_log(main: Control, world: Control, choice_index: int, log: Array, ms := 8000) -> void:
	var dialog: DialogueBox = world.get("dialog")
	var label: Variant = dialog.get("_label")
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if not is_instance_valid(world) or main.get("current") != world or not bool(world.get("busy")):
			break
		if bool(dialog.get("_choosing")):
			dialog.emit_signal("_picked", choice_index)
		elif dialog.active:
			if label != null and (log.is_empty() or log[-1] != label.text):
				log.append(label.text)
			dialog.emit_signal("_next")
		await process_frame


func _open(main: Control, content: ContentDB, map_id: String, pos: Vector2i, flags: Array, starter := "iron_man") -> Control:
	var story := Story.new_story("Scene QA")
	for f in ["intro_done", "start_thought"] + flags:
		Story.set_flag(story, f)
	Story.give_starter(story, starter)
	story["map"] = map_id
	story["pos"] = [pos.x, pos.y]
	story["facing"] = "up"
	var progress := Progression.new_progress(content)
	progress["story"] = story
	main.set("progress", progress)
	main.set("wild_spawns", false)
	main.call("_reset_story_session")
	main.call("show_overworld")
	await process_frame
	var world: Control = main.get("current")
	await _drive(main, world, 0, 2000)   # let the arrival (fade, banner) finish first
	return world


func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


func _goku(main: Control, content: ContentDB) -> void:
	var world: Control = await _open(main, content, "route1_fork", Vector2i(23, 26), [])
	var goku: Actor = (world.get("npcs") as Dictionary).get("route1_goku")
	var post := goku.cell
	await _drive(main, world, 0)
	var battle: Control = main.get("current")
	_check(battle != world, "Goku's spar starts")
	if battle == world:
		return
	var spot: Array = ((main.get("story_session") as Dictionary).get("actor_spot", {}) as Dictionary).get("cell", [-1, -1])
	var walked_to := Vector2i(int(spot[0]), int(spot[1]))
	_check(walked_to != post and _adjacent(walked_to, Vector2i(23, 26)), "Goku walked up next to you")
	var state: BattleState = battle.get("state")
	state.result = "defeat"
	main.call("story_battle_done", state)
	world = main.get("current")
	await process_frame
	var back: Actor = (world.get("npcs") as Dictionary).get("route1_goku")
	_check(back != null and back.cell == walked_to, "after the spar Goku is still standing next to you (not back at his post)")
	await _drive(main, world, 0)
	_check(not (world.get("npcs") as Dictionary).has("route1_goku"), "then he flies off")
	_check(not (main.get("story_session") as Dictionary).has("actor_spot"), "and his spot is forgotten")


func _trainer(main: Control, content: ContentDB) -> void:
	var world: Control = await _open(main, content, "route1", Vector2i(20, 25), [])
	var mara: Actor = (world.get("npcs") as Dictionary).get("route1_mara")
	var player: Actor = world.get("player")
	world.call("_trainer_walk_up", mara)
	await _drive(main, world, 0)
	var battle: Control = main.get("current")
	_check(battle != world, "Mara spots you and the battle starts")
	if battle == world:
		return
	var spot: Array = ((main.get("story_session") as Dictionary).get("actor_spot", {}) as Dictionary).get("cell", [-1, -1])
	var walked_to := Vector2i(int(spot[0]), int(spot[1]))
	_check(walked_to != Vector2i(20, 21) and _adjacent(walked_to, Vector2i(20, 25)), "Mara walked over to you")
	var state: BattleState = battle.get("state")
	state.result = "victory"
	main.call("story_battle_done", state)
	world = main.get("current")
	await process_frame
	var back: Actor = (world.get("npcs") as Dictionary).get("route1_mara")
	_check(back != null and back.cell == walked_to, "after the battle Mara is where she walked to")
	var said: Array = []
	await _drive_log(main, world, 0, said)
	_check(said.size() >= 2 and str(said[0]).contains("stop watching my feet"), "Mara says her after-battle line straight away")
	_check(str(said[-1]).contains("for winning"), "then the prize")
	# leaving the map and coming back puts her back at her post
	main.call("show_overworld")
	world = main.get("current")
	await process_frame
	_check(((world.get("npcs") as Dictionary).get("route1_mara") as Actor).cell == walked_to, "still there while you stay on Route 1")
	var s: Dictionary = main.get("progress")["story"]
	s["map"] = "route1_fork"
	s["pos"] = [23, 30]
	main.call("show_overworld")
	await process_frame
	s["map"] = "route1"
	s["pos"] = [20, 25]
	main.call("show_overworld")
	world = main.get("current")
	await process_frame
	_check(((world.get("npcs") as Dictionary).get("route1_mara") as Actor).cell == Vector2i(20, 21), "back at her post after you leave and return")


func _warden(main: Control, content: ContentDB) -> void:
	var world: Control = await _open(main, content, "sable_ink_cave", Vector2i(15, 8), [])
	var w: Actor = (world.get("npcs") as Dictionary).get(WardenScenes.ACTOR)
	_check(w != null and w.sprite.scale.y < 0.5, "before you meet it, the Warden is still a puddle in the pool")
	_check(not WardenScenes.should_meet(main, world), "nothing happens outside the chamber")
	var player: Actor = world.get("player")
	player.place(Vector2i(12, 8))
	_check(WardenScenes.should_meet(main, world), "stepping into the chamber starts the scene")
	WardenScenes.meet(main, world)
	var said: Array = []
	await _drive_log(main, world, 1, said)   # NOT YET
	_check(main.get("current") == world and not bool(world.get("busy")), "NOT YET lets you walk away")
	_check(w.sprite.scale.is_equal_approx(WardenScenes.RISEN), "the Warden has risen out of the pool")
	_check(said.any(func(l): return str(l).contains("Guard")), "the scene tells you to Guard against the ring")
	_check(not WardenScenes.should_meet(main, world), "the scene doesn't replay right away")
	_check(not bool(main.get("ambience_hushed")), "the cave sounds come back after NOT YET")
	# talking to it again: straight to the choice, then the fight
	player.place(Vector2i(7, 8))
	player.face("up")
	world.call("_interact")
	await _drive(main, world, 0)
	var battle: Control = main.get("current")
	_check(battle != world and str(battle.get("encounter_id")) == "boss", "YES starts the Ink Warden fight")
	if battle == world:
		return
	var state: BattleState = battle.get("state")
	state.result = "victory"
	main.call("story_battle_done", state)
	world = main.get("current")
	await process_frame
	_check(WardenScenes.waiting(main) and bool(world.get("busy")), "the win scene plays when the cave comes back")
	var lines: Array = []
	await _drive_log(main, world, 0, lines)
	var story: Dictionary = main.get("progress")["story"]
	_check(Story.stone_awake(story, "reality") and FieldPowers.can_reveal(story), "the Reality Stone is awake and REVEAL works")
	var wake := lines.find(lines.filter(func(l): return str(l).contains("Reality Stone"))[0]) if lines.any(func(l): return str(l).contains("Reality Stone")) else -1
	var prize := lines.find(lines.filter(func(l): return str(l).contains("for winning"))[0]) if lines.any(func(l): return str(l).contains("for winning")) else -1
	_check(wake >= 0 and lines.any(func(l): return str(l).contains("REVEAL")), "the scene says the Stone woke and REVEAL was learned")
	_check(prize > wake, "the prize line comes after the story beat")
	_check(not WardenScenes.waiting(main) and not bool(world.get("busy")), "you can walk again after the scene")
	var calm: Actor = (world.get("npcs") as Dictionary).get(WardenScenes.ACTOR)
	_check(calm != null, "the Warden stays in its pool")
	if calm != null:
		_check(calm.modulate.a < 1.0 and calm.sprite.scale.is_equal_approx(WardenScenes.CALM), "and looks calm and dim now")
	var saved: Dictionary = SaveGame.load_file(str(main.get("save_path")), content)["progress"]["story"]
	_check(Story.has(saved, WardenScenes.FLAG), "the win is saved")


func _trust(main: Control, content: ContentDB) -> void:
	var world: Control = await _open(main, content, "kogane_crossing", Vector2i(62, 17), ["route1_spar_complete"])
	var depth: BuildingDepth = world.get("_depth")
	_check(depth != null and depth.boxes.size() == (world.get("map") as TownMap).buildings.size(), "Kogane's buildings get sun shadows and wall shading")
	var player: Actor = world.get("player")
	player.face("up")
	world.call("_interact")
	await _drive(main, world, 0)
	var battle: Control = main.get("current")
	_check(battle != world, "Spider-Man's test starts")
	if battle == world:
		return
	var state: BattleState = battle.get("state")
	state.result = "victory"
	main.call("story_battle_done", state)
	world = main.get("current")
	await process_frame
	_check((world.get("npcs") as Dictionary).has("kogane_spider_man"), "Spider-Man is still there for his joining scene")
	var said: Array = []
	await _drive_log(main, world, 0, said)
	_check(said.any(func(l): return str(l).contains("real deal")), "he says he's in")
	_check(said.any(func(l): return str(l).contains("joined your team")), "and joins the team")
	_check(not (world.get("npcs") as Dictionary).has("kogane_spider_man") and not bool(world.get("busy")), "then he's gone from the map and you can move")
	var story: Dictionary = main.get("progress")["story"]
	_check((story.get("party", []) as Array).has("spider_man"), "Spider-Man is in your party")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var path := "user://cutscenes_test_%d.json" % Time.get_ticks_usec()
	var main: Control = MAIN.instantiate()
	main.set("save_path", path)
	root.add_child(main)
	await process_frame
	var content: ContentDB = main.get("content")
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["reduced_motion"] = true
	await _goku(main, content)
	await _trainer(main, content)
	await _trust(main, content)
	await _warden(main, content)
	settings["reduced_motion"] = false
	await _trust(main, content)   # the full animations must finish too
	await _warden(main, content)
	main.queue_free()
	await process_frame
	for known_path in [path, path + ".bak"]:
		if FileAccess.file_exists(known_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(known_path))
	print("CUTSCENES: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
