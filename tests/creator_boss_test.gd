extends SceneTree
## The hidden Creator boss (docs/CREATOR_BOSS.md): his data and art, the unlock, both forms and their own phases,
## UNDO, every voice line and its cue, recordings found when they're dropped in, how hard the fight is, and the
## whole thing on the real screens (the bedroom console, the Margin, his talk, the battle, the scene after).
##   "$G" --headless --fixed-fps 120 --path . -s res://tests/creator_boss_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const SEEDS := 40
## Win rates (autopilot + 3 Small Potions). The secret boss should be the hardest fight in the game, but a strong,
## full team that learned to GUARD can beat him; a team that is just scraping through the story should not.
const BANDS := {"strong": [60, 100], "trained": [10, 70], "story_end": [0, 25], "weak": [0, 10]}
const LEVEL := 34   # as on the map (data/maps/the_margin.json)

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://creator_boss_test_%d.json" % Time.get_ticks_usec()
var _db: ContentDB


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


var _opening: Array = []   # the events the last battle() opened with (his first send-out)


func battle(party: Dictionary, seed := 7) -> BattleState:
	var made := BattleEngine.create_battle(_db, party.keys(), CreatorVoice.ENCOUNTER,
		{"levels": party.duplicate(), "enemy_level": LEVEL, "seed": seed, "bag": {"small_potion": 3}})
	check(made["state"] != null, "the Creator's battle starts: %s" % str(made["errors"]))
	_opening = made.get("events", [])
	return made["state"]


func player_action(s: BattleState) -> Dictionary:
	var me := s.fighter(0)
	if int(s.bag.get("small_potion", 0)) > 0 and me.hp * 2 < me.max_hp and not s.fighter(1).charging:
		var use := {"kind": "item", "item": "small_potion", "target": me.index}
		if BattleEngine.check_action(s, use) == "":
			return use
	var a := BattleEngine.auto_action(s)
	if str(a.get("kind", "")) == "move" and str(a.get("move", "")) == "":
		a["move"] = MoveDef.WILD_SWING
	return a


## Plays a battle with the autopilot. Returns every event.
func play(s: BattleState) -> Array:
	var all: Array = []
	for _i in 400:
		if s.result != "":
			break
		if s.phase == "replace":
			all.append_array(BattleEngine.choose_replacement(s, BattleEngine.auto_replacement(s)))
		else:
			all.append_array(BattleEngine.take_turn(s, player_action(s)))
	return all


# ------------------------------------------------------------------ the rules and the data

