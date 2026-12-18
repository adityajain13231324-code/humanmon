extends SceneTree
## Run with normal time, e.g. godot --headless --max-fps 60 --path . --script res://tests/combat_speed_regressions.gd
## -- --capture adds a game-only screenshot from a nonfocusing rendered window.

const Boot := preload("res://scenes/boot/main.tscn")
const Catalog := preload("res://scripts/ui/move_strip_catalog.gd")
const PRESETS := {"1x": 0.5, "2x": 1.0, "3x": 1.5, "4x": 2.0}

var check_count := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, detail: String) -> void:
	check_count += 1
	if not ok:
		failures += 1
		push_error(detail)


func send_key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	send_key(code, true)
	await process_frame
	send_key(code, false)
	await process_frame


func detect_timers(sprite: FighterSprite, rate: float, frame_delta: float, wide: bool) -> void:
	if wide:
		check(sprite.play_move("iron_man", "laser", false, rate), "load the authored Laser clip")
	else:
		sprite.play("attack", rate)
	var seconds := sprite.attack_seconds()
	var elapsed := 0.0
	var finish := -1.0
	var contact := -1.0
	var contact_frame: int = Catalog.find("iron_man", "laser", false)["contact"] if wide else 3
	while sprite.anim == "attack" and elapsed < 4.0:
		sprite._process(frame_delta)
		elapsed += frame_delta
		if sprite.anim == "attack" and contact < 0.0 and sprite.frame >= contact_frame:
			contact = elapsed
		if sprite.anim == "idle":
			finish = elapsed
	var expected_contact := Catalog.CONTACT_SEC / rate
	check(contact >= expected_contact - 0.001 and contact <= expected_contact + frame_delta + 0.001, "frames reach authored contact at %.2f seconds (actual %.3f)" % [expected_contact, contact])
	check(finish >= seconds - 0.001 and finish <= seconds + frame_delta + 0.001, "attack duration across different FPS is %.2f seconds (actual %.3f)" % [seconds, finish])


func resolve_to_menu(battle: Control) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while battle.get("mode") != "main" and Time.get_ticks_msec() < deadline:
		await tap(KEY_Z)
	return battle.get("mode") == "main"


func attack_window(battle: Control, side: int, speed: String) -> Dictionary:
	# Repeated Z may be queued, but the pane and source sprite stay until the clip's end.
	var motions: Array = battle.get("_sprite")
	var tex: FighterSprite = motions[side]["tex"]
	# Input dispatch can start the attack before this observer regains control.
	var waiting_time := int(battle.get("_attack_started_usec")) / 1000
	var budget := int(1000.0 * tex.attack_seconds()) + 1500
	var opposite_uid: String = battle.get("_disp_uid")[1 - side]
	var hp: int = battle.get("_disp_hp")[opposite_uid]
	var before_contact := hp
	var hit_at := -1
	var release_at := -1
	var caption: String = (battle.get("_msg") as Label).text
	var sounds: Array = battle.get("main").get("sfx_log")
	var mark := sounds.size()
	var pressed := false
	var stayed_in_line := true
	var sync := false
	# Staged attacks (dash in / shot travel) set their own contact and finish times.
	var expected_ms := float(battle.get("_attack_finish_time")) * 1000.0
	var contact_ms := float(battle.get("_attack_contact_time")) * 1000.0
	budget = int(expected_ms) + 1500
	check(contact_ms >= 600.0 / float(PRESETS[speed]) - 1.0, "a staged attack never lands before the sheet's own hit frame")
	while Time.get_ticks_msec() - waiting_time < budget:
		await process_frame
		if hit_at < 0:
			var after := int(battle.get("_disp_hp")[opposite_uid])
			var target: Fighter = (battle.get("state") as BattleState).get_by_uid(opposite_uid)
			var bar: Dictionary = battle.get("_info")[1 - side]
			var cue := sounds.slice(mark).any(func(s): return s in ["hit", "hit_weak", "hit_super"])
			var popup := (battle.get("_popups") as Array).any(func(p): return float(p["t"]) < 0.05)
			if cue or popup or after != before_contact:
				hit_at = Time.get_ticks_msec() - waiting_time
				sync = cue and popup and after != before_contact and (bar["num"] as Label).text == "%d / %d" % [after, target.max_hp] and is_equal_approx(bar["k"], float(after) / target.max_hp)
		if int(battle.get("_attack_side")) != side:
			release_at = Time.get_ticks_msec() - waiting_time
			break
		stayed_in_line = stayed_in_line and (battle.get("_msg") as Label).text == caption
		pressed = not pressed
		send_key(KEY_Z, pressed)
	send_key(KEY_Z, false)
	check(hit_at >= contact_ms - 90.0, "rapid input did not advance damage ahead of contact")
	check(hit_at <= contact_ms + 100.0, "the visual damage still landed at contact")
	check(sync, "the impact cue, number, HP text and bar change share one frame")
	check(stayed_in_line and release_at >= expected_ms - 90.0 and release_at <= expected_ms + 150.0 and tex.anim == "idle", "rapid input held the line until the complete recovery and returned to idle")
	var impacts := 0
	for cue in sounds.slice(mark):
		if cue in ["hit", "hit_weak", "hit_super"]:
			impacts += 1
	check(impacts == 1, "exactly one impact cue played")
	print("COMBAT SPEED ", speed, " side=", side, " hit_ms=", hit_at, " recovery_ms=", release_at, " expected_ms=", expected_ms)
	return {"hit_ms": hit_at, "release_ms": release_at, "before_hp": hp, "after_hp": battle.get("_disp_hp")[opposite_uid]}


