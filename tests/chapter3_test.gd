extends SceneTree
## Chapter 3 on the real screens: Kenta opening the north road, the North Rail's three spans (the Plank-Eater Blot,
## STEP across Hollow Gorge, the runaway cart), Clockspire stuck at 4:17, Tamsin's key, Dio at the tower door, the
## Stopped Tower and the Clock Warden, and the town waking up afterwards.
## godot --headless --fixed-fps 120 --path . -s tests/chapter3_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://chapter3_test_%d.json" % Time.get_ticks_usec()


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


func overlay(w: OverworldScreen, name: String) -> Sprite2D:
	for pair: Array in w.get("_overlays"):
		if str((pair[1] as Dictionary).get("texture", "")).contains(name):
			return pair[0]
	return null


func data_test() -> void:
	var text := StoryText.load_file()
	check(text.errors.is_empty(), "the dialogue files load (%s)" % str(text.errors))
	for id in ["north_rail", "clockspire"]:
		check(Story.MAPS.has(id) and Story.LARGE_ROUTE_MAPS.has(id), "%s is a Story map" % id)
	for id in ["north_rail", "clockspire", "clockspire_clockshop", "clockspire_bakery", "stopped_tower", "stopped_tower_top"]:
		check(Story.MAPS.has(id), "%s is a Story map" % id)
		var m := TownMap.load_file(PATH % id)
		check(m.errors.is_empty() and text.check_map(m).is_empty(), "%s loads and everyone on it has lines (%s)" % [id, str(m.errors + text.check_map(m))])
		if not m.indoor and not id.begins_with("stopped"):
			continue
		check(m.width * 32 <= 640 and m.height * 32 <= 640, "%s fits a screen or two" % id)
	var f := {"rift_warden_defeated": true}
	check(text.pick_talk("kogane_worker", f).get("set", []).has("north_rail_open"), "Kenta opens the north road after the Rift Warden")
	check(not text.pick_talk("kogane_worker", {"pagoda_cleared": true}).get("set", []).has("north_rail_open"), "but not before")
	check(text.pick_talk("rail_bram", {}).get("set", []).has("rail_quest_started"), "Bram asks for help with the creek span")
	var thanks := text.pick_talk("rail_bram", {"rail_quest_started": true, "rail_span1_fixed": true, "rail_span2_fixed": true, "rail_span3_fixed": true})
	check(thanks.get("set", []).has("rail_crew_thanked") and str(thanks.get("event", "")) == "give", "fixing the whole line earns the crew's thank-you (optional, after Clockspire)")
	check(text.pick_talk("rail_sumi", {}).get("set", []).is_empty(), "Sumi wants you to see Bram first")
	check(text.pick_talk("rail_sumi", {"rail_quest_started": true}).get("set", []).has("rail_span2_fixed"), "tying Sumi's guide line bridges the gorge")
	check(text.pick_talk("rail_cart", {"rail_span1_fixed": true}).get("set", []).is_empty(), "the cart won't move before the gorge is bridged")
	var held := text.pick_talk("rail_cart", {"rail_span2_fixed": true, "team_has_time": true})
	var pushed := text.pick_talk("rail_cart", {"rail_span2_fixed": true})
	check(held.get("set", []).has("rail_span3_fixed") and pushed.get("set", []).has("rail_span3_fixed") and held != pushed,
			"a Time hero holds the cart still, and without one you push it (never stuck)")
	var key := text.pick_talk("cs_tamsin", {})
	check(key.get("set", []).has("tower_key") and str(key.get("event", "")) == "give", "Tamsin gives you the tower key")
	check(Story.WARDEN_STONES.get("clock_warden_defeated", "") == "time", "the Clock Warden guards the Time Stone")
	var s := Story.new_story("Clock")
	check(Story.awaken_for_flag(s, "clock_warden_defeated") == "time", "beating the Clock Warden wakes the Time Stone")
	var db: ContentDB = main.get("content")
	var cw := db.get_character("clock_warden")
	check(cw != null and cw.kind == "boss" and cw.rewind_every == 5 and cw.charge_every == 4, "the Clock Warden is a boss that rewinds and winds up")
	for e in ["rail_plank_blot", "rail_rosa", "rail_otto", "tower_florian", "tower_tock_blots", "trust_dio_brando", "clockspire_jun", "clock_warden"]:
		check(db.encounters.has(e), "encounter %s exists" % e)
	var tower := TownMap.load_file(PATH % "clockspire")
	var door := tower.warp_at(Vector2i(21, 12))
	check(str(door.get("to", "")) == "stopped_tower" and str(door.get("require_flag", "")) == "tower_key", "the tower door needs Tamsin's key")
	check(tower.warp_at(Vector2i(22, 12)).is_empty(), "the tower door is one cell, so Dio really blocks it")
	var rail := TownMap.load_file(PATH % "north_rail")
	check(rail.step_gaps.size() == 1 and str(rail.step_gaps[0].get("bridged_if", "")) == "rail_span2_fixed", "Hollow Gorge is a STEP gap until it's bridged")
	check(not Journal.place("clockspire").is_empty() and not Journal.place("north_rail").is_empty(), "both are on the Town Map")
	check(HeroCodex.TRUST_HEROES.has("dio_brando"), "Dio is in the Codex as a trust hero")


