extends SceneTree
## Run: godot --headless --path . --script res://tests/route1_spar_regressions.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const BATTLE := preload("res://scenes/battle/battle.tscn")
const MAP := "route1_fork"
const NPC := "route1_goku"
const FLAG := "route1_spar_complete"

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _events_of(events: Array, type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.get("type") == type)


func _engine(content: ContentDB) -> BattleState:
	var options := {"levels": {"iron_man": 5}, "bag": {"small_potion": 2}, "stones": ["power", "soul"], "enemy_level": 2}
	var built := BattleEngine.create_battle(content, ["iron_man"], BattleEngine.ROUTE1_SPAR, options)
	_check(built["errors"].is_empty(), "spar setup uses actual Goku roster")
	var state: BattleState = built["state"]
	if state == null:
		return null
	_check(state.wild == "" and state.fighter(1).def.id == "goku" and state.fighter(1).level == 20, "fixed level 20 Goku is an authored encounter, never wild")
	_check(BattleEngine.check_action(state, {"kind": "catch", "stone": "mind"}) != "", "only owned Stones can be attempted")
	_check(BattleEngine.catch_chance(state, "power") == 0.0, "catch is 0%, not engine's generic minimum")
	var throw := BattleEngine.take_turn(state, {"kind": "catch", "stone": "power"})
	var deflect := _events_of(throw, "catch_deflect")
	var opening := _events_of(throw, "move")
	_check(deflect.size() == 1 and deflect[0]["chance"] == 0.0, "Stone flick is an explicit ordered battle event")
	_check(_events_of(throw, "catch_pull").is_empty() and _events_of(throw, "caught").is_empty(), "Goku is never pulled into the Stone")
	_check(state.stones_used.is_empty() and state.stones.has("power"), "the Stone comes back ready")
	_check(opening.size() == 1 and opening[0]["move"] == "instant_transmission_strike", "Goku opens with the authored Warp Strike")
	_check(state.phase == "choose" and state.fighter(0).alive(), "a full-health starter always gets past the controlled opening")
	var second := BattleEngine.take_turn(state, {"kind": "guard", "style": "block"})
	_check(not _events_of(second, "charge").is_empty() and state.fighter(1).charging, "the strongest move has an actionable warning first")
	var beam := BattleEngine.take_turn(state, {"kind": "catch", "stone": "power"})
	var climax := _events_of(beam, "move")
	_check(climax.size() == 1 and climax[0]["move"] == "kamehameha" and state.result == "defeat", "an unguarded ordinary starter loses to the authored beam")
	_check(state.stones_used.is_empty() and BattleEngine.is_route1_spar(state.clone()), "repeat Stones still return, including through battle clone")

	var elite := BattleEngine.create_battle(content, ["iron_man"], BattleEngine.ROUTE1_SPAR, {"levels": {"iron_man": 50}})["state"] as BattleState
	elite.fighter(1).hp = 1
	BattleEngine.take_turn(elite, {"kind": "move", "move": "laser"})
	_check(elite.result == "victory", "spar doesn't force a false loss when a player legitimately wins")
	return state


func _playback(main: Control, state: BattleState) -> void:
	var b: Control = BATTLE.instantiate()
	b.set("main", main)
	b.set("party_ids", ["iron_man"])
	b.set("encounter_id", BattleEngine.ROUTE1_SPAR)
	b.set("options", {"stones": ["power"], "levels": {"iron_man": 5}})
	b.set("story", true)
	b.set("background", "route1_spar")
	root.add_child(b)
	for _i in range(120):
		if b.get("mode") == "main":
			break
		b.call("_do_advance")
		await process_frame
	_check(b.get("mode") == "main", "spar UI opens without content errors")
	b.call("_show_items")
	_check(b.get("mode") == "items", "Infinity Stones are reachable in spar Items")
	b.call("_show_stones")
	b.call("_show_stone_info", "power")
	var details: RichTextLabel = b.get("_side_info")
	_check(details.text.contains("0%") and details.text.contains("comes back"), "Stone menu shows 0% and deflection")
	b.call("_do_action", {"kind": "catch", "stone": "power"})
	var playback: BattleState = b.get("state")
	for _i in range(330):
		if b.get("mode") == "main" and not bool(b.get("_busy")):
			break
		b.call("_do_advance")
		await process_frame
	_check(playback.turn == 2 and playback.stones_used.is_empty(), "player-visible Stone flick completes without spending a Stone")
	_check(b.get("_gem") == null and not bool(b.get("_opponent_caught")), "Stone visual cleans up without hiding Goku")
	_check("route1_stone_deflect" in (main.get("sfx_log") as Array), "playback sends supplied deflect audio")
	b.queue_free()
	await process_frame
	_check((main.call("award_xp", state, ["iron_man"]) as Array).is_empty(), "scripted spar cannot farm XP")


