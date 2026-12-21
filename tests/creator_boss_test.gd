extends SceneTree
## The hidden Creator boss (docs/CREATOR_BOSS.md): his data and art, the unlock, the mirror match (he copies your
## team exactly, plays smarter, inks a Final Draft every 5th turn, then steps in himself as the void form with your
## name, The End and UNDO), every voice line and its cue, recordings found when they're dropped in, how hard the
## fight is, and the whole thing on the real screens (the bedroom console, the Margin, his talk, the battle, after).
##   "$G" --headless --fixed-fps 120 --path . -s res://tests/creator_boss_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const SEEDS := 40
## Win rates. It's a mirror match, so the level of your team matters little: how you play does. A player who GUARDs
## the warned Final Draft and UNDO turn, uses ULTIMATE and picks good matchups ("smart") should win now and then
## (he's the hardest fight in the game, but beatable); the plain autopilot should almost never win.
const BANDS := {"smart": [12, 65], "autopilot": [0, 20]}
const LEVEL := 34   # as on the map (data/maps/the_margin.json); the mirror ignores it

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://creator_boss_test_%d.json" % Time.get_ticks_usec()
var _db: ContentDB
var smart := true


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


var _opening: Array = []   # the events the last battle() opened with (his first send-out)


func battle(party: Dictionary, seed := 7, who := "Adi") -> BattleState:
	var made := BattleEngine.create_battle(_db, party.keys(), CreatorVoice.ENCOUNTER,
		{"levels": party.duplicate(), "enemy_level": LEVEL, "seed": seed, "bag": {"small_potion": 3},
		"specials": ["scan", "ultimate", "teamup"], "player_name": who})
	check(made["state"] != null, "the Creator's battle starts: %s" % str(made["errors"]))
	_opening = made.get("events", [])
	return made["state"]


func player_action(s: BattleState) -> Dictionary:
	var me := s.fighter(0)
	if int(s.bag.get("small_potion", 0)) > 0 and me.hp * 2 < me.max_hp and not s.fighter(1).charging:
		var use := {"kind": "item", "item": "small_potion", "target": me.index}
		if BattleEngine.check_action(s, use) == "":
			return use
	var a := CreatorMirror.smart_player(s) if smart else BattleEngine.auto_action(s)
	if str(a.get("kind", "")) == "move" and str(a.get("move", "")) == "":
		a["move"] = MoveDef.WILD_SWING
	return a


## Plays a battle (smart player or plain autopilot, see `smart`). Returns every event.
func play(s: BattleState) -> Array:
	var all: Array = []
	for _i in 500:
		if s.result != "":
			break
		if s.phase == "replace":
			all.append_array(BattleEngine.choose_replacement(s, CreatorMirror.smart_replacement(s) if smart else BattleEngine.auto_replacement(s)))
		else:
			all.append_array(BattleEngine.take_turn(s, player_action(s)))
	return all


## Knocks out every copy and brings out the void form (for the rules checks).
func to_void(s: BattleState) -> Fighter:
	for f: Fighter in s.teams[1]:
		if f.def.kind == "humanmon":
			f.hp = 0
	for f: Fighter in s.teams[1]:
		if f.def.id == CreatorVoice.UNMASKED:
			s.active[1] = f.index
			return f
	return null


# ------------------------------------------------------------------ the rules and the data

