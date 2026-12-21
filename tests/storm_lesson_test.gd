extends SceneTree
## Valgrim's lesson on the Windline Ropeway (Chapter 2): the rules of the fight you are meant to lose, his
## supers on the battle screen, and the ride before and after it on the real screens.
## godot --headless --fixed-fps 120 --path . -s tests/storm_lesson_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://storm_lesson_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


# ------------------------------------------------------------------ the rules

func lesson(party: Array, level := 18) -> BattleState:
	var content := ContentDB.load_default()
	var levels := {}
	for p in party:
		levels[p] = level
	var r := BattleEngine.create_battle(content, party, BattleEngine.STORM_LESSON,
		{"levels": levels, "enemy_level": BattleEngine.STORM_LESSON_LEVEL, "story": true, "seed": 3, "specials": ["ultimate"]})
	check(r["state"] != null, "the lesson starts: %s" % str(r["errors"]))
	return r["state"]


## Plays the lesson with the autopilot. Returns every event and the moves Valgrim used, in order.
func play(s: BattleState, guard := false) -> Dictionary:
	var used: Array = []
	var all: Array = []
	for _i in 30:
		if s.result != "":
			break
		if s.phase == "replace":
			all.append_array(BattleEngine.choose_replacement(s, BattleEngine.auto_replacement(s)))
			continue
		var action := {"kind": "guard", "style": "block"} if guard and BattleEngine.can_guard(s) else BattleEngine.auto_action(s)
		var ev := BattleEngine.take_turn(s, action)
		for e in ev:
			if str(e["type"]) == "move" and int(e["side"]) == 1:
				used.append(str(e["move"]))
		all.append_array(ev)
	return {"events": all, "used": used}


func voice_test() -> void:
	var lines := ValgrimVoice.lines()
	check(lines.size() == 10, "Valgrim has 10 voice lines (%d)" % lines.size())
	var short := true
	for id: String in lines:
		var words := ValgrimVoice.text(id).split(" ").size()
		short = short and words >= 2 and words <= 7 and id.begins_with("valgrim_")
	check(short, "every line is short enough for 1 to 3 seconds of voice")
	for mid: String in ValgrimVoice.MOVE_LINES:
		check(lines.has(ValgrimVoice.MOVE_LINES[mid]), "%s has a line" % mid)
	check(ValgrimVoice.stream("valgrim_intro") == null or ValgrimVoice.stream("valgrim_intro") is AudioStream, "a missing recording is simply skipped")
	for id: String in ValgrimVoice.lines():
		var rec := ValgrimVoice.stream(id)
		check(rec != null and rec.get_length() > 0.5 and rec.get_length() < 5.0, "%s has its ElevenLabs recording (%s s)" % [id, str(rec.get_length() if rec != null else -1)])
	check(ValgrimVoice.dialog_line("valgrim_intro").begins_with("Valgrim: [stern] "), "his lines use his stern portrait")


