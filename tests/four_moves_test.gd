extends SceneTree
## The four-move rule (like Pokemon) and the touches that came with it:
##   - every hero carries at most 4 moves; FIGHT moves and SPECIAL MOVES share the slots; ULTIMATE, Transform,
##     REWIND and a Shinobi's JUTSU take none
##   - a fifth move asks which move to forget (or to give it up), on the real battle screen
##   - enemy trainers, wild heroes and bosses also know at most 4
##   - old saves keep their default four; forgotten moves come back at the Move Reminder (Center nurse)
##   - a hero caught with a full team goes to the PC box
##   - ITEMS in battle opens the bag with the same pockets as the Esc menu
## godot --headless --path . -s res://tests/four_moves_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const BATTLE := preload("res://scenes/battle/battle.tscn")

var main: Control
var db: ContentDB
var checks := 0
var failures := 0
var file := "user://four_moves_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func eq(a: Variant, b: Variant, title: String) -> void:
	check(a == b, "%s (got %s, expected %s)" % [title, str(a), str(b)])


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	db = ContentDB.load_default()
	check(db.is_valid(), "content loads: %s" % str(db.errors))
	rules_test()
	learn_events_test()
	teach_test()
	save_test()
	battle_rules_test()
	enemies_test()
	catch_full_team_test()
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	settings["battle_speed"] = "4x"
	main.call("music", "")
	await learn_screen_test()
	await bag_screen_test()
	await reminder_screen_test()
	await nurse_offer_test()
	await wild_done_test()
	for p in [file]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("FOUR MOVES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ================================================================== the rules

func heroes() -> Array:
	return db.characters.keys().filter(func(id): return (db.characters[id] as CharacterDef).kind == "humanmon" and not (db.characters[id] as CharacterDef).preview_only)


func rules_test() -> void:
	var bad := 0
	for id: String in heroes():
		var d := db.get_character(id)
		for lv in range(1, 51):
			var all := Progression.learnable_ids(d, db, lv)
			var four := Progression.default_moveset(d, db, lv)
			var arts := four.filter(func(m): return Progression.is_special_move(d, db, m))
			var ok := four.size() == mini(Progression.MOVE_SLOTS, all.size()) and four.all(func(m): return all.has(m))
			# at most one SPECIAL MOVE by default, unless there aren't three FIGHT moves to fill the rest
			var normals := all.filter(func(m): return not Progression.is_special_move(d, db, m)).size()
			ok = ok and (arts.size() <= 1 or normals < 3)
			if not ok:
				bad += 1
				if bad < 4:
					printerr("  default four for %s at Lv %d: %s" % [id, lv, str(four)])
	eq(bad, 0, "every hero's default four, at every level, are four moves it has learned (one SPECIAL MOVE at most)")
	var im := db.get_character("iron_man")
	eq(Progression.default_moveset(im, db, 1), ["punch", "laser"] as Array[String], "Iron Man at Lv 1 knows his first two")
	eq(Progression.default_moveset(im, db, 5), ["punch", "laser", "repulsor_jab", "missiles"] as Array[String], "four FIGHT moves at Lv 5, in his own order")
	var at8 := Progression.default_moveset(im, db, 8)
	check(at8.size() == 4 and at8.has("art_iron_man_1") and at8.has("flight_dive") and not at8.has("punch"), "Lv 8 default: newest SPECIAL MOVE and three newest FIGHT moves (%s)" % str(at8))
	eq(Progression.resolve_moveset(im, db, 30, ["nope", "punch", "punch", 5, "art_iron_man_3"]).slice(0, 2), ["punch", "art_iron_man_3"] as Array[String], "the save's own picks come first, junk dropped")
	eq(Progression.resolve_moveset(im, db, 30, ["nope", "punch", "punch", 5, "art_iron_man_3"]).size(), 4, "an empty slot fills from the default")
	eq(Progression.resolve_moveset(im, db, 3, ["mega_beam", "punch"]), ["punch", "laser", "repulsor_jab"] as Array[String], "a move it can't know yet is dropped")
	# ULTIMATE / JUTSU are powers, not moves: the signature jutsu never takes a slot
	var naruto := db.get_character("naruto")
	check(not Progression.learnable_ids(naruto, db, 50).has(naruto.special_moves[0]), "a Shinobi's JUTSU takes no slot")


func learn_events_test() -> void:
	var p := {"humanmons": {"iron_man": {"level": 7, "xp": 0, "moves": ["punch", "laser", "repulsor_jab", "missiles"]}}}
	var ev := Progression.give_xp_events(p, db, ["iron_man"], Progression.xp_to_next(7))
	var learns := ev.filter(func(e): return e["kind"] == "learn")
	eq(learns.map(func(e): return e["move"]), ["flight_dive", "art_iron_man_1"], "Lv 8 with four moves: two 'wants to learn' events, FIGHT move first")
	eq(str(learns[0]["text"]), "Iron Man wants to learn Flight Dive.", "the prompt line")
	eq(str(learns[1]["text"]), "Iron Man wants to learn the SPECIAL MOVE Unibeam Max.", "a SPECIAL MOVE says so")
	eq(Progression.moveset_of(p, db, "iron_man"), ["punch", "laser", "repulsor_jab", "missiles"] as Array[String], "until answered, nothing changes")
	check(ev.any(func(e): return e["kind"] == "guard"), "Dodge still announced at Lv 8")
	# with room, a new move just goes in
	var q := {"humanmons": {"iron_man": {"level": 4, "xp": 0}}}
	var ev2 := Progression.give_xp_events(q, db, ["iron_man"], Progression.xp_to_next(4))
	check(ev2.any(func(e): return e["kind"] == "move" and e["text"] == "Iron Man learned Missiles!"), "the fourth move fills the empty slot")
	eq(Progression.moveset_of(q, db, "iron_man").size(), 4, "and now he knows four")
	eq((q["humanmons"]["iron_man"]["moves"] as Array).size(), 4, "the four are kept in the save")
	# many levels at once: never more than four
	var big := {"humanmons": {"thor": {"level": 1, "xp": 0}}}
	var ev3 := Progression.give_xp_events(big, db, ["thor"], 1000000)
	eq(Progression.moveset_of(big, db, "thor").size(), 4, "Lv 1 to 50 in one go: still four")
	eq(ev3.filter(func(e): return e["kind"] == "move" and e["id"] == "thor").size(), 2, "two moves went into empty slots (Lv 3 and Lv 5)")
	check(ev3.filter(func(e): return e["kind"] == "learn").size() >= 5, "the rest asked (FIGHT moves at Lv 8/12, SPECIAL MOVES at 8/14/26)")
	# give_xp's plain text says the same
	var r := {"humanmons": {"iron_man": {"level": 7, "xp": 0, "moves": ["punch", "laser", "repulsor_jab", "missiles"]}}}
	check(Progression.give_xp(r, db, ["iron_man"], Progression.xp_to_next(7)).has("Iron Man wants to learn Flight Dive."), "give_xp's messages include the prompt")


func teach_test() -> void:
	var p := {"humanmons": {"iron_man": {"level": 30, "xp": 0, "moves": ["punch", "laser", "repulsor_jab", "missiles"]}}}
	eq(Progression.teach_move(p, db, "iron_man", "mega_beam", "laser"), "", "teach Mega Beam over Laser")
	eq(Progression.moveset_of(p, db, "iron_man"), ["punch", "mega_beam", "repulsor_jab", "missiles"] as Array[String], "the new move takes the forgotten one's slot")
	check(Progression.forgotten_moves(p, db, "iron_man").has("laser"), "Laser can be remembered later")
	check(Progression.teach_move(p, db, "iron_man", "flight_dive") != "", "no empty slot: it must forget something")
	check(Progression.teach_move(p, db, "iron_man", "punch", "missiles") != "", "can't learn a move it already knows")
	check(Progression.teach_move(p, db, "iron_man", "web_shot", "punch") != "", "can't learn another hero's move")
	check(Progression.teach_move(p, db, "iron_man", "flight_dive", "laser") != "", "can't forget a move it doesn't know")
	var low := {"humanmons": {"iron_man": {"level": 6, "xp": 0, "moves": ["punch", "laser", "repulsor_jab", "missiles"]}}}
	check(Progression.teach_move(low, db, "iron_man", "flight_dive", "punch") != "", "can't learn a move above its level")
	eq(Progression.teach_move(p, db, "iron_man", "art_iron_man_2", "punch"), "", "a SPECIAL MOVE can take a slot")
	check(Progression.swap_moves(p, db, "iron_man", 0, 3), "swap two moves")
	eq(Progression.moveset_of(p, db, "iron_man")[0], "missiles", "the order is kept")
	# forgetting drops the move's spent uses in a story
	var story := {"pp": {"iron_man": {"punch": 2, "laser": 3}}}
	Story.forget_pp(story, "iron_man", "punch")
	eq(story["pp"], {"iron_man": {"laser": 3}}, "a forgotten move's spent uses go with it")
	Story.forget_pp(story, "iron_man", "laser")
	check(not story.has("pp"), "and the empty record is dropped")


func save_test() -> void:
	# a save from before the rule: Lv 30 Iron Man knew all 6 moves and 3 SPECIAL MOVES
	var old := Story.new_story("Old")
	Story.give_starter(old, "iron_man")
	old["humanmons"]["iron_man"] = {"level": 30, "xp": 5}
	var clean := Story.clean(JSON.parse_string(JSON.stringify(old)), db)
	check(not (clean["humanmons"]["iron_man"] as Dictionary).has("moves"), "loading an old save writes nothing new (a save and load changes nothing)")
	var moves: Array = Progression.moveset_of(clean, db, "iron_man")
	eq(moves.size(), 4, "an old save keeps four moves")
	eq(Array(moves), Array(Progression.default_moveset(db.get_character("iron_man"), db, 30)), "its default four (best of what it knew)")
	eq(Progression.forgotten_moves(clean, db, "iron_man").size(), 5, "the other five wait at the Move Reminder")
	# a save with its own picks keeps them through a save and load, and junk is dropped
	clean["humanmons"]["iron_man"]["moves"] = ["punch", "laser", "punch", 7, "x".repeat(80), "mega_beam", "missiles"]
	var again := Story.clean(JSON.parse_string(JSON.stringify(clean)), db)
	eq(again["humanmons"]["iron_man"]["moves"], ["punch", "laser", "mega_beam", "missiles"], "the four picks survive a reload, junk dropped")
	var saved := Story.clean(JSON.parse_string(JSON.stringify(again)), db)
	eq(saved["humanmons"], again["humanmons"], "loading twice changes nothing")
	# the Arena profile keeps its picks too
	var prof := Progression.new_progress(db)
	prof["humanmons"]["thor"] = {"level": 20, "xp": 0, "moves": ["thunderstorm", "storm_call"]}
	var cleaned := SaveGame.clean(JSON.parse_string(JSON.stringify(prof)), db)
	eq(cleaned["humanmons"]["thor"].get("moves"), ["thunderstorm", "storm_call"], "Arena keeps the hero's own moves")


# ================================================================== battles

func story_battle(story: Dictionary, party: Array, enc: String, extra := {}) -> BattleState:
	var o := Progression.battle_options(story, party)
	o["story"] = true
	o["enemy_level"] = 20
	o["seed"] = 4
	(o["specials"] as Array).append_array(["ultimate", "scan"])
	o.merge(extra, true)
	var r := BattleEngine.create_battle(db, party, enc, o)
	check(r["state"] != null, "battle starts (%s)" % str(r["errors"]))
	return r["state"]


func battle_rules_test() -> void:
	var story := Story.new_story("B")
	Story.give_starter(story, "iron_man")
	story["humanmons"]["iron_man"] = {"level": 30, "xp": 0, "moves": ["punch", "art_iron_man_2", "mega_beam", "laser"]}
	var s := story_battle(story, ["iron_man"], "first_fight")
	var f := s.fighter(0)
	eq(f.moves, ["punch", "mega_beam", "laser"] as Array[String], "FIGHT moves are the save's, in order")
	eq(f.arts, ["art_iron_man_2"] as Array[String], "the SPECIAL MOVE in its slots")
	eq(BattleEngine.move_options(s).size(), 3, "FIGHT shows three")
	eq(BattleEngine.art_options(s).map(func(o): return (o["move"] as MoveDef).id), ["art_iron_man_2"], "SPECIAL MOVES shows only the one it knows")
	check(BattleEngine.special_options(s).any(func(o): return o["id"] == "arts" and str(o["info"]).contains("deadly signature attack")), "SPECIAL lists SPECIAL MOVES (one)")
	eq(BattleEngine.check_action(s, {"kind": "art", "move": "art_iron_man_1"}), "Unibeam Max isn't one of Iron Man's 4 moves.", "a forgotten SPECIAL MOVE can't be used")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "missiles"}) != "", "a forgotten FIGHT move can't be used")
	eq(BattleEngine.check_action(s, {"kind": "art", "move": "art_iron_man_2"}), "", "the known SPECIAL MOVE works")
	# no SPECIAL MOVE in its four: no SPECIAL MOVES entry
	story["humanmons"]["iron_man"]["moves"] = ["punch", "mega_beam", "laser", "missiles"]
	var s2 := story_battle(story, ["iron_man"], "first_fight")
	check(not BattleEngine.special_options(s2).any(func(o): return o["id"] == "arts"), "four FIGHT moves: SPECIAL has no SPECIAL MOVES")
	s2.fighter(0).ultimate_meter = BattleEngine.ULTIMATE_MAX
	check(BattleEngine.special_options(s2).any(func(o): return o["id"] == "ultimate"), "ULTIMATE stays (it's a power, not a move)")
	s2.fighter(0).moves.erase("mega_beam")
	eq(BattleEngine.check_action(s2, {"kind": "ultimate"}), "", "ULTIMATE works even when its move isn't one of the four")
	# every hero, every level, in a story battle: never more than four
	var over := 0
	for id: String in heroes():
		for lv in [1, 5, 8, 12, 14, 26, 50]:
			var st := Story.new_story("L")
			st["party"] = [id]
			st["humanmons"] = {id: {"level": lv, "xp": 0}}
			var b := story_battle(st, [id], "first_fight")
			if b == null:
				continue
			var me := b.fighter(0)
			if me.moves.size() + me.arts.size() > Progression.MOVE_SLOTS or me.moves.size() + me.arts.size() == 0:
				over += 1
	eq(over, 0, "every hero at every level fights with 1 to 4 moves")
	# free mode (tests, Training) still knows everything
	var free: BattleState = BattleEngine.create_battle(db, ["iron_man"], "first_fight")["state"]
	eq(free.fighter(0).moves.size(), 6, "free mode: every FIGHT move")
	eq(free.fighter(0).arts.size(), 3, "free mode: every SPECIAL MOVE")


