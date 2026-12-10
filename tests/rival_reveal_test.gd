extends SceneTree
## Run: godot --headless --path . --script res://tests/rival_reveal_test.gd
## Jun, the rival (first battle at the Route 1 fork), and the REVEAL field power (ink-fake walls).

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


## Presses through dialogue (picking `choice_index` in any choice) until the map is free again,
## or another screen (a battle) took over.
func _drive_field(main: Control, world: Control, choice_index: int, ms := 8000) -> void:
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


func _story(starter: String, map_id: String, pos: Vector2i, facing := "up") -> Dictionary:
	var story := Story.new_story("Rival QA")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.set_flag(story, "route1_spar_complete")
	Story.give_starter(story, starter)
	story["map"] = map_id
	story["pos"] = [pos.x, pos.y]
	story["facing"] = facing
	return story


func _open(main: Control, content: ContentDB, story: Dictionary) -> Control:
	var progress := Progression.new_progress(content)
	progress["story"] = story
	main.set("progress", progress)
	main.set("wild_spawns", false)
	main.call("show_overworld")
	await process_frame
	return main.get("current")


func _data(content: ContentDB) -> void:
	for starter in Story.STARTERS:
		var enc := RivalScenes.encounter_for({"starter": starter})
		var e := content.get_encounter(enc)
		_check(e != null and e.story_only and e.enemy_ids.size() == 2, "Jun has a two-hero team against %s" % starter)
		if e == null:
			continue
		var lead := content.get_character(e.enemy_ids[0])
		var mine := content.get_character(starter)
		_check(lead != null and mine != null and Stones.effect(lead.stone, mine.stone) == Stones.SUPER,
			"Jun's lead hero's Stone beats %s's Stone" % starter)
		var opening: Array = BattleEngine.create_battle(content, [starter], enc)["events"]
		_check(not opening.is_empty() and str(opening[0]["text"]) == "Jun sends out %s!" % lead.name,
			"Jun's battle against %s opens with \"Jun sends out\"" % starter)
	for mood in ["", "_smug", "_angry", "_laughing", "_surprised", "_worried", "_determined", "_sad", "_pain"]:
		_check(ResourceLoader.exists("res://assets/portraits/rival_jun%s.png" % mood), "Jun face rival_jun%s" % mood)
	_check(ResourceLoader.exists("res://assets/overworld/people/rival_jun.png"), "Jun walker")
	_check(ResourceLoader.exists(FieldPowers.WALL_TEXTURE), "REVEAL wall picture")
	# every map's fake walls sit on walkable cells, and nothing else is placed on them
	var walls := 0
	for map_id in Story.MAPS:
		var m := TownMap.load_file("res://data/maps/%s.json" % map_id)
		for w: Dictionary in m.reveal_walls:
			walls += 1
			var c := Vector2i(int(w["x"]), int(w["y"]))
			_check(m.in_bounds(c) and not m.is_blocked(c), "%s wall %s is on a walkable cell" % [map_id, w["id"]])
			_check(m.warp_at(c).is_empty(), "%s wall %s is not on a door" % [map_id, w["id"]])
	_check(walls >= 5, "at least five hidden paths (%d)" % walls)
	var s := {"flags": {}}
	_check(not FieldPowers.can_reveal(s), "REVEAL needs the Reality Stone")
	Story.awaken_for_flag(s, "sable_ink_warden_defeated")
	_check(FieldPowers.can_reveal(s), "the Ink Warden's Reality Stone gives REVEAL")