func rules_test() -> void:
	var content := ContentDB.load_default()
	check(content.is_valid(), "the content loads: %s" % str(content.errors.slice(0, 3)))
	var v := content.get_character(BattleEngine.STORM_GOD)
	check(v != null and v.kind == "boss" and ResourceLoader.exists(v.sheet), "Valgrim is a boss with his own battle sheet")
	check(ResourceLoader.exists(StormLesson.POSES), "his special poses sheet is in")
	check(ResourceLoader.exists("res://assets/portraits/valgrim.png") and ResourceLoader.exists("res://assets/portraits/valgrim_kind.png"), "his two portraits are in")
	check(ResourceLoader.exists("res://assets/battle/backgrounds/ropeway_storm_background.png"), "the storm background is in")
	for mid in BattleEngine.STORM_LESSON_MOVES:
		check(content.moves.has(mid), "%s exists" % mid)
		check(StormGodFX.TIMING.has(mid.trim_prefix("valgrim_")), "%s has its own set piece" % mid)
		var tm: Array = StormGodFX.TIMING[mid.trim_prefix("valgrim_")]
		check(float(tm[1]) < float(tm[0]), "%s lands its hit before it ends" % mid)
	for n in ["storm_thunder", "storm_rumble", "storm_charge", "storm_crack", "storm_zap", "storm_whoosh", "storm_impact", "storm_howl"]:
		check(ResourceLoader.exists("res://assets/sfx/storm/%s.wav" % n), "the %s sound is in" % n)
	# a team of three: every super, then Storm's End takes everyone
	var s := lesson(["iron_man", "goku", "kratos"])
	var vg := s.fighter(1)
	check(vg.def.id == "valgrim" and vg.level == BattleEngine.STORM_LESSON_LEVEL, "Valgrim fights at level %d" % BattleEngine.STORM_LESSON_LEVEL)
	check(BattleEngine.catch_problem(s, "space") != "", "you can't catch Valgrim")
	var r := play(s)
	var used: Array = r["used"]
	check(s.result == "defeat", "the lesson always ends with your team down (got '%s')" % s.result)
	check(used == BattleEngine.STORM_LESSON_MOVES, "Valgrim uses his opener, all four supers, then Storm's End (%s)" % str(used))
	check(s.fighter(1).hp >= s.fighter(1).max_hp * BattleEngine.STORM_HP_FLOOR / 100, "you can't push him under %d%% HP" % BattleEngine.STORM_HP_FLOOR)
	var kos_before_finale := 0
	var finale := false
	var wiped := false
	for e in r["events"]:
		if str(e["type"]) == "move" and str(e.get("move", "")) == BattleEngine.STORM_FINALE:
			finale = true
		if str(e["type"]) == "ko" and int(e["side"]) == 0 and not finale:
			kos_before_finale += 1
		if bool(e.get("storm_wipe", false)):
			wiped = true
	check(kos_before_finale == 2, "his supers knock out two of the three before Storm's End (got %d)" % kos_before_finale)
	check(not wiped, "the last hero standing faces Storm's End alone")
	check(s.teams[0].all(func(f: Fighter): return f.hp == 0), "every hero is down at the end")
	# guarding halves what his supers take
	var a := lesson(["goku"], 30)
	BattleEngine.take_turn(a, {"kind": "move", "move": a.fighter(0).moves[0]})
	var b := lesson(["goku"], 30)
	BattleEngine.take_turn(b, {"kind": "guard", "style": "block"})
	check(b.fighter(0).hp > a.fighter(0).hp, "GUARD takes the edge off his opener (%d vs %d HP left)" % [b.fighter(0).hp, a.fighter(0).hp])
	# a lone hero still sees the whole show
	var one := lesson(["goku"])
	var r1 := play(one)
	check((r1["used"] as Array) == BattleEngine.STORM_LESSON_MOVES, "one hero alone still sees every super")
	# Storm's End takes the whole bench too (here: two heroes still up when it comes)
	var two := lesson(["goku", "kratos"], 40)
	two.turn = BattleEngine.STORM_LESSON_MOVES.size()
	var r2 := BattleEngine.take_turn(two, {"kind": "move", "move": two.fighter(0).moves[0]})
	check(r2.any(func(e): return bool(e.get("storm_wipe", false))) and two.result == "defeat", "Storm's End takes everyone left at once")
	# other fights are untouched
	check(BattleEngine.enemy_action(lesson(["goku"])).get("move", "") == BattleEngine.STORM_LESSON_MOVES[0], "the lesson opens with Storm Cleave")


# ------------------------------------------------------------------ the screens

func ready_at(id: String) -> OverworldScreen:
	await process_frame
	await process_frame
	for _i in range(3000):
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


## Answers dialogue on the map (choice 0 = YES) until a battle starts or the map is free again.
func drive(choice: int) -> String:
	var heard: Array[String] = []
	for _i in range(9000):
		var cur: Control = main.get("current")
		var w := cur as OverworldScreen
		if w == null:
			break
		if bool(w.dialog.get("_choosing")):
			w.dialog.emit_signal("_picked", choice)
		elif w.dialog.active:
			var label: Label = w.dialog.get("_label")
			if label != null and not heard.has(label.text):
				heard.append(label.text)
			w.dialog.emit_signal("_next")
		elif not w.busy:
			break
		await process_frame
	return "\n".join(heard)


func talk_to(w: OverworldScreen, id: String) -> void:
	var a: Actor = w.npcs.get(id)
	if a == null:
		check(false, "%s is on %s" % [id, w.map.id])
		return
	for d: String in ["down", "up", "left", "right"]:
		var stand: Vector2i = a.cell + TownMap.DIRS[d]
		if not w.map.is_blocked(stand) and w.map.warp_at(stand).is_empty():
			w.player.place(stand)
			w.player.face(OverworldScreen.OPPOSITE[d])
			w.call("_interact")
			return
	check(false, "can stand next to " + id)