func enemies_test() -> void:
	var too_many: Array = []
	for eid in db.encounters:
		var enc: EncounterDef = db.encounters[eid]
		if enc.mirror:
			continue
		for leveled in [true, false]:
			var o := {"levels": {"iron_man": 50}, "enemy_level": 50, "story": true, "seed": 2, "enemy_specials": true} if leveled else {}
			var r := BattleEngine.create_battle(db, ["iron_man"], eid, o)
			if r["state"] == null:
				continue
			for f: Fighter in (r["state"] as BattleState).teams[1]:
				if f.moves.size() + f.arts.size() > Progression.MOVE_SLOTS:
					too_many.append("%s/%s" % [eid, f.def.id])
	eq(too_many, [], "every trainer, Blot and boss in every encounter carries at most 4 moves, SPECIAL MOVES included")
	var jun: BattleState = BattleEngine.create_battle(db, ["iron_man"], "rival_jun_1_vs_iron_man", {"story": true, "levels": {"iron_man": 6}, "enemy_level": 6, "special_lesson": true, "seed": 3})["state"]
	eq(jun.fighter(1).moves.size() + jun.fighter(1).arts.size(), Progression.MOVE_SLOTS, "Jun's lesson hero: its first SPECIAL MOVE takes a slot, still four")
	var wild_bad: Array = []
	for id: String in heroes():
		for lv in [3, 12, 50]:
			var r := BattleEngine.create_battle(db, ["iron_man"], "wild", {"wild": id, "levels": {"iron_man": 10}, "enemy_level": lv, "stones": ["mind"], "seed": 3}) if id != "iron_man" else {"state": null}
			if r["state"] == null:
				continue
			var foe := (r["state"] as BattleState).fighter(1)
			if foe.moves.size() > Progression.MOVE_SLOTS or foe.moves != Progression.default_moveset(foe.def, db, lv, false):
				wild_bad.append("%s Lv%d" % [id, lv])
	eq(wild_bad, [], "a wild hero knows the four FIGHT moves it learned most recently")
	# Goku's Route 1 spar is written around four moves
	var spar: BattleState = BattleEngine.create_battle(db, ["iron_man"], BattleEngine.ROUTE1_SPAR, {"levels": {"iron_man": 5}, "story": true})["state"]
	eq(Array(spar.fighter(1).moves), BattleEngine.ROUTE1_SPAR_MOVES, "Goku spars with exactly his four spar moves")
	# the Creator copies your four
	var story := Story.new_story("M")
	Story.give_starter(story, "iron_man")
	story["humanmons"]["iron_man"] = {"level": 40, "xp": 0, "moves": ["punch", "art_iron_man_3", "mega_beam", "laser"]}
	var mirror := story_battle(story, ["iron_man"], "creator_boss", {"player_name": "Adi"}) if db.encounters.has("creator_boss") else null
	if mirror != null:
		var copy := mirror.fighter(1)
		eq(copy.moves.size() + copy.arts.size(), 4, "the Creator's copy has your four")
	# ContentDB refuses an enemy with five moves
	var bad := ContentDB.new()
	bad.load_files(ContentDB.DEFAULT_FILES, [{"characters": [{"id": "qa_five", "name": "Five", "kind": "enemy", "stone": "neutral", "hp": 50, "atk": 5, "def": 5, "spd": 5,
		"moves": ["punch", "laser", "missiles", "mega_beam", "web_shot"]}]}])
	check(bad.errors.any(func(e: String): return e.contains("qa_five") and e.contains("at most 4")), "an enemy listing five moves is refused")


