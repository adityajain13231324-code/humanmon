extends SceneTree
## Integrated destination playtest (uses a unique, disposable save).
## godot --headless --fixed-fps 120 --path . -s tests/route1_destinations_live.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const BOSS := "sable_ink_warden_defeated"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://route_destinations_live_%d.json" % Time.get_ticks_usec()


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
	for _i in range(1200):
		var w := main.get("current") as OverworldScreen
		if w != null and w.map.id == id:
			if w.dialog.active and not bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_next")
			if not w.busy:
				return w
		await process_frame
	check(false, "Ready at " + id)
	return null


func setup(id: String) -> OverworldScreen:
	var m := TownMap.load_file(PATH % id)
	var p := m.spawn("entrance")
	story["map"] = id
	story["pos"] = [int(p[0]), int(p[1])]
	story["facing"] = str(p[2])
	main.call("show_overworld")
	return await ready_at(id)


func drive(w: OverworldScreen, choice: int) -> String:
	var heard: Array[String] = []
	for _i in range(1800):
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


func interact(w: OverworldScreen, point: Vector2i, facing: String, choice := 0) -> String:
	w.player.place(point)
	w.player.face(facing)
	w.call("_interact")
	return await drive(w, choice)


func fork_test() -> void:
	var w := await setup("route1_fork")
	if w == null:
		return
	var captures := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(captures.path_join("fork-arrival.png")) == OK, "Capture the entry sign from the southern path")
	var south := await interact(w, Vector2i(23, 29), "left")
	check(south.contains("WINDBREAK TRAIL") and south.contains("Follow the stones north"), "Southern board is readable from the route")
	var west := await interact(w, Vector2i(22, 10), "up")
	var east := await interact(w, Vector2i(25, 10), "up")
	var north := await interact(w, Vector2i(24, 5), "right")
	check(west.contains("SABLE INK CAVE") and east.contains("KOGANE CROSSING") and north.contains("WINDLINE RIDGE"), "All three direction boards can be read from the walking route")
	w.player.place(Vector2i(23, 10))
	w.player.face("up")
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(captures.path_join("fork-junction.png")) == OK, "Capture the decision point")
	for warp: Dictionary in w.map.warps:
		var cell := Vector2i(int(warp["x"]), int(warp["y"]))
		var approach := cell + Vector2i.UP if cell.y == 35 else cell + Vector2i.DOWN
		check(not w.map.find_path(Vector2i(23, 34), approach, {}).is_empty() or approach == Vector2i(23, 34), "The marked route still leads to " + str(warp["to"]))


func town_test() -> void:
	var w := await setup("kogane_crossing")
	if w == null:
		return
	check(w.atmo.music_track() == "kogane_crossing", "Kogane selects its own town music")
	story["hp"] = {"iron_man": 2}
	w.player.place(Vector2i(12, 32))
	w.call("_try_step", "up")
	w = await ready_at("kogane_clinic")
	if w == null:
		return
	check(w.player.cell == Vector2i(8, 10), "Clinic door goes to the walkable front mat")
	await interact(w, Vector2i(8, 7), "up", 0)
	check(not story.has("hp"), "Interacting across the real double counter restores the party")
	w.player.place(Vector2i(8, 10))
	w.call("_try_step", "down")
	w = await ready_at("kogane_crossing")
	if w == null:
		return
	check(w.player.cell == Vector2i(12, 32), "Leaving the clinic places the player outside its red-roofed door")

	w.player.place(Vector2i(20, 46))
	w.call("_try_step", "up")
	w = await ready_at("kogane_tea_stall")
	if w == null:
		return
	var bag: Dictionary = (story["bag"] as Dictionary).duplicate()
	var first := await interact(w, Vector2i(8, 8), "up")
	check(first.contains("brass pin") and not Story.has(story, "kogane_rubbing_read"), "Ayame does not reveal the later clue prematurely")
	Story.set_flag(story, "comet_hollow_linked")
	var line := await interact(w, Vector2i(8, 8), "up")
	var after := await interact(w, Vector2i(8, 8), "up")
	check(line.contains("before the comet") and after.contains("sixth"), "Ayame connects the comet clue and follows up on revisit")
	var reloaded: Dictionary = SaveGame.load_file(file, main.get("content")).get("progress", {}).get("story", {})
	check(Story.has(reloaded, "kogane_rubbing_read") and reloaded.get("map") == "kogane_tea_stall", "Shop location and lore persist to the disposable save")
	check(story["bag"] == bag, "The lore does not grant an item")


func battle_menu(b: Control, allow_end := false) -> bool:
	for _i in range(720):
		if (b.get("mode") == "main" or (allow_end and b.get("mode") == "end")) and not bool(b.get("_busy")):
			return true
		b.call("_do_advance")
		await process_frame
	return false