func rules_test() -> void:
	_db = ContentDB.load_default()
	check(_db.is_valid(), "the content loads: %s" % str(_db.errors.slice(0, 3)))
	for id: String in [CreatorVoice.HOODED, CreatorVoice.UNMASKED]:
		var c := _db.get_character(id)
		check(c != null and c.kind == "boss" and ResourceLoader.exists(c.sheet), "%s is a boss with his own battle sheet" % id)
	var bare := _db.get_character(CreatorVoice.UNMASKED)
	check(bare.rewind_every == 5 and bare.charge_every > 0, "the void form presses UNDO every 5th turn and charges The End")
	check(bare.arrival.contains("%s") and bare.rewind_text.contains("UNDO"), "the void form has his own words")
	for p: String in ["res://assets/portraits/margin_creator.png", "res://assets/portraits/margin_creator_unmasked.png",
			"res://assets/battle/backgrounds/the_margin_background.png", "res://assets/overworld/creator/the_margin_ground.png",
			"res://assets/overworld/creator/the_margin_above.png", "res://assets/overworld/creator/margin_motes.png",
			"res://assets/battle/trainers/the_creator.png", "res://assets/ambience/the_margin.wav"]:
		check(ResourceLoader.exists(p), "%s is in" % p)
	var sheet := load(bare.sheet) as Texture2D
	check(sheet != null and sheet.get_width() == 768 and sheet.get_height() == 512, "the void form is drawn at 128 px frames")
	var enc: EncounterDef = _db.encounters.get(CreatorVoice.ENCOUNTER)
	check(enc != null and enc.mirror and enc.enemy_ids == [CreatorVoice.UNMASKED], "the fight is a mirror match, then the void form")
	check(enc != null and enc.phases.all(func(ph: Dictionary): return str(ph["enemy"]) == CreatorVoice.UNMASKED), "every phase belongs to the void form")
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
	# the mirror: an exact copy of your team, then the void form with your name
	var party := {"thor": 30, "goku": 29, "kratos": 31}
	var s := battle(party, 3, "Zed")
	check(s.mirror and s.trainer_name == CreatorMirror.TRAINER, "he fights as a trainer: The Creator")
	check(s.teams[1].size() == 4, "three copies and the void form (got %d)" % s.teams[1].size())
	var same := true
	for i in 3:
		var a: Fighter = s.teams[0][i]
		var b: Fighter = s.teams[1][i]
		if a.def.id != b.def.id or a.level != b.level or a.moves != b.moves or a.special_moves != b.special_moves \
				or a.arts != b.arts or a.max_hp != b.max_hp or a.atk != b.atk or a.spd != b.spd:
			same = false
	check(same, "each copy is your hero exactly: same hero, level, stats, moves, SPECIAL moves and arts")
	var shade: Fighter = s.teams[1][3]
	check(shade.def.id == CreatorVoice.UNMASKED and shade.def.name == "Zed", "the void form takes your name (%s)" % shade.def.name)
	check(shade.level == 31 + CreatorMirror.VOID_LEVELS_ABOVE, "the void form's level follows your best hero (%d)" % shade.level)
	check(battle(party, 3, "").teams[1][3].def.name == "Adi", "with no name, he is Adi")
	check(_db.get_character(CreatorVoice.UNMASKED).name == "Adi", "renaming him doesn't touch the saved data")
	check(s.active[1] < 3, "a copy goes first, not the void form")
	# his choices are always legal
	var legal := true
	for seed in 4:
		var t := battle(party, 50 + seed)
		for _i in 60:
			if t.result != "":
				break
			if t.phase == "replace":
				BattleEngine.choose_replacement(t, CreatorMirror.smart_replacement(t))
			else:
				var ev := BattleEngine.take_turn(t, player_action(t))
				if ev.any(func(e): return str(e["type"]) == "error"):
					legal = false
	check(legal, "his plays never break the rules")
	# the Final Draft: warned the turn before, then 20% of max HP (halved by GUARD), never a knock-out
	var h := battle({"thor": 30}, 9)
	h.turn = 4
	var ev4 := BattleEngine.take_turn(h, {"kind": "move", "move": str(h.fighter(0).moves[0])})
	check(ev4.any(func(e): return str(e.get("creator_hand", "")) == "warn"), "the turn before a Final Draft, the battle warns you")
	var me := h.fighter(0)
	h.fighter(1).hp = h.fighter(1).max_hp
	me.hp = me.max_hp
	var ev5 := BattleEngine.take_turn(h, {"kind": "guard", "style": "block"})
	var hit := ev5.filter(func(e): return str(e.get("creator_hand", "")) == "hit")
	check(hit.size() == 1 and int(hit[0]["amount"]) == me.max_hp * CreatorMirror.HAND_PCT / 100 / 2, "GUARD halves the Final Draft")
	me.hp = 2
	h.turn = 10
	var ev10: Array = []
	CreatorMirror.hand(h, ev10)
	check(ev10.any(func(e): return str(e.get("creator_hand", "")) == "hit") and not ev10.any(func(e): return str(e.get("creator_hand", "")) == "hit" and int(e.get("hp_after", 0)) < 1), "a Final Draft always leaves 1 HP")
	check(me.hp == 1, "it leaves exactly 1 HP (got %d)" % me.hp)
	# when the copies are down, the void form steps in, with your name
	var v := battle({"goku": 45}, 5, "Zed")
	for f: Fighter in v.teams[1]:
		if f.def.kind == "humanmon":
			f.hp = 1
	var out: Array = []
	for _i in 8:
		if v.fighter(1).def.id == CreatorVoice.UNMASKED or v.result != "":
			break
		out.append_array(BattleEngine.take_turn(v, {"kind": "move", "move": str(v.fighter(0).moves[0])}))
		if v.phase == "replace":
			out.append_array(BattleEngine.choose_replacement(v, CreatorMirror.smart_replacement(v)))
	check(v.fighter(1).def.id == CreatorVoice.UNMASKED, "after his copies, the void form comes out")
	check(out.any(func(e): return str(e["type"]) == "send_out" and str(e["text"]).contains("Zed")), "the pages say your name")
	# UNDO on the void form: warned the turn before, then the damage is undone
	var u := battle({"goku": 45}, 5)
	var boss := to_void(u)
	u.turn = 4
	var w4 := BattleEngine.take_turn(u, {"kind": "guard", "style": "block"})
	check(w4.any(func(e): return bool(e.get("rewind_warn", false)) and str(e["text"]).contains("UNDO")), "the turn before UNDO, the battle warns you")
	var before := boss.hp
	var w5 := BattleEngine.take_turn(u, {"kind": "move", "move": str(u.fighter(0).moves[0])})
	check(boss.hp == before and w5.any(func(e): return bool(e.get("rewind", false))), "on the 5th turn he presses UNDO and the damage is gone")
	# the Clock Warden keeps its own words
	var cw := BattleEngine.create_battle(_db, ["thor"], "clock_warden", {"levels": {"thor": 30}, "enemy_level": 26, "seed": 7})["state"] as BattleState
	cw.turn = 4
	var cw4 := BattleEngine.take_turn(cw, {"kind": "guard", "style": "block"})
	check(cw4.any(func(e): return str(e.get("text", "")).contains("start to spin backwards")), "the Clock Warden still warns in its own words")
	check(not cw.mirror, "other fights are not mirror matches")