func catch_full_team_test() -> void:
	var story := Story.new_story("Full")
	Story.give_starter(story, "iron_man")
	for id in ["thor", "batman", "flash", "black_widow", "spider_man"]:
		Story.add_caught(story, id, 10, 30)
	eq((story["party"] as Array).size(), 6, "a team of six")
	var o := {"levels": {}, "wild": "hulk", "enemy_level": 8, "stones": ["power"], "story": true, "seed": 1}
	for id in story["party"]:
		o["levels"][id] = 10
	var no_room: BattleState = BattleEngine.create_battle(db, story["party"], "wild", o)["state"]
	eq(BattleEngine.catch_problem(no_room, "power"), "Your gauntlet is full! All six sockets hold a Humanmon.", "no PC room: the old message")
	o["box_room"] = Story.box_has_room(story)
	check(bool(o["box_room"]), "the PC box has room")
	var s: BattleState = BattleEngine.create_battle(db, story["party"], "wild", o)["state"]
	eq(BattleEngine.catch_problem(s, "power"), "", "with PC room, a full team can still catch")
	var known: Array = s.fighter(1).moves.duplicate()
	eq(Story.add_caught(story, "hulk", 8, 12, known), "box", "the sixth catch goes to the PC box")
	check(not (story["party"] as Array).has("hulk") and (story["box"] as Array).has("hulk"), "in the box, not the team")
	check(not (story.get("hp", {}) as Dictionary).has("hulk"), "boxed heroes are healed (no HP kept)")
	eq(story["humanmons"]["hulk"]["moves"], known, "it keeps the moves it fought with")
	eq(Story.add_caught(story, "hulk", 8, 12), "", "a hero you already have isn't added twice")
	check(Story.box_address(Story.box_layout(story), "hulk").x >= 0, "the box layout has it")


