extends SceneTree
## Run with: Godot --headless --path . --script res://tests/training_mode_regressions.gd
const MAIN := preload("res://scenes/boot/main.tscn")
const TARGET := "training_dummy"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await _frames(2)


func _click(screen: Control, button: Button) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = root.get_final_transform() * button.get_global_transform_with_canvas() * (button.size * 0.5)
		ev.global_position = ev.position
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await _frames(2)


func _menu_button(screen: Control, caption: String) -> Button:
	var area := screen.get("_menu_area") as Control
	for b: Button in area.get_children():
		if b.text == caption:
			return b
	return null


func _until_main(screen: Control) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while screen.get("mode") != "main" and Time.get_ticks_msec() < deadline:
		await _key(KEY_Z)


func _picture(name: String) -> void:
	var dir := OS.get_environment("HUMANMON_TRAINING_SCREENSHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join(name + ".png"))


func _engine(db: ContentDB) -> void:
	for id: String in ContentDB.ROSTER:
		var definition := db.get_character(id)
		var entry := BattleEngine.create_battle(db, [id], TARGET, {"training": true})
		var practice := entry["state"] as BattleState
		if definition.preview_only:
			_check(practice == null, "%s is preview-only in Training" % id)
		else:
			_check(practice != null and BattleEngine.move_options(practice).size() == definition.moves.size() and BattleEngine.move_options(practice).all(func(move: Dictionary) -> bool: return bool(move["enabled"])), "%s can practice every completed move" % id)
			if practice != null and not definition.special_moves.is_empty():
				_check(BattleEngine.special_move_options(practice).all(func(move: Dictionary) -> bool: return bool(move["enabled"])), "%s can practice every Special move" % id)
	var made := BattleEngine.create_battle(db, ["batman_arkham"], TARGET, {"training": true, "levels": {"batman_arkham": 7}, "hp": {"batman_arkham": 1}, "bag": {"ether": 1}})
	var s := made["state"] as BattleState
	_check(s != null and s.training, "Training is an explicit battle context")
	if s == null:
		return
	var hero := s.fighter(0)
	var dummy := s.fighter(1)
	_check(s.clone().training and dummy.def.name == "Training Dummy" and s.teams[1].size() == 1, "target is separate from regular encounters; clones keep mode")
	_check(s.bag.is_empty() and hero.hp == hero.max_hp and hero.level == BattleEngine.FREE_LEVEL and hero.free, "training ignores caller save-like overrides")
	_check(BattleEngine.move_options(s).size() == hero.def.moves.size() and hero.def.moves.size() == 4 + db.hero_new_moves.get("batman_arkham", []).size() and hero.special_moves.size() == 4 and hero.knows_guard("counter"), "all regular moves (four plus the two new ones), all four Arkham vehicle moves and guards are unlocked at level 1")
	_check(db.encounter_order.find(TARGET) == -1 and not db.encounters.has(TARGET), "dummy never appears in standard encounter list")
	_check(BattleEngine.create_battle(db, ["iron_man", "thor"], TARGET, {"training":true})["state"] == null, "training allows one chosen fighter")
	var hp := hero.hp
	var hp_dummy := dummy.hp
	var move := "batmobile_self_destruction"
	hero.pp[move] = 0
	hero.pp["punch"] = 0
	_check(BattleEngine.check_action(s, {"kind":"special_move","move":move}).is_empty() and BattleEngine.check_action(s, {"kind":"move","move":"punch"}).is_empty(), "practice regular and vehicle actions are usable at zero recorded PP")
	var nominal := BattleEngine.take_turn(s, {"kind":"special_move","move":move})
	_check(nominal.any(func(e: Dictionary) -> bool: return e["type"] == "damage" and e.get("hp_lost",0) > 0 and e.get("hp_after",0) == hp_dummy), "hits show nominal damage without reducing the dummy's health")
	_check(not nominal.any(func(e: Dictionary) -> bool: return e["type"] == "move" and e.get("side") == 1), "dummy never attacks")
	var transform := {"kind":"transform"}
	BattleEngine.take_turn(s, transform)
	_check(hero.transformed and hero.hp == hp and BattleEngine.special_options(s)[0]["name"] == "RESET FORM", "free transformation and reset label")
	BattleEngine.take_turn(s, transform)
	_check(not hero.transformed and hero.hp == hp, "form can return to baseline without cost")
	for i in BattleEngine.TURN_CAP + 10:
		BattleEngine.take_turn(s, {"kind":"special_move","move":move})
	_check(s.result.is_empty() and s.phase == "choose" and s.turn > BattleEngine.TURN_CAP and hero.hp == hp and dummy.hp == hp_dummy and int(hero.pp[move]) == 0, "no turn cap / reward, damage, or PP burn after prolonged practice")
	var regular := BattleEngine.create_battle(db, ["batman_arkham"], "first_fight", {"levels":{"batman_arkham":1}})["state"] as BattleState
	_check(not regular.training and BattleEngine.move_options(regular).size() == 2 and not BattleEngine.check_action(regular, transform).is_empty(), "ordinary Arena still has existing move and Transform gates")
	var standard_pp := int(regular.fighter(0).pp["punch"])
	var turn := BattleEngine.take_turn(regular, {"kind":"move","move":"punch"})
	_check(int(regular.fighter(0).pp["punch"]) == standard_pp - 1 and turn.any(func(e: Dictionary) -> bool: return e["type"] == "move" and e.get("side") == 1), "ordinary battles still spend PP and opponents attack")


func _ui(main: Control) -> void:
	var settings := main.get("settings") as Dictionary
	settings["text_speed"] = "instant"
	var profile := main.get("progress") as Dictionary
	profile["flags"]["transform_unlocked"] = false
	var save_path := str(main.get("save_path"))
	_check(main.call("save_now") == "", "disposable baseline save succeeds")
	var expected_progress := profile.duplicate(true)
	var save_sha := FileAccess.get_sha256(save_path)
	var arena_choice := main.get("arena_choice") as Dictionary
	var expected_arena := arena_choice.duplicate(true)
	main.call("show_arena")
	await _frames(3)
	var arena := main.get("current") as Control
	var train_button := arena.get("_train_enter") as Button
	_check(not arena.get("training_picker") and train_button.visible, "normal Arena exposes the dedicated entry without replacing standard matches")
	await _click(arena, train_button)
	var picker := main.get("current") as Control
	var start := picker.get("_start") as Button
	_check(picker.get("training_picker") and start.text == "START PRACTICE" and picker.get("_specials") == null and picker.get("_reset") == null, "Training picker has distinct copy and no controls that change save flags or XP")
	_check(Rect2(448, 42, 182, 286).encloses(Rect2(start.position, start.size)), "Practice button remains inside the right panel")
	await _key(KEY_PAGEDOWN)
	await _key(KEY_PAGEDOWN)
	var rows := picker.get("_rows") as Array
	var joker := rows[ContentDB.ROSTER.find("joker")]["main"] as Button
	await _click(picker, joker)
	_check((picker.get("party") as Array).is_empty() and start.disabled, "a guest portrait is available without starting the last selected fighter by accident")
	var arkham := rows[ContentDB.ROSTER.find("batman_arkham")]["main"] as Button
	await _click(picker, arkham)
	var selected := picker.get("party") as Array
	_check(selected == ["batman_arkham"] and picker.get("_roster_page") == 2 and not (rows[ContentDB.ROSTER.find("batman_arkham")]["up"] as Button).visible, "paged mouse selection is single-fighter and carries no reorder action")
	await create_timer(0.25).timeout
	await _picture("training-picker")
	await _click(picker, start)
	var fight := main.get("current") as Control
	await _until_main(fight)
	var state := fight.get("state") as BattleState
	_check(state.training and state.fighter(0).def.id == "batman_arkham" and state.specials.has("transform"), "actual session ignores save's locked Transform flag")
	_check(str(fight.get("background")) == "training_ground" and ResourceLoader.exists("res://assets/battle/backgrounds/training_ground_background.png"), "training uses its own training-ground backdrop")
	var reveal_deadline := Time.get_ticks_msec() + 2000
	while float(fight.get("_intro")) < 1.0 and Time.get_ticks_msec() < reveal_deadline:
		await process_frame
	await _picture("training-battle")
	var fight_btn := _menu_button(fight, "FIGHT")
	await _click(fight, fight_btn)
	var move_area := fight.get("_menu_area") as Control
	_check(move_area.get_children().filter(func(b: Button) -> bool: return b.get_meta("sub", "") == "UNL.").size() == state.fighter(0).def.moves.size(), "every Fight card shows unlimited PP")
	var pp_before := int(state.fighter(0).pp["punch"])
	await _key(KEY_Z)
	await _until_main(fight)
	_check(state.fighter(1).hp == state.fighter(1).max_hp and int(state.fighter(0).pp["punch"]) == pp_before, "real practice attack uses regular playback but keeps HP and PP full")
	var special := _menu_button(fight, "SPECIAL")
	await _click(fight, special)
	var trans := _menu_button(fight, "TRANSFORM")
	await _click(fight, trans)
	await _until_main(fight)
	await _click(fight, _menu_button(fight, "SPECIAL"))
	var reset := _menu_button(fight, "RESET FORM")
	_check(reset != null and state.fighter(0).transformed, "actual transformed model can be reset with the Training command")
	await _click(fight, reset)
	await _until_main(fight)
	_check(not state.fighter(0).transformed, "actual UI returns to base form")
	await _click(fight, _menu_button(fight, "PICKER"))
	picker = main.get("current") as Control
	_check(picker.get("training_picker") and (picker.get("party") as Array) == ["batman_arkham"] and picker.get("_roster_page") == 2, "battle Picker command returns to the chosen fighter and page")
	await _key(KEY_PAGEUP)
	await _key(KEY_PAGEUP)
	rows = picker.get("_rows") as Array
	await _click(picker, rows[ContentDB.ROSTER.find("thor")]["main"])
	_check((picker.get("party") as Array) == ["thor"], "changing fighter replaces the prior practice selection")
	await _key(KEY_ESCAPE)
	arena = main.get("current") as Control
	_check(not arena.get("training_picker") and arena.get("party") == expected_arena["party"] and arena.get("_roster_page") == int(expected_arena.get("roster_page", 0)), "return to Arena keeps the pre-practice party and page")
	_check(main.call("award_xp", state, ["batman_arkham"]).is_empty(), "even an explicit training award request does not pay XP")
	_check(main.get("progress") == expected_progress and save_sha != "" and FileAccess.get_sha256(save_path) == save_sha and not FileAccess.file_exists(save_path + ".bak"), "practice leaves in-memory progression and save bytes unchanged")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var main := MAIN.instantiate() as Control
	main.set("save_path", "user://training_regression_%d.json" % Time.get_ticks_usec())
	root.add_child(main)
	await _frames(3)
	var db := main.get("content") as ContentDB
	if not db.is_valid():
		_check(false, "; ".join(db.errors))
		quit(1)
		return
	_engine(db)
	await _ui(main)
	main.queue_free()
	await _frames(3)
	print("TRAINING MODE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
