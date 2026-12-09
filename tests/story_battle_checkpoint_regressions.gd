extends SceneTree
## Run: godot --headless --path . --script res://tests/story_battle_checkpoint_regressions.gd

const MAIN := preload("res://scenes/boot/main.tscn")
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _saved(path: String, content: ContentDB) -> Dictionary:
	return SaveGame.load_file(path, content)["progress"]


func _xp(progress: Dictionary, id: String) -> int:
	return int(progress.get("humanmons", {}).get(id, {}).get("xp", 0))


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var path := "user://story_battle_checkpoint_regression_%d.json" % Time.get_ticks_usec()
	var main: Control = MAIN.instantiate()
	main.set("save_path", path)
	root.add_child(main)
	await process_frame
	var content: ContentDB = main.get("content")
	for wild in [false, true]:
		var progress := Progression.new_progress(content)
		var story := Story.new_story("Checkpoint")
		Story.set_flag(story, "intro_done")
		Story.set_flag(story, "start_thought")
		Story.give_starter(story, "iron_man")
		var team: Array = story["party"]
		story["hp"] = {"iron_man": 20}
		progress["story"] = story
		main.set("progress", progress)
		main.set("battle_context", "story")
		main.set("_story_blot", "fixture_encounter")
		_check(main.call("save_now") == "", "fixture checkpoint saves")
		var baseline := FileAccess.get_file_as_string(path)
		var options := {"levels": {"iron_man": 5}, "enemy_level": 2, "bag": {"small_potion": 3}, "hp": {"iron_man": 20}}
		if wild:
			options["wild"] = "spider_man"
		var state: BattleState = BattleEngine.create_battle(content, team, "first_fight", options)["state"]
		# Isolate save timing by providing the outcome the battle hands to the UI.
		state.result = "caught" if wild else "victory"
		state.bag["small_potion"] = 2
		state.fighter(0).hp = 13
		var gained := Progression.xp_for_win(state)
		var messages: Array = main.call("award_xp", state, team)
		_check(not messages.is_empty() and _xp(story, "iron_man") == gained, "the result UI can present earned XP before Continue")
		_check(FileAccess.get_file_as_string(path) == baseline, "victory/capture presentation leaves the on-disk checkpoint unchanged")
		var before: Dictionary = _saved(path, content)["story"]
		_check(_xp(before, "iron_man") == 0 and before["hp"]["iron_man"] == 20 and before["bag"]["small_potion"] == 3, "reopening without Continue restores the whole pre-battle checkpoint")
		main.call("story_battle_done", state)
		var after: Dictionary = _saved(path, content)["story"]
		_check(_xp(after, "iron_man") == gained and after["hp"]["iron_man"] == 13 and after["bag"]["small_potion"] == 2, "Continue persists XP, carried HP, and item use together")
		if wild:
			_check(after["party"].has("spider_man") and after["caught"].has("spider_man") and Story.has(after, "first_catch"), "capture and first-catch flag survive reopening")
		else:
			_check(Story.has(after, "first_win"), "victory's first-win flag survives reopening")
		await process_frame

	var in_story: Dictionary = main.get("progress")["story"]
	var story_xp := _xp(in_story, "iron_man")
	var arena: BattleState = BattleEngine.create_battle(content, ["iron_man"], "first_fight")["state"]
	# What the arena team should look like afterwards (XP may roll over into a level).
	var expect := (main.get("progress") as Dictionary).duplicate(true)
	Progression.give_xp(expect, content, ["iron_man"], Progression.xp_for_win(arena))
	main.set("battle_context", "arena")
	main.call("award_xp", arena, ["iron_man"])
	var after_arena := _saved(path, content)
	_check(_xp(after_arena, "iron_man") == _xp(expect, "iron_man") and Progression.level_of(after_arena, "iron_man") == Progression.level_of(expect, "iron_man"), "Arena XP still saves immediately")
	_check(_xp(after_arena["story"], "iron_man") == story_xp, "Arena XP cannot change the Story checkpoint")

	main.queue_free()
	await process_frame
	for known_path in [path, path + ".bak"]:
		if FileAccess.file_exists(known_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(known_path))
	print("STORY BATTLE CHECKPOINT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
