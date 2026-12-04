extends SceneTree
## Original roster only; the separate Shinobi matrix validates its multi-layer renderer.
## Run rendered with -- --1x, --2x, --3x or --4x. Use a disposable profile.
const Boot := preload("res://scenes/boot/main.tscn")
const Catalog := preload("res://scripts/ui/move_strip_catalog.gd")
var speed := "1x"
var builds := 0
var moves := 0
var authored := 0
var failures := 0
var captures := ""
var main: Control

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", detail)

func _press(battle: Control, text: String) -> bool:
	for node in (battle.get("_menu_area") as Control).get_children():
		if node is Button and node.text.to_upper() == text.to_upper() and not node.disabled:
			node.pressed.emit()
			return true
	return false

func _settle(battle: Control, seconds := 5.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while battle.get("mode") != "main" and Time.get_ticks_msec() < deadline:
		battle.call("_do_advance")
		await process_frame
	return battle.get("mode") == "main"

func _attack(battle: Control, move_id: String, special: bool) -> void:
	var state := battle.get("state") as BattleState
	var hero := state.fighter(0)
	var dummy := state.fighter(1)
	var move_def := state.content.get_move(move_id)
	var tex := (battle.get("_sprite") as Array)[0]["tex"] as FighterSprite
	var idle := (tex.texture as AtlasTexture).atlas
	var expected := Catalog.find(hero.def.id, move_id, hero.transformed)
	var label := "%s/%s/%s/%s" % [hero.def.id, move_id, "form" if hero.transformed else "base", speed]
	var previous_turn := state.turn
	var previous_pp: Variant = hero.pp.get(move_id)
	var previous_hp := dummy.hp
	if special:
		_expect(_press(battle, "SPECIAL") and _press(battle, "BATMOBILE"), label + ": menu")
	else:
		_expect(_press(battle, "FIGHT"), label + ": menu")
	var start := Time.get_ticks_msec()
	var selected := _press(battle, move_def.name)
	_expect(selected, label + ": enabled move card")
	if not selected:
		battle.call("_show_main")
		return
	var seen: Dictionary = {}
	var reached := false
	var correct_asset := false
	while battle.get("mode") != "main" and Time.get_ticks_msec() - start < 7500:
		if tex.anim == "attack":
			seen[tex.frame] = true
			if not expected.is_empty():
				var active := tex.texture as AtlasTexture
				correct_asset = active != null and active.atlas == expected["texture"]
				if not reached and tex.frame >= int(expected["contact"]):
					reached = true
					if not captures.is_empty():
						await RenderingServer.frame_post_draw
						var image := root.get_texture().get_image()
						var size := image.get_size()
						var crop := image.get_region(Rect2i(0, size.y / 9, size.x, size.y * 2 / 3))
						_expect(crop.save_png(captures.path_join(label.replace("/", "_") + ".png")) == OK, label + ": capture")
		battle.call("_do_advance")
		await process_frame
	moves += 1
	if not expected.is_empty():
		authored += 1
		_expect(correct_asset and reached and seen.size() >= 3, label + ": authored art and contact")
	_expect(not seen.is_empty() and tex.anim == "idle" and (tex.texture as AtlasTexture).atlas == idle and battle.get("mode") == "main", label + ": attack ends on the right idle")
	_expect(state.turn == previous_turn + 1 and hero.pp.get(move_id) == previous_pp and dummy.hp == previous_hp and state.result.is_empty(), label + ": one practice turn without HP or PP loss")
	print("PLAYED ", label, " sampled=", seen.size(), " ms=", Time.get_ticks_msec() - start)

func _run() -> void:
	root.unfocusable = true
	AudioServer.set_bus_mute(0, true)
	for candidate in ["1x", "2x", "3x", "4x"]:
		if "--" + candidate in OS.get_cmdline_user_args():
			speed = candidate
	captures = OS.get_environment("HUMANMON_MATRIX_ARTIFACTS")
	main = Boot.instantiate() as Control
	main.set("save_path", "user://full-matrix-%d.json" % OS.get_process_id())
	root.add_child(main)
	await process_frame
	await process_frame
	var settings := main.get("settings") as Dictionary
	settings["text_speed"] = "instant"
	settings["battle_speed"] = speed
	var db := main.get("content") as ContentDB
	var players := 0
	for id: String in ContentDB.ROSTER:
		var d := db.get_character(id)
		if d.preview_only or d.special_group == "jutsu" or (OS.has_environment("HUMANMON_QA_FIGHTER") and id != OS.get_environment("HUMANMON_QA_FIGHTER")):
			continue
		players += 1
		main.call("start_training", id)
		await process_frame
		var battle := main.get("current") as Control
		var ready := await _settle(battle)
		_expect(ready, id + ": ready")
		if not ready:
			continue
		builds += 1
		for move_id: String in d.moves:
			await _attack(battle, move_id, false)
		for move_id: String in d.special_moves:
			await _attack(battle, move_id, true)
		if not d.transform_name.is_empty():
			var transformed := _press(battle, "SPECIAL") and _press(battle, "TRANSFORM")
			var form_ready := await _settle(battle)
			var state := battle.get("state") as BattleState
			_expect(transformed and form_ready and state.fighter(0).transformed, id + ": actual transformation")
			if state.fighter(0).transformed:
				builds += 1
				for move_id: String in d.moves:
					await _attack(battle, move_id, false)
				for move_id: String in d.special_moves:
					await _attack(battle, move_id, true)
	main.queue_free()
	await process_frame
	if not OS.has_environment("HUMANMON_QA_FIGHTER"):
		_expect(players == 21 and builds > players and moves >= 160 and authored >= 160, "full roster and all authored moves")
	print("FULL RENDER QA ", speed, " fighters=", players, " forms=", builds, " moves=", moves, " authored=", authored, " failures=", failures)
	quit(0 if failures == 0 else 1)