extends SceneTree
## Drives the actual Training Fight/Jutsu menus. One speed per invocation,
## e.g. HUMANMON_STUDIO_SPEED=1x godot --path . -s res://tests/shinobi_studio_live.gd

const Boot := preload("res://scenes/boot/main.tscn")
const Studio := preload("res://scripts/ui/shinobi_move_catalog.gd")
const TIERS := {"1x": 0.5, "2x": 1.0, "3x": 1.5, "4x": 2.0}
const IDS := ["naruto", "sasuke", "kakashi", "itachi", "madara", "minato", "rock_lee", "gaara"]

var _fail := 0
var _checks := 0
var _motions := 0
var _main: Control
var _capture_root := OS.get_environment("HUMANMON_STUDIO_CAPTURES")
var _requested := OS.get_environment("HUMANMON_STUDIO_SPEED")
var _fighter_filter := OS.get_environment("HUMANMON_STUDIO_FIGHTER")


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fail += 1
		printerr("FAIL shinobi live: ", msg)


func _press(battle: Control, label: String) -> bool:
	for child in (battle.get("_menu_area") as Control).get_children():
		if child is Button and child.text.to_upper() == label.to_upper() and not child.disabled:
			child.pressed.emit()
			return true
	return false


func _settle(battle: Control) -> bool:
	var limit := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < limit:
		if battle.get("mode") == "main":
			return true
		battle.call("_do_advance")
		await process_frame
	return battle.get("mode") == "main"


func _run() -> void:
	if _capture_root.is_empty():
		_capture_root = OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if not TIERS.has(_requested):
		_requested = "1x"
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	if "--accelerated" in OS.get_cmdline_user_args():
		Engine.time_scale = 2.0
	AudioServer.set_bus_mute(0, true)
	_main = Boot.instantiate()
	_main.set("save_path", "user://shinobi-studio-%s-%d.json" % [_requested, OS.get_process_id()])
	root.add_child(_main)
	await process_frame
	var settings: Dictionary = _main.get("settings")
	settings["battle_speed"] = _requested
	settings["text_speed"] = "instant"
	settings["reduced_motion"] = "--reduced-motion" in OS.get_cmdline_user_args()
	var db: ContentDB = _main.get("content")
	for id in IDS:
		if not _fighter_filter.is_empty() and id != _fighter_filter:
			continue
		var d := db.get_character(id)
		_check(d != null and d.moves.size() == 4 and d.special_moves.size() == 1, "correct live roster and five moves for " + id)
		if d == null:
			continue
		_main.call("start_training", id)
		await process_frame
		var battle: Control = _main.get("current")
		if not await _settle(battle):
			_check(false, "can't enter Training commands for " + id)
			continue
		_check(is_equal_approx(float(battle.get("_combat_speed")), float(TIERS[_requested])), "right configured combat speed for " + id)
		for move_id: String in d.moves:
			await _exercise(battle, id, move_id, false)
		for move_id: String in d.special_moves:
			await _exercise(battle, id, move_id, true)
	_check(_motions == (40 if _fighter_filter.is_empty() else 5), "all selected attack cards ran")
	print("SHINOBI LIVE %s moves=%d checks=%d failures=%d" % [_requested, _motions, _checks, _fail])
	quit(0 if _fail == 0 else 1)


func _exercise(battle: Control, id: String, move_id: String, jutsu: bool) -> void:
	var state: BattleState = battle.get("state")
	var sprite: FighterSprite = battle.get("_sprite")[0]["tex"]
	var victim: Fighter = state.fighter(1)
	var hero := state.fighter(0)
	var hp := victim.hp
	var turn := state.turn
	var pp: int = hero.pp[move_id]
	var art := (sprite.texture as AtlasTexture).atlas
	var name := state.content.get_move(move_id).name
	var before_audio: int = (_main.get("sfx_log") as Array).size()
	var menus := _press(battle, "SPECIAL") and _press(battle, "JUTSU") if jutsu else _press(battle, "FIGHT")
	var correct_mode: bool = battle.get("mode") == ("jutsu" if jutsu else "fight")
	var start := Time.get_ticks_msec()
	_check(menus and correct_mode and _press(battle, name), move_id + " through the real Battle/Training move card")
	var clip := sprite.authored_studio_clip()
	_check(clip.get("move_id") == move_id, move_id + " selects the authored actor and effects")
	if clip.is_empty():
		await _settle(battle)
		return
	var timing := Studio.frame_starts(clip, float(TIERS[_requested]))
	var contact := int(clip["hit_frames"][0])
	var expected_contact := timing[contact]
	_check(is_equal_approx(sprite.authored_studio_contact_seconds(), expected_contact)
		and is_equal_approx(sprite.attack_seconds(), timing[-1]), move_id + " samples the selected timing table")
	var shown: Dictionary
	var landed := false
	var elapsed := -1.0
	while Time.get_ticks_msec() - start < 9000 and battle.get("mode") != "main":
		if sprite.is_authored_attack():
			shown[sprite.frame] = true
			if not landed and sprite.frame >= contact:
				landed = true
				elapsed = float(Time.get_ticks_msec() - start) / 1000.0 * Engine.time_scale
				if (jutsu or move_id == "rock_lee_primary_lotus") and not _capture_root.is_empty() and DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					var image := root.get_texture().get_image()
					_check(image != null and image.save_png(_capture_root.path_join("%s-%s.png" % [move_id, _requested])) == OK,
						move_id + " viewport captured")
		battle.call("_do_advance")
		await process_frame
	_check(landed and shown.size() >= 5 and absf(elapsed - expected_contact) <= 0.22,
		"%s reaches the timed contact visual (expected %.3fs, saw %.3fs)" % [move_id, expected_contact, elapsed])
	_check(sprite.anim == "idle" and (sprite.texture as AtlasTexture).atlas == art and battle.get("mode") == "main", move_id + " recovers to its same original idle")
	_check(state.turn == turn + 1 and hero.pp[move_id] == pp and victim.hp == hp and state.result == "", move_id + " no Training rules or resource changes")
	var played: Array = (_main.get("sfx_log") as Array).slice(before_audio).filter(func(s): return str(s).begins_with("shinobi_"))
	var expected_count: int = (clip["audio_cues"] as Array).filter(func(c): return c["cue"] != "sfx_silence_lock").size()
	_check(played.size() == expected_count, move_id + " dispatches every coded cue once")
	_motions += 1