func _rival(main: Control, content: ContentDB, path: String, result: String) -> void:
	var story := _story("captain_america", "route1_fork", Vector2i(23, 26))
	story["hp"] = {"captain_america": 5}
	var world: Control = await _open(main, content, story)
	var jun: Actor = (world.get("npcs") as Dictionary).get(RivalScenes.ACTOR)
	_check(jun != null and jun.cell == Vector2i(23, 7), "Jun waits by the north stairs after Goku's spar")
	await _drive_field(main, world, 0, 1500)
	_check(main.get("current") == world, "Jun doesn't start anything while you're still down by the clearing")
	# walk up into the fork: he spots you
	var player: Actor = world.get("player")
	for far in [Vector2i(23, 19), Vector2i(23, 13), Vector2i(30, 11), Vector2i(14, 8)]:
		player.place(far)
		_check(not RivalScenes.should_approach(main, world), "Jun doesn't spot you from far away %s" % far)
	player.place(Vector2i(23, 11))
	_check(RivalScenes.should_approach(main, world), "walking up below the stairs, Jun spots you")
	var walk_from := jun.cell
	RivalScenes.approach(main, world)   # what the step loop calls
	await _drive_field(main, world, 0)
	var battle: Control = main.get("current")
	_check(battle != world and str(battle.get("encounter_id")) == "rival_jun_1_vs_captain_america", "Jun walks over and the battle starts (no way to say no)")
	if battle == world:
		return
	_check(int((battle.get("options") as Dictionary).get("enemy_level", 0)) == RivalScenes.LEVEL, "Jun's heroes are Lv %d" % RivalScenes.LEVEL)
	var saved: Dictionary = SaveGame.load_file(path, content)["progress"]["story"]
	_check(not Story.has(saved, RivalScenes.DONE_FLAG), "quitting mid-battle doesn't skip Jun")
	var state: BattleState = battle.get("state")
	var money_before := int(story.get("money", 0))
	state.result = result
	main.call("story_battle_done", state)
	world = main.get("current")
	await process_frame
	var back: Actor = (world.get("npcs") as Dictionary).get(RivalScenes.ACTOR)
	_check(back != null, "Jun stays for his goodbye")
	if back != null:
		var gap := back.cell - (world.get("player") as Actor).cell
		_check(absi(gap.x) + absi(gap.y) == 1 and back.cell != walk_from, "after the battle Jun is still standing next to you, not back at the stairs")
	await _drive_field(main, world, 0)
	var after: Dictionary = SaveGame.load_file(path, content)["progress"]["story"]
	_check(Story.has(after, RivalScenes.DONE_FLAG), "%s: Jun's first battle is done for good" % result)
	_check(Story.has(after, RivalScenes.WON_FLAG) == (result == "victory"), "%s: the win flag only on a win" % result)
	_check(after["map"] == "route1_fork", "%s: you stay at the fork (no walk home)" % result)
	if result == "victory":
		_check(int(after.get("money", 0)) == money_before + RivalScenes.PRIZE, "a win pays Jun's prize")
	else:
		_check(not after.has("hp") and int(after.get("money", 0)) == money_before, "a loss heals your team and costs nothing")
	_check(not (world.get("npcs") as Dictionary).has(RivalScenes.ACTOR) and not RivalScenes.departing(main), "Jun walks off and is gone")
	_check(not bool(world.get("busy")), "you can move again after he leaves")
	main.call("show_overworld")
	world = main.get("current")
	await process_frame
	_check(not (world.get("npcs") as Dictionary).has(RivalScenes.ACTOR), "re-entering the fork never brings Jun back")


func _reveal(main: Control, content: ContentDB, path: String) -> void:
	var story := _story("iron_man", "route1_fork", Vector2i(29, 3), "right")
	Story.set_flag(story, RivalScenes.DONE_FLAG)
	var world: Control = await _open(main, content, story)
	var map: TownMap = world.get("map")
	var wall := Vector2i(30, 3)
	_check(map.is_blocked(wall), "the fake wall blocks its cell")
	_check((world.get("_reveal_walls") as Dictionary).has(wall), "the fake wall is drawn")
	world.call("_interact")
	await _drive_field(main, world, 0)
	_check(map.is_blocked(wall) and not Story.has(story, FieldPowers.flag("fork_cliff_wall")), "without the Reality Stone it only gets a hint")
	Story.awaken_for_flag(story, "sable_ink_warden_defeated")
	world.call("_interact")
	await _drive_field(main, world, 1)
	_check(map.is_blocked(wall), "saying NO leaves the wall")
	world.call("_interact")
	await _drive_field(main, world, 0)
	_check(not map.is_blocked(wall) and not (world.get("_reveal_walls") as Dictionary).has(wall), "REVEAL melts the wall and opens the cell")
	var saved: Dictionary = SaveGame.load_file(path, content)["progress"]["story"]
	_check(Story.has(saved, FieldPowers.flag("fork_cliff_wall")), "the melted wall is saved")
	_check(FieldPowers.revealed_count(saved) == 1, "one wall melted so far")
	main.call("show_overworld")
	world = main.get("current")
	await process_frame
	map = world.get("map")
	_check(not map.is_blocked(wall), "a melted wall stays gone after reloading the map")
	_check(map.find_path(Vector2i(29, 3), Vector2i(34, 1)).size() > 0, "the hidden nook behind it can be reached")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var path := "user://rival_reveal_test_%d.json" % Time.get_ticks_usec()
	var main: Control = MAIN.instantiate()
	main.set("save_path", path)
	root.add_child(main)
	await process_frame
	var content: ContentDB = main.get("content")
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["reduced_motion"] = true
	_data(content)
	await _rival(main, content, path, "defeat")
	await _rival(main, content, path, "victory")
	await _reveal(main, content, path)
	main.queue_free()
	await process_frame
	for known_path in [path, path + ".bak"]:
		if FileAccess.file_exists(known_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(known_path))
	print("RIVAL + REVEAL: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
