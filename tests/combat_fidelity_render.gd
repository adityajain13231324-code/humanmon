extends SceneTree
## Real Arena menu, fight, timing and viewport captures. Run windowed, off-screen, with a disposable APPDATA.
const BOOT := preload("res://scenes/boot/main.tscn")
const Catalog := preload("res://scripts/ui/move_strip_catalog.gd")
var _main: Control
var _checks := 0
var _fails := 0
var _save := ""
var _artifacts := OS.get_environment("HUMANMON_TEST_ARTIFACTS")


func _initialize() -> void:
	call_deferred("_run")


func _check(result: bool, detail: String) -> void:
	_checks += 1
	if not result:
		_fails += 1
	print("COMBAT FIDELITY ", "PASS " if result else "FAIL ", detail)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame


func _capture(name: String, crop := Rect2i()) -> void:
	if DisplayServer.get_name() == "headless" or _artifacts.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and crop.has_area():
		var scale := Vector2(image.get_size()) / Vector2(640, 360)
		image = image.get_region(Rect2i(Vector2(crop.position) * scale, Vector2(crop.size) * scale))
	_check(image != null and image.save_png(_artifacts.path_join(name + ".png")) == OK, "capture " + name)


func _find_button(where: Node, text: String) -> Button:
	for node in where.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and not button.disabled and button.text.to_lower().contains(text.to_lower()):
			return button
	return null


func _preview_roster() -> void:
	_main.call("show_arena")
	await _frames(4)
	var arena: Control = _main.get("current")
	var db: ContentDB = _main.get("content")
	var all_rows: Array = arena.get("_rows")
	_check(not ContentDB.ROSTER.has("gojo_awakened") and not ContentDB.ROSTER.has("batman_batmobile"), "Awakened Gojo and Batmobile are not selectable fighters")
	for row_idx in all_rows.size():
		var row: Dictionary = all_rows[row_idx]
		var id: String = row["id"]
		var actor := db.get_character(id)
		if actor == null or actor.sheet.is_empty():
			continue
		var b: Button = row["main"]
		if not b.visible:
			await _key(KEY_PAGEDOWN)
			await _frames(3)
		b.grab_focus()
		await _frames(3)
		var tex: FighterSprite = arena.get("_sprite")
		var atlas := tex.texture as AtlasTexture if tex != null else null
		_check(atlas != null and atlas.atlas.resource_path == actor.sheet, "%s loaded its own picker artwork" % id)
		if atlas == null:
			continue
		_check(atlas.region.size.x < 128.0 or tex.size == Vector2(128, 128), "%s is not downsampled in HD preview" % id)
		var repaired := {"goku": Vector2i(72, 17), "kratos": Vector2i(30, 84), "batman_arkham": Vector2i(73, 72)}
		if repaired.has(id):
			var pixels := atlas.atlas.get_image()
			_check(pixels != null and pixels.get_pixelv(repaired[id]).a > 0.9, "%s retains the repaired silhouette pixel in the imported atlas" % id)
		if DisplayServer.get_name() != "headless" and not _artifacts.is_empty():
			await create_timer(0.22).timeout
			await _capture("preview-" + id, Rect2i(274, 44, 160, 131))


## Battle animations run on real time, so give up by the clock (20 s), not after a fixed number of presses.
func _advance_until_ready(battle: Control) -> void:
	var until := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until:
		if battle.get("mode") == "main" and not bool(battle.get("_busy")):
			return
		await _key(KEY_Z)