func cave_test() -> void:
	var w := await setup("sable_ink_cave")
	if w == null:
		return
	check(w._wild_cells.size() >= 4 and w._wild_cells.all(func(c: Vector2i): return c.y > 13 and not w.map.is_blocked(c) and w.map.warp_at(c).is_empty()), "Cave habitat has usable cells outside the boss chamber")
	check(w.spawn_wild_at("batman", Vector2i(7, 8), 9) == null, "Direct spawns respect the boss chamber")
	check(w.atmo.music_track() == "sable_ink_cave" and w.blots.is_empty() and w.wilds.is_empty(), "Cave atmosphere loads without random battles")
	var line := await interact(w, Vector2i(7, 8), "up", 1)
	check(line.contains("Guard") and main.get("current") == w, "Warden warns about the ring; decline is safe")
	story["humanmons"]["iron_man"]["level"] = 11   # about the level a Lv12 Warden asks for
	story["humanmons"]["iron_man"]["moves"] = ["punch", "laser", "repulsor_jab", "missiles"]   # Laser among its four
	story.erase("hp")   # a full-health team, whatever the town test left behind
	await interact(w, Vector2i(7, 8), "up", 0)
	var b: Control = main.get("current")
	if b == w:
		check(false, "Accepting opens the Warden battle")
		return
	check(b.get("background") == "sable_ink_cave" and b.get("_warden_glyph") != null and b.get("_warden_ring") != null, "Real Warden fight loads cave stage and telegraph textures")
	var state: BattleState = b.get("state")
	check(state != null and state.fighter(1).level == 12, "Story encounter uses Warden level 12")
	if state == null:
		return
	var arena: BattleState = BattleEngine.create_battle(main.get("content"), ["iron_man"], "boss", {"enemy_level": 12})["state"]
	check(state.fighter(1).max_hp == arena.fighter(1).max_hp * 7 / 8 and state.fighter(1).atk == arena.fighter(1).atk * 7 / 12, "Cave boss is tuned for a first-route party (7/8 HP, 7/12 ATK)")
	var plain := Fighter.create(main.get("content").get_character("ink_warden"), main.get("content"), 1, 0, 12, true)
	check(arena.fighter(1).max_hp == plain.max_hp and arena.fighter(1).atk == plain.atk, "Story tuning leaves the regular Arena boss unchanged")
	check(await battle_menu(b), "Warden intro finishes at the command menu")
	for action: Dictionary in [{"kind": "move", "move": "laser"}, {"kind": "guard", "style": "block"}, {"kind": "move", "move": "laser"}]:
		b.call("_do_action", action)
		if not await battle_menu(b):
			check(false, "Player receives its turn back before the charge resolves")
			break
	check(bool(b.get("_warden_charge")) and "sable_charge_warning" in (main.get("sfx_log") as Array), "The real charge action keeps the ring up and plays the dedicated warning")
	b.call("_do_action", {"kind": "guard", "style": "block"})
	check(await battle_menu(b, true) and not bool(b.get("_warden_charge")), "The charge indicator clears through release, even if the Warden wins")
	check(state.fighter(0).alive(), "A full Lv11 starter can survive the first attack cycle by guarding the warning")
	state.result = "defeat"
	main.call("story_battle_done", state)
	w = await ready_at("sable_ink_cave")
	if w == null:
		return
	check(w.player.cell == Vector2i(34, 23) and not story.has("hp") and not Story.has(story, BOSS), "Defeat retreats to the cave entrance, heals, and does not set victory")
	await interact(w, Vector2i(7, 8), "up", 0)
	b = main.get("current")
	if b == w:
		check(false, "Warden can be retried after defeat")
		return
	state = b.get("state")
	check(await battle_menu(b), "Retry returns to the Warden command menu")
	state.result = "victory"
	main.call("story_battle_done", state)
	w = await ready_at("sable_ink_cave")
	if w == null:
		return
	line = await interact(w, Vector2i(7, 8), "up")
	check(Story.has(story, BOSS) and line.contains("lowers its head") and main.get("current") == w, "Victory saves the boss state and changes its repeat dialogue without restarting combat")


func walk_into(w: OverworldScreen, point: Vector2i, dir: String) -> String:
	w.player.place(point)
	w.player.face("down" if dir != "down" else "up")
	w.set("_blocked_direction", "")
	w.call("_try_step", dir)
	return await drive(w, 0)


func route1_doors_test() -> void:
	# Walking into the survey hut on Route 1, or the rockslide in the old cave mouth, says why you can't go in
	# (owner, 2026-12-18). Pressing Z on the hut door still reads its closure notice.
	var w := await setup("route1")
	if w == null:
		return
	var hut := await walk_into(w, Vector2i(17, 21), "up")
	check(hut.contains("locked"), "Walking into the Route 1 survey hut door says it's locked")
	var cave := await walk_into(w, Vector2i(39, 13), "up")
	check(cave.contains("rockslide"), "Walking into the Route 1 cave mouth says a rockslide blocks it")
	check(w.map.is_blocked(Vector2i(39, 12)) and w.map.is_blocked(Vector2i(40, 12)), "The rockslide can't be walked through")


func ridge_test() -> void:
	var w := await setup("windline_ridge")
	if w == null:
		return
	check(w._wild_cells.size() >= 4, "Ridge has usable encounter cells")
	w._spawn_wild()
	check(w.wilds.size() == 1 and w._wild_cells.has((w.wilds.values()[0] as Actor).cell), "Ridge spawns a real roster actor inside a habitat")
	check(w.atmo.music_track() == "windline_ridge", "Ridge uses its distinct local score")
	var line := await interact(w, Vector2i(17, 9), "right")
	check(line.contains("Closed during construction") and not w.busy, "Ropeway closure has working interaction text")
	w.player.place(Vector2i(17, 9))
	w.call("_try_step", "right")
	check(w.player.cell == Vector2i(17, 9) and not w.player.moving, "The construction barricade cannot be walked through")


func run() -> void:
	if "kogane_crossing" not in Story.MAPS:
		print("Destination runtime is not integrated on this checkout; run after merging Route 1.")
		quit()
		return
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
	main.call("music", "")
	main.call("ambience_stop")
	settings["reduced_motion"] = true
	story = Story.new_story("Dest QA")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	await fork_test()
	await town_test()
	await cave_test()
	await ridge_test()
	await route1_doors_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("Route 1 destination playtest: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