# ================================================================== the real battle screen

func start_screen(options: Dictionary, party: Array, enc: String) -> Control:
	main.set("battle_context", "story")
	var b := BATTLE.instantiate() as Control
	b.set("main", main)
	b.set("party_ids", party)
	b.set("encounter_id", enc)
	b.set("options", options)
	b.set("story", true)
	root.add_child(b)
	await settle(b, ["main"])
	return b


func settle(b: Control, modes: Array, cap := 4000) -> void:
	for _i in cap:
		if str(b.get("mode")) in modes and not bool(b.get("_busy")) and not bool(b.get("_waiting")):
			return
		if bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame
	check(false, "battle screen reached %s (stuck in %s)" % [str(modes), str(b.get("mode"))])


func button(b: Control, label: String) -> Button:
	for c in (b.get("_menu_area") as Control).get_children():
		if c is Button and (str((c as Button).get_meta("label", (c as Button).text)) == label or (c as Button).text == label):
			return c
	return null


func press(b: Control, label: String) -> void:
	var bt := button(b, label)
	check(bt != null, "button '%s' is there (mode %s)" % [label, str(b.get("mode"))])
	if bt != null:
		bt.pressed.emit()
	await process_frame
	await process_frame


func learn_screen_test() -> void:
	var story := Story.new_story("Learn")
	Story.give_starter(story, "iron_man")
	story["humanmons"]["iron_man"] = {"level": 7, "xp": Progression.xp_to_next(7) - 1, "moves": ["punch", "laser", "repulsor_jab", "missiles"]}
	story["pp"] = {"iron_man": {"punch": 3}}
	(main.get("progress") as Dictionary)["story"] = story
	var o := Progression.battle_options(story, ["iron_man"])
	o.merge({"story": true, "wild": "flash", "enemy_level": 2, "stones": [], "seed": 5, "bag": {}}, true)
	var b: Control = await start_screen(o, ["iron_man"], "wild")
	var st: BattleState = b.get("state")
	st.fighter(1).hp = 1
	st.fighter(0).spd = 999
	b.call("_do_action", {"kind": "move", "move": "missiles"})
	var heard: Array[String] = []
	var msg: Label = b.get("_msg")
	var picks := 0
	var asks := 0
	for _i in 6000:
		var mode := str(b.get("mode"))
		if bool(b.get("_waiting")):
			if not heard.has(msg.text):
				heard.append(msg.text)
			b.call("_do_advance")
		elif mode == "learn_ask" and not bool(b.get("_busy")):
			asks += 1
			if not heard.has(msg.text):
				heard.append(msg.text)
			# 1st prompt (Flight Dive): YES, forget Punch. 2nd (Unibeam Max): NO, then keep trying, YES, Esc out of
			# the picker, then give it up.
			var answer := "YES, forget a move"
			match asks:
				2: answer = "NO, keep its moves"
				3: answer = "NO, keep trying"
				4: answer = "YES, forget a move"
				5: answer = "YES, give it up"
			await press(b, answer)
		elif mode == "learn_pick" and not bool(b.get("_busy")):
			picks += 1
			check((b.get("_team_prompt") as String) == "Forget which move?", "the picker asks which move to forget")
			var shown: Array = (b.get("_menu_area") as Control).get_children().filter(func(c): return c is Button).map(func(c): return str(c.get_meta("move_id", "")))
			if picks == 1:
				eq(shown, ["punch", "laser", "repulsor_jab", "missiles", "flight_dive"], "the four moves, then the new one")
				await press(b, "Punch")
			else:
				var ev := InputEventAction.new()
				ev.action = "ui_cancel"
				ev.pressed = true
				Input.parse_input_event(ev)
				await process_frame
				await process_frame
				if str(b.get("mode")) == "learn_pick":
					b.call("_cancel_menu")
					await process_frame
		elif mode == "end":
			break
		await process_frame
	eq(str(b.get("mode")), "end", "the battle reaches its end screen")
	check(heard.has("Iron Man wants to learn Flight Dive."), "'wants to learn' is said")
	check(heard.has("But Iron Man can only know 4 moves."), "the 4-move limit is explained")
	check(heard.has("Forget a move to make room for Flight Dive?"), "asked to forget a move")
	check(heard.has("Iron Man forgot Punch."), "Punch forgotten")
	check(heard.has("And... Iron Man learned Flight Dive!"), "Flight Dive learned")
	check(heard.has("Stop trying to teach Iron Man Unibeam Max?"), "asked to stop trying")
	check(heard.has("Iron Man did not learn Unibeam Max."), "gave up the SPECIAL MOVE")
	eq(asks, 5, "five questions in that order")
	eq(picks, 2, "the picker opened twice")
	eq(Progression.moveset_of(story, db, "iron_man"), ["flight_dive", "laser", "repulsor_jab", "missiles"] as Array[String], "the save: Flight Dive in Punch's slot")
	check(not ((story.get("pp", {}) as Dictionary).get("iron_man", {}) as Dictionary).has("punch"), "Punch's spent uses are gone")
	check(Progression.forgotten_moves(story, db, "iron_man").has("punch") and Progression.forgotten_moves(story, db, "iron_man").has("art_iron_man_1"), "both can be remembered later")
	check((b.get("log_lines") as Array).has("And... Iron Man learned Flight Dive!"), "the battle log has it")
	# Continue keeps the battle's spent uses, but not for the move just forgotten
	st.fighter(0).pp["punch"] = 0
	st.fighter(0).pp["laser"] = 2
	Story.keep_pp(story, st.teams[0], db)
	var kept: Dictionary = (story.get("pp", {}) as Dictionary).get("iron_man", {})
	check(not kept.has("punch") and int(kept.get("laser", -1)) == 2, "keeping PP after the battle skips the forgotten move (%s)" % str(kept))
	b.queue_free()
	await process_frame


