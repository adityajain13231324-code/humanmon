extends SceneTree
## Chapter 2 on the real screens: the Windline Ropeway repair quest (Tetsu, the Cable Trail's three towers), the
## ropeway ride up to Skystep Haven and back, Pell opening the Skysteps, the Rift Warden and its Rift overlay.
## godot --headless --fixed-fps 120 --path . -s tests/chapter2_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://chapter2_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func ready_at(id: String) -> OverworldScreen:
	await process_frame
	await process_frame
	for _i in range(2400):
		var w := main.get("current") as OverworldScreen
		if w != null and w.map.id == id:
			if w.dialog.active and not bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_next")
			if not w.busy:
				return w
		await process_frame
	check(false, "Ready at " + id)
	return null


func setup(id: String, spawn := "entrance") -> OverworldScreen:
	var m := TownMap.load_file(PATH % id)
	var p := m.spawn(spawn)
	story["map"] = id
	story["pos"] = [int(p[0]), int(p[1])]
	story["facing"] = str(p[2])
	main.call("show_overworld")
	return await ready_at(id)


## Runs the open dialogue, answering every question with `choice`. Returns all the lines that were shown.
func drive(w: OverworldScreen, choice: int) -> String:
	var heard: Array[String] = []
	for _i in range(6000):
		if not is_instance_valid(w) or main.get("current") != w or not w.busy:
			break
		if bool(w.dialog.get("_choosing")):
			w.dialog.emit_signal("_picked", choice)
		elif w.dialog.active:
			var label: Label = w.dialog.get("_label")
			if label != null and not heard.has(label.text):
				heard.append(label.text)
			w.dialog.emit_signal("_next")
		await process_frame
	return "\n".join(heard)


func talk_to(w: OverworldScreen, id: String, choice := 1) -> String:
	var a: Actor = w.npcs.get(id)
	if a == null:
		check(false, "%s is on %s" % [id, w.map.id])
		return ""
	for d: String in ["down", "up", "left", "right"]:
		var stand: Vector2i = a.cell + TownMap.DIRS[d]
		if not w.map.is_blocked(stand) and w.map.warp_at(stand).is_empty():
			w.player.place(stand)
			w.player.face(OverworldScreen.OPPOSITE[d])
			w.call("_interact")
			return await drive(w, choice)
	check(false, "can stand next to " + id)
	return ""


func walk_into(w: OverworldScreen, point: Vector2i, dir: String) -> void:
	w.player.place(point)
	w.set("_blocked_direction", "")
	w.call("_try_step", dir)
	if w.player.frame_walk:
		w.call("_advance_player", 24)
	await drive(w, 0)


func flags() -> Dictionary:
	return story.get("flags", {})