func _run_attack(fighter: String, move: String, speed: String, transformed := false, special := false) -> float:
	var settings := _main.get("settings") as Dictionary
	settings["battle_speed"] = speed
	var progress := _main.get("progress") as Dictionary
	progress["humanmons"][fighter] = {"level": 12, "xp": 0}
	_main.call("start_battle", [fighter], "big_blot")
	await _frames(5)
	var battle: Control = _main.get("current")
	await _advance_until_ready(battle)
	if transformed:
		var special_btn := _find_button(battle, "special")
		if special_btn == null:
			_check(false, "Gojo has a Special menu with Transform")
			return -1.0
		special_btn.grab_focus()
		await _key(KEY_ENTER)
		await _frames(2)
		var transform_btn := _find_button(battle, "transform")
		if transform_btn == null:
			_check(false, "Gojo can use Transform")
			return -1.0
		transform_btn.grab_focus()
		await _key(KEY_ENTER)
		await _advance_until_ready(battle)
		var hero := (battle.get("state") as BattleState).fighter(0)
		var hero_tex := (battle.get("_sprite") as Array)[0]["tex"] as FighterSprite
		var form_atlas := hero_tex.texture as AtlasTexture
		_check(hero.transformed and hero.def.transform_name == "Awakened Gojo" and form_atlas.atlas.resource_path == hero.def.sheet_transform, "actual Transform shows the Awakened Gojo studio art")
		await _capture("awakened-gojo")
	var fight := _find_button(battle, "special" if special else "fight")
	_check(battle.get("mode") == "main" and fight != null, "%s entered real Arena battle" % fighter)
	if fight == null:
		return -1.0
	fight.grab_focus()
	await _key(KEY_ENTER)
	await _frames(3)
	if special:
		var deploy := _find_button(battle, "batmobile")
		_check(deploy != null, "Arkham Batman has a Batmobile submenu under Special")
		if deploy == null:
			return -1.0
		deploy.grab_focus()
		await _key(KEY_ENTER)
		await _frames(3)
		await _capture("arkham-batmobile-special")
	var attack_name: String = (_main.get("content") as ContentDB).get_move(move).name
	var attack := _find_button(battle, attack_name)
	_check(battle.get("mode") == ("batmobile" if special else "fight") and attack != null, "%s can select %s from the correct menu" % [fighter, attack_name])
	if attack == null:
		return -1.0
	var actor: FighterSprite = (battle.get("_sprite") as Array)[0]["tex"]
	var idle_atlas := (actor.texture as AtlasTexture).atlas
	attack.grab_focus()
	var start := Time.get_ticks_msec()
	await _key(KEY_ENTER)
	var atlas := actor.texture as AtlasTexture
	_check(actor.anim == "attack" and atlas != null and atlas.atlas != idle_atlas, "%s dispatches matching effect artwork" % fighter)
	if actor.anim != "attack":
		return -1.0
	var captured := false
	var deadline := start + 5000
	var visible_frames: Dictionary = {}
	var contact := int(Catalog.find(fighter, move, transformed).get("contact", 4))
	while actor.anim == "attack" and Time.get_ticks_msec() < deadline:
		visible_frames[actor.frame] = true
		if not captured and actor.frame >= contact:
			await _capture("%s-%s-contact" % [fighter, speed])
			captured = true
		await process_frame
	var elapsed := float(Time.get_ticks_msec() - start) / 1000.0
	_check(captured and actor.anim == "idle" and (actor.texture as AtlasTexture).atlas == idle_atlas and visible_frames.size() >= 8, "%s %s reaches contact, shows distinct frames and restores idle (%.2fs, %d sampled)" % [fighter, speed, elapsed, visible_frames.size()])
	return elapsed


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	var audio_capture: AudioEffectRecord
	if DisplayServer.get_name() != "headless" and not _artifacts.is_empty():
		audio_capture = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, audio_capture)
		audio_capture.set_recording_active(true)
	AudioServer.set_bus_mute(0, true)
	_main = BOOT.instantiate()
	_save = "user://combat-fidelity-%d.json" % OS.get_process_id()
	_main.set("save_path", _save)
	root.add_child(_main)
	await _frames(4)
	(_main.get("settings") as Dictionary)["text_speed"] = "instant"
	await _preview_roster()
	var slow := await _run_attack("kratos", "blades_of_chaos_cyclone", "1x")
	var fast := await _run_attack("kratos", "blades_of_chaos_cyclone", "2x")
	_check(slow > 0.0 and fast > 0.0 and absf(slow - fast * 2.0) <= 0.20, "normal speed preserves twice the animation time (%.2fs vs %.2fs)" % [slow, fast])
	await _run_attack("goku", "kamehameha", "1x")
	await _run_attack("gojo_satoru", "hollow_purple", "1x", true)
	await _run_attack("batman_arkham", "batmobile_pursuit_ram", "1x", false, true)
	if audio_capture != null:
		var wav := audio_capture.get_recording()
		audio_capture.set_recording_active(false)
		_check(wav != null and wav.stereo and wav.save_to_wav(_artifacts.path_join("combat-test-mix.wav")) == OK, "rendered game-only mix captured")
	_main.queue_free()
	await _frames(4)
	for path in [_save, _save + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("COMBAT FIDELITY RESULT checks=", _checks, " failures=", _fails)
	quit(0 if _fails == 0 else 1)