func bag_screen_test() -> void:
	var story := Story.new_story("Bag")
	Story.give_starter(story, "iron_man")
	story["humanmons"]["iron_man"] = {"level": 12, "xp": 0}
	(main.get("progress") as Dictionary)["story"] = story
	var o := Progression.battle_options(story, ["iron_man"])
	o.merge({"story": true, "wild": "flash", "enemy_level": 5, "stones": Story.stones(story), "seed": 5, "bag": {"small_potion": 2, "ether": 1}}, true)
	var b: Control = await start_screen(o, ["iron_man"], "wild")
	var st: BattleState = b.get("state")
	await press(b, "ITEMS")
	check(bool(b.get("_bag_open")), "ITEMS opens the bag")
	eq(str(b.get("mode")), "stones", "a wild battle opens on the STONES pocket")
	var fo := root.gui_get_focus_owner()
	check(fo is Button and str((fo as Button).get_meta("stone", "")) == "soul", "the first Stone has the cursor")
	for tab in ["SUPPLIES", "STONES", "KEY ITEMS"]:
		check(button(b, tab) != null, "pocket tab %s" % tab)
	# Left / Right on the tabs changes pocket
	button(b, "STONES").grab_focus()
	await process_frame
	var left := InputEventAction.new()
	left.action = "ui_left"
	left.pressed = true
	Input.parse_input_event(left)
	await process_frame
	await process_frame
	await process_frame
	eq(str(b.get("mode")), "items", "Left on the tabs opens SUPPLIES")
	check(button(b, "Small Potion") != null and button(b, "Ether") != null, "SUPPLIES lists the potions")
	var turn := st.turn
	await press(b, "Small Potion")
	check(str(b.get("mode")) == "items" and (b.get("_side_info") as RichTextLabel).text.contains("full HP"), "a potion at full HP stays in the bag")
	await press(b, "KEY ITEMS")
	check(button(b, "The Gauntlet") != null and button(b, "Town Map") != null, "KEY ITEMS has the Gauntlet and the Town Map")
	await press(b, "Town Map")
	check((b.get("_side_info") as RichTextLabel).text.contains("can't be used in battle"), "key items say they can't be used in battle")
	eq(st.turn, turn, "looking through the bag spends no turn")
	b.call("_cancel_menu")
	await process_frame
	eq(str(b.get("mode")), "main", "Esc closes the bag")
	check(not bool(b.get("_bag_open")), "the bag panel is gone")
	# a trainer's hero: the Stone says why
	b.queue_free()
	await process_frame
	var t := Progression.battle_options(story, ["iron_man"])
	t.merge({"story": true, "stones": Story.stones(story), "seed": 5, "bag": {"small_potion": 1}, "enemy_level": 5}, true)
	var tb: Control = await start_screen(t, ["iron_man"], "route1_kenji")
	await press(tb, "ITEMS")
	eq(str(tb.get("mode")), "items", "a trainer battle opens on SUPPLIES")
	await press(tb, "STONES")
	await press(tb, "SOUL")
	check((tb.get("_side_info") as RichTextLabel).text.contains("Only wild Humanmons can be caught."), "a Stone at a trainer's hero says why not")
	eq(str(tb.get("mode")), "stones", "and the bag stays open")
	tb.queue_free()
	await process_frame


