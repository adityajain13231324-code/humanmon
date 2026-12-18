extends SceneTree
## The Pagoda Trial on the real screens (disposable save): the barred door, the "begin the climb?" question,
## the rope on the stairs, no saving inside, a guardian battle won and lost, the keeper's tea after floor 5,
## Minato joining on the roof, and the walk back down. Then a quick look inside the seven Kogane rooms.
## Battles are started for real and their result is filled in (the battle rules have their own tests).
## Windowed with HUMANMON_TEST_ARTIFACTS=<folder> it also saves screenshots there.
## godot --path . -s res://tests/pagoda_live.gd

const MAIN := preload("res://scenes/boot/main.tscn")

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://pagoda_live_%d.json" % Time.get_ticks_usec()
var shots := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func shot(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func world() -> OverworldScreen:
	return main.get("current") as OverworldScreen


## Waits until the map `id` is on screen and you can move, clicking through any text. Returns every line said.
func settle(id: String, heard: Array = []) -> OverworldScreen:
	await process_frame
	for _i in range(3000):
		var w := world()
		if w != null and w.dialog != null and w.dialog.active and not bool(w.dialog.get("_choosing")):
			_hear(w, heard)   # lines on the way (the roof's goodbye is said before you're moved outside)
			w.dialog.emit_signal("_next")
		elif w != null and w.map != null and w.map.id == id and not w.busy:
			return w
		await process_frame
	check(false, "Ready at " + id)
	return world()


func _hear(w: OverworldScreen, heard: Array) -> void:
	var label: Label = w.dialog.get("_label")
	if label != null and label.text != "" and not heard.has(label.text):
		heard.append(label.text)


func setup(id: String, cell: Vector2i, facing: String) -> OverworldScreen:
	story["map"] = id
	story["pos"] = [cell.x, cell.y]
	story["facing"] = facing
	main.call("show_overworld")
	return await settle(id)


## Starts `action` on the map and answers its questions with `choices` (0 = YES), until the map is free again
## or another screen took over. Returns everything said.
func drive(w: OverworldScreen, action: Callable, choices: Array) -> String:
	var heard: Array = []
	action.call()
	for _i in range(3000):
		if not is_instance_valid(w) or main.get("current") != w:
			break
		if bool(w.dialog.get("_choosing")):
			_hear(w, heard)
			w.dialog.emit_signal("_picked", int(choices.pop_front()) if not choices.is_empty() else 1)
		elif w.dialog.active:
			_hear(w, heard)
			w.dialog.emit_signal("_next")
		elif not w.busy:
			break
		await process_frame
	return "\n".join(heard)


func warp_to(w: OverworldScreen, to: String) -> Dictionary:
	for wp: Dictionary in w.map.warps:
		if str(wp.get("to", "")) == to:
			return wp
	check(false, "%s has a way to %s" % [w.map.id, to])
	return {}


## Walks into a warp's tile the way the player would (stand in front of it, step towards it).
func use_warp(w: OverworldScreen, wp: Dictionary, choices: Array) -> String:
	var cell := Vector2i(int(wp["x"]), int(wp["y"]))
	var dir := str(wp.get("dir", "up")) if str(wp.get("kind", "")) == "door" else "down"
	w.player.place(cell - TownMap.DIRS[dir])
	w.player.face(dir)
	return await drive(w, func(): w.call("_warp", wp), choices)


## Talks to a floor's guardian and says YES: returns the battle screen.
func challenge(w: OverworldScreen, i: int) -> Control:
	var g: Actor = w.npcs.get("pagoda_guardian_%d" % (i + 1))
	check(g != null, "floor %d has its guardian" % (i + 1))
	if g == null:
		return null
	check(g.kind == "hero", "the guardian stands as a hero, glowing")
	w.player.place(g.cell + Vector2i.DOWN)
	w.player.face("up")
	await drive(w, func(): w.call("_interact"), [0])
	for _i in range(600):
		if main.get("current") != w and main.get("current") is Control and (main.get("current") as Control).get("state") != null:
			break
		await process_frame
	var b: Control = main.get("current")
	check(b != w and b.get("state") != null, "floor %d: the guardian battle starts" % (i + 1))
	return b


func finish(b: Control, result: String) -> void:
	var st: BattleState = b.get("state")
	st.result = result
	main.call("story_battle_done", st)


## The save on disk, loaded the way the game loads it (a climb never survives a reload).
func loads_outside() -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not d is Dictionary:
		return false
	var s := Story.clean((d as Dictionary).get("story", {}), main.get("content"))
	return str(s.get("map", "")) == Pagoda.TOWN and s.get("pos", []) == Pagoda.DOOR_POS and Pagoda.lit_count(s) == 0


func run() -> void:
	shots = OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	settings["clock"] = "day"
	settings["weather"] = false
	main.call("music", "")
	main.call("ambience_stop")
	story = Story.new_story("Climber")
	for f in ["intro_done", "start_thought", "route1_spar_complete"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	Story.add_caught(story, "batman", 12, 30)
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)

	# --- before the Ink Warden: the door is barred
	var w := await setup("kogane_crossing", Vector2i(33, 46), "up")
	await shot("pagoda_01_outside")
	var door := warp_to(w, Pagoda.MAPS[0])
	var said := await use_warp(w, door, [])
	check(said.contains("barred") and world().map.id == "kogane_crossing", "the Pagoda is barred before the Warden")

	# --- after: the question, NO, then YES
	Story.set_flag(story, Pagoda.OPEN_FLAG)
	said = await use_warp(w, door, [1])
	check(said.contains("Begin the climb?") and world().map.id == "kogane_crossing", "NO keeps you outside")
	check(said.contains("keeper's neat hand") and said.contains("fewer than three heroes"), "a two-hero team is warned at the door first")
	said = await use_warp(w, door, [0])
	w = await settle("pagoda_floor_1")
	check(w.map.id == "pagoda_floor_1", "YES takes you to the first floor")
	check(loads_outside(), "the save on disk loads you outside the Pagoda door")
	check(w.get_node_or_null("PagodaMeter") != null, "the lantern meter is up")
	check(_rope(w) != null, "the stairs up are roped off")
	check(w.npcs.has("pagoda_keeper"), "the keeper is there")
	await shot("pagoda_02_floor_1")

	# --- the rope, and no saving inside
	said = await use_warp(w, warp_to(w, Pagoda.MAPS[1]), [])
	check(said.contains("red rope") and world().map.id == "pagoda_floor_1", "the rope stops you going up")
	w.call("_open_menu")
	await process_frame
	var menu: PauseMenu = w.get("menu")
	menu.index = PauseMenu.ITEMS.find("SAVE")
	menu.call("_accept")
	check(str(menu.get("_toast")) == Pagoda.NO_SAVE and str(menu.get("page")) == "main", "SAVE is refused during the climb")
	await shot("pagoda_03_no_save")
	menu.call("_close", "")
	await settle("pagoda_floor_1")

	# --- the stairs down end the climb (NO stays)
	said = await use_warp(w, warp_to(w, Pagoda.TOWN), [1])
	check(said.contains("start again from the first floor") and world().map.id == "pagoda_floor_1", "the stairs down ask first; NO stays")

	# --- floor 1: win
	var b := await challenge(w, 0)
	if b != null:
		var st: BattleState = b.get("state")
		check(st.guardian and str(b.get("background")) == "pagoda_hall", "a guardian battle on the Pagoda background")
		await shot("pagoda_04_battle")
		finish(b, "victory")
	var heard: Array = []
	w = await settle("pagoda_floor_1", heard)
	check(Story.has(story, Pagoda.floor_flag(0)), "beating the guardian marks the floor")
	check(_rope(w) == null, "the rope falls")
	check("\n".join(heard).contains("rope falls away"), "and you're told the stairs are open")
	await shot("pagoda_05_rope_down")

	# --- floor 2: lose -> outside, healed, climb over
	said = await use_warp(w, warp_to(w, Pagoda.MAPS[1]), [])
	w = await settle("pagoda_floor_2")
	check(w.map.id == "pagoda_floor_2", "up the stairs to floor 2")
	await shot("pagoda_06_floor_2")
	story["hp"] = {"iron_man": 1}
	b = await challenge(w, 1)
	if b != null:
		finish(b, "defeat")
	heard = []
	w = await settle("kogane_crossing", heard)
	check(w.map.id == "kogane_crossing" and w.player.cell == Vector2i(int(Pagoda.DOOR_POS[0]), int(Pagoda.DOOR_POS[1])), "a loss puts you outside the door")
	check(Pagoda.lit_count(story) == 0 and (story.get("hp", {}) as Dictionary).is_empty(), "healed, and the climb is over")
	check("\n".join(heard).contains("climb begins again"), "the keeper says so")

	# --- the whole climb
	said = await use_warp(w, door, [0])
	w = await settle("pagoda_floor_1")
	for i in Pagoda.MAPS.size():
		check(w.map.id == Pagoda.MAPS[i], "climbing: on " + Pagoda.MAPS[i])
		if i == Pagoda.HEAL_AFTER:
			story["hp"] = {"iron_man": 2}
		if i == Pagoda.MAPS.size() - 1:
			await shot("pagoda_08_roof")
			while (story["party"] as Array).size() < Story.MAX_PARTY - 1:
				Story.add_caught(story, ["thor", "flash", "black_widow", "spider_man"][(story["party"] as Array).size() - 2], 10, 30)
		b = await challenge(w, i)
		if b == null:
			break
		if i == Pagoda.MAPS.size() - 1:
			check(str(b.get("background")) == "pagoda_roof", "the final is fought on the roof")
		finish(b, "victory")
		heard = []
		if i < Pagoda.MAPS.size() - 1:
			w = await settle(Pagoda.MAPS[i], heard)
			if i == Pagoda.HEAL_AFTER:
				check("\n".join(heard).contains("fully healed") and (story.get("hp", {}) as Dictionary).is_empty(), "the keeper's tea heals the team after floor 5")
				await shot("pagoda_07_tea")
			await use_warp(w, warp_to(w, Pagoda.MAPS[i + 1]), [])
			w = await settle(Pagoda.MAPS[i + 1])
		else:
			w = await settle("kogane_crossing", heard)
	var all_said := "\n".join(heard)
	check(Story.has(story, Pagoda.CLEARED_FLAG), "the roof is won")
	check((story["party"] as Array).has("minato") and Progression.level_of(story, "minato") == 20, "Minato joined the team at Lv 20")
	check(all_said.contains("joined your team") and all_said.contains("walk you down"), "he joins with his scene, then the keeper walks you down")
	check(w.map.id == "kogane_crossing" and w.player.cell == Vector2i(int(Pagoda.DOOR_POS[0]), int(Pagoda.DOOR_POS[1])), "back outside the door")
	check(int((story.get("bag", {}) as Dictionary).get("revive_shard", 0)) >= 2, "the roof prize is in the bag")
	await shot("pagoda_09_done")
	said = await use_warp(w, door, [0])
	check(said.contains("shut") and world().map.id == "kogane_crossing", "the Pagoda stays shut after the roof")

	# --- the Kogane rooms: in through the door, look around, out again
	for room in ["kogane_inn", "kogane_dojo", "kogane_bathhouse", "kogane_shrine_hall", "kogane_home_1", "kogane_home_3", "kogane_home_10"]:
		w = world()
		var wp := warp_to(w, room)
		if wp.is_empty():
			continue
		await use_warp(w, wp, [])
		w = await settle(room)
		check(w.map.id == room, "into " + room)
		await shot("room_" + room)
		var out: Dictionary = {}
		for x: Dictionary in w.map.warps:
			if str(x.get("to", "")) == "kogane_crossing":
				out = x
		w.player.place(Vector2i(int(out["x"]), int(out["y"])) + Vector2i.UP)
		w.player.face("down")
		await drive(w, func(): w.call("_warp", out), [])
		w = await settle("kogane_crossing")
		check(w.player.cell == Vector2i(int(wp["x"]), int(wp["y"])) + Vector2i.DOWN, "out of %s in front of its door" % room)

	# --- the Kogane Inn: sleep until night, then until morning (the game clock)
	settings["clock"] = "game"
	story["clock"] = 12.0 * 60.0
	story["day"] = 1
	story["hp"] = {"iron_man": 3}
	w = await setup("kogane_inn", Vector2i(14, 8), "up")
	said = await drive(w, func(): w.call("_interact"), [0])
	check(said.contains("Rest until nightfall?"), "by day the innkeeper offers a rest until nightfall")
	check(absf(float(story["clock"]) - WorldTime.REST_NIGHT) < 2.0 and int(story["day"]) == 1, "sleeping by day wakes you at 8 PM the same day")
	check((story.get("hp", {}) as Dictionary).is_empty(), "and the team is healed")
	check(said.contains("Bamboo Grove after dark"), "the innkeeper mentions who comes out at night")
	await shot("inn_night")
	said = await drive(w, func(): w.call("_interact"), [0])
	check(said.contains("Rest until morning?") and absf(float(story["clock"]) - WorldTime.REST_MORNING) < 2.0 and int(story["day"]) == 2, "at night the rest lasts until 7 AM the next day")
	var before := float(story["clock"])
	said = await drive(w, func(): w.call("_interact"), [1])
	check(absf(float(story["clock"]) - before) < 2.0 and said.contains("room will keep"), "NO leaves the clock alone")
	settings["clock"] = "day"
	said = await drive(w, func(): w.call("_interact"), [0])
	check(said.contains("Rest for a while?") and said.contains("rested by the hearth"), "on the always-noon clock it's just a rest")

	# --- the Kogane Dojo: a daily spar for a fee
	settings["clock"] = "game"
	Story.set_flag(story, "kogane_dojo_aki_won")
	Story.set_flag(story, "kogane_dojo_jo_won")
	story["money"] = 150
	w = await setup("kogane_dojo", Vector2i(6, 9), "up")
	said = await drive(w, func(): w.call("_interact"), [0])
	var sb: Control = main.get("current")
	check(sb != w and sb.get("state") != null, "a beaten student offers a paid spar, and YES starts it")
	check(said.contains("Entry G100") and int(story["money"]) == 50, "the G100 entry is paid up front")
	if sb != w and sb.get("state") != null:
		var sst: BattleState = sb.get("state")
		check(sst.fighter(1).level == DojoSpar.level(story, "kogane_dojo_student_a"), "the partner is at today's spar level")
		await shot("dojo_spar")
		finish(sb, "victory")
	w = await settle("kogane_dojo")
	check(int(story["money"]) == 250, "winning pays the G200 purse")
	said = await drive(w, func(): w.call("_interact"), [0])
	check(said.contains("Come back tomorrow") and main.get("current") == w and int(story["money"]) == 250, "one spar a day: Aki says come back tomorrow")
	story["money"] = 40
	w.player.place(Vector2i(11, 9))
	w.player.face("up")
	said = await drive(w, func(): w.call("_interact"), [0])
	check(said.contains("Entry first") and main.get("current") == w and int(story["money"]) == 40 and DojoSpar.ready(story, settings, "kogane_dojo_student_b"), "without G100 Jo turns you away, and today's spar is still there")

	main.queue_free()
	await process_frame
	for f in [file, file + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PAGODA LIVE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _rope(w: OverworldScreen) -> Node:
	for c in (w.get("_world") as Node2D).get_children():
		if c.name == "PagodaRope" and not c.is_queued_for_deletion():
			return c
	return null
