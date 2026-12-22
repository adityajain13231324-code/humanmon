class_name RiftScenes
extends RefCounted
## The Rift opens (the end of Chapter 2, owner 2026-12-21: "have a cutscene for that rift one").
##
## after() runs on the Skysteps when you come back from beating the Rift Warden (the map entry's "after_scene":
## "rift_warden"; main._finish_route_trial leaves story_session["after_scene"] = {"kind": "rift_warden", ...}):
##   1. the Warden folds in on itself and is gone, a blue light flies into your gauntlet (the Space Stone wakes,
##      STEP is learned);
##   2. the camera finds the scar in the sky, which tears open again as a portal drawn in code (rings and a glow over
##      the Rift picture), and RIFT travel is explained in one line; then it folds shut to the scar;
##   3. Jun runs up, says his piece (his talk entry, the Chapter 3 hook) and walks off for good ("skysteps_jun_left").
## It plays once: the after_scene is taken from the session as it starts. Reduced Motion keeps every step short.

const SCENE := "rift_warden"
const WARDEN := "skysteps_rift_warden"
const JUN := "skysteps_jun"
const JUN_FLAG := "skysteps_jun_left"
const JUN_FROM := Vector2i(18, 7)       # he comes up the path from the bridges
const JUN_LEAVES_TO := Vector2i(8, 12)  # and goes back down it
const SPACE := Color("5aa0e0")
const RIFT_TEX := "skysteps_rift.png"
const SCAR_TEX := "skysteps_rift_scar.png"


static func waiting(main: Node) -> bool:
	return str(((main.get("story_session") as Dictionary).get("after_scene", {}) as Dictionary).get("kind", "")) == SCENE


static func _quick(main: Node) -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


static func _overlay(ow: Control, file: String) -> Sprite2D:
	for pair: Array in ow.get("_overlays"):
		if str((pair[1] as Dictionary).get("texture", "")).ends_with(file):
			return pair[0]
	return null