func reminder_screen_test() -> void:
	var story := Story.new_story("Remind")
	Story.give_starter(story, "iron_man")
	Story.add_caught(story, "thor", 1, 20)
	story["humanmons"]["iron_man"] = {"level": 30, "xp": 0, "moves": ["flight_dive", "laser", "repulsor_jab", "missiles"]}
	story["pp"] = {"iron_man": {"laser": 1}}
	var m := MoveReminderScreen.new()
	m.main = main
	m.story = story
	root.add_child(m)
	await process_frame
	eq(m.step, "hero", "the reminder opens on the team")
	m._pick(1)   # Thor at Lv 1 has nothing to remember
	check(m.step == "hero" and m._note.contains("no other move"), "a hero with nothing to remember says so")
	m._pick(0)
	eq(m.step, "move", "Iron Man: what he can remember")
	check(m._items.has("punch") and m._items.has("mega_beam") and m._items.has("art_iron_man_3"), "forgotten moves and SPECIAL MOVES are listed")
	check(not m._items.has("laser"), "known moves aren't")
	m._pick(m._items.find("art_iron_man_3"))
	eq(m.step, "slot", "then which move to forget")
	m._pick(1)   # Laser
	eq(Progression.moveset_of(story, db, "iron_man"), ["flight_dive", "art_iron_man_3", "repulsor_jab", "missiles"] as Array[String], "Suit Legion takes Laser's slot")
	check(m._note.contains("forgot Laser") and m._note.contains("remembered Suit Legion"), "the screen says what happened")
	check(not story.has("pp"), "Laser's spent uses went with it")
	eq(m.step, "hero", "back to the team")
	m._pick(0)
	m.back()
	eq(m.step, "hero", "Esc steps back")
	var closed := [false]
	m.finished.connect(func(): closed[0] = true)
	m.back()
	check(closed[0], "Esc on the team list closes the reminder")
	await process_frame