func kogane_test() -> void:
	Story.set_flag(story, "rift_warden_defeated")
	Story.awaken_for_flag(story, "rift_warden_defeated")
	var w := await setup("kogane_crossing", "from_north_rail")
	if w == null:
		return
	await walk_into(w, Vector2i(21, 2), "up")
	w = main.get("current") as OverworldScreen
	check(w.map.id == "kogane_crossing", "the north road is closed until Kenta opens it")
	check(not overlay(w, "kogane_north_road_open").visible, "the posts are still across the road")
	var said := await talk_to(w, "kogane_worker")
	check(said.contains("Bram") and Story.has(story, "north_rail_open"), "Kenta opens the north road")
	check(overlay(w, "kogane_north_road_open").visible, "the posts are gone")
	await walk_into(w, Vector2i(21, 2), "up")
	w = await ready_at("north_rail")


func rail_test() -> void:
	var w := main.get("current") as OverworldScreen
	if w == null or w.map.id != "north_rail":
		check(false, "reached the North Rail")
		return
	check(w.npcs.has("rail_plank_blot") and w.map.is_blocked(Vector2i(18, 11)), "the Blot is on the creek span and the gorge is open air")
	var bram := await talk_to(w, "rail_bram")
	check(bram.contains("creek span") and Story.has(story, "rail_quest_started"), "Bram asks you to clear the creek span")
	Story.set_flag(story, "rail_span1_fixed")   # as if you beat the Plank-Eater Blot
	w.call("_place_npcs_for_flags")
	w.call("_refresh_overlays")
	check(not w.npcs.has("rail_plank_blot") and overlay(w, "creek_span_fixed").visible, "the Blot is gone and the creek span is mended")
	# STEP across Hollow Gorge with the Space Stone
	w.player.place(Vector2i(17, 13))
	w.player.face("up")
	w.call("_interact")
	await drive(w, 0)
	check(w.player.cell == Vector2i(17, 10) and Story.has(story, "used_step"), "STEP blinks you across the gorge")
	# Review fix (Dec 2026): Clockspire comes before the crew's last two jobs. The cart waits in the siding, off the line.
	check(w.npcs.has("rail_cart") and (w.npcs["rail_cart"] as Actor).cell == Vector2i(20, 2), "the runaway cart sits in the siding")
	var people := {}
	for id in w.npcs:
		people[(w.npcs[id] as Actor).cell] = true
	check(not w.map.find_path(w.player.cell, Vector2i(18, 1), people).is_empty(), "the way up to Clockspire is open before the bridge and the cart")
	check(not Story.has(story, "rail_span2_fixed") and not Story.has(story, "rail_span3_fixed"), "...with the gorge still unbridged and the cart still stuck")
	var sumi := await talk_to(w, "rail_sumi")
	check(sumi.contains("guide line") and Story.has(story, "rail_span2_fixed"), "Sumi's guide line goes across")
	check(not w.map.is_blocked(Vector2i(18, 11)) and overlay(w, "bridge_deck").visible, "the gorge is bridged and walkable")
	var cart := await talk_to(w, "rail_cart")
	check(cart.contains("THREE") and Story.has(story, "rail_span3_fixed"), "you and Pike push the cart clear")
	w.call("_place_npcs_for_flags")
	check(not w.npcs.has("rail_cart"), "the cart has rolled away")
	await walk_into(w, Vector2i(18, 1), "up")
	w = await ready_at("clockspire")