func data_test() -> void:
	var text := StoryText.load_file()
	var f := {"pagoda_cleared": true}
	check(text.pick_talk("windline_tetsu", f).get("set", []).has("ropeway_quest_started"), "Tetsu hands out the repair quest after the Pagoda")
	f["ropeway_quest_started"] = true
	check(str(text.pick_talk("windline_tetsu", f)["lines"][0]).contains("Gear first"), "Tetsu points at the Gearhouse first")
	f["tower_gear_fixed"] = true
	check(str(text.pick_talk("windline_tetsu", f)["lines"][1]).contains("Brake next"), "then at the windmill")
	f["tower_windmill_fixed"] = true
	check(str(text.pick_talk("windline_tetsu", f)["lines"][1]).contains("Anchor Cage"), "then at the Anchor Cage")
	f["tower_anchor_fixed"] = true
	var done := text.pick_talk("windline_tetsu", f)
	check(done.get("set", []).has("ropeway_fixed") and str(done.get("event", "")) == "ropeway_ride", "all three towers fixed: the ropeway runs")
	check(text.pick_talk("cable_winch", {"tower_windmill_fixed": true}).get("set", []).is_empty(), "no lifting the cable without Kratos")
	check(text.pick_talk("cable_winch", {"kratos_joined": true}).get("set", []).is_empty(), "no lifting the cable before the brake is set")
	var lift := text.pick_talk("cable_winch", {"kratos_joined": true, "tower_windmill_fixed": true})
	check(str(lift.get("event", "")) == "anchor_lift" and (lift.get("scene", {}) as Dictionary).has("boom"), "with Kratos and the brake set, the winch plays the lifting scene")
	check(ResourceLoader.exists(AnchorLift.LIFT_SHEET), "Kratos's lifting frames are in the game")
	check(Story.WARDEN_STONES.get("rift_warden_defeated", "") == "space", "the Rift Warden guards the Space Stone")
	var s := Story.new_story("Sky")
	check(Story.awaken_for_flag(s, "rift_warden_defeated") == "space", "beating the Rift Warden wakes the Space Stone")
	for id in ["windline_cable_trail", "skystep_haven", "skysteps"]:
		check(Story.MAPS.has(id) and Story.LARGE_ROUTE_MAPS.has(id), "%s is a Story map" % id)
		var m := TownMap.load_file(PATH % id)
		check(m.errors.is_empty() and text.check_map(m).is_empty(), "%s loads and everyone on it has lines" % id)
	for id in ["haven_workshop", "haven_lodge"]:
		check(Story.MAPS.has(id), "%s is a Story map" % id)
		var room := TownMap.load_file(PATH % id)
		check(room.errors.is_empty() and text.check_map(room).is_empty() and room.width * 32 <= 640 and room.height * 32 <= 448,
				"%s loads, fits the screen and everyone in it has lines" % id)
	var haven := TownMap.load_file(PATH % "skystep_haven")
	var lodge_door := haven.warp_at(Vector2i(32, 22))
	check(str(lodge_door.get("to", "")) == "haven_lodge" and str(lodge_door.get("require_flag", "")) == "rift_warden_defeated",
			"the Lodge stays shut until the islands stop drifting")
	check(str(haven.warp_at(Vector2i(20, 8)).get("to", "")) == "haven_workshop", "Pell's Workshop door leads inside")
	check(haven.music == "skystep_haven" and haven.music_fallback == "town", "the Haven asks for its own song and falls back to the town's")
	var trail := TownMap.load_file(PATH % "windline_cable_trail")
	var spins := trail.overlays.filter(func(o: Dictionary) -> bool: return o.has("spin"))
	check(spins.size() == 1 and str(spins[0].get("show_if", "")) == "tower_windmill_fixed", "the clean sails turn once the brake is fixed")
	var db: ContentDB = main.get("content")
	check(db.get_character("rift_warden") != null and db.get_character("rift_warden").kind == "boss", "the Rift Warden is a boss")
	for e in ["cable_gear_blot", "skysteps_rook", "skysteps_ines", "rift_warden"]:
		check(db.encounters.has(e), "encounter %s exists" % e)


func ridge_test() -> void:
	Story.set_flag(story, "pagoda_cleared")
	Story.set_flag(story, "kratos_joined")
	var w := await setup("windline_ridge", "from_cable_trail")
	if w == null:
		return
	await walk_into(w, Vector2i(30, 10), "right")
	w = main.get("current") as OverworldScreen
	check(w.map.id == "windline_ridge", "the Cable Trail is roped off until Tetsu asks for help")
	var said := await talk_to(w, "windline_tetsu")
	check(said.contains("GEARHOUSE") and Story.has(story, "ropeway_quest_started"), "Tetsu reads Pell's kite letter and starts the quest")
	await walk_into(w, Vector2i(30, 10), "right")
	w = await ready_at("windline_cable_trail")


func trail_test() -> void:
	var w := main.get("current") as OverworldScreen
	if w == null or w.map.id != "windline_cable_trail":
		check(false, "reached the Cable Trail")
		return
	check(w.npcs.has("cable_gear_blot"), "the gear-gulping blob sits at the Gearhouse door")
	check(w.map.is_blocked(Vector2i(23, 7)) or w.get("_reveal_walls").has(Vector2i(23, 7)), "hard ink seals the windmill hatch")
	Story.set_flag(story, "tower_gear_fixed")
	w.call("_place_npcs_for_flags")
	check(not w.npcs.has("cable_gear_blot"), "the blob is gone once the gear is back")
	check(not Story.has(story, "tower_windmill_fixed"), "the windmill brake is still stuck behind the ink")
	# REVEAL on the hatch for real: Pip must be there straight away, without leaving the map
	# (found by tests/bot_playthrough.gd: he only appeared after walking out and back in).
	Story.awaken_stone(story, FieldPowers.REVEAL_STONE)
	w.player.place(Vector2i(23, 8))
	w.player.face("up")
	w.call("_interact")
	await drive(w, 0)
	check(Story.has(story, FieldPowers.flag("windmill_brake_ink")), "REVEAL melts the hard ink on the windmill hatch")
	check(w.npcs.has("cable_pip"), "Pip is there as soon as the ink melts, without leaving the Cable Trail")
	w = await setup("windline_cable_trail")
	if w == null:
		return
	check(not w.map.is_blocked(Vector2i(23, 7)), "the melted hatch stays open")
	check(str(main.get("music_now")) == "cable_trail", "the Cable Trail plays its own song")
	var pip := await talk_to(w, "cable_pip")
	check(pip.contains("brake lever") and Story.has(story, "tower_windmill_fixed"), "Pip sets the windmill brake once you melt the ink")
	var winch := await talk_to(w, "cable_winch")
	check(winch.contains("Kratos") and Story.has(story, "tower_anchor_fixed"), "Kratos lifts the cable back onto the sheave")
	check(winch.contains("BOOM") and winch.contains("Tetsu"), "the lift scene plays to its end and says where to go next")
	var slack_shows := true
	var seated_shows := false
	for pair: Array in w.get("_overlays"):
		var path := ((pair[0] as Sprite2D).texture as Texture2D).resource_path
		if path.contains("anchor_cable_slack"):
			slack_shows = (pair[0] as Sprite2D).visible
		if path.contains("anchor_cable_seated"):
			seated_shows = (pair[0] as Sprite2D).visible
	check(seated_shows and not slack_shows, "after the lift the cable sits in its sheave (no slack cable picture)")
	var kratos_left := true
	for n in (w.get("_actors") as Node).get_children():
		if n is Actor and (n as Actor).actor_id == "anchor_kratos" and not n.is_queued_for_deletion():
			kratos_left = false
	check(kratos_left and not w.busy, "Kratos goes back into the gauntlet and you can walk again")