func nurse_offer_test() -> void:
	var story := Story.new_story("Nurse")
	Story.set_flag(story, "intro_done")
	Story.give_starter(story, "iron_man")
	story["humanmons"]["iron_man"] = {"level": 12, "xp": 0}
	story["map"] = "center"
	story["pos"] = [5, 7]
	story["facing"] = "up"
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	main.call("show_overworld")
	var w: OverworldScreen = null
	for _i in 600:
		w = main.get("current") as OverworldScreen
		if w != null and w.map.id == "center" and not w.busy:
			break
		if w != null and w.dialog.active:
			w.dialog.emit_signal("_next")
		await process_frame
	check(w != null and w.map.id == "center", "in a Center")
	if w == null:
		return
	check(w._can_remember_moves(), "a hero with forgotten moves: the nurse can offer the Move Reminder")
	w.call("_offer_pc_box", "Nurse")
	var seen := false
	for _i in 300:
		if bool(w.dialog.get("_choosing")):
			eq(Array(w.dialog.get("_choice_texts")), ["MOVES", "NO THANKS"], "one hero and nothing boxed: MOVES and NO THANKS")
			w.dialog.emit_signal("_picked", 0)
		for c in w.get_children():
			if c is MoveReminderScreen:
				seen = true
				(c as MoveReminderScreen).close()
		if seen:
			break
		await process_frame
	check(seen, "MOVES opens the Move Reminder")
	for _i in 30:
		await process_frame
	story["humanmons"]["iron_man"] = {"level": 1, "xp": 0}
	check(not w._can_remember_moves(), "nothing forgotten: no offer")


func wild_done_test() -> void:
	var story := Story.new_story("Box")
	Story.give_starter(story, "iron_man")
	for id in ["thor", "batman", "flash", "black_widow", "spider_man"]:
		Story.add_caught(story, id, 10, 30)
	(main.get("progress") as Dictionary)["story"] = story
	var o := {"levels": {}, "wild": "hulk", "enemy_level": 8, "stones": ["power"], "story": true, "seed": 1, "box_room": true}
	for id in story["party"]:
		o["levels"][id] = 10
	var s: BattleState = BattleEngine.create_battle(db, story["party"], "wild", o)["state"]
	s.result = "caught"
	main.set("story_session", {"beaten": [], "pending": [], "banner_map": "", "wild": []})
	main.call("_wild_done", story, s, false)
	var pending: Array = (main.get("story_session") as Dictionary)["pending"]
	check(pending.any(func(t): return str(t).contains("sent to the PC box")), "the field says the catch went to the PC box (%s)" % str(pending))
	check((story["box"] as Array).has("hulk") and (story["party"] as Array).size() == 6, "Hulk is in the box, the team still six")