func town_test() -> void:
	var w := main.get("current") as OverworldScreen
	if w == null or w.map.id != "clockspire":
		check(false, "reached Clockspire")
		return
	check(Story.has(story, "cs_arrival_seen"), "arriving plays the Clockspire scene once")
	check(str(ClockspireScenes.sign_lines("cs_street_clock", main, w)[0]).contains("4:17"), "the street clocks say 4:17")
	check(overlay(w, "tower_hands_stopped").visible and not overlay(w, "tower_hand_minute").visible, "the tower clock is stuck at 4:17")
	check(overlay(w, "fountain_frozen").visible and not overlay(w, "fountain_running").visible, "the fountain is frozen mid-splash")
	var p1 := await talk_to(w, "cs_pippa")
	var p2 := await talk_to(w, "cs_pippa")
	check(p1.contains("Any second now") and p2.contains("really long time") and Story.has(story, "cs_pippa_loop"), "Pippa repeats her minute, then notices")
	await walk_into(w, Vector2i(21, 13), "up")
	w = main.get("current") as OverworldScreen
	check(w.map.id == "clockspire" and not w.npcs.has("cs_dio"), "the tower is locked and nobody's at the door yet")
	check((w.get("_anim").get("sparkles") as Array).size() == 2, "the clock shop door sparkles before you have the key")
	await walk_into(w, Vector2i(7, 17), "up")
	w = await ready_at("clockspire_clockshop")
	if w == null:
		return
	check(Story.has(story, "tower_key"), "walking into the shop, Tamsin calls you over and hands over the tower key")
	var t := await talk_to(w, "cs_tamsin")
	check(t.contains("Clock Room"), "talking to her again, she tells you about the Clock Room")
	var b1 := await talk_to(w, "cs_ticker")
	check(b1.contains("Ticker") and Story.has(story, "ticker_1"), "you can wind up Ticker")
	w = await setup("clockspire", "from_clockshop")
	if w == null:
		return
	check(w.npcs.has("cs_dio") and w.npcs["cs_dio"].cell == Vector2i(21, 13), "Dio stands in front of the tower door")
	check((w.get("_anim").get("sparkles") as Array).is_empty(), "the shop door stops sparkling once you have the key")
	check(Story.has(story, "cs_dio_intro"), "Dio's entrance plays when you come out with the key")
	Story.set_flag(story, "dio_trusted")   # as if you won his trust test
	w.call("_place_npcs_for_flags")
	await walk_into(w, Vector2i(21, 13), "up")
	w = await ready_at("stopped_tower")


func tower_test() -> void:
	var w := main.get("current") as OverworldScreen
	if w == null or w.map.id != "stopped_tower":
		check(false, "entered the Stopped Tower")
		return
	check(w.map.is_blocked(Vector2i(9, 10)) and w.npcs.has("tower_florian"), "the gear pit is open and Florian guards the hall")
	w = await setup("stopped_tower_top", "entrance")
	if w == null:
		return
	check(w.npcs.has("tower_clock_warden") and str(w.npcs["tower_clock_warden"].data.get("encounter", "")) == "clock_warden", "the Clock Warden waits in the Clock Room")
	Story.set_flag(story, "clock_warden_defeated")
	check(Story.awaken_for_flag(story, "clock_warden_defeated") == "time", "the Time Stone wakes")
	w.call("_place_npcs_for_flags")
	check(not w.npcs.has("tower_clock_warden"), "the Warden is gone")
	w = await setup("clockspire", "from_tower")
	if w == null:
		return
	check(not overlay(w, "tower_hands_stopped").visible and overlay(w, "tower_hand_minute").visible, "the tower clock is moving again")
	check(overlay(w, "fountain_running").visible and not overlay(w, "fountain_frozen").visible, "the fountain flows")
	check(w.npcs.has("cs_jun") and str(w.npcs["cs_jun"].data.get("encounter", "")) == "clockspire_jun", "Jun wants a rematch in the plaza")
	check(Story.has(story, "cs_wake_seen"), "the town-wakes scene plays")
	var m := await talk_to(w, "cs_ferris")
	check(m.contains("bells"), "the mayor celebrates")
	var lark := await talk_to(w, "cs_lark")
	check(lark.contains("Pell") and Story.has(story, "cs_letter_given"), "Lark gives you Tamsin's letter for Pell")
	var text := StoryText.load_file()
	check(text.pick_talk("haven_pell", flags()).get("set", []).has("pell_letter_read"), "Pell reads the letter")