func _drive_field(main: Control, world: Control, choice_index: int) -> void:
	var dialog: DialogueBox = world.get("dialog")
	var until := Time.get_ticks_msec() + 8000   # by clock, so fast headless frames still wait out the hush
	while Time.get_ticks_msec() < until:
		if not is_instance_valid(world) or main.get("current") != world or not bool(world.get("busy")):
			break
		if bool(dialog.get("_choosing")):
			dialog.emit_signal("_picked", choice_index)
		elif dialog.active:
			dialog.emit_signal("_next")
		await process_frame


func _integrated(main: Control, content: ContentDB, path: String) -> void:
	var progress := Progression.new_progress(content)
	var story := Story.new_story("Spar QA")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.give_starter(story, "iron_man")
	story["map"] = MAP
	story["hp"] = {"iron_man": 7}
	progress["story"] = story
	main.set("progress", progress)
	main.set("wild_spawns", false)
	main.call("show_overworld")
	var world: Control = main.get("current")
	await process_frame
	await _drive_field(main, world, 0)
	var goku: Actor = (world.get("npcs") as Dictionary).get(NPC)
	_check(goku != null, "fresh clearing loads Goku NPC")
	if goku == null:
		return
	var player: Actor = world.get("player")
	var approach := Vector2i(-1, -1)
	for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if not (world.get("map") as TownMap).is_blocked(goku.cell + d):
			approach = goku.cell + d
			break
	_check(approach.x >= 0, "Goku has a walkable interaction tile")
	if approach.x < 0:
		return
	player.place(approach)
	world.call("_talk", goku)
	await process_frame
	_check(bool(main.get("ambience_hushed")), "the wind falls silent before Goku speaks")
	await _drive_field(main, world, 0)
	_check(main.get("current") == world and not Story.has(story, FLAG) and int(story["hp"]["iron_man"]) == 7, "declining neither heals nor unlocks nor forces battle")
	_check(not bool(main.get("ambience_hushed")), "declining brings the wind back")
	world.call("_talk", goku)
	await _drive_field(main, world, 1)
	var battle: Control = main.get("current")
	_check(battle != world and battle.get("encounter_id") == BattleEngine.ROUTE1_SPAR, "accepting opens the real spar battle")
	if battle == world:
		return
	var state: BattleState = battle.get("state")
	var before: Dictionary = SaveGame.load_file(path, content)["progress"]["story"]
	_check(not Story.has(before, FLAG) and not before.has("hp") and before["pos"] == [approach.x, approach.y], "mid-spar interruption reloads safely at the same tile with a healed team and no false progress")
	main.call("story_battle_done", state, true)
	world = main.get("current")
	await process_frame
	await _drive_field(main, world, 0)
	_check(not Story.has(story, FLAG) and (world.get("npcs") as Dictionary).has(NPC), "yielding returns with a healed team and allows retry")
	state.result = "defeat"
	state.bag["small_potion"] = 2
	main.call("story_battle_done", state)
	world = main.get("current")
	await process_frame
	await _drive_field(main, world, 0)
	var after: Dictionary = SaveGame.load_file(path, content)["progress"]["story"]
	_check(Story.has(after, FLAG) and after["map"] == MAP and after["pos"] == [approach.x, approach.y], "on loss, healed checkpoint and fork unlock persist at the same tile")
	_check(not after.has("hp") and after["bag"]["small_potion"] == 2 and after["party"] == ["iron_man"], "no blackout or roster change; spent items stay spent")
	_check(not bool(main.get("route1_spar_departing")) and not (world.get("npcs") as Dictionary).has(NPC), "return cutscene finishes and frees the Goku actor")
	main.call("show_overworld")
	world = main.get("current")
	await process_frame
	_check(not (world.get("npcs") as Dictionary).has(NPC), "re-entering the clearing never respawns Goku")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var path := "user://route1_spar_regression_%d.json" % Time.get_ticks_usec()
	var main: Control = MAIN.instantiate()
	main.set("save_path", path)
	root.add_child(main)
	await process_frame
	var content: ContentDB = main.get("content")
	var state := _engine(content)
	if state != null:
		var settings: Dictionary = main.get("settings")
		settings["text_speed"] = "instant"
		await _playback(main, state)
		settings["reduced_motion"] = true
		if MAP not in Story.MAPS:
			print("Route map not in isolated branch; integrated save/return checks deferred.")
		else:
			await _integrated(main, content, path)
	main.queue_free()
	await process_frame
	for known_path in [path, path + ".bak"]:
		if FileAccess.file_exists(known_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(known_path))
	print("ROUTE 1 GOKU SPAR: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