# ------------------------------------------------------------------ his voice

func voice_test() -> void:
	var lines := CreatorVoice.lines()
	check(lines.size() == 15, "15 voice lines to record (got %d)" % lines.size())
	for id: String in lines:
		var words := CreatorVoice.text(id)
		check(id.begins_with("creator_") and words != "" and words.length() <= 40, "%s is short enough to say in 1 to 3 seconds" % id)
		check(not words.contains("—"), "%s has no long dash" % id)
	var heard := {}
	for seed in 10:
		for party: Dictionary in [{"thor": 30, "kratos": 30, "dio_brando": 30, "goku": 29, "gojo_satoru": 29, "wonder_woman": 29},
				{"thor": 24, "kratos": 25, "dio_brando": 24}]:
			var s := battle(party, 100 + seed)
			var mem := {}
			for e: Dictionary in _opening + play(s):
				var cue := CreatorVoice.battle_cue(s, e, mem)
				if cue != "":
					check(lines.has(cue), "the cue %s is in the line list" % cue)
					heard[cue] = true
	for want: String in ["creator_battle_start", "creator_charge", "creator_final_draft", "creator_erased", "creator_phase_1",
			"creator_unmask", "creator_undo_warn", "creator_end_charge", "creator_defeat", "creator_win"]:
		check(heard.has(want), "the fight plays %s" % want)
	# UNDO itself (a good player GUARDs that turn, so it's checked straight from the rule)
	var u := battle({"goku": 45}, 5)
	to_void(u)
	u.turn = 5
	var mem_u := {}
	var undo_cues := BattleEngine.take_turn(u, {"kind": "move", "move": str(u.fighter(0).moves[0])}).map(func(e): return CreatorVoice.battle_cue(u, e, mem_u))
	check(undo_cues.has("creator_undo"), "UNDO plays creator_undo")
	print("voice cues heard: ", heard.keys())
	var other := BattleEngine.create_battle(_db, ["thor"], "clock_warden", {"levels": {"thor": 30}, "enemy_level": 26, "seed": 7})["state"] as BattleState
	var quiet := true
	for e: Dictionary in play(other):
		if CreatorVoice.battle_cue(other, e, {}) != "":
			quiet = false
	check(quiet, "no other fight uses his voice")
	for id: String in lines:
		var rec := CreatorVoice.stream(id)
		check(rec != null and rec.get_length() > 0.5 and rec.get_length() < 4.5, "%s has its ElevenLabs recording, 0.5 to 4.5 s (%s)" % [id, str(rec.get_length() if rec != null else -1)])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://voice/creator"))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(22050 * 2)
	wav.data = bytes
	var path := "user://voice/creator/creator_test_drop.wav"
	check(wav.save_to_wav(path) == OK, "a test recording is written")
	check(CreatorVoice.has_recording("creator_test_drop"), "a dropped-in recording is found")
	var s2 := CreatorVoice.stream("creator_test_drop")
	check(s2 != null and absf(s2.get_length() - 1.0) < 0.1, "it plays for its real length (%s)" % str(s2.get_length() if s2 != null else -1))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(CreatorVoice.dialog_line("creator_unmask").begins_with("The Creator: [unmasked] "), "void form lines show his void face")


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
	print("CREATOR BALANCE (mirror match, %d seeds, 3 Small Potions)" % SEEDS)
	var teams := [
		["six heroes Lv29-30", {"thor": 30, "kratos": 30, "dio_brando": 30, "goku": 29, "gojo_satoru": 29, "wonder_woman": 29}],
		["five heroes Lv25-28", {"thor": 27, "kratos": 28, "dio_brando": 27, "spider_man": 25, "black_widow": 25}],
		["three heroes Lv24-25", {"thor": 24, "kratos": 25, "dio_brando": 24}],
	]
	var smart_total := 0
	var auto_total := 0
	for t: Array in teams:
		smart = true
		var a := rate(t[1])
		smart = false
		var b := rate(t[1])
		smart = true
		smart_total += a
		auto_total += b
		print("%-24s  smart player %3d%%   autopilot %3d%%" % [t[0], a, b])
		check(b <= int(BANDS["autopilot"][1]), "%s: the autopilot rarely wins (%d%%)" % [t[0], b])
	var avg := roundi(smart_total / float(teams.size()))
	print("smart player overall %d%% (band %d-%d%%)" % [avg, BANDS["smart"][0], BANDS["smart"][1]])
	check(avg >= int(BANDS["smart"][0]) and avg <= int(BANDS["smart"][1]), "good play beats him now and then: %d%%" % avg)
	check(smart_total > auto_total, "playing well matters (%d vs %d)" % [smart_total, auto_total])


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
	check(CreatorVoice.played.has("creator_intro_1") and CreatorVoice.played.has("creator_intro_2"), "his voice lines are asked for")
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
	check(st.mirror and st.teams[1].size() == 4, "on the screen he copies your three heroes")
	check(st.teams[1][3].def.name == "Creator QA", "the void form has your name on the screen")
	check((story.get("hp", {}) as Dictionary).is_empty(), "he heals your team before the fight")
	for f: Fighter in st.teams[1]:
		f.hp = mini(f.hp, 3)   # quick: the rules are checked above, this is the flow on the screens
	var logged := false
	for _i in 40000:
		if st.result != "" and str(b.get("mode")) == "end":
			break
		var mode := str(b.get("mode"))
		if not bool(b.get("_busy")):
			if mode == "main":
				b.call("_do_action", CreatorMirror.smart_player(st))
			elif mode == "replace":
				b.call("_do_replace", CreatorMirror.smart_replacement(st))
		if not bool(b.get("_typing")) and int(b.get("_attack_side")) < 0 and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame
	var log: Array = b.get("log_lines")
	logged = log.any(func(l): return str(l).begins_with("CREATOR: \"" + CreatorVoice.text("creator_battle_start")))
	check(logged, "his first battle line shows on screen")
	check(log.any(func(l): return str(l).begins_with("CREATOR QA: \"")), "the void form speaks under your name")
	check(st.result == "victory", "you can beat him on the real screen (got '%s')" % st.result)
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
	check(said.contains(CreatorVoice.text("creator_after")), "after the battle he says his last line")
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