func old_quarter_test() -> void:
	var w := await setup("clockspire_old_quarter", "from_plaza")
	if w == null:
		return
	check(Story.has(story, "oq_arrival_seen"), "the Old Quarter has its own arrival scene")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH % "clockspire_old_quarter"))
	var spots: Array = raw.get("hide_spots", [])
	var hidden := 0
	for n in 3:
		var kid: Actor = w.npcs.get("oq_hide_%d" % (n + 1))
		if kid != null and spots.any(func(sp: Array) -> bool: return Vector2i(int(sp[0]), int(sp[1])) == kid.cell):
			hidden += 1
	check(hidden == 3, "the three kids hide in the maze's dead ends")
	var kip := await talk_to(w, "oq_seeker")
	check(Story.has(story, "oq_hs_started"), "Kip starts hide-and-seek")
	for n in 3:
		await talk_to(w, "oq_hide_%d" % (n + 1))
	check(Story.has(story, "oq_found_1") and Story.has(story, "oq_found_2") and Story.has(story, "oq_found_3"), "you can find all three")
	var before := int((story.get("bag", {}) as Dictionary).get("swift_tonic", 0))
	await talk_to(w, "oq_seeker")
	check(Story.has(story, "oq_hs_won") and int(story["bag"].get("swift_tonic", 0)) == before + 2, "Kip gives the prize")
	# STEP over the fallen Tinker's Bridge to Hob's yard
	w.player.place(Vector2i(20, 22))
	w.player.face("left")
	w.call("_interact")
	await drive(w, 0)
	check(w.player.cell == Vector2i(17, 22), "STEP crosses the fallen Tinker's Bridge")
	var hob := await talk_to(w, "oq_hob")
	check(hob.contains("Tamsin") and Story.has(story, "oq_hob_told"), "Hob tells the truth about the night the clocks stopped")
	check(not w.map.is_blocked(Vector2i(18, 22)) and not w.map.is_blocked(Vector2i(19, 23)), "Hob's planks bridge the gap so you can walk back")


func music_test() -> void:
	# the owner's Flow songs: every Chapter 3 place and fight has its own, and each loops after its opening
	var loops: Dictionary = main.get("MUSIC_LOOP_START")
	for t in ["clockspire", "clockspire_awake", "north_rail", "clockspire_old_quarter", "grand_library", "stopped_tower",
			"clock_warden_battle", "clockspire_battle", "clockspire_wild_battle"]:
		var st := main.call("music_stream", t, true) as AudioStreamOggVorbis
		check(st != null and st.loop and is_equal_approx(st.loop_offset, float(loops.get(t, -1.0)))
				and st.get_length() > st.loop_offset + 40.0, "the %s song is in and loops after its opening" % t)
	for pair in [["north_rail", ["rail_plank_blot", "rail_rosa", "rail_otto"]], ["clockspire", ["cs_dio", "cs_jun", "cs_viktor"]],
			["clockspire_old_quarter", ["oq_twin_nell"]], ["stopped_tower", ["tower_florian", "tower_tock_blot"]],
			["library_observatory", ["library_wren"]]]:
		var m := TownMap.load_file(PATH % str(pair[0]))
		for n: Dictionary in m.npcs:
			if (pair[1] as Array).has(str(n.get("id", ""))):
				check(str(n.get("music", "")) == "clockspire_battle", "%s fights to the Clockwork Duel" % str(n["id"]))
	for pair in [["north_rail", "north_rail"], ["clockspire_old_quarter", "clockspire_old_quarter"], ["library_atrium", "grand_library"],
			["library_observatory", "grand_library"], ["stopped_tower", "stopped_tower"]]:
		var w := await setup(str(pair[0]))
		for _i in range(10):
			await process_frame   # the map's sound settles a frame or two after it opens
		check(w != null and str(main.get("music_now")) == str(pair[1]), "%s plays %s (heard %s)" % [pair[0], pair[1], str(main.get("music_now"))])
	for m in ["north_rail", "clockspire"]:
		story["map"] = m
		check(str(main.call("wild_battle_track")) == "clockspire_wild_battle", "wild heroes on %s fight to Wild Gears" % m)
	story["map"] = "route1"
	check(str(main.call("wild_battle_track")) == "battle", "wild heroes elsewhere keep the usual battle song")
	var had := Story.has(story, "clock_warden_defeated")
	Story.set_flag(story, "clock_warden_defeated", false)
	var w2 := await setup("clockspire")
	for _i in range(10):
		await process_frame
	check(w2 != null and str(main.get("music_now")) == "clockspire", "frozen Clockspire plays the music-box waltz")
	Story.set_flag(story, "clock_warden_defeated")
	for id in ["clockspire", "clockspire_bakery"]:
		w2 = await setup(id)
		for _i in range(10):
			await process_frame
		check(w2 != null and str(main.get("music_now")) == "clockspire_awake", "%s plays the festival waltz once the clocks run again" % id)
	Story.set_flag(story, "clock_warden_defeated", had)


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
	story = Story.new_story("Ch3 QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "sable_ink_warden_defeated",
			"pagoda_cleared", "kratos_joined", "ropeway_fixed", "skystep_haven_open", "skysteps_open"]:
		Story.set_flag(story, f)
	Story.awaken_for_flag(story, "sable_ink_warden_defeated")
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	data_test()
	await kogane_test()
	await rail_test()
	await town_test()
	await tower_test()
	await old_quarter_test()
	await music_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("CHAPTER 3: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