func rules_test() -> void:
	_db = ContentDB.load_default()
	check(_db.is_valid(), "the content loads: %s" % str(_db.errors.slice(0, 3)))
	for id: String in [CreatorVoice.HOODED, CreatorVoice.UNMASKED]:
		var c := _db.get_character(id)
		check(c != null and c.kind == "boss" and ResourceLoader.exists(c.sheet), "%s is a boss with his own battle sheet" % id)
	var hood := _db.get_character(CreatorVoice.HOODED)
	var bare := _db.get_character(CreatorVoice.UNMASKED)
	check(hood.rewind_every == 0 and bare.rewind_every == 5, "only the unmasked form presses UNDO, every 5th turn")
	check(bare.arrival.contains("%s") and bare.rewind_text.contains("UNDO"), "the unmasked form has his own words")
	for p: String in ["res://assets/portraits/margin_creator.png", "res://assets/portraits/margin_creator_unmasked.png",
			"res://assets/battle/backgrounds/the_margin_background.png", "res://assets/overworld/creator/the_margin_ground.png",
			"res://assets/overworld/creator/the_margin_above.png"]:
		check(ResourceLoader.exists(p), "%s is in" % p)
	var enc: EncounterDef = _db.encounters.get(CreatorVoice.ENCOUNTER)
	check(enc != null and enc.enemy_ids == [CreatorVoice.HOODED, CreatorVoice.UNMASKED], "the fight is the hooded form, then the unmasked one")
	check(enc != null and enc.phases.all(func(ph: Dictionary): return str(ph["enemy"]) in [CreatorVoice.HOODED, CreatorVoice.UNMASKED]), "every phase belongs to one form")
	# a phase for someone who isn't in the fight is refused
	var errors: Array[String] = []
	var bad := EncounterDef.from_dict({"id": "x", "name": "x", "enemies": ["ink_warden"], "phases": [
		{"enemy": "", "at_hp": 50, "text": "x", "effect": {"stat": "atk", "stages": 1, "target": "self"}}]}, errors, "test")
	check(bad != null and not errors.is_empty(), "an empty phase enemy is refused")
	# the unlock
	var st := Story.new_story("Unlock QA")
	for f: String in CreatorScenes.UNLOCK_FLAGS.slice(0, 3):
		Story.set_flag(st, f)
	check(not CreatorScenes.unlocked(st), "he stays hidden while any story boss is left")
	Story.set_flag(st, CreatorScenes.UNLOCK_FLAGS[3])
	check(CreatorScenes.unlocked(st), "he unlocks once every story boss has fallen")
	check(Story.MAPS.has(CreatorScenes.MAP), "the Margin is a Story map")
	# phases: the hooded form's own, at half HP, and nothing from the second form's list
	var s := battle({"goku": 45}, 3)
	var foe := s.fighter(1)
	foe.hp = foe.max_hp / 2 + 2
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": str(s.fighter(0).moves[0])})
	var phases := ev.filter(func(e): return str(e["type"]) == "phase")
	check(phases.size() == 1 and str(phases[0]["text"]).contains("hood"), "the hooded form has one phase of his own at half HP")
	# knock out the hooded form: the unmasked form comes out with his name
	foe.hp = 1
	var out: Array = []
	for _i in 6:
		if s.fighter(1).def.id == CreatorVoice.UNMASKED or s.result != "":
			break
		out.append_array(BattleEngine.take_turn(s, {"kind": "move", "move": str(s.fighter(0).moves[0])}))
		if s.phase == "replace":
			BattleEngine.choose_replacement(s, BattleEngine.auto_replacement(s))
	check(s.fighter(1).def.id == CreatorVoice.UNMASKED, "after the hood, the unmasked form comes out")
	check(out.any(func(e): return str(e["type"]) == "send_out" and str(e["text"]).contains("Adi")), "the pages say his name")
	# UNDO: warned the turn before, then the damage is undone
	var u := battle({"goku": 45}, 5)
	u.active[1] = 1
	u.turn = 4
	var ev4 := BattleEngine.take_turn(u, {"kind": "guard", "style": "block"})
	check(ev4.any(func(e): return bool(e.get("rewind_warn", false)) and str(e["text"]).contains("UNDO")), "the turn before UNDO, the battle warns you")
	var before := u.fighter(1).hp
	var ev5 := BattleEngine.take_turn(u, {"kind": "move", "move": str(u.fighter(0).moves[0])})
	check(u.fighter(1).hp == before and ev5.any(func(e): return bool(e.get("rewind", false)) and str(e["text"]).contains("UNDO")), "on the 5th turn he presses UNDO and the damage is gone")
	# the Clock Warden keeps its own words
	var cw := BattleEngine.create_battle(_db, ["thor"], "clock_warden", {"levels": {"thor": 30}, "enemy_level": 26, "seed": 7})["state"] as BattleState
	cw.turn = 4
	var cw4 := BattleEngine.take_turn(cw, {"kind": "guard", "style": "block"})
	check(cw4.any(func(e): return str(e.get("text", "")).contains("start to spin backwards")), "the Clock Warden still warns in its own words")


# ------------------------------------------------------------------ his voice