static func after(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var info: Dictionary = story_session.get("after_scene", {})
	story_session.erase("after_scene")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var text: StoryText = ow.get("text")
	var story: Dictionary = (main.get("progress") as Dictionary).get("story", {})
	var lines: Array = (info.get("lines", []) as Array).filter(func(l): return not str(l).contains("RIFT TRAVEL"))
	if dialog == null or player == null:
		return
	var npcs: Dictionary = ow.get("npcs")
	var w: Actor = npcs.get(WARDEN)
	var jun: Actor = npcs.get(JUN)
	if jun != null:
		jun.hide()   # he isn't here yet
	var quick := _quick(main)
	var tree := main.get_tree()
	var world: Node2D = ow.get("_world")
	ow.set("busy", true)
	ow.call("_suspend_movement")
	main.call("ambience_hush")
	await ow.call("cinema_bars", true)
	var at := w.position if w != null else Actor.feet(Vector2i(24, 4))
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	# 1. The Warden folds up like paper and is gone; its Stone's light flies into your gauntlet.
	main.call("sfx", "hit_weak")
	ow.set("cam_shake", 0.0 if quick else 3.0)
	var folds: Array = []
	if text != null:
		folds = ((text.section("npcs").get(WARDEN, {}) as Dictionary).get("after_battle", []) as Array).duplicate()
	if folds.is_empty():
		folds = ["(The Rift Warden folds in on itself, smaller and smaller, like a letter creased too many times.)"]
	await dialog.say(folds)
	if w != null:
		if not quick:
			var fold := w.create_tween().set_parallel()
			fold.tween_property(w, "modulate", Color(0.6, 0.85, 1.8, 0.0), 0.7)
			fold.tween_property(w, "scale", Vector2(0.15, 1.3), 0.7).set_trans(Tween.TRANS_SINE)
			await fold.finished
		w.hide()
	await WardenScenes.stone_light(main, ow, at + Vector2(0, -16), player, quick, SPACE)
	main.call("sfx", "charge")
	await ow.call("screen_flash", 0.7, 0.5)
	if not lines.is_empty():
		await dialog.say(lines)
	# 2. The scar in the sky tears open again, and this time it waits for you.
	var rift := _overlay(ow, RIFT_TEX)
	var scar := _overlay(ow, SCAR_TEX)
	var center := at + Vector2(0, -120)
	if rift != null:
		center = rift.position + rift.texture.get_size() / 2.0
	await ow.call("pan_camera", center + Vector2(0, 20), 1.2)
	main.call("sfx", "charge")
	ow.set("cam_shake", 0.0 if quick else 2.0)
	var portal := _portal(world, center, quick)
	if rift != null:
		rift.visible = true
		rift.self_modulate.a = 0.0
		var open := rift.create_tween().set_parallel()
		open.tween_property(rift, "self_modulate:a", 1.0, 0.05 if quick else 0.7)
		if scar != null:
			open.tween_property(scar, "self_modulate:a", 0.0, 0.05 if quick else 0.5)
		await open.finished
	await ow.call("screen_flash", 0.5, 0.4)
	ow.call("_sfx", "ch3_step_blink")   # the owner's STEP sound, if it's in
	await dialog.say([
		"(The scar in the sky splits open again. This time it doesn't pull at you. It waits.)",
		"(Through it you glimpse Kogane's lanterns, then the rooftops of Hopewell. Every place you've been.)",
		"The Rift answers your Space Stone now! Press %s for the TOWN MAP, pick a place you've been and choose RIFT TRAVEL." % KeyBindings.hint("field_map"),
	])
	# ...and folds shut to a thin scar again.
	var shut := portal.create_tween().set_parallel()
	shut.tween_property(portal, "modulate:a", 0.0, 0.05 if quick else 0.6)
	shut.tween_property(portal, "scale", Vector2(0.2, 1.0), 0.05 if quick else 0.6).set_trans(Tween.TRANS_SINE)
	if rift != null:
		shut.tween_property(rift, "self_modulate:a", 0.0, 0.05 if quick else 0.6)
	if scar != null:
		shut.tween_property(scar, "self_modulate:a", 1.0, 0.05 if quick else 0.6)
	await shut.finished
	portal.queue_free()
	if rift != null:
		rift.self_modulate.a = 1.0
	ow.call("_refresh_overlays")
	# 3. Jun runs up the path, says his piece and goes on ahead.
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	if jun != null and is_instance_valid(jun) and not Story.has(story, JUN_FLAG):
		var from := JUN_FROM
		if from == player.cell or ow.call("_occupant", from) != null:
			from = JUN_FROM + Vector2i.LEFT
		jun.place(from)
		jun.modulate.a = 1.0
		jun.show()
		jun.face(TownMap.dir_name(_toward(player.cell - from)))
		jun.show_emote("!", 0.7, 30.0)
		main.call("sfx", "alert")
		await tree.create_timer(0.1 if quick else 0.4).timeout
		await ow.call("walk_up_to_player", jun)
		dialog.portrait_overrides["Jun"] = "rival_jun"
		var entry: Dictionary = text.pick_talk(JUN, ow.call("_talk_flags")) if text != null else {}
		var said: Array = StoryText.fill_all(entry.get("lines", []), ow.call("_vars"))
		if not said.is_empty():
			await dialog.say(said, "Jun")
		await ow.call("walk_off", jun, JUN_LEAVES_TO)
		Story.set_flag(story, JUN_FLAG)
	main.set("ambience_hushed", false)
	ow.call("_place_npcs_for_flags")
	await ow.call("cinema_bars", false)
	await ow.call("release_camera", 0.5)
	ow.call("_save")   # the map's arrival code (_on_enter) frees movement once every line is said


## The Rift as a door: RiftPortal (rings and a glow drawn in code) over the Rift picture, growing in.
static func _portal(world: Node2D, center: Vector2, quick: bool) -> Node2D:
	var portal := RiftPortal.new()
	portal.quick = quick
	portal.position = center
	portal.z_index = 5
	world.add_child(portal)
	if not quick:
		portal.scale = Vector2(0.1, 0.1)
		var grow := portal.create_tween()
		grow.tween_property(portal, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return portal


static func _toward(d: Vector2i) -> Vector2i:
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))
