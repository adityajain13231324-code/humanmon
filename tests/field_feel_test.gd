extends SceneTree
## Game feel on the map (Claude, 2026-12-13): ground effects under your feet, the camera look-ahead, the cave echo,
## smooth scripted walks (no hitch between tiles) and the one-move camera when someone walks up to you.
## godot --headless --path . -s res://tests/field_feel_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control
var story: Dictionary
var checks := 0
var failures := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for _i in n:
		await process_frame


func ready_at(id: String) -> OverworldScreen:
	for _i in range(1200):
		var w := main.get("current") as OverworldScreen
		if w != null and w.map != null and w.map.id == id:
			if w.dialog.active and not bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_next")
			if not w.busy:
				return w
		await process_frame
	return null


func go(id: String, cell: Vector2i, facing := "up") -> OverworldScreen:
	story["map"] = id
	story["pos"] = [cell.x, cell.y]
	story["facing"] = facing
	story["clock"] = 900.0
	main.call("show_overworld")
	await process_frame
	return await ready_at(id)


## A walkable cell with terrain `t` whose upper neighbour is walkable too.
func find_cell(w: OverworldScreen, t: String) -> Vector2i:
	for y in range(2, w.map.height - 2):
		for x in range(2, w.map.width - 2):
			var c := Vector2i(x, y)
			if w.map.terrain_at(c) == t and not w.map.is_blocked(c) and not w.map.is_blocked(c + Vector2i.UP) \
					and w.map.warp_at(c).is_empty() and w.call("_occupant", c) == null:
				return c
	return Vector2i(-1, -1)


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://field_feel_test.json")
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["weather"] = true
	story = Story.new_story("Feel")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)

	# --- ground effects
	var w := await go("route1", Vector2i(20, 25))
	check(w != null and w.field_fx != null, "route 1 has the ground-effects layer")
	if w == null:
		_done()
		return
	check(w.field_fx.get_index() < w.get("_actors").get_index(), "the effects sit under the people")
	var sand := find_cell(w, ":")
	check(sand.x >= 0, "route 1 has a sand path to run on")
	w.session["run_mode"] = true
	w.player.place(sand)
	w.call("_field_step", false, Vector2i.UP)
	check(w.field_fx.count() == 1, "running on the sand path kicks up dust")
	w.session["run_mode"] = false
	w.call("_field_step", false, Vector2i.UP)
	check(w.field_fx.count() == 1, "walking does not")
	var grass := find_cell(w, ",")
	if grass.x >= 0:
		w.player.place(grass)
		w.call("_field_step", false, Vector2i.UP)
		check(w.field_fx.count() == 2, "stepping into tall grass flicks grass bits up")
	w.player.place(sand)
	w.call("_field_step", true, Vector2i.DOWN)
	check(w.field_fx.count() >= 2, "landing a ledge hop makes a puff")
	story["weather_force"] = "rain"
	var before := w.field_fx.count()
	w.call("_field_step", false, Vector2i.UP)
	check(w.field_fx.count() == before + 1, "a step in the rain splashes")
	story.erase("weather_force")
	await create_timer(0.8).timeout
	check(w.field_fx.count() == 0, "the effects fade away by themselves")
	settings["reduced_motion"] = true
	w.session["run_mode"] = true
	w.call("_field_step", false, Vector2i.UP)
	check(w.field_fx.count() == 0, "reduced motion turns them off")
	settings["reduced_motion"] = false
	w.session["run_mode"] = false
	# a real walk goes through the same hook
	w.player.place(sand)
	w.session["run_mode"] = true
	Input.action_press("ui_up")
	w.call("_advance_player", 10)
	Input.action_release("ui_up")
	check(w.field_fx.count() >= 1, "a real run step reaches the effects")
	w.session["run_mode"] = false
	w.call("_suspend_movement")

	# --- camera look-ahead
	w.player.place(Vector2i(20, 25))
	w.set("_cam_lead", Vector2.ZERO)
	w.player.face("left")
	w.player.moving = true
	for _i in 60:
		w.call("_update_cam_lead", 1.0 / 60.0)
	var lead: Vector2 = w.get("_cam_lead")
	check(lead.x < -8.0 and absf(lead.y) < 0.5, "walking left lets you see a little further left (%s)" % lead)
	check(lead.length() <= OverworldScreen.CAM_LEAD.x + 0.01, "but never more than the set amount")
	w.player.moving = false
	for _i in 240:
		w.call("_update_cam_lead", 1.0 / 60.0)
	check((w.get("_cam_lead") as Vector2).length() < 1.0, "standing still settles the view back on you")
	settings["reduced_motion"] = true
	w.player.moving = true
	w.call("_update_cam_lead", 0.5)
	check((w.get("_cam_lead") as Vector2).length() < 1.0, "reduced motion keeps the camera centred")
	w.player.moving = false
	settings["reduced_motion"] = false

	# --- cave echo
	check(not bool(main.call("echo_on")), "no echo on the route")
	w = await go("sable_ink_cave", _cave_cell())
	check(w != null, "the cave loads")
	check(bool(main.call("echo_on")), "sounds echo in the cave")
	w = await go("hopewell_town", Vector2i(20, 20))
	check(w != null and not bool(main.call("echo_on")), "and not back in town")
	main.call("set_echo", true)
	main.call("set_echo", true)
	var n := 0
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i).resource_name == "cave_echo":
			n += 1
	check(n == 1, "turning the echo on twice adds it once")
	main.call("set_echo", false)
	check(not bool(main.call("echo_on")), "and it comes off cleanly")

	# --- scripted walks: smooth, no hitch between tiles
	w = await go("hopewell_town", Vector2i(20, 20))
	var walker: Actor = null
	for a: Actor in w.npcs.values():
		var path: Array[Vector2i] = []
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c1 := a.cell + d
			var c2 := a.cell + d * 2
			if not w.map.is_blocked(c1) and not w.map.is_blocked(c2) and w.call("_occupant", c1) == null and w.call("_occupant", c2) == null:
				walker = a
				break
		if walker != null:
			break
	check(walker != null, "found someone with room to walk two tiles")
	if walker != null:
		w.busy = true
		var dir := ""
		for d: String in ["left", "right", "up", "down"]:
			var c1: Vector2i = walker.cell + TownMap.DIRS[d]
			if not w.map.is_blocked(c1) and not w.map.is_blocked(c1 + TownMap.DIRS[d]) and w.call("_occupant", c1) == null and w.call("_occupant", c1 + TownMap.DIRS[d]) == null:
				dir = d
				break
		var t0 := Time.get_ticks_msec()
		await walker.step(dir, 16)
		await walker.step(dir, 16)
		var ms := Time.get_ticks_msec() - t0
		check(ms < 32 * 1000 / 60 + 160, "two scripted steps take about two steps of time, no pause between (%d ms)" % ms)
		check(walker.position == Actor.feet(walker.cell), "and end exactly on the tile")
		w.busy = false

	# --- walking up to you in a scene: one smooth camera move that ends framing you both
	w = await go("hopewell_town", Vector2i(20, 20))
	var spot := Vector2i(-1, -1)
	for dy in range(3, 6):
		var c := w.player.cell + Vector2i(0, -dy)
		var clear := true
		for k in range(1, dy + 1):
			var cc := w.player.cell + Vector2i(0, -k)
			if w.map.is_blocked(cc) or w.call("_occupant", cc) != null:
				clear = false
		if clear:
			spot = c
	if spot.x >= 0:
		var guest: Actor = w.call("_make_actor", "_guest", "person", null, spot, "down")
		w.busy = true
		w.call("pan_camera", guest.position, 0.0)
		await w.call("walk_up_to_player", guest)
		await frames(2)
		var want: Vector2 = (guest.position + w.player.position) / 2.0 + Vector2(0, -16)
		check((w.get("cam_center") as Vector2).distance_to(want) < 1.0, "the camera ends between you and whoever walked up")
		check((guest.cell - w.player.cell).length() == 1, "they stop right in front of you")
		w.call("release_camera", 0.0)
		w.busy = false
	else:
		check(false, "found a clear line north of the town square")

	# --- Hale's stone table: the chosen crystal goes dark, the others keep glowing
	var lab_story := Story.new_story("Feel")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(lab_story, f)
	(main.get("progress") as Dictionary)["story"] = lab_story
	story = lab_story
	w = await go("lab", Vector2i(8, 7))
	check(w != null and w.lab_crystals != null, "the lab has its crystal table")
	if w != null and w.lab_crystals != null:
		check(not w.lab_crystals.is_dark("mind") and not w.lab_crystals.is_dark("soul") and not w.lab_crystals.is_dark("power"), "before a starter all three crystals are lit")
		Story.give_starter(lab_story, "captain_america")
		w.lab_crystals.refresh(w.call("_starter_stone"))
		check(w.lab_crystals.is_dark("soul") and not w.lab_crystals.is_dark("mind"), "picking Captain America darkens the Soul crystal only")
	w = await go("lab", Vector2i(8, 7))
	check(w != null and w.lab_crystals != null and w.lab_crystals.is_dark("soul"), "it stays dark when you come back")
	var crystals: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LabCrystals.DATA))["crystals"]
	for st: String in ["mind", "soul", "power"]:
		check(crystals.has(st) and ResourceLoader.exists(str(crystals[st]["dark"])), "the %s crystal has a dark copy" % st)
	var lab_none := LabCrystals.mount(Node2D.new(), Node.new(), "hopewell_town", {}, "")
	check(lab_none == null, "no crystal table outside the lab")
	w = await go("hopewell_town", Vector2i(20, 20))

	# --- doors sound like their kind
	var frames: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DoorOpening.FRAMES_PATH))
	var styles := {}
	for k: String in frames:
		if frames[k] is Dictionary:
			for door: Variant in (frames[k] as Dictionary).values():
				if door is Dictionary and (door as Dictionary).has("style"):
					styles[str(door["style"])] = true
	for st: String in styles:
		check(DoorOpening.SOUND_PITCH.has(st), "door style %s has its sound" % st)
	var slog: Array = main.get("sfx_log")
	slog.clear()
	main.call("sfx_pitched", "door", 1.3)
	main.call("sfx", "door")
	check(slog == ["door", "door"], "a pitched sound is logged by its plain name")
	check(str(main.call("owner_audio", "sfx", "door_close", "res://x.wav")) == "res://x.wav", "with no file of the owner's, the built-in sound stays")
	check(str(main.call("owner_audio", "ambience", "", "res://y.wav")) == "res://y.wav", "an empty name keeps the fallback")
	check(DirAccess.dir_exists_absolute("res://assets/sfx/gemini") and DirAccess.dir_exists_absolute("res://assets/ambience/gemini"), "the drop-in folders for the owner's sounds exist")

	# --- the run tip matches the running style
	settings["run_style"] = "toggle"
	check(str(w.call("_vars")["run"]).begins_with("Shift: run"), "toggle style: the tip says Shift switches running")
	settings["run_style"] = "hold"
	check(str(w.call("_vars")["run"]).begins_with("Hold Shift"), "hold style: the tip says to hold Shift")
	settings["run_style"] = "toggle"
	var tip: String = StoryText.fill_all(w.text.lines("start_thought"), w.call("_vars"))[-1]
	check(not tip.contains("{") and tip.contains("Shift"), "the first tip has no unfilled gaps: %s" % tip)

	# --- townspeople moods
	var plain := 0
	var kept_out := 0
	for a: Actor in w.npcs.values():
		if w.chatty(a):
			plain += 1
		elif a.data.has("event") or a.data.has("shop") or a.data.has("encounter"):
			kept_out += 1
	check(plain > 0, "Hopewell has townsfolk who can have a mood (%d)" % plain)
	var trainer := Actor.new()
	trainer.kind = "person"
	trainer.data = {"encounter": "x"}
	check(not w.chatty(trainer), "trainers never get a mood bubble (it could hide their !)")
	trainer.free()
	check(w.chatter_mood() in ["music", "idea", "heart", "dots", "sweat"], "a mood is picked")
	for m in ["music", "idea", "heart", "dots", "sweat"]:
		check(ResourceLoader.exists("res://assets/ui/emotes/%s.png" % m), "the %s bubble has its picture" % m)
	story["weather_force"] = "rain"
	check(w.chatter_mood() == "sweat", "in the rain it is a sweat drop")
	story.erase("weather_force")

	# --- a new day says so
	var atmo: Node = w.get("atmo")
	if atmo != null:
		atmo.set("_last_day", int(story.get("day", 1)))
		story["day"] = int(story.get("day", 1)) + 1
		atmo.call("tick", 0.016, w.player.cell)
		check(int(atmo.get("_last_day")) == int(story["day"]), "the day change was noticed")

	# --- the summon burst (Gemini pack 7) at the start of a battle
	check(ResourceLoader.exists(BattleIntro.BURST) and ResourceLoader.exists(BattleIntro.BURST_CORE), "the summon burst pictures exist")
	var bt := load(BattleIntro.BURST) as Texture2D
	check(bt != null and bt.get_width() == int(BattleIntro.BURST_SIZE.x) * BattleIntro.BURST_AT.size(), "the burst strip has 8 frames")
	check(BattleIntro.burst_frame(0.0) == 0 and BattleIntro.burst_frame(0.2) == 2, "the crystal cracks first")
	check(BattleIntro.burst_frame(0.22 / BattleIntro.LIGHT_SECONDS) >= 2 and BattleIntro.burst_frame(0.3) == 3, "the beam fires as the hero pops out")
	check(BattleIntro.burst_frame(0.99) == 7, "and it fades at the end")

	# --- three Kogane houses can be entered, and you come back out where you went in
	for h in [["kogane_home_1", Vector2i(7, 10)], ["kogane_home_3", Vector2i(24, 10)], ["kogane_home_10", Vector2i(65, 32)]]:
		var door: Vector2i = h[1]
		var town := await go("kogane_crossing", door + Vector2i.DOWN, "up")
		var wp: Dictionary = town.map.warp_at(door)
		check(str(wp.get("to", "")) == h[0], "%s has a door at %s" % [h[0], door])
		town.call("_warp", wp)
		var home := await ready_at(h[0])
		check(home != null, "walking in opens %s" % h[0])
		if home == null:
			continue
		check(not home.map.is_blocked(home.player.cell), "%s: you stand on the floor" % h[0])
		check(Story.MAPS.has(h[0]), "%s is a map Story Mode can be on" % h[0])
		check(str(main.call("save_now")) == "", "the game saves inside %s" % h[0])
		for person in home.map.npcs:
			check(home.text.npc_name(str(person["id"])) != "", "%s has a name" % person["id"])
		var out: Dictionary = home.map.warp_at(Vector2i(5, 9))
		home.call("_warp", out)
		var back := await ready_at("kogane_crossing")
		check(back != null and back.player.cell == door + Vector2i.DOWN, "leaving %s puts you on its doorstep" % h[0])
	_done()


func _cave_cell() -> Vector2i:
	var m := TownMap.load_file("res://data/maps/sable_ink_cave.json")
	for wp: Dictionary in m.warps:   # stand a step inside its entrance
		var c := Vector2i(int(wp["x"]), int(wp["y"]))
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if m.in_bounds(c + d) and not m.is_blocked(c + d) and m.warp_at(c + d).is_empty():
				return c + d
	return Vector2i(2, 2)


func _done() -> void:
	print("FIELD FEEL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