func voice_test() -> void:
	var lines := CreatorVoice.lines()
	check(lines.size() == 25, "25 voice lines to record (got %d)" % lines.size())
	for id: String in lines:
		var words := CreatorVoice.text(id)
		check(id.begins_with("creator_") and words != "" and words.length() <= 40, "%s is short enough to say in 1 to 3 seconds" % id)
		check(not words.contains("—"), "%s has no long dash" % id)
	# every cue a full fight can give is a real line, and the big moments all speak
	var heard := {}
	for seed in 6:
		var s := battle({"thor": 30, "kratos": 30, "dio_brando": 30, "goku": 29, "gojo_satoru": 29, "wonder_woman": 29}, 100 + seed)
		var mem := {}
		for e: Dictionary in _opening + play(s):
			var cue := CreatorVoice.battle_cue(s, e, mem)
			if cue != "":
				check(lines.has(cue), "the cue %s is in the line list" % cue)
				heard[cue] = true
		var lose := battle({"thor": 24, "kratos": 25, "dio_brando": 24}, 200 + seed)
		var mem2 := {}
		for e: Dictionary in _opening + play(lose):
			var cue := CreatorVoice.battle_cue(lose, e, mem2)
			if cue != "":
				heard[cue] = true
	for want: String in ["creator_battle_start", "creator_charge", "creator_final_draft", "creator_phase_1", "creator_unmask",
			"creator_undo_warn", "creator_end_charge", "creator_defeat_1", "creator_win", "creator_taunt_1"]:
		check(heard.has(want), "the fight plays %s" % want)
	# other fights stay quiet
	var other := BattleEngine.create_battle(_db, ["thor"], "clock_warden", {"levels": {"thor": 30}, "enemy_level": 26, "seed": 7})["state"] as BattleState
	var quiet := true
	for e: Dictionary in play(other):
		if CreatorVoice.battle_cue(other, e, {}) != "":
			quiet = false
	check(quiet, "no other fight uses his voice")
	# a recording dropped in user://voice/creator is found and plays; a line without one is just words
	check(not CreatorVoice.has_recording("creator_after"), "no recordings are in yet")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://voice/creator"))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(22050 * 2)   # one second of quiet
	wav.data = bytes
	var path := "user://voice/creator/creator_after.wav"
	check(wav.save_to_wav(path) == OK, "a test recording is written")
	check(CreatorVoice.has_recording("creator_after"), "a dropped-in recording is found")
	var s2 := CreatorVoice.stream("creator_after")
	check(s2 != null and absf(s2.get_length() - 1.0) < 0.1, "it plays for its real length (%s)" % str(s2.get_length() if s2 != null else -1))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(CreatorVoice.dialog_line("creator_unmask").begins_with("The Creator: [unmasked] "), "unmasked lines show his unmasked face")


# ------------------------------------------------------------------ how hard he is

func rate(party: Dictionary) -> int:
	var wins := 0
	for seed in SEEDS:
		var s := battle(party, 1000 + seed * 7919)
		play(s)
		if s.result == "victory":
			wins += 1
	return roundi(100.0 * wins / SEEDS)


func balance_test() -> void:
	print("")
	print("CREATOR BALANCE (Lv %d, %d seeds, autopilot + 3 Small Potions)" % [LEVEL, SEEDS])
	for st: String in ["iron_man", "captain_america", "thor"]:
		var rows := [
			["strong", "%s Lv33 + Kratos 33 + Dio 32 + Goku 32 + Gojo 31 + Wonder Woman 31" % st,
				{st: 33, "kratos": 33, "dio_brando": 32, "goku": 32, "gojo_satoru": 31, "wonder_woman": 31}],
			["trained", "%s Lv30 + Kratos 30 + Dio 30 + Goku 29 + Gojo 29 + Wonder Woman 29" % st,
				{st: 30, "kratos": 30, "dio_brando": 30, "goku": 29, "gojo_satoru": 29, "wonder_woman": 29}],
			["story_end", "%s Lv27 + Kratos 28 + Dio 27 + 2x Lv25 (just past the Echoes)" % st,
				{st: 27, "kratos": 28, "dio_brando": 27, "spider_man": 25, "black_widow": 25}],
			["weak", "%s Lv24 + Kratos 25 + Dio 24" % st, {st: 24, "kratos": 25, "dio_brando": 24}],
		]
		for r: Array in rows:
			var got := rate(r[2])
			var band: Array = BANDS[r[0]]
			var ok := got >= int(band[0]) and got <= int(band[1])
			print("%-78s %4d%%  band %d-%d%%%s" % [r[1], got, band[0], band[1], "" if ok else "   <-- OUT OF BAND"])
			check(ok, "%s: %d%% (band %d-%d)" % [r[1], got, band[0], band[1]])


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


## Answers dialogue on the map (picking `choice`) until a battle starts or the map is free again.
func drive(choice: int) -> String:
	var heard: Array[String] = []
	for _i in range(9000):
		var w := main.get("current") as OverworldScreen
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