func screens_test() -> void:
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
	story = Story.new_story("Storm QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete",
			"sable_ink_warden_defeated", "pagoda_cleared", "kratos_joined", "ropeway_quest_started", "ropeway_fixed", "skystep_haven_open"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	var w := await setup("windline_ridge", "from_ropeway")
	if w == null:
		return
	check(StormLesson.should_ambush(main, {"up": true}) and not StormLesson.should_ambush(main, {"up": false}), "the storm waits for your first ride up, not down")
	talk_to(w, "windline_tetsu")
	var said := await drive(0)
	check(said.contains("Flying") and said.contains("Valgrim"), "the storm stops the car, your partner spots him and he answers")
	check(ValgrimVoice.played.slice(0, 3) == ["valgrim_ambush", "valgrim_intro", "valgrim_brace"], "his three ambush lines are voiced in order (%s)" % str(ValgrimVoice.played))
	check(said.contains(ValgrimVoice.text("valgrim_ambush")) and said.contains(ValgrimVoice.text("valgrim_brace")), "his words show on screen before the recordings are in")
	var b: Control = null
	for _i in 2400:
		var cur: Control = main.get("current")
		if cur != null and cur.get("encounter_id") == BattleEngine.STORM_LESSON:
			b = cur
			break
		await process_frame
	check(b != null, "Valgrim's battle starts on the ropeway")
	if b == null:
		return
	check(str(b.get("background")) == "ropeway_storm", "it is fought in the storm")
	await process_frame
	var st: BattleState = b.get("state")
	check(st != null and st.fighter(1).def.id == "valgrim", "Valgrim is the opponent")
	# play it out on the real screen (reduced motion keeps the supers short)
	for _i in 30000:
		if st.result != "" and str(b.get("mode")) == "end":
			break
		var mode := str(b.get("mode"))
		if not bool(b.get("_busy")):
			if mode == "main":
				b.call("_do_action", BattleEngine.auto_action(st))
			elif mode == "replace":
				b.call("_do_replace", BattleEngine.auto_replacement(st))
		if not bool(b.get("_typing")) and int(b.get("_attack_side")) < 0 and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame
	check(st.result == "defeat", "the battle screen plays the whole lesson to Storm's End")
	for id: String in ["valgrim_sky_splitter", "valgrim_thunder_rain", "valgrim_godfall", "valgrim_storms_end", "valgrim_win"]:
		check(id in ValgrimVoice.played, "his battle line %s plays" % id)
	var vlog := false
	for l: String in (b.get("log_lines") as Array):
		vlog = vlog or l.contains(ValgrimVoice.text("valgrim_storms_end"))
	check(vlog, "his Storm's End line shows in the battle text")
	b.call("_leave", false)
	check(Story.has(story, StormLesson.FLAG), "the lesson is marked done")
	check((story.get("hp", {}) as Dictionary).is_empty(), "the team is healed right away in the save")
	w = null
	var heard := ""
	for _i in 6000:
		var cur := main.get("current") as OverworldScreen
		if cur != null:
			if cur.dialog.active and not bool(cur.dialog.get("_choosing")):
				var label: Label = cur.dialog.get("_label")
				if label != null and not heard.contains(label.text):
					heard += label.text + "\n"
				cur.dialog.emit_signal("_next")
			if cur.map.id == "skystep_haven" and not cur.busy:
				w = cur
				break
		await process_frame
	check(heard.contains("GUARD") and heard.contains("healed"), "back on the ropeway he explains the lesson and heals your team")
	check("valgrim_mercy" in ValgrimVoice.played and "valgrim_farewell" in ValgrimVoice.played, "his mercy and farewell lines are voiced")
	check(w != null and Story.has(story, "rode_ropeway"), "after his lesson the ride goes on to Skystep Haven")
	# the next ride up is a normal one
	check(not StormLesson.should_ambush(main, {"up": true}), "the storm only comes once")


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 6.0
	voice_test()
	rules_test()
	await screens_test()
	if main != null:
		main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("STORM LESSON: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