func ride_test() -> void:
	# the owner's Chapter 2 songs: all present, loops start where the song's intro ends, the ride cue plays once
	for t in ["kogane_approach", "cable_trail", "ropeway_ride", "skystep_haven", "skysteps", "rift_warden_battle", "valgrim_battle", "stone_awaken_jingle"]:
		check(bool(main.call("has_music", t)), "the %s song is in the game" % t)
	var haven_song := main.call("music_stream", "skystep_haven", true) as AudioStreamOggVorbis
	check(haven_song != null and haven_song.loop and is_equal_approx(haven_song.loop_offset, 10.44), "the Haven song plays its intro once, then loops")
	var boss_song := main.call("music_stream", "rift_warden_battle", true) as AudioStreamOggVorbis
	check(boss_song != null and is_equal_approx(boss_song.loop_offset, 5.53), "the Rift Warden theme loops after its opening hit")
	Story.set_flag(story, StormLesson.FLAG)   # the plain ride: Valgrim's storm has its own test (storm_lesson_test)
	var w := await setup("windline_ridge", "from_ropeway")
	if w == null:
		return
	var said := await talk_to(w, "windline_tetsu", 0)
	check(Story.has(story, "ropeway_fixed") and Story.has(story, "skystep_haven_open"), "Tetsu declares the ropeway fixed")
	w = await ready_at("skystep_haven")
	check(w != null and Story.has(story, "rode_ropeway"), "riding the ropeway arrives at Skystep Haven")
	if w == null:
		return
	check(str(main.get("music_now")) == "skystep_haven", "Skystep Haven plays its own song")
	await walk_into(w, Vector2i(25, 1), "up")
	w = main.get("current") as OverworldScreen
	check(w.map.id == "skystep_haven", "Nell won't let you onto the Skysteps before Pell says so")
	var pell := await talk_to(w, "haven_pell")
	check(pell.contains("Rift") and Story.has(story, "skysteps_open"), "Pell explains the Rift and opens the Skysteps")
	await walk_into(w, Vector2i(25, 1), "up")
	w = await ready_at("skysteps")
	if w == null:
		return
	check(str(main.get("music_now")) == "skysteps", "the Skysteps play their own song")
	check(w.npcs.has("skysteps_rift_warden") and str(w.npcs["skysteps_rift_warden"].data.get("encounter", "")) == "rift_warden", "the Rift Warden waits in the stone ring")
	var overlays: Array = w.get("_overlays")
	check(overlays.size() == 2 and (overlays[0][0] as Sprite2D).visible and not (overlays[1][0] as Sprite2D).visible, "the Rift is open in the sky")
	Story.set_flag(story, "rift_warden_defeated")
	w.call("_place_npcs_for_flags")
	check(not (overlays[0][0] as Sprite2D).visible and (overlays[1][0] as Sprite2D).visible, "after the Warden only a thin scar is left")
	check(not w.npcs.has("skysteps_rift_warden") and w.npcs.has("skysteps_jun"), "the Warden is gone and Jun is waiting")
	# and back down again
	w = await setup("skystep_haven", "from_ropeway")
	if w == null:
		return
	await talk_to(w, "haven_attendant", 0)
	w = await ready_at("windline_ridge")
	check(w != null and w.player.cell == Vector2i(16, 10), "the ropeway brings you back down to the ridge station")


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 6.0
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	settings["reduced_motion"] = true
	story = Story.new_story("Ch2 QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "sable_ink_warden_defeated"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	data_test()
	await ridge_test()
	await trail_test()
	await ride_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("CHAPTER 2: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