func face_cell(w: OverworldScreen, target: Vector2i) -> bool:
	for d: String in ["down", "up", "left", "right"]:
		var stand: Vector2i = target + TownMap.DIRS[d]
		if not w.map.is_blocked(stand) and w.map.warp_at(stand).is_empty() and w.npcs.values().all(func(n: Actor): return n.cell != stand):
			w.player.place(stand)
			w.player.face(OverworldScreen.OPPOSITE[d])
			return true
	return false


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
	story = Story.new_story("Creator QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete",
			"sable_ink_warden_defeated", "kratos_joined", "rift_warden_defeated", "dio_trusted"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "thor")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	# before the unlock: the console is just a console
	var w := await setup("bedroom")
	if w == null:
		return
	check(face_cell(w, Vector2i(5, 4)), "you can stand at the console")
	w.call("_interact")
	var said := await drive(1)
	check(said.contains("superhero game") and not said.contains("PRESS START"), "before the unlock the console is ordinary")
	# after every story boss: PRESS START takes you into the Margin
	for f: String in CreatorScenes.UNLOCK_FLAGS:
		Story.set_flag(story, f)
	w = await setup("bedroom")
	face_cell(w, Vector2i(5, 4))
	w.call("_interact")
	said = await drive(0)
	check(said.contains("PRESS START"), "after the unlock the console turns itself on")
	w = await ready_at(CreatorScenes.MAP)
	check(w != null, "PRESS START takes you into the Margin")
	if w == null:
		return
	check(Story.has(story, CreatorScenes.SEEN_FLAG), "the first look round the Margin plays")
	# reading the desk things works
	check(face_cell(w, Vector2i(9, 4)), "you can reach the desk")
	w.call("_interact")
	said = await drive(0)
	check(said.contains("computer"), "the computer on the desk has something to say")
	# talk to him: NOT YET first
	var creator: Actor = w.npcs.get(CreatorScenes.ACTOR)
	check(creator != null, "the Creator is at his desk")
	if creator == null:
		return
	check(face_cell(w, creator.cell), "you can stand next to him")
	CreatorVoice.played.clear()
	w.call("_interact")
	said = await drive(1)
	check(said.contains(CreatorVoice.text("creator_intro_1")) and said.contains(CreatorVoice.text("creator_not_yet")), "he speaks his lines, and lets you go")
	check(CreatorVoice.played.has("creator_intro_1") and CreatorVoice.played.has("creator_intro_4"), "his voice lines are asked for")
	# then YES: his battle, with the team strong enough to win on the screen
	for h: String in ["thor", "goku", "kratos"]:
		(story["humanmons"] as Dictionary)[h] = {"level": 50, "xp": 0}
	story["party"] = ["thor", "goku", "kratos"]
	face_cell(w, creator.cell)
	w.call("_interact")
	await drive(0)
	var b: Control = null
	for _i in 2400:
		var cur: Control = main.get("current")
		if cur != null and cur.get("encounter_id") == CreatorVoice.ENCOUNTER:
			b = cur
			break
		await process_frame
	check(b != null, "his battle starts")
	if b == null:
		return
	check(str(b.get("background")) == "the_margin", "it is fought in the Margin")
	await process_frame
	var st: BattleState = b.get("state")
	var logged := false
	for _i in 40000:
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
	var log: Array = b.get("log_lines")
	logged = log.any(func(l): return str(l).begins_with("CREATOR: \"" + CreatorVoice.text("creator_battle_start")))
	check(logged, "his first battle line shows on screen")
	check(st.result == "victory", "a Lv 50 team beats him on the real screen (got '%s')" % st.result)
	b.call("_leave", false)
	said = ""
	w = null
	for _i in 6000:
		var cur := main.get("current") as OverworldScreen
		if cur != null:
			if bool(cur.dialog.get("_choosing")):
				cur.dialog.emit_signal("_picked", 0)
			elif cur.dialog.active:
				var label: Label = cur.dialog.get("_label")
				if label != null and not said.contains(label.text):
					said += label.text + "\n"
				cur.dialog.emit_signal("_next")
			elif not cur.busy and cur.map.id == CreatorScenes.MAP and not (main.get("story_session") as Dictionary).has("after_scene"):
				w = cur
				break
		await process_frame
	check(Story.has(story, CreatorScenes.FLAG), "beating him is saved")
	check(said.contains(CreatorVoice.text("creator_defeat_2")), "after the battle he says his last line")
	check(int((story.get("bag", {}) as Dictionary).get("revive_shard", 0)) >= 3, "he gives you his supplies")
	if w == null:
		return
	# he's still there afterwards, and the HOME screen takes you back to your room
	creator = w.npcs.get(CreatorScenes.ACTOR)
	check(creator != null, "he's still at his desk after the fight")
	if creator == null:
		return
	face_cell(w, creator.cell)
	w.call("_interact")
	said = await drive(0)
	check(said.contains(CreatorVoice.text("creator_after")), "talk to him again and he tells you to go play")
	var home := w.map.warp_at(Vector2i(9, 13))
	check(str(home.get("to", "")) == "bedroom", "the HOME screen leads back to your room")


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 6.0
	rules_test()
	voice_test()
	if OS.get_environment("CREATOR_SKIP_BALANCE") == "":
		balance_test()
	await screens_test()
	if main != null:
		main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("CREATOR BOSS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