func test_confirmation_pacing(main: Control) -> void:
	var settings: Dictionary = main.get("settings")
	for speed in PRESETS:
		settings["battle_speed"] = speed
		main.call("start_battle", ["iron_man"], "blot_pair")
		await process_frame
		var battle: Control = main.get("current")
		if not await resolve_to_menu(battle):
			check(false, "pacing fixture reaches its first decision")
			continue
		battle.call("_do_action", {"kind": "move", "move": "punch"})
		if speed == "1x":
			await create_timer(2.8).timeout
			check(battle.get("_waiting") and (battle.get("_msg") as Label).text.contains("used Punch"), "1x leaves routine text in manual mode")
			continue
		var until := Time.get_ticks_msec() + 3500
		while battle.get("mode") != "main" and Time.get_ticks_msec() < until:
			await process_frame
		check(battle.get("mode") == "main" and not battle.get("_waiting"), "%s resolves both regular attacks without any confirmation" % speed)
		var log: Array = battle.get("log_lines")
		check(log.filter(func(line): return str(line).contains("damage")).size() == 2, "grouped hits still leave both damage lines in the log")
		if speed != "2x":
			continue
		var state: BattleState = battle.get("state")
		state.fighter(1).hp = 1
		battle.call("_sync_display")
		battle.call("_do_action", {"kind": "move", "move": "punch"})
		battle.call("_toggle_overlay", "log")
		await create_timer(1.8).timeout
		check(battle.get("_waiting") and (battle.get("_msg") as Label).text.contains("used Punch"), "automatic advancement pauses while the battle log is open")
		battle.call("_close_overlay")
		await create_timer(0.85).timeout
		check(battle.get("_waiting") and (battle.get("_msg") as Label).text.contains("knocked out"), "2x still waits on knock-outs")


func capture() -> void:
	if DisplayServer.get_name() == "headless" or not "--capture" in OS.get_cmdline_user_args():
		return
	await process_frame
	var image := root.get_texture().get_image()
	var out := "user://combat-speed-options.png"
	check(image != null and image.save_png(out) == OK, "rendered Options capture")
	print("COMBAT SPEED CAPTURE ", ProjectSettings.globalize_path(out))


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	AudioServer.set_bus_mute(0, true)
	var saved := "user://combat-speed-regressions-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(SaveGame.save_file(saved, {"settings": {"text_speed": "instant", "battle_speed": ["2x"]}}) == "", "write invalid speed fixture")
	var main := Boot.instantiate()
	main.set("save_path", saved)
	root.add_child(main)
	await process_frame
	var content: ContentDB = main.get("content")
	var settings: Dictionary = main.get("settings")
	check(settings["battle_speed"] == "2x", "missing or invalid legacy speed falls back to 2x")
	var tex := FighterSprite.new()
	tex.set_sheet(load(content.get_character("iron_man").sheet))
	for delta in [1.0 / 30, 1.0 / 60, 1.0 / 120]:
		for rate in [0.25, 0.5, 0.75, 1.0]:
			detect_timers(tex, rate, delta, true)
			detect_timers(tex, rate, delta, false)
	tex.free()

	var opts: SettingsScreen = main.call("open_settings")
	await process_frame
	await process_frame
	await tap(KEY_Q)
	await tap(KEY_Q)
	await tap(KEY_DOWN)
	var row: Rect2 = opts.call("_row_rect", opts.index)
	var footer: Rect2 = opts.call("_row_rect", SettingsScreen.ROWS.size() - 1)
	check(SettingsScreen.ROWS[opts.index][0] == "battle_speed" and SettingsScreen.PANEL.encloses(row) and not footer.intersects(SettingsScreen.INFO), "Battle tab fits speed and Back above the footer")
	check(SettingsScreen.ROWS[opts.index][3].map(func(choice: Array) -> String: return choice[0]) == PRESETS.keys(), "the Options row offers all four speeds in ascending order")
	for speed: String in PRESETS:
		var kept := SaveGame.clean({"settings": {"battle_speed": speed}}, content)["settings"] as Dictionary
		check(kept.get("battle_speed") == speed, "%s survives loading (including both legacy labels)" % speed)
	await tap(KEY_LEFT)
	check(settings["battle_speed"] == "1x", "the player can choose 1x from the default 2x")
	for speed: String in ["2x", "3x", "4x"]:
		await tap(KEY_RIGHT)
		check(settings["battle_speed"] == speed and SaveGame.load_file(saved, content)["progress"]["settings"]["battle_speed"] == speed, "keyboard selects and persists %s" % speed)
	await capture()
	await tap(KEY_RIGHT)
	check(settings["battle_speed"] == "4x", "right clamps at the fastest option")
	await tap(KEY_Z)
	check(settings["battle_speed"] == "1x" and SaveGame.load_file(saved, content)["progress"]["settings"]["battle_speed"] == "1x", "confirm wraps and persists the slowest option")
	await tap(KEY_ESCAPE)
	main.queue_free()
	await process_frame
	main = Boot.instantiate()
	main.set("save_path", saved)
	root.add_child(main)
	await process_frame
	settings = main.get("settings")
	check(settings["battle_speed"] == "1x", "explicit 1x survives a restart")

	var expected_time_scale := Engine.time_scale
	var old_pacing_damage := -1
	for speed: String in PRESETS:
		settings["battle_speed"] = speed
		var multiplier := float(PRESETS[speed])
		for story in [false, true]:
			if story:
				var state_story := Story.new_story("Tempo")
				Story.give_starter(state_story, "iron_man")
				main.get("progress")["story"] = state_story
				main.call("start_story_battle", "blot_pair", 5, "tempo-blot")
			else:
				main.call("start_battle", ["iron_man"], "blot_pair")
			await process_frame
			var battle: Control = main.get("current")
			check(is_equal_approx(battle.get("_combat_speed"), multiplier) and battle.get("story") == story and is_equal_approx(float(battle.call("_attack_rate")), multiplier * 0.5), "Arena and Story use the same local %s FX / attack rates" % speed)
			if not await resolve_to_menu(battle):
				check(false, "combat reached the Fight menu")
				continue
			var state: BattleState = battle.get("state")
			var turn := state.turn
			var pp: int = state.fighter(0).pp["punch"]
			await tap(KEY_Z)
			check(battle.get("mode") == "fight", "real Fight menu opened")
			await tap(KEY_Z)
			check(state.turn == turn + 1 and state.fighter(0).pp["punch"] == pp - 1, "attack charged one turn and one PP")
			check(battle.get("_attack_side") == 0, "player attack started")
			if battle.get("_attack_side") != 0:
				continue
			var beat := await attack_window(battle, 0, speed)
			if not story:
				var removed: int = beat["before_hp"] - beat["after_hp"]
				if old_pacing_damage < 0:
					old_pacing_damage = removed
				else:
					check(removed == old_pacing_damage, "Arena damage is the same at every speed")
			var deadline := Time.get_ticks_msec() + 2600
			while battle.get("_attack_side") != 1 and battle.get("mode") != "main" and Time.get_ticks_msec() < deadline:
				await tap(KEY_Z)
			check(battle.get("_attack_side") == 1, "enemy attack uses the same speed gate")
			if battle.get("_attack_side") == 1:
				await attack_window(battle, 1, speed)
			check(is_equal_approx(Engine.time_scale, expected_time_scale), "combat speed never changes global engine time")
			var stop_start := Time.get_ticks_msec()
			await battle.call("_ko_hit_stop", 1)
			var stop_ms := Time.get_ticks_msec() - stop_start
			check(stop_ms <= int(1000.0 * 0.12 / multiplier) + 60, "%s knock-out hit-stop scales with battle speed (%d ms)" % [speed, stop_ms])
			if speed == "4x":
				check(stop_ms <= 200, "4x knock-out adds no more than 0.2 s (%d ms)" % stop_ms)
	await test_confirmation_pacing(main)
	main.queue_free()
	await process_frame
	for file in [saved, saved + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("COMBAT SPEED RESULT checks=", check_count, " failures=", failures)
	quit(0 if failures == 0 else 1)
